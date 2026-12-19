#!/usr/bin/env bash
#
# Tests for lib/format.sh.
#

set -u

TESTS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname -- "$TESTS_DIR")"

source "$TESTS_DIR/helpers.sh"
source "$ROOT_DIR/lib/format.sh"

test_section "print_rows"

assert_equals "$(printf '' | print_rows)" "" "no input prints nothing"

expected='+----+-----------------+-----+
| id | name            | age |
+----+-----------------+-----+
| 1  | Mohamed Mostafa | 30  |
| 2  |                 | 25  |
+----+-----------------+-----+'
assert_equals "$(printf 'id\tname\tage\n1\tMohamed Mostafa\t30\n2\t\t25\n' | print_rows)" \
  "$expected" "boxed table; an empty value keeps its column"

expected='+----+------+
| id | name |
+----+------+'
assert_equals "$(printf 'id\tname\n' | print_rows)" "$expected" "header only"

test_summary
