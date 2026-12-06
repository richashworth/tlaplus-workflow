#!/usr/bin/env bash
# The jar version and checksum are written in three places that must change
# together (see CLAUDE.md), and .mcp.json pins the server's minor version.
#
# These checks need the sibling tlaplus-mcp checkout: MCP_DIR, default
# ../tlaplus-mcp. If it is missing they are skipped, unless MCP_REQUIRED=1
# (CI sets it).
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

MCP_DIR="${MCP_DIR:-$ROOT/../tlaplus-mcp}"

# value_of FILE REGEX: first capture group of the first match.
value_of() { sed -nE "s/$2/\\1/p" "$1" | head -1; }

need_mcp() {
  if [[ ! -f "$MCP_DIR/src/lib/java.ts" ]]; then
    if [[ "${MCP_REQUIRED:-0}" == 1 ]]; then
      fail "tlaplus-mcp not found at $MCP_DIR"
    else
      echo "  skip $CURRENT: tlaplus-mcp not found at $MCP_DIR"
    fi
    return 1
  fi
}

test_jar_version_is_the_same_everywhere() {
  need_mcp || return 0
  local hook setup mcp
  hook="$(value_of "$ROOT/hooks/check-tla-syntax.sh" '^VERSION="([^"]+)".*')"
  setup="$(value_of "$ROOT/scripts/setup-tla2tools.sh" '^VERSION="([^"]+)".*')"
  mcp="$(value_of "$MCP_DIR/src/lib/java.ts" '.*TLAPLUS_VERSION = "([^"]+)".*')"
  [[ -n "$hook" && -n "$setup" && -n "$mcp" ]] || fail "could not read a version (hook='$hook' setup='$setup' mcp='$mcp')"
  assert_eq "$mcp" "$hook" "hook version vs tlaplus-mcp"
  assert_eq "$mcp" "$setup" "setup script version vs tlaplus-mcp"
}

test_jar_checksum_is_the_same_everywhere() {
  need_mcp || return 0
  local hook setup mcp
  hook="$(value_of "$ROOT/hooks/check-tla-syntax.sh" '^PINNED_SHA256="([0-9a-f]{64})".*')"
  setup="$(value_of "$ROOT/scripts/setup-tla2tools.sh" '^SHA256="([0-9a-f]{64})".*')"
  mcp="$(grep -A1 'EXPECTED_SHA256' "$MCP_DIR/src/lib/java.ts" | grep -o '[0-9a-f]\{64\}' | head -1)"
  [[ -n "$hook" && -n "$setup" && -n "$mcp" ]] || fail "could not read a checksum (hook='$hook' setup='$setup' mcp='$mcp')"
  assert_eq "$mcp" "$hook" "hook checksum vs tlaplus-mcp"
  assert_eq "$mcp" "$setup" "setup script checksum vs tlaplus-mcp"
}

test_test_helper_uses_the_pinned_checksum() {
  # tests/lib.sh stubs shasum with this value; keep it in step too.
  assert_eq "$(value_of "$ROOT/scripts/setup-tla2tools.sh" '^SHA256="([0-9a-f]{64})".*')" \
    "$PINNED_SHA256" "tests/lib.sh PINNED_SHA256"
}

test_mcp_json_pin_accepts_the_current_server_minor() {
  need_mcp || return 0
  local pin version
  pin="$(jq -r '.mcpServers.tlaplus.args[] | select(startswith("@richashworth/tlaplus-mcp"))' "$ROOT/.mcp.json")"
  version="$(jq -r .version "$MCP_DIR/package.json")"
  # "@richashworth/tlaplus-mcp@~0.4.0" accepts 0.4.x
  local range="${pin##*@}" want major_minor
  major_minor="${version%.*}"
  want="${range#\~}"
  assert_eq "${major_minor}" "${want%.*}" ".mcp.json range ($range) vs server $version"
}

run_tests
