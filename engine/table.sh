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

# key_exists TABLE KEY
# Succeed when a row of TABLE has the primary key KEY; prints nothing.
# grep has no -q: it would stop early and, under pipefail, fail the pipe.
key_exists() {
  cut -d: -f1 "$(data_file "$1")" | grep -xF -- "$2" >/dev/null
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
  local file name

  require_db || return 1

  for file in "$SHELLDB_DIR"/"$CURRENT_DB"/*.meta; do
    [[ -f "$file" ]] || continue # no match: the pattern stays as literal text
    name=${file##*/}
    printf "%s\n" "${name%.meta}"
  done
}

# drop_table TABLE
# Delete TABLE's two files.
drop_table() {
  local table=${1:-}

  table_exists "$table" || return 1
  rm -f -- "$(meta_file "$table")" "$(data_file "$table")"
}

# table_columns TABLE
# Print TABLE's columns in order, one per line, as name:type.
table_columns() {
  local table=${1:-}

  table_exists "$table" || return 1
  cat "$(meta_file "$table")"
}

# check_value TABLE INDEX VALUE
# Check that VALUE may go in column INDEX (0 = primary key) of TABLE.
# Used by insert_row and update_row. Messages name the column, e.g.
# "age: must be a whole number."
check_value() {
  local table=${1:-} index=${2:-} value=${3:-}

  local -a cols=()

  mapfile -t cols <"$(meta_file "$table")"

  local name=${cols[index]%%:*}
  local type=${cols[index]#*:}

  if [[ "$value" == *:* ]]; then
    fail "$name: value cannot contain ':'."
    return 1
  fi

  if [[ "$type" == int && ! "$value" =~ ^-?[0-9]+$ ]]; then
    fail "$name: must be a whole number."
    return 1
  fi

  if ((index == 0)); then
    if [[ -z "$value" ]]; then
      fail "$name: primary key cannot be empty."
      return 1
    fi

    if key_exists "$table" "$value"; then
      fail "$name: '$value' already exists."
      return 1
    fi
  fi

  return 0
}

# insert_row TABLE VALUE...
# Append one row; VALUEs are in column order.
insert_row() {
  local table=${1:-}

  table_exists "$table" || return 1
  shift

  local -a cols=()
  mapfile -t cols <"$(meta_file "$table")"

  if (($# != ${#cols[@]})); then
    local expected
    expected=$(cut -d: -f1 "$(meta_file "$table")" | paste -sd' ')
    fail "Give ${#cols[@]} values: $expected"
    return 1
  fi

  local i=0 value
  for value in "$@"; do
    check_value "$table" "$i" "$value" || return 1
    i=$((i + 1))
  done

  (IFS=:; printf '%s\n' "$*") >>"$(data_file "$table")"

  return 0
}

# select_rows TABLE [COLUMN VALUE]
# Print a header line (the column names joined by ":"), then every row, or
# only the rows where COLUMN equals VALUE. print_box draws this as a table.
select_rows() {
  local table=${1:-} col=${2:-} value=${3:-}
  local meta data num

  table_exists "$table" || return 1
  meta=$(meta_file "$table")
  data=$(data_file "$table")

  if (($# < 2)); then
    cut -d: -f1 "$meta" | paste -sd:
    cat "$data"
    return 0
  fi

  num=$(grep -n -- "^${col}:" "$meta" | cut -d: -f1)
  if [[ -z "$num" ]]; then
    fail "Column '$col' does not exist."
    return 1
  fi

  cut -d: -f1 "$meta" | paste -sd:
  # $c "" compares as text: awk would otherwise treat 1 and 01 as equal.
  awk -F: -v c="$num" -v v="$value" '$c "" == v' "$data"
}

# delete_row TABLE KEY
# Delete the row whose primary key is KEY.
delete_row() {
  local table=${1:-} key=${2:-}
  local data

  table_exists "$table" || return 1
  data=$(data_file "$table")

  if ! key_exists "$table" "$key"; then
    fail "No row with key '$key'."
    return 1
  fi

  awk -F: -v k="$key" '$1 "" != k' "$data" >"$data.tmp" && mv -- "$data.tmp" "$data"
}

# update_row TABLE KEY COLUMN VALUE
# Set COLUMN to VALUE in the row whose primary key is KEY.
update_row() {
  local table=${1:-} key=${2:-} col=${3:-} value=${4:-}
  local meta data num

  table_exists "$table" || return 1
  meta=$(meta_file "$table")
  data=$(data_file "$table")

  if ! key_exists "$table" "$key"; then
    fail "No row with key '$key'."
    return 1
  fi

  num=$(grep -n -- "^${col}:" "$meta" | cut -d: -f1)
  if [[ -z "$num" ]]; then
    fail "Column '$col' does not exist."
    return 1
  fi

  if ((num != 1)) || [[ "$value" != "$key" ]]; then
    check_value "$table" "$((num - 1))" "$value" || return 1
  fi

  # The value goes through the environment: awk -v would turn \n into a newline.
  v=$value awk -F: -v OFS=: -v k="$key" -v c="$num" \
    '$1 "" == k { $c = ENVIRON["v"] } 1' "$data" >"$data.tmp" && mv -- "$data.tmp" "$data"
}
