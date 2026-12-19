#!/usr/bin/env bash
#
# Minimal test helpers. Source this from a test_*.sh file.
#
# Each test file runs in its own process (see run.sh), so these counters are
# per file. run.sh combines the files through their exit codes.

TESTS_PASSED=0
TESTS_FAILED=0
CURRENT_SECTION=""
SECTION_FAILURES=()

# Print the result of the current section, if one is open.
print_section_result() {
  [[ -n "$CURRENT_SECTION" ]] || return 0

  if [[ "${#SECTION_FAILURES[@]}" -eq 0 ]]; then
    printf '  %-40s %s\n' "$CURRENT_SECTION" "PASSED"
  else
    printf '  %-40s %s\n' "$CURRENT_SECTION" "FAILED"
    printf '    - %s\n' "${SECTION_FAILURES[@]}"
  fi
}

# test_section TITLE
# Finishes the previous section and starts a new one.
test_section() {
  print_section_result

  CURRENT_SECTION=$1
  SECTION_FAILURES=()
}

# record_result PASSED FAILURE_MESSAGE
# PASSED is 0 for a pass; anything else records FAILURE_MESSAGE.
record_result() {
  if [[ "$1" -eq 0 ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    SECTION_FAILURES+=("$2")
  fi
}

# assert_status EXPECTED LABEL COMMAND [ARGS...]
# Runs COMMAND and compares its exit status with EXPECTED.
# Do not call this inside $( ) or a pipeline: the counters would be updated
# in a subshell and lost when it exits.
assert_status() {
  local expected=$1
  local label=$2
  shift 2

  "$@"
  local actual=$?

  [[ "$actual" -eq "$expected" ]]
  record_result $? "$label (expected status $expected, got $actual)"
}

# assert_equals ACTUAL EXPECTED LABEL
# Checks that ACTUAL is exactly EXPECTED.
assert_equals() {
  local passed=0
  local message

  [[ "$1" == "$2" ]] || passed=1
  printf -v message '%s (expected %q, got %q)' "$3" "$2" "$1"
  record_result "$passed" "$message"
}

# setup_test_db_dir
# Creates a clean database directory for the current test section.
setup_test_db_dir() {
  rm -rf "${SHELLDB_DIR:?}"
  mkdir -p "$SHELLDB_DIR"
}

# test_summary
# Finishes the final section, prints totals, and fails if any test failed
# or if no test ran at all.
test_summary() {
  print_section_result

  printf '\n%s: %d passed, %d failed\n' \
    "${0##*/}" "$TESTS_PASSED" "$TESTS_FAILED"

  [[ "$((TESTS_PASSED + TESTS_FAILED))" -gt 0 && "$TESTS_FAILED" -eq 0 ]]
}
