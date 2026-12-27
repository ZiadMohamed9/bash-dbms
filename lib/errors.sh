#!/usr/bin/env bash

#
# Return codes used across ShellDB, kept in one place so they never collide.
#
# Ranges:
#   0      - Success
#   1      - Generic failure from a command (mkdir, rm, ...); never used here
#   10-19  - Name validation (lib/validate.sh)
#   20-29  - Database operations (engine/database.sh)
#   30-39  - Table operations (engine/table.sh)
#   40-49  - Row operations (engine/table.sh)
#
# Source this file once, before any other module.
#

readonly OK=0

# Name validation
readonly VALIDATE_EMPTY=10
readonly VALIDATE_TOO_LONG=11
readonly VALIDATE_BAD_CHAR=12
readonly VALIDATE_BAD_FIRST_CHAR=13

# Database operations
readonly DB_ALREADY_EXISTS=20
readonly DB_DOES_NOT_EXIST=21
readonly DB_DROP_FAILED=22
readonly DB_NOT_CONNECTED=23

# Table operations
readonly TABLE_ALREADY_EXISTS=30
readonly TABLE_DOES_NOT_EXIST=31
readonly TABLE_NO_COLUMNS=32
readonly TABLE_BAD_TYPE=33
readonly TABLE_DUPLICATE_COLUMN=34
readonly TABLE_DROP_FAILED=35

# Row operations
readonly ROW_WRONG_VALUE_COUNT=40
readonly ROW_TYPE_MISMATCH=41
readonly ROW_DUPLICATE_PK=42
readonly ROW_EMPTY_PK=43
readonly ROW_UNKNOWN_COLUMN=44
readonly ROW_KEY_ON_MANY=45

# error_message CODE [SUBJECT]
# Print a human-readable message for CODE, without decoration, so each
# caller (menu, SQL mode, ...) can format it its own way.
# SUBJECT names what the validated name belongs to (default "Database"),
# e.g. `error_message "$status" Table` -> "Table name cannot be empty."
# Every code defined above must have its own case here; tests enforce it.
error_message() {
  local code=${1:-}
  local subject=${2:-Database}

  case "$code" in
  "$OK") printf 'Success.' ;;
  "$VALIDATE_EMPTY") printf '%s name cannot be empty.' "$subject" ;;
  "$VALIDATE_TOO_LONG") printf '%s name exceeds 63 characters.' "$subject" ;;
  "$VALIDATE_BAD_CHAR") printf '%s name may only contain letters, digits, and underscores.' "$subject" ;;
  "$VALIDATE_BAD_FIRST_CHAR") printf '%s name must start with a letter or underscore.' "$subject" ;;
  "$DB_ALREADY_EXISTS") printf 'Database already exists.' ;;
  "$DB_DOES_NOT_EXIST") printf 'Database does not exist.' ;;
  "$DB_DROP_FAILED") printf 'Failed to drop database.' ;;
  "$DB_NOT_CONNECTED") printf 'Not connected to a database.' ;;
  "$TABLE_ALREADY_EXISTS") printf 'Table already exists.' ;;
  "$TABLE_DOES_NOT_EXIST") printf 'Table does not exist.' ;;
  "$TABLE_NO_COLUMNS") printf 'A table needs at least one column.' ;;
  "$TABLE_BAD_TYPE") printf 'Column type must be int or string.' ;;
  "$TABLE_DUPLICATE_COLUMN") printf 'Column names must be unique.' ;;
  "$TABLE_DROP_FAILED") printf 'Failed to drop table.' ;;
  "$ROW_WRONG_VALUE_COUNT") printf 'Value count does not match column count.' ;;
  "$ROW_TYPE_MISMATCH") printf 'Value does not match column type.' ;;
  "$ROW_DUPLICATE_PK") printf 'Primary key value already exists.' ;;
  "$ROW_EMPTY_PK") printf 'Primary key cannot be empty.' ;;
  "$ROW_UNKNOWN_COLUMN") printf 'Column does not exist.' ;;
  "$ROW_KEY_ON_MANY") printf 'The primary key can only be changed on one row.' ;;
  *) printf 'Unexpected error (code %s).' "$code" ;;
  esac
}
