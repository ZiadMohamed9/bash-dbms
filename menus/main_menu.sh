#!/usr/bin/env bash

handle_create_db() {
  local new_db
  local status=0

  # CTRL+D at this prompt: go back to the menu instead of crashing.
  if ! read -rp "New Database Name ❯ " new_db; then
    printf "\n"
    return 0
  fi

  create_db "$new_db" || status=$?

  if [[ "$status" -eq "$OK" ]]; then
    printf "\n  ✓ '%s' created successfully!\n\n" "$new_db"
  else
    printf "\n  ✗ %s\n\n" "$(error_message "$status" Database)"
  fi
}

handle_list_dbs() {
  local -a databases
  local i

  # The exit status of a process substitution is lost, so decide
  # "empty" from the array itself rather than from list_dbs's code.
  mapfile -t databases < <(list_dbs)

  if [[ "${#databases[@]}" -eq 0 ]]; then
    printf "\n  ✗ No databases found.\n\n"
    return 0
  fi

  printf "\nAvailable databases\n\n"
  {
    printf "  #\tDatabase Name\n"

    for ((i = 0; i < ${#databases[@]}; i++)); do
      printf "  %d\t%s\n" "$((i + 1))" "${databases[i]}"
    done
  } | column -t -s $'\t'

  printf "\n%d database(s) found.\n\n" "${#databases[@]}"
}

# choose_db
# Show the numbered databases and let the user pick one by number.
# Sets CHOSEN_DB on success. Returns 1 when there is nothing to choose
# or the user backs out (ENTER or CTRL+D), so callers can simply
# `choose_db || return 0`.
choose_db() {
  local -a databases
  local i option

  CHOSEN_DB="" # never hand back a choice from an earlier call

  mapfile -t databases < <(list_dbs)

  if [[ "${#databases[@]}" -eq 0 ]]; then
    printf "\n  ✗ No databases found.\n\n"
    return 1
  fi

  printf "\nAvailable databases\n\n"
  {
    printf "  #\tDatabase Name\n"

    for ((i = 0; i < ${#databases[@]}; i++)); do
      printf "  %d\t%s\n" "$((i + 1))" "${databases[i]}"
    done
  } | column -t -s $'\t'

  printf "\nEnter the number of the database to select it, or press ENTER to cancel.\n"

  while true; do
    if ! read -rp "$APP_PROMPT" option || [[ -z "$option" ]]; then
      printf "\n"
      return 1
    fi

    if [[ "$option" =~ ^[1-9][0-9]*$ ]] && ((option >= 1 && option <= ${#databases[@]})); then
      CHOSEN_DB="${databases[option - 1]}"
      return 0
    else
      printf "\n! Invalid selection. Please try again.\n\n"
    fi
  done
}

handle_connect_db() {
  local status=0

  choose_db || return 0

  connect_db "$CHOSEN_DB" || status=$?

  if [[ "$status" -ne "$OK" ]]; then
    printf "\n  ✗ %s\n\n" "$(error_message "$status" Database)"
    return 0
  fi

  db_menu
  disconnect_db
}

handle_drop_db() {
  local db_name answer
  local status=0

  choose_db || return 0
  db_name=$CHOSEN_DB

  if ! read -rp "Delete '$db_name' and all its data? This cannot be undone. [y/N] ❯ " answer; then
    printf "\n"
    return 0
  fi

  if [[ ! "$answer" =~ ^[Yy]$ ]]; then
    printf "\n  Cancelled.\n\n"
    return 0
  fi

  drop_db "$db_name" || status=$?

  if [[ "$status" -eq "$OK" ]]; then
    printf "\n  ✓ '%s' dropped.\n\n" "$db_name"
  else
    printf "\n  ✗ %s\n\n" "$(error_message "$status" Database)"
  fi
}

main_menu() {
  clear
  cat <<'EOF'
╔════════════════════════════════════════════╗
║                                            ║
║                 ShellDB                    ║
║                                            ║
║         DATABASE MANAGEMENT SYSTEM         ║
║                                            ║
║    Your data. Your shell. Your control.    ║
║                                            ║
╚════════════════════════════════════════════╝
EOF

  echo
  echo "  Version: $APP_VERSION"
  echo "  Built with Bash"
  echo
  echo "  Welcome, ShellDB is ready!"
  echo
  echo "━━━━━━━━━━━━━━━━━ MAIN MENU ━━━━━━━━━━━━━━━━━"
  echo

  local options=(
    "Create Database"
    "List Databases"
    "Connect to Database"
    "Drop Database"
    "Exit"
  )
  local option

  while true; do
    for ((i = 0; i < ${#options[@]}; i++)); do
      printf "%d) %s\n" "$((i + 1))" "${options[$i]}"
    done
    printf "\n"

    read -rp "$APP_PROMPT" option || break # if user pressed CTRL+D, break the loop

    case "$option" in
    1) handle_create_db ;;
    2) handle_list_dbs ;;
    3) handle_connect_db ;;
    4) handle_drop_db ;;
    5) break ;;
    *)
      printf "\n! Invalid selection. Please try again.\n\n"
      ;;
    esac
  done

  printf "\nGoodbye!\n"
}
