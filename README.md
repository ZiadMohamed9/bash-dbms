# ShellDB - Bash DBMS

A small database management system written in Bash. Databases are
directories and tables are plain text files, handled with standard tools
(`cut`, `grep`, `awk`). It runs entirely from the terminal.

## Requirements

- Bash 4+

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

A database is a directory in `databases/`. A table is two text files:

```
users.meta          users.data
id:int              1:Mohamed Mostafa:30
name:string         2:Ziad:25
age:int
```

- `.meta` has one `name:type` line per column; the first column is the
  primary key. Types are `int` and `string`.
- `.data` has one row per line, values in column order, separated by `:`.
  Values may not contain `:`.
- The table name is the file name and the column count is the number of
  lines in `.meta`, so they never go out of sync.

### Names

Database, table and column names may contain only letters, digits and `_`,
up to 63 characters, and cannot start with a digit. This also blocks paths
like `../x`.

### Code

- `engine/` does the work. A function that fails prints why (`fail`) and
  returns 1.
- `menus/` reads input, calls the engine and shows the results.
- `CURRENT_DB` holds the connected database; empty means not connected.

## Project layout

```
main.sh              entry point: loads modules, starts the main menu
engine/
  database.sh        create, list, connect, drop databases
  table.sh           table operations (skeleton: see the TODOs)
menus/
  main_menu.sh       main menu screens
  db_menu.sh         database menu screens (after connecting)
lib/
  ui.sh              screens, colours, menus, grids, bordered tables
  validate.sh        fail and name validation
  parse.sh           split a typed line into words (quotes group words)
```

## Status

- [x] Database operations (create, list, connect, drop)
- [x] Menus and screens for every table operation
- [ ] Table engine (`engine/table.sh`), each function is a TODO:
  - [ ] `create_table`, `list_tables`, `drop_table`, `table_columns`
  - [ ] `check_value`, `insert_row`
  - [ ] `select_rows`
  - [ ] `delete_row`, `update_row`
- [ ] Bonus: SQL input mode
- [ ] Bonus: GUI
