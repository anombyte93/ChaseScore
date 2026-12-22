






local ADDON, HPI = ...
if not HPI.LFM or not HPI.IsForever() then return end
local M = HPI.LFM
local V = { offset = 0, screenOffset = 0, activityOffset = 0, rows = {}, screens = {}, edits = {}, checks = {},
  showFilters = false, showScreening = false, paints = 0 }
HPI.LFMView = V

V.ROWS, V.ROW_H, V.SCREENS, V.SCREEN_H = 12, 36, 6, 36
V.NOTE_CHARS = 70



V.TOP, V.PANEL_Y = 118, -88

V.COLS = { name = { x = 62, w = 190 }, spec = { x = 256, w = 128 }, score = { x = 388, w = 64 }, ilvl = { x = 456, w = 40 },
  ench = { x = 500, w = 46 }, stars = { x = 550, w = 46 } }
V.CARD_TAB = "why"
local GOLD, GREY, MOON, SOFT = "ffd100", "8a8fa8", "c8d4ff", "dfe6ff"

V.THEME = { bg = { 0.035, 0.045, 0.085, 0.96 }, edge = { 0.55, 0.65, 0.95, 0.9 }, rowA = 0.035, rowB = 0.012,
  hover = { 0.45, 0.55, 1, 0.14 }, panel = { 0.05, 0.065, 0.12, 0.99 } }


local function textSafe(s)
  return (tostring(s or ""):gsub("|", "||"):gsub("||K(%a%d+)||k", "|K%1|k"):gsub("[\r\n]", " "))
end
local function colour(s, h) return "|cff" .. h .. textSafe(s) .. "|r" end




function V.NoteText(text, n)
  local s = tostring(text or ""):gsub("[\r\n]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  n = n or V.NOTE_CHARS
  if #s <= n then return s end
  local cut, i = n, 1
  while true do
    local a, b = s:find("|K%a%d+|k", i)
    if not a then break end
    if a <= cut and b > cut then cut = a - 1; break end
    i = b + 1
  end
  while cut > 0 do
    local c = s:byte(cut + 1)
    if c and c >= 128 and c < 192 then cut = cut - 1 else break end
  end
  return (s:sub(1, cut):gsub("%s+$", "")) .. "..."
end
local function label(parent, text, x, y, width, gold, font)
  local f = parent:CreateFontString(nil, "OVERLAY", font or (gold and "GameFontNormal" or "GameFontHighlight"))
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
local function glass(f, c)
  if not f.SetBackdrop then return end
  f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  local bg = c or V.THEME.bg
  f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4]); f:SetBackdropBorderColor(unpack(V.THEME.edge))
end
local function age(t)
  if type(t) ~= "number" then return "unknown" end
  local sec = math.max(0, HPI.Now() - t)
  if sec < 60 then return "just now" end
  if sec < 3600 then return math.floor(sec/60) .. " min ago" end
  if sec < 2 * 86400 then return math.floor(sec/3600) .. " h ago" end
  return math.floor(sec/86400) .. " days ago"
end

local function shortAge(t)
  if type(t) ~= "number" then return "?" end
  local sec = math.max(0, HPI.Now() - t)
  if sec < 3600 then return math.max(1, math.floor(sec / 60)) .. "m" end
  if sec < 2 * 86400 then return math.floor(sec / 3600) .. "h" end
  return math.floor(sec / 86400) .. "d"
end
V.ShortAge = shortAge
local SRC = { inspect = "your inspect", saved = "their saved card", board = "the ChaseScore board", armory = "the armory" }
V.SRC = SRC
local function roleWord(r)
  return r.role or (type(r.roleText) == "string" and r.roleText) or nil
end
local function classOf(r) return r.class or (r.info and r.info.class) end
local function specOf(r) return (r.info and r.info.spec) or (r.card and r.card.spec) end


