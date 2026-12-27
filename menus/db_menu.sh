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

# handle_delete_rows
# Ask for a table name and an optional filter, show how many rows match, and
# delete them after a y/N confirmation. ENTER at the table name or CTRL+D at
# any prompt cancels.
handle_delete_rows() {
  local table count answer status=0

  ask_table || return 0
  table=$ASKED_TABLE
  ask_filter "$table" || return 0

  count=$((${#FILTER_LINES[@]} - 1))
  if [[ "$count" -eq 0 ]]; then
    printf "\n  ✗ No rows found.\n\n"
    return 0
  fi

  if ! read -rp "Delete $count row(s) from '$table'? This cannot be undone. [y/N] ❯ " answer ||
    [[ ! "$answer" =~ ^[Yy]$ ]]; then
    print_cancelled
    return 0
  fi

  if [[ -z "$FILTER_COL" ]]; then
    delete_rows "$table" || status=$?
  else
    delete_rows "$table" "$FILTER_COL" "$FILTER_VALUE" || status=$?
  fi

  if [[ "$status" -eq "$OK" ]]; then
    printf "\n  ✓ %d row(s) deleted from '%s'.\n\n" "$count" "$table"
  else
    print_error "$status" Table
  fi
}

# handle_update_rows
# Ask for a table name, an optional filter, a column to set and its new value,
# show how many rows match, and update them after a y/N confirmation. ENTER at
# the table name or the column to set, or CTRL+D at any prompt, cancels.
handle_update_rows() {
  local table count set_col set_value type i answer status
  local -a filter=()

  ask_table || return 0
  table=$ASKED_TABLE
  ask_filter "$table" || return 0

  count=$((${#FILTER_LINES[@]} - 1))
  if [[ "$count" -eq 0 ]]; then
    printf "\n  ✗ No rows found.\n\n"
    return 0
  fi
  [[ -n "$FILTER_COL" ]] && filter=("$FILTER_COL" "$FILTER_VALUE")

  while true; do
    read -rp "Column to set ❯ " set_col && [[ -n "$set_col" ]] || { print_cancelled; return 0; }

    status=0
    i=$(column_index "$table" "$set_col") || status=$?
    if [[ "$status" -eq "$OK" && "$i" -eq 0 && "$count" -gt 1 ]]; then
      status=$ROW_KEY_ON_MANY
    fi
    [[ "$status" -eq "$OK" ]] && break

    print_error "$status" Column
    case "$status" in
    "$ROW_UNKNOWN_COLUMN" | "$ROW_KEY_ON_MANY") ;;
    *) return 0 ;; # table gone or unreadable: asking again cannot help
    esac
  done

  type=$(column_type "$table" "$set_col")

  while true; do
    read -rp "$set_col ($type) = " set_value || { print_cancelled; return 0; }

    status=0
    check_update "$table" "$set_col" "$set_value" "${filter[@]}" || status=$?
    [[ "$status" -eq "$OK" ]] && break

    print_error "$status" Column
    case "$status" in
    "$ROW_EMPTY_PK" | "$ROW_TYPE_MISMATCH" | "$ROW_DUPLICATE_PK") ;;
    *) return 0 ;;
    esac
  done

  if ! read -rp "Set $set_col = '$set_value' on $count row(s) of '$table'? [y/N] ❯ " answer ||
    [[ ! "$answer" =~ ^[Yy]$ ]]; then
    print_cancelled
    return 0
  fi

  status=0
  update_rows "$table" "$set_col" "$set_value" "${filter[@]}" || status=$?

  if [[ "$status" -eq "$OK" ]]; then
    printf "\n  ✓ %d row(s) updated in '%s'.\n\n" "$count" "$table"
  else
    print_error "$status" Column
  fi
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
    6) handle_delete_rows ;;
    7) handle_update_rows ;;
    8) break ;;
    *)
      printf "\n! Invalid selection. Please try again.\n\n"
      ;;
    esac
  done

  printf "\n"
}
