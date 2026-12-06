#!/usr/bin/env bash
# Tests for scripts/setup-tla2tools.sh. java, curl and shasum are stubbed: a
# file "hashes" to the pinned checksum only if it contains the word GOOD.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

SCRIPT="$ROOT/scripts/setup-tla2tools.sh"
LIBDIR_REL=".tlaplus-mcp/lib"
JAR_REL="$LIBDIR_REL/tla2tools-1.7.4.jar"

setup_stubs() {
  rm -f "$SB/bin/sha256sum"
  stub shasum 'f="${@: -1}"; if grep -q GOOD "$f"; then h='"$PINNED_SHA256"'; else h=deadbeef; fi; echo "$h  $f"'
  stub java 'echo "${JAVA_VERSION_OUT:-openjdk version \"17.0.9\" 2024-10-15}" >&2'
  stub curl 'out=""; while [[ $# -gt 0 ]]; do [[ "$1" == "-o" ]] && out="$2"; shift; done
echo "curl called" >>"$SB_LOG"
[[ ${CURL_CODE:-0} -ne 0 ]] && exit "$CURL_CODE"
printf "%s" "${CURL_CONTENT:-GOOD}" >"$out"'
}

run_setup() { # [VAR=value ...]
  sandbox_run SB_LOG="$SB/curl.log" "$@" bash "$SCRIPT"
}

leftovers() { ls -A "$SB/home/$LIBDIR_REL" 2>/dev/null | grep '^\.download' || true; }

test_downloads_and_installs_a_verified_jar() {
  setup_stubs
  run_setup
  assert_eq 0 "$CODE" "exit code"
  assert_file "$SB/home/$JAR_REL"
  assert_contains "$OUT" "Installed and verified" "message"
  assert_eq "" "$(leftovers)" "no temp files left behind"
}

test_already_installed_jar_is_left_alone_and_not_downloaded_again() {
  setup_stubs
  mkdir -p "$SB/home/$LIBDIR_REL"
  echo GOOD >"$SB/home/$JAR_REL"
  run_setup
  assert_eq 0 "$CODE" "exit code"
  assert_contains "$OUT" "already installed and verified" "message"
  assert_no_file "$SB/curl.log" "must not download"
}

test_existing_jar_with_wrong_checksum_is_not_overwritten() {
  setup_stubs
  mkdir -p "$SB/home/$LIBDIR_REL"
  echo "somebody's own build" >"$SB/home/$JAR_REL"
  run_setup
  assert_eq 1 "$CODE" "exit code"
  assert_contains "$ERR" "Left untouched" "message"
  assert_eq "somebody's own build" "$(cat "$SB/home/$JAR_REL")" "jar content"
  assert_no_file "$SB/curl.log" "must not download"
}

test_tampered_download_is_rejected_and_cleaned_up() {
  setup_stubs
  run_setup CURL_CONTENT=BAD
  assert_eq 1 "$CODE" "exit code"
  assert_contains "$ERR" "SHA-256 mismatch" "message"
  assert_no_file "$SB/home/$JAR_REL" "nothing installed"
  assert_eq "" "$(leftovers)" "no temp files left behind"
}

test_failed_download_installs_nothing_and_cleans_up() {
  setup_stubs
  run_setup CURL_CODE=6
  [[ $CODE -ne 0 ]] || fail "exit code should be non-zero"
  assert_no_file "$SB/home/$JAR_REL" "nothing installed"
  assert_eq "" "$(leftovers)" "no temp files left behind"
}

test_reports_java_17_as_fine() {
  setup_stubs
  run_setup
  assert_contains "$OUT" "Java: 17, OK" "message"
}

test_old_style_java_8_version_string_is_flagged() {
  setup_stubs
  run_setup 'JAVA_VERSION_OUT=java version "1.8.0_292"'
  assert_eq 0 "$CODE" "still installs the jar"
  assert_contains "$OUT" "JDK 11+ is required" "message"
}

test_missing_java_is_reported_but_the_jar_still_installs() {
  setup_stubs
  rm "$SB/bin/java"
  run_setup
  assert_eq 0 "$CODE" "exit code"
  assert_contains "$OUT" "Java: not found" "message"
  assert_file "$SB/home/$JAR_REL"
}

test_fails_clearly_without_a_home_directory() {
  setup_stubs
  set +e
  env -i PATH="$SB/bin" bash "$SCRIPT" >"$SB/o" 2>"$SB/e"
  local code=$?
  set -e
  [[ $code -ne 0 ]] || fail "should fail when HOME is unset"
  assert_no_file "$SB/curl.log" "must not download"
}

test_script_is_executable() {
  [[ -x "$SCRIPT" ]] || fail "setup script is not executable"
}

run_tests
