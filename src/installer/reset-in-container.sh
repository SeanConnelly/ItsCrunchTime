#!/bin/bash
# The reset, run inside the SCO container by reset.sh.
set -euo pipefail
iris session IRIS -U SC > /tmp/hr-reset.log 2>&1 <<COS
set sc = ##class(CrunchCo.Reset).Restore("${HR_AS_OF_DATE:-}")
if 'sc do \$system.Status.DisplayError(sc)
if sc write !, "HR-RESET-OK", !
halt
COS
grep -a "^reset:\|ERROR" /tmp/hr-reset.log || true
grep -aq "HR-RESET-OK" /tmp/hr-reset.log || { echo "reset: failed" >&2; cat /tmp/hr-reset.log >&2; exit 1; }
echo "reset: OK. SCO raises the issues again within a few minutes."
