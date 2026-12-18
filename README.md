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

> *TODO*

## Project layout

> *TODO*

## Status

- [ ] Database operations (create, list, connect, drop)
- [ ] Table operations (create, list, drop)
- [ ] Insert with type and primary key validation
- [ ] Select with formatted output
- [ ] Delete and update
- [ ] Bonus: SQL input mode
- [ ] Bonus: GUI
