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
assert_status "$OK" "drop existing table" drop_table users
assert_status "$TABLE_DOES_NOT_EXIST" "dropped table no longer exists" table_exists users
assert_status "$TABLE_DOES_NOT_EXIST" "drop missing table" drop_table users
assert_status "$VALIDATE_BAD_CHAR" "invalid table name" drop_table "../x"
assert_status "$OK" "other tables remain" table_exists orders

disconnect_db
assert_status "$DB_NOT_CONNECTED" "drop while disconnected" drop_table orders

test_section "table_columns"
setup_test_db_dir
mkdir "$SHELLDB_DIR/shop"
connect_db shop
create_table users id:int name:string

assert_equals "$(table_columns users)" $'id:int\nname:string' "prints columns as name:type in order"
assert_status "$TABLE_DOES_NOT_EXIST" "missing table" table_columns orders

test_section "insert_row"
assert_status "$OK" "insert valid row" insert_row users 1 "Alice"
assert_equals "$(jq -c '.rows' "$SHELLDB_DIR/shop/users.json")" \
  '[{"id":1,"name":"Alice"}]' \
  "stores int as number and string as string"
assert_status "$OK" "insert row with negative int and special chars" insert_row users -5 'Bob "The Builder"'
assert_status "$OK" "insert row with empty non-pk string" insert_row users 2 ""
assert_status "$ROW_DUPLICATE_PK" "duplicate primary key" insert_row users 1 "Charlie"
assert_status "$ROW_EMPTY_PK" "empty primary key" insert_row users "" "Nobody"
assert_status "$ROW_TYPE_MISMATCH" "non-int value for int column" insert_row users abc "Eve"
assert_status "$ROW_WRONG_VALUE_COUNT" "too few values" insert_row users 3
assert_status "$ROW_WRONG_VALUE_COUNT" "too many values" insert_row users 3 "Eve" extra
assert_status "$TABLE_DOES_NOT_EXIST" "missing table" insert_row orders 1 "x"
assert_status "$VALIDATE_BAD_CHAR" "invalid table name" insert_row "../x" 1 "x"

create_table tags code:string label:string
assert_status "$OK" "insert string pk row" insert_row tags "a1" "Alpha"
assert_status "$ROW_DUPLICATE_PK" "duplicate string pk" insert_row tags "a1" "Beta"
assert_status "$ROW_EMPTY_PK" "empty string pk" insert_row tags "" "Empty"

create_table flags id:int a:string b:string
for value in -hello -n -x -- --args; do
  id=$((${id:-0} + 1))
  assert_status "$OK" "insert value $value" insert_row flags "$id" "$value" "after"
  assert_equals "$(jq -r --argjson id "$id" '.rows[] | select(.id == $id) | "\(.a)|\(.b)"' \
    "$SHELLDB_DIR/shop/flags.json")" "$value|after" "value $value is stored as typed"
done

test_section "check_value and column_type"
assert_status "$OK" "unused key" check_value users 0 8
assert_status "$ROW_DUPLICATE_PK" "used key" check_value users 0 1
assert_status "$ROW_EMPTY_PK" "empty key" check_value users 0 ""
assert_status "$ROW_TYPE_MISMATCH" "text for int" check_value users 0 abc
assert_equals "$(column_type users name)" "string" "prints the column type"
assert_status "$ROW_UNKNOWN_COLUMN" "unknown column" column_type users age

disconnect_db
assert_status "$DB_NOT_CONNECTED" "insert while disconnected" insert_row users 9 "Ghost"

test_section "select_rows"
setup_test_db_dir
mkdir "$SHELLDB_DIR/shop"
connect_db shop
create_table users id:int name:string

assert_equals "$(select_rows users)" $'id\tname' "empty table prints header only"

insert_row users 1 "Alice"
insert_row users 2 "Bob"
insert_row users 3 "Alice"

assert_equals "$(select_rows users)" $'id\tname\n1\tAlice\n2\tBob\n3\tAlice' \
  "select all prints header and rows in order"
assert_equals "$(select_rows users id 2)" $'id\tname\n2\tBob' \
  "filter by int column"
assert_equals "$(select_rows users name Alice)" $'id\tname\n1\tAlice\n3\tAlice' \
  "filter by string column"
