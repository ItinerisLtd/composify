#!/usr/bin/env bash
set -euo pipefail

SCRIPTS_DIR="${BATS_TEST_DIRNAME}/../scripts"
export SCRIPTS_DIR

create_project() {
  PROJECT_DIR="$(mktemp -d)"
  STUB_DIR="$(mktemp -d)"
  PROJECT_DIR="$(cd "${PROJECT_DIR}" && pwd -P)"
  export PROJECT_DIR STUB_DIR

  mkdir -p "${PROJECT_DIR}/node_modules/alpha" "${PROJECT_DIR}/node_modules/@scope/beta"
  echo '{"name":"alpha","version":"1.0.0"}' >"${PROJECT_DIR}/node_modules/alpha/package.json"
  echo '{"name":"@scope/beta","version":"2.0.0"}' >"${PROJECT_DIR}/node_modules/@scope/beta/package.json"

  cat >"${PROJECT_DIR}/package.json" <<'JSON'
{
  "name": "fixture",
  "version": "1.0.0",
  "dependencies": {"alpha": "1.0.0", "@scope/beta": "2.0.0"},
  "bundleDependencies": ["alpha", "@scope/beta"]
}
JSON

  cat >"${PROJECT_DIR}/package-lock.json" <<'JSON'
{
  "packages": {
    "": {},
    "node_modules/alpha": {"version": "1.0.0"},
    "node_modules/@scope/beta": {"version": "2.0.0"}
  }
}
JSON

  printf '%s\n' "${PROJECT_DIR}" "${PROJECT_DIR}/node_modules/alpha" "${PROJECT_DIR}/node_modules/@scope/beta" >"${STUB_DIR}/npm-ls-output"

  cat >"${STUB_DIR}/npm" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${*}" == 'ls --omit=dev --all --parseable --json=false --depth=Infinity --long=false' ]]; then
  cat "$(dirname "${0}")/npm-ls-output"
  exit "${NPM_LS_EXIT:-0}"
fi
echo "Unexpected npm arguments: ${*}" >&2
exit 1
STUB
  chmod +x "${STUB_DIR}/npm"
  export PATH="${STUB_DIR}:${PATH}"
  cd "${PROJECT_DIR}" || return 1
}

create_tarball() {
  local STAGING
  STAGING="$(mktemp -d)"
  mkdir -p "${STAGING}/package"
  cp -R "${PROJECT_DIR}/node_modules" "${STAGING}/package/node_modules"
  cp "${PROJECT_DIR}/package.json" "${STAGING}/package/package.json"
  mkdir -p "${STAGING}/package/bin" "${STAGING}/package/dist"
  touch "${STAGING}/package/bin/run.js" "${STAGING}/package/dist/index.js" "${STAGING}/package/oclif.manifest.json"
  TARBALL="${BATS_TEST_TMPDIR}/fixture.tgz"
  tar czf "${TARBALL}" -C "${STAGING}" package
  rm -rf "${STAGING}"
  export TARBALL
}

teardown() {
  cd "${BATS_TEST_TMPDIR}" || return 1
  rm -rf "${PROJECT_DIR:-}" "${STUB_DIR:-}"
}
