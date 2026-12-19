#!/usr/bin/env bash
#
# Tests for lib/errors.sh: the codes themselves and error_message.
#

set -u

TESTS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname -- "$TESTS_DIR")"
ERRORS_FILE="$ROOT_DIR/lib/errors.sh"

source "$TESTS_DIR/helpers.sh"
source "$ERRORS_FILE"

# Every `readonly NAME=NUMBER` line in errors.sh, so a code added later is
# checked automatically without editing this test.
mapfile -t code_names < <(sed -nE 's/^readonly ([A-Z_]+)=[0-9]+$/\1/p' "$ERRORS_FILE")

test_section "Codes"
assert_status 0 "errors.sh defines codes" test "${#code_names[@]}" -gt 0

duplicates=$(for name in "${code_names[@]}"; do echo "${!name}"; done | sort | uniq -d)
assert_equals "$duplicates" "" "no two codes share a number"

for name in "${code_names[@]}"; do
  assert_status 0 "$name is not the generic failure code 1" test "${!name}" -ne 1
done

test_section "error_message"
for name in "${code_names[@]}"; do
  code=${!name}
  assert_status 0 "$name has its own message" \
    test "$(error_message "$code")" != "Unexpected error (code $code)."
done

assert_equals "$(error_message "$VALIDATE_EMPTY" Table)" \
  "Table name cannot be empty." "subject replaces 'Database'"
assert_equals "$(error_message 99)" \
  "Unexpected error (code 99)." "unknown code shows its number"

test_summary
