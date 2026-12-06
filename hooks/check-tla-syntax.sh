#!/usr/bin/env bash
# Post-write hook: run SANY syntax check on .tla files.
# Uses the same tla2tools.jar as the tlaplus-mcp server.
#
# Claude only sees a PostToolUse hook's output when it exits 2 with the text on
# stderr. SANY exits 255 on a parse error but 0 on a semantic error (it prints
# "*** Errors: n" on stdout), so errors are detected from SANY's output.

INPUT=$(cat)
if ! command -v jq &>/dev/null; then
  echo "SANY syntax check skipped: jq not found on PATH" >&2
  exit 0
fi
FILE_PATH=$(echo "$INPUT" | jq -r '.tool_input.file_path // empty' 2>/dev/null)
[[ "$FILE_PATH" == *.tla ]] || exit 0

# Check Java is available
if ! command -v java &>/dev/null; then
  echo "SANY syntax check skipped: Java not found on PATH (JDK 11+ required)" >&2
  exit 0
fi

# Use the same jar as tlaplus-mcp. Never downloads. Keep the version and checksum
# in step with tlaplus-mcp's src/lib/java.ts. TLC_JAR_PATH and TLC_JAR_SHA256 are
# only seen here if the shell exports them, not if set in the MCP server config.
VERSION="1.7.4"
PINNED_SHA256="936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88"
JAR="${TLC_JAR_PATH:-$HOME/.tlaplus-mcp/lib/tla2tools-$VERSION.jar}"
EXPECTED="$PINNED_SHA256"
if [[ -n "$TLC_JAR_PATH" && -n "$TLC_JAR_SHA256" ]]; then
  EXPECTED="$(echo "$TLC_JAR_SHA256" | tr '[:upper:]' '[:lower:]')"
fi

if [[ ! -f "$JAR" ]]; then
  echo "SANY syntax check skipped: $JAR not found. Run /tlaplus-workflow:setup, or see the plugin README." >&2
  exit 0
fi

if command -v shasum &>/dev/null; then
  ACTUAL="$(shasum -a 256 "$JAR" | cut -d' ' -f1)"
else
  ACTUAL="$(sha256sum "$JAR" | cut -d' ' -f1)"
fi
if [[ "$ACTUAL" != "$EXPECTED" ]]; then
  echo "SANY syntax check skipped: SHA-256 mismatch for $JAR" >&2
  exit 0
fi

SANY_OUT="$(java -cp "$JAR" tla2sany.SANY "$FILE_PATH" 2>&1)"
SANY_CODE=$?
if [[ $SANY_CODE -ne 0 ]] || grep -qE '\*\*\*Parse Error|Semantic errors:|\*\*\* Errors:|Fatal errors while parsing' <<<"$SANY_OUT"; then
  echo "SANY found errors in $FILE_PATH:" >&2
  echo "$SANY_OUT" >&2
  exit 2
fi