function V.RowText(r)
  local parts = { tostring(r.name), HPI.ClassText and classOf(r) and HPI.ClassText(classOf(r)) or tostring(classOf(r) or "class ?") }
  if specOf(r) then parts[#parts + 1] = tostring(specOf(r)) end
  parts[#parts + 1] = "level " .. tostring(r.level or "?")
  parts[#parts + 1] = tostring(roleWord(r) or "role ?")
  local i = r.info
  if i and i.score then
    parts[#parts + 1] = "ChaseScore " .. i.score .. (i.partial and " (part read)" or "")
    parts[#parts + 1] = "ilvl " .. (type(i.ilvl) == "number" and string.format("%.1f", i.ilvl) or "?")
    parts[#parts + 1] = (SRC[i.src] or i.src) .. ", " .. age(i.t)
  else
    parts[#parts + 1] = "ChaseScore unknown"
    local a = HPI.ArmoryOn and HPI.ArmoryOn() and r.armory
    if type(a) == "table" and a.state == "none" then parts[#parts + 1] = "armory: not fetched yet" end
  end
  return table.concat(parts, " | ")
end
function V.ScreenText(e)
  if e.deadline then return "Removing " .. e.name .. ": " .. (e.reason or "") .. " (" .. math.max(0,e.deadline-HPI.Now()) .. "s)" end

  local arm
  if e.state == "reading" and type(HPI.ArmoryWords) == "function" then
    local ok, w = pcall(HPI.ArmoryWords, e.name)
    arm = ok and type(w) == "string" and w or nil
  end
  return e.name .. ": " .. e.state .. (e.shared and " (shared)" or "") ..
    (e.waiting and (" - " .. e.waiting) or (e.reason and e.reason ~= "" and (" - " .. e.reason) or "")) ..
    (arm and (" | " .. arm) or "")
end



V.TONE = { good = "40c040", bad = "ff6060", wait = "c8c8c8", gone = "8a8fa8" }
function V.Cells(r)
  local c = { score = "", ilvl = "", wait = "", ench = "", note = "", known = "", enchShort = "", stars = "" }
  local i = type(r) == "table" and r.info or nil

  local kn = type(r) == "table" and M.Known and select(2, pcall(M.Known, r)) or nil
  kn = type(kn) == "table" and kn or nil
  local knWords = kn and V.KnownWords(kn) or ""
  if kn and kn.stars then c.stars = colour(string.format("%.1f", kn.stars.avg), kn.stars.avg <= (M.WARN_STARS or 2) and "ff6060" or GOLD) end
  if type(i) == "table" and i.score then
    c.score = colour(i.score, GOLD)
    c.ilvl = type(i.ilvl) == "number" and colour(string.format("%.0f", i.ilvl), SOFT) or colour("no ilvl", GREY)
    if type(i.x) == "number" and type(i.y) == "number" and i.y > 0 then
      c.ench = "Enchanted " .. i.x .. " of " .. i.y
      c.enchShort = colour(i.x .. "/" .. i.y, i.x >= i.y and "40c040" or SOFT)
    end
    local bits = {}
    if knWords ~= "" then bits[#bits + 1] = knWords end
    if c.ench ~= "" then bits[#bits + 1] = c.ench end
    if i.sim then bits[#bits + 1] = "by sim" end
    if i.partial then bits[#bits + 1] = "part read" end
    if i.src == "armory" then bits[#bits + 1] = "armoury, at last logout" end
    local pend = M.ArmoryPending and select(2, pcall(M.ArmoryPending, r.name)) or nil
    if type(pend) == "string" then bits[#bits + 1] = pend end
    c.known = colour(table.concat(bits, ", "), GREY)
    c.ench = colour(c.ench, SOFT)
  elseif type(r) == "table" then
    local short, arm = "not read yet", nil
    if M.Unknown then
      local ok, a, b = pcall(M.Unknown, r)
      if ok and type(a) == "string" then short, arm = a, b end
    end
    c.wait = colour(short, GREY)
    c.known = colour((knWords ~= "" and (knWords .. ((arm or "") ~= "" and ", " or "")) or "") .. (arm or ""), GREY)
  end
  if type(r) == "table" and type(r.comment) == "string" and r.comment ~= "" then c.note = colour(V.NoteText(r.comment), "b8c0d8") end
  return c
end
function V.HasKick(e) return e and e.manualKick == true end
function V.Kick(e) return e and M.Kick(e.name, true) end
local SEARCH_EVENTS = { "LFG_LIST_SEARCH_RESULTS_RECEIVED", "LFG_LIST_SEARCH_RESULT_UPDATED", "LFG_LIST_ACTIVE_ENTRY_UPDATE",
  "LFG_LIST_SEARCH_FAILED" }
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









V.LIFT = 3
local function levelOf(f)
  if type(f) ~= "table" or type(f.GetFrameLevel) ~= "function" then return 0 end
  local ok, l = pcall(f.GetFrameLevel, f)
  return ok and type(l) == "number" and l or 0
end
local function isShown(f)
  if type(f) ~= "table" or type(f.IsShown) ~= "function" then return false end
  local ok, s = pcall(f.IsShown, f)
  return ok and s == true
end
local function lift(b, pageLevel) if type(b.SetFrameLevel) == "function" then pcall(b.SetFrameLevel, b, pageLevel + V.LIFT) end end
function V.PlaceParentButton()
  local bb, browse = V.browseButton, LFGBrowseFrame
  if bb and type(browse) == "table" then
    local send = browse.SendMessageButton
    pcall(bb.ClearAllPoints, bb)
    if type(send) == "table" then pcall(bb.SetPoint, bb, "LEFT", send, "RIGHT", 8, -1)
    else pcall(bb.SetPoint, bb, "BOTTOM", browse, "BOTTOM", 0, 18) end
    lift(bb, levelOf(browse))
  end
  local b, p = V.parentButton, LFGParentFrame
  if not b or not p then return end
  local pageLevel = levelOf(p) + 1
  for _, f in pairs({ LFGListingFrame, LFGBrowseFrame, LFGWhoListFrame }) do pageLevel = math.max(pageLevel, levelOf(f)) end

  local who = isShown(LFGWhoListFrame)
  local back = not who and findBack(p, 1) or nil
  pcall(b.ClearAllPoints, b)
  if who then pcall(b.SetPoint, b, "BOTTOMLEFT", p, "BOTTOMLEFT", 21, 18)
  elseif back then pcall(b.SetPoint, b, "LEFT", back, "RIGHT", 8, -1)
  else pcall(b.SetPoint, b, "BOTTOM", p, "BOTTOM", 0, 18) end
  V.parentAnchor = who and "who" or back and "back" or "bottom"
  lift(b, pageLevel)
  if bb and isShown(browse) then pcall(b.Hide, b) else pcall(b.Show, b) end
end
local function hookPage(f)
  V.hookedPages = V.hookedPages or {}
  if type(f) ~= "table" or type(f.HookScript) ~= "function" or V.hookedPages[f] then return end
  V.hookedPages[f] = true
  pcall(f.HookScript, f, "OnShow", function() V.PlaceParentButton() end)
  pcall(f.HookScript, f, "OnHide", function() V.PlaceParentButton() end)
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
  local made = false
  if not V.browseButton and LFGBrowseFrame then
    V.browseButton = button(LFGBrowseFrame, "ChaseScore", 12, -6, 110, function() M.Open() end)
    buttonTip(V.browseButton)
    made = true
  end
  if not V.parentButton and LFGParentFrame and type(LFGParentFrame) == "table" then
    V.parentButton = button(LFGParentFrame, "ChaseScore", 0, 0, 110, function() M.Open() end)
    buttonTip(V.parentButton)
    made = true
    if type(LFGParentFrame.HookScript) == "function" then
      pcall(LFGParentFrame.HookScript, LFGParentFrame, "OnShow", function() V.PlaceParentButton() end)
    end
  end
  if V.parentButton then
    hookPage(LFGListingFrame); hookPage(LFGBrowseFrame); hookPage(LFGWhoListFrame)
  end
  if made then V.PlaceParentButton() end
end

function V.TipLines(r)
  local out = {}
  local hex = HPI.ClassHex and classOf(r) and HPI.ClassHex(classOf(r)) or "ffffff"
  out[#out + 1] = { colour(r.shown or r.name, hex) .. (r.rank and colour("  #" .. r.rank, GREY) or ""), 1, 1, 1 }
  local what = {}
  if specOf(r) then what[#what + 1] = specOf(r) end
  if classOf(r) and HPI.ClassText then what[#what + 1] = HPI.ClassText(classOf(r)) end
  if roleWord(r) then what[#what + 1] = roleWord(r) end
  if r.level then what[#what + 1] = "level " .. r.level end
  if #what > 0 then out[#out + 1] = { table.concat(what, " - "), 0.85, 0.88, 1 } end
  local i = r.info
  if i and i.score then
    out[#out + 1] = { "ChaseScore " .. colour(i.score, GOLD) .. (i.sim and " by sim" or "") ..
      (i.partial and " (part read)" or "") .. "    Item level " ..
      (type(i.ilvl) == "number" and string.format("%.1f", i.ilvl) or "not known"), 1, 1, 1 }
    if type(i.x) == "number" and type(i.y) == "number" and i.y > 0 then
      out[#out + 1] = { "Enchanted " .. i.x .. " of " .. i.y, 0.8, 0.8, 0.8 }
    end
    out[#out + 1] = { "From " .. (SRC[i.src] or textSafe(i.src)) .. ", " .. age(i.t), 0.6, 0.65, 0.8 }
  else

    local short, arm, long = "", nil, nil
    if M.Unknown then
      local ok, a, b, c = pcall(M.Unknown, r)
      if ok then short, arm, long = a, b, c end
    end
    if short == "not read yet" or not long then
      out[#out + 1] = { "ChaseScore unknown: never read near you, and nobody has shared their card.", 0.75, 0.75, 0.8 }
      long = type(long) == "string" and long:gsub("^Not read yet: never inspected by you, and nobody has shared their card%.%s*", "") or ""
      if long ~= "" then out[#out + 1] = { long, 0.75, 0.75, 0.8 } end
    else
      out[#out + 1] = { "ChaseScore unknown: " .. long, 0.75, 0.75, 0.8 }
    end
  end
  if HPI.LogsLine then
    local lt, ls = HPI.LogsLine(r.name, r.level)
    if lt then out[#out + 1] = { lt, ls == "parse" and 1 or 0.6, ls == "parse" and 1 or 0.65, ls == "parse" and 1 or 0.8 } end
  end

  local kn = M.Known and select(2, pcall(M.Known, r)) or nil
  if type(kn) == "table" then
    if kn.stars then
      local s = kn.stars
      out[#out + 1] = { "Your rating: " .. string.format("%.1f", s.avg) .. " stars, " .. tostring(s.runs or 0) ..
        ((s.runs or 0) == 1 and " run" or " runs") .. (s.few and ", few ratings" or ""), 1, 0.82, 0 }
    end
    if kn.runs then
      out[#out + 1] = { kn.runs .. (kn.runs == 1 and " run" or " runs") .. " with you" ..
        (kn.last and (", last " .. M.DayWords(kn.last)) or "") .. (kn.place and (" in " .. textSafe(kn.place)) or ""), 0.56, 0.82, 1 }
    end
    if kn.dealings then out[#out + 1] = { textSafe(kn.dealings), 0.56, 0.82, 1 } end
  end
  if type(r.entry) == "table" and r.stateText then
    out[#out + 1] = { textSafe(r.stateText .. (r.reasonText and (" - " .. r.reasonText) or "")), 0.9, 0.85, 0.6 }
  end
  if r.group then
    local c, known = M.GroupRoleCounts(r.members)
    out[#out + 1] = { "Group of " .. tostring(r.count) .. " looking for more" .. (known > 0 and (": " .. c.tank .. " tank, " ..
      c.healer .. " healer, " .. c.dps .. " dps") or "") .. ". " .. textSafe(r.name) .. " leads it.", 0.9, 0.85, 0.6 }
    if type(r.activities) == "table" and #r.activities > 0 then
      out[#out + 1] = { "For: " .. textSafe(table.concat(r.activities, ", ")), 0.6, 0.75, 1 }
    end
  end
  if type(r.comment) == "string" and r.comment ~= "" then out[#out + 1] = { "Note: " .. textSafe(r.comment), 0.7, 0.7, 0.7 } end
  local wh = M.WhisperedTo and M.WhisperedTo(r.name)
  if wh and HPI.Now() - wh.t < M.WHISPER_SHOW then
    out[#out + 1] = { "You whispered them at " .. M.ClockText(wh.t) .. ".", 0.44, 0.69, 1 }
  end
  out[#out + 1] = { "Click: their card (gear, enchants, each slot against the best).", 0.55, 0.75, 1 }
  if V.MenuOn() then out[#out + 1] = { "Right-click: whisper, invite, ask who knows them.", 0.55, 0.75, 1 } end
  if r.group then
    out[#out + 1] = { "Whisper: opens a whisper to the leader. You type it; nothing is sent until you press Enter.", 0.55, 0.75, 1 }
  end
  return out
end
local function tip(row)
  if not GameTooltip or not row.data then return end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:ClearLines()
  for _, l in ipairs(V.TipLines(row.data)) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], true) end
  GameTooltip:Show()
end
V.Tip = tip



function V.Say(text) V.note, V.noteAt = text, HPI.Now(); if V.frame then V.Paint() end end


function V.Marks(r)
  if type(r) ~= "table" or type(r.name) ~= "string" then return "" end
  local parts = {}
  if r.asking then parts[#parts + 1] = colour("whispered you " .. M.ClockText(r.asking), GOLD) end

  local wh = M.WhisperedTo and M.WhisperedTo(r.name)
  if wh and HPI.Now() - wh.t < M.WHISPER_SHOW then
    parts[#parts + 1] = colour("you whispered " .. M.ClockText(wh.t), "70b0ff")
  end
  if M.AdsOn and M.AdsOn() then
    local sent = M.AdSentTo(r.name)
    if sent and type(sent.t) == "number" and HPI.Now() - sent.t < M.AD_AGAIN then
      parts[#parts + 1] = colour("ad sent " .. M.ClockText(sent.t), "70d070")
    end
    if M.AdTicked(r.name) then parts[#parts + 1] = colour("ticked for ad", "ffd100") end
  end
  if #parts == 0 then return "" end
  return table.concat(parts, colour(", ", GREY)) .. colour(", ", GREY)
end

function V.PaintAds()
  local s = M.Settings()
  local ads = type(s.ads) == "table" and s.ads or {}
  local ad, pick = M.AdPicked()
  for i, slot in ipairs(V.adSlots or {}) do
    local a = ads[i]
    slot.use:SetChecked(pick == i)

    if a and not slot.name:HasFocus() then slot.name:SetText(a.name) end
    if not slot.text:HasFocus() then slot.text:SetText(a and a.text or "") end
  end
  local n = M.AdTickCount()
  V.adNext:SetText("Send to next ticked (" .. n .. ")")
  V.adLine:SetText(colour(ad and ('Picked: "' .. ad.name .. '". Right-click a player: Send ad whispers it to them. ' ..
    "Or tick players (right-click, Tick for ad), then press Send to next: one whisper a press.") or
    "Write an ad: a name, then the text, then Enter. Then right-click a player and choose Send ad.", SOFT))
  if not V.adCopy:HasFocus() then V.adCopy:SetText(ad and ad.text or "") end
  local own = M.OwnListingWords and select(2, pcall(M.OwnListingWords)) or nil
  V.adOwn:SetText(colour(type(own) == "string" and own or "You have no listing in the game's list right now.", GREY))
  local log, lines = type(s.adLog) == "table" and s.adLog or {}, {}
  for i = #log, math.max(1, #log - 3), -1 do
    local l = log[i]
    lines[#lines + 1] = M.ClockText(l.t) .. "  " .. tostring(l.name) .. ": " .. tostring(l.ad)
  end
  V.adLog:SetText(colour(#lines > 0 and table.concat(lines, "\n") or "Nothing sent yet.", GREY))
end


function V.KnownWords(k)
  if type(k) ~= "table" then return "" end
  if type(k.dealings) == "string" and k.dealings ~= "" then return k.dealings end
  if k.runs then
    return k.runs .. (k.runs == 1 and " run" or " runs") .. " with you" .. (k.last and (", last " .. M.DayWords(k.last)) or "")
  end
  return ""
end


function V.MenuOn() return not HPI.FeatureOn or HPI.FeatureOn("lfmMenu") end
function V.MenuClose() if V.menu then V.menu.data = nil; V.menu:Hide() end end
function V.MenuOpen(row, data)
  local menu = V.menu
  if not menu or type(data) ~= "table" or type(data.name) ~= "string" or not V.MenuOn() then V.MenuClose(); return false end
  menu.data = data
  local show = { whisper = true, card = true, close = true,
    invite = not data.group and not (type(data.entry) == "table" and data.entry.member == true),
    armory = HPI.ArmoryOn ~= nil and HPI.ArmoryOn() and HPI.ArmoryURL ~= nil and HPI.ArmoryURL(data.name) ~= nil,
    ask = type(HPI.NetAsk) == "function" and not data.group,
    ad = M.AdsOn() and not data.group, tick = M.AdsOn() and not data.group }
  if show.tick and menu.items.tick then menu.items.tick:SetText(M.AdTicked(data.name) and "Untick" or "Tick for ad") end
  local y = -22
  for _, key in ipairs(menu.order) do
    local b = menu.items[key]
    shown(b, show[key] == true)
    if show[key] then b:ClearAllPoints(); b:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, y); y = y - 23 end
  end
  menu.title:SetText(colour(data.shown or data.name, GOLD))
  menu:SetHeight(-y + 4)
  menu:ClearAllPoints()
  menu:SetPoint("TOPLEFT", row, "TOPLEFT", 240, -14)
  menu:Show()
  return true
end


function V.AskAbout(d)
  if type(d) ~= "table" or type(HPI.NetAsk) ~= "function" then return false end
  local key = d.key or d.rawKey or (M.RawKey and M.RawKey(d.name))
  if type(key) ~= "string" then V.Say("Cannot ask about " .. tostring(d.name) .. ": no full name."); return false end
  local name = d.shown or d.name
  local ok, sent, why = pcall(HPI.NetAsk, key, function(a, from)
    local line
    if type(HPI.VetAnswerLine) == "function" then
      local ok2, l = pcall(HPI.VetAnswerLine, a, from, HPI.Now())
      line = ok2 and (type(l) == "table" and l.text or l) or nil
    end
    V.Say(type(line) == "string" and line or (tostring(from) .. " knows " .. name .. "."))
  end, function(count)
    if (tonumber(count) or 0) == 0 then V.Say("Nobody who answered knows " .. name .. ".") end
  end)
  if not ok or sent == false then V.Say(type(why) == "string" and why or ("Could not ask about " .. name .. ".")); return false end
  V.Say("Asked other ChaseScore users about " .. name .. "...")
  return true
end

function V.GroupWords(r)
  local c, known = M.GroupRoleCounts(r.members)
  return "group of " .. tostring(r.count or "?") .. (known > 0 and (" (" .. c.tank .. "/" .. c.healer .. "/" .. c.dps .. ")") or "")
end


function V.Whisper(name)
  if type(name) ~= "string" or name == "" then return false end
  if type(HPI.ChatLine) == "function" and HPI.ChatLine(name, "") then return true end
  V.Say("Could not open a whisper here. Type /w " .. name)
  return false
end
function V.OpenGear(r)
  if type(r) ~= "table" then return false end
  local p = r.player
  local guid = type(p) == "table" and type(p.guid) == "string" and p.guid or nil
  local live = false
  if guid and type(HPI.FindUnit) == "function" and type(HPI.Enqueue) == "function" then
    local ok, tok = pcall(HPI.FindUnit, guid)
    if ok and tok then local okq, q = pcall(HPI.Enqueue, tok, 0); live = okq and q == true end
  end







  local opened = false
  local gear = type(p) == "table" and type(p.inspect) == "table" and type(p.inspect.items) == "table" and
    next(p.inspect.items) ~= nil
  if not gear and type(r.info) == "table" and (r.info.src == "saved" or r.info.src == "armory") then gear = true end
  if not gear and M.ArmoryState then
    local oka, st = pcall(M.ArmoryState, r.name)
    gear = oka and (st == "have" or st == "loading")
  end
  local tab = gear and V.CARD_TAB or "gear"
  local okb, bdb = pcall(function() return type(HPI.BoardDB) == "function" and HPI.BoardDB() or nil end)
  bdb = okb and type(bdb) == "table" and bdb or nil
  local tabWas = bdb and bdb.cardTab
  local shown = r.shown or r.name
  if r.key and type(p) == "table" and type(HPI.SheetOpen) == "function" then
    local ok, res = pcall(HPI.SheetOpen, r.key, nil, nil, tab, true)
    opened = ok and res == true
  end
  local b = r.info and r.info.board
  if not opened and b and type(HPI.SheetOpenBoardRow) == "function" then
    local ok, res = pcall(HPI.SheetOpenBoardRow, { key = b.key, name = b.name or r.name, class = b.class, spec = b.spec,
      level = b.level, ilvl = b.ilvl, scoreRaw = b.scoreRaw, points = b.scoreRaw, guild = b.guild, guid = b.guid, t = b.t,
      listSrc = b.src }, tab)
    opened = ok and res == true
  end
  local i = r.info
  if not opened and type(i) == "table" and i.src == "armory" and (r.rawKey or r.key) and
    type(HPI.SheetOpenBoardRow) == "function" then
    local ok, res = pcall(HPI.SheetOpenBoardRow, { key = r.rawKey or r.key, name = r.name, class = classOf(r), spec = i.spec,
      level = r.level or i.level, ilvl = i.ilvl, scoreRaw = i.raw, points = i.raw, t = i.t, listSrc = "armory" }, tab)
    opened = ok and res == true
  end
  if bdb then bdb.cardTab = tabWas end




  local asked, at
  local AL = HPI.ArmoryLive
  if not gear and not live and type(AL) == "table" and type(AL.Priority) == "function" then
    local okp, res, t = pcall(AL.Priority, r.name)
    if okp and (res == "sent" or res == "waiting") then
      asked, at = res, M.ClockText(t)
      V.armoryClick = { slug = HPI.ArmorySlug(r.name), name = r.name, shown = shown, at = HPI.Clock() }
      if opened and type(HPI.SheetRefresh) == "function" then pcall(HPI.SheetRefresh) end
    end
  end
  local tail = asked == "sent" and (" Asked the armoury for their gear (" .. at .. "); it shows here when it comes.") or
    (asked == "waiting" and (" The armoury was asked at " .. at .. "; no answer yet.") or "")
  if opened then
    V.Say("Showing " .. shown .. "'s card" .. (live and "; reading their gear live now." or
      (gear and "." or (": only their score is known, no gear yet." .. tail))))
  elseif live then
    V.Say(shown .. ": nothing stored yet; reading their gear live now (a moment).")
  elseif asked then
    V.Say(shown .. ": no gear stored." .. tail)
  else
    V.Say(shown .. ": no gear to show. Not near you (an inspect needs them within 28 yards, out of combat, your faction)" ..
      " and nobody has shared their card.")
  end
  return opened or live or asked ~= nil
end


V.CLICK_KEEP = 300
function V.OnArmoryAnswer(slugs)
  local c = V.armoryClick
  if type(c) ~= "table" or type(slugs) ~= "table" then return false end
  local mine = false
  for _, s in ipairs(slugs) do if s == c.slug then mine = true end end
  if not mine then return false end
  V.armoryClick = nil
  if HPI.Clock() - c.at > V.CLICK_KEEP or not M.open then return false end
  local okS, st = pcall(M.ArmoryState, c.name)
  st = okS and st or nil
  if st == "miss" then V.Say(c.shown .. " is not on the armoury."); return true end
  if st == "broken" then V.Say("The armoury can't show " .. c.shown .. ": its page for them is not working."); return true end
  if st == "loading" then
    c.loading = true
    V.armoryClick = c
    V.Say(c.shown .. ": the armoury's gear is in; the game is still loading the items.")
    return true
  end
  if st ~= "have" then return false end
  local row
  for _, r in ipairs(M.Rows()) do if r.name == c.name then row = r; break end end
  if not row and type(M.ScreenRow) == "function" then
    for _, e in pairs(M.screening) do
      if type(e) == "table" and e.name == c.name then local okr, r = pcall(M.ScreenRow, e); if okr then row = r end end
    end
  end
  local up = type(HPI.SheetShownName) == "function" and select(2, pcall(HPI.SheetShownName)) or nil
  local theirs = type(up) == "string" and HPI.ArmorySlug(up) == c.slug
  if row and (up == nil or up == false or theirs) then return V.OpenGear(row) end
  V.Say(c.shown .. "'s armoury gear is in: click them to see it.")
  return true
end
local function updateSetting(key, value)
  M.Settings()[key] = value
  M.Dirty(); M.Tick(); V.Paint()
end
local function check(parent, title, key, x, y, group, after)
  local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  b:SetSize(24,24); b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  label(parent, title, x+25, y-5, nil)
  b:SetScript("OnClick", function(self)
    local s = M.Settings()
    if group then s[group][key] = self:GetChecked() and true or nil else s[key] = self:GetChecked() == true end
    if after then after(s) end
    M.Dirty(); M.Tick(); V.Paint()
  end)
  V.checks[#V.checks+1] = { frame = b, key = key, group = group }
  return b
end
local function edit(parent, title, key, x, y, max, text, width)
  label(parent, title, x, y, nil)
  local b = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  b:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 4, y-18); b:SetSize(width or (text and 560 or 80), 22)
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


V.DUNGEON_ROWS, V.dungeonOffset = 13, 0
function V.DungeonWords()
  local set, picked = M.DungeonPicked and M.DungeonPicked() or nil, {}
  for k, v in pairs(set or {}) do if type(k) == "string" and v == true then picked[#picked + 1] = k end end
  if #picked == 0 then return "Dungeon: All" end
  if #picked == 1 then return "Dungeon: " .. V.NoteText(picked[1], 30) end
  return "Dungeons: " .. #picked .. " picked"
end
local function dungeonPaint()
  if not V.dungeonMenu then return end
  local choices = M.DungeonChoices and M.DungeonChoices() or {}
  local per = V.DUNGEON_ROWS - 1
  V.dungeonOffset = math.max(0, math.min(V.dungeonOffset, math.max(0, #choices - per)))
  local first = V.dungeonRows[1]
  first.dungeon = nil
  first:SetText(colour("All dungeons", (M.DungeonPicked and M.DungeonPicked()) and "ffffff" or GOLD))
  for i = 2, V.DUNGEON_ROWS do
    local b, c = V.dungeonRows[i], choices[V.dungeonOffset + i - 1]
    b.dungeon = c and c.name or nil
    if c then b:SetText(colour((c.on and "> " or "") .. textSafe(c.name) .. " (" .. c.n .. ")", c.on and GOLD or "ffffff")) end
    shown(b, c ~= nil)
  end
  shown(V.dungeonPrev, V.dungeonOffset > 0); shown(V.dungeonNext, V.dungeonOffset + per < #choices)
  if #choices == 0 then first:SetText(colour("All dungeons (the game's list names none yet)", GREY)) end
end
V.DungeonPaint = dungeonPaint
local CLASS_ICONS = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local function setIcon(tex, class)
  local tc = class and rawget(_G, "CLASS_ICON_TCOORDS") and CLASS_ICON_TCOORDS[class]
  if type(tc) == "table" and tex.SetTexCoord then tex:SetTexCoord(tc[1], tc[2], tc[3], tc[4]); tex:Show() else tex:Hide() end
end
local function scrollBy(n)
  V.offset = math.max(0, math.min(math.max(0, (V.visibleCount or 0) - V.ROWS), V.offset + n))
  V.Paint()
end
V.ScrollBy = scrollBy
local function makeRow(f, i)
  local y = -V.TOP - (i - 1) * V.ROW_H
  local r = CreateFrame("Button", nil, f)
  r:SetSize(668, V.ROW_H - 2); r:SetPoint("TOPLEFT", f, "TOPLEFT", 16, y)
  local bg = r:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(r)
  bg:SetColorTexture(1, 1, 1, i % 2 == 0 and V.THEME.rowA or V.THEME.rowB)
  local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(r); hl:SetColorTexture(unpack(V.THEME.hover))
  r.rankText = label(r, "", 4, -7, 30, false, "GameFontHighlight")
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 36, -4)
  if r.icon.SetTexture then r.icon:SetTexture(CLASS_ICONS) end

  local C = V.COLS
  r.nameText = label(r, "", C.name.x, -6, C.name.w, false, "GameFontHighlightLarge")
  r.nameText:SetHeight(18); r.nameText:SetWordWrap(false)
  r.specText = label(r, "", C.spec.x, -8, C.spec.w, false, "GameFontHighlight")
  r.specText:SetHeight(16); r.specText:SetWordWrap(false)
  r.scoreText = label(r, "", C.score.x, -6, C.score.w, false, "GameFontNormalLarge")
  r.scoreText:SetHeight(18); r.scoreText:SetWordWrap(false)
  r.ilvlText = label(r, "", C.ilvl.x, -8, C.ilvl.w, false, "GameFontHighlight")
  r.enchText = label(r, "", C.ench.x, -8, C.ench.w, false, "GameFontHighlight")
  r.enchText:SetHeight(16); r.enchText:SetWordWrap(false)
  r.starsText = label(r, "", C.stars.x, -8, C.stars.w, false, "GameFontHighlight")
  r.starsText:SetHeight(16); r.starsText:SetWordWrap(false)

  r.waitText = label(r, "", C.score.x, -8, 150, false, "GameFontHighlightSmall")
  r.waitText:SetHeight(12); r.waitText:SetWordWrap(false)

  r.noteText = label(r, "", 62, -22, 320, false, "GameFontHighlightSmall")
  r.noteText:SetHeight(12); r.noteText:SetWordWrap(false)
  r.knownText = label(r, "", C.score.x, -22, 208, false, "GameFontHighlightSmall")
  r.knownText:SetHeight(12); r.knownText:SetWordWrap(false)
  r.summary = r.nameText

  r.invite = button(r, "Invite", 600, -3, 64, function()
    if not r.data then return end
    if r.data.group then V.Whisper(r.data.name) else M.InviteAsk(r.data.name) end
  end)

  r.armory = button(r, "Armory", 530, -3, 64, function() if r.data and HPI.ArmoryShow then HPI.ArmoryShow(r.data.name) end end)
  r.armory:Hide()
  r:SetScript("OnEnter", tip); r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

  pcall(r.RegisterForClicks, r, "LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(self, btn)
    if btn == "RightButton" then V.MenuOpen(self, self.data); return end
    V.MenuClose()
    if self.data then V.OpenGear(self.data) end
  end)
  if r.EnableMouseWheel then r:EnableMouseWheel(true) end
  r:SetScript("OnMouseWheel", function(_, d) scrollBy(d > 0 and -3 or 3) end)
  return r
end
local function buildFilters(f)
  local p = CreateFrame("Frame", nil, f, "BackdropTemplate")
  V.filters = p
  p:SetSize(668, 250); p:SetPoint("TOPLEFT", f, "TOPLEFT", 16, V.PANEL_Y)
  pcall(p.SetFrameLevel, p, levelOf(f) + 8)
  glass(p, V.THEME.panel)
  label(p, "Show only", 12, -10, 200, true)
  label(p, "Roles:", 12, -36, 60)
  check(p, "Auto (what your group lacks)", "autoRoles", 62, -31)
  for i, role in ipairs({ "tank", "healer", "dps" }) do
    check(p, role, role, 300 + (i - 1) * 90, -31, "roles", function(s) s.autoRoles = false end)
  end
  label(p, "Classes:", 12, -66, 60)
  for i, class in ipairs({ "WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID" }) do
    local col, line = (i - 1) % 5, math.floor((i - 1) / 5)
    check(p, class:sub(1,1)..class:sub(2):lower(), class, 62 + col * 118, -61 - line * 26, "classes")
  end
  edit(p, "Min ChaseScore", "minScore", 12, -118, 100000)
  edit(p, "Min item level", "minIlvl", 142, -118, 1000)
  edit(p, "Min level", "minLevel", 272, -118, 100)
  edit(p, "Auto refresh (s, 0 = off)", "autoRefresh", 402, -118, 600, false, 80)
  check(p, "Armory links (off by default)", "armory", 12, -168, nil, function(s)
    if HPI.ArmorySet then HPI.ArmorySet(s.armory == true) end
    s.armory = nil
  end)
  V.armoryCheck = V.checks[#V.checks]
  V.hiddenLine = label(p, "", 12, -200, 640, false, "GameFontHighlight")
  V.hiddenLine:SetHeight(36)
  p:Hide()
end
local function buildScreening(f)
  local p = CreateFrame("Frame", nil, f, "BackdropTemplate")
  V.screening = p
  p:SetSize(668, 300); p:SetPoint("TOPLEFT", f, "TOPLEFT", 16, V.PANEL_Y)
  pcall(p.SetFrameLevel, p, levelOf(f) + 8)
  glass(p, V.THEME.panel)




  label(p, "Your group and invites: each player is read, then kept or removed by your filters", 12, -10, 640, true)
  V.screenSummary = label(p, "", 12, -32, 640, false, "GameFontHighlight")
  V.screenSummary:SetHeight(32)
  V.screenHeads = {
    label(p, colour("Player", GREY), 38, -74, 150, false, "GameFontHighlightSmall"),
    label(p, colour("Spec", GREY), 192, -74, 110, false, "GameFontHighlightSmall"),
    label(p, colour("ChaseScore", GREY), 306, -74, 70, false, "GameFontHighlightSmall"),
    label(p, colour("ilvl", GREY), 372, -74, 30, false, "GameFontHighlightSmall"),
    label(p, colour("Enchants", GREY), 408, -74, 60, false, "GameFontHighlightSmall"),
  }
  V.screenCount = label(p, "", 470, -70, 100)
  button(p, "<", 580, -66, 36, function() V.screenOffset = math.max(0, V.screenOffset - V.SCREENS); V.Paint() end)
  button(p, ">", 620, -66, 36, function() V.screenOffset = V.screenOffset + V.SCREENS; V.Paint() end)
  for i = 1, V.SCREENS do
    local r = CreateFrame("Button", nil, p)
    r:SetSize(644, V.SCREEN_H - 2); r:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -92 - (i - 1) * V.SCREEN_H)
    local bg = r:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(r)
    bg:SetColorTexture(1, 1, 1, i % 2 == 0 and V.THEME.rowA or V.THEME.rowB)
    local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(r); hl:SetColorTexture(unpack(V.THEME.hover))
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(18, 18); r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 2, -1)
    if r.icon.SetTexture then r.icon:SetTexture(CLASS_ICONS) end
    r.nameText = label(r, "", 26, -3, 150, false, "GameFontHighlight")
    r.nameText:SetHeight(14); r.nameText:SetWordWrap(false)
    r.specText = label(r, "", 180, -4, 110, false, "GameFontHighlightSmall")
    r.specText:SetHeight(12); r.specText:SetWordWrap(false)
    r.scoreText = label(r, "", 294, -3, 62, false, "GameFontNormal")
    r.scoreText:SetHeight(14); r.scoreText:SetWordWrap(false)
    r.ilvlText = label(r, "", 360, -4, 32, false, "GameFontHighlightSmall")
    r.enchText = label(r, "", 396, -4, 100, false, "GameFontHighlightSmall")
    r.enchText:SetHeight(12); r.enchText:SetWordWrap(false)
    r.stateText = label(r, "", 26, -19, 466, false, "GameFontHighlightSmall")
    r.stateText:SetHeight(12); r.stateText:SetWordWrap(false)
    r.text = r.stateText
    r.keep = button(r, "Keep", 502, -5, 66, function() if r.data then M.Keep(r.data.name) end end)
    r.kick = button(r, "Kick", 572, -5, 66, function() if r.data then V.Kick(r.data) end end)
    r:SetScript("OnEnter", function(self)
      if not GameTooltip or not self.row then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:ClearLines()
      for _, l in ipairs(V.TipLines(self.row)) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], true) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    pcall(r.RegisterForClicks, r, "LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self, btn)
      if btn == "RightButton" then V.MenuOpen(self, self.row); return end
      V.MenuClose()
      if self.row then V.OpenGear(self.row) end
    end)
    V.screens[i] = r
  end
  local base = -92 - V.SCREENS * V.SCREEN_H - 4
  check(p, "Screen ALL group members (off: only players you invite here can be removed)", "screenAll", 12, base)
  check(p, "Auto remove failures (10 s)", "autoKick", 12, base - 24)
  edit(p, "Removal whisper (%s = failed rules)", "reasonText", 12, base - 50, 0, true)

  p:SetHeight(-base + 50 + 46)
  p:Hide()
end
local function build()
  if V.frame then return V.frame end
  local f = CreateFrame("Frame", "ChaseScoreLFM", UIParent, "BackdropTemplate")
  V.frame = f
  f:SetSize(700, V.TOP + V.ROWS * V.ROW_H + 70); f:SetPoint("CENTER"); f:SetClampedToScreen(true); f:SetFrameStrata("DIALOG")
  glass(f)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  if f.EnableMouseWheel then f:EnableMouseWheel(true) end
  f:SetScript("OnMouseWheel", function(_, d) scrollBy(d > 0 and -3 or 3) end)
  if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1] = "ChaseScoreLFM" end
  V.title = label(f, colour("ChaseScore", GOLD) .. colour("  Looking for group", MOON), 16, -12, 420, false, "GameFontNormalLarge")
  V.closeButton = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  V.closeButton:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
  V.closeButton:SetScript("OnClick", function() M.Close() end)
  V.resultCount = label(f, "", 440, -15, 124, false, "GameFontHighlight")


  if HPI.WhisperPanel and HPI.WhisperPanel.ToggleButton then V.whisperButton = HPI.WhisperPanel.ToggleButton(f, 568, -10) end
  V.status = label(f, "", 16, -38, 376, false, "GameFontHighlight")
  V.status:SetHeight(28)

  V.refreshButton = button(f, "Refresh", 396, -38, 58, function() M.Refresh("click") end)
  V.filtersButton = button(f, "Filters", 456, -38, 84, function()
    V.showFilters = not V.showFilters; if V.showFilters then V.showScreening, V.showAds = false, false end; V.Paint()
  end)
  V.screeningButton = button(f, "Screening", 542, -38, 100, function()
    V.showScreening = not V.showScreening; if V.showScreening then V.showFilters, V.showAds = false, false end; V.Paint()
  end)

  V.adsButton = button(f, "Ads", 644, -38, 42, function()
    V.showAds = not V.showAds; if V.showAds then V.showFilters, V.showScreening = false, false end; V.Paint()
  end)
  V.activityButton = button(f, "Activity", 16, -38, 10, function() shown(V.activityMenu, not V.activityMenu:IsShown()); activityPaint() end)


  if not V.ACTIVITY_PICKER then V.activityButton:Hide() end
  V.roleLine = label(f, "", 16, -90, 668, false, "GameFontHighlightSmall")


  local box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  box:SetSize(210, 18); box:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -66)
  box:SetAutoFocus(false); box:SetMaxLetters(M.FIND_MAX or 40)
  box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  box.hint:SetPoint("LEFT", box, "LEFT", 2, 0)
  box.hint:SetText("Search descriptions (try: skulls)")
  box:SetScript("OnTextChanged", function(self)
    local t = self:GetText()
    t = type(t) == "string" and t or ""
    shown(self.hint, t == "")
    if M.SetFind(t) then V.offset = 0; V.Paint() end
  end)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:ClearLines()
    GameTooltip:AddLine("Search descriptions", 1, 1, 1)
    GameTooltip:AddLine("Type words: only listings with every word in their description, leader's name or activity " ..
      "stay. Groups looking for more that match are listed too, largest first.", 0.8, 0.8, 0.8, true)
    GameTooltip:AddLine("Empty: players looking for a group only, as before.", 0.6, 0.65, 0.8, true)
    GameTooltip:Show()
  end)
  box:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  V.findBox = box

  V.dungeonButton = button(f, "Dungeon: All", 238, -64, 240, function()
    shown(V.dungeonMenu, not V.dungeonMenu:IsShown()); dungeonPaint()
  end)
  V.dungeonButton:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:ClearLines()
    GameTooltip:AddLine("Filter by dungeon", 1, 1, 1)
    GameTooltip:AddLine("Click, then tick the dungeons you want: only players who list one of them stay (any mix). " ..
      "With a search typed, the matching groups are cut the same way.", 0.8, 0.8, 0.8, true)
    GameTooltip:AddLine("A player whose dungeons the game does not give stays. Your pick is kept across reloads.", 0.6, 0.65, 0.8, true)
    GameTooltip:Show()
  end)
  V.dungeonButton:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  local dmenu = CreateFrame("Frame", nil, f, "BackdropTemplate")
  V.dungeonMenu = dmenu
  dmenu:SetSize(320, 12 + V.DUNGEON_ROWS * 22 + 26); dmenu:SetPoint("TOPLEFT", f, "TOPLEFT", 238, -87)
  pcall(dmenu.SetFrameLevel, dmenu, levelOf(f) + 12)
  if dmenu.SetBackdrop then dmenu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" }); dmenu:SetBackdropColor(0.05, 0.065, 0.12, 1) end
  if dmenu.EnableMouse then dmenu:EnableMouse(true) end
  V.dungeonRows = {}
  for i = 1, V.DUNGEON_ROWS do
    local b
    b = button(dmenu, "", 6, -6 - (i - 1) * 22, 308, function()
      if i == 1 then M.DungeonClear() elseif b.dungeon then M.DungeonToggle(b.dungeon) end
      V.offset = 0; V.Paint()
    end)
    V.dungeonRows[i] = b
  end
  V.dungeonPrev = button(dmenu, "Earlier", 6, -8 - V.DUNGEON_ROWS * 22, 100, function()
    V.dungeonOffset = math.max(0, V.dungeonOffset - (V.DUNGEON_ROWS - 1)); dungeonPaint()
  end)
  V.dungeonNext = button(dmenu, "More", 110, -8 - V.DUNGEON_ROWS * 22, 100, function()
    V.dungeonOffset = V.dungeonOffset + (V.DUNGEON_ROWS - 1); dungeonPaint()
  end)
  button(dmenu, "Close", 214, -8 - V.DUNGEON_ROWS * 22, 100, function() dmenu:Hide() end)
  dmenu:Hide()



  V.classButtons = {}
  for i, c in ipairs(M.CLASS_ORDER) do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(20, 20); b:SetPoint("TOPLEFT", f, "TOPLEFT", 486 + (i - 1) * 22, -66)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(b)
    if b.icon.SetTexture then b.icon:SetTexture(CLASS_ICONS) end
    setIcon(b.icon, c)
    b.class = c
    b:SetScript("OnClick", function(self)
      local st = M.Settings()
      st.classes[self.class] = (not st.classes[self.class]) and true or nil
      M.Dirty(); V.offset = 0; V.Paint()
    end)
    b:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:ClearLines()
      GameTooltip:AddLine(M.ClassWord(self.class), 1, 1, 1)
      GameTooltip:AddLine("Click: show only the classes you click (any mix). None clicked: every class.", 0.8, 0.8, 0.8, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    V.classButtons[c] = b
  end
  V.roleLine:SetHeight(14); V.roleLine:SetWordWrap(false)


  local h = {}
  local function head(key, text, col, sortKey, tipWords)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(col.w, 14); b:SetPoint("TOPLEFT", f, "TOPLEFT", col.x + 16, -104)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.label:SetPoint("LEFT", b, "LEFT", 0, 0); b.label:SetJustifyH("LEFT")
    b.word, b.sortKey = text, sortKey
    b.label:SetText(colour(text, GREY))
    if sortKey then
      b:SetScript("OnClick", function() if M.SortSet(sortKey) then V.offset = 0; V.Paint() end end)
      b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:ClearLines()
        GameTooltip:AddLine("Sort by " .. tipWords, 1, 1, 1)
        GameTooltip:AddLine("Click again to turn it round. Players with nothing known here stay at the end.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    h[key] = b
    return b
  end
  local C = V.COLS
  head("rank", "#", { x = 4, w = 30 })
  head("name", "Player", C.name, "name", "name, A to Z")
  head("spec", "Spec", C.spec, "spec", "spec, A to Z")
  head("score", "Score", C.score, "score", "ChaseScore, highest first")
  head("ilvl", "ilvl", C.ilvl, "ilvl", "item level, highest first")
  head("ench", "Ench", C.ench, "ench", "enchanted slots, most first")
  head("stars", "Stars", C.stars, "stars", "your star rating of them, best first")
  V.heads = h
  V.sortArrow = f:CreateTexture(nil, "OVERLAY")
  V.sortArrow:SetSize(9, 9)
  if V.sortArrow.SetTexture then V.sortArrow:SetTexture("Interface\\Buttons\\UI-SortArrow") end
  for i = 1, V.ROWS do V.rows[i] = makeRow(f, i) end
  V.empty = label(f, "", 30, -152, 640, false, "GameFontHighlightLarge")
  V.empty:SetHeight(96)
  V.showAllButton = button(f, "Show everyone", 290, -258, 120, function() M.ShowEveryone(); V.offset = 0; V.Paint() end)
  V.showAllButton:Hide()
  V.pageText = label(f, "", 16, -(V.TOP + V.ROWS * V.ROW_H + 12), 560, false, "GameFontHighlightSmall")


  V.hiddenMain = label(f, "", 16, -(V.TOP + V.ROWS * V.ROW_H + 30), 668, false, "GameFontHighlightSmall")
  V.hiddenMain:SetHeight(26)
  V.prevButton = button(f, "<", 600, -(V.TOP + V.ROWS * V.ROW_H + 8), 40, function() scrollBy(-V.ROWS) end)
  V.nextButton = button(f, ">", 644, -(V.TOP + V.ROWS * V.ROW_H + 8), 40, function() scrollBy(V.ROWS) end)
  buildFilters(f)
  buildScreening(f)



  local ap = CreateFrame("Frame", nil, f, "BackdropTemplate")
  V.adsPanel = ap

  local ROW, COUNT = 26, M.ADS_MAX or 3
  local LOW = COUNT * ROW - 84
  V.adsHeight = 330 + LOW
  ap:SetSize(668, V.adsHeight); ap:SetPoint("TOPLEFT", f, "TOPLEFT", 16, V.PANEL_Y)
  pcall(ap.SetFrameLevel, ap, levelOf(f) + 8)
  glass(ap, V.THEME.panel)
  label(ap, "Your ads: one whisper per click, only from your click", 12, -10, 640, true)
  label(ap, colour("Use", GREY), 12, -32, 30, false, "GameFontHighlightSmall")
  label(ap, colour("Name", GREY), 46, -32, 100, false, "GameFontHighlightSmall")
  label(ap, colour("Text (one whisper, up to 240 characters)", GREY), 172, -32, 400, false, "GameFontHighlightSmall")
  V.adSlots = {}
  for i = 1, COUNT do
    local y = -46 - (i - 1) * ROW
    local slot = {}
    slot.use = CreateFrame("CheckButton", nil, ap, "UICheckButtonTemplate")
    slot.use:SetSize(24, 24); slot.use:SetPoint("TOPLEFT", ap, "TOPLEFT", 10, y)
    slot.use:SetScript("OnClick", function() M.AdPick(i); V.Paint() end)
    local function box(x, w, max)
      local b = CreateFrame("EditBox", nil, ap, "InputBoxTemplate")
      b:SetPoint("TOPLEFT", ap, "TOPLEFT", x, y - 1); b:SetSize(w, 22)
      b:SetAutoFocus(false); b:SetMaxLetters(max)
      return b
    end
    slot.name = box(50, 110, 24)
    slot.text = box(176, 476, M.AD_CHARS or 240)
    local function save(self)
      M.AdSet(i, slot.name:GetText() or "", slot.text:GetText() or "")
      self:ClearFocus()
    end
    for _, b in ipairs({ slot.name, slot.text }) do
      b:SetScript("OnEnterPressed", save)
      b:SetScript("OnEditFocusLost", function(self)
        if V.savingAd then return end
        V.savingAd = true; M.AdSet(i, slot.name:GetText() or "", slot.text:GetText() or ""); V.savingAd = false
      end)
      b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    end
    V.adSlots[i] = slot
  end
  V.adLine = label(ap, "", 12, -134 - LOW, 644, false, "GameFontHighlight")
  V.adLine:SetHeight(28)
  V.adNext = button(ap, "Send to next ticked (0)", 12, -166 - LOW, 200, function()
    local ok, why = M.AdNext()
    if not ok and why ~= "ask" and type(why) == "string" then V.Say(why) end
  end)
  label(ap, colour("Copy (Ctrl+C) for the game's listing or a channel:", GREY), 222, -171 - LOW, 300, false, "GameFontHighlightSmall")
  V.adCopy = CreateFrame("EditBox", nil, ap, "InputBoxTemplate")
  V.adCopy:SetPoint("TOPLEFT", ap, "TOPLEFT", 16, -192 - LOW); V.adCopy:SetSize(636, 22)
  V.adCopy:SetAutoFocus(false)
  V.adCopy:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  V.adCopy:SetScript("OnEditFocusGained", function(self) if self.HighlightText then self:HighlightText() end end)
  V.adOwn = label(ap, "", 12, -222 - LOW, 644, false, "GameFontHighlightSmall")
  V.adOwn:SetHeight(26)
  label(ap, "Last sent", 12, -252 - LOW, 200, true)
  V.adLog = label(ap, "", 12, -268 - LOW, 644, false, "GameFontHighlightSmall")
  V.adLog:SetHeight(56)
  ap:Hide()


  local menu = CreateFrame("Frame", nil, f, "BackdropTemplate")
  V.menu = menu
  pcall(menu.SetFrameLevel, menu, levelOf(f) + 30)
  glass(menu, V.THEME.panel)
  menu.title = label(menu, "", 8, -6, 150, false, "GameFontNormalSmall")
  menu.items, menu.order = {}, { "whisper", "invite", "ad", "tick", "card", "armory", "ask", "close" }
  local words = { whisper = "Whisper", invite = "Invite", card = "Open card", armory = "Armoury link",
    ask = "Ask who knows them", close = "Close", ad = "Send ad", tick = "Tick for ad" }
  local act = {
    whisper = function(d) V.Whisper(d.name) end,
    invite = function(d) M.InviteAsk(d.name) end,
    card = function(d) V.OpenGear(d) end,
    armory = function(d) if HPI.ArmoryShow then HPI.ArmoryShow(d.name) end end,
    ask = function(d) V.AskAbout(d) end,
    close = function() end,

    ad = function(d)
      local ok, why = M.AdSend(d.name)
      if ok then V.Say("Ad sent to " .. tostring(d.shown or d.name) .. ".")
      elseif why ~= "ask" and type(why) == "string" then V.Say(why) end
    end,
    tick = function(d) M.AdTick(d.name) end,
  }
  for _, key in ipairs(menu.order) do
    local b
    b = button(menu, words[key], 4, 0, 162, function()
      local d = menu.data
      V.MenuClose()
      if type(d) == "table" then act[key](d) end
    end)
    menu.items[key] = b
  end
  menu:SetSize(170, 30); menu:Hide()

  local warn = CreateFrame("Frame", nil, f, "BackdropTemplate")
  V.warn = warn
  warn:SetSize(668, 46); warn:SetPoint("TOPLEFT", f, "TOPLEFT", 16, V.PANEL_Y)
  pcall(warn.SetFrameLevel, warn, levelOf(f) + 20)
  glass(warn, V.THEME.panel)
  warn.text = label(warn, "", 10, -6, 430, false, "GameFontHighlight")
  warn.text:SetHeight(34)

  warn.yes = button(warn, "Invite anyway", 448, -12, 110, function()
    if M.inviteAsk then M.InviteConfirm() elseif M.adAsk then M.AdConfirm() end
  end)
  warn.no = button(warn, "Cancel", 562, -12, 96, function()
    if M.inviteAsk then M.InviteCancel() elseif M.adAsk then M.AdCancel() end
  end)
  warn:Hide()
  V.activityMenu = CreateFrame("Frame",nil,f,"BackdropTemplate")
  local menu = V.activityMenu
  menu:SetSize(460,202); menu:SetPoint("TOPLEFT",f,"TOPLEFT",16,-61); pcall(menu.SetFrameLevel, menu, levelOf(f) + 10)
  menu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"}); menu:SetBackdropColor(0.05,0.065,0.12,1)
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
    events:UnregisterEvent("CHAT_MSG_WHISPER")
    events:UnregisterEvent("CHAT_MSG_WHISPER_INFORM")
    menu:Hide()
    if V.dungeonMenu then V.dungeonMenu:Hide() end
    if M.open then M.Close() end
  end)
  return f
end
local function hiddenWords(why, groups)
  local parts = {}
  if (why and why.role or 0) > 0 then parts[#parts + 1] = why.role .. " not in the roles you picked" end
  if (why and why.filter or 0) > 0 then parts[#parts + 1] = why.filter .. " below your filters" end
  if (groups or 0) > 0 then parts[#parts + 1] = groups .. (groups == 1 and " group" or " groups") .. " looking for more (never shown)" end
  if #parts == 0 then return "Nothing hidden." end
  return "Hidden: " .. table.concat(parts, "; ") .. "."
end
V.HiddenWords = hiddenWords


function V.NobodyText(why, roles)
  local n = #M.results
  local parts = {}
  local need = {}
  for _, k in ipairs({ "tank", "healer", "dps" }) do if roles and roles.need and roles.need[k] then need[#need + 1] = k end end
  if (why and why.role or 0) > 0 then
    parts[#parts + 1] = why.role .. " not in the roles you picked" .. (#need > 0 and (" (" .. table.concat(need, ", ") .. ")") or "")
  end
  if (why and why.filter or 0) > 0 then parts[#parts + 1] = why.filter .. " outside your other filters" end
  local on = M.ActiveFilters and M.ActiveFilters(roles) or {}
  return "Nobody here matches what you picked. All " .. n .. (n == 1 and " player is" or " players are") .. " hidden" ..
    (#parts > 0 and (": " .. table.concat(parts, "; ")) or "") .. "." ..
    (#on > 0 and (" Filters on: " .. table.concat(on, "; ") .. ".") or "")
end
function V.Paint()
  local f = V.frame
  if not f or not M.open then return end
  V.paints = V.paints + 1
  local s = M.Settings()
  local status = M.status
  if V.note and V.noteAt and HPI.Now() - V.noteAt < 20 then status = V.note end
  V.status:SetText(textSafe(status))
  for key,b in pairs(V.edits) do
    if not b:HasFocus() then
      local v = s[key]
      if key == "autoRefresh" and v == nil then v = M.AutoRefreshEvery() end
      b:SetText(tostring(v or ""))
    end
  end
  for _,c in ipairs(V.checks) do
    if c.key == "armory" then c.frame:SetChecked(HPI.ArmoryOn ~= nil and HPI.ArmoryOn())
    else c.frame:SetChecked(c.group and s[c.group][c.key] == true or not c.group and s[c.key] == true) end
  end
  local rows, hidden, roles, why = M.VisibleRows()
  V.visibleCount = #rows
  V.roleLine:SetText(colour(roles and roles.line or "", roles and roles.mode == "need" and "70d070" or GREY))
  V.offset = math.min(V.offset, math.max(0, #rows - V.ROWS))

  if type(why) == "table" and why.findText then
    local gn, pn = why.findGroups or 0, why.findPlayers or 0
    V.resultCount:SetText(gn .. (gn == 1 and " group, " or " groups, ") .. pn .. (pn == 1 and " player" or " players"))
  else V.resultCount:SetText(#rows .. (#rows == 1 and " player" or " players")) end
  if V.findBox then shown(V.findBox, not M.FindOn or M.FindOn()) end
  if V.dungeonButton then
    local dOn = not M.DungeonFilterOn or M.DungeonFilterOn()
    shown(V.dungeonButton, dOn)
    if not dOn then V.dungeonMenu:Hide() end
    V.dungeonButton:SetText(V.DungeonWords())
    if V.dungeonMenu:IsShown() then dungeonPaint() end
  end
  V.hiddenLine:SetText(hiddenWords(why, M.groupsHidden))
  local armory = HPI.ArmoryOn ~= nil and HPI.ArmoryOn()

  local adsOn = not M.AdsOn or M.AdsOn()
  if not adsOn then V.showAds = false end
  local cover = V.showFilters or V.showScreening or V.showAds
  shown(V.filters, V.showFilters); shown(V.screening, V.showScreening)
  if V.adsPanel then
    shown(V.adsPanel, V.showAds == true); shown(V.adsButton, adsOn)
    V.adsButton:SetText(V.showAds and "Close" or "Ads")
    if V.showAds then V.PaintAds() end
  end
  V.filtersButton:SetText(V.showFilters and "Close filters" or "Filters")
  V.screeningButton:SetText(V.showScreening and "Close" or "Screening")

  if V.whisperButton then
    shown(V.whisperButton, HPI.WhisperPanel.IsOn ~= nil and M.WhispersOn and M.WhispersOn() or false)
    V.whisperButton:SetText(HPI.WhisperPanel.IsOn() and "Whispers" or "Whispers: off")
  end
  for i, r in ipairs(V.rows) do
    local data = rows[V.offset + i]
    r.data = data
    shown(r, data ~= nil and not cover)
    shown(r.armory, data ~= nil and armory and HPI.ArmoryURL ~= nil and HPI.ArmoryURL(data.name) ~= nil)
    if data then
      local hex = HPI.ClassHex and classOf(data) and HPI.ClassHex(classOf(data)) or "ffffff"
      r.rankText:SetText(data.asking and colour(">>", GOLD) or (data.rank and colour(data.rank, GREY) or colour("-", GREY)))
      setIcon(r.icon, classOf(data))
      r.nameText:SetText(colour(data.name, hex))
      local spec = specOf(data)
      local role = roleWord(data)
      local mark = data.info and data.info.src == "armory" and ("armory, " .. shortAge(data.info.t)) or nil
      local words = (spec or "") .. (spec and role and " - " or "") .. (role or "")
      if data.group then words, mark = V.GroupWords(data), nil end
      r.specText:SetText(colour(words, SOFT) .. (mark and colour((words ~= "" and "  " or "") .. mark, GREY) or ""))
      r.invite:SetText(data.group and "Whisper" or "Invite")

      local c = V.Cells(data)
      r.scoreText:SetText(c.score); r.ilvlText:SetText(c.ilvl); r.waitText:SetText(c.wait)
      r.enchText:SetText(c.enchShort); r.starsText:SetText(c.stars)
      r.noteText:SetText(c.note); r.knownText:SetText(V.Marks(data) .. c.known)
    end
  end
  V.hiddenMain:SetText(colour(M.HiddenLine and M.HiddenLine(why, M.groupsHidden) or "", "c8b070"))
  shown(V.hiddenMain, not cover)
  local empty = #rows == 0 and not cover
  shown(V.empty, empty)


  local nobody = empty and #M.results > 0

  local noFind = empty and type(why) == "table" and why.findText ~= nil
  if noFind then
    V.empty:SetText(colour('No listing has "' .. why.findText .. '" in its description, leader\'s name or activity. ' ..
      "Clear the search box to see everyone again.", GREY))
  elseif empty then V.empty:SetText(colour(nobody and V.NobodyText(why, roles) or M.WAITING, GREY)) end
  if V.showAllButton then shown(V.showAllButton, nobody and not noFind) end
  for _, c in ipairs(M.CLASS_ORDER or {}) do
    local b = V.classButtons and V.classButtons[c]
    if b then
      local any = next(s.classes or {}) ~= nil
      local on = s.classes and s.classes[c] == true
      if b.SetAlpha then b:SetAlpha((not any or on) and 1 or 0.3) end
      if b.SetChecked then b:SetChecked(on) end
    end
  end
  local pages = #rows > V.ROWS
  shown(V.prevButton, pages and not cover); shown(V.nextButton, pages and not cover)

  V.pageText:SetText(colour(#rows > 0 and not cover and ((V.offset + 1) .. "-" .. math.min(#rows, V.offset + V.ROWS) .. " of " .. #rows ..
    ". Hover a player for details, click for their card (gear, enchants, each slot).") or "", GREY))
  for _, hd in pairs(V.heads) do shown(hd, not cover) end

  local sk, sd = M.SortGet()
  V.sortKey, V.sortDesc = sk, sd
  for _, hd in pairs(V.heads) do
    if hd.label then hd.label:SetText(colour(hd.word, hd.sortKey == sk and GOLD or GREY)) end
  end
  local active
  for _, hd in pairs(V.heads) do if hd.sortKey == sk then active = hd end end
  if V.sortArrow then
    shown(V.sortArrow, active ~= nil and not cover)
    if active then
      V.sortArrow:ClearAllPoints()
      V.sortArrow:SetPoint("LEFT", active.label, "RIGHT", 2, 0)
      if V.sortArrow.SetTexCoord then
        if sd then V.sortArrow:SetTexCoord(0, 0.5625, 0, 1) else V.sortArrow:SetTexCoord(0, 0.5625, 1, 0) end
      end
    end
  end
  local ask, adAsk = M.inviteAsk, M.adAsk
  if V.warn then
    shown(V.warn, ask ~= nil or adAsk ~= nil)
    if ask then
      V.warn.text:SetText(textSafe(ask.text .. " Invite " .. ask.name .. " anyway?"))
      V.warn.yes:SetText("Invite anyway")
    elseif adAsk then
      V.warn.text:SetText(textSafe(adAsk.text .. " Send it to " .. adAsk.name .. " again?"))
      V.warn.yes:SetText("Send again")
    end
  end
  if V.menu and V.menu.shown ~= false and cover then V.MenuClose() end
  shown(V.roleLine, not cover)

  local screens = M.ScreenList()
  local line = M.ScreenSummary()
  V.screenSummary:SetText(textSafe(line))
  V.screeningButton:SetText(V.showScreening and "Close" or (#screens > 0 and ("Screening (" .. #screens .. ")") or "Screening"))
  V.screenOffset = math.min(V.screenOffset, math.max(0, #screens - 1))
  V.screenCount:SetText(#screens .. (#screens == 1 and " player" or " players"))
  for i, r in ipairs(V.screens) do
    local e = screens[V.screenOffset + i]; r.data = e; shown(r, e ~= nil)
    r.row = nil
    if e then
      local ok, row = pcall(M.ScreenRow, e)
      row = ok and type(row) == "table" and row or { name = e.name, entry = e, shown = e.name,
        stateText = V.ScreenText(e), tone = "wait" }
      r.row = row
      local c = V.Cells(row)
      local hex = HPI.ClassHex and classOf(row) and HPI.ClassHex(classOf(row)) or "ffffff"
      setIcon(r.icon, classOf(row))
      r.nameText:SetText(colour(row.shown or row.name, hex))
      local spec, role = specOf(row), roleWord(row)
      r.specText:SetText(colour((spec or "") .. (spec and role and " - " or "") .. (role or ""), SOFT))
      r.scoreText:SetText(c.score ~= "" and c.score or colour("not read", GREY))
      r.ilvlText:SetText(c.ilvl)
      r.enchText:SetText(c.ench)
      r.stateText:SetText(colour(row.stateText .. (row.reasonText and (" - " .. row.reasonText) or ""),
        V.TONE[row.tone] or GREY))
      shown(r.keep, not e.member and e.state ~= "kicked" and e.state ~= "left" and not e.keep)
      shown(r.kick, V.HasKick(e))
    end
  end
end
function V.Show()
  local f = build()
  for _, event in ipairs(SEARCH_EVENTS) do pcall(events.RegisterEvent, events, event) end
  pcall(events.RegisterEvent, events, "CHAT_MSG_WHISPER")
  pcall(events.RegisterEvent, events, "CHAT_MSG_WHISPER_INFORM")
  f:Show(); V.Paint(); attach()

  if HPI.WhisperPanel and HPI.WhisperPanel.Show then HPI.WhisperPanel.Show() end
end
pcall(events.RegisterEvent, events, "ADDON_ACTION_BLOCKED")
pcall(events.RegisterEvent, events, "ADDON_ACTION_FORBIDDEN")
events:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5, a6)
  if event == "ADDON_LOADED" or event == "PLAYER_LOGIN" then attach()



  elseif event == "CHAT_MSG_WHISPER" then
    if M.WhispersOn and M.WhispersOn() then if M.WhisperHeard then M.WhisperHeard(a2, a6) end
    elseif M.OnWhisper then M.OnWhisper(a2) end

  elseif event == "CHAT_MSG_WHISPER_INFORM" then if HPI.OnOwnWhisper then HPI.OnOwnWhisper(a2) end
  elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
    if a1 == "ChaseScore" and M.ProbeBlocked then M.ProbeBlocked() end
    if a1 == "ChaseScore" and M.RefreshBlocked then M.RefreshBlocked() end
  else M.Event(event) end
end)
attach()



if HPI.SlashAdd then HPI.SlashAdd("lfm", function(rest)
  local r = type(rest) == "string" and rest:lower() or ""
  if r:match("^%s*probe%s*$") then M.Probe(); return end
  if r:match("^%s*close%s*$") then M.Close(); return end
  local n = r:match("^%s*auto%s*(%d+)%s*$")
  if n then
    M.Settings().autoRefresh = math.max(0, math.min(600, tonumber(n)))
    if HPI.Print then HPI.Print("Looking for group: auto refresh " .. (M.AutoRefreshEvery() > 0 and ("every " .. M.AutoRefreshEvery() .. " s") or "off") .. ".") end
    if V.frame then V.Paint() end
    return
  end
  M.Open()
end, "/cs lfm [auto <seconds> | close] - Looking for group: players sorted by ChaseScore; auto refresh (0 = off)") end
