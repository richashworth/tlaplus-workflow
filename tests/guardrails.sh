#!/usr/bin/env bash
# The skill and the agents that call MCP tools must tell the user what to do
# when the tlaplus MCP server never started, instead of falling back to Bash.
# This guidance was once dropped by accident (commit 06a6001), so check for it.
#
# The Node.js version they name is compared with tlaplus-mcp's package.json
# engines when the sibling checkout is present (MCP_DIR, default ../tlaplus-mcp);
# that part skips without it unless MCP_REQUIRED=1.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

MCP_DIR="${MCP_DIR:-$ROOT/../tlaplus-mcp}"
PROMPTS="skills/tlaplus-workflow/SKILL.md agents/verifier.md agents/specifier.md"

test_prompts_handle_a_missing_mcp_server() {
  local f text
  for f in $PROMPTS; do
    text="$(cat "$ROOT/$f")"
    assert_contains "$text" "MCP server did not start" "$f: no guidance for a missing MCP server"
    assert_contains "$text" '`/mcp`' "$f: does not point the user to /mcp"
  done
}

test_prompts_still_forbid_a_bash_fallback() {
  local f
  for f in $PROMPTS; do
    grep -qiE 'never (use|run) [^.]*bash|via bash' "$ROOT/$f" ||
      fail "$f: no rule against running the toolchain via Bash"
  done
}

test_node_version_matches_the_server() {
  if [[ ! -f "$MCP_DIR/package.json" ]]; then
    if [[ "${MCP_REQUIRED:-0}" == 1 ]]; then
      fail "tlaplus-mcp not found at $MCP_DIR"
    else
      echo "  skip $CURRENT: tlaplus-mcp not found at $MCP_DIR"
    fi
    return 0
  fi
  local want f text
  # ">=22.12" -> "22.12"
  want="$(jq -r .engines.node "$MCP_DIR/package.json" | sed -E 's/^>=//')"
  [[ -n "$want" && "$want" != null ]] || fail "could not read engines.node"
  for f in $PROMPTS README.md; do
    text="$(cat "$ROOT/$f")"
    assert_contains "$text" "Node.js $want+" "$f: Node.js version vs tlaplus-mcp engines"
  done
}

run_tests
