#!/usr/bin/env bash

# No `set -e`: in an interactive menu, any command that returns non-zero
# (a failed read on CTRL+D, a missing TTY for `clear`, ...) would kill the
# app silently. Handlers check return codes themselves instead.
set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

readonly APP_NAME="ShellDB"
readonly APP_VERSION="0.1.0"
readonly APP_PROMPT="$APP_NAME ❯ "

# Load application modules
source "$SCRIPT_DIR/lib/errors.sh"
source "$SCRIPT_DIR/lib/validate.sh"
source "$SCRIPT_DIR/engine/database.sh"
source "$SCRIPT_DIR/menus/db_menu.sh"
source "$SCRIPT_DIR/menus/main_menu.sh"

# Handle CTRL+C
trap 'printf "\nGoodbye!\n"; exit 0' INT

# Start application
main_menu
