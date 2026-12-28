#!/usr/bin/env bash
#
# The main menu and its database screens.
#

handle_create_db() {
  local name

  read -rp "New database name ❯ " name && [[ -n "$name" ]] || return 0

  create_db "$name" && print_ok "Database '$name' created."
  ui_pause
}

handle_list_dbs() {
  local -a dbs=()
  mapfile -t dbs < <(list_dbs)

  if ((${#dbs[@]} == 0)); then
    print_fail "No databases found."
  else
    print_grid "${dbs[@]}"
    printf '\n  %d database(s).\n\n' "${#dbs[@]}"
  fi
  ui_pause
}

# choose_db TITLE
# Let the user pick a database; sets CHOSEN. Returns 1 if there is none or
# the user cancels.
choose_db() {
  local -a dbs=()
  mapfile -t dbs < <(list_dbs)

  if ((${#dbs[@]} == 0)); then
    print_fail "No databases found."
    ui_pause
    return 1
  fi

  choose_name "$1" "${dbs[@]}"
}

handle_connect_db() {
  choose_db "Connect to which database?" || return 0
  connect_db "$CHOSEN" || { ui_pause; return 0; }

  db_menu
  disconnect_db
}

handle_drop_db() {
  local name

  choose_db "Drop which database?" || return 0
  name=$CHOSEN

  ui_confirm "Delete '$name' and all its tables? This cannot be undone." || return 0
  drop_db "$name" && print_ok "Database '$name' dropped."
  ui_pause
}

print_banner() {
  cat <<'BANNER'
  ╔════════════════════════════════════════════╗
  ║                  ShellDB                   ║
  ║         DATABASE MANAGEMENT SYSTEM         ║
  ║    Your data. Your shell. Your control.    ║
  ╚════════════════════════════════════════════╝
BANNER
  printf '  %sVersion %s · Built with Bash%s\n\n' "$DIM" "$APP_VERSION" "$RESET"
}

main_menu() {
  local options=(
    "Create Database"
    "List Databases"
    "Connect to Database"
    "Drop Database"
    "Exit"
  )

  while true; do
    ui_screen "$APP_NAME"
    print_banner
    ask_menu "${options[@]}" || break

    case "$CHOICE" in
    1) handle_create_db ;;
    2) handle_list_dbs ;;
    3) handle_connect_db ;;
    4) handle_drop_db ;;
    5) break ;;
    esac
  done

  printf '\nGoodbye!\n'
}
