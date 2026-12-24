#!/usr/bin/env bash

# print_error STATUS SUBJECT
# Show the message for STATUS in the menu's error style.
print_error() {
  printf "\n  ✗ %s\n\n" "$(error_message "$1" "$2")"
}

# print_cancelled
# Tell the user the current action was cancelled.
print_cancelled() {
  printf "\n  Cancelled.\n\n"
}

# handle_create_table
# Ask for the table name, the number of columns, then each column's name and
# type, re-asking after any invalid answer. ENTER at the table name or CTRL+D
# at any prompt cancels.
handle_create_table() {
  local table count choice col_name col_type i label status
  local -a specs=()
  local -A seen=()

  printf "\nPress ENTER at the table name to cancel.\n"

  while true; do
    read -rp "Table name ❯ " table || { print_cancelled; return 0; }
    [[ -n "$table" ]] || { print_cancelled; return 0; }

    status=0
    table_exists "$table" || status=$?

    case "$status" in
    "$TABLE_DOES_NOT_EXIST") break ;;
    "$OK") print_error "$TABLE_ALREADY_EXISTS" Table ;;
    "$VALIDATE_EMPTY" | "$VALIDATE_TOO_LONG" | "$VALIDATE_BAD_CHAR" | "$VALIDATE_BAD_FIRST_CHAR")
      print_error "$status" Table
      ;;
    *) # not connected, database gone, ...: asking again cannot help
      print_error "$status" Table
      return 0
      ;;
    esac
  done

  while true; do
    read -rp "Number of columns ❯ " count || { print_cancelled; return 0; }
    [[ "$count" =~ ^[1-9][0-9]*$ ]] && break
    printf "\n  ✗ Enter a whole number greater than 0.\n\n"
  done

  for ((i = 1; i <= count; i++)); do
    label="Column $i name"
    [[ "$i" -eq 1 ]] && label+=" (primary key)"

    while true; do
      read -rp "$label ❯ " col_name || { print_cancelled; return 0; }

      status=0
      validate_name "$col_name" || status=$?
      if [[ "$status" -eq "$OK" && -n "${seen[$col_name]:-}" ]]; then
        status=$TABLE_DUPLICATE_COLUMN
      fi

      [[ "$status" -eq "$OK" ]] && break
      print_error "$status" Column
    done

    while true; do
      read -rp "Column $i type: 1) int  2) string ❯ " choice || { print_cancelled; return 0; }

      case "$choice" in
      1) col_type=int && break ;;
      2) col_type=string && break ;;
      *) print_error "$TABLE_BAD_TYPE" Column ;;
      esac
    done

    seen[$col_name]=1
    specs+=("$col_name:$col_type")
  done

  status=0
  create_table "$table" "${specs[@]}" || status=$?

  if [[ "$status" -eq "$OK" ]]; then
    printf "\n  ✓ Table '%s' created with %d column(s).\n\n" "$table" "$count"
  else
    print_error "$status" Table
  fi
}

# handle_list_tables
# Show the tables of the connected database as a numbered list.
handle_list_tables() {
  local -a tables
  local i status=0

  # Check the connection here: list_tables's status is lost inside < <( ).
  require_connected_db || status=$?
  if [[ "$status" -ne "$OK" ]]; then
    print_error "$status" Database
    return 0
  fi

  mapfile -t tables < <(list_tables)

  if [[ "${#tables[@]}" -eq 0 ]]; then
    printf "\n  ✗ No tables found.\n\n"
    return 0
  fi

  printf "\nTables in %s\n\n" "$CURRENT_DB"
  {
    printf "  #\tTable Name\n"

    for ((i = 0; i < ${#tables[@]}; i++)); do
      printf "  %d\t%s\n" "$((i + 1))" "${tables[i]}"
    done
  } | column -t -s $'\t'

  printf "\n%d table(s) found.\n\n" "${#tables[@]}"
}

# handle_drop_table
# Ask for a table name, confirm, and drop it.
# ENTER at the table name or CTRL+D at any prompt cancels.
handle_drop_table() {
  local table answer status=0

  printf "\nPress ENTER at the table name to cancel.\n"

  while true; do
    read -rp "Table name ❯ " table || { print_cancelled; return 0; }
    [[ -n "$table" ]] || { print_cancelled; return 0; }

    status=0
    table_exists "$table" || status=$?

    case "$status" in
    "$OK") break ;;
    "$TABLE_DOES_NOT_EXIST" | "$VALIDATE_EMPTY" | "$VALIDATE_TOO_LONG" | "$VALIDATE_BAD_CHAR" | "$VALIDATE_BAD_FIRST_CHAR")
      print_error "$status" Table
      ;;
    *) # not connected, database gone, ...: asking again cannot help
      print_error "$status" Table
      return 0
      ;;
    esac
  done

  if ! read -rp "Delete '$table' and all its data? This cannot be undone. [y/N] ❯ " answer; then
    print_cancelled
    return 0
  fi

  if [[ ! "$answer" =~ ^[Yy]$ ]]; then
    print_cancelled
    return 0
  fi

  status=0
  drop_table "$table" || status=$?

  if [[ "$status" -eq "$OK" ]]; then
    printf "\n  ✓ Table '%s' dropped.\n\n" "$table"
  else
    print_error "$status" Table
  fi
}

