-- FuzzyFarus: fuzzy jump to a folder from the Far Manager 3 folder history.
-- https://github.com/vdasus/FuzzyFarus
-- Copyright (c) 2026 vdasus. MIT License.
--
-- The matcher is a port of the FuzzyMatchV2 algorithm of fzf (src/algo/algo.go):
-- https://github.com/junegunn/fzf
-- Copyright (c) 2013-2026 Junegunn Choi. MIT License. The license text is at the end of this file.

local KEY = "CtrlAltR" -- the hotkey, in Far macro notation

local VERSION = "1.1.0"
local TITLE = "FuzzyFarus"
local OPEN_IN_WSL_ID = "3E0C7A52-94B1-4D0F-8C66-5A1B7F2D9E43" -- the macro id in extras/OpenInWsl.lua

---------------------------------------------------------------- matcher (fzf)

local SCORE_MATCH, SCORE_GAP_START, SCORE_GAP_EXTENSION = 16, -3, -1
local BONUS_BOUNDARY = SCORE_MATCH / 2
local BONUS_NON_WORD = SCORE_MATCH / 2
local BONUS_CAMEL123 = BONUS_BOUNDARY + SCORE_GAP_EXTENSION
local BONUS_CONSECUTIVE = -(SCORE_GAP_START + SCORE_GAP_EXTENSION)
local BONUS_FIRST_CHAR_MULTIPLIER = 2
local BONUS_BOUNDARY_DELIMITER = BONUS_BOUNDARY + 1
local MAX_QUERY = 64 -- characters; longer input is cut

-- Character classes; everything above NON_WORD is a word character.
local WHITE, NON_WORD, DELIMITER, LOWER, UPPER, NUMBER = 1, 2, 3, 4, 5, 6

local max, min, byte = math.max, math.min, string.byte
local lower = utf8 and utf8.lower or string.lower -- LuaFAR adds utf8.lower

-- UTF-8 string to an array of code points. Bytes that are not valid UTF-8 stand for themselves.
local function codepoints(s)
  local t, n, i, len = {}, 0, 1, #s
  while i <= len do
    local c = byte(s, i)
    local extra = c >= 0xF0 and 3 or c >= 0xE0 and 2 or c >= 0xC0 and 1 or 0
    if extra > 0 and i + extra <= len then
      c = c % 2 ^ (6 - extra)
      for k = 1, extra do c = c * 64 + byte(s, i + k) % 64 end
      i = i + extra
    end
    n = n + 1
    t[n] = c
    i = i + 1
  end
  return t
end

-- Lower-case Latin letters with diacritics: "zuvis" finds "žuvis".
local FOLD = {}
for base, letters in pairs {
  a = "àáâãäåāăą", c = "çćĉċč", d = "ďđ", e = "èéêëēĕėęě", g = "ĝğġģ", i = "ìíîïĩīĭįı", k = "ķ",
  l = "ĺļľł", n = "ñńņň", o = "òóôõöøōŏő", r = "ŕŗř", s = "śŝşšș", t = "ţťț", u = "ùúûüũūŭůűų",
  y = "ýÿ", z = "źżž",
} do
  for _, c in ipairs(codepoints(letters)) do FOLD[c] = byte(base) end
end

local function fold(t)
  for i = 1, #t do t[i] = FOLD[t[i]] or t[i] end
  return t
end

local function classOf(c, lowered)
  if c >= 97 and c <= 122 then return LOWER end
  if c >= 65 and c <= 90 then return UPPER end
  if c >= 48 and c <= 57 then return NUMBER end
  if c == 92 or c == 47 then return DELIMITER end -- \ and /
  if c == 32 or c == 9 or c == 0xA0 then return WHITE end
  if c < 128 then return NON_WORD end
  return c ~= lowered and UPPER or LOWER
end

local function bonusFor(prev, class)
  if class > DELIMITER then
    if prev == WHITE or prev == NON_WORD then return BONUS_BOUNDARY end
    if prev == DELIMITER then return BONUS_BOUNDARY_DELIMITER end
  end
  if prev == LOWER and class == UPPER or prev ~= NUMBER and class == NUMBER then return BONUS_CAMEL123 end
  if class == NON_WORD or class == DELIMITER then return BONUS_NON_WORD end
  return class == WHITE and BONUS_BOUNDARY or 0
end

-- What the matcher needs to know about one text; computed once per history entry.
local function prepare(text)
  local exact, low = codepoints(text), codepoints(lower(text))
  if #low ~= #exact then low = codepoints(text:lower()) end
  local bonus, prev = {}, DELIMITER
  for i = 1, #exact do
    local class = classOf(exact[i], low[i])
    bonus[i] = bonusFor(prev, class)
    prev = class
  end
  return { exact = fold(exact), low = fold(low), bonus = bonus }
end

