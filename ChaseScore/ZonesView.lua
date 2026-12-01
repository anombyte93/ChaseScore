 
 
 
 
 
 
 
 
 
 
local ADDON, HPI = ...

if not HPI.IsForever() then return end
local B = HPI.BOARD
if not (B and HPI.WindowAddTab and HPI.UIChip and HPI.Zones and HPI.LayerAsk) then return end
local Z, LA = HPI.Zones, HPI.LayerAsk

local ZV = { ROWS = 20, ROW_H = 17, LIST_TOP = 132, ROW_X = 8, ROW_W = 752, SUGGEST = 8, LAYER_MENU = 10,
  CACHE = 5, STRIP = 4, WHEEL = 3, LAYER_CHARS = 14 }
ZV.COLS = {
  { key = "name", x = 4, w = 128, justify = "LEFT", head = "Name" },
  { key = "lvl", x = 134, w = 88, justify = "LEFT", head = "Level, class" },
  { key = "score", x = 224, w = 50, justify = "RIGHT", head = HPI.BRAND },
  { key = "profs", x = 282, w = 98, justify = "LEFT", head = "Professions" },
  { key = "online", x = 382, w = 116, justify = "LEFT", head = "Online" },
  { key = "seen", x = 500, w = 62, justify = "LEFT", head = "Seen here" },
   
  { key = "layer", x = 564, w = 88, justify = "LEFT", head = "Layer" },
}
ZV.ACTION_X, ZV.ACTION_W = 654, 94
HPI.ZONESVIEW = ZV

local S = { zone = nil, layer = nil, offset = 0, text = "", rows = {}, meta = nil, at = nil, sumAt = nil, sum = nil,
  scores = nil, scoresAt = nil, opened = false, note = nil }
HPI.ZonesViewState = S
local page

local function hover(f, title, lines, onClick, opts)
  if not HPI.Hoverable then return f end
  opts = opts or {}
  if opts.brighten == nil and type(rawget(f, "label")) == "table" then opts.brighten = f.label end
  return HPI.Hoverable(f, title, lines, onClick, opts)
end
local function num(v) return type(v) == "number" and v == v end
local function hex(t, h) return "|cff" .. h .. tostring(t) .. "|r" end
local function levelOf(f)
  local ok, lv = pcall(f.GetFrameLevel, f)
  return (ok and num(lv)) and lv or 1
end
local GREY, WHITE, GREEN, GOLD = B.HEX.GREY, B.HEX.WHITE, B.HEX.GREEN, B.HEX.GOLD
local function zoneNow()
  local z = HPI.Plain(HPI.Safe(GetRealZoneText), "string")
  return z ~= "" and z or nil
end
local function ownSet()
  local set = {}
  for _, k in ipairs(HPI.OwnKeys and HPI.OwnKeys() or {}) do set[string.lower(k)] = true end
  return set
end
local function ownOpts()
  local key = HPI.OwnKey and HPI.OwnKey()
  return key and { key = key, keys = HPI.OwnKeys and HPI.OwnKeys() or nil } or nil
end

 
local function myLayer()
  if not HPI.LayerNow then return nil end
  local n, cur = HPI.LayerNow()
  if n ~= nil and type(cur) == "table" and cur.zone == S.zone then return Z.LayerKey(n) end
  return nil
end
 
local function pickedLayer()
  if S.layer == "mine" then return myLayer() end
  return Z.LayerKey(S.layer)
end
local function lt(v) return HPI.FitText(Z.LayerText(v), ZV.LAYER_CHARS) end
 
local function mineLabel()
  local n = myLayer()
  if n ~= nil then return "Your layer now (" .. lt(n) .. ")" end
  local _, cur = HPI.LayerNow and HPI.LayerNow()
  local li = HPI.db and type(HPI.db.layerInfo) == "table" and HPI.db.layerInfo.cur or nil
  if type(li) == "table" and li.zone == S.zone and zoneNow() == S.zone then return "Your layer now (not read yet)" end
  return "Your layer now (not here)"
end
 
local function chipLabel()
  if S.layer == "mine" then
    local n = myLayer()
    return "Yours: " .. (n ~= nil and lt(n) or "not read")
  end
  local n = Z.LayerKey(S.layer)
  return n ~= nil and ("Layer " .. lt(n)) or "All layers"
end
local function layerLabel()
  if S.layer == "mine" then return mineLabel() end
  local n = Z.LayerKey(S.layer)
  return n ~= nil and ("Layer " .. lt(n)) or "All layers"
