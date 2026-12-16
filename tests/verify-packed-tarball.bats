#!/usr/bin/env bats

load test_helper

setup() {
  create_project
  create_tarball
}

@test 'passes when the tarball bundles exactly the installed production tree' {
  run "${SCRIPTS_DIR}/verify-packed-tarball.sh" "${TARBALL}"
  [[ "${status}" -eq 0 ]]
}

@test 'fails without a tarball argument' {
  run "${SCRIPTS_DIR}/verify-packed-tarball.sh"
  [[ "${status}" -ne 0 ]]
  [[ "${output}" == *'Usage: verify-packed-tarball.sh <tarball>'* ]]
}

@test 'fails when the tarball is missing a bundled package' {
  rm -rf node_modules/@scope
  create_tarball
  mkdir -p node_modules/@scope/beta
  echo '{"name":"@scope/beta","version":"2.0.0"}' >node_modules/@scope/beta/package.json
  run "${SCRIPTS_DIR}/verify-packed-tarball.sh" "${TARBALL}"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'The tarball does not bundle node_modules/@scope/beta'* ]]
}

@test 'passes when a devOptional package is installed but not bundled' {
  jq '.packages["node_modules/alpha"].devOptional = true' package-lock.json >package-lock.json.new && mv package-lock.json.new package-lock.json
  rm -rf node_modules/alpha
  create_tarball
  mkdir -p node_modules/alpha
  echo '{"name":"alpha","version":"1.0.0"}' >node_modules/alpha/package.json
  run "${SCRIPTS_DIR}/verify-packed-tarball.sh" "${TARBALL}"
  [[ "${status}" -eq 0 ]]
}

@test 'fails when the tarball holds an extra package' {
  mkdir -p node_modules/extra
  echo '{"name":"extra","version":"1.0.0"}' >node_modules/extra/package.json
  create_tarball
  run "${SCRIPTS_DIR}/verify-packed-tarball.sh" "${TARBALL}"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'node_modules/extra'* ]]
}

@test 'fails when a packed version differs from the installed version' {
  echo '{"name":"alpha","version":"9.9.9"}' >node_modules/alpha/package.json
  create_tarball
  echo '{"name":"alpha","version":"1.0.0"}' >node_modules/alpha/package.json
  run "${SCRIPTS_DIR}/verify-packed-tarball.sh" "${TARBALL}"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'Version mismatch for node_modules/alpha: installed 1.0.0, packed 9.9.9'* ]]
}

@test 'fails when the tarball has no built files' {
  STAGING="$(mktemp -d)"
  tar xzf "${TARBALL}" -C "${STAGING}"
  rm -rf "${STAGING}/package/dist"
  tar czf "${TARBALL}" -C "${STAGING}" package
  rm -rf "${STAGING}"
  run "${SCRIPTS_DIR}/verify-packed-tarball.sh" "${TARBALL}"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'The tarball is missing package/dist/index.js'* ]]
}

@test 'fails when npm ls reports problems' {
  NPM_LS_EXIT=1 run "${SCRIPTS_DIR}/verify-packed-tarball.sh" "${TARBALL}"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'npm ls reported problems'* ]]
}
