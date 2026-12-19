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

  jq_write "$table" '{
      columns: [$ARGS.positional as $a
                | range(0; $a | length; 2)
                | {name: $a[.], type: $a[. + 1]}],
      rows: []
    }' "${column_args[@]}"
}

# jq_write TABLE FILTER [ARG...]
# Run FILTER over TABLE's file (or over nothing, with -n, when the file does
# not exist yet) and save the result as the table. ARGs reach jq as
# $ARGS.positional, never as filter text. The result goes to a hidden temp
# file first, then is moved into place, so a failure never leaves a
# half-written table behind.
jq_write() {
  local table=$1
  local filter=$2
  local file tmp status=0
  shift 2

  file=$(table_file "$table")
  tmp=$(mktemp "${file%/*}/.${table}.XXXXXX") || return 1

  if [[ -f "$file" ]]; then
    jq "$filter" --args "$@" <"$file" >"$tmp" || status=$?
  else
    jq -n "$filter" --args "$@" >"$tmp" || status=$?
  fi

  if [[ "$status" -eq 0 ]] && mv -- "$tmp" "$file"; then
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
# Delete TABLE and all its rows from the connected database.
drop_table() {
  local table=${1:-}

  table_exists "$table" || return $?

  rm -f -- "$(table_file "$table")" || return "$TABLE_DROP_FAILED"

  return "$OK"
}

# table_columns TABLE
# Print TABLE's columns in order, one "NAME<TAB>TYPE" per line.
# The first line is the primary key.
table_columns() {
  local table=${1:-}

  table_exists "$table" || return $?

  jq -r '.columns[] | "\(.name)\t\(.type)"' "$(table_file "$table")"
}

# key_exists TABLE VALUE
# Succeed if a row of TABLE already has VALUE as its primary key.
# Compares as the key's type, so for an int key "007" matches 7.
# VALUE must already be valid for that type (see validate_value).
key_exists() {
  local table=${1:-}
  local value=${2:-}

  table_exists "$table" || return $?

  jq -e --arg v "$value" '
      .columns[0] as $key
      | ($v | if $key.type == "int" then tonumber else . end) as $want
      | any(.rows[]; .[$key.name] == $want)
    ' "$(table_file "$table")" >/dev/null || return 1
}

# insert_row TABLE VALUE...
# Append a row to TABLE, one VALUE per column in column order.
# The first value is the primary key: it must be non-empty and unused.
insert_row() {
  local table=${1:-}
  local -a columns values
  local i type
  shift

  table_exists "$table" || return $?

  values=("$@")
  mapfile -t columns < <(table_columns "$table")

  [[ "${#values[@]}" -eq "${#columns[@]}" ]] || return "$ROW_VALUE_COUNT"
  [[ -n "${values[0]}" ]] || return "$ROW_EMPTY_KEY"

  for ((i = 0; i < ${#columns[@]}; i++)); do
    type=${columns[i]#*$'\t'}
    validate_value "$type" "${values[i]}" || return $?
  done

  key_exists "$table" "${values[0]}" && return "$ROW_DUPLICATE_KEY"

  jq_write "$table" '
      .columns as $columns
      | .rows += [
          [$columns, $ARGS.positional]
          | transpose
          | map({
              key: .[0].name,
              value: (if .[0].type == "int" then .[1] | tonumber else .[1] end)
            })
          | from_entries
        ]
    ' "${values[@]}"
}

# select_rows TABLE [COLUMN VALUE]
# Print TABLE as TSV: a header line of column names, then one line per row
# in column order. With COLUMN and VALUE, print only rows where COLUMN
# equals VALUE, compared as COLUMN's type (so for an int, "007" matches 7).
# jq's @tsv escapes tabs and newlines inside values.
select_rows() {
  local table=${1:-}
  local column=${2:-}
  local value=${3:-}
  local file type=""

  table_exists "$table" || return $?
  file=$(table_file "$table")

  if [[ $# -ge 2 ]]; then
    type=$(jq -r --arg c "$column" '.columns[] | select(.name == $c) | .type' "$file")
    [[ -n "$type" ]] || return "$ROW_UNKNOWN_COLUMN"
    validate_value "$type" "$value" || return $?
  fi

  jq -r --arg c "$column" --arg v "$value" --arg t "$type" '
      (.columns | map(.name)) as $names
      | ($v | if $t == "int" then tonumber else . end) as $want
      | ($names | @tsv),
        (.rows[]
         | select($t == "" or .[$c] == $want)
         | [.[$names[]]] | @tsv)
    ' "$file"
}
