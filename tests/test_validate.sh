#!/usr/bin/env bash
#
# Tests for validate_name (lib/validate.sh).
#
# Expectations come from the rule written at the top of lib/validate.sh,
# not from watching what the code happens to do. One case per kind of
# input; more cases of the same kind would hit the same check.

# An undefined constant must fail loudly instead of silently becoming "".
# (No `set -e`: these tests call code that is supposed to fail.)
set -u

TESTS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname -- "$TESTS_DIR")"

source "$TESTS_DIR/helpers.sh"
source "$ROOT_DIR/lib/errors.sh"
source "$ROOT_DIR/lib/validate.sh"

# expect_name CODE NAME
# Validate NAME and expect CODE. %q makes odd inputs (empty string,
# newlines) readable in the output.
expect_name() {
  local label
  printf -v label '%q' "$2"
  assert_status "$1" "$label" validate_name "$2"
}

name_63=$(printf 'a%.0s' {1..63})

test_section "Accepted names"
expect_name "$OK" "employees"
expect_name "$OK" "Company"
expect_name "$OK" "_tmp"
expect_name "$OK" "db_2"
expect_name "$OK" "$name_63" # exactly at the limit

test_section "Empty"
expect_name "$VALIDATE_EMPTY" ""
assert_status "$VALIDATE_EMPTY" "no argument at all" validate_name

test_section "Too long"
expect_name "$VALIDATE_TOO_LONG" "${name_63}a" # one over the limit
# Pins the check order: length is tested before characters.
expect_name "$VALIDATE_TOO_LONG" "${name_63}-"

test_section "Illegal characters"
expect_name "$VALIDATE_BAD_CHAR" "my db"
expect_name "$VALIDATE_BAD_CHAR" ".."   # path traversal
expect_name "$VALIDATE_BAD_CHAR" "../x" # path traversal
expect_name "$VALIDATE_BAD_CHAR" "a/b"
expect_name "$VALIDATE_BAD_CHAR" "-rf" # would look like an option to mkdir/rm
expect_name "$VALIDATE_BAD_CHAR" "*"   # glob
expect_name "$VALIDATE_BAD_CHAR" $'abc\n'
expect_name "$VALIDATE_BAD_CHAR" "café" # non-ASCII (LC_ALL=C handling)

test_section "First character"
expect_name "$VALIDATE_BAD_FIRST_CHAR" "2fast"
# Pins the check order: illegal characters win over a digit-first name.
expect_name "$VALIDATE_BAD_CHAR" "1-a"

test_section "validate_value"
assert_status "$OK" "int" validate_value int 42
assert_status "$OK" "negative int" validate_value int -7
assert_status "$OK" "15 digits" validate_value int 999999999999999
assert_status "$ROW_BAD_INT" "16 digits" validate_value int 1000000000000000
assert_status "$ROW_BAD_INT" "decimal" validate_value int 1.5
assert_status "$ROW_BAD_INT" "empty int" validate_value int ""
assert_status "$OK" "empty string" validate_value string ""
assert_status "$TABLE_BAD_TYPE" "unknown type" validate_value float 1

test_summary
