# FuzzyFarus

Fuzzy jump to a folder from the Far Manager 3 folder history: one LuaMacro script,
`FuzzyFarus.lua`. For Far users who know `Ctrl+R` of fzf. Public repository.

## Build, test, run

- No build step.
- Test: `luajit tests/test.lua` in the repository root. It covers the matcher and the removal of a history entry; the dialog is not covered.
- Run: copy `FuzzyFarus.lua` into a LuaMacro script folder and restart Far, see [README](README.md#install).
- Release: set `VERSION` in `FuzzyFarus.lua`, commit, push the tag `v<version>`; CI attaches the script, a zip with it and a zip with the optional script (`OpenInWsl-v<version>-extra-optional.zip`) to a GitHub release.

## Environment

- **Runtime / SDK**: Far Manager 3 x64 with LuaMacro (LuaJIT 2.1); tested with build 6699
- **Tools**: `luajit` and the SQLite 3 library for the tests, `gh` for GitHub
- **Services**: none
- **Configuration**: the hotkey, `KEY` at the top of `FuzzyFarus.lua`; no secrets
- **Deploy target**: GitHub Releases, `vdasus/FuzzyFarus`

## Rules

- Tests and documents use made-up folder names, never paths from a real history.
