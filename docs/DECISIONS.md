# Decisions

## 2026-12-31 One Lua script instead of a C++ plugin or a wrapper around fzf.exe

FuzzyFarus is a single LuaMacro script with its own dialog and matcher. **Why:** LuaMacro ships with Far, so the user copies one file and installs nothing else. A wrapper would need `fzf.exe`; a C++ plugin would need a build and buys speed that a history of hundreds of folders does not need.

## 2026-12-31 The only source is Far's folder history

No disk scan and no database of its own. **Why:** jumping to visited folders is the daily use case. Searching files and folders below the current folder (one more hotkey, `Enter` puts the cursor on the item) is a possible later version; it needs an interruptible scan and an exclusion list.

## 2026-12-31 The matcher is a port of fzf with the path scheme

Based on fzf itself, not on the wider Searchus feature set. **Why:** the items are paths, and the order should match what fzf users expect. Equal scores are ordered by the last visit.

## 2026-12-31 Removing a dead history entry writes to history.db

After a failed jump the user may remove the entry; the script deletes the row through Far's `sqlite3.dll`. **Why:** the plugin API is read-only for the history (`Delete` returns false). The alternative, sending keys to Far's own history dialog, could hit a wrong entry.

## 2026-12-31 MIT license

**Why:** the author must be credited, and the fzf code requires its MIT notice anyway.

## 2026-12-31 Opening a folder in WSL is a separate script in extras/

`extras/OpenInWsl.lua` opens the current folder in Windows Terminal; it is not in the release zip. **Why:** it acts on the current panel, not on the history, and not every user has WSL. An option in `FuzzyFarus.lua` would be lost on every update, because an update replaces the file.

## 2027-01-02 Shift+Enter in the list runs the OpenInWsl macro when it is installed

FuzzyFarus looks for the macro by its `id` and calls its action after the jump; without the extra the key keeps its standard Far action (insert the name of the current file). **Why:** it saves one key press, and the WSL command stays in the extra. A search by hotkey would break when the user changes `KEY` and could run an unrelated macro.

## 2027-01-02 The optional script is a separate zip in the release

`OpenInWsl-v<version>-extra-optional.zip` holds `OpenInWsl.lua`; the main zip stays without it. **Why:** users find the extra next to the main download, and those without WSL do not get it.
