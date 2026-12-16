#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=lib.sh source-path=SCRIPTDIR
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

TARBALL="${1:?Usage: verify-packed-tarball.sh <tarball>}"

LISTING="$(tar tzf "${TARBALL}")"
for REQUIRED_FILE in package/bin/run.js package/dist/index.js package/oclif.manifest.json; do
  grep -qxF "${REQUIRED_FILE}" <<<"${LISTING}" && continue
  echo "The tarball is missing ${REQUIRED_FILE}. Run npm run build first." >&2
  exit 1
done

PACKED="$(sed -nE 's#^package/((node_modules/(@[^/]+/)?[^/]+/)+)package\.json$#\1#p' <<<"${LISTING}" | sed 's#/$##' | sort)"
EXPECTED="$(installed_production_paths | sort)"
MISSING="$(comm -23 <(echo "${EXPECTED}") <(echo "${PACKED}"))"
EXTRA="$(comm -13 <(echo "${EXPECTED}") <(echo "${PACKED}"))"
while IFS= read -r PACKAGE_PATH; do
  [[ -z "${PACKAGE_PATH}" ]] && continue
  [[ "$(jq -r --arg key "${PACKAGE_PATH}" '.packages[$key].devOptional // false' package-lock.json)" == 'true' ]] && continue
  echo "The tarball does not bundle ${PACKAGE_PATH}." >&2
  exit 1
done <<<"${MISSING}"
if [[ -n "${EXTRA}" ]]; then
  echo "The tarball bundles packages outside the production dependency tree: ${EXTRA}" >&2
  exit 1
fi

EXTRACTED="$(mktemp -d)"
trap 'rm -rf "${EXTRACTED}"' EXIT
tar xzf "${TARBALL}" -C "${EXTRACTED}"
while IFS= read -r PACKAGE_PATH; do
  INSTALLED_VERSION="$(jq -r '.version' "${PACKAGE_PATH}/package.json")"
  PACKED_VERSION="$(jq -r '.version' "${EXTRACTED}/package/${PACKAGE_PATH}/package.json")"
  [[ "${INSTALLED_VERSION}" == "${PACKED_VERSION}" ]] && continue
  echo "Version mismatch for ${PACKAGE_PATH}: installed ${INSTALLED_VERSION}, packed ${PACKED_VERSION}." >&2
  exit 1
done <<<"${PACKED}"
