
local ADDON, HPI = ...
if not HPI.LFM or not HPI.IsForever() then return end
local M = HPI.LFM
local V = { offset = 0, screenOffset = 0, activityOffset = 0, rows = {}, screens = {}, edits = {}, checks = {} }
HPI.LFMView = V
local GOLD, GREY = "ffd100", "8a8a90"
local function textSafe(s) return tostring(s or ""):gsub("|", "||"):gsub("[\r\n]", " ") end
local function colour(s, h) return "|cff" .. h .. textSafe(s) .. "|r" end
local function label(parent, text, x, y, width, gold)
  local f = parent:CreateFontString(nil, "OVERLAY", gold and "GameFontNormal" or "GameFontHighlightSmall")
  f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  if width then f:SetWidth(width) end
  f:SetJustifyH("LEFT"); f:SetText(text)
  return f
end
local function button(parent, title, x, y, width, fn)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width, 22); b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y); b:SetText(title)
  b:SetScript("OnClick", fn)
  return b
end
local function shown(f, on) if on then f:Show() else f:Hide() end end
local function age(t)
  if type(t) ~= "number" then return "unknown" end
  local sec = math.max(0, HPI.Now() - t)
  if sec < 60 then return math.floor(sec) .. "s ago" end
  if sec < 3600 then return math.floor(sec/60) .. "m ago" end
  return math.floor(sec/3600) .. "h ago"
end
function V.RowText(r)
  local c = r.card or {}
  local summary = "Not seen"
  if r.seen then
    local pct = type(c.x) == "number" and type(c.y) == "number" and c.y > 0 and math.floor(c.x*100/c.y) or nil
    summary = "Seen | ChaseScore " .. tostring(HPI.CapScore(HPI.ScoreRaw(c)) or "?") .. " | ilvl " ..
      (type(c.ilvl) == "number" and string.format("%.1f", c.ilvl) or "?") .. " | enchanted " ..
      (pct and (pct .. "%") or "?") .. " | " .. tostring(c.spec or "spec unknown") .. " | " .. age(r.lastSeen) ..
      (r.shared and " | shared" or "") .. (c.partial and " | partial read" or "")
  end
  return r.name .. " | " .. tostring(r.class or "class ?") .. " | level " .. tostring(r.level or "?") .. " | " ..
    tostring(r.role or "role ?") .. " | " .. (r.count or 1) .. " members | " .. summary
end
function V.ScreenText(e)
  if e.deadline then return "Removing " .. e.name .. ": " .. (e.reason or "") .. " (" .. math.max(0,e.deadline-HPI.Now()) .. "s)" end
  return e.name .. ": " .. e.state .. (e.shared and " (shared)" or "") ..
    (e.waiting and (" - " .. e.waiting) or (e.reason and e.reason ~= "" and (" - " .. e.reason) or ""))
end
function V.HasKick(e) return e and e.manualKick == true end
function V.Kick(e) return e and M.Kick(e.name, true) end
local SEARCH_EVENTS = { "LFG_LIST_SEARCH_RESULTS_RECEIVED", "LFG_LIST_SEARCH_RESULT_UPDATED", "LFG_LIST_ACTIVE_ENTRY_UPDATE" }
local events = CreateFrame("Frame")
V.events = events
pcall(events.RegisterEvent, events, "GROUP_ROSTER_UPDATE")
pcall(events.RegisterEvent, events, "ADDON_LOADED")
pcall(events.RegisterEvent, events, "PLAYER_LOGIN")




local function findBack(frame, depth)
  if depth > 3 or type(frame) ~= "table" or type(frame.GetChildren) ~= "function" then return nil end
  local kids = { pcall(frame.GetChildren, frame) }
  if not kids[1] then return nil end
  for i = 2, #kids do
    local k = kids[i]
    local ok, t = pcall(function() return k.GetText and k:GetText() end)
    if ok and t == (BACK or "Back") and k ~= V.parentButton then return k end
  end
  for i = 2, #kids do local b = findBack(kids[i], depth + 1); if b then return b end end
end
function V.PlaceParentButton()
  local b, p = V.parentButton, LFGParentFrame
  if not b or not p then return end
  local back = findBack(p, 1)
  pcall(b.ClearAllPoints, b)
  if back then pcall(b.SetPoint, b, "LEFT", back, "RIGHT", 8, 0)
  else pcall(b.SetPoint, b, "BOTTOM", p, "BOTTOM", 0, 30) end
  V.parentAnchor = back and "back" or "bottom"
