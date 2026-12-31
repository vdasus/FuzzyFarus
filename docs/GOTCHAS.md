# Gotchas

## `invalid UTF-8 code` from a string method in a macro

**Cause:** LuaFAR replaces the methods of strings (`s:find`, `s:lower`, ...) with UTF-8 versions, which fail on binary data such as `PluginId`. **Fix:** compare binary strings with `==` or call `string.find(s, ...)`.

## `&` disappears from paths in a dialog list

**Cause:** the flag `DIF_LISTNOAMPERSAND` hides ampersands; it does not mean "no hotkeys". **Fix:** leave the flag out.

## A script in `Macros\scripts` next to Far.exe is not loaded

**Cause:** LuaMacro reads only `%FARPROFILE%\Macros\scripts` by default. **Fix:** set `MacroPath` in `Plugins\LuaMacro\luamacro.ini`, see the README.
