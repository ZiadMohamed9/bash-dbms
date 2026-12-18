#!/usr/bin/env bash
#
# Minimal test helpers. Source this from a test_*.sh file.
#
# Each test file runs in its own process (see run.sh), so these counters are
# per file. run.sh combines the files through their exit codes.

TESTS_PASSED=0
TESTS_FAILED=0
SECTION_TESTS=0
SECTION_FAILED=0
CURRENT_SECTION=""
SECTION_FAILURES=()

# print the test section result
print_test_section_result() {
  if [[ -n "$CURRENT_SECTION" ]]; then
    if [[ "$SECTION_TESTS" -eq 0 ]]; then
      printf '  %-40s %s\n' "$CURRENT_SECTION" "SKIPPED"
    elif [[ "$SECTION_FAILED" -eq 0 ]]; then
      printf '  %-40s %s\n' "$CURRENT_SECTION" "PASSED"
    else
      printf '  %-40s %s\n' "$CURRENT_SECTION" "FAILED"
      for failure in "${SECTION_FAILURES[@]}"; do
        printf '    - %s\n' "$failure"
      done
    fi
  fi
}

# test_section TITLE
# Finishes the previous section and starts a new one.
test_section() {
  print_test_section_result

  CURRENT_SECTION=$1
  SECTION_TESTS=0
  SECTION_FAILED=0
  SECTION_FAILURES=()
}

# assert_status EXPECTED LABEL COMMAND [ARGS...]
#
# Runs COMMAND and compares its exit status with EXPECTED.
# Do not call this inside $( ) or a pipeline: the counters would be updated
# in a subshell and lost when it exits.
assert_status() {
  local expected=$1
  local label=$2
  shift 2

  "$@"
  local actual=$?

  SECTION_TESTS=$((SECTION_TESTS + 1))

  if [[ "$actual" -eq "$expected" ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    SECTION_FAILED=1
    SECTION_FAILURES+=("$label (expected $expected, got $actual)")
  fi
}

# test_summary
# Finishes the final section and prints totals.
test_summary() {
  print_test_section_result # for the final section

  local total=$((TESTS_PASSED + TESTS_FAILED))

  printf '\n%s: %d passed, %d failed\n' \
    "${0##*/}" "$TESTS_PASSED" "$TESTS_FAILED"

  [[ "$total" -gt 0 && "$TESTS_FAILED" -eq 0 ]]
}
