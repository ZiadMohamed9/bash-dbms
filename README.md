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
./main.sh          # menus
./main.sh --sql    # type SQL statements instead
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

SQL mode (`./main.sh --sql`), one statement per line, keywords in any case,
`;` optional:

```sql
CREATE DATABASE shop;            DROP DATABASE shop;
USE shop;                        SHOW DATABASES;
CREATE TABLE users (id int, name string, age int);
DROP TABLE users;                SHOW TABLES;
INSERT INTO users VALUES (1, 'Mohamed Mostafa', 30);
SELECT * FROM users WHERE age = 30;
UPDATE users SET name = 'Ziad' WHERE id = 1;
DELETE FROM users WHERE id = 1;
EXIT
```

UPDATE and DELETE need `WHERE` on the primary key, like the menus.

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
  table.sh           create, list, drop tables; insert, select, delete, update rows
menus/
  main_menu.sh       main menu screens
  db_menu.sh         database menu screens (after connecting)
  sql_mode.sh        SQL prompt, dispatcher and statement handlers
lib/
  ui.sh              screens, colours, menus, grids, bordered tables
  validate.sh        fail and name validation
  parse.sh           split a typed line into words or SQL tokens
```

## Status

- [x] Database operations (create, list, connect, drop)
- [x] Menus and screens for every table operation
- [x] Table operations (create, list, drop, insert, select, delete, update)
- [ ] Bonus: SQL mode (skeleton: `sql_tokenize` in `lib/parse.sh` and the
  `sql_*` handlers in `menus/sql_mode.sh` are TODOs)
- [ ] Bonus: GUI
