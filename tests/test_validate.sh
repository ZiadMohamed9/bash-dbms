#!/usr/bin/env bash
#
# Tests for validate_db_name (lib/validate.sh).
#
# Expectations come from the rule written at the top of lib/validate.sh,
# not from watching what the code happens to do.
#
# Requires these constants from lib/validate.sh:
#   VALIDATE_OK, VALIDATE_EMPTY, VALIDATE_TOO_LONG,
#   VALIDATE_BAD_CHAR, VALIDATE_BAD_FIRST_CHAR

# An undefined constant must fail loudly instead of silently becoming "".
# (No `set -e`: these tests call code that is supposed to fail.)
set -u

TESTS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname -- "$TESTS_DIR")"

source "$TESTS_DIR/helpers.sh"
source "$ROOT_DIR/lib/validate.sh"

# expect_name CODE NAME
# One case: validate NAME and expect CODE. %q makes odd inputs (empty string,
# newlines, tabs) readable in the output.
expect_name() {
  local expected=$1
  local name=$2
  local label

  printf -v label '%q' "$name"
  assert_status "$expected" "$label" validate_db_name "$name"
}

# repeat_char CHAR COUNT  -> prints CHAR repeated COUNT times
repeat_char() {
  local out
  printf -v out '%*s' "$2" ''
  printf '%s' "${out// /$1}"
}

name_63="$(repeat_char a 63)"
name_64="$(repeat_char a 64)"
name_200="$(repeat_char a 200)"
name_64_bad_tail="$(repeat_char a 63)-"

test_section "Accepted names"
expect_name "$VALIDATE_OK" "employees"
expect_name "$VALIDATE_OK" "Company" # uppercase is allowed by the current rule
expect_name "$VALIDATE_OK" "_tmp"
expect_name "$VALIDATE_OK" "_"
expect_name "$VALIDATE_OK" "a"
expect_name "$VALIDATE_OK" "db_2"
expect_name "$VALIDATE_OK" "a1"
expect_name "$VALIDATE_OK" "$name_63" # exactly at the limit

test_section "Empty"
expect_name "$VALIDATE_EMPTY" ""
assert_status "$VALIDATE_EMPTY" "no argument at all" validate_db_name

test_section "Too long"
expect_name "$VALIDATE_TOO_LONG" "$name_64" # one over the limit
expect_name "$VALIDATE_TOO_LONG" "$name_200"
# Pins the check order: length is tested before characters.
expect_name "$VALIDATE_TOO_LONG" "$name_64_bad_tail"

test_section "Illegal characters"
expect_name "$VALIDATE_BAD_CHAR" "my db"
expect_name "$VALIDATE_BAD_CHAR" " db"
expect_name "$VALIDATE_BAD_CHAR" "db "
expect_name "$VALIDATE_BAD_CHAR" "."
expect_name "$VALIDATE_BAD_CHAR" ".."
expect_name "$VALIDATE_BAD_CHAR" "../x" # path traversal
expect_name "$VALIDATE_BAD_CHAR" "../.."
expect_name "$VALIDATE_BAD_CHAR" "a/b"
expect_name "$VALIDATE_BAD_CHAR" "/"
expect_name "$VALIDATE_BAD_CHAR" "*"    # glob
expect_name "$VALIDATE_BAD_CHAR" "-rf"  # looks like a flag
expect_name "$VALIDATE_BAD_CHAR" ".hid" # would be invisible to ls/glob
expect_name "$VALIDATE_BAD_CHAR" "a-b"
expect_name "$VALIDATE_BAD_CHAR" "a.b"
expect_name "$VALIDATE_BAD_CHAR" 'a;b'
expect_name "$VALIDATE_BAD_CHAR" 'a$b'
expect_name "$VALIDATE_BAD_CHAR" '$(id)'
expect_name "$VALIDATE_BAD_CHAR" "a'b"
expect_name "$VALIDATE_BAD_CHAR" 'a"b'
expect_name "$VALIDATE_BAD_CHAR" $'abc\n' # trailing newline
expect_name "$VALIDATE_BAD_CHAR" $'abc\ndef'
expect_name "$VALIDATE_BAD_CHAR" $'\nabc'
expect_name "$VALIDATE_BAD_CHAR" $'a\tb'
expect_name "$VALIDATE_BAD_CHAR" "café" # non-ASCII
expect_name "$VALIDATE_BAD_CHAR" "قاعدة"

test_section "First character"
# Only digits can reach this check; every other bad first character
# (dot, dash, slash...) is already an illegal character above.
expect_name "$VALIDATE_BAD_FIRST_CHAR" "2fast"
expect_name "$VALIDATE_BAD_FIRST_CHAR" "0db"
expect_name "$VALIDATE_BAD_FIRST_CHAR" "9"
# Pins the check order: illegal characters win over a digit-first name.
expect_name "$VALIDATE_BAD_CHAR" "1-a"

test_summary
