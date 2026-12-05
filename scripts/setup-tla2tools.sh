#!/usr/bin/env bash
# Downloads the tla2tools.jar that tlaplus-mcp expects, verifying it before saving.
# Run only when the user asks (/tlaplus-workflow:setup). Keep the version and
# checksum in step with tlaplus-mcp's src/lib/java.ts and hooks/check-tla-syntax.sh.
set -euo pipefail

VERSION="1.7.4"
SHA256="936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88"
URL="https://github.com/tlaplus/tlaplus/releases/download/v$VERSION/tla2tools.jar"
DIR="$HOME/.tlaplus-mcp/lib"
JAR="$DIR/tla2tools-$VERSION.jar"

hash_of() {
  if command -v shasum &>/dev/null; then
    shasum -a 256 "$1" | cut -d' ' -f1
  else
    sha256sum "$1" | cut -d' ' -f1
  fi
}

check_java() {
  local version major
  if ! version="$(java -version 2>&1)"; then
    echo "Java: not found. Install JDK 11+ (macOS: brew install openjdk; Debian/Ubuntu: apt install default-jdk)."
    return
  fi
  major="$(echo "$version" | sed -nE 's/.*version "(1\.)?([0-9]+).*/\2/p' | head -1)"
  if [[ -n "$major" && "$major" -ge 11 ]]; then
    echo "Java: $major, OK"
  else
    echo "Java: JDK 11+ is required. Found: $(echo "$version" | head -1)"
  fi
}

check_java

if [[ -f "$JAR" ]]; then
  if [[ "$(hash_of "$JAR")" == "$SHA256" ]]; then
    echo "tla2tools.jar v$VERSION: already installed and verified at $JAR"
    exit 0
  fi
  echo "$JAR exists but its SHA-256 does not match v$VERSION. Left untouched: move or delete it, then run setup again." >&2
  exit 1
fi

echo "Downloading $URL"
echo "Destination: $JAR"
mkdir -p "$DIR"
TMP="$(mktemp "$DIR/.download.XXXXXX")"
trap 'rm -f "$TMP"' EXIT

curl -fsSL --max-time 120 -o "$TMP" "$URL"

ACTUAL="$(hash_of "$TMP")"
if [[ "$ACTUAL" != "$SHA256" ]]; then
  echo "SHA-256 mismatch, nothing installed. Expected $SHA256, got $ACTUAL" >&2
  exit 1
fi

mv "$TMP" "$JAR"
echo "Installed and verified: $JAR"
