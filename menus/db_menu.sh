#!/usr/bin/env bash

# choose_table
# Pick a table of the connected database by number.
# Sets CHOSEN_TABLE on success; returns 1 on cancel or when there are none.
choose_table() {
  local -a tables
  local status=0

  CHOSEN_TABLE="" # never hand back a choice from an earlier call

  # Check the connection here: list_tables's status is lost inside < <( ).
  require_connected_db || status=$?
  if [[ "$status" -ne "$OK" ]]; then
    print_error "$status" Database
    return 1
  fi

  mapfile -t tables < <(list_tables)
  choose_item table "${tables[@]}" || return 1

  CHOSEN_TABLE=$CHOSEN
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
# Pick a table, confirm, then delete it.
handle_drop_table() {
  local table answer
  local status=0

  choose_table || return 0
  table=$CHOSEN_TABLE

  if ! read -rp "Delete table '$table' and all its rows? This cannot be undone. [y/N] ❯ " answer; then
    print_cancelled
    return 0
  fi

  if [[ ! "$answer" =~ ^[Yy]$ ]]; then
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
# Pick a table, then ask for one value per column, checking each answer
# right away and re-asking until it is valid. CTRL+D cancels.
handle_insert_row() {
  local table name type label value i
  local status=0
  local -a columns values=()

  choose_table || return 0
  table=$CHOSEN_TABLE

  mapfile -t columns < <(table_columns "$table")

  printf "\nNew row for '%s'. Press CTRL+D to cancel.\n" "$table"

  for ((i = 0; i < ${#columns[@]}; i++)); do
    name=${columns[i]%%$'\t'*}
    type=${columns[i]#*$'\t'}

    label="$name ($type"
    [[ "$i" -eq 0 ]] && label+=", primary key"
    label+=")"

    while true; do
      read -rp "$label ❯ " value || { print_cancelled; return 0; }

      status=0
      if [[ "$i" -eq 0 && -z "$value" ]]; then
        status=$ROW_EMPTY_KEY
      else
        validate_value "$type" "$value" || status=$?
      fi

      if [[ "$status" -eq "$OK" && "$i" -eq 0 ]] && key_exists "$table" "$value"; then
        status=$ROW_DUPLICATE_KEY
      fi

      [[ "$status" -eq "$OK" ]] && break
      print_error "$status" Column
    done

    values+=("$value")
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
# Pick a table, optionally a column and a value to filter on, then show the
# matching rows as a boxed table. CTRL+D cancels.
handle_select_rows() {
  local table column value line type="" names=""
  local status=0
  local -a columns rows

  choose_table || return 0
  table=$CHOSEN_TABLE

  mapfile -t columns < <(table_columns "$table")
  for line in "${columns[@]}"; do
    names+="${names:+, }${line%%$'\t'*}"
  done

  printf "\nColumns: %s\n" "$names"

  while true; do
    read -rp "Filter by column (ENTER for all rows) ❯ " column || { print_cancelled; return 0; }
    [[ -z "$column" ]] && break

    type=""
    for line in "${columns[@]}"; do
      [[ "${line%%$'\t'*}" == "$column" ]] && type=${line#*$'\t'}
    done

    [[ -n "$type" ]] && break
    print_error "$ROW_UNKNOWN_COLUMN" Column
  done

  if [[ -n "$column" ]]; then
    while true; do
      read -rp "$column ($type) = " value || { print_cancelled; return 0; }

      status=0
      validate_value "$type" "$value" || status=$?
      [[ "$status" -eq "$OK" ]] && break
      print_error "$status" Column
    done
  fi

  if [[ -n "$column" ]]; then
    mapfile -t rows < <(select_rows "$table" "$column" "$value")
  else
    mapfile -t rows < <(select_rows "$table")
  fi

  # rows[0] is the header; an empty array means select_rows failed.
  if [[ "${#rows[@]}" -eq 0 ]]; then
    print_error "$TABLE_DOES_NOT_EXIST" Table
  elif [[ "${#rows[@]}" -eq 1 ]]; then
    printf "\n  No rows found.\n\n"
  else
    printf "\n"
    printf '%s\n' "${rows[@]}" | print_rows
    printf "\n%d row(s).\n\n" "$((${#rows[@]} - 1))"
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