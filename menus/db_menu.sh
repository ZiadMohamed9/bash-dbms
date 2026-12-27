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

# ask_table
# Ask for a table name until it names an existing table; sets ASKED_TABLE.
# Returns 1 when the user cancels (ENTER or CTRL+D) or when asking again
# cannot help (not connected, database gone).
ask_table() {
  local status

  printf "\nPress ENTER at the table name to cancel.\n"

  while true; do
    read -rp "Table name ❯ " ASKED_TABLE || { print_cancelled; return 1; }
    [[ -n "$ASKED_TABLE" ]] || { print_cancelled; return 1; }

    status=0
    table_exists "$ASKED_TABLE" || status=$?
    [[ "$status" -eq "$OK" ]] && return 0

    print_error "$status" Table
    case "$status" in
    "$DB_NOT_CONNECTED" | "$DB_DOES_NOT_EXIST") return 1 ;;
    esac
  done
}

# handle_drop_table
# Ask for a table name, confirm, and drop it.
# ENTER at the table name or CTRL+D at any prompt cancels.
handle_drop_table() {
  local table answer status=0

  ask_table || return 0
  table=$ASKED_TABLE

  if ! read -rp "Delete '$table' and all its data? This cannot be undone. [y/N] ❯ " answer ||
    [[ ! "$answer" =~ ^[Yy]$ ]]; then
    print_cancelled
    return 0
  fi

  drop_table "$table" || status=$?

  if [[ "$status" -eq "$OK" ]]; then
    printf "\n  ✓ Table '%s' dropped.\n\n" "$table"
  else
    print_error "$status" Table
  fi
}

