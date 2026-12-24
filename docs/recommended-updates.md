# Recommended Enhancements

Planned improvements for ShellDB across data display, data input, and core logic/architecture.

---

## 1. Displaying Data

- [ ] **Replace `column -t -s $'\t'` with a proper table renderer** (`menus/db_menu.sh`)
  - `column -t` collapses adjacent tabs when a cell is empty (shifting later columns left), and tabs/newlines inside string values break `mapfile` and column alignment.
  - Add a `print_table` helper (or format directly in `jq` with computed column widths and ASCII borders like `│`, `─`, `┼`).
  - Show column types in headers (e.g., `id (int)`), mark the primary key, and draw a divider under the header.
- [ ] **Distinguish empty table vs. no filter matches** (`menus/db_menu.sh`)
  - Currently `if [[ "${#lines[@]}" -le 1 ]]` prints `"No rows found."` and drops the column headers.
  - Keep the header visible and clearly differentiate *"Table is empty."* from *"No rows matched your filter."*
- [ ] **Show richer details in `list_tables`** (`menus/db_menu.sh`)
  - Include row count and column summary alongside each table name (`#`, `Table`, `Columns`, `Rows`).
- [ ] **Add query options to `select_rows`** (`engine/table.sh`)
  - Support column projection (selecting specific columns), sorting (`ORDER BY`), limiting rows, and alternative output formats (table / JSON / CSV).
- [ ] **Add ANSI colors with TTY/NO_COLOR guard**
  - Wrap styling behind `[[ -t 1 ]]` (and respect `NO_COLOR`) so piped output and tests remain clean.

---

## 2. Making Data Input Easier

- [ ] **Extract a `choose_table` picker** (`menus/db_menu.sh`)
  - `menus/main_menu.sh` already has a numbered `choose_db` helper, while `handle_drop_table`, `handle_insert_row`, and `handle_select_rows` repeat the same manual table-name loop.
  - Add `choose_table` (supporting selection by number or table name), and show numbered columns when picking a filter column in `handle_select_rows`.
- [ ] **Check primary key uniqueness immediately on column 0** (`menus/db_menu.sh`, `engine/table.sh`)
  - Currently, a duplicate PK is only rejected after the user fills out every remaining column.
  - Add a `pk_exists TABLE VAL` helper so `handle_insert_row` fails fast right after the PK prompt.
- [ ] **Allow one-line input shortcuts & cancel at any prompt**
  - `handle_create_table`: accept `id:int name:string email:string` on a single line (falling back to guided prompts if omitted).
  - `handle_insert_row`: optionally accept all values on one delimited line, and allow pressing `ENTER` to cancel at any column prompt.
- [ ] **Suggest auto-increment default for `int` primary keys**
  - Offer the next available ID (e.g., `id (int) [default: 2] ❯ `) so users do not have to look up the last row before inserting.
- [ ] **Preserve whitespace and enable readline editing**
  - Use `IFS= read -erp` so leading/trailing spaces are preserved and arrow keys / `Ctrl+A` / `Ctrl+E` / `Ctrl+W` work inside prompts.

---

## 3. Logic, Bugs & Architecture

- [ ] **Handle leading zeros and large integers safely** (`engine/table.sh`)
  - `jq`'s `tonumber` parses `01` as `1` (matching existing ID `1`) and loses integer precision above `2^53`. Consider rejecting leading zeros with `^(0|-?[1-9][0-9]*)$` or documenting the limit.
- [ ] **Check `select_rows` exit status in `handle_select_rows`** (`menus/db_menu.sh`)
  - `mapfile -t lines < <(select_rows ...)` discards the exit code, so unexpected failures silently display `"No rows found."`. Validate errors before rendering.
- [ ] **Ensure deterministic sorting in `list_dbs` and `list_tables`** (`engine/database.sh`, `engine/table.sh`)
  - Both comments claim sorted output, but shell glob order depends on locale. Use `LC_ALL=C` or pipe through `sort`.
- [ ] **Combine `jq` passes in `insert_row`** (`engine/table.sh`)
  - `insert_row` currently spawns `jq` three times (read columns, check PK, write row). Merging the PK uniqueness check into the write pass reduces process spawns and closes the check-then-write race window.
- [ ] **Implement missing CRUD operations** (`engine/table.sh`, `menus/db_menu.sh`)
  - Add `delete_rows` and `update_rows` (reusing PK uniqueness validation when updating the primary key and keeping atomic `mktemp` + `mv` writes).
- [ ] **Sync `README.md` status checkboxes** (`README.md`)
  - Drop Table, Insert, and Select are already implemented and tested, though their checkboxes are still unchecked.
- [ ] **Expand schema types and constraints (optional)**
  - Add `bool`/`float` types, `nullable`/`default`, and non-PK `unique` constraints while defaulting missing metadata fields to current behavior for backwards compatibility.
- [ ] **Deduplicate shared UI helpers** (`lib/ui.sh`)
  - Move `print_error`, `print_ok`, `print_cancelled`, and `confirm` into a shared `lib/ui.sh` used by both `main_menu.sh` and `db_menu.sh`.
