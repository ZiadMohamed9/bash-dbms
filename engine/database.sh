#!/usr/bin/env bash
#
# Databases are directories inside databases/, next to main.sh.
# Every function prints its own error message and returns 1 on failure.
#

SHELLDB_DIR="$SCRIPT_DIR/databases"
mkdir -p "$SHELLDB_DIR"

# Name of the database the user is connected to; empty when none.
CURRENT_DB=""

# check_db NAME
# Succeed when NAME is a valid name of an existing database.
check_db() {
  local name=${1:-}

  validate_name "$name" Database || return 1

  if [[ ! -d "$SHELLDB_DIR/$name" ]]; then
    fail "Database '$name' does not exist."
    return 1
  fi
}

# create_db NAME
create_db() {
  local name=${1:-}

  validate_name "$name" Database || return 1

  if [[ -d "$SHELLDB_DIR/$name" ]]; then
    fail "Database '$name' already exists."
    return 1
  fi

  mkdir "$SHELLDB_DIR/$name"
}

# list_dbs
# Print every database name, one per line (nothing when there are none).
list_dbs() {
  local dir

  for dir in "$SHELLDB_DIR"/*/; do
    [[ -d "$dir" ]] || continue # no match: the pattern stays as literal text
    dir=${dir%/}
    printf '%s\n' "${dir##*/}"
  done
}

# connect_db NAME
# Make NAME the current database (sets CURRENT_DB).
connect_db() {
  check_db "${1:-}" || return 1
  CURRENT_DB=$1
}

# disconnect_db
disconnect_db() {
  CURRENT_DB=""
}

# drop_db NAME
# Delete a database and everything in it. check_db has validated the name,
# so the rm below can never leave databases/.
drop_db() {
  local name=${1:-}

  check_db "$name" || return 1
  rm -rf -- "${SHELLDB_DIR:?}/${name:?}" || return 1

  [[ "$CURRENT_DB" == "$name" ]] && CURRENT_DB=""
  return 0
}
