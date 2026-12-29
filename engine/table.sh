#!/usr/bin/env bash
#
# Tables of the connected database (CURRENT_DB).
#
# Each table is two plain-text files in databases/<db>/:
#
#   users.meta   one column per line, as name:type. The first line is the
#                primary key. Types: int or string.
#                    id:int
#                    name:string
#                    age:int
#
#   users.data   one row per line, values in column order, separated by ":".
#                    1:Mohamed Mostafa:30
#                    2:Ziad:25
#
# The metadata the project asks for is all in .meta: the table name is the
# file name, the number of columns is its number of lines, the column names
# are the parts before ":". Values may not contain ":" (it separates them).
#
# Every function prints its own error message (with `fail`, lib/validate.sh)
# and returns 1 on failure, 0 on success.
#
# TODO: the operations below are not written yet. Each says what it must do,
# step by step, and which commands help. Until it is written it calls `todo`,
# so the app runs and tells you what is missing.
#

# todo FUNCTION
# Placeholder for an operation that isn't written yet.
todo() {
  fail "TODO: $1 is not written yet."
  return 1
}

# meta_file TABLE / data_file TABLE
# Print the path of TABLE's files in the connected database.
meta_file() {
  printf '%s/%s/%s.meta' "$SHELLDB_DIR" "$CURRENT_DB" "$1"
}

data_file() {
  printf '%s/%s/%s.data' "$SHELLDB_DIR" "$CURRENT_DB" "$1"
}

# require_db
# Succeed when connected to a database.
require_db() {
  if [[ -z "$CURRENT_DB" ]]; then
    fail "Not connected to a database."
    return 1
  fi
}

# table_exists TABLE
# Succeed when TABLE is a valid name and its .meta file exists; otherwise
# print why and fail. Every operation on an existing table starts with it.
table_exists() {
  local table=${1:-}

  require_db || return 1
  validate_name "$table" Table || return 1

  if [[ ! -f "$(meta_file "$table")" ]]; then
    fail "Table '$table' does not exist."
    return 1
  fi
}

# create_table TABLE NAME[:TYPE]...
# Create TABLE with the given columns, e.g.
#   create_table users id:int name age:int
# A column without a type is a string. The first column is the primary key.
create_table() {
  local table=${1:-}
  local -a lines=()
  local -A seen=()

  require_db || return 1
  validate_name "$table" Table || return 1
  if [[ -f "$(meta_file "$table")" ]]; then
    fail "Table '$table' already exists."
    return 1
  fi

  shift
  if (($# == 0)); then
    fail "A table needs at least one column."
    return 1
  fi

  # Check every column before writing anything.
  local col name type
  for col in "$@"; do
    IFS=: read -r name type <<<"$col"
    type=${type:-string}

    validate_name "$name" Column || return 1
    if [[ ! $type =~ ^(int|string)$ ]]; then
      fail "Column type must be int or string, not '$type'."
      return 1
    fi
    if [[ -v seen[$name] ]]; then
      fail "Duplicate column '$name'."
      return 1
    fi

    seen[$name]=1
    lines+=("$name:$type")
  done

  printf '%s\n' "${lines[@]}" >"$(meta_file "$table")" &&
    touch "$(data_file "$table")"
}

# list_tables
# Print the name of every table in the connected database, one per line.
list_tables() {
  # TODO:
  # 1. require_db.
  # 2. Loop over "$SHELLDB_DIR/$CURRENT_DB"/*.meta; skip when not a file
  #    (no match leaves the pattern as text, see list_dbs).
  # 3. Print the file name without its folder and ".meta":
  #    ${file##*/} then ${name%.meta}.
  todo list_tables
}

# drop_table TABLE
# Delete TABLE's two files.
drop_table() {
  # TODO:
  # 1. table_exists "$1" (it validates the name, so rm stays in the database).
  # 2. rm -f -- the .meta and the .data file.
  todo drop_table
}

# table_columns TABLE
# Print TABLE's columns in order, one per line, as name:type.
table_columns() {
  # TODO:
  # 1. table_exists "$1".
  # 2. Print the .meta file (cat).
  todo table_columns
}

# check_value TABLE INDEX VALUE
# Check that VALUE may go in column INDEX (0 = primary key) of TABLE.
# Used by insert_row and update_row. Messages name the column, e.g.
# "age: must be a whole number."
check_value() {
  # TODO:
  # 1. Read column INDEX's line from .meta: name and type
  #    (mapfile -t cols < file, then ${cols[INDEX]%%:*} / ${cols[INDEX]#*:}).
  # 2. VALUE must not contain ":" ([[ "$value" == *:* ]]).
  # 3. int columns: VALUE must match ^-?[0-9]+$ ([[ =~ ]]).
  # 4. INDEX 0 (primary key):
  #    - not empty;
  #    - not already used: the first field of every .data line is a key
  #      (cut -d: -f1 file | grep -qxF -- "$value").
  todo check_value
}

# insert_row TABLE VALUE...
# Append one row; VALUEs are in column order.
insert_row() {
  # TODO:
  # 1. table_exists "$1", then shift.
  # 2. The number of VALUEs must equal the number of columns (lines of .meta),
  #    else fail with e.g. "Give 3 values: id name age".
  # 3. check_value each VALUE with its index; stop at the first failure.
  # 4. Append the VALUEs joined by ":" to .data:
  #    (IFS=:; printf '%s\n' "$*") >> file   - "$*" joins with IFS's first char.
  todo insert_row
}

# select_rows TABLE [COLUMN VALUE]
# Print a header line (the column names joined by ":"), then every row, or
# only the rows where COLUMN equals VALUE. print_box draws this as a table.
select_rows() {
  # TODO:
  # 1. table_exists "$1".
  # 2. Header: the names from .meta joined by ":" (cut -d: -f1 file | paste -sd:).
  # 3. No COLUMN: print the whole .data file (cat).
  # 4. With COLUMN: find its number in .meta (1 = first line; fail with
  #    "Column '...' does not exist." if missing, e.g. grep -n "^$col:"),
  #    then print the matching rows:
  #    awk -F: -v c="$num" -v v="$value" '$c == v' file
  todo select_rows
}

# delete_row TABLE KEY
# Delete the row whose primary key is KEY.
delete_row() {
  # TODO:
  # 1. table_exists "$1".
  # 2. Fail with "No row with key '...'." if KEY isn't a key
  #    (cut -d: -f1 | grep -qxF, as in check_value).
  # 3. Keep every other line, through a temporary file:
  #    awk -F: -v k="$key" '$1 != k' file > file.tmp && mv file.tmp file
  todo delete_row
}

# update_row TABLE KEY COLUMN VALUE
# Set COLUMN to VALUE in the row whose primary key is KEY.
update_row() {
  # TODO:
  # 1. table_exists "$1"; fail if KEY isn't a key (as in delete_row).
  # 2. Find COLUMN's number in .meta (as in select_rows).
  # 3. check_value with index (number - 1). For the primary key, a VALUE equal
  #    to KEY is fine (the row keeps its own key): skip the check then.
  # 4. Rewrite that field in that row, through a temporary file:
  #    awk -F: -v OFS=: -v k="$key" -v c="$num" -v v="$value" \
  #      '$1 == k { $c = v } 1' file > file.tmp && mv file.tmp file
  todo update_row
}
