#!/usr/bin/env bash

# db_menu
# The screen shown while connected to CURRENT_DB. Returns when the user
# picks "Back" or presses CTRL+D; the caller disconnects.
db_menu() {
  local options=(
    "Create Table"
    "List Tables"
    "Drop Table"
    "Insert Into Table"
    "Select From Table"
    "Delete From Table"
    "Update Row"
    "Back to Main Menu"
  )
  local option i

  clear
  printf "━━━━━━━━━━ DATABASE: %s ━━━━━━━━━━\n\n" "$CURRENT_DB"

  while true; do
    for ((i = 0; i < ${#options[@]}; i++)); do
      printf "%d) %s\n" "$((i + 1))" "${options[i]}"
    done
    printf "\n"

    read -rp "$APP_NAME/$CURRENT_DB ❯ " option || break

    case "$option" in
    [1-7])
      # Table operations are not built yet.
      printf "\n  ! %s is not implemented yet.\n\n" "${options[option - 1]}"
      ;;
    8) break ;;
    *)
      printf "\n! Invalid selection. Please try again.\n\n"
      ;;
    esac
  done

  printf "\n"
}