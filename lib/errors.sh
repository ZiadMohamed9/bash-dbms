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
