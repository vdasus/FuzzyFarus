# FuzzyFarus

Fuzzy jump to a recently visited folder in [Far Manager 3](https://www.farmanager.com/),
like `Ctrl+R` of [fzf](https://github.com/junegunn/fzf) in a terminal.

Press `Ctrl+Alt+R`, type a few letters of the path, press `Enter`:

![FuzzyFarus: Ctrl+Alt+R opens the list, a few letters find the folder, Enter goes to it](docs/images/demo.gif)

It is a single Lua script. It needs only LuaMacro, which ships with Far:
no `fzf.exe`, no other plugin, no index to build. The folders come from Far's own
folder history.

Tested with Far Manager 3 x64, build 6699.

## Install

Download `FuzzyFarus.lua` from
[Releases](https://github.com/vdasus/FuzzyFarus/releases/latest) and use **one** of the two places.
If your browser or network blocks scripts, download the zip instead: it holds the same file.

### In the user profile (recommended)

No administrator rights and no settings.

1. Copy the script to `%APPDATA%\Far Manager\Profile\Macros\scripts`.
2. Restart Far.

### Alternative: next to Far.exe

For all users of this Far, or for a portable Far. Under `C:\Program Files` this needs
administrator rights.

1. Copy the script to `Macros\scripts` in the Far folder (create the folders if they do not
   exist), for example `C:\Program Files\Far Manager\Macros\scripts\FuzzyFarus.lua`.
2. LuaMacro does not look there by default. Create the file `Plugins\LuaMacro\luamacro.ini` in
   the Far folder with this text:

   ```ini
   [General]
   MacroPath = %FARPROFILE%\Macros\scripts;%FARHOME%\Macros\scripts
   ```

   If the file already exists, add `;%FARHOME%\Macros\scripts` to its `MacroPath`.
3. Restart Far.

**Update:** replace the file and restart Far. **Remove:** delete the file.

## Use

| Key | Action |
|---|---|
| `Ctrl+Alt+R` | Open the list in the panels, most recent folders first |
| `Up`, `Down`, `PgUp`, `PgDn` | Move in the list |
| `Enter` | Go to the folder in the active panel |
| `Shift+Enter` | Go to the folder and open it in WSL; only with the [optional script](#optional-open-the-folder-in-wsl) |
| `Esc` | Close, change nothing |

- The letters must appear in the path in the same order; gaps are allowed.
- A space separates words that must all match, in any order: `docs demo`.
- Lower case matches any case; a word with an upper-case letter is case-sensitive.
- Diacritics are optional: `zuvis` finds `Žuvis`.
- The best match comes first; equal matches are ordered by the last visit.
- Plugin panels (archives, SFTP and so on) are not listed.
- If a folder no longer exists or cannot be reached, FuzzyFarus says so and offers to remove it
  from the history.

To change the hotkey, edit the line `local KEY = "CtrlAltR"` at the top of the script.
An update replaces the file, so set the key again after it.

## Optional: open the folder in WSL

FuzzyFarus itself does not need WSL. Install this extra only if you use WSL and want it.

[`extras/OpenInWsl.lua`](extras/OpenInWsl.lua) is a separate, optional script: `Ctrl+Alt+W` opens
the folder of the active panel in the default WSL distribution, in Windows Terminal. Download
`OpenInWsl-v<version>-extra-optional.zip` from
[Releases](https://github.com/vdasus/FuzzyFarus/releases/latest), copy `OpenInWsl.lua` from it to
the same folder as `FuzzyFarus.lua` and restart Far. It needs WSL and Windows Terminal (`wt.exe`).
With it installed, `Shift+Enter` in the FuzzyFarus list goes to the folder and opens it in WSL in
one step; without it, Far handles `Shift+Enter` itself and inserts the name of the current file into
the search line. Text already typed in the Far command line is replaced.

![OpenInWsl: jump to a folder with FuzzyFarus, then Ctrl+Alt+W opens it in WSL (the terminal window is illustrated)](docs/images/open-in-wsl.gif)

## Limitations

- Only folders that Far remembers are found. `Save folders history` must be on in
  `F9` → `Options` → `System settings`. The limits are `History.FolderHistory.Count` (entries,
  1000 by default) and `History.FolderHistory.Lifetime` (days, 90 by default); to change them,
  type `far:config` in the Far command line.
- Far has no plugin API for deleting a history entry. If you choose "Remove", the script deletes
  that one row from Far's `history.db` through the `sqlite3.dll` that ships with Far. It never
  writes to the database otherwise.

## Development

`luajit tests/test.lua` runs the tests of the matcher and of the history removal outside Far.
It needs the SQLite 3 library (`libsqlite3-0` on Debian and Ubuntu).

## Credits

The matching algorithm is a port of FuzzyMatchV2 with the `path` scheme from
[fzf](https://github.com/junegunn/fzf) by Junegunn Choi, MIT license. FuzzyFarus is not
affiliated with or endorsed by the fzf project. A .NET port of the same algorithm is in
[Searchus](https://github.com/vdasus/Searchus).

## Authorship

The code and documentation in this repository are written by Claude (an AI
model by Anthropic) under the supervision of vdasus, who sets the
direction, reviews the work and decides what goes in.

## License

[MIT](LICENSE) © vdasus. Provided "as is", without warranty of any kind; use it at your own risk.
