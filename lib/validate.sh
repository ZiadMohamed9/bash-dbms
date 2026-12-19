#!/usr/bin/env bash

#
# Validates a database name.
#
# Return codes (defined in lib/errors.sh):
#   OK                      - Valid database name
#   VALIDATE_EMPTY          - Empty database name
#   VALIDATE_TOO_LONG       - Database name exceeds 63 characters
#   VALIDATE_BAD_CHAR       - Invalid characters (only letters, digits, and underscores allowed)
#   VALIDATE_BAD_FIRST_CHAR - Invalid first character (must be a letter or underscore)
#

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
  return "$OK"
}
