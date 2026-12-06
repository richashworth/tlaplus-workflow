#!/usr/bin/env bash
# Tests for hooks/check-tla-syntax.sh. Java is stubbed; see tests/lib.sh.
#
# Claude Code only shows a PostToolUse hook's output to the model when it exits
# 2 with the text on stderr. SANY itself exits 255 on a parse error and 0 on a
# semantic error (printing "*** Errors: n" on stdout), so the hook has to read
# SANY's output rather than trust its exit code.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

HOOK="$ROOT/hooks/check-tla-syntax.sh"
EXTRA_CMDS="jq"

sha_of() {
  if command -v sha256sum >/dev/null; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi
}

# A jar the hook will accept (via the TLC_JAR_PATH + TLC_JAR_SHA256 override)
# and a java stub that records its arguments.
setup_java() { # exit-code stdout
  echo "not really a jar" >"$SB/fake.jar"
  JAR_SHA="$(sha_of "$SB/fake.jar")"
  stub java "printf '%s\n' \"\$@\" >\"$SB/java.args\"; printf '%s' \"\$JAVA_OUT\"; exit \${JAVA_CODE:-0}"
}

# Run the hook for FILE with SANY printing OUTPUT and exiting CODE.
run_hook() { # file sany-exit sany-output
  printf '{"tool_input":{"file_path":"%s"}}' "$1" >"$SB/in.json"
  sandbox_run TLC_JAR_PATH="$SB/fake.jar" TLC_JAR_SHA256="$JAR_SHA" \
    JAVA_CODE="$2" JAVA_OUT="$3" bash "$HOOK" <"$SB/in.json"
}

test_ignores_files_that_are_not_tla() {
  setup_java
  run_hook "/p/notes.md" 0 ""
  assert_eq 0 "$CODE" "exit code"
  assert_no_file "$SB/java.args" "SANY must not run"
}

test_valid_spec_is_silent_and_passes() {
  setup_java
  run_hook "/p/Spec.tla" 0 "Semantic processing of module Spec"
  assert_eq 0 "$CODE" "exit code"
  assert_eq "" "$ERR" "stderr"
  assert_contains "$(cat "$SB/java.args")" "tla2sany.SANY" "runs SANY"
  assert_contains "$(cat "$SB/java.args")" "/p/Spec.tla" "checks the edited file"
}

test_parse_error_is_reported_to_claude() {
  setup_java
  run_hook "/p/Spec.tla" 255 $'***Parse Error***\nEncountered "====" at line 5'
  assert_eq 2 "$CODE" "exit 2 is the only code whose stderr reaches Claude"
  assert_contains "$ERR" "Parse Error" "SANY output on stderr"
}

test_semantic_error_is_reported_even_though_sany_exits_zero() {
  setup_java
  run_hook "/p/Spec.tla" 0 $'Semantic errors:\n\n*** Errors: 1\n\nUnknown operator: `Undefined\x27.'
  assert_eq 2 "$CODE" "exit code"
  assert_contains "$ERR" "Unknown operator" "SANY output on stderr"
}

test_path_with_spaces_reaches_sany_intact() {
  setup_java
  run_hook "/my specs/Spec One.tla" 0 ""
  assert_contains "$(cat "$SB/java.args")" "/my specs/Spec One.tla" "argument"
}

test_missing_jq_is_reported_not_silent() {
  setup_java
  rm "$SB/bin/jq"
  run_hook "/p/Spec.tla" 255 "***Parse Error***"
  assert_eq 0 "$CODE" "cannot check, so do not block"
  assert_contains "$ERR" "jq not found" "says why the check was skipped"
  assert_not_contains "$ERR" "command not found" "no raw shell error"
  assert_no_file "$SB/java.args"
}

test_missing_java_is_skipped_with_a_message() {
  setup_java
  rm "$SB/bin/java"
  run_hook "/p/Spec.tla" 0 ""
  assert_eq 0 "$CODE" "exit code"
  assert_contains "$ERR" "Java not found" "message"
}

test_missing_jar_is_skipped_with_a_message() {
  setup_java
  rm "$SB/fake.jar"
  run_hook "/p/Spec.tla" 0 ""
  assert_eq 0 "$CODE" "exit code"
  assert_contains "$ERR" "not found" "message"
  assert_contains "$ERR" "/tlaplus-workflow:setup" "says how to fix it"
  assert_no_file "$SB/java.args"
}

test_checksum_mismatch_is_skipped_with_a_message() {
  setup_java
  JAR_SHA="$(printf 'x%.0s' {1..64})"
  run_hook "/p/Spec.tla" 0 ""
  assert_eq 0 "$CODE" "exit code"
  assert_contains "$ERR" "SHA-256 mismatch" "message"
  assert_no_file "$SB/java.args"
}

test_custom_jar_without_a_checksum_is_rejected() {
  setup_java
  printf '{"tool_input":{"file_path":"/p/Spec.tla"}}' >"$SB/in.json"
  sandbox_run TLC_JAR_PATH="$SB/fake.jar" bash "$HOOK" <"$SB/in.json"
  assert_eq 0 "$CODE" "exit code"
  assert_contains "$ERR" "SHA-256 mismatch" "needs TLC_JAR_SHA256 as well"
}

test_malformed_input_does_not_crash() {
  setup_java
  echo "not json" >"$SB/in.json"
  sandbox_run TLC_JAR_PATH="$SB/fake.jar" TLC_JAR_SHA256="$JAR_SHA" bash "$HOOK" <"$SB/in.json"
  assert_eq 0 "$CODE" "exit code"
  assert_no_file "$SB/java.args"
}

test_registration_points_at_an_executable_script() {
  jq -e '.hooks.PostToolUse[0].matcher == "Write|Edit"' "$ROOT/hooks/hooks.json" >/dev/null \
    || fail "hooks.json matcher"
  [[ -x "$HOOK" ]] || fail "hook script is not executable"
  assert_contains "$(jq -r '.hooks.PostToolUse[0].hooks[0].command' "$ROOT/hooks/hooks.json")" \
    'hooks/check-tla-syntax.sh' "command"
}

run_tests
