
local ADDON, HPI = ...
if not HPI.IsForever() then return end
local window
local COMMENTS = "https://www.curseforge.com/wow/addons/chasescore/comments"
local MAX_ANSWER = 1200



local function names()
  local list, known, visited = {}, {}, {}
  local function add(value, kind)
    if type(value) ~= "string" or value == "" or (HPI.IsSecret and HPI.IsSecret(value)) then return end
    local low = value:lower()
    if known[low] then
      if kind == "guild" then known[low][2] = "guild" end
    else
      local entry = { low, kind }
      known[low] = entry; list[#list + 1] = entry
    end
  end
  local function walk(t)
    if type(t) ~= "table" or visited[t] then return end
    visited[t] = true
    if type(t.name) == "string" and type(t.sur) == "string" then add(t.name .. " " .. t.sur, "player") end
    for k, v in pairs(t) do
      if k ~= "errors" and k ~= "feedback" then
        if type(k) == "string" and k:match("^[^%s%-]+%-.+") and not k:match("^Player%-") then
          add(k, "player"); add(k:match("^([^%-]+)"), "player")
        end
        if type(v) == "table" then walk(v)
        elseif type(k) == "string" then
          local key = k:lower()
          if key == "guild" or key == "guildname" then add(v, "guild")
          elseif key == "name" or key == "sur" or key == "fullname" or key == "sender" or key == "by" or
            key == "playername" or key == "key" then add(v, "player") end
        end
      end
    end
  end
  walk(HPI.db)
  local guilds = HPI.db and HPI.db.guildHist
  if type(guilds) == "table" then for guild in pairs(guilds) do add(guild, "guild") end end
  if HPI.OwnRecord then local ok, p = pcall(HPI.OwnRecord); if ok then walk(p) end end
  local units = { "player", "target", "mouseover", "focus" }
  for i = 1, 4 do units[#units + 1] = "party" .. i end
  for i = 1, 40 do units[#units + 1] = "raid" .. i; units[#units + 1] = "nameplate" .. i end
  for _, unit in ipairs(units) do
    if type(UnitName) == "function" then local ok, n, s = pcall(UnitName, unit); if ok then add(n, "player"); add(s, "player") end end
    if type(GetGuildInfo) == "function" then local ok, g = pcall(GetGuildInfo, unit); if ok then add(g, "guild") end end
  end
  table.sort(list, function(a, b) return #a[1] > #b[1] end)
  return list
end

local function redact(text, list)
  text = type(text) == "string" and text or ""
  text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
  text = text:gsub("Player%-%w+%-%w+", "<player>")

  local low, out, pos = text:lower(), {}, 1
  while pos <= #text do
    local first, last, kind
    for _, n in ipairs(list) do
      local a, b = low:find(n[1], pos, true)
      if a and (not first or a < first or (a == first and b > last)) then first, last, kind = a, b, n[2] end
    end
    local protectedStart, protectedEnd
    for _, token in ipairs({ "<player>", "<guild>" }) do
      local a, b = low:find(token, pos, true)
      if a and (not protectedStart or a < protectedStart) then protectedStart, protectedEnd = a, b end
    end
    if protectedStart and (not first or protectedStart <= first) then
      out[#out + 1] = text:sub(pos, protectedEnd)
      pos = protectedEnd + 1
    elseif first then
      out[#out + 1] = text:sub(pos, first - 1)
      out[#out + 1] = "<" .. kind .. ">"
      pos = last + 1
    else out[#out + 1] = text:sub(pos); break end
  end
  return table.concat(out)
end
local function message(value, list)
  if HPI.IsSecret and HPI.IsSecret(value) then return "Unreadable error" end
  local text = type(value) == "string" and value or "Unknown error"
  text = text:match("^[^\r\n]*") or ""

  text = text:gsub("[^%s\"']*[\\/][^%s:]+", function(path)
    if path:find("ChaseScore[/\\]") or path:find("ChaseScore[/\\]") then
      return path:match("([^/\\]+)$") or "<file>"
    end
    return "<file>"
  end)
  return redact(text, list):sub(1, 300)
end

local function captureImpl(where, err)
  if not HPI.db then return end
  if type(HPI.db.errors) ~= "table" then HPI.db.errors = {} end
  local list = names()
  local rows = HPI.db.errors
  rows[#rows + 1] = { t = HPI.Now(), where = message(where, list), msg = message(err, list) }
  while #rows > 10 do table.remove(rows, 1) end
end
function HPI.CaptureError(where, err)
  pcall(captureImpl, where, err)
end

local function context()
  local out = "Window: closed"
  if HPI.WindowShown and HPI.WindowShown() then
    out = "Window: " .. (HPI.WindowCurrentTab() or "players")
    if HPI.SheetShown and HPI.SheetShown() then
      local view = HPI.SheetView()
      out = out .. "; player card: " .. (view and view.inner or "gear")
    end
  end
  return out
end
local function details(list, source)
  local version, build, day, interface
  if type(GetBuildInfo) == "function" then
    local ok; ok, version, build, day, interface = pcall(GetBuildInfo)
    if not ok then version, build, day, interface = nil, nil, nil, nil end
  end
  local out = { "ChaseScore version: " .. tostring(HPI.VERSION or "unknown"),
    "Game build: " .. tostring(version or "unknown") .. " / " .. tostring(build or "unknown") ..
      " / " .. tostring(day or "unknown") .. " / " .. tostring(interface or "unknown"), source,
    "Last ChaseScore errors (up to 5):" }
  local rows = type(HPI.db.errors) == "table" and HPI.db.errors or {}
  for i = math.max(1, #rows - 4), #rows do
    local r = rows[i]
    if type(r) == "table" then out[#out + 1] = message(r.where, list) .. ": " .. message(r.msg, list) end
  end
  if #rows == 0 then out[#out + 1] = "None recorded." end

  return (redact(table.concat(out, "\n"), list):gsub("[^\n]+", function(line) return line:sub(1, 300) end))
end
local function readOnly(box, text)
  box.readText = text or ""
  box:SetText(box.readText)
end
local function label(f, text, y)
  local t = HPI.UIText(f, "GameFontHighlightSmall")
  t:SetPoint("TOPLEFT", f, "TOPLEFT", 16, y); t:SetText(text)
  return t
end
local function box(f, y, height, readonly)
  local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 20, y); scroll:SetSize(528, height)
  local bg = HPI.UISolid(scroll:CreateTexture(nil, "BACKGROUND"), { 0.015, 0.015, 0.015, 1 })
  bg:SetAllPoints(scroll)
  local b = CreateFrame("EditBox", nil, scroll)
  b:SetMultiLine(true); b:SetFontObject("ChatFontNormal"); b:SetSize(528, height)
  b:SetAutoFocus(false)
  b:SetScript("OnEscapePressed", function(self) self:ClearFocus(); f:Hide() end)
  if readonly then
    b:SetScript("OnTextChanged", function(self)
      if self:GetText() ~= self.readText then self:SetText(self.readText or "") end
    end)
    b:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    b:SetScript("OnMouseUp", function(self) self:HighlightText() end)
  else b:SetMaxLetters(MAX_ANSWER) end
  b:SetScript("OnCursorChanged", function(self, _, y, _, h)

    local top = scroll:GetVerticalScroll() or 0
    if -y < top then scroll:SetVerticalScroll(-y)
    elseif -y + h > top + height then scroll:SetVerticalScroll(-y + h - height) end
  end)
  scroll:SetScrollChild(b)
  b.holder = scroll
  return b
end
local function setMode(f, mode)
  f.mode = mode == "bug" and "bug" or "idea"
  HPI.UIPicked(f.idea, f.mode == "idea"); HPI.UIPicked(f.bug, f.mode == "bug")
  f.prompts[1]:SetText(f.mode == "bug" and "What did you do?" or "Your idea / feedback")
  for i = 2, 3 do
    HPI.UIShowIf(f.answers[i], f.mode == "bug"); HPI.UIShowIf(f.answers[i].holder, f.mode == "bug")
    HPI.UIShowIf(f.prompts[i], f.mode == "bug")
  end
end
local function history(f, index)
  local rows = type(HPI.db.feedback) == "table" and HPI.db.feedback or {}
  f.historyIndex = math.max(1, math.min(#rows, index))
  local r = rows[f.historyIndex]
  readOnly(f.output, type(r) == "table" and redact(r.text, names()) or "")
  f.output:SetFocus(); f.output:HighlightText()
end
local function makeReport(f)
  local list = names()
  local added = details(list, f.source)
  readOnly(f.details, added)
  local out = { f.mode == "bug" and "Report a bug" or "Idea / feedback" }
  for i = 1, f.mode == "bug" and 3 or 1 do
    out[#out + 1] = f.prompts[i]:GetText() .. "\n" .. redact((f.answers[i]:GetText() or ""):sub(1, MAX_ANSWER), list)
  end
  out[#out + 1] = "Details we add\n" .. added
  local text = table.concat(out, "\n\n")
  if type(HPI.db.feedback) ~= "table" then HPI.db.feedback = {} end
  local rows = HPI.db.feedback
  rows[#rows + 1] = { text = text, time = HPI.Now(), version = HPI.VERSION }
  while #rows > 20 do table.remove(rows, 1) end
  f.historyIndex = #rows
  readOnly(f.output, text); f.output:SetFocus(); f.output:HighlightText()
  f.status:SetText("Saved on this computer. Ctrl+C to copy. Copy this and paste it on the page.")
end
local function build()
  local f = CreateFrame("Frame", "ChaseScoreBugReport", UIParent, "BackdropTemplate")
  f:SetSize(590, 692); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
  f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  HPI.UISolid(f:CreateTexture(nil, "BACKGROUND"), HPI.BOARD.PANEL):SetAllPoints(f)
  local title = label(f, "ChaseScore: feedback / report a bug", -14)
  title:SetFontObject("GameFontNormalLarge")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT"); close:SetScript("OnClick", function() f:Hide() end)
  label(f, "Saved here, last 20 reports. Nothing is sent automatically. Leave names out.", -38)
  f.idea = HPI.UIChip(f, "Idea / feedback", 130, 22, function() setMode(f, "idea") end)
  f.idea:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -60)
  f.bug = HPI.UIChip(f, "Bug report", 110, 22, function() setMode(f, "bug") end)
  f.bug:SetPoint("LEFT", f.idea, "RIGHT", 8, 0)
  f.answers, f.prompts = {}, {}
  for i, prompt in ipairs({ "What did you do?", "What did you expect?", "What happened instead?" }) do
    local y = -94 - (i - 1) * 66
    f.prompts[i] = label(f, prompt, y)
    f.answers[i] = box(f, y - 18, 38, false)
  end
  label(f, "Details we add (names removed, read only)", -292)
  f.details = box(f, -310, 72, true)
  f.make = HPI.UIChip(f, "Make report", 110, 22, function() makeReport(f) end)
  f.make:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -394)
  f.previous = HPI.UIChip(f, "Older report", 110, 22, function() history(f, (f.historyIndex or 1) - 1) end)
  f.previous:SetPoint("LEFT", f.make, "RIGHT", 14, 0)
  f.next = HPI.UIChip(f, "Newer report", 110, 22, function() history(f, (f.historyIndex or 0) + 1) end)
  f.next:SetPoint("LEFT", f.previous, "RIGHT", 8, 0)
  f.status = label(f, "Make report, then Ctrl+C to copy. Copy this and paste it on the page.", -426)
  f.output = box(f, -448, 104, true)
  label(f, "Paste it here: CurseForge comments (click, Ctrl+C to copy the link)", -564)
  f.url = box(f, -584, 22, true)
  f.issuesLabel = label(f, "Or GitHub issues (click, Ctrl+C to copy the link)", -618)
  f.issues = box(f, -638, 22, true)
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "ChaseScoreBugReport") end
  f:Hide()
  return f
end
function HPI.FeedbackOpen(mode)
  if not HPI.db then return nil end
  window = window or build()
  window.source = context()
  setMode(window, mode or window.mode)
  readOnly(window.details, details(names(), window.source))
  readOnly(window.url, COMMENTS)
  local issues = type(HPI.ISSUES_URL) == "string" and HPI.ISSUES_URL ~= "" and HPI.ISSUES_URL or nil
  readOnly(window.issues, issues)
  HPI.UIShowIf(window.issuesLabel, issues ~= nil)
  HPI.UIShowIf(window.issues, issues ~= nil); HPI.UIShowIf(window.issues.holder, issues ~= nil)
  window:Show(); window:Raise()
  local rows = HPI.db.feedback
  if type(rows) == "table" and #rows > 0 then
    while #rows > 20 do table.remove(rows, 1) end
    history(window, #rows)
  end
  return window
end
function HPI.FeedbackFrame() return window end
HPI.SlashAdd("feedback", function() return HPI.FeedbackOpen("idea") end, "/cs feedback - write feedback, copy it and paste it on the page")
HPI.SlashAdd("bug", function() return HPI.FeedbackOpen("bug") end, "/cs bug - report a bug, copy it and paste it on the page")
