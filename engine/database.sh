#!/usr/bin/env bash

# Allow tests to override the database directory.
SHELLDB_DIR="${SHELLDB_DIR:-$SCRIPT_DIR/databases}"

if [[ ! -d "$SHELLDB_DIR" ]]; then
  mkdir "$SHELLDB_DIR"
fi

# Name of the database the user is connected to; empty when none.
CURRENT_DB=""

# db_exists DB_NAME
# Check if this database exists.
# The name is validated first, so a path such as "../.." is rejected
# with a VALIDATE_* code instead of matching a directory outside
# SHELLDB_DIR. Requires lib/validate.sh to be sourced.
db_exists() {
  local db_name=${1:-}

  validate_db_name "$db_name" || return $?

  [[ -d "$SHELLDB_DIR/$db_name" ]] && return 0

  return "$DB_DOES_NOT_EXIST"
}

# create_db DB_NAME
# Create a new database directory if not exists
create_db() {
  local db_name=${1:-}

  validate_db_name "$db_name" || return $?
  db_exists "$db_name" && return "$DB_ALREADY_EXISTS"

  mkdir "$SHELLDB_DIR/$db_name" && return 0
}

# list_dbs
# Print the name of every database, one per line, sorted.
# Prints nothing when there are none.
list_dbs() {
  local db

  for db in "$SHELLDB_DIR"/*/; do
    [[ -d "$db" ]] || continue # no match: the glob stays as literal text
    db=${db%/}
    printf '%s\n' "${db##*/}"
  done
}

# connect_db DB_NAME
# Make DB_NAME the current database. Sets CURRENT_DB, so call it directly,
# not inside $( ). On failure CURRENT_DB keeps its previous value.
connect_db() {
  local db_name=${1:-}

  db_exists "$db_name" || return $?

  CURRENT_DB="$db_name"
}

# disconnect_db
# Forget the current database.
disconnect_db() {
  CURRENT_DB=""

  return "$OK"
}

# drop_db DB_NAME
# Delete a database directory and everything in it.
# db_exists validates the name first, so DB_NAME is never empty or a path
# like "..", which keeps the `rm -r` below inside SHELLDB_DIR.
drop_db() {
  local db_name=${1:-}

  db_exists "$db_name" || return $?

  rm -rf -- "${SHELLDB_DIR:?}/${db_name:?}" || return "$DB_DROP_FAILED"

  # Never stay connected to a database that no longer exists.
  [[ "$CURRENT_DB" == "$db_name" ]] && CURRENT_DB=""

  return "$OK"
}