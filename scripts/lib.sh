#!/usr/bin/env bash
set -euo pipefail

relative_paths() {
  local LINE
  local ROOT
  ROOT="$(pwd -P)"
  while IFS= read -r LINE; do
    printf '%s\n' "${LINE#"${ROOT}/"}"
  done
}

installed_production_paths() {
  local INSTALLED_TREE
  if ! INSTALLED_TREE="$(npm ls --omit=dev --all --parseable --json=false --depth=Infinity --long=false)"; then
    echo 'npm ls reported problems in the production dependency tree. Run npm ci first.' >&2
    return 1
  fi
  tail -n +2 <<<"${INSTALLED_TREE}" | relative_paths
}
