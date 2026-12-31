#!/usr/bin/env bash
#
# ShellDB: a small database management system in Bash.
# Databases are folders and tables are plain text files, next to this script.
#

# No `set -e`: in an interactive menu any failing command (e.g. a read on
# CTRL+D) would end the app. Handlers check results themselves.
set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

readonly APP_NAME="ShellDB"
readonly APP_VERSION="1.0.0"
readonly APP_PROMPT="$APP_NAME ❯ "

source "$SCRIPT_DIR/lib/ui.sh"
source "$SCRIPT_DIR/lib/validate.sh"
source "$SCRIPT_DIR/lib/parse.sh"
source "$SCRIPT_DIR/engine/database.sh"
source "$SCRIPT_DIR/engine/table.sh"
source "$SCRIPT_DIR/menus/db_menu.sh"
source "$SCRIPT_DIR/menus/main_menu.sh"
source "$SCRIPT_DIR/menus/sql_mode.sh"

trap 'printf "\nGoodbye!\n"; exit 0' INT

# ./main.sh --sql: type SQL statements instead of using the menus.
if [[ "${1:-}" == --sql ]]; then
  sql_mode
else
  main_menu
fi