-- Score of one term, or nil when its characters do not all appear in order.
local function matchTerm(item, term)
  local text, pattern, bonus = term.exact and item.exact or item.low, term.chars, item.bonus
  local n, m = #text, #pattern

  local first, p = {}, 1 -- first[i]: the earliest position pattern[i] can take
  for i = 1, n do
    if text[i] == pattern[p] then
      first[p] = i
      p = p + 1
      if p > m then break end
    end
  end
  if p <= m then return nil end

  local best = 0
  local H, C = {}, {} -- the previous row: scores and lengths of the consecutive chunk
  for row = 1, m do
    local h, c, pc = {}, {}, pattern[row]
    local left, inGap = 0, false
    for i = first[row], n do
      local gapped = left + (inGap and SCORE_GAP_EXTENSION or SCORE_GAP_START)
      local matched, chunk = 0, 0
      if text[i] == pc then
        local b = bonus[i]
        if row == 1 then
          matched, chunk = SCORE_MATCH + b * BONUS_FIRST_CHAR_MULTIPLIER, 1
          gapped = 0 -- as in fzf: the first character always starts a new match
        else
          matched = (H[i - 1] or 0) + SCORE_MATCH
          chunk = (C[i - 1] or 0) + 1
          if chunk > 1 then
            local chunkBonus = bonus[i - chunk + 1]
            if b >= BONUS_BOUNDARY and b > chunkBonus then
              chunk = 1 -- a stronger boundary starts a new chunk
            else
              b = max(b, BONUS_CONSECUTIVE, chunkBonus)
            end
          end
          if matched + b < gapped then
            matched, chunk = matched + bonus[i], 0
          else
            matched = matched + b
          end
        end
      end
      inGap = matched < gapped
      left = max(matched, gapped, 0)
      h[i], c[i] = left, chunk
      if row == m and left > best then best = left end
    end
    H, C = h, c
  end
  return best
end

