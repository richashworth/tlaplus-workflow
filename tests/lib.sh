#!/usr/bin/env bash
# Tiny test helpers. No dependencies beyond bash and coreutils.
#
# Each test file sources this, defines functions named test_*, and calls
# run_tests. Every test runs in a fresh sandbox: a fake $HOME and a $SB/bin
# directory that is the ONLY thing on PATH, holding stubs and symlinks to the
# few real commands a script is allowed to see. Leaving a command out (jq,
# java...) simulates it being missing.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
CURRENT=""

# The hash the scripts pin. Stubs answer with it for "good" files.
PINNED_SHA256="936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88"

fail() {
  echo "  FAIL: $CURRENT: $*" >&2
  touch "$SB/.failed"
}

assert_eq() { # expected actual message
  [[ "$1" == "$2" ]] || fail "$3 (expected '$1', got '$2')"
}

assert_contains() { # haystack needle message
  [[ "$1" == *"$2"* ]] || fail "$3 (expected to contain '$2', got: $1)"
}

assert_not_contains() { # haystack needle message
  [[ "$1" != *"$2"* ]] || fail "$3 (did not expect '$2', got: $1)"
}

assert_file() { [[ -f "$1" ]] || fail "${2:-expected file $1}"; }
assert_no_file() { [[ ! -e "$1" ]] || fail "${2:-did not expect $1}"; }

# Real commands to expose inside the sandbox (those that exist on this machine).
real_cmds="bash env cat cut tr sed head mktemp mkdir mv rm dirname basename grep sha256sum shasum"

new_sandbox() {
  SB="$(mktemp -d)"
  mkdir -p "$SB/bin" "$SB/home"
  local c p
  for c in $real_cmds ${EXTRA_CMDS:-}; do
    p="$(command -v "$c" 2>/dev/null || true)"
    [[ -n "$p" && "$p" == /* ]] && ln -sf "$p" "$SB/bin/$c"
  done
}

# Make a stub command: stub NAME 'script body' (runs under bash, args in "$@").
stub() {
  # Remove first: $SB/bin/$1 may be a symlink to the real command, and writing
  # through it would overwrite that binary.
  rm -f "$SB/bin/$1"
  printf '#!/usr/bin/env bash\n%s\n' "$2" >"$SB/bin/$1"
  chmod +x "$SB/bin/$1"
}

# Run a command inside the sandbox. Sets OUT, ERR and CODE.
sandbox_run() {
  local o e
  o="$(mktemp)"
  e="$(mktemp)"
  set +e
  env -i PATH="$SB/bin" HOME="$SB/home" "$@" >"$o" 2>"$e"
  CODE=$?
  set -e
  OUT="$(cat "$o")"
  ERR="$(cat "$e")"
  rm -f "$o" "$e"
}

run_tests() {
  local t
  for t in $(declare -F | awk '{print $3}' | grep '^test_'); do
    CURRENT="$t"
    new_sandbox
    # A failed assertion leaves $SB/.failed; a command that dies unexpectedly
    # (set -e inside the test) also counts as a failure.
    "$t" || touch "$SB/.failed"
    local failed=0
    [[ -e "$SB/.failed" ]] && failed=1
    rm -rf "$SB"
    if [[ $failed -eq 0 ]]; then
      PASS=$((PASS + 1))
      echo "  ok   $t"
    else
      FAIL=$((FAIL + 1))
    fi
  done
  echo "$(basename "$0"): $PASS passed, $FAIL failed"
  [[ $FAIL -eq 0 ]]
}
