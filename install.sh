#!/bin/bash
# One-command install of the CrunchCo solution on SCO Community Edition.
#
#   ./install.sh
#
# Starts the SCO, web gateway and weather containers (docker-compose.yml), then, inside the SCO container: fetches the
# contest dataset at a pinned commit, writes the BOM file in the form SCO loads, un-expires the image's
# passwords, loads the dataset, builds the cubes, loads the classes, the production, the settings, the workflow
# roles, the Scenario Analysis templates and the KPIs, and waits until SCO has raised and analysed the issues.
# Safe to run again: a second run changes nothing.
#
# Environment (all optional):
#   HR_WEB_PORT          web port on the Docker host (default 52773)
#   HR_SUPERSERVER_PORT  superserver port on the Docker host (default 1972)
#   HR_AS_OF_DATE        the day the demonstration is counted for (default: the last day of the contest dataset)
#   HR_DATASET_COMMIT    commit of isc-chlangle/sc-developer-contest-setup to fetch
#   SCO_USER, SCO_PASSWORD  account for SCO's REST APIs (default: the image's documented superuser account)
#   COMPOSE_PROJECT_NAME    to run a second copy next to another one
set -euo pipefail
cd "$(dirname "$0")"
# Git Bash on Windows would change the paths inside the container into Windows paths
export MSYS_NO_PATHCONV=1

export HR_AS_OF_DATE="${HR_AS_OF_DATE-2026-12-11}"
export HR_DATASET_COMMIT="${HR_DATASET_COMMIT:-90f15b90705043aab2cd79092db925acc3604a62}"
export SCO_USER="${SCO_USER:-superuser}"
export SCO_PASSWORD="${SCO_PASSWORD:-SYS}"

docker compose up -d

echo "install: waiting for SCO to start"
tries=0
until docker compose exec -T sco bash /opt/hr/src/installer/ready.sh >/dev/null 2>&1; do
  tries=$((tries + 1))
  if [ "$tries" -gt 120 ]; then echo "install: SCO did not start in 10 minutes" >&2; exit 1; fi
  sleep 5
done

docker compose exec -T \
  -e HR_AS_OF_DATE -e HR_DATASET_COMMIT -e SCO_USER -e SCO_PASSWORD \
  sco bash /opt/hr/src/installer/in-container.sh

web="http://localhost:${HR_WEB_PORT:-52773}"
echo "install: done. Sign in as $SCO_USER."
echo "  The screens:       $web/crunchco/index.html"
echo "  Management Portal: $web/csp/sys/UtilHome.csp (namespace SC)"