# handle_insert_row
# Ask for a table name and a value for each column, checking each answer with
# the engine's rules. ENTER at the table name or CTRL+D at any prompt cancels.
handle_insert_row() {
  local table col col_name col_type val label i status
  local -a columns=() values=()

  ask_table || return 0
  table=$ASKED_TABLE

  mapfile -t columns < <(table_columns "$table")

  for ((i = 0; i < ${#columns[@]}; i++)); do
    col=${columns[i]}
    col_name=${col%%:*}
    col_type=${col#*:}

    label="$col_name ($col_type)"
    [[ "$i" -eq 0 ]] && label+=" [primary key]"

    while true; do
      read -rp "$label ❯ " val || { print_cancelled; return 0; }

      status=0
      check_value "$table" "$i" "$val" || status=$?
      [[ "$status" -eq "$OK" ]] && break

      print_error "$status" Column
      case "$status" in
      "$ROW_EMPTY_PK" | "$ROW_TYPE_MISMATCH" | "$ROW_DUPLICATE_PK") ;;
      *) return 0 ;; # table gone or unreadable: asking again cannot help
      esac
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

# ask_filter TABLE
# Ask for an optional "column = value" filter and run select_rows with it.
# Sets FILTER_COL and FILTER_VALUE (both empty for "all rows") and
# FILTER_LINES (select_rows' output: the header, then one line per matching
# row). A wrong column or value is asked again. Returns 1 when the user
# cancels (CTRL+D) or on an error asking again cannot fix.
ask_filter() {
  local table=$1
  local type output status

  FILTER_COL="" FILTER_VALUE="" FILTER_LINES=()

  printf "Columns: %s\n" "$(table_columns "$table" | paste -sd ' ')"

  while true; do
    read -rp "Filter by column (ENTER for all rows) ❯ " FILTER_COL || { print_cancelled; return 1; }
    [[ -z "$FILTER_COL" ]] && break

    status=0
    type=$(column_type "$table" "$FILTER_COL") || status=$?
    [[ "$status" -eq "$OK" ]] && break

    print_error "$status" Column
    [[ "$status" -eq "$ROW_UNKNOWN_COLUMN" ]] || return 1
  done

  while true; do
    status=0
    if [[ -z "$FILTER_COL" ]]; then
      output=$(select_rows "$table") || status=$?
    else
      read -rp "$FILTER_COL ($type) = " FILTER_VALUE || { print_cancelled; return 1; }
      output=$(select_rows "$table" "$FILTER_COL" "$FILTER_VALUE") || status=$?
    fi

    [[ "$status" -eq "$OK" ]] && break

    print_error "$status" Column
    [[ "$status" -eq "$ROW_TYPE_MISMATCH" ]] || return 1 # only a bad value is worth asking again
  done

  mapfile -t FILTER_LINES <<<"$output"
}

# handle_select_rows
# Ask for a table name, optionally filter by one column value, and print the
# matching rows as a formatted table. ENTER at the table name or CTRL+D at any
# prompt cancels.
handle_select_rows() {
  ask_table || return 0
  ask_filter "$ASKED_TABLE" || return 0

  if [[ "${#FILTER_LINES[@]}" -le 1 ]]; then
    printf "\n  ✗ No rows found.\n\n"
    return 0
  fi

  printf "\n"
  printf "  %s\n" "${FILTER_LINES[@]}" | column -t -s $'\t'
  printf "\n%d row(s) found.\n\n" "$((${#FILTER_LINES[@]} - 1))"
}

# ask_row TABLE
# Ask for a primary key until it names one of TABLE's rows, and show that row.
# Sets ROW_KEY_COL (the key column's name) and ROW_KEY. Returns 1 when the
# user cancels (ENTER or CTRL+D) or on an error asking again cannot fix.
ask_row() {
  local table=$1
  local key_col output status
  local -a lines=()

  key_col=$(table_columns "$table" | head -n 1)
  ROW_KEY_COL=${key_col%%:*}

  while true; do
    read -rp "$ROW_KEY_COL (${key_col#*:}) [primary key] ❯ " ROW_KEY && [[ -n "$ROW_KEY" ]] ||
      { print_cancelled; return 1; }

    status=0
    output=$(select_rows "$table" "$ROW_KEY_COL" "$ROW_KEY") || status=$?

    if [[ "$status" -ne "$OK" ]]; then
      print_error "$status" Column
      [[ "$status" -eq "$ROW_TYPE_MISMATCH" ]] || return 1
      continue
    fi

    mapfile -t lines <<<"$output"
    if [[ "${#lines[@]}" -gt 1 ]]; then
      printf "\n"
      printf "  %s\n" "${lines[@]}" | column -t -s $'\t'
      printf "\n"
      return 0
    fi

    printf "\n  ✗ No row with this primary key.\n\n"
  done
}

# handle_delete_row
# Ask for a table name and a primary key, show the row, and delete it after a
# y/N confirmation. ENTER at the table name or key, or CTRL+D at any prompt,
# cancels.
handle_delete_row() {
  local table answer status=0

  ask_table || return 0
  table=$ASKED_TABLE
  ask_row "$table" || return 0

  if ! read -rp "Delete this row from '$table'? This cannot be undone. [y/N] ❯ " answer ||
    [[ ! "$answer" =~ ^[Yy]$ ]]; then
    print_cancelled
    return 0
  fi

  delete_row "$table" "$ROW_KEY" || status=$?

  if [[ "$status" -eq "$OK" ]]; then
    printf "\n  ✓ Row deleted from '%s'.\n\n" "$table"
  else
    print_error "$status" Table
  fi
}

# handle_update_row
# Ask for a table name and a primary key, show the row, then a column and its
# new value. A wrong column or value is asked again. ENTER at the table name,
# key or column, or CTRL+D at any prompt, cancels.
handle_update_row() {
  local table col type value status

  ask_table || return 0
  table=$ASKED_TABLE
  ask_row "$table" || return 0

  while true; do
    read -rp "Column to set ❯ " col && [[ -n "$col" ]] || { print_cancelled; return 0; }

    status=0
    type=$(column_type "$table" "$col") || status=$?
    [[ "$status" -eq "$OK" ]] && break

    print_error "$status" Column
    [[ "$status" -eq "$ROW_UNKNOWN_COLUMN" ]] || return 0
  done

  # update_row writes only when the value is valid, so calling it is the check.
  while true; do
    read -rp "$col ($type) = " value || { print_cancelled; return 0; }

    status=0
    update_row "$table" "$ROW_KEY" "$col" "$value" || status=$?

    if [[ "$status" -eq "$OK" ]]; then
      printf "\n  ✓ Row updated in '%s'.\n\n" "$table"
      return 0
    fi

    print_error "$status" Column
    case "$status" in
    "$ROW_EMPTY_PK" | "$ROW_TYPE_MISMATCH" | "$ROW_DUPLICATE_PK") ;;
    *) return 0 ;; # table gone or unreadable: asking again cannot help
    esac
  done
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
    6) handle_delete_row ;;
    7) handle_update_row ;;
    8) break ;;
    *)
      printf "\n! Invalid selection. Please try again.\n\n"
      ;;
    esac
  done

  printf "\n"
}