-- Terms are separated by spaces; a term with an upper-case letter is case-sensitive.
local function parseQuery(query)
  local terms = {}
  for word in query:gmatch("%S+") do
    local exact = lower(word) ~= word
    local chars = fold(codepoints(word))
    for i = #chars, MAX_QUERY + 1, -1 do chars[i] = nil end
    terms[#terms + 1] = { exact = exact, chars = chars }
  end
  return terms
end

-- Items that match every term, best score first; equal scores keep the order of the input.
local function search(items, query)
  local terms, found = parseQuery(query), {}
  for index, item in ipairs(items) do
    local total = 0
    for _, term in ipairs(terms) do
      local score = matchTerm(item, term)
      total = score and total + score
      if not total then break end
    end
    if total then found[#found + 1] = { item = item, score = total, index = index } end
  end
  table.sort(found, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    return a.index < b.index
  end)
  for i, f in ipairs(found) do found[i] = f.item end
  return found
end

---------------------------------------------------------------- Far

local F = far and far.Flags
local NO_PLUGIN = ("\0"):rep(16) -- the GUID of entries that are ordinary folders

-- Folders of the Far history, most recent first, without plugin panels.
local function loadHistory()
  local settings = far.CreateSettings("far")
  local entries = settings:Enum(F.FSSF_HISTORY_FOLDER) or {}
  settings:Free()
  local items = {}
  for i = #entries, 1, -1 do
    local e = entries[i]
    if e.Name ~= "" and e.PluginId == NO_PLUGIN then
      local item = prepare(e.Name)
      item.path = e.Name
      items[#items + 1] = item
    end
  end
  return items
end

-- The plugin API cannot delete a history entry, so this removes the row from Far's own database.
-- Returns true when a row was deleted.
local function removeFromHistory(path)
  local ffi = require "ffi"
  ffi.cdef [[
    int sqlite3_open_v2(const char*, void**, int, const char*);
    int sqlite3_busy_timeout(void*, int);
    int sqlite3_prepare_v2(void*, const char*, int, void**, const char**);
    int sqlite3_bind_text(void*, int, const char*, int, intptr_t);
    int sqlite3_step(void*);
    int sqlite3_finalize(void*);
    int sqlite3_changes(void*);
    int sqlite3_close(void*);
  ]]
  local READWRITE, OK, DONE, TRANSIENT = 2, 0, 101, -1
  local sqlite = ffi.load(win.GetEnv("FARHOME") .. "\\sqlite3.dll")
  local db, statement = ffi.new("void*[1]"), ffi.new("void*[1]")
  local deleted = false
  if sqlite.sqlite3_open_v2(win.GetEnv("FARLOCALPROFILE") .. "\\history.db", db, READWRITE, nil) == OK then
    sqlite.sqlite3_busy_timeout(db[0], 2000)
    -- kind 1: folders; an empty guid: not a plugin panel
    local sql = "DELETE FROM history WHERE kind = 1 AND guid = '' AND name = ?"
    if sqlite.sqlite3_prepare_v2(db[0], sql, -1, statement, nil) == OK then
      sqlite.sqlite3_bind_text(statement[0], 1, path, #path, TRANSIENT)
      deleted = sqlite.sqlite3_step(statement[0]) == DONE and sqlite.sqlite3_changes(db[0]) > 0
      sqlite.sqlite3_finalize(statement[0])
    end
  end
  sqlite.sqlite3_close(db[0])
  return deleted
end

-- The action of the optional script extras/OpenInWsl.lua, or nil when it is not installed.
local function findOpenInWsl()
  local i, macro = 1, mf.GetMacroCopy(1)
  while macro do
    if macro.id == OPEN_IN_WSL_ID then return macro.action end
    i = i + 1
    macro = mf.GetMacroCopy(i)
  end
end

-- Shows the dialog; returns the chosen path or nil, and true when Shift+Enter chose it.
-- Shift+Enter works only if canOpen is set.
local function choose(items, canOpen)
  local ID_BOX, ID_EDIT, ID_LIST = 1, 2, 4
  local screen = far.AdvControl("ACTL_GETFARRECT")
  local width = min(screen.Right - screen.Left + 1 - 4, 120)
  local height = min(screen.Bottom - screen.Top + 1 - 2, 30)
  local listHeight = height - 6
  local found = items
  local open = false

  local function rows()
    local list = {}
    for i, item in ipairs(found) do list[i] = { Text = far.TruncPathStr(item.path, width - 12) } end
    return list
  end
  local function title() return (" %s %d/%d "):format(TITLE, #found, #items) end

  local function onEvent(dlg, msg, id, param)
    if msg == F.DN_EDITCHANGE and id == ID_EDIT then
      found = search(items, dlg:send("DM_GETTEXT", ID_EDIT))
      dlg:send("DM_ENABLEREDRAW", 0)
      dlg:send("DM_LISTSET", ID_LIST, rows())
      if found[1] then dlg:send("DM_LISTSETCURPOS", ID_LIST, { SelectPos = 1, TopPos = 1 }) end
      dlg:send("DM_SETTEXT", ID_BOX, title())
      dlg:send("DM_ENABLEREDRAW", 1)
    elseif msg == F.DN_CONTROLINPUT and found[1] then
      local key = far.InputRecordToName(param) or ""
      if canOpen and (key == "ShiftEnter" or key == "ShiftNumEnter") then
        open = true
        dlg:send("DM_CLOSE", ID_EDIT)
        return true
      end
      local step = id == ID_EDIT and ({ Up = -1, Down = 1, PgUp = -listHeight, PgDn = listHeight })[key]
      if step then
        local pos = dlg:send("DM_LISTGETCURPOS", ID_LIST).SelectPos + step
        dlg:send("DM_LISTSETCURPOS", ID_LIST, { SelectPos = max(1, min(#found, pos)) })
        return true
      end
    end
  end

  local dialogItems = {
    { "DI_DOUBLEBOX", 3, 1, width - 4, height - 2, 0, "", "", 0, title() },
    { "DI_EDIT", 5, 2, width - 6, 2, 0, "", "", "DIF_FOCUS", "" },
    { "DI_TEXT", 0, 3, 0, 3, 0, "", "", "DIF_SEPARATOR", "" },
    { "DI_LISTBOX", 4, 4, width - 5, height - 3, rows(), "", "", "DIF_LISTNOBOX", "" },
  }
  local id = far.Dialog(win.Uuid("6B0E2D51-7C0B-4C53-9B4E-0D6F5D0B8A21"), -1, -1, width, height, nil,
    dialogItems, 0, onEvent)
  if id == ID_EDIT or id == ID_LIST then
    local item = found[dialogItems[ID_LIST][6].SelectIndex or 1]
    return item and item.path, open
  end
end

local function jump()
  local openInWsl = findOpenInWsl()
  local path, open = choose(loadHistory(), openInWsl ~= nil)
  if not path then return end
  if panel.SetPanelDirectory(nil, 1, path) then
    if open then openInWsl() end
    return
  end
  -- Keep comes first: Far focuses the first button, and the folder may only be offline.
  if far.Message("The folder is not available:\n" .. path .. "\n\nRemove it from the history?",
      TITLE, "&Keep;&Remove", "w") == 2 then
    local ok, deleted = pcall(removeFromHistory, path)
    if not (ok and deleted) then far.Message("The entry could not be removed.", TITLE, "OK", "w") end
  end
end

Macro {
  description = TITLE .. " " .. VERSION .. ": fuzzy jump to a folder from the history";
  area = "Shell";
  key = KEY;
  action = jump;
}

do return { prepare = prepare, search = search } end -- used by tests/test.lua; LuaMacro ignores it

--[[ License of FuzzyFarus and of fzf (the copyright lines are at the top of this file):

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
]]
