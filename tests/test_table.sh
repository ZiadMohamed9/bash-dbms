#!/usr/bin/env bash
#
# Tests for engine/table.sh.
#
# Name validation itself is covered in test_validate.sh; here one invalid
# name is enough to prove a function runs the validation.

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
source "$ROOT_DIR/engine/table.sh"

test_section "Connection"
setup_test_db_dir
mkdir "$SHELLDB_DIR/shop"

assert_status "$DB_NOT_CONNECTED" "not connected" create_table users id:int
connect_db shop
assert_status "$OK" "connected" create_table users id:int
drop_db shop
assert_status "$DB_NOT_CONNECTED" "connected db was dropped" create_table users id:int
CURRENT_DB=ghost # simulates a database removed behind the app's back
assert_status "$DB_DOES_NOT_EXIST" "connected db is missing" create_table users id:int
disconnect_db

test_section "create_table"
setup_test_db_dir
mkdir "$SHELLDB_DIR/shop"
connect_db shop

assert_status "$OK" "create users" create_table users id:int name:string
assert_equals "$(jq -c . "$SHELLDB_DIR/shop/users.json")" \
  '{"columns":[{"name":"id","type":"int"},{"name":"name","type":"string"}],"rows":[]}' \
  "file holds columns in order and no rows"
assert_status "$TABLE_ALREADY_EXISTS" "create users again" create_table users id:int
assert_status "$VALIDATE_BAD_CHAR" "invalid table name" create_table "my-table" id:int
assert_status "$VALIDATE_BAD_CHAR" "path traversal" create_table "../x" id:int
assert_status "$TABLE_NO_COLUMNS" "no columns" create_table t1
assert_status "$VALIDATE_BAD_FIRST_CHAR" "invalid column name" create_table t1 1id:int
assert_status "$TABLE_BAD_TYPE" "unknown type" create_table t1 id:float
assert_status "$TABLE_BAD_TYPE" "missing type" create_table t1 id
assert_status "$TABLE_DUPLICATE_COLUMN" "duplicate column" create_table t1 id:int id:string
assert_equals "$(ls -A "$SHELLDB_DIR/shop")" "users.json" "failed creates leave no files"

test_section "table_exists"
assert_status "$OK" "existing table" table_exists users
assert_status "$TABLE_DOES_NOT_EXIST" "missing table" table_exists orders

test_section "list_tables"
setup_test_db_dir
mkdir "$SHELLDB_DIR/shop"

assert_equals "$(list_tables)" "" "no tables prints nothing"

create_table users id:int
create_table orders id:int
touch "$SHELLDB_DIR/shop/notes.txt"

assert_equals "$(list_tables)" $'orders\nusers' "lists only tables, sorted"

test_section "drop_table"
assert_status "$OK" "drop orders" drop_table orders
assert_status 0 "orders file is gone" test ! -e "$SHELLDB_DIR/shop/orders.json"
assert_equals "$(list_tables)" "users" "other tables are kept"
assert_status "$TABLE_DOES_NOT_EXIST" "drop orders again" drop_table orders
assert_status "$VALIDATE_BAD_CHAR" "path traversal" drop_table "../shop"

test_section "insert_row"
setup_test_db_dir
mkdir "$SHELLDB_DIR/shop"
create_table users id:int name:string age:int

assert_status "$OK" "insert a row" insert_row users 1 "Mohamed Mostafa" 30
assert_status "$OK" "empty string in a non-key column" insert_row users 2 "" 25
assert_equals "$(jq -c .rows "$SHELLDB_DIR/shop/users.json")" \
  '[{"id":1,"name":"Mohamed Mostafa","age":30},{"id":2,"name":"","age":25}]' \
  "rows are stored in order, ints as numbers"
assert_status "$ROW_VALUE_COUNT" "too few values" insert_row users 3 Omar
assert_status "$ROW_BAD_INT" "int column gets text" insert_row users 3 Omar abc
assert_status "$ROW_EMPTY_KEY" "empty primary key" insert_row users "" Omar 20
assert_status "$ROW_DUPLICATE_KEY" "duplicate primary key" insert_row users 1 Omar 20
insert_row users 7 Sara 22
assert_status "$ROW_DUPLICATE_KEY" "007 is the same key as 7" insert_row users 007 Omar 20
assert_status "$TABLE_DOES_NOT_EXIST" "missing table" insert_row orders 1
assert_equals "$(jq '.rows | length' "$SHELLDB_DIR/shop/users.json")" "3" \
  "rejected inserts add nothing"

disconnect_db

test_summary
