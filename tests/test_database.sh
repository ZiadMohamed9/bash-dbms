#!/usr/bin/env bash
#
# Tests for engine/database.sh.
#
# Name validation itself is covered in test_validate.sh; here one invalid
# name per function is enough to prove the function runs the validation.

set -u

TESTS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname -- "$TESTS_DIR")"

# Create an isolated database directory for testing.
SHELLDB_DIR=$(mktemp -d)
trap 'rm -rf "$SHELLDB_DIR"' EXIT

source "$TESTS_DIR/helpers.sh"
source "$ROOT_DIR/lib/errors.sh"
source "$ROOT_DIR/lib/validate.sh"
source "$ROOT_DIR/engine/database.sh"

test_section "db_exists"
setup_test_db_dir
mkdir "$SHELLDB_DIR/db"

assert_status "$OK" "existing database" db_exists "db"
assert_status "$DB_DOES_NOT_EXIST" "missing database" db_exists "db2"
assert_status "$VALIDATE_EMPTY" "empty name" db_exists ""
# "../.." exists on disk, but lies outside SHELLDB_DIR.
assert_status "$VALIDATE_BAD_CHAR" "path traversal" db_exists "../.."

test_section "create_db"
setup_test_db_dir

assert_status "$OK" "create db1" create_db "db1"
assert_status 0 "db1 directory exists" test -d "$SHELLDB_DIR/db1"
assert_status "$DB_ALREADY_EXISTS" "create db1 again" create_db "db1"
assert_status "$VALIDATE_BAD_CHAR" "invalid name" create_db "db-1"

test_section "list_dbs"
setup_test_db_dir

assert_equals "$(list_dbs)" "" "no databases prints nothing"

mkdir "$SHELLDB_DIR/db10" "$SHELLDB_DIR/db20" "$SHELLDB_DIR/db30"
touch "$SHELLDB_DIR/notes.txt" "$SHELLDB_DIR/db10/records.txt"

# Exact match: also proves stray and nested files are left out.
assert_equals "$(list_dbs)" $'db10\ndb20\ndb30' "lists only databases"

test_summary
