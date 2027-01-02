#!/usr/bin/env bash
#
# SQL mode (./main.sh --sql): type SQL statements instead of using the menus.
#
#   CREATE DATABASE shop        DROP DATABASE shop     USE shop    SHOW DATABASES
#   CREATE TABLE users (id int, name string, age int)  DROP TABLE users  SHOW TABLES
#   INSERT INTO users VALUES (1, 'Mohamed Mostafa', 30)
#   SELECT * FROM users [WHERE age = 30]
#   UPDATE users SET name = 'Ziad' WHERE id = 2
#   DELETE FROM users WHERE id = 2
#   EXIT
#
# One statement per line, keywords in any case, ";" at the end is optional.
# sql_tokenize (lib/parse.sh) splits the line into TOKENS, run_sql picks the
# handler by the first word, and each handler checks the tokens by position
# and calls the engine, the same functions the menus use.
#
# TODO: the sql_* handlers still calling `todo` are not written yet. Each
# says what it must do.
#

# todo FUNCTION
# Placeholder for a function that isn't written yet.
todo() {
  fail "TODO: $1 is not written yet."
  return 1
}

# sql_mode
# Read and run statements until EXIT, QUIT or CTRL+D.
sql_mode() {
  local line

  ui_screen "$APP_NAME" "SQL"
  print_banner
  printf '  Type SQL statements, one per line. EXIT to leave.\n\n'

  # -e: line editing; history -s: the arrow keys recall earlier statements.
  while read -e -r -p "$APP_NAME SQL${CURRENT_DB:+ ($CURRENT_DB)} ❯ " line; do
    [[ -z "${line// /}" ]] && continue
    history -s -- "$line"

    case "${line^^}" in
    EXIT | EXIT\; | QUIT | QUIT\;) break ;;
    esac

    run_sql "$line"
  done

  printf '\nGoodbye!\n'
}

# run_sql LINE
# Split LINE into TOKENS and run the statement. Fails when it fails.
run_sql() {
  sql_tokenize "$1" || return 1

  # The ";" at the end is optional.
  ((${#TOKENS[@]} > 0)) && [[ "${TOKENS[-1]}" == ";" ]] && unset 'TOKENS[-1]'
  ((${#TOKENS[@]} > 0)) || return 0

  case "${TOKENS[0]^^}" in
  CREATE) sql_create ;;
  DROP) sql_drop ;;
  USE) sql_use ;;
  SHOW) sql_show ;;
  INSERT) sql_insert ;;
  SELECT) sql_select ;;
  UPDATE) sql_update ;;
  DELETE) sql_delete ;;
  *)
    fail "Unknown statement '${TOKENS[0]}'."
    return 1
    ;;
  esac
}

# expect INDEX WORD
# Succeed when TOKENS[INDEX] is the keyword WORD (any case); otherwise print
# e.g. "Expected FROM after 'DELETE'." and fail.
#   expect 1 FROM || return 1
expect() {
  local index=$1 word=$2
  local token=${TOKENS[index]:-}
  # The word before; the last one when the statement ends too early.
  local before=${TOKENS[index - 1]:-${TOKENS[-1]}}

  if [[ "${token^^}" != "$word" ]]; then
    fail "Expected $word after '$before'."
    return 1
  fi
}

# expect_end INDEX
# Succeed when the statement has no tokens after INDEX; otherwise print
# e.g. "Unexpected 'x'." and fail.
#   expect_end 2 || return 1      # DROP TABLE users  (tokens 0 to 2)
expect_end() {
  local next=$(($1 + 1))

  if ((${#TOKENS[@]} > next)); then
    fail "Unexpected '${TOKENS[next]}'."
    return 1
  fi
}

# The handlers. Each one gets the tokens of one statement in TOKENS, checks
# them by position, calls the engine and prints the result. Errors come from
# the engine or from expect/expect_end/fail; return 1 on failure.
#
# A worked example, DELETE FROM users WHERE id = 2:
#   index  0      1    2     3     4  5  6
#   token  DELETE FROM users WHERE id =  2
# so: expect 1 FROM, table=${TOKENS[2]}, expect 3 WHERE, key column is
# TOKENS[4], expect 5 "=", the key is TOKENS[6], expect_end 6.
#
# Read a token that may be missing as ${TOKENS[i]:-}: main.sh runs with
# set -u, and a missing one would stop the whole app.

# sql_create
#   CREATE DATABASE name
#   CREATE TABLE name ( col type , col type , ... )
sql_create() {
  local object=${TOKENS[1]:-}

  case "${object^^}" in
  DATABASE)
    expect_end 2 || return 1
    create_db "${TOKENS[2]:-}" && print_ok "Database '${TOKENS[2]}' created."
    ;;
  TABLE)
    local table=${TOKENS[2]:-} i=4 name type
    local -a specs=()

    if [[ -z "$table" || "$table" == "(" ]]; then
      fail "Expected a table name after '${TOKENS[1]}'."
      return 1
    fi
    expect 3 "(" || return 1

    # Each column is "name type" or just "name", then "," or ")".
    while true; do
      name=${TOKENS[i]:-}
      type=string
      if [[ -z "$name" || "$name" == "," || "$name" == ")" ]]; then
        fail "Expected a column name after '${TOKENS[i - 1]}'."
        return 1
      fi
      i=$((i + 1))

      # A type is there unless the column ends right after the name.
      if [[ "${TOKENS[i]:-}" != "," && "${TOKENS[i]:-}" != ")" ]]; then
        type=${TOKENS[i]:-}
        i=$((i + 1))
      fi
      specs+=("$name:${type,,}")

      [[ "${TOKENS[i]:-}" == ")" ]] && break
      expect "$i" "," || return 1
      i=$((i + 1))
    done
    expect_end "$i" || return 1

    create_table "$table" "${specs[@]}" && print_ok "Table '$table' created."
    ;;
  *)
    fail "Expected DATABASE or TABLE after 'CREATE'."
    return 1
    ;;
  esac
}

