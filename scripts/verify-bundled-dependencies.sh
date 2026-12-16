#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=lib.sh source-path=SCRIPTDIR
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

DEPENDENCIES="$(jq -r '(.dependencies // {}) | keys[]' package.json | sort)"
BUNDLED="$(jq -r '(.bundleDependencies // []) | if type == "array" then .[] else empty end' package.json | sort)"
if [[ -z "${DEPENDENCIES}" ]]; then
  echo 'No production dependencies found in package.json.' >&2
  exit 1
fi
if [[ "${DEPENDENCIES}" != "${BUNDLED}" ]]; then
  echo 'bundleDependencies must list exactly the names in dependencies.' >&2
  diff <(echo "${DEPENDENCIES}") <(echo "${BUNDLED}") >&2 || true
  exit 1
fi

if [[ "$(jq -r 'has("overrides")' package.json)" == 'true' ]]; then
  echo 'overrides are ignored for bundled dependencies. Bump or replace the direct dependency instead.' >&2
  exit 1
fi

INSTALLED_PATHS="$(installed_production_paths)"
if [[ -z "${INSTALLED_PATHS}" ]]; then
  echo 'No installed production dependencies found. Run npm ci first.' >&2
  exit 1
fi

while IFS= read -r PACKAGE_PATH; do
  INSTALLED_VERSION="$(jq -r '.version' "${PACKAGE_PATH}/package.json")"
  LOCKED_VERSION="$(jq -r --arg key "${PACKAGE_PATH}" '.packages[$key].version // "missing"' package-lock.json)"
  [[ "${INSTALLED_VERSION}" == "${LOCKED_VERSION}" ]] && continue
  echo "${PACKAGE_PATH} is ${INSTALLED_VERSION} in node_modules but ${LOCKED_VERSION} in package-lock.json. Run npm ci first." >&2
  exit 1
done <<<"${INSTALLED_PATHS}"
