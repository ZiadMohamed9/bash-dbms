#!/usr/bin/env bash

#
# Validates a name: database, table, or column. All three follow the same
# rules, and each name becomes part of a file path or a JSON key.
#
# Return codes (defined in lib/errors.sh):
#   OK                      - Valid name
#   VALIDATE_EMPTY          - Empty name
#   VALIDATE_TOO_LONG       - Name exceeds 63 characters
#   VALIDATE_BAD_CHAR       - Invalid characters (only letters, digits, and underscores allowed)
#   VALIDATE_BAD_FIRST_CHAR - Invalid first character (must be a letter or underscore)
#

validate_name() {
  local name=${1:-}

  # Check if empty
  [[ -z "$name" ]] && return "$VALIDATE_EMPTY"

  # Check if length exceeds 63 characters
  [[ "${#name}" -gt 63 ]] && return "$VALIDATE_TOO_LONG"

  # Check for invalid characters (ASCII-only).
  # Use a subshell to avoid changing the shell's global locale.
  (
    export LC_ALL=C
    [[ "$name" =~ [^a-zA-Z0-9_] ]]
  ) && return "$VALIDATE_BAD_CHAR"

  # Check first character
  [[ ! "$name" =~ ^[a-zA-Z_] ]] && return "$VALIDATE_BAD_FIRST_CHAR"

  # The name is valid
  return "$OK"
}

# validate_value TYPE VALUE
# Check that VALUE fits a column of TYPE.
#   int    - optional minus sign and 1-15 digits, so it stays exact as a
#            JSON number (jq stores numbers as doubles)
#   string - anything, including the empty string
# Returns OK, ROW_BAD_INT, or TABLE_BAD_TYPE for an unknown TYPE.
validate_value() {
  local type=${1:-}
  local value=${2:-}

  case "$type" in
  int)
    # Digits spelled out: [0-9] can match other digits in some locales.
    [[ "$value" =~ ^-?[0123456789]{1,15}$ ]] || return "$ROW_BAD_INT"
    ;;
  string) ;;
  *) return "$TABLE_BAD_TYPE" ;;
  esac

  return "$OK"
}
