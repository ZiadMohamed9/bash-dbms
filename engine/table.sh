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

# insert_row TABLE VALUE...
# Append one row to TABLE with VALUEs given in column order.
# Validates connection, table existence, value count, primary key
# non-emptiness and uniqueness, and column types (int or string).
insert_row() {
  local table=${1:-}
  local file tmp i col_name col_type val pk_name pk_type pk_val
  local -a columns=() row_args=()

  table_exists "$table" || return $?
  file=$(table_file "$table")

  mapfile -t columns < <(jq -r '.columns[] | "\(.name):\(.type)"' "$file") || return 1

  shift
  [[ $# -eq "${#columns[@]}" ]] || return "$ROW_WRONG_VALUE_COUNT"

  pk_name=${columns[0]%%:*}
  pk_type=${columns[0]#*:}
  pk_val=$1

  for ((i = 0; i < ${#columns[@]}; i++)); do
    col_name=${columns[i]%%:*}
    col_type=${columns[i]#*:}
    val=$1
    shift

    [[ "$i" -eq 0 && -z "$val" ]] && return "$ROW_EMPTY_PK"

    if [[ "$col_type" == int ]]; then
      [[ "$val" =~ ^-?[0-9]+$ ]] || return "$ROW_TYPE_MISMATCH"
    fi

    row_args+=("$col_name" "$col_type" "$val")
  done

  if jq -e \
    --arg pk_name "$pk_name" \
    --arg pk_type "$pk_type" \
    --arg pk_val "$pk_val" \
    '(if $pk_type == "int" then ($pk_val | tonumber) else $pk_val end) as $pk
     | any(.rows[]; .[$pk_name] == $pk)' \
    "$file" >/dev/null; then
    return "$ROW_DUPLICATE_PK"
  fi

  tmp=$(mktemp "${file%/*}/.${table}.XXXXXX") || return 1

  if jq '
      (reduce range(0; $ARGS.positional | length; 3) as $i (
        {};
        $ARGS.positional[$i] as $name
        | $ARGS.positional[$i + 1] as $type
        | $ARGS.positional[$i + 2] as $raw
        | . + { ($name): (if $type == "int" then ($raw | tonumber) else $raw end) }
      )) as $row
      | .rows += [$row]
    ' "$file" --args "${row_args[@]}" >"$tmp" && mv -- "$tmp" "$file"; then
    return "$OK"
  fi

  rm -f -- "$tmp"
  return 1
}

# select_rows TABLE [COLUMN VALUE]
# Print TABLE's header row followed by matching rows, tab-separated, in column
# order. With only TABLE, all rows are printed. With COLUMN and VALUE, only
# rows where COLUMN equals VALUE are printed.
select_rows() {
  local table=${1:-}
  local filter_col filter_val filter_type file

  table_exists "$table" || return $?
  file=$(table_file "$table")

  shift
  if [[ $# -eq 0 ]]; then
    jq -r '
      (.columns | map(.name)) as $cols
      | $cols, (.rows[] | [.[$cols[]]])
      | @tsv
    ' "$file"
    return "$OK"
  fi

  [[ $# -eq 2 ]] || return 1
  filter_col=$1
  filter_val=$2

  filter_type=$(jq -r --arg col "$filter_col" '
    (.columns[] | select(.name == $col) | .type) // empty
  ' "$file")
  [[ -n "$filter_type" ]] || return "$ROW_UNKNOWN_COLUMN"

  if [[ "$filter_type" == int ]]; then
    [[ "$filter_val" =~ ^-?[0-9]+$ ]] || return "$ROW_TYPE_MISMATCH"
  fi

  jq -r \
    --arg col "$filter_col" \
    --arg type "$filter_type" \
    --arg val "$filter_val" '
      (.columns | map(.name)) as $cols
      | (if $type == "int" then ($val | tonumber) else $val end) as $target
      | $cols, (.rows[] | select(.[$col] == $target) | [.[$cols[]]])
      | @tsv
    ' "$file"
}
