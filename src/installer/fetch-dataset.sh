#!/bin/bash
# Fetch the contest's dataset at a pinned commit and write bom.csv in the form SCO's loader reads. Runs inside the SCO
# container. Does nothing when the files of that commit are there.
#   fetch-dataset.sh <folder for the files> [commit of isc-chlangle/sc-developer-contest-setup]
set -euo pipefail
dataset=$1
commit=${2:-90f15b90705043aab2cd79092db925acc3604a62}
if [ "$(cat "$dataset/.commit" 2>/dev/null)" != "$commit" ]; then
  echo "install: fetching the contest dataset at $commit"
  tmp=$(mktemp -d)
  curl -fsSL "https://codeload.github.com/isc-chlangle/sc-developer-contest-setup/tar.gz/$commit" | tar -xz -C "$tmp"
  mkdir -p "$dataset"
  cp "$tmp"/*/dataset/*.csv "$dataset"/
  rm -rf "$tmp"
  python3 -I "$(dirname "$0")/bom.py" "$dataset"
  echo "$commit" > "$dataset/.commit"
fi