# sql_drop
#   DROP DATABASE name
#   DROP TABLE name
sql_drop() {
  local object=${TOKENS[1]:-}

  case "${object^^}" in
  DATABASE)
    expect_end 2 || return 1
    drop_db "${TOKENS[2]:-}" && print_ok "Database '${TOKENS[2]}' dropped."
    ;;
  TABLE)
    expect_end 2 || return 1
    drop_table "${TOKENS[2]:-}" && print_ok "Table '${TOKENS[2]}' dropped."
    ;;
  *)
    fail "Expected DATABASE or TABLE after 'DROP'."
    return 1
    ;;
  esac
}

# sql_use
#   USE name
sql_use() {
  expect_end 1 || return 1
  connect_db "${TOKENS[1]:-}"
}

# sql_show
#   SHOW DATABASES
#   SHOW TABLES
sql_show() {
  local object=${TOKENS[1]:-} what output
  local -a names=()

  # $(...) keeps the exit status, so a failure (e.g. not connected) stops here.
  case "${object^^}" in
  DATABASES)
    expect_end 1 || return 1
    what=database
    output=$(list_dbs) || return 1
    ;;
  TABLES)
    expect_end 1 || return 1
    what=table
    output=$(list_tables) || return 1
    ;;
  *)
    fail "Expected DATABASES or TABLES after 'SHOW'."
    return 1
    ;;
  esac

  if [[ -z "$output" ]]; then
    print_fail "No ${what}s found."
  else
    mapfile -t names <<<"$output"
    printf "\n"
    print_grid "${names[@]}"
    printf '\n  %d %s(s).\n\n' "${#names[@]}" "$what"
  fi
}

# sql_insert
#   INSERT INTO name VALUES ( value , value , ... )
sql_insert() {
  # TODO:
  # 1. expect 1 INTO; the table is TOKENS[2]; expect 3 VALUES; expect 4 "(".
  # 2. From index 5: a value, then "," (more values) or ")" (the end).
  #    Collect the values in an array; then expect_end at the ")".
  # 3. insert_row "$table" "${values[@]}"; print_ok "Row inserted."
  todo sql_insert
}

# sql_select
#   SELECT * FROM name
#   SELECT * FROM name WHERE column = value
sql_select() {
  local table=${TOKENS[3]:-} output

  if [[ "${TOKENS[1]:-}" != "*" ]]; then
    fail "Only SELECT * is supported."
    return 1
  fi
  expect 2 FROM || return 1

  if ((${#TOKENS[@]} <= 4)); then
    output=$(select_rows "$table") || return 1
  else
    # SELECT * FROM name WHERE column = value   (tokens 0 to 7)
    expect 4 WHERE || return 1
    expect 6 "=" || return 1
    if ((${#TOKENS[@]} < 8)); then
      fail "Expected a value after '='."
      return 1
    fi
    expect_end 7 || return 1
    output=$(select_rows "$table" "${TOKENS[5]}" "${TOKENS[7]}") || return 1
  fi

  show_rows "$output"
}

# sql_update
#   UPDATE name SET column = value WHERE key_column = key
sql_update() {
  # TODO:
  # 1. The table is TOKENS[1]; expect 2 SET; the column is TOKENS[3];
  #    expect 4 "="; the value is TOKENS[5]; expect 6 WHERE;
  #    expect 8 "="; the key is TOKENS[9]; expect_end 9.
  # 2. TOKENS[7] must be the primary key column, the first line of
  #    table_columns (name before ":"); else
  #    fail "WHERE must use the primary key '...'."
  # 3. update_row "$table" "$key" "$column" "$value"; print_ok "Row updated."
  todo sql_update
}

# sql_delete
#   DELETE FROM name WHERE key_column = key
sql_delete() {
  # TODO:
  # 1. Follow the worked example above (expect 1 FROM ... expect_end 6).
  # 2. TOKENS[4] must be the primary key column, as in sql_update.
  # 3. delete_row "$table" "$key"; print_ok "Row deleted."
  todo sql_delete
}
