# A settings edit outlives its setting, a profile or the mouse hold.
ENTRY = "Options/Window/WidgetsEntry.lua"
PAGE = "Options/Window/WindowPage.lua"


def fault(path, old, new, label, case):
    mutate(path, old, new, "fieldpass: " + label, expect="fieldpass: " + case, script="runscenarios.py")


fault("Options/Window/Widgets.lua", "\tW.DiscardEdit(row)\n", "",
      "reset leaves the draft open", "the gold reset supersedes a draft in its own box")
fault(ENTRY, "\t\tif row.off and row.box:HasFocus() then Leave(row) end\n", "",
      "the disabled box still takes keys", "a disabled duration gives the keyboard back")
fault(ENTRY, 'if not row.off and (type(IsMouseButtonDown)', 'if (type(IsMouseButtonDown)',
      "a disabled slider still follows the hand", "a disabled hold releases the slider")
fault(PAGE, "\t\tns.WindowWidgets.StopCapture()\n", "",
      "a new profile inherits key capture", "a profile change stops listening for a new key")
SWITCH = "drafts stay out of the next profile"
fault(PAGE, "\t\tns.WindowWidgets.ForgetEdits()\n", "",
      "old drafts overwrite the next profile", SWITCH)
fault(ENTRY, "\tBeginEdit(box.row)\n", "\tbox.row.given = box:GetText()\n",
      "the next profile inherits a number", SWITCH)
fault(ENTRY, "\tBeginEdit(row)\n\tif LINKS", "\trow.given = box:GetText()\n\tif LINKS",
      "the next profile inherits prompt text", SWITCH)
fault(ENTRY, "if on then BeginEdit(row) end", "if on then row.given = box:GetText() end",
      "the next profile inherits custom lines", SWITCH)
BAD = "malformed numbers leave the current setting in place"
fault(ENTRY, 'text:gsub("%%%s*$", "")', 'text:gsub("%%", "")',
      "the middle of a percentage is ignored", BAD)
fault(ENTRY, "if n and n > -math.huge and n < math.huge then", "if n then",
      "infinite input moves a slider to its limit", BAD)
fault(ENTRY, "return n and Clamp(n) or nil", "return tonumber(text) and Clamp(tonumber(text)) or nil",
      "an infinite position moves the prompt", BAD)
fault(ENTRY, 'local n = tonumber((text:gsub(",", ".")))', 'local n = tonumber((text:gsub(",", "."):gsub(" ", "")))',
      "two numbers are joined into one", BAD)
TIME = "a broken duration leaves the previous interval alone"
fault(ENTRY, 'if clean:find("%.%.") then return nil end', "",
      "repeated decimal points start a second term", TIME)
fault(ENTRY, "([^%d%s%.]*)%.?%s*", "([^%d%s%.]*)[%s%.]*",
      "a fraction becomes a whole number", TIME)
fault(ENTRY, "if b < #clean then return nil end", "",
      "two numbers are added into one interval", TIME)
fault(ENTRY, 'if b < #clean or letters:find("%p") then', 'if letters:find("%p") then',
      "a pasted exponent changes the interval", TIME)
fault(ENTRY, 'if b < #clean or letters:find("%p") then', 'if b < #clean then',
      "a pasted percentage changes the interval", TIME)
fault(ENTRY, "if total == math.huge then return nil end", "",
      "a duration overflow moves the slider", TIME)
