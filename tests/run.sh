#!/usr/bin/env bash
# Runs every test. Needs bash, coreutils and jq; the drift check also needs node.
#
#   tests/run.sh
#
# pins.sh and schema-drift.mjs compare against the sibling tlaplus-mcp checkout
# (MCP_DIR, default ../tlaplus-mcp; the drift check needs it built with
# `npm run build`). They skip when it is missing unless MCP_REQUIRED=1.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

status=0
for t in hook.sh setup.sh pins.sh guardrails.sh; do
  echo "== $t"
  bash "./$t" || status=1
done

echo "== schema-drift.mjs"
if command -v node >/dev/null; then
  node ./schema-drift.mjs || status=1
else
  echo "skip: node not found"
fi

exit $status
