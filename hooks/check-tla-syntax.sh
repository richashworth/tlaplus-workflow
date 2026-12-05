#!/usr/bin/env bash
# Post-write hook: run SANY syntax check on .tla files.
# Uses the same tla2tools.jar as the tlaplus-mcp server.

INPUT=$(cat)
FILE_PATH=$(echo "$INPUT" | jq -r '.tool_input.file_path // empty')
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
  echo "SANY syntax check skipped: $JAR not found. See the plugin README for how to get tla2tools.jar v$VERSION." >&2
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

java -cp "$JAR" tla2sany.SANY "$FILE_PATH" 2>&1
