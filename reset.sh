#!/bin/bash
# Put the demonstration back to its installed state.
#
#   ./reset.sh
#
# Stops the production, writes back every value that was changed in SCO's records, removes the messages, issues and
# records added since the install, refreshes the cubes and starts the production. SCO raises the issues again within a
# few minutes. The settings a person changed on the Settings screen stay as they are.
set -euo pipefail
cd "$(dirname "$0")"
# Git Bash on Windows would change the paths inside the container into Windows paths
export MSYS_NO_PATHCONV=1
export HR_AS_OF_DATE="${HR_AS_OF_DATE-2026-12-11}"
docker compose exec -T -e HR_AS_OF_DATE sco bash /opt/hr/src/installer/reset-in-container.sh
