#!/usr/bin/env bash

#
# Return codes used across ShellDB, kept in one place so they never collide.
#
# Ranges:
#   0      - Success
#   1      - Generic failure from a command (mkdir, rm, ...); never used here
#   10-19  - Name validation (lib/validate.sh)
#   20-29  - Database operations (engine/database.sh)
#   30-39  - Reserved for table operations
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
  *) printf 'Unexpected error (code %s).' "$code" ;;
  esac
}
