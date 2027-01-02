-- Tests outside Far: run "luajit tests/test.lua" in the repository root. Needs the SQLite 3 library.
local env = setmetatable({ far = { Flags = {} } }, { __index = _G }) -- the globals the script sees
local jump
function env.Macro(macro) jump = macro.action end
local chunk = assert(loadfile("FuzzyFarus.lua"))
setfenv(chunk, env)
local fuzzy = chunk()

local function check(name, paths, query, expected)
  local items = {}
  for i, path in ipairs(paths) do
    items[i] = fuzzy.prepare(path)
    items[i].path = path
  end
  local got = {}
  for i, item in ipairs(fuzzy.search(items, query)) do got[i] = item.path end
  local a, b = table.concat(got, "|"), table.concat(expected, "|")
  if a ~= b then error(("%s\n  expected: %s\n  got:      %s"):format(name, b, a), 0) end
  print("ok   " .. name)
end

local work, docs = [[C:\Work\demo.app]], [[C:\Work\demo.app\docs]]
check("empty query keeps the history order", { docs, work }, "", { docs, work })
check("the folder is found by word starts", { [[C:\dx\exe\atlas\pop\p]], work }, "deapp", { work, [[C:\dx\exe\atlas\pop\p]] })
check("equal scores: the more recent folder first", { docs, work }, "deapp", { docs, work })
check("letters must appear in order", { work }, "ppaed", {})
check("all terms must match, in any order", { work, docs }, "docs demo", { docs })
check("lower case ignores case", { [[C:\WORK\Demo]] }, "wdemo", { [[C:\WORK\Demo]] })
check("upper case respects case", { [[C:\work\demo]], [[C:\work\Demo]] }, "Demo", { [[C:\work\Demo]] })
check("camel case humps count as word starts", { [[C:\xfooxbar]], [[C:\xFooBar]] }, "fb", { [[C:\xFooBar]], [[C:\xfooxbar]] })
check("diacritics are folded", { "C:\\\197\190uvis" }, "zuvis", { "C:\\\197\190uvis" })
check("a consecutive run beats gaps", { [[C:\xaxbxc]], [[C:\xxabc]] }, "abc", { [[C:\xxabc]], [[C:\xaxbxc]] })

-- Removing a dead entry: the real macro action with a stubbed Far and a temporary history.db.
local ffi = require "ffi"
ffi.cdef [[
  int sqlite3_open_v2(const char*, void**, int, const char*);
  int sqlite3_exec(void*, const char*, void*, void*, char**);
  int sqlite3_prepare_v2(void*, const char*, int, void**, const char**);
  int sqlite3_step(void*);
  const char* sqlite3_column_text(void*, int);
  int sqlite3_finalize(void*);
  int sqlite3_close(void*);
]]
local sqlite = ffi.load(ffi.os == "Windows" and "sqlite3" or "libsqlite3.so.0")