end

 
local function summary(force)
  local now = HPI.Clock()
  if force or not S.sum or now - (S.sumAt or -100) > ZV.CACHE then S.sum, S.sumAt = Z.ZoneSummary(HPI.db), now end
  return S.sum
end
local function scores()
  local now = HPI.Clock()
  if not S.scores or now - (S.scoresAt or -100) > ZV.CACHE * 2 then S.scores, S.scoresAt = Z.Scores(HPI.db, ownOpts()), now end
  return S.scores
end
function HPI.ZonesData()
  local rows, meta = Z.Rows(HPI.db, S.zone, { now = HPI.Now(), layer = pickedLayer(), onlineMin = Z.OnlineMin(HPI.db),
    scores = scores(), own = ownSet() })
  S.rows, S.meta = rows, meta
  return rows, meta
end

function HPI.ZonesPick(zone)
  if type(zone) ~= "string" or zone == "" then return false end
  if zone ~= S.zone then S.layer, S.offset = nil, 0 end
  S.zone = zone
  S.text = ""
  if page then
    page.search:SetText("")
    page.search:ClearFocus()
    page.suggest:Hide()
  end
  HPI.ZonesRefresh(true)
  return true
end
function HPI.ZonesLayer(v)
  if v ~= nil and v ~= "mine" and not Z.LayerKey(v) then v = nil end
  S.layer, S.offset = v, 0
  if page then page.menu:Hide() end
  HPI.ZonesRefresh(true)
  return layerLabel()
end

 
local function lvlText(r)
  local c = r.class and HPI.ClassText and HPI.ClassText(r.class) or nil
  if num(r.level) then return r.level .. (c and (" " .. c) or "") end
  return c or "?"
end
local function scoreText(r)
  if num(r.score) then return (r.about and "~" or "") .. r.score end
  if num(r.ilvl) then return hex("ilvl " .. math.floor(r.ilvl + 0.5), GREY) end
  return hex("?", GREY)
end
local function onlineText(r, now)
  local o = r.online
  local t = Z.OnlineText(o, now)
  if o and o.state == "online" then return hex(t, GREEN) end
  if o and o.state == "recent" then return hex(t, WHITE) end
  return hex(t, GREY)
end
local function seenText(r, now)
  if r.reported then return hex("now (listed)", GREY) end
  if not num(r.t) then return hex("?", GREY) end
  return HPI.AgoWords(now - r.t)
end
local function layerText(r)
  local key = Z.RowLayer(r)
  if key == nil then return hex("?", GREY) end
  local mine = myLayer()
  local t = lt(key)
  if mine ~= nil and key == mine then return hex(t .. " *", GOLD) end
  return t
end

