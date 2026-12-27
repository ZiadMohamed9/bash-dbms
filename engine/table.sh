#!/usr/bin/env bash

#
# Table operations on the connected database (CURRENT_DB, set by connect_db
# in engine/database.sh). This file only reads CURRENT_DB, never sets it.
#
# Each table is one JSON file, databases/<db>/<table>.json:
#
#   {
#     "columns": [ { "name": "id", "type": "int" }, ... ],
#     "rows":    [ { "id": 1, ... }, ... ]
#   }
#
# - The first column is the primary key.
# - The table name is the file name and the column count is the length of
#   "columns"; neither is stored, so they can never disagree with the data.
# - Types are "int" (stored as JSON numbers) and "string".
#

# Error codes handed to every jq filter below, so jq can exit with them.
JQ_CODES=(
  --argjson e_count "$ROW_WRONG_VALUE_COUNT"
  --argjson e_type "$ROW_TYPE_MISMATCH"
  --argjson e_dup "$ROW_DUPLICATE_PK"
  --argjson e_empty "$ROW_EMPTY_PK"
  --argjson e_column "$ROW_UNKNOWN_COLUMN"
  --argjson e_key_many "$ROW_KEY_ON_MANY"
)

# jq definitions shared by the row filters: the only place the value rules live.
#   fail(CODE)       stop jq with exit status CODE
#   typed(TYPE)      turn a text value into TYPE (int -> number), or fail
#   cell(TABLE; I)   check the value for column I of TABLE (the parsed table
#                    file): typed, and for the primary key (I = 0) also
#                    non-empty and not already used
#   wanted(COL; VALUE)  on a table: VALUE typed as column COL (the value a
#                    filter looks for), or null when COL is "" (no filter)
#   matches(COL; WANT)  on a row: true when there is no filter or the row's
#                    COL equals WANT
JQ_LIB='
  def fail($code): "" | halt_error($code);

  def typed($type):
    if $type != "int" then .
    elif test("^-?[0-9]+$") then tonumber
    else fail($e_type)
    end;

  def cell($table; $i):
    $table.columns[$i] as $col
    | if $i == 0 and . == "" then fail($e_empty) else . end
    | typed($col.type) as $value
    | if $i == 0 and any($table.rows[]; .[$col.name] == $value)
      then fail($e_dup)
      else $value
      end;

  def wanted($col; $value):
    if $col == "" then null
    else (first(.columns[] | select(.name == $col)) // fail($e_column)) as $c
         | $value | typed($c.type)
    end;

  def matches($col; $want): $col == "" or .[$col] == $want;
'

# require_connected_db
# Succeed only when connected to a database that still exists.
require_connected_db() {
  [[ -n "${CURRENT_DB:-}" ]] || return "$DB_NOT_CONNECTED"

  db_exists "$CURRENT_DB"
}

# table_file TABLE
# Print the path of TABLE's file in the connected database.
table_file() {
  printf '%s/%s/%s.json' "$SHELLDB_DIR" "$CURRENT_DB" "$1"
}

# table_exists TABLE
# Check if TABLE exists in the connected database.
table_exists() {
  local table=${1:-}

  require_connected_db || return $?
  validate_name "$table" || return $?

  [[ -f "$(table_file "$table")" ]] && return "$OK"

  return "$TABLE_DOES_NOT_EXIST"
}

# create_table TABLE NAME:TYPE...
# Create TABLE in the connected database with the given columns, e.g.
#   create_table users id:int name:string
# The first column is the primary key. TYPE is int or string.
create_table() {
  local table=${1:-}
  local spec col_name col_type status=0
  local -a column_args=()
  local -A seen=()

  require_connected_db || return $?

  table_exists "$table" || status=$?
  [[ "$status" -eq "$OK" ]] && return "$TABLE_ALREADY_EXISTS"
  [[ "$status" -ne "$TABLE_DOES_NOT_EXIST" ]] && return "$status"

  shift
  [[ $# -gt 0 ]] || return "$TABLE_NO_COLUMNS"

  for spec in "$@"; do
    col_name=${spec%%:*}
    col_type=${spec#*:}

    validate_name "$col_name" || return $?
    [[ "$spec" == *:* && ("$col_type" == int || "$col_type" == string) ]] ||
      return "$TABLE_BAD_TYPE"
    [[ -z "${seen[$col_name]:-}" ]] || return "$TABLE_DUPLICATE_COLUMN"

    seen[$col_name]=1
    column_args+=("$col_name" "$col_type")
  done

  write_new_table "$table" "${column_args[@]}"
}

# write_new_table TABLE NAME TYPE [NAME TYPE]...
# Write an empty TABLE file. Names reach jq as arguments, never as filter
# text. Written to a hidden temp file first, then moved into place, so a
# failure never leaves a half-written table behind.
write_new_table() {
  local table=$1
  local file tmp
  shift

  file=$(table_file "$table")
  tmp=$(mktemp "${file%/*}/.${table}.XXXXXX") || return 1

  if jq -n '{
      columns: [$ARGS.positional as $a
                | range(0; $a | length; 2)
                | {name: $a[.], type: $a[. + 1]}],
      rows: []
    }' --args "$@" >"$tmp" && mv -- "$tmp" "$file"; then
    return "$OK"
  fi

  rm -f -- "$tmp"
  return 1
}

# list_tables
# Print the name of every table in the connected database, one per line,
# sorted. Prints nothing when there are none.
list_tables() {
  local file name

  require_connected_db || return $?

  for file in "$SHELLDB_DIR/$CURRENT_DB"/*.json; do
    [[ -f "$file" ]] || continue # no match: the glob stays as literal text
    name=${file##*/}
    printf '%s\n' "${name%.json}"
  done
}

# drop_table TABLE
# Delete TABLE's file from the connected database.
# table_exists checks the connection and validates the name first, so TABLE
# is never empty or a path like "..", keeping the `rm` below inside the
# connected database directory.
drop_table() {
  local table=${1:-}

  table_exists "$table" || return $?

  rm -f -- "$(table_file "$table")" || return "$TABLE_DROP_FAILED"

  return "$OK"
}

# table_columns TABLE
# Print TABLE's columns in order, one per line as NAME:TYPE.
table_columns() {
  local table=${1:-}

  table_exists "$table" || return $?

  jq -r '.columns[] | "\(.name):\(.type)"' "$(table_file "$table")"
}

# update_table TABLE JQ_ARG...
# Run jq with JQ_ARGs over TABLE's file and save the result as the table.
# Writes to a temp file, then moves it into place, so a failed filter never
# leaves a half-written table. Returns jq's exit status (e.g. a ROW_* code).
update_table() {
  local table=$1
  local file tmp status=0
  shift

  file=$(table_file "$table")
  tmp=$(mktemp "${file%/*}/.${table}.XXXXXX") || return 1

  jq "$@" <"$file" >"$tmp" || status=$?

  if [[ "$status" -eq 0 ]] && mv -- "$tmp" "$file"; then
    return "$OK"
  fi

  rm -f -- "$tmp"
  return $((status ? status : 1))
}

# insert_row TABLE VALUE...
# Append one row to TABLE with VALUEs given in column order.
# jq checks every value against .columns (see cell) and exits with the
# matching ROW_* code if one is wrong.
# The `--` after --args keeps values such as "-hello" from being read as jq
# options.
insert_row() {
  local table=${1:-}

  table_exists "$table" || return $?
  shift

  update_table "$table" "${JQ_CODES[@]}" "$JQ_LIB"'
      . as $table
      | .columns as $cols
      | if ($ARGS.positional | length) != ($cols | length) then fail($e_count) else . end
      | .rows += [
          [range($cols | length) as $i
           | {key: $cols[$i].name, value: ($ARGS.positional[$i] | cell($table; $i))}]
          | from_entries
        ]
    ' --args -- "$@"
}

# check_value TABLE INDEX VALUE
# Check one value for column INDEX without inserting anything, using the same
# rules as insert_row.
check_value() {
  local table=${1:-}

  table_exists "$table" || return $?

  jq "${JQ_CODES[@]}" --argjson i "$2" --arg value "$3" "$JQ_LIB"'
      . as $table
      | $value | cell($table; $i) | empty
    ' "$(table_file "$table")"
}

# column_type TABLE COLUMN
# Print COLUMN's type, or fail with ROW_UNKNOWN_COLUMN.
column_type() {
  local table=${1:-}

  table_exists "$table" || return $?

  jq -r "${JQ_CODES[@]}" --arg col "${2:-}" "$JQ_LIB"'
      first(.columns[] | select(.name == $col) | .type) // fail($e_column)
    ' "$(table_file "$table")"
}

# select_rows TABLE [COLUMN VALUE]
# Print TABLE's header row followed by matching rows, tab-separated, in column
# order. With COLUMN and VALUE, only rows where COLUMN equals VALUE (compared
# as COLUMN's type) are printed.
# Tabs and newlines inside values become spaces, so they cannot break the
# layout.
select_rows() {
  local table=${1:-}

  table_exists "$table" || return $?
  shift
  [[ $# -eq 0 || $# -eq 2 ]] || return 1

  jq -r "${JQ_CODES[@]}" --arg col "${1:-}" --arg value "${2:-}" "$JQ_LIB"'
      def line: map(tostring | gsub("[\t\r\n]"; " ")) | join("\t");

      (.columns | map(.name)) as $names
      | wanted($col; $value) as $want
      | ($names | line),
        (.rows[] | select(matches($col; $want)) | [.[$names[]]] | line)
    ' "$(table_file "$table")"
}

# delete_rows TABLE [COLUMN VALUE]
# Delete TABLE's rows where COLUMN equals VALUE (compared as COLUMN's type),
# or every row when no filter is given. Matching no row is not an error.
delete_rows() {
  local table=${1:-}

  table_exists "$table" || return $?
  shift
  [[ $# -eq 0 || $# -eq 2 ]] || return 1

  update_table "$table" "${JQ_CODES[@]}" --arg col "${1:-}" --arg value "${2:-}" "$JQ_LIB"'
      wanted($col; $value) as $want
      | .rows |= map(select(matches($col; $want) | not))
    '
}

# column_index TABLE COLUMN
# Print COLUMN's position (0 = primary key), or fail with ROW_UNKNOWN_COLUMN.
column_index() {
  local table=${1:-}

  table_exists "$table" || return $?

  jq "${JQ_CODES[@]}" --arg col "${2:-}" "$JQ_LIB"'
      .columns | map(.name) | index($col) // fail($e_column)
    ' "$(table_file "$table")"
}

# The update_rows jq program, shared with check_update so the menu checks a
# new value with exactly the rules the update applies.
# SET_VALUE is checked like an inserted value (see cell). For the primary key,
# more than one matching row fails with ROW_KEY_ON_MANY (they would all get
# the same key), and the duplicate check skips the matched row itself, so a
# row may keep its own key.
UPDATE_JQ='
  . as $table
  | (.columns | map(.name) | index($set_col) // fail($e_column)) as $i
  | wanted($col; $value) as $want
  | (if $i != 0 then
       $set_value | cell($table; $i)
     elif ([.rows[] | select(matches($col; $want))] | length) > 1 then
       fail($e_key_many)
     else
       $set_value | cell($table | .rows |= map(select(matches($col; $want) | not)); 0)
     end) as $new
  | .rows |= map(if matches($col; $want) then .[$set_col] = $new else . end)
'

# update_rows TABLE SET_COLUMN SET_VALUE [COLUMN VALUE]
# Set SET_COLUMN to SET_VALUE on TABLE's rows where COLUMN equals VALUE, or on
# every row when no filter is given. Matching no row is not an error.
update_rows() {
  local table=${1:-}

  table_exists "$table" || return $?
  shift
  [[ $# -eq 2 || $# -eq 4 ]] || return 1

  update_table "$table" "${JQ_CODES[@]}" \
    --arg set_col "$1" --arg set_value "$2" --arg col "${3:-}" --arg value "${4:-}" \
    "$JQ_LIB$UPDATE_JQ"
}

# check_update TABLE SET_COLUMN SET_VALUE [COLUMN VALUE]
# Same arguments and checks as update_rows, without changing anything.
check_update() {
  local table=${1:-}

  table_exists "$table" || return $?
  shift
  [[ $# -eq 2 || $# -eq 4 ]] || return 1

  jq "${JQ_CODES[@]}" \
    --arg set_col "$1" --arg set_value "$2" --arg col "${3:-}" --arg value "${4:-}" \
    "$JQ_LIB$UPDATE_JQ | empty" "$(table_file "$table")"
}
