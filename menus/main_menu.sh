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

  case "$status" in
  "$OK") printf "\n  ✓ '%s' created successfully!\n\n" "$new_db" ;;
  "$VALIDATE_EMPTY") printf "\n  ✗ Database name cannot be empty.\n\n" ;;
  "$VALIDATE_TOO_LONG") printf "\n  ✗ Database name exceeds 63 characters.\n\n" ;;
  "$VALIDATE_BAD_CHAR") printf "\n  ✗ Database name may only contain letters, digits, and underscores.\n\n" ;;
  "$VALIDATE_BAD_FIRST_CHAR") printf "\n  ✗ Database name must start with a letter or underscore.\n\n" ;;
  "$DB_ALREADY_EXISTS") printf "\n  ✗ Database already exists.\n\n" ;;
  *) printf "\n  ✗ Failed to create database (error %d).\n\n" "$status" ;;
  esac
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
    3) break ;;
    *)
      printf "\n! Invalid selection. Please try again.\n\n"
      ;;
    esac
  done

  printf "\nGoodbye!\n"
}
