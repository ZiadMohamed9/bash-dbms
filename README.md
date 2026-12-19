# ShellDB - Bash DBMS

A small database management system written in Bash. Databases are
directories, tables are JSON files, and all data manipulation goes
through `jq`. It runs entirely from the terminal.

## Requirements

- Bash 4+
- [jq](https://github.com/jqlang/jq)

## Usage

```bash
git clone https://github.com/ZiadMohamed9/bash-dbms
cd bash-dbms
./main.sh
```

The script locates its own directory, so it can be launched from anywhere.

## Features

Main menu:
- Create Database
- List Databases
- Connect To Database
- Drop Database

Database menu (after connecting):
- Create Table
- List Tables
- Drop Table
- Insert Into Table
- Select From Table
- Delete From Table
- Update Row

## Design

### Storage

A database is a directory in `databases/`, and a table is one JSON file
holding both its metadata and its rows:

```json
{
  "columns": [
    { "name": "id",   "type": "int" },
    { "name": "name", "type": "string" }
  ],
  "rows": []
}
```

- The first column is the primary key.
- Types are `int` (stored as a JSON number) and `string`.
- Table name and column count are not stored; they come from the file name
  and the length of `columns`, so they never go out of sync.
- Rows are objects keyed by column name, e.g. `{"id": 1, "name": "Mohamed"}`.

### Names

Database, table and column names may contain only letters, digits and `_`,
up to 63 characters, and cannot start with a digit. This also blocks paths
like `../x`.

### Code

- `engine/` does the work and returns status codes.
- `menus/` reads input and turns those codes into messages.
- `lib/errors.sh` defines every code and `error_message`.
- `CURRENT_DB` holds the connected database; empty means not connected.

## Project layout

```
main.sh              entry point: loads modules, starts the main menu
engine/
  database.sh        create, list, connect, drop databases
  table.sh           create, list, drop tables; insert and select rows
menus/
  main_menu.sh       main menu screens
  db_menu.sh         database menu screens (after connecting)
  common.sh          shared menu helpers (numbered picker, messages)
lib/
  errors.sh          status codes and error_message
  validate.sh        name and value validation
  format.sh          boxed table output for Select
tests/
  run.sh             runs every test_*.sh
  helpers.sh         assertions shared by the tests
  test_*.sh          one file per module
```

Run the tests with `bash tests/run.sh`.

## Status

- [x] Database operations (create, list, connect, drop)
- [x] Create, list and drop tables
- [x] Insert with type and primary key validation
- [x] Select with formatted output
- [ ] Delete and update
- [ ] Bonus: SQL input mode
- [ ] Bonus: GUI