local function rowLines(r, now)
  local out = {}
  local bits = { lvlText(r) }
  if num(r.score) then bits[#bits + 1] = HPI.BRAND .. " " .. (r.about and "about " or "") .. r.score end
  if num(r.ilvl) then bits[#bits + 1] = "item level " .. math.floor(r.ilvl + 0.5) end
  out[#out + 1] = table.concat(bits, ", ")
  if r.reported then
    out[#out + 1] = "In " .. S.zone .. " now, from " .. ((r.online and r.online.src == "who" and "your /who") or
      (r.online and r.online.src == "guild" and "your guild list") or (r.online and r.online.src == "friend" and
      "your friends list") or "their " .. HPI.BRAND .. " answer") .. ". Layer not known."
  elseif num(r.t) then
    local where = S.zone .. (r.sub and r.sub ~= S.zone and (", " .. r.sub) or "")
    if r.by then
      out[#out + 1] = "Last seen at " .. where .. " " .. HPI.AgoWords(now - r.t) .. " by " ..
        (HPI.SenderName and HPI.SenderName(r.by) or tostring(r.by)) .. " (their client names layers its own way, so the layer shows ?)"
    else
      out[#out + 1] = "You last saw them at " .. where .. " " .. HPI.AgoWords(now - r.t) ..
        (r.layer ~= nil and (", layer " .. Z.LayerText(r.layer)) or ", layer not read")
    end
  end
  local o = r.online or {}
  if o.state == "online" then
    out[#out + 1] = "Online: measured (" .. Z.OnlineText(o, now) .. ")" .. (o.zone and (", in " .. o.zone) or "")
  elseif o.state == "offline" then
    out[#out + 1] = "Offline: measured (" .. (o.src == "guild" and "your guild list" or "your friends list") .. ")"
  elseif o.state == "recent" then
    out[#out + 1] = "Online: a guess, you saw them " .. HPI.AgoWords(now - o.t) .. " (within " .. Z.OnlineMin(HPI.db) .. " min)"
  else
    out[#out + 1] = "Online: not known (not seen in the last " .. Z.OnlineMin(HPI.db) .. " min; not in your lists)"
  end
  for _, l in ipairs(Z.ProfLines(r.profs, now)) do out[#out + 1] = l end
  local u = r.user
  if type(u) == "table" then
    if num(u.rsz) then out[#out + 1] = "Runs " .. HPI.BRAND .. " with Zones (heard " .. HPI.AgoWords(now - u.rsz) .. ")"
    elseif num(u.rs) then out[#out + 1] = "Runs " .. HPI.BRAND .. (u.v and (" " .. u.v) or "") .. " (heard " ..
      HPI.AgoWords(now - u.rs) .. "); an older one does not see layer asks" end
    if num(u.ls) then out[#out + 1] = "Runs LayerSwap (heard " .. HPI.AgoWords(now - u.ls) .. ")" end
  end
  return out
end

 
local function build(pg)
  page = pg
  local chip, solid, fs = HPI.UIChip, HPI.UISolid, HPI.UIText
   
  pg.zoneHead = fs(pg, "GameFontNormalSmall", "LEFT")
  pg.zoneHead:SetPoint("TOPLEFT", pg, "TOPLEFT", 14, -40)
  pg.zoneHead:SetText("Zone")
  local search = CreateFrame("EditBox", nil, pg, "InputBoxTemplate")
  search:SetSize(190, 20)
  search:SetPoint("TOPLEFT", pg, "TOPLEFT", 52, -36)
  search:SetAutoFocus(false)
  search:SetMaxLetters(40)
  search.hint = fs(search, "GameFontDisableSmall")
  search.hint:SetPoint("LEFT", search, "LEFT", 2, 0)
  search.hint:SetText("Type a zone")
  search:SetScript("OnTextChanged", function(self)
    local t = self:GetText()
    S.text = type(t) == "string" and t or ""
    if S.text == "" then self.hint:Show() else self.hint:Hide() end
    HPI.ZonesSuggestPaint(S.text ~= "")
  end)
  search:SetScript("OnEditFocusGained", function() HPI.ZonesSuggestPaint(true) end)
  search:SetScript("OnEnterPressed", function(self)
    local list = Z.Suggest(summary(), S.text, 1)
    self:ClearFocus()
    if list[1] then HPI.ZonesPick(list[1].zone) else pg.suggest:Hide() end
  end)
  search:SetScript("OnEscapePressed", function(self) self:ClearFocus(); pg.suggest:Hide() end)
  pg.search = search
  hover(search, "Find a zone", { "Type part of a zone's name: the zones you have seen players in show under it.",
    "Click one, or press Enter for the first." }, nil, { hint = "Click to type" })
  pg.here = chip(pg, "Your zone", 74, 20, function() local z = zoneNow(); if z then HPI.ZonesPick(z) end end)
  pg.here:SetPoint("LEFT", search, "RIGHT", 8, 0)
  hover(pg.here, "Your zone", { "Shows the zone you are in now." }, nil, { hint = "Click to show it" })
  pg.layerChip = chip(pg, "All layers", 160, 20, function()
    if pg.menu:IsShown() then pg.menu:Hide() else HPI.ZonesMenuPaint(); pg.menu:Show() end
  end)
  pg.layerChip:SetPoint("LEFT", pg.here, "RIGHT", 8, 0)
  pg.layerArrow = fs(pg.layerChip, "GameFontNormalSmall", "RIGHT")
  pg.layerArrow:SetPoint("RIGHT", pg.layerChip, "RIGHT", -6, 0)
  pg.layerArrow:SetText("v")
  hover(pg.layerChip, "Layer", { "All layers, your layer, or one layer of this zone.",
    "A layer is LayerSwap's id (\"33275-3610392\"), read near you; a new visit can read a new id. Older rows show",
    "\"(old count)\". Other players' clients name layers their own way, so shared sightings show ?. * = your layer now." },
    nil, { hint = "Click to pick a layer" })
   
  pg.onHead = fs(pg, "GameFontNormalSmall", "RIGHT")
  pg.onHead:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -218, -40)
  pg.onHead:SetText("Seen within")
  pg.minus = chip(pg, "-", 16, 16, function() Z.SetOnlineMin(HPI.db, Z.OnlineMin(HPI.db) - 1); HPI.ZonesRefresh(true) end)
  pg.minus:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -196, -38)
  local sl = CreateFrame("Slider", nil, pg)
  sl:SetSize(100, 12)
  sl:SetPoint("LEFT", pg.minus, "RIGHT", 6, 0)
  pcall(sl.SetOrientation, sl, "HORIZONTAL")
  pcall(sl.SetMinMaxValues, sl, Z.ONLINE_MIN, Z.ONLINE_MAX)
  pcall(sl.SetValueStep, sl, 1)
  pcall(sl.SetObeyStepOnDrag, sl, true)
  sl.track = solid(sl:CreateTexture(nil, "BACKGROUND"), { 0.2, 0.17, 0.12, 1 })
  sl.track:SetPoint("LEFT", sl, "LEFT", 0, 0)
  sl.track:SetSize(100, 4)
  sl.thumb = solid(sl:CreateTexture(nil, "OVERLAY"), { 1, 0.82, 0, 1 })
  sl.thumb:SetSize(8, 12)
  pcall(sl.SetThumbTexture, sl, sl.thumb)
  sl:SetScript("OnValueChanged", function(self, v)
    if self.painting or not num(v) then return end
    if Z.SetOnlineMin(HPI.db, v) then HPI.ZonesRefresh(true) end
  end)
  pg.slider = sl
  pg.plus = chip(pg, "+", 16, 16, function() Z.SetOnlineMin(HPI.db, Z.OnlineMin(HPI.db) + 1); HPI.ZonesRefresh(true) end)
  pg.plus:SetPoint("LEFT", sl, "RIGHT", 6, 0)
  pg.onValue = fs(pg, "GameFontHighlightSmall", "LEFT")
  pg.onValue:SetPoint("LEFT", pg.plus, "RIGHT", 6, 0)
  pg.onValue:SetWidth(50)
  local onHelp = { "A player you saw within this many minutes counts as \"Seen\" (probably still on): a guess.",
    "Measured online comes only from your guild list, your friends list, a /who you click and " .. HPI.BRAND ..
    " users' answers." }
  hover(sl, "Online: seen within", onHelp, nil, { hint = "Drag to change it", glow = false })
  hover(pg.minus, "Online: fewer minutes", onHelp, nil, { hint = "Click: one minute less", glow = false })
  hover(pg.plus, "Online: more minutes", onHelp, nil, { hint = "Click: one minute more", glow = false })
   
  pg.counts = fs(pg, "GameFontNormal", "LEFT")
  pg.counts:SetPoint("TOPLEFT", pg, "TOPLEFT", 14, -66)
  pg.counts:SetWidth(470)
  pg.countsHit = CreateFrame("Button", nil, pg)
  pg.countsHit:SetPoint("TOPLEFT", pg, "TOPLEFT", 10, -62)
  pg.countsHit:SetSize(470, 20)
  hover(pg.countsHit, "Players here", function()
    return { "Active: you (or a sharer) saw them here in the last 15 min. Last hour and today the same (today on " ..
      "your own clock).", "Online here now: in this zone by your guild list, friends list, a /who or a " .. HPI.BRAND ..
      " answer.", "With a layer picked, the counts are your own sightings on it." }
  end, nil, { glow = false })
  pg.who = chip(pg, "Refresh with /who", 124, 20, function()
    local ok, why = LA.WhoZone(S.zone)
    if not ok then S.note = why end
    HPI.ZonesRefresh(true)
  end)
  pg.who:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -150, -62)
  hover(pg.who, "Refresh with /who", { "Sends one /who for this zone: everyone listed is online there now.",
    "At most one every 30 s (the game throttles /who too). Never sent by itself." }, nil, { hint = "Click to send it" })
  pg.ask = chip(pg, "Ask " .. HPI.BRAND .. " users", 132, 20, function()
    local ok, why = LA.AskZone(S.zone)
    if not ok then S.note = why end
    HPI.ZonesRefresh(true)
  end)
  pg.ask:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -12, -62)
  hover(pg.ask, "Ask " .. HPI.BRAND .. " users", { "Asks your guild (and group) who of them is in this zone.",
    "Those in it answer with their level and gathering professions (their own skill list).",
    "One ask a minute. Only players with this version answer." }, nil, { hint = "Click to ask" })
   
  pg.stripHead = fs(pg, "GameFontNormalSmall", "LEFT")
  pg.stripHead:SetPoint("TOPLEFT", pg, "TOPLEFT", 14, -92)
  pg.stripHead:SetText("Gatherers (last hour)")
  pg.strip = {}
  for i = 1, ZV.STRIP do
    local c = chip(pg, "", 150, 20, function(self) if self.layer ~= nil then HPI.ZonesLayer(self.layer ~= false and self.layer or nil) end end)
    c:SetPoint("TOPLEFT", pg, "TOPLEFT", 136 + (i - 1) * 154, -88)
    c.layer = nil
    hover(c, function(self) return self.title or "" end, function(self) return self.lines end, nil,
      { hint = "Click to show this layer" })
    c:Hide()
    pg.strip[i] = c
  end
  pg.stripNone = fs(pg, "GameFontDisableSmall", "LEFT")
  pg.stripNone:SetPoint("TOPLEFT", pg, "TOPLEFT", 140, -92)
   
  pg.heads = {}
  for _, c in ipairs(ZV.COLS) do
    local h = fs(pg, "GameFontNormalSmall", c.justify)
    h:SetPoint("TOPLEFT", pg, "TOPLEFT", ZV.ROW_X + c.x, -(ZV.LIST_TOP - 16))
    h:SetWidth(c.w)
    h:SetText(c.head)
    pg.heads[c.key] = h
  end
  local line = solid(pg:CreateTexture(nil, "ARTWORK"), B.LINE)
  line:SetPoint("TOPLEFT", pg, "TOPLEFT", ZV.ROW_X, -(ZV.LIST_TOP - 2))
  line:SetSize(ZV.ROW_W, 1)
   
  pg.rows = {}
  for i = 1, ZV.ROWS do
    local y = -(ZV.LIST_TOP + (i - 1) * ZV.ROW_H)
    local b = CreateFrame("Button", nil, pg)
    b:SetSize(ZV.ACTION_X - 4, ZV.ROW_H - 1)
    b:SetPoint("TOPLEFT", pg, "TOPLEFT", ZV.ROW_X, y)
    if i % 2 == 0 then b.stripe = solid(b:CreateTexture(nil, "BACKGROUND"), B.STRIPE); b.stripe:SetAllPoints(b) end
    b.cells = {}
    for _, c in ipairs(ZV.COLS) do
      local t = fs(b, "GameFontHighlightSmall", c.justify)
      t:SetPoint("LEFT", b, "LEFT", c.x, 0)
      t:SetWidth(c.w)
      b.cells[c.key] = t
    end
    b.r = false
    b:SetScript("OnClick", function(self) if self.r and self.r.key and HPI.SheetOpen then pcall(HPI.SheetOpen, self.r.key) end end)
    hover(b, function(self)
      local r = rawget(self, "r")
      return r and HPI.BoardColorName(r.name or "?", r.class) or nil
    end, function(self)
      local r = rawget(self, "r")
      return r and rowLines(r, HPI.Now()) or nil
    end, nil, { hint = "Click to open their card" })
    local a = chip(pg, "", ZV.ACTION_W, ZV.ROW_H - 2, function(self)
      local r = self.r
      if not r then return end
      if self.kind == "rs" then
        local ok, why = LA.AskJoin(r)
        if not ok then S.note = why end
      elseif self.kind == "ls" then LA.Whisper(r) end
      HPI.ZonesRefresh(true)
    end)
    a:SetPoint("TOPLEFT", pg, "TOPLEFT", ZV.ROW_X + ZV.ACTION_X, y)
    a.r, a.kind = false, nil
    hover(a, function(self) return self.kind == "rs" and "Ask to join their layer" or "They use LayerSwap" end,
      function(self)
        if self.kind == "rs" then
          return { "Sends them one " .. HPI.BRAND .. " message (no chat line) asking for a group invite, with the zone you are in.",
            "They see \"asks to join your layer\" with Invite and Ignore; nothing happens without their click.",
            "After the game moves you to their layer you get a Leave group button.",
            "At most 1 ask per 30 s and 5 per 10 min. You must not be in a group." }
        end
        return { "We do not send LayerSwap's own messages (its protocol is not published and its code is not ours).",
          "Click: the chat box opens with a short whisper asking them to invite you. Press Enter to send it." }
      end, nil, { hint = "Click" })
    a:Hide()
    b.action = a
    b:Hide()
    pg.rows[i] = b
  end
  pg.empty = fs(pg, "GameFontDisableSmall", "LEFT")
  pg.empty:SetPoint("TOPLEFT", pg, "TOPLEFT", ZV.ROW_X + 6, -(ZV.LIST_TOP + 6))
  pg.empty:SetWidth(ZV.ROW_W - 12)
  pcall(pg.empty.SetWordWrap, pg.empty, true)
  pg.more = fs(pg, "GameFontDisableSmall", "RIGHT")
  pg.more:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -14, -(ZV.LIST_TOP + ZV.ROWS * ZV.ROW_H + 2))
   
  pg.status = fs(pg, "GameFontHighlightSmall", "LEFT")
  pg.status:SetPoint("TOPLEFT", pg, "TOPLEFT", 14, -(ZV.LIST_TOP + ZV.ROWS * ZV.ROW_H + 4))
  pg.status:SetWidth(560)
  pg.legend = fs(pg, "GameFontDisableSmall", "LEFT")
  pg.legend:SetPoint("TOPLEFT", pg, "TOPLEFT", 14, -(ZV.LIST_TOP + ZV.ROWS * ZV.ROW_H + 20))
  pg.legend:SetWidth(600)
  pg.legend:SetText("Green online = the game's lists (guild, friends, /who) or a " .. HPI.BRAND ..
    " answer. \"Seen\" = a guess. * = seen gathering.")
  pg.answer = chip(pg, "", 150, 20, function() LA.SetAnswers(not LA.AnswersOn()); HPI.ZonesRefresh(true) end)
  pg.answer:SetPoint("BOTTOMRIGHT", pg, "BOTTOMRIGHT", -12, 8)
  hover(pg.answer, "Answer layer and zone asks", { "On: a " .. HPI.BRAND .. " user's ask to join your layer shows " ..
    "Invite / Ignore (never an invite by itself), and a guild zone ask gets your zone, level and gathering " ..
    "professions when you are in that zone.", "Off: they are told you are not taking asks." }, nil,
    { hint = "Click to turn it on or off" })
   
  local sg = CreateFrame("Frame", nil, pg)
  sg:SetPoint("TOPLEFT", search, "BOTTOMLEFT", -4, -2)
  sg:SetSize(250, ZV.SUGGEST * 18 + 4)
  pcall(sg.SetFrameLevel, sg, levelOf(pg) + 30)
  sg.bg = solid(sg:CreateTexture(nil, "BACKGROUND"), { 0.06, 0.05, 0.04, 0.98 })
  sg.bg:SetAllPoints(sg)
  sg.items = {}
  for i = 1, ZV.SUGGEST do
    local it = chip(sg, "", 246, 17, function(self) if self.zone then HPI.ZonesPick(self.zone) end end)
    it:SetPoint("TOPLEFT", sg, "TOPLEFT", 2, -2 - (i - 1) * 18)
    if it.label then it.label:ClearAllPoints(); it.label:SetPoint("LEFT", it, "LEFT", 6, 0); it.label:SetWidth(234)
      pcall(it.label.SetJustifyH, it.label, "LEFT") end
    it.zone = nil
    hover(it, function(self) return self.zone end, function(self) return self.lines end, nil, { hint = "Click to show it" })
    sg.items[i] = it
  end
  sg:Hide()
  pg.suggest = sg
   
  local mn = CreateFrame("Frame", nil, pg)
  mn:SetPoint("TOPLEFT", pg.layerChip, "BOTTOMLEFT", 0, -2)
  mn:SetSize(230, ZV.LAYER_MENU * 18 + 4)
  pcall(mn.SetFrameLevel, mn, levelOf(pg) + 30)
  mn.bg = solid(mn:CreateTexture(nil, "BACKGROUND"), { 0.06, 0.05, 0.04, 0.98 })
  mn.bg:SetAllPoints(mn)
  mn.items = {}
  for i = 1, ZV.LAYER_MENU do
    local it = chip(mn, "", 226, 17, function(self) HPI.ZonesLayer(self.value) end)
    it:SetPoint("TOPLEFT", mn, "TOPLEFT", 2, -2 - (i - 1) * 18)
    it.value = nil
    mn.items[i] = it
  end
  mn:Hide()
  pg.menu = mn
  pg.wheel = function(delta)
    local max = math.max(0, #S.rows - ZV.ROWS)
    S.offset = math.max(0, math.min(max, S.offset - delta * ZV.WHEEL))
    HPI.ZonesPaint()
  end
end

 
function HPI.ZonesSuggestPaint(show)
  local pg = page
  if not pg then return {} end
  local list = Z.Suggest(summary(), S.text, ZV.SUGGEST)
  local now = HPI.Now()
  for i, it in ipairs(pg.suggest.items) do
    local e = list[i]
    if e then
      it.zone = e.zone
      it.label:SetText(e.zone .. hex("  " .. e.n .. (e.n == 1 and " player" or " players"), GREY))
      it.lines = { e.n .. (e.n == 1 and " player" or " players") .. " seen there, the last " ..
        (e.last > 0 and HPI.AgoWords(now - e.last) or "a while ago") }
      it:Show()
    else it.zone = nil; it:Hide() end
  end
  pg.suggest:SetHeight(math.max(1, #list) * 18 + 4)
  HPI.UIShowIf(pg.suggest, show and #list > 0)
  return list
end

function HPI.ZonesMenuPaint()
  local pg = page
  if not pg then return {} end
  local mine = myLayer()
  local opts = { { label = "All layers", value = nil },
    { label = mineLabel(), value = "mine" } }
  local layers = S.zone and Z.LayersOf(HPI.db, S.zone) or {}
  local meta = S.meta
  for _, l in ipairs(layers) do
    if #opts >= ZV.LAYER_MENU then break end
    local m = meta and meta.layers[l.n]
    local act = m and m.active or 0
    opts[#opts + 1] = { label = "Layer " .. lt(l.n) .. (act > 0 and ("  (" .. act ..
      " active)") or ""), value = l.n }
  end
  for i, it in ipairs(pg.menu.items) do
    local o = opts[i]
    if o then
      it.value = o.value
      it.label:SetText(o.label)
      HPI.UIPicked(it, (S.layer == o.value) or (S.layer == nil and o.value == nil))
      it:Show()
    else it:Hide() end
  end
  pg.menu:SetHeight(#opts * 18 + 4)
  return opts
end

 
function HPI.ZonesPaint()
  local pg = page
  if not pg or not HPI.db then return end
  if not S.opened or Z.live.guildDirty then Z.ReadGuild(HPI.Now()); Z.live.guildDirty = nil end
  if not S.opened or Z.live.friendsDirty then Z.ReadFriends(HPI.Now()); Z.live.friendsDirty = nil end
  Z.RosterRequest()  
  if not S.opened then
    S.opened = true
    if not S.zone then
      S.zone = zoneNow()
      if not S.zone then local l = Z.Suggest(summary(), "", 1); S.zone = l[1] and l[1].zone or nil end
    end
  end
  local now = HPI.Now()
  pg.zoneHead:SetText("Zone")
  pg.search.hint:SetText(S.zone and "Type to find another zone" or "Type a zone")
  if S.text == "" then pg.search.hint:Show() end
  pg.layerChip.label:SetText(chipLabel())
  HPI.UIPicked(pg.layerChip, S.layer ~= nil)
  local mins = Z.OnlineMin(HPI.db)
  pg.slider.painting = true
  pcall(pg.slider.SetValue, pg.slider, mins)
  pg.slider.painting = false
  pg.onValue:SetText(mins .. " min")
  pg.answer.label:SetText("Answer asks: " .. (LA.AnswersOn() and "On" or "Off"))
  HPI.UIPicked(pg.answer, LA.AnswersOn())
  if not S.zone then
    pg.counts:SetText(hex("No zone yet: type one above, or click Your zone.", GREY))
    for _, b in ipairs(pg.rows) do b.r = false; b:Hide(); b.action:Hide() end
    for _, c in ipairs(pg.strip) do c:Hide() end
    pg.stripNone:SetText("")
    pg.empty:SetText("")
    pg.more:SetText("")
    return
  end
  local rows, meta = HPI.ZonesData()
  local L = pickedLayer()
   
  pg.counts:SetText(hex(S.zone, GOLD) .. "   " ..
    hex("Active " .. meta.active, WHITE) .. hex(" (15 min)", GREY) .. "   " .. hex("Last hour " .. meta.hour, WHITE) ..
    "   " .. hex("Today " .. meta.today, WHITE) .. "   " .. hex("Online here now " .. meta.onlineHere, GREEN))
   
   
  local list = {}
  if meta.all.hour > 0 then meta.all.whole = true; list[1] = meta.all end
  local per = {}
  for _, m in pairs(meta.layers) do if m.hour > 0 then per[#per + 1] = m end end
  table.sort(per, function(a, b) if a.hour ~= b.hour then return a.hour > b.hour end return tostring(a.n) < tostring(b.n) end)
  for _, m in ipairs(per) do list[#list + 1] = m end
  if meta.unknown.hour > 0 then list[#list + 1] = meta.unknown end
  local mine = myLayer()
  for i, c in ipairs(pg.strip) do
    local m = list[i]
    if m then
      local name = m.whole and ("All of " .. S.zone) or (m.n ~= nil and ("Layer " .. Z.LayerText(m.n) ..
        (m.n == mine and " (your layer now)" or "")) or "Layer not known")
      c.label:SetText((m.whole and "All" or (m.n ~= nil and lt(m.n) or "?")) .. ": " .. m.hour .. "  " ..
        hex(m.mining .. "M " .. m.herb .. "H", GOLD))
      c.title = name
      c.lines = { m.hour .. " seen here in the last hour, " .. m.active .. " in the last 15 min",
        m.mining .. " with Mining, " .. m.herb .. " with Herbalism, " .. m.skin .. " with Skinning (known ones)",
        m.whole and "Click to show all layers" or (m.n ~= nil and "Click to show only this layer" or
          "Shared sightings (another client names layers its own way) and sightings before the layer was read") }
      c.layer = (not m.whole and m.n) or false
      HPI.UIPicked(c, (m.whole and L == nil) or (m.n ~= nil and not m.whole and m.n == L))
      c:Show()
    else c.layer = nil; c:Hide() end
  end
  pg.stripNone:SetText(#list == 0 and "No one seen here in the last hour." or "")
   
  local max = math.max(0, #rows - ZV.ROWS)
  if S.offset > max then S.offset = max end
  for i, b in ipairs(pg.rows) do
    local r = rows[S.offset + i]
    local a = b.action
    if r then
      b.r = r
      b.cells.name:SetText(HPI.BoardColorName(HPI.FitText(r.name or "?", 20), r.class))
      b.cells.lvl:SetText(lvlText(r))
      b.cells.score:SetText(scoreText(r))
      b.cells.profs:SetText(Z.ProfText(r.profs) == "?" and hex("?", GREY) or Z.ProfText(r.profs))
      b.cells.online:SetText(onlineText(r, now))
      b.cells.seen:SetText(seenText(r, now))
      b.cells.layer:SetText(layerText(r))
      b:Show()
      local kind = LA.KindOf(r.user)
      a.r, a.kind = r, kind
      if kind then
        a.label:SetText(kind == "rs" and "Ask to join" or "Whisper")
        a:Show()
      else a:Hide() end
    else b.r = false; b:Hide(); a.r, a.kind = false, nil; a:Hide() end
  end
  if #rows == 0 then
    pg.empty:SetText(L and ("No one you saw on layer " .. L .. " of " .. S.zone .. ". Pick All layers to see everyone.") or
      ("No one seen in " .. S.zone .. " yet. Players show here once you see them (nameplates, mouseover, chat), " ..
      "a guildmate or friend is there, or a /who lists them."))
  else pg.empty:SetText("") end
  pg.more:SetText(#rows > ZV.ROWS and ((S.offset + 1) .. "-" .. math.min(#rows, S.offset + ZV.ROWS) .. " of " .. #rows) or "")
  local st, at = LA.Status()
  local note = S.note
  S.note = nil
  if note then pg.status:SetText(hex(note, "ff9a30"))
  elseif st and at and HPI.Clock() - at < 300 then pg.status:SetText(st)
  else pg.status:SetText("") end
end

local pending, lastPaint = false, nil
function HPI.ZonesRefresh(now)
  if not page or not (HPI.WindowShown and HPI.WindowShown()) or HPI.WindowCurrentTab() ~= "zones" then return end
  if now then lastPaint = HPI.Clock(); HPI.ZonesPaint(); return end
  if pending then return end
  local wait = 0.5 - (HPI.Clock() - (lastPaint or -100))
  if wait <= 0 then lastPaint = HPI.Clock(); HPI.ZonesPaint(); return end
  pending = true
  HPI.After(wait, function() pending = false; lastPaint = HPI.Clock(); HPI.ZonesPaint() end)
end

function HPI.ZonesShown()
  return page ~= nil and HPI.WindowShown and HPI.WindowShown() and HPI.WindowCurrentTab() == "zones" or false
end

 
function HPI.ZonesOpen(zone)
  if HPI.WindowShow then HPI.WindowShow("zones") end
  if zone then HPI.ZonesPick(zone) end
  return page
end

HPI.WindowAddTab("zones", build, function() HPI.ZonesPaint() end, { label = "Zones", order = 37 })