assert_equals "$(select_rows users id 99)" $'id\tname' \
  "filter with no matches prints header only"
assert_status "$ROW_UNKNOWN_COLUMN" "filter on unknown column" select_rows users age 20
assert_status "$ROW_TYPE_MISMATCH" "non-int filter for int column" select_rows users id abc
assert_status "$TABLE_DOES_NOT_EXIST" "missing table" select_rows orders
assert_status "$VALIDATE_BAD_CHAR" "invalid table name" select_rows "../x"

create_table paths id:int path:string
insert_row paths 1 'C:\dir'
assert_equals "$(select_rows paths)" $'id\tpath\n1\tC:\\dir' "backslashes are not doubled"
printf 'not json' >"$SHELLDB_DIR/shop/paths.json"
select_rows paths >/dev/null 2>&1
assert_equals "$([[ $? -ne 0 ]] && echo failed)" "failed" "a broken table file is an error"

disconnect_db
assert_status "$DB_NOT_CONNECTED" "select while disconnected" select_rows users

test_section "delete_row"
setup_test_db_dir
mkdir "$SHELLDB_DIR/shop"
connect_db shop
create_table users id:int name:string
for row in "1 Alice" "2 Bob" "3 Carol"; do insert_row users $row; done

assert_status "$OK" "delete by key" delete_row users 02
assert_equals "$(select_rows users)" $'id\tname\n1\tAlice\n3\tCarol' \
  "02 deletes only id 2, other rows keep their order"
assert_status "$OK" "no row with that key" delete_row users 99
assert_equals "$(select_rows users)" $'id\tname\n1\tAlice\n3\tCarol' "a missing key changes nothing"
assert_status "$ROW_TYPE_MISMATCH" "non-int key" delete_row users abc
assert_status 1 "key is required" delete_row users
assert_equals "$(ls -A "$SHELLDB_DIR/shop")" "users.json" "no temp file left behind"
assert_status "$TABLE_DOES_NOT_EXIST" "missing table" delete_row orders 1

create_table tags code:string label:string
insert_row tags a "first"
insert_row tags b "second"
assert_status "$OK" "delete by string key" delete_row tags a
assert_equals "$(select_rows tags)" $'code\tlabel\nb\tsecond' "only that row is deleted"

disconnect_db
assert_status "$DB_NOT_CONNECTED" "delete while disconnected" delete_row users 1

test_section "update_row"
setup_test_db_dir
mkdir "$SHELLDB_DIR/shop"
connect_db shop
create_table users id:int name:string age:int
for row in "1 Alice 30" "2 Bob 25" "3 Carol 40"; do insert_row users $row; done

assert_status "$OK" "set a string" update_row users 002 name Bobby
assert_status "$OK" "set an int" update_row users 3 age 41
assert_equals "$(select_rows users)" $'id\tname\tage\n1\tAlice\t30\n2\tBobby\t25\n3\tCarol\t41' \
  "only the row with that key changes, rows keep their order"
assert_status "$OK" "no row with that key" update_row users 99 name X
assert_status "$OK" "a row may keep its own key" update_row users 1 id 1
assert_status "$OK" "set a free key" update_row users 1 id 7
assert_equals "$(select_rows users id 7)" $'id\tname\tage\n7\tAlice\t30' "key changed"
assert_status "$ROW_DUPLICATE_PK" "set a key another row uses" update_row users 7 id 2
assert_status "$ROW_EMPTY_PK" "set an empty key" update_row users 7 id ""
assert_status "$ROW_TYPE_MISMATCH" "non-int value for int column" update_row users 7 age abc
assert_status "$ROW_TYPE_MISMATCH" "non-int key" update_row users abc name X
assert_status "$ROW_UNKNOWN_COLUMN" "unknown column" update_row users 7 email x
assert_equals "$(select_rows users)" $'id\tname\tage\n7\tAlice\t30\n2\tBobby\t25\n3\tCarol\t41' \
  "failed updates change nothing"
assert_status "$TABLE_DOES_NOT_EXIST" "missing table" update_row orders 1 name x

disconnect_db
assert_status "$DB_NOT_CONNECTED" "update while disconnected" update_row users 1 name x

test_summary
