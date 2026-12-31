-- Tests of the matcher, outside Far: run "luajit tests/test.lua" in the repository root.
local chunk = assert(loadfile("FuzzyFarus.lua"))
setfenv(chunk, setmetatable({ Macro = function() end }, { __index = _G }))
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
