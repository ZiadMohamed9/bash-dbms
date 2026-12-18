#!/usr/bin/env bash

#
# Validates a database name.
#
# Return codes:
#   0 - Valid database name
#   1 - Empty database name
#   2 - Database name exceeds 63 characters
#   3 - Invalid characters (only letters, digits, and underscores allowed)
#   4 - Invalid first character (must be a letter or underscore)
#
readonly VALIDATE_OK=0
readonly VALIDATE_EMPTY=1
readonly VALIDATE_TOO_LONG=2
readonly VALIDATE_BAD_CHAR=3
readonly VALIDATE_BAD_FIRST_CHAR=4

validate_db_name() {
  local db_name=${1:-}

  # Check if empty
  [[ -z "$db_name" ]] && return "$VALIDATE_EMPTY"

  # Check if length exceeds 63 characters
  [[ "${#db_name}" -gt 63 ]] && return "$VALIDATE_TOO_LONG"

  # Check for invalid characters (ASCII-only).
  # Use a subshell to avoid changing the shell's global locale.
  (
    export LC_ALL=C
    [[ "$db_name" =~ [^a-zA-Z0-9_] ]]
  ) && return "$VALIDATE_BAD_CHAR"

  # Check first character
  [[ ! "$db_name" =~ ^[a-zA-Z_] ]] && return "$VALIDATE_BAD_FIRST_CHAR"

  # The name is valid
  return "$VALIDATE_OK"
}