# handle_insert_row
# Ask for a table name and a value for each column, validating along the way.
# ENTER at the table name or CTRL+D at any prompt cancels.
handle_insert_row() {
  local table col col_name col_type val label i status
  local -a columns=() values=()

  printf "\nPress ENTER at the table name to cancel.\n"

  while true; do
    read -rp "Table name ❯ " table || { print_cancelled; return 0; }
    [[ -n "$table" ]] || { print_cancelled; return 0; }

    status=0
    table_exists "$table" || status=$?

    case "$status" in
    "$OK") break ;;
    "$TABLE_DOES_NOT_EXIST" | "$VALIDATE_EMPTY" | "$VALIDATE_TOO_LONG" | "$VALIDATE_BAD_CHAR" | "$VALIDATE_BAD_FIRST_CHAR")
      print_error "$status" Table
      ;;
    *) # not connected, database gone, ...: asking again cannot help
      print_error "$status" Table
      return 0
      ;;
    esac
  done

  mapfile -t columns < <(table_columns "$table")

  for ((i = 0; i < ${#columns[@]}; i++)); do
    col=${columns[i]}
    col_name=${col%%:*}
    col_type=${col#*:}

    label="$col_name ($col_type)"
    [[ "$i" -eq 0 ]] && label+=" [primary key]"

    while true; do
      read -rp "$label ❯ " val || { print_cancelled; return 0; }

      if [[ "$i" -eq 0 && -z "$val" ]]; then
        print_error "$ROW_EMPTY_PK" Column
        continue
      fi

      if [[ "$col_type" == int && ! "$val" =~ ^-?[0-9]+$ ]]; then
        print_error "$ROW_TYPE_MISMATCH" Column
        continue
      fi

      break
    done

    values+=("$val")
  done

  status=0
  insert_row "$table" "${values[@]}" || status=$?

  if [[ "$status" -eq "$OK" ]]; then
    printf "\n  ✓ Row inserted into '%s'.\n\n" "$table"
  else
    print_error "$status" Table
  fi
}

# handle_select_rows
# Ask for a table name, optionally filter by one column value, and print the
# matching rows as a formatted table. ENTER at the table name or CTRL+D at any
# prompt cancels.
handle_select_rows() {
  local table choice col col_name col_type filter_col="" filter_val="" i status
  local -a columns=() lines=()

  printf "\nPress ENTER at the table name to cancel.\n"

  while true; do
    read -rp "Table name ❯ " table || { print_cancelled; return 0; }
    [[ -n "$table" ]] || { print_cancelled; return 0; }

    status=0
    table_exists "$table" || status=$?

    case "$status" in
    "$OK") break ;;
    "$TABLE_DOES_NOT_EXIST" | "$VALIDATE_EMPTY" | "$VALIDATE_TOO_LONG" | "$VALIDATE_BAD_CHAR" | "$VALIDATE_BAD_FIRST_CHAR")
      print_error "$status" Table
      ;;
    *) # not connected, database gone, ...: asking again cannot help
      print_error "$status" Table
      return 0
      ;;
    esac
  done

  while true; do
    read -rp "Select: 1) All rows  2) Filter by column ❯ " choice || { print_cancelled; return 0; }
    case "$choice" in
    1 | 2) break ;;
    *) printf "\n! Invalid selection. Please try again.\n\n" ;;
    esac
  done

  if [[ "$choice" -eq 2 ]]; then
    mapfile -t columns < <(table_columns "$table")

    while true; do
      read -rp "Column name ❯ " filter_col || { print_cancelled; return 0; }
      col_type=""
      for col in "${columns[@]}"; do
        col_name=${col%%:*}
        if [[ "$col_name" == "$filter_col" ]]; then
          col_type=${col#*:}
          break
        fi
      done
      [[ -n "$col_type" ]] && break
      print_error "$ROW_UNKNOWN_COLUMN" Column
    done

    while true; do
      read -rp "$filter_col ($col_type) ❯ " filter_val || { print_cancelled; return 0; }
      if [[ "$col_type" == int && ! "$filter_val" =~ ^-?[0-9]+$ ]]; then
        print_error "$ROW_TYPE_MISMATCH" Column
        continue
      fi
      break
    done

    mapfile -t lines < <(select_rows "$table" "$filter_col" "$filter_val")
  else
    mapfile -t lines < <(select_rows "$table")
  fi

  if [[ "${#lines[@]}" -le 1 ]]; then
    printf "\n  ✗ No rows found.\n\n"
    return 0
  fi

  printf "\n"
  {
    for ((i = 0; i < ${#lines[@]}; i++)); do
      printf "  %s\n" "${lines[i]}"
    done
  } | column -t -s $'\t'

  printf "\n%d row(s) found.\n\n" "$(( ${#lines[@]} - 1 ))"
}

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
    1) handle_create_table ;;
    2) handle_list_tables ;;
    3) handle_drop_table ;;
    4) handle_insert_row ;;
    5) handle_select_rows ;;
    [6-7])
      # Not built yet.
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