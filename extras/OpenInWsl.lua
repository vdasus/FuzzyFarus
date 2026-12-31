-- OpenInWsl: open the current Far folder in WSL, in Windows Terminal.
-- https://github.com/vdasus/FuzzyFarus
-- Copyright (c) 2026 vdasus. MIT License.

local KEY = "CtrlAltW" -- the hotkey, in Far macro notation

Macro {
  description = "Open the current folder in WSL";
  area = "Shell";
  key = KEY;
  flags = "NoPluginPanels";
  action = function()
    panel.SetCmdLine(nil, "wt -d . wsl") -- Far runs it in the folder of the active panel
    Keys("Enter")
  end;
}
