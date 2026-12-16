#!/usr/bin/env bats

load test_helper

setup() {
  create_project
}

@test 'passes when the installed tree matches the lockfile and bundleDependencies' {
  run "${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
  [[ "${status}" -eq 0 ]]
}

@test 'fails when a dependency is missing from bundleDependencies' {
  jq '.bundleDependencies = ["alpha"]' package.json >package.json.new && mv package.json.new package.json
  run "${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'bundleDependencies must list exactly the names in dependencies'* ]]
  [[ "${output}" == *'@scope/beta'* ]]
}

@test 'fails when bundleDependencies is a boolean' {
  jq '.bundleDependencies = true' package.json >package.json.new && mv package.json.new package.json
  run "${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'bundleDependencies must list exactly the names in dependencies'* ]]
}

@test 'fails when bundleDependencies is absent' {
  jq 'del(.bundleDependencies)' package.json >package.json.new && mv package.json.new package.json
  run "${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
  [[ "${status}" -eq 1 ]]
}

@test 'fails when there are no production dependencies' {
  jq '.dependencies = {} | .bundleDependencies = []' package.json >package.json.new && mv package.json.new package.json
  run "${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'No production dependencies found'* ]]
}

@test 'fails when an installed version differs from the lockfile' {
  echo '{"name":"alpha","version":"1.0.1"}' >node_modules/alpha/package.json
  run "${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'node_modules/alpha is 1.0.1 in node_modules but 1.0.0 in package-lock.json'* ]]
}

@test 'fails when an installed package is missing from the lockfile' {
  jq 'del(.packages["node_modules/alpha"])' package-lock.json >package-lock.json.new && mv package-lock.json.new package-lock.json
  run "${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'but missing in package-lock.json'* ]]
}

@test 'fails when a nested package version differs from the lockfile' {
  mkdir -p node_modules/alpha/node_modules/nested
  echo '{"name":"nested","version":"3.0.1"}' >node_modules/alpha/node_modules/nested/package.json
  echo "${PROJECT_DIR}/node_modules/alpha/node_modules/nested" >>"${STUB_DIR}/npm-ls-output"
  jq '.packages["node_modules/alpha/node_modules/nested"] = {"version": "3.0.0"}' package-lock.json >package-lock.json.new && mv package-lock.json.new package-lock.json
  run "${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'node_modules/alpha/node_modules/nested is 3.0.1 in node_modules but 3.0.0 in package-lock.json'* ]]
}

@test 'passes with a nested package that matches the lockfile' {
  mkdir -p node_modules/alpha/node_modules/nested
  echo '{"name":"nested","version":"3.0.0"}' >node_modules/alpha/node_modules/nested/package.json
  echo "${PROJECT_DIR}/node_modules/alpha/node_modules/nested" >>"${STUB_DIR}/npm-ls-output"
  jq '.packages["node_modules/alpha/node_modules/nested"] = {"version": "3.0.0"}' package-lock.json >package-lock.json.new && mv package-lock.json.new package-lock.json
  run "${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
  [[ "${status}" -eq 0 ]]
}

@test 'fails when package.json sets overrides' {
  jq '.overrides = {"alpha": "1.0.0"}' package.json >package.json.new && mv package.json.new package.json
  run "${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'overrides are ignored for bundled dependencies'* ]]
}

@test 'fails when npm ls reports problems' {
  NPM_LS_EXIT=1 run "${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'npm ls reported problems'* ]]
}

@test 'fails when npm ls lists no installed packages' {
  echo "${PROJECT_DIR}" >"${STUB_DIR}/npm-ls-output"
  run "${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
  [[ "${status}" -eq 1 ]]
  [[ "${output}" == *'No installed production dependencies found'* ]]
}