end
V.ACTIVITY_PICKER = false

V.BUTTON_TIP = { "ChaseScore: Looking For More",
  "It fills when the group finder is open: the groups it lists are screened here against your filters." }
local function buttonTip(b)
  if not b or type(b.SetScript) ~= "function" then return end
  b:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:ClearLines()
    GameTooltip:AddLine(V.BUTTON_TIP[1], 1, 0.82, 0)
    GameTooltip:AddLine(V.BUTTON_TIP[2], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end
local function attach()
  if not V.browseButton and LFGBrowseFrame then
    V.browseButton = button(LFGBrowseFrame, "ChaseScore", 12, -6, 110, function() M.Open() end)
    buttonTip(V.browseButton)
  end
  if not V.parentButton and LFGParentFrame and type(LFGParentFrame) == "table" then
    V.parentButton = button(LFGParentFrame, "ChaseScore", 0, 0, 110, function() M.Open() end)
    buttonTip(V.parentButton)
    V.PlaceParentButton()
    if type(LFGParentFrame.HookScript) == "function" then
      pcall(LFGParentFrame.HookScript, LFGParentFrame, "OnShow", function() V.PlaceParentButton() end)
    end
  end
end
local function tip(row)
  if not GameTooltip or not row.data then return end
  local r = row.data
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:ClearLines()
  GameTooltip:AddLine(textSafe(V.RowText(r)), 1, 0.82, 0, true)
  GameTooltip:AddLine(textSafe(r.comment), 0.8, 0.8, 0.8, true)
  for i, member in ipairs(r.members or {}) do
    if member.name then
      local p = M.Player(member.name, member)
      GameTooltip:AddLine(textSafe(V.RowText(p)), 1, 1, 1, true)
    else
      GameTooltip:AddLine("Member " .. i .. ": " .. textSafe(member.class or "class ?") .. " / " ..
        textSafe(member.role or "role ?") .. " / level " .. tostring(member.level or "?") .. " (name not supplied by game)", 1, 1, 1, true)
    end
  end
  for _, why in ipairs(r.reasons or {}) do GameTooltip:AddLine(textSafe(why), 1, 0.3, 0.3, true) end
  GameTooltip:Show()
end
local function updateSetting(key, value)
  M.Settings()[key] = value
  M.Tick(); V.Paint()
end
local function check(parent, title, key, x, y, group)
  local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  b:SetSize(24,24); b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  label(parent, title, x+25, y-6, nil)
  b:SetScript("OnClick", function(self)
    local s = M.Settings()
    if group then s[group][key] = self:GetChecked() and true or nil else s[key] = self:GetChecked() == true end
    M.Tick(); V.Paint()
  end)
  V.checks[#V.checks+1] = { frame = b, key = key, group = group }
  return b
end
local function edit(parent, title, key, x, y, max, text)
  label(parent, title, x, y, nil)
  local b = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y-18); b:SetSize(text and 720 or 90, 22)
  b:SetAutoFocus(false); b:SetMaxLetters(text and 200 or 8)
  local function save(self)
    local value = self:GetText() or ""
    if not text then value = tonumber(value); if not value or value ~= value then V.Paint(); return end; value = math.max(0, math.min(max, value)) end
    updateSetting(key,value)
    self:ClearFocus()
  end
  b:SetScript("OnEnterPressed", save); b:SetScript("OnEditFocusLost", function(self)

    if V.savingEdit then return end
    V.savingEdit = true; save(self); V.savingEdit = false
  end)
  b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  V.edits[key] = b
  return b
end
local function activityPaint()
  if not V.activityMenu then return end
  for i, b in ipairs(V.activityRows) do
    local a = M.activities[V.activityOffset+i]
    b.activity = a; b:SetText(a and textSafe(a.name) or ""); shown(b,a ~= nil)
  end
end
local function build()
  if V.frame then return V.frame end
  local f = CreateFrame("Frame", "ChaseScoreLFM", UIParent, "BackdropTemplate")
  V.frame = f
  f:SetSize(1000,740); f:SetPoint("CENTER"); f:SetClampedToScreen(true); f:SetFrameStrata("DIALOG")
  f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  f:SetBackdropColor(0.045,0.038,0.03,0.98); f:SetBackdropBorderColor(0.62,0.5,0.22,1)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1] = "ChaseScoreLFM" end
  label(f, "ChaseScore - Looking for more", 16,-12,600,true)
  button(f,"Close",914,-8,70,function() M.Close() end)
  V.activityButton = button(f,"Activity",16,-38,420,function() shown(V.activityMenu,not V.activityMenu:IsShown()); activityPaint() end)


  if not V.ACTIVITY_PICKER then V.activityButton:Hide() end
  button(f,"Refresh",448,-38,100,function() M.Refresh() end)
  V.status = label(f,"",560,-43,416)
  label(f,"Filters (0 = off; no roles/classes selected = all). Changes save immediately; Enter applies a number.",16,-70,950)
  edit(f,"Min ChaseScore","minScore",20,-91,100000)
  edit(f,"Min item level","minIlvl",155,-91,1000)
  edit(f,"Min level","minLevel",290,-91,100)
  edit(f,"Min enchanted %","minEnchantPct",425,-91,100)
  check(f,"Require enchants","requireEnchants",570,-106)
  check(f,"Only players seen","onlySeen",770,-106)
  label(f,"Roles wanted:",20,-142,100)
  for i, role in ipairs({ "tank", "healer", "dps" }) do check(f,role,role,120+(i-1)*110,-136,"roles") end
  check(f,"Auto remove failures (10s)","autoKick",500,-136)
  check(f,"Screen ALL group members","screenAll",750,-136)
  label(f,"Classes allowed:",20,-172,100)
  for i, class in ipairs({ "WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID" }) do
    check(f,class:sub(1,1)..class:sub(2):lower(),class,120+(i-1)*94,-166,"classes")
  end
  edit(f,"Removal whisper (%s = failed rules)","reasonText",20,-198,0,true)
  label(f,"Game listings - hover for all members and full comment",16,-246,720,true)
  button(f,"<",890,-240,40,function() V.offset = math.max(0,V.offset-7); V.Paint() end)
  button(f,">",940,-240,40,function() V.offset = math.min(math.max(0,#M.results-1),V.offset+7); V.Paint() end)
  V.resultCount = label(f,"",760,-246,120)
  for i = 1, 7 do
    local y = -268-(i-1)*43
    local r = CreateFrame("Button",nil,f)
    r:SetSize(964,41); r:SetPoint("TOPLEFT",f,"TOPLEFT",16,y)
    local bg = r:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(r); bg:SetColorTexture(1,1,1,i%2==0 and 0.035 or 0.015)
    r.summary = label(r,"",4,-3,780)
    r.summary:SetHeight(15); r.summary:SetWordWrap(false)
    r.detail = label(r,"",4,-20,780); r.detail:SetHeight(15); r.detail:SetWordWrap(false)

    r.armory = button(r,"Armory",790,-9,74,function() if r.data and HPI.ArmoryShow then HPI.ArmoryShow(r.data.name) end end)
    r.invite = button(r,"Invite",870,-9,86,function() if r.data then M.Invite(r.data.name) end end)
    r:SetScript("OnEnter",tip); r:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    V.rows[i] = r
  end
  label(f,"Screening - unread players are never removed; Keep stops screening that invitation",16,-578,960,true)
  V.screenCount = label(f,"",760,-602,120)
  button(f,"<",890,-596,40,function() V.screenOffset=math.max(0,V.screenOffset-3); V.Paint() end)
  button(f,">",940,-596,40,function() V.screenOffset=V.screenOffset+3; V.Paint() end)
  for i = 1, 3 do
    local r = CreateFrame("Frame",nil,f)
    r:SetSize(964,29); r:SetPoint("TOPLEFT",f,"TOPLEFT",16,-626-(i-1)*30)
    r.text = label(r,"",4,-5,770); r.text:SetHeight(22); r.text:SetWordWrap(false)
    r.keep = button(r,"Keep",784,-1,80,function() if r.data then M.Keep(r.data.name) end end)
    r.kick = button(r,"Kick",874,-1,80,function() if r.data then V.Kick(r.data) end end)
    V.screens[i] = r
  end
  V.activityMenu = CreateFrame("Frame",nil,f,"BackdropTemplate")
  local menu = V.activityMenu
  menu:SetSize(460,202); menu:SetPoint("TOPLEFT",f,"TOPLEFT",16,-61); menu:SetFrameLevel(f:GetFrameLevel()+10)
  menu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"}); menu:SetBackdropColor(0.08,0.065,0.04,1)
  V.activityRows={}
  for i=1,6 do
    local b
    b=button(menu,"",8,-6-(i-1)*26,444,function()
      if b.activity then M.Settings().activityID=b.activity.id; menu:Hide(); V.offset=0; M.Refresh() end
    end)
    V.activityRows[i]=b
  end
  button(menu,"Previous",8,-170,120,function() V.activityOffset=math.max(0,V.activityOffset-6); activityPaint() end)
  button(menu,"Next",332,-170,120,function() V.activityOffset=math.min(math.max(0,#M.activities-1),V.activityOffset+6); activityPaint() end)
  menu:Hide()
  f:Hide()
  f:SetScript("OnHide",function()
    for _,event in ipairs(SEARCH_EVENTS) do events:UnregisterEvent(event) end
    menu:Hide()
    if M.open then M.Close() end
  end)
  return f
end
function V.Paint()
  local f = V.frame
  if not f or not M.open then return end
  local s = M.Settings()
  V.status:SetText(textSafe(M.status))
  local activityName="Select activity"
  for _,a in ipairs(M.activities) do if a.id==s.activityID then activityName=a.name end end
  V.activityButton:SetText(textSafe(activityName).." v")
  for key,b in pairs(V.edits) do
    if not b:HasFocus() then b:SetText(tostring(s[key] or "")) end
  end
  for _,c in ipairs(V.checks) do c.frame:SetChecked(c.group and s[c.group][c.key] == true or not c.group and s[c.key] == true) end
  local rows=M.Rows()
  V.offset=math.min(V.offset,math.max(0,#rows-1))
  V.resultCount:SetText(#rows .. " listings")
  for i,r in ipairs(V.rows) do
    local data=rows[V.offset+i]; r.data=data; shown(r,data~=nil)
      if r.armory then shown(r.armory, data~=nil and HPI.ArmoryURL~=nil and HPI.ArmoryURL(data.name)~=nil) end
    if data then
      local h=data.verdict=="pass" and "40c040" or data.verdict=="fail" and "ff6060" or GREY
      r.summary:SetText(colour(V.RowText(data),h))
      local members={}
      for j,m in ipairs(data.members) do members[#members+1]=(m.name or ("Member "..j)).." "..(m.class or "?").."/"..(m.role or "?").."/"..tostring(m.level or "?") end
      local why=#data.reasons>0 and ("Needs: "..table.concat(data.reasons,", ").." | ") or ""
      r.detail:SetText(colour(why..table.concat(members,"; ").." | "..data.comment,GREY))
    end
  end
  local screens={}
  for _,e in pairs(M.screening) do screens[#screens+1]=e end
  table.sort(screens,function(a,b)
    if (a.deadline~=nil)~=(b.deadline~=nil) then return a.deadline~=nil end
    if a.invitedAt~=b.invitedAt then return a.invitedAt>b.invitedAt end
    return a.name<b.name
  end)
  V.screenOffset=math.min(V.screenOffset,math.max(0,#screens-1))
  V.screenCount:SetText(#screens .. " tracked")
  for i,r in ipairs(V.screens) do
    local e=screens[V.screenOffset+i]; r.data=e; shown(r,e~=nil)
    if e then
      r.text:SetText(colour(V.ScreenText(e),e.deadline and "ff6060" or e.state=="passed" and "40c040" or GREY))
      shown(r.keep,e.state~="kicked" and e.state~="left" and not e.keep)
      shown(r.kick,V.HasKick(e))
    end
  end
end
function V.Show()
  local f=build()
  for _,event in ipairs(SEARCH_EVENTS) do pcall(events.RegisterEvent,events,event) end
  f:Show(); V.Paint(); attach()
end
pcall(events.RegisterEvent, events, "ADDON_ACTION_BLOCKED")
pcall(events.RegisterEvent, events, "ADDON_ACTION_FORBIDDEN")
events:SetScript("OnEvent",function(_,event,a1)
  if event=="ADDON_LOADED" or event=="PLAYER_LOGIN" then attach()
  elseif event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN" then
    if a1=="ChaseScore" and M.ProbeBlocked then M.ProbeBlocked() end
  else M.Event(event) end
end)
attach()


if HPI.SlashAdd then HPI.SlashAdd("lfm",function(rest)
  if type(rest) == "string" and rest:lower():match("^%s*probe%s*$") then M.Probe() else M.Open() end
end,"/cs lfm - Looking for more: list, seen players, filters and screening") end
