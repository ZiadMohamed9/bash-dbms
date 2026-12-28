#!/usr/bin/env bash
#
# The menu shown while connected to a database, and its table screens.
#

# ask_table TITLE
# Let the user pick a table; sets TABLE. Returns 1 if there is none or the
# user cancels.
ask_table() {
  local -a tables=()
  mapfile -t tables < <(list_tables)

  if ((${#tables[@]} == 0)); then
    print_fail "No tables found."
    ui_pause
    return 1
  fi

  choose_name "$1" "${tables[@]}" || return 1
  TABLE=$CHOSEN
}

# show_rows
# Print select_rows' output ($1) as a table with a row count.
show_rows() {
  local rows
  rows=$(($(printf '%s\n' "$1" | wc -l) - 1))

  if ((rows == 0)); then
    print_fail "No rows found."
  else
    print_box <<<"$1"
    printf '\n  %d row(s).\n\n' "$rows"
  fi
}

handle_create_table() {
  local table line
  local -a specs=()

  read -rp "Table name ❯ " table && [[ -n "$table" ]] || return 0

  printf '  %sColumns as name:type (int or string, default string); the first is the primary key.%s\n' "$DIM" "$RESET"
  printf '  %se.g. id:int name age:int%s\n' "$DIM" "$RESET"
  read -rp "Columns ❯ " line && [[ -n "$line" ]] || return 0
  read -ra specs <<<"$line"

  create_table "$table" "${specs[@]}" && print_ok "Table '$table' created."
  ui_pause
}

handle_list_tables() {
  local -a tables=()
  mapfile -t tables < <(list_tables)

  if ((${#tables[@]} == 0)); then
    print_fail "No tables found."
  else
    print_grid "${tables[@]}"
    printf '\n  %d table(s).\n\n' "${#tables[@]}"
  fi
  ui_pause
}

handle_drop_table() {
  ask_table "Drop which table?" || return 0

  ui_confirm "Delete table '$TABLE' and all its rows? This cannot be undone." || return 0
  drop_table "$TABLE" && print_ok "Table '$TABLE' dropped."
  ui_pause
}

# Rows are typed one per line until an empty line: values in column order,
# quotes around values with spaces (split_words, lib/parse.sh).
handle_insert_row() {
  local line inserted=0

  ask_table "Insert into which table?" || return 0

  printf '\n  %sINSERT INTO %s%s  %s%s%s\n' "$BOLD" "$TABLE" "$RESET" \
    "$DIM" "$(table_columns "$TABLE" | paste -sd' ')" "$RESET"
  printf '  %sOne row per line, e.g. 1 "Mohamed Mostafa" 30 ("" = empty). ENTER when done.%s\n\n' "$DIM" "$RESET"

  while read -rp "❯ " line && [[ -n "$line" ]]; do
    split_words "$line" || continue
    if insert_row "$TABLE" "${WORDS[@]}"; then
      printf '  %s✓ Row inserted.%s\n' "$GREEN" "$RESET"
      inserted=$((inserted + 1))
    fi
  done

  print_ok "$inserted row(s) inserted into '$TABLE'."
  ui_pause
}

handle_select_rows() {
  local output value
  local -a names=()

  ask_table "Select from which table?" || return 0
  mapfile -t names < <(table_columns "$TABLE" | cut -d: -f1)

  if choose_name "Filter by which column? (ENTER for all rows)" "${names[@]}"; then
    read -rp "$CHOSEN = " value || return 0
    output=$(select_rows "$TABLE" "$CHOSEN" "$value") || { ui_pause; return 0; }
  else
    output=$(select_rows "$TABLE") || { ui_pause; return 0; }
  fi

  show_rows "$output"
  ui_pause
}

handle_delete_row() {
  local output key

  ask_table "Delete from which table?" || return 0
  output=$(select_rows "$TABLE") || { ui_pause; return 0; }
  show_rows "$output"

  read -rp "Primary key of the row to delete (ENTER to cancel) ❯ " key && [[ -n "$key" ]] || return 0
  ui_confirm "Delete the row with key '$key'?" || return 0

  delete_row "$TABLE" "$key" && print_ok "Row deleted."
  ui_pause
}

handle_update_row() {
  local output key value
  local -a names=()

  ask_table "Update which table?" || return 0
  output=$(select_rows "$TABLE") || { ui_pause; return 0; }
  show_rows "$output"

  read -rp "Primary key of the row to update (ENTER to cancel) ❯ " key && [[ -n "$key" ]] || return 0
  mapfile -t names < <(table_columns "$TABLE" | cut -d: -f1)
  choose_name "Which column?" "${names[@]}" || return 0
  read -rp "New value for $CHOSEN ❯ " value || return 0

  update_row "$TABLE" "$key" "$CHOSEN" "$value" && print_ok "Row updated."
  ui_pause
}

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

  while true; do
    ui_screen "$APP_NAME" "$CURRENT_DB"
    ask_menu "${options[@]}" || break

    case "$CHOICE" in
    1) handle_create_table ;;
    2) handle_list_tables ;;
    3) handle_drop_table ;;
    4) handle_insert_row ;;
    5) handle_select_rows ;;
    6) handle_delete_row ;;
    7) handle_update_row ;;
    8) break ;;
    esac
  done
}
