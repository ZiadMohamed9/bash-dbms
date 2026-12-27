#!/usr/bin/env bash
#
# Error reporting and name validation, shared by the engine.
#

# fail MESSAGE
# Print MESSAGE as an error on stderr. Callers then `return 1`.
fail() {
  printf '  %s✗ %s%s\n' "${RED:-}" "$1" "${RESET:-}" >&2
}

# validate_name NAME [WHAT]
# Check that NAME can be used as a database, table or column name: 1 to 63
# letters, digits or underscores, not starting with a digit. WHAT
# ("Database", "Table", "Column") starts the error message.
# Names become file names, so this also keeps paths like "../x" out.
validate_name() {
  local name=${1:-} what=${2:-Name}
  local LC_ALL=C # so [a-zA-Z] means ASCII letters only

  if [[ -z "$name" ]]; then
    fail "$what name cannot be empty."
    return 1
  fi

  if ((${#name} > 63)); then
    fail "$what name is longer than 63 characters."
    return 1
  fi

  if [[ ! "$name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
    fail "$what name must start with a letter or _ and contain only letters, digits and _."
    return 1
  fi
}
