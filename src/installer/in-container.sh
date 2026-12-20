#!/bin/bash
# The install, run inside the SCO container by install.sh. Every step can be repeated.
set -euo pipefail
here=/opt/hr/src/installer
src=/opt/hr/src
dataset=/external/dataset
: "${HR_DATASET_COMMIT:?}" "${SCO_USER:?}" "${SCO_PASSWORD:?}"

# 1. The contest dataset at the pinned commit, and bom.csv in the form SCO's loader reads.
bash "$here/fetch-dataset.sh" "$dataset" "$HR_DATASET_COMMIT"

# 2. Classes, then CrunchCo.Setup.Run: passwords, web applications, credentials, settings, data, cubes, production, workflow roles.
echo "install: loading classes and running CrunchCo.Setup"
iris session IRIS -U SC > /tmp/hr-install.log 2>&1 <<COS
// on a repeat, processes must not run while their classes are compiled; CrunchCo.Setup starts the production
if ##class(Ens.Director).IsProductionRunning() set sc = ##class(Ens.Director).StopProduction(30, 1)
set sc = \$system.OBJ.LoadDir("$src/CrunchCo", "ck-d", .errors, 1)
if sc set sc = \$system.OBJ.LoadDir("$src/CrunchCoSim", "ck-d", .errors, 1)
if 'sc do \$system.Status.DisplayError(sc)
if sc set sc = ##class(CrunchCo.Setup).Run("$dataset/", "${HR_AS_OF_DATE:-}", "$SCO_USER", \$system.Util.GetEnviron("SCO_PASSWORD"))
if sc write !, "HR-SETUP-OK", !
halt
COS
grep -a "setup\|ERROR\|HR-SETUP-OK" /tmp/hr-install.log || true
if ! grep -aq "HR-SETUP-OK" /tmp/hr-install.log; then
  echo "install: setup failed; the full log:" >&2
  cat /tmp/hr-install.log >&2
  exit 1
fi

# 3. The Scenario Analysis template and the KPI definitions, through SCO's REST APIs.
python3 -I "$here/load-definitions.py" "$src"

# 4. SCO raises the issues at its next scheduled run (each minute) and the production analyses them.
echo "install: waiting for SCO to raise and analyse the issues"
status() { printf 'do ##class(CrunchCo.Setup).Status()\nhalt\n' | iris session IRIS -U SC | grep -a "^issues\|^open issues\|^analyses\|^SC_MasterTask\|^production\|^as-of\|^error "; }
last=""; same=0; tries=0
while :; do
  now=$(status)
  if echo "$now" | grep -q "^analyses in progress: 0$" && echo "$now" | grep -q "^open issues waiting for another try: 0$" && ! echo "$now" | grep -q "^issues not closed: 0$" && [ "$(echo "$now" | grep -v "^SC_MasterTask")" = "$last" ]; then
    same=$((same + 1))
  else
    same=0
  fi
  last=$(echo "$now" | grep -v "^SC_MasterTask")
  # settled: nothing in progress and no change for three minutes (SCO's task runs each minute)
  if [ "$same" -ge 9 ]; then break; fi
  tries=$((tries + 1))
  if [ "$tries" -gt 180 ]; then echo "install: the issues did not settle in an hour" >&2; echo "$now" >&2; exit 1; fi
  sleep 20
done
echo "$now"
python3 -I "$here/kpi-values.py" "$src"
if ! echo "$now" | grep -q "^open issues with a failed analysis: 0$"; then
  echo "install: FAILED: an analysis failed (Management Portal, Interoperability, Event Log)" >&2
  exit 1
fi
if ! echo "$now" | grep -q "^production errors since install: 0$"; then
  echo "install: note: the errors above were logged during the install. Each step was tried again and every issue is settled."
fi
echo "install: OK"