-- Jumps to a folder that is not available and presses the button (nil: Enter, the first button).
-- Returns the ids of the history rows that are left.
local function idsAfterFailedJump(button)
  local profile, dead = os.tmpname(), [[C:\Work\it's gone]]
  local file = profile .. "\\history.db"
  local db, statement = ffi.new("void*[1]"), ffi.new("void*[1]")
  assert(sqlite.sqlite3_open_v2(file, db, 6, nil) == 0) -- 6: read, write, create
  -- The table as in Far (far/configdb.cpp). Only row 1 is the folder; 2 to 4 share its name.
  assert(sqlite.sqlite3_exec(db[0], [[
    CREATE TABLE history(id INTEGER PRIMARY KEY, kind INTEGER NOT NULL, key TEXT NOT NULL, type INTEGER NOT NULL,
      lock INTEGER NOT NULL, name TEXT NOT NULL, time INTEGER NOT NULL, guid TEXT NOT NULL, file TEXT NOT NULL,
      data TEXT NOT NULL);
    INSERT INTO history VALUES
      (1, 1, '', 0, 0, 'C:\Work\it''s gone', 1, '', '', ''),
      (2, 1, '', 0, 0, 'C:\Work\it''s gone', 2, '11111111-2222-3333-4444-555555555555', '', ''),
      (3, 0, '', 0, 0, 'C:\Work\it''s gone', 3, '', '', ''),
      (4, 2, '', 0, 0, 'C:\Work\it''s gone', 4, '', '', ''),
      (5, 1, '', 0, 0, 'C:\Work\demo', 5, '', '', '');
  ]], nil, nil, nil) == 0)

  env.win = {
    GetEnv = function(name) return name == "FARLOCALPROFILE" and profile or "" end,
    Uuid = function(id) return id end,
  }
  env.require = function()
    return { cdef = ffi.cdef, new = ffi.new, load = function() return sqlite end }
  end
  env.mf = { GetMacroCopy = function() end } -- no other macros
  env.panel = { SetPanelDirectory = function() return false end }
  env.far.CreateSettings = function()
    return { Enum = function() return { { Name = dead, PluginId = ("\0"):rep(16) } } end, Free = function() end }
  end
  env.far.AdvControl = function() return { Left = 0, Top = 0, Right = 79, Bottom = 24 } end
  env.far.TruncPathStr = function(path) return path end
  env.far.Dialog = function() return 2 end -- Enter in the edit line
  local messages = 0
  env.far.Message = function(_, _, buttons)
    messages = messages + 1
    local i = 0
    for label in buttons:gmatch("[^;]+") do
      i = i + 1
      if not button or label:gsub("&", "") == button then return i end
    end
  end
  jump()
  assert(messages == 1, "expected one message, the question") -- a second one reports a failed removal

  assert(sqlite.sqlite3_prepare_v2(db[0], "SELECT group_concat(id, ' ') FROM (SELECT id FROM history ORDER BY id)",
    -1, statement, nil) == 0)
  sqlite.sqlite3_step(statement[0])
  local ids = ffi.string(sqlite.sqlite3_column_text(statement[0], 0))
  sqlite.sqlite3_finalize(statement[0])
  sqlite.sqlite3_close(db[0])
  os.remove(file)
  os.remove(profile)
  return ids
end

local function checkIds(name, button, expected)
  local got = idsAfterFailedJump(button)
  if got ~= expected then error(("%s\n  expected: %s\n  got:      %s"):format(name, expected, got), 0) end
  print("ok   " .. name)
end

checkIds("Enter on the question keeps the entry", nil, "1 2 3 4 5")
checkIds("Remove deletes only the row of the folder", "Remove", "2 3 4 5")

-- Shift+Enter: the real dialog handler and the real extras/OpenInWsl.lua with a stubbed Far.
-- Returns what happened, in order.
local function shiftEnter(installed, available)
  local log, macros = {}, { { id = "<no id>", action = function() log[#log + 1] = "wrong macro" end } }
  env.far.Flags.DN_EDITCHANGE, env.far.Flags.DN_CONTROLINPUT = 1, 2
  env.mf = { GetMacroCopy = function(i) return macros[i] end }
  env.panel = {
    SetPanelDirectory = function(_, _, path) log[#log + 1] = "go " .. path; return available end,
    SetCmdLine = function(_, text) log[#log + 1] = text end,
  }
  env.Keys = function(key) log[#log + 1] = key end
  env.far.InputRecordToName = function(name) return name end
  env.far.Message = function() log[#log + 1] = "question"; return 1 end
  env.far.Dialog = function(_, _, _, _, _, _, _, _, onEvent)
    local result = -1 -- Esc, unless the handler closes the dialog
    local dlg = { send = function(_, msg, id) if msg == "DM_CLOSE" then result = id end end }
    onEvent(dlg, 2, 2, "ShiftEnter")
    return result
  end
  if installed then
    local extra = assert(loadfile("extras/OpenInWsl.lua"))
    setfenv(extra, setmetatable({ Macro = function(macro) macros[2] = macro end }, { __index = env }))
    extra()
  end
  jump()
  return table.concat(log, "|")
end

local function checkShiftEnter(name, installed, available, expected)
  local got = shiftEnter(installed, available)
  if got ~= expected then error(("%s\n  expected: %s\n  got:      %s"):format(name, expected, got), 0) end
  print("ok   " .. name)
end

local go = [[go C:\Work\it's gone]]
checkShiftEnter("Shift+Enter goes to the folder and opens it in WSL", true, true, go .. "|wt -d . wsl|Enter")
checkShiftEnter("Shift+Enter is left to Far without the extra", false, true, "")
checkShiftEnter("Shift+Enter opens nothing when the folder is not available", true, false, go .. "|question")
