#!/usr/bin/env bash
set -euo pipefail

SCRIPTS_DIR="$(dirname "${BASH_SOURCE[0]}")"

"${SCRIPTS_DIR}/verify-bundled-dependencies.sh"
npm audit --omit=dev --audit-level=info

PACK_DIR="$(mktemp -d)"
trap 'rm -rf "${PACK_DIR}"' EXIT
TARBALL="$(npm pack --dry-run=false --json=false --loglevel=error --pack-destination "${PACK_DIR}" | tail -n 1)"
"${SCRIPTS_DIR}/verify-packed-tarball.sh" "${PACK_DIR}/${TARBALL}"
