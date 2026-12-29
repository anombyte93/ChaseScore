














local ADDON, HPI = ...

if not HPI.IsForever() then return end

local B = { W = 780, H = 520, ROWS = 23, ROW_H = 16, LIST_TOP = 110, REFRESH = 0.5, WHEEL = 3 }
HPI.BOARD = B



B.COLS = {
  { key = "rank", x = 4, w = 24, justify = "RIGHT", head = "#" },
  { key = "move", x = 30, w = 22, justify = "LEFT", head = "" },
  { key = "name", x = 62, w = 116, justify = "LEFT", head = "Name" },
  { key = "guild", x = 180, w = 80, justify = "LEFT", head = "Guild" },
  { key = "spec", x = 262, w = 62, justify = "LEFT", head = "Spec" },
  { key = "level", x = 326, w = 30, justify = "CENTER", head = "Level" },
  { key = "ilvl", x = 358, w = 48, justify = "RIGHT", head = "Item level" },
  { key = "points", x = 408, w = 58, justify = "RIGHT", head = HPI.BRAND },
  { key = "stars", x = 468, w = 34, justify = "CENTER", head = "Stars" },
  { key = "ench", x = 504, w = 50, justify = "CENTER", head = "Enchanted" },
  { key = "delta", x = 556, w = 52, justify = "RIGHT", head = "Week" },

  { key = "seenin", x = 618, w = 112, justify = "LEFT", head = "Last seen at" },
}
B.MARK_X = 56
B.ROW_X, B.ROW_W = 8, 732
B.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local GOLD, SILVER, BRONZE = "ffd100", "c7c7cf", "d08a4a"
local WHITE, GREY, GREEN, RED = "e8e8e8", "8a8a90", "40c040", "ff4040"
B.HEX = { GOLD = GOLD, SILVER = SILVER, BRONZE = BRONZE, WHITE = WHITE, GREY = GREY, GREEN = GREEN, RED = RED }

B.PANEL = { 0.045, 0.038, 0.03, 0.96 }
B.EDGE = { 0.62, 0.5, 0.22, 1 }
B.BAND = { 0.13, 0.1, 0.045, 1 }
B.LINE = { 0.45, 0.36, 0.16, 0.9 }
B.OWN = { 0.42, 0.33, 0.08, 0.45 }
B.STRIPE = { 1, 1, 1, 0.035 }
B.SHARED = { 0.4, 0.72, 1, 1 }


local CLASS_TEX = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local CLASS_COORDS = {
  WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.49609375, 0, 0.25 }, ROGUE = { 0.49609375, 0.7421875, 0, 0.25 },
  DRUID = { 0.7421875, 0.98828125, 0, 0.25 }, HUNTER = { 0, 0.25, 0.25, 0.5 }, SHAMAN = { 0.25, 0.49609375, 0.25, 0.5 },
  PRIEST = { 0.49609375, 0.7421875, 0.25, 0.5 }, WARLOCK = { 0.7421875, 0.98828125, 0.25, 0.5 },
  PALADIN = { 0, 0.25, 0.5, 0.75 },
}

function HPI.ClassIcon(tex, class)
  local c = CLASS_COORDS[class]
  if not tex or not c then return false end
  tex:SetTexture(CLASS_TEX)
  pcall(tex.SetTexCoord, tex, c[1], c[2], c[3], c[4])
  return true
end

local LOCAL_HEX = { WARRIOR = "c79c6e", PALADIN = "f58cba", HUNTER = "abd473", ROGUE = "fff569", PRIEST = "ffffff",
  SHAMAN = "0070de", MAGE = "69ccf0", WARLOCK = "9482c9", DRUID = "ff7d0a" }
function HPI.BoardClassHex(class)
  if HPI.ClassHex then
    local ok, h = pcall(HPI.ClassHex, class)
    if ok and type(h) == "string" then return h end
  end
  return LOCAL_HEX[class] or "ffffff"
end
function HPI.BoardColorName(name, class)
  if HPI.ColorName then
    local ok, s = pcall(HPI.ColorName, name, class)
    if ok and type(s) == "string" then return s end
  end
  return "|cff" .. HPI.BoardClassHex(class) .. tostring(name) .. "|r"
end

local function plainNum(v) return type(v) == "number" and v == v end


function HPI.SpecShort(class, spec)
  if type(spec) ~= "string" or spec == "" then return "" end
  local full = HPI.SpecLabel and HPI.SpecLabel(class, spec) or spec
  local cn = HPI.Rules and HPI.Rules.CLASS_NAMES and HPI.Rules.CLASS_NAMES[class]
  if cn and full:sub(-#cn - 1) == " " .. cn then return full:sub(1, -#cn - 2) end
  return full
end


local function seenText(sec)
  if not plainNum(sec) then return "" end
  if sec < 0 then sec = 0 end
  if sec < 3600 then return math.floor(sec / 60) .. " m" end
  if sec < 86400 then return math.floor(sec / 3600) .. " h" end
  return math.floor(sec / 86400) .. " d"
end

local function signed(v, fmt)
  local s = fmt(math.abs(v))
  return (v > 0 and "+" or "-") .. s
end





function HPI.BoardTrendTips(row, now)
  local out = {}
  if type(row) ~= "table" or not HPI.SeenTrend then return out end
  local p = HPI.db and type(HPI.db.players) == "table" and HPI.db.players[row.key] or nil
  if type(p) ~= "table" then return out end
  if row.seenBy == nil and row.layer and HPI.LayerNow then
    local n = HPI.LayerNow()
    if n and n == row.layer and type(p.seen) == "table" and type(p.seen[1]) == "table" and p.seen[1].zone == row.zone then
      out[#out + 1] = "On your layer now (layer " .. n .. ")"
    end
  end
  if row.seenBy ~= nil and row.layer then out[#out + 1] = "Layer as the sharer read it (two players on one layer can read different names)" end
  local a, b = HPI.SeenTrendLines(HPI.SeenTrend(p, HPI.db))
  out[#out + 1] = a
  out[#out + 1] = b
  return out
end

function HPI.BoardCells(row, tab, now, ilvlFirst)
  local c = {}
  row = type(row) == "table" and row or {}
  local r = tonumber(row.rank)
  c.rank = r and tostring(r) or ""
  c.rankHex = (r == 1 and GOLD) or (r == 2 and SILVER) or (r == 3 and BRONZE) or GREY
  c.name = HPI.BoardColorName(row.name or "?", row.class)

  if HPI.MedalsFor and row.key then
    local okm, ml = pcall(HPI.MedalsFor, row, row.key, now)
    if okm and type(ml) == "table" and ml[1] then c.medals = ml; c.name = HPI.MedalIcons(ml, 2, 12) .. " " .. c.name end
  end
  c.spec = HPI.SpecShort(row.class, row.spec)
  c.specHex = row.guessed and GREY or WHITE

  if row.otherSpec then c.specHex = SILVER end
  c.level = plainNum(row.level) and tostring(row.level) or "??"
  c.ilvl = plainNum(row.ilvl) and HPI.IlvlText(row.ilvl) or "-"
  c.points = plainNum(row.points) and HPI.Thousands(HPI.CapScore(row.points)) or "-"

  local rawScore = row.rankRaw or row.scoreRaw or row.points
  if plainNum(rawScore) and rawScore > 1000 then c.rawScoreText = "raw CS " .. HPI.Thousands(rawScore) end
  c.pointsHex = WHITE

  if plainNum(row.points) and not row.guessed and HPI.RatScoreHexFor then
    local okh, h = pcall(HPI.RatScoreHexFor, HPI.ScoreRaw(row), row.class, row.spec, row.level)
    if okh and type(h) == "string" then c.pointsHex = h end
  end
  if row.about and plainNum(row.points) then c.points, c.pointsHex = "~" .. c.points, SILVER end
  if row.ilvlAbout and plainNum(row.ilvl) then c.ilvl = "~" .. c.ilvl end
  if row.about then
    local n = tonumber(row.reading)
    if plainNum(row.points) then
      c.readingText = "~ = about: " .. (n and (n .. (n == 1 and " item" or " items")) or "some items") ..
        " still loading, " .. HPI.BRAND .. " from the gear read so far"
    else
      c.readingText = HPI.BRAND .. " after their gear loads (" .. (n and (n .. " of their items") or "their items") ..
        " still loading)"
    end
  end



  c.seenIn, c.seenTip, c.seenByTip = "", nil, nil
  local zoneOk = type(row.zone) == "string" and row.zone ~= ""
  if zoneOk or row.seenAny then
    c.seenIn = (zoneOk and row.zone or "unknown") ..
      (plainNum(row.seenT) and plainNum(now) and (", " .. seenText(now - row.seenT)) or "")
    if tab == "recent" and plainNum(row.seenT) and plainNum(now) and HPI.AgoWords then
      c.seenIn = HPI.AgoWords(now - row.seenT) .. ", " .. (zoneOk and row.zone or "unknown")
    end
    c.seenTip = HPI.LastSeenAtText and HPI.LastSeenAtText(row.zone, row.sub, row.seenT, now, row.layer) or
      ("Last seen at " .. (zoneOk and row.zone or "an unknown zone"))
    c.seenByTip = HPI.LastSeenByText and HPI.LastSeenByText(row.seenBy) or nil
  end
  if plainNum(row.t) and plainNum(now) and HPI.AgoWords then c.inspectedText = "Inspected " .. HPI.AgoWords(now - row.t) end
  if plainNum(row.x) and plainNum(row.y) and row.y > 0 then
    c.ench = row.x .. "/" .. row.y
    c.enchHex = row.x == row.y and GREEN or WHITE
  else
    c.ench, c.enchHex = "-", GREY
  end
  c.delta, c.deltaHex = "", WHITE
  local dp, di = row.dPoints, row.dIlvl
  local hasP = plainNum(dp) and math.floor(math.abs(dp) + 0.5) >= 1
  local hasI = plainNum(di) and math.abs(di) >= 0.05
  if hasP and not (ilvlFirst and hasI) then
    c.delta, c.deltaHex = signed(dp, HPI.Thousands), dp > 0 and GREEN or RED
  elseif hasI then
    c.delta, c.deltaHex = signed(di, HPI.IlvlText) .. " ilvl", di > 0 and GREEN or RED
  end
  c.seen = plainNum(row.t) and plainNum(now) and seenText(now - row.t) or ""

  c.guild = type(row.guild) == "string" and row.guild or ""
  c.guildHex = c.guild ~= "" and HPI.GuildHex and HPI.GuildHex(c.guild) or nil
  local mv = tonumber(row.rkMove)
  if mv and mv ~= 0 then c.move, c.moveHex = (mv > 0 and "+" or "-") .. math.abs(mv), mv > 0 and GREEN or RED
  else c.move, c.moveHex = "", GREY end

  local st = HPI.Stars and HPI.db and row.key and HPI.Stars(HPI.db, row.key, now)
  if st then
    c.stars = string.format("%.1f", math.floor(st.avg * 10 + 0.5) / 10)
    c.starsText = HPI.StarsText(st)
  else c.stars = "" end
  c.shared = row.src == "sync" or row.src == "self"
  c.by = c.shared and (row.src == "self" and row.name or (HPI.SenderName and HPI.SenderName(row.by) or row.by)) or nil

  if row.src == "self" then c.shareText = "From their own addon"
  elseif c.shared then
    c.shareText = (type(c.by) == "string" and c.by ~= "") and ("Shared by " .. c.by) or "Shared by another player"
  end
  return c
end


function HPI.BoardRecentSince(within, now)
  if not plainNum(now) then return nil end
  if within == "hour" then return now - 3600 end
  if within == "today" then
    local ok, t = pcall(date, "*t", now)
    if ok and type(t) == "table" and plainNum(t.hour) then return now - (t.hour * 3600 + (t.min or 0) * 60 + (t.sec or 0)) end
    return now - 86400
  end
  return nil
end


function HPI.BoardEmptyText(tab, meta)
  if tab == "recent" then return "Players you see show here, newest first." end
  if tab == "week" or tab == "alltime" then
    return "A week after the first look at a player, their progress shows here."
  end
  if type(meta) == "table" and plainNum(meta.total) and meta.total > 0 then return "No one matches these filters." end
  return "Players you look at show here."
end


HPI.WINDOW_NAME = "ChaseScoreCard"
B.TITLE_H = 52
B.REPORT_HEADER = 24
B.GSTRIP = 78
B.GSTRIP_ROWS = 5
local board
local S = { tab = "points", class = nil, spec = nil, guildOnly = false, topLevelOnly = false, search = "", offset = 0,
  rows = {}, meta = {}, ownIdx = nil, guild = nil, lowLevels = false }
local lastBuild, pending
local ownCache
local TABS, current = {}, nil

local function hex(text, h) return "|cff" .. h .. tostring(text) .. "|r" end
local function solid(tex, c) tex:SetColorTexture(c[1], c[2], c[3], c[4]) return tex end
local function fs(parent, template, justify)
  local f = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  f:SetJustifyH(justify or "LEFT")
  pcall(f.SetWordWrap, f, false)
  return f
end
local function has(obj, name)
  local ok, v = pcall(function() return obj[name] end)
  return ok and type(v) == "function"
end
local function inCombat() return not HPI.CanCompute() end
local function bdb()
  if not HPI.db then return {} end
  if type(HPI.db.board) ~= "table" then HPI.db.board = {} end
  return HPI.db.board
end
HPI.BoardDB = bdb


local function hover(f, title, lines, onClick, opts)
  if HPI.Hoverable then
    opts = opts or {}
    if opts.brighten == nil and type(rawget(f, "label")) == "table" then opts.brighten = f.label end
    return HPI.Hoverable(f, title, lines, onClick, opts)
  end
  return f
end

local TAB_HELP = {
  players = "Everyone you have looked at, ranked by " .. HPI.BRAND .. ", item level or progress.",
  guilds = "Guilds ranked by the gear of the players you have seen.",
  records = "The best " .. HPI.BRAND .. ", item level and stats seen, per spec and class.",

  vet = "Rate players after a group, and check a name before you invite.",
  runs = "Your dungeon runs, pull by pull.",
  settings = "What the addon reads, shows and shares. Hover any setting for help.",
  info = "How everything works, with buttons to try it.",
}


local function chip(parent, text, w, h, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h or 20)
  b.face = solid(b:CreateTexture(nil, "BACKGROUND"), { 0.1, 0.085, 0.06, 0.95 })
  b.face:SetAllPoints(b)
  b.active = solid(b:CreateTexture(nil, "BORDER"), { 0.32, 0.25, 0.08, 0.9 })
  b.active:SetAllPoints(b)
  b.active:Hide()
  b.edge = solid(b:CreateTexture(nil, "ARTWORK"), B.EDGE)
  b.edge:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
  b.edge:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
  b.edge:SetHeight(2)
  b.edge:Hide()
  b.label = false
  if text then
    b.label = fs(b, "GameFontNormalSmall", "CENTER")
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.label:SetText(text)
  end
  b:SetScript("OnClick", onClick)
  return b
end
local function setPicked(b, on)
  if on then b.active:Show(); b.edge:Show() else b.active:Hide(); b.edge:Hide() end
  if b.label then b.label:SetTextColor(on and 1 or 0.78, on and 0.82 or 0.74, on and 0 or 0.62) end
end

HPI.UIChip, HPI.UIPicked, HPI.UISolid, HPI.UIText, HPI.UIHas = chip, setPicked, solid, fs, has
function HPI.UIShowIf(region, on) if on then region:Show() else region:Hide() end end





local DOT, LINE_C, BAR_C = { 1, 0.82, 0, 1 }, { 0.85, 0.68, 0.18, 0.9 }, { 0.85, 0.68, 0.18, 0.55 }
function HPI.ChartDraw(holder, series, w, h, opts)
  opts = opts or {}
  local c = rawget(holder, "chart")
  if not c then
    c = { dots = {}, lines = {}, bars = {} }
    holder.chart = c
    c.vL = fs(holder, "GameFontHighlightSmall", "LEFT"); c.vR = fs(holder, "GameFontHighlightSmall", "RIGHT")
    c.dL = fs(holder, "GameFontDisableSmall", "LEFT"); c.dR = fs(holder, "GameFontDisableSmall", "RIGHT")
    c.floor = solid(holder:CreateTexture(nil, "BORDER"), B.LINE)
  end
  local function hideAll()
    for _, list in ipairs({ c.dots, c.lines, c.bars }) do for _, t in ipairs(list) do t:Hide() end end
    for _, k in ipairs({ "vL", "vR", "dL", "dR", "floor" }) do c[k]:Hide() end
  end
  hideAll()
  local pad = opts.pad or 4
  local pts = HPI.ChartPoints and HPI.ChartPoints(series, w, h, pad)
  if not pts then c.mode = nil; return false end
  local canLine = not opts.noLine and has(holder, "CreateLine")
  if canLine and not c.lines[2] then
    local ok, l = pcall(holder.CreateLine, holder, nil, "ARTWORK")
    if ok and type(l) == "table" then c.lines[2] = l; pcall(l.SetThickness, l, 2); solid(l, LINE_C) else canLine = false end
  end
  c.floor:ClearAllPoints(); c.floor:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 0); c.floor:SetSize(w, 1); c.floor:Show()
  for i, p in ipairs(pts) do
    local d = c.dots[i]
    if not d then d = solid(holder:CreateTexture(nil, "OVERLAY"), DOT); d:SetSize(5, 5); c.dots[i] = d end
    d:ClearAllPoints(); d:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", p.x - 2, p.y - 2)
    if p.gap then d:SetColorTexture(0.6, 0.6, 0.62, 1) else d:SetColorTexture(DOT[1], DOT[2], DOT[3], DOT[4]) end
    d:Show()
    if canLine then
      if i > 1 and not p.gap then
        local ln = c.lines[i]
        if not ln then
          local ok, l = pcall(holder.CreateLine, holder, nil, "ARTWORK")
          if ok and type(l) == "table" then ln = l; c.lines[i] = l; pcall(l.SetThickness, l, 2); solid(l, LINE_C) end
        end
        if ln then
          local q = pts[i - 1]
          pcall(ln.SetStartPoint, ln, "BOTTOMLEFT", holder, q.x, q.y)
          pcall(ln.SetEndPoint, ln, "BOTTOMLEFT", holder, p.x, p.y)
          ln.x1, ln.y1, ln.x2, ln.y2 = q.x, q.y, p.x, p.y
          ln:Show()
        end
      end
    else
      local bar = c.bars[i]
      if not bar then bar = solid(holder:CreateTexture(nil, "ARTWORK"), BAR_C); c.bars[i] = bar end
      bar:ClearAllPoints(); bar:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", p.x - 1, 0)
      bar:SetSize(2, math.max(1, p.y)); bar:Show()
    end
  end
  local fmt = opts.fmt or tostring
  local first, last = pts[1], pts[#pts]

  c.vL:ClearAllPoints()
  if first.y < h - 14 then c.vL:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", first.x + 4, first.y + 3)
  else c.vL:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", first.x + 4, first.y - 3) end
  c.vL:SetText(fmt(first.v)); c.vL:Show()
  c.vR:ClearAllPoints()
  if last.y < h - 14 then c.vR:SetPoint("BOTTOMRIGHT", holder, "BOTTOMLEFT", last.x - 4, last.y + 3)
  else c.vR:SetPoint("TOPRIGHT", holder, "BOTTOMLEFT", last.x - 4, last.y - 3) end
  c.vR:SetText(fmt(last.v)); c.vR:Show()
  local day = HPI.DayText or tostring
  c.dL:ClearAllPoints(); c.dL:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -2); c.dL:SetText(day(first.t)); c.dL:Show()
  c.dR:ClearAllPoints(); c.dR:SetPoint("TOPRIGHT", holder, "BOTTOMLEFT", w, -2); c.dR:SetText(day(last.t)); c.dR:Show()
  c.mode, c.points = canLine and "line" or "bars", pts
  return true, c.mode
end






local layoutChips
local HEAD_HELP
function HPI.WindowAddTab(name, build, refresh, opts)
  if type(name) ~= "string" or type(build) ~= "function" then return false end
  for _, t in ipairs(TABS) do if t.name == name then return false end end
  opts = type(opts) == "table" and opts or {}
  TABS[#TABS + 1] = { name = name, label = opts.label or name, build = build, refresh = refresh,
    order = tonumber(opts.order) or (#TABS + 1) * 10, builds = 0, refreshes = 0 }
  table.sort(TABS, function(a, b) return a.order < b.order end)
  if board then layoutChips() end
  return true
end
function HPI.WindowTabs()
  local out = {}
  for i, t in ipairs(TABS) do out[i] = { name = t.name, label = t.label, builds = t.builds, refreshes = t.refreshes,
    page = t.page, err = t.err } end
  return out
end
function HPI.WindowCurrentTab() return current end

layoutChips = function()

  local x = 8

  local chars = 0
  for _, t in ipairs(TABS) do chars = chars + #t.label end
  local pad = math.floor((B.W - 32 - x - 4 * (#TABS - 1) - 7 * chars) / math.max(1, #TABS))
  pad = math.max(8, math.min(18, pad))

  for _, t in ipairs(TABS) do
    local w = pad + 7 * #t.label
    if not t.chip then
      t.chip = chip(board, t.label, w, 22, function() HPI.WindowTab(t.name) end)
      t.chip.mainTab = t.name
      hover(t.chip, t.label, { TAB_HELP[t.name] }, nil, { hint = "Click to open it" })
    end
    t.chip:SetWidth(w)
    t.chip:ClearAllPoints()
    t.chip:SetPoint("TOPLEFT", board, "TOPLEFT", x, -4 - B.REPORT_HEADER)
    setPicked(t.chip, t.name == current)
    x = x + w + 4
  end
end

local function refreshTab(t)
  if not (t and t.page and t.refresh) then return end
  t.refreshes = t.refreshes + 1
  local ok, err = pcall(t.refresh, t.page)
  if not ok then
    t.err = tostring(err)
    HPI.hookErrors = HPI.hookErrors or {}; HPI.hookErrors["tab:" .. t.name] = t.err
    if HPI.CaptureError then pcall(HPI.CaptureError, "tab " .. t.name, err) end
  end
end

local function pageOf(t)
  if t.page then return t.page end
  local pg = CreateFrame("Frame", nil, board)
  pg:SetPoint("TOPLEFT", board, "TOPLEFT", 0, -B.REPORT_HEADER)
  pg:SetSize(B.W, B.H)
  t.page = pg
  t.builds = t.builds + 1
  local ok, err = pcall(t.build, pg)
  if not ok then
    t.err = tostring(err)
    HPI.hookErrors = HPI.hookErrors or {}; HPI.hookErrors["tab:" .. t.name] = t.err
    if HPI.CaptureError then pcall(HPI.CaptureError, "tab " .. t.name, err) end
  end
  return pg
end


function HPI.WindowTab(name)
  if not board then return false end
  local want
  for _, t in ipairs(TABS) do if t.name == name then want = t end end
  want = want or TABS[1]
  if not want then return false end
  current = want.name
  bdb().main = current
  for _, t in ipairs(TABS) do
    if t == want then pageOf(t):Show() elseif t.page then t.page:Hide() end
    if t.chip then setPicked(t.chip, t == want) end
  end
  refreshTab(want)
  return true
end


local function ownOpts()
  local key = HPI.OwnKey and HPI.OwnKey()
  if not key then return nil end
  if not inCombat() or not ownCache then
    local rec = HPI.OwnRecord and HPI.OwnRecord()
    local card = HPI.OwnCard and HPI.OwnCard()
    local g = HPI.Plain and HPI.Plain(HPI.Safe(GetGuildInfo, "player"), "string") or nil
    ownCache = { key = key, keys = HPI.OwnKeys and HPI.OwnKeys() or nil, rec = rec, card = card,
      guild = g ~= "" and g or nil, guid = HPI.PlayerGUID and HPI.PlayerGUID() or nil,
      class = type(rec) == "table" and rec.class or nil }
  end
  return ownCache
end
HPI.BoardOwnOpts = ownOpts

local paint


local function visibleRows() return S.guild and (B.ROWS - B.GSTRIP_ROWS) or B.ROWS end
local function listTop() return B.LIST_TOP + (S.guild and B.GSTRIP or 0) end

local function buildList()
  lastBuild, pending = HPI.Clock(), false
  local opts = { tab = S.tab, class = S.class, spec = S.spec, guildOnly = S.guildOnly, topLevelOnly = S.topLevelOnly,
    search = S.search ~= "" and S.search or nil, own = ownOpts(), guild = S.guild,
    minLevel = S.lowLevels and 0 or nil }
  if S.tab == "recent" and HPI.BoardRecentSince then opts.since = HPI.BoardRecentSince(S.recentWithin, HPI.Now()) end
  local rows, meta
  if type(HPI.BoardRows) == "function" then
    local ok, r, m = pcall(HPI.BoardRows, HPI.db, opts)
    if ok and type(r) == "table" then rows, meta = r, m end
  end
  S.rows, S.meta = rows or {}, type(meta) == "table" and meta or { total = 0, shown = 0 }
  S.ownIdx = nil
  for i, r in ipairs(S.rows) do if type(r) == "table" and r.self and not r.otherSpec then S.ownIdx = i; break end end
  local maxOff = math.max(0, #S.rows - visibleRows())
  if S.offset > maxOff then S.offset = maxOff end
  if S.offset < 0 then S.offset = 0 end
  paint()
end

local function paintRow(f, row, now)
  if not row then f:Hide(); return end
  local c = HPI.BoardCells(row, S.tab, now, (S.tab == "week" or S.tab == "alltime") and S.class == nil)
  f.cells.rank:SetText(hex(c.rank, c.rankHex))
  f.cells.move:SetText(c.move ~= "" and hex(c.move, c.moveHex) or "")
  f.cells.name:SetText(c.name)
  f.cells.guild:SetText(c.guild ~= "" and hex(c.guild, c.guildHex or GREY) or "")
  f.cells.spec:SetText(hex(c.spec, c.specHex))
  f.cells.level:SetText(hex(c.level, WHITE))
  f.cells.ilvl:SetText(hex(c.ilvl, WHITE))
  f.cells.points:SetText(hex(c.points, c.pointsHex or WHITE))
  f.cells.stars:SetText(c.stars ~= "" and hex(c.stars, GOLD) or "")
  f.cells.ench:SetText(hex(c.ench, c.enchHex))
  f.cells.delta:SetText(c.delta ~= "" and hex(c.delta, c.deltaHex) or "")
  f.cells.seenin:SetText(c.seenIn ~= "" and hex(c.seenIn, GREY) or "")
  if c.shared then f.mark:Show() else f.mark:Hide() end
  if row.self then f.own:Show() else f.own:Hide() end
  f.data = row
  f.by = c.by or false
  f.shareText = c.shareText or false
  f.starsText = c.starsText or false
  f.seenTip, f.inspectedText, f.readingText = c.seenTip or false, c.inspectedText or false, c.readingText or false
  f.rawScoreText = c.rawScoreText or false
  f.seenByTip = c.seenByTip or false
  f:Show()
end


local function layoutList()
  if not board then return end
  local top, n = listTop(), visibleRows()
  for col, h in pairs(board.heads) do
    local c
    for _, cc in ipairs(B.COLS) do if cc.key == col then c = cc end end
    h:ClearAllPoints(); h:SetPoint("TOPLEFT", board.playersPage, "TOPLEFT", B.ROW_X + c.x, -top + 16)
  end
  for i, f in ipairs(board.rows) do
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", board.playersPage, "TOPLEFT", B.ROW_X, -top - (i - 1) * B.ROW_H)
  end
  local pinY = -top - n * B.ROW_H - 3
  board.pinned:ClearAllPoints(); board.pinned:SetPoint("TOPLEFT", board.playersPage, "TOPLEFT", B.ROW_X, pinY)
  board.pinLine:ClearAllPoints()
  board.pinLine:SetPoint("TOPLEFT", board.playersPage, "TOPLEFT", 8, pinY + 2)
  board.pinLine:SetPoint("TOPRIGHT", board.playersPage, "TOPRIGHT", -8, pinY + 2)
  board.scroll:ClearAllPoints()
  board.scroll:SetPoint("TOPLEFT", board.playersPage, "TOPLEFT", B.ROW_X + B.ROW_W + 4, -top)
  board.scroll:SetSize(10, n * B.ROW_H)
  if S.guild then
    board.gstrip:Show()
    board.guildChip.label:SetText("Guild: " .. S.guild .. "   x")
    board.guildChip:Show()
    if HPI.GuildStripPaint then pcall(HPI.GuildStripPaint, board.gstrip, S.guild) end
  else
    board.gstrip:Hide(); board.guildChip:Hide()
  end
end

paint = function()
  if not board then return end
  local now = HPI.Now()
  local n = visibleRows()
  for i, f in ipairs(board.rows) do
    f.data = false
    if i <= n then paintRow(f, S.rows[S.offset + i], now) else f:Hide() end
  end
  local oi = S.ownIdx
  if oi and (oi <= S.offset or oi > S.offset + n) then paintRow(board.pinned, S.rows[oi], now)
  else board.pinned:Hide() end
  if #S.rows == 0 then
    board.empty:SetText(HPI.BoardEmptyText(S.tab, S.meta))
    board.empty:Show()
  else board.empty:Hide() end
  local m = S.meta
  local foot = "Showing " .. tostring(plainNum(m.shown) and m.shown or #S.rows) .. " of " ..
    tostring(plainNum(m.total) and m.total or #S.rows) .. " players"
  if plainNum(m.ownRank) then foot = foot .. ". You are " .. HPI.Ordinal(m.ownRank) .. (m.ownWords and " of " .. m.ownWords or "") end

  local low = plainNum(m.lowHidden) and m.lowHidden or 0
  local waits = HPI.ScoresWaitingText and HPI.ScoresWaitingText()
  if waits then
    foot = foot .. ". " .. waits
  else
    if plainNum(m.about) and m.about > 0 then foot = foot .. ". ~" .. m.about .. " still reading gear" end
    local left = HPI.RebuildStatus and HPI.RebuildStatus()
    if plainNum(left) and left > 0 then foot = foot .. " (" .. left .. " to go)" end
  end
  board.footer:SetText(foot)
  if board.lowChip then
    HPI.UIShowIf(board.lowChip, low > 0 or S.lowLevels)
    board.lowChip.label:SetText(S.lowLevels and "Hide under " .. tostring(HPI.BOARD_MIN_LEVEL or 10) or
      "Show " .. low .. " under " .. tostring(HPI.BOARD_MIN_LEVEL or 10))
    setPicked(board.lowChip, S.lowLevels)
  end
  local maxOff = math.max(0, #S.rows - n)
  board.scroll.max = maxOff
  pcall(board.scroll.SetMinMaxValues, board.scroll, 0, maxOff)
  board.scroll.painting = true
  pcall(board.scroll.SetValue, board.scroll, S.offset)
  board.scroll.painting = false
  if maxOff > 0 then board.scroll:Show() else board.scroll:Hide() end
end

local function scrollTo(off)
  local maxOff = math.max(0, #S.rows - visibleRows())
  off = math.max(0, math.min(maxOff, math.floor(off + 0.5)))
  if off == S.offset then return end
  S.offset = off
  paint()
end


local function paintControls()
  if not board or not board.classButtons then return end
  for _, cb in ipairs(board.classButtons) do
    local on = (cb.class == false and S.class == nil) or cb.class == S.class
    if cb.icon then cb.icon:SetAlpha(on and 1 or 0.45) end
    if on then cb.ring:Show() else cb.ring:Hide() end
    if cb.label then setPicked(cb, on) end
  end
  local cls = S.class and HPI.Rubric and HPI.Rubric.classes and HPI.Rubric.classes[S.class]
  local specs = cls and cls.tree_order or {}
  if S.class == "DRUID" and HPI.WEIGHTS and HPI.WEIGHTS.DRUID and HPI.WEIGHTS.DRUID.Bear then
    specs = { specs[1], specs[2], specs[3], "Bear" }
  end
  local cx, four, WIDE = 290 + 30 + 2, specs[4] ~= nil, { 50, 40, 44, 38 }
  for i, b in ipairs(board.specChips) do
    if i > 1 then
      local w = four and WIDE[i - 1] or 58
      b:SetWidth(w); b:ClearAllPoints(); b:SetPoint("TOPLEFT", board.page or b:GetParent(), "TOPLEFT", cx, -38)
      cx = cx + w + 2
    end
    if not S.class then b:Hide()
    elseif i == 1 then b.spec = false; b:Show(); setPicked(b, S.spec == nil)
    else
      local sp = specs[i - 1]
      if sp then
        b.spec = sp
        b.label:SetText(HPI.SpecShort(S.class, sp))
        b:Show()
        setPicked(b, S.spec == sp)
      else b:Hide() end
    end
  end
  setPicked(board.guild, S.guildOnly)
  setPicked(board.top, S.topLevelOnly)
  local prog = S.tab == "week" or S.tab == "alltime"
  setPicked(board.tabs.points, S.tab == "points")
  setPicked(board.tabs.ilvl, S.tab == "ilvl")
  setPicked(board.tabs.progress, prog)
  if prog then
    board.tabs.week:Show(); board.tabs.alltime:Show()
    setPicked(board.tabs.week, S.tab == "week")
    setPicked(board.tabs.alltime, S.tab == "alltime")
  else board.tabs.week:Hide(); board.tabs.alltime:Hide() end
  board.heads.delta:SetText(S.tab == "alltime" and "All time" or "Week")
  if board.tabs.recent then
    setPicked(board.tabs.recent, S.tab == "recent")
    for _, k in ipairs({ "hour", "today" }) do
      local b = board.tabs["recent_" .. k]
      if S.tab == "recent" then b:Show(); setPicked(b, S.recentWithin == k) else b:Hide() end
    end
  end
end

local function changed()
  local d = bdb()
  d.tab, d.class = S.tab, S.class or false
  S.offset = 0
  paintControls()
  layoutList()
  buildList()
end

local function rowTooltip(f)
  local row = f.data
  if type(row) ~= "table" or not GameTooltip then return end
  pcall(function()
    GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(HPI.BoardColorName(row.name or "?", row.class))
    if type(row.guild) == "string" then GameTooltip:AddLine("<" .. row.guild .. ">", 0.6, 0.85, 0.6) end
    local lvl = plainNum(row.level) and ("Level " .. row.level .. " ") or ""
    GameTooltip:AddLine(lvl .. HPI.SpecLabel(row.class, row.spec), 0.9, 0.9, 0.9)
    if row.listed then
      local okd, day = pcall(HPI.DayText, row.t)
      local when = okd and type(day) == "string" and day ~= "?" and day or nil
      GameTooltip:AddLine((row.listSrc == "wire" and "From a guild member's board" or "From the player list") ..
        (when and (", read " .. when) or "") .. ". No gear seen yet: inspect or sync.", 0.75, 0.75, 0.8)
    end
    if row.otherSpec then
      local okd, day = pcall(HPI.DayText, row.specT)
      local when = okd and type(day) == "string" and day ~= "" and day ~= "?" and day or nil
      GameTooltip:AddLine("Their numbers as " .. HPI.SpecLabel(row.class, row.spec) .. (when and (", read " .. when) or "") ..
        "; they play another spec now", 0.75, 0.75, 0.8)
    end
    local mv = tonumber(row.rkMove)
    if mv and mv ~= 0 then
      GameTooltip:AddLine("Rank " .. (mv > 0 and "up " or "down ") .. math.abs(mv) .. " since a week back",
        mv > 0 and 0.25 or 1, mv > 0 and 0.75 or 0.25, 0.25)
    end
    if f.starsText then GameTooltip:AddLine("Your stars: " .. f.starsText, 1, 0.82, 0) end

    if f.seenTip then GameTooltip:AddLine(f.seenTip, 0.8, 0.8, 0.82) end
    if f.seenByTip then GameTooltip:AddLine(f.seenByTip, 0.8, 0.8, 0.82) end

    if HPI.BoardTrendTips then
      local ok, tips = pcall(HPI.BoardTrendTips, row, HPI.Now and HPI.Now() or nil)
      if ok and type(tips) == "table" then
        for _, t in ipairs(tips) do GameTooltip:AddLine(t, 0.8, 0.8, 0.82) end
      end
    end
    if f.inspectedText then GameTooltip:AddLine(f.inspectedText, 0.8, 0.8, 0.82) end
    if f.readingText then GameTooltip:AddLine(f.readingText, 0.75, 0.75, 0.8) end
    if f.rawScoreText then GameTooltip:AddLine(f.rawScoreText, 0.75, 0.75, 0.8) end
    if f.shareText then GameTooltip:AddLine(f.shareText, B.SHARED[1], B.SHARED[2], B.SHARED[3]) end
    GameTooltip:AddLine("Click to see their card", 0.55, 0.55, 0.58)
    GameTooltip:Show()
  end)
end




B.ROW_HL = { 1, 0.82, 0, 0.16 }
B.ROW_CURSOR = "PICKUP_CURSOR"
function HPI.BoardRowClick(row)
  if type(row) ~= "table" or type(row.key) ~= "string" then return false end
  local okO, opened = false, false
  if HPI.SheetOpen then okO, opened = pcall(HPI.SheetOpen, row.key) end
  if not (okO and opened) and HPI.SheetOpenBoardRow then okO, opened = pcall(HPI.SheetOpenBoardRow, row) end
  if not (okO and opened) and HPI.Probe then
    pcall(HPI.Probe, "boardRowClick", "no card opened: " .. tostring(okO and "not known" or opened), true)
  end
  return okO and opened == true
end
local cursorOn = false
local function rowCursor(on)
  if on == cursorOn or type(SetCursor) ~= "function" then return end
  cursorOn = on
  pcall(SetCursor, on and B.ROW_CURSOR or nil)
end

local function makeRow(parent, i, y)
  local f = CreateFrame("Button", nil, parent)
  f.pi7row = true
  f:SetSize(B.ROW_W, B.ROW_H)
  f:SetPoint("TOPLEFT", parent, "TOPLEFT", B.ROW_X, y)
  f.stripe = solid(f:CreateTexture(nil, "BACKGROUND"), B.STRIPE)
  f.stripe:SetAllPoints(f)
  if i and i % 2 == 1 then f.stripe:Hide() end
  f.own = solid(f:CreateTexture(nil, "BORDER"), B.OWN)
  f.own:SetAllPoints(f)
  f.own:Hide()
  f.cells = {}
  for _, col in ipairs(B.COLS) do
    local c = fs(f, "GameFontHighlightSmall", col.justify)
    c:SetPoint("LEFT", f, "LEFT", col.x, 0)
    c:SetWidth(col.w)
    f.cells[col.key] = c
  end
  f.mark = solid(f:CreateTexture(nil, "ARTWORK"), B.SHARED)
  f.mark:SetSize(5, 5)
  f.mark:SetPoint("LEFT", f, "LEFT", B.MARK_X, 0)
  f.mark:Hide()
  f.data, f.by, f.shareText = false, false, false
  f.seenTip, f.inspectedText, f.readingText = false, false, false
  f.seenByTip = false


  f:SetScript("OnClick", function(self) HPI.BoardRowClick(self.data) end)
  f:SetScript("OnEnter", rowTooltip)
  f:SetScript("OnLeave", function() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end)

  hover(f, nil, nil, nil, { brighten = f.cells.name })

  f.rowHL = solid(f:CreateTexture(nil, "HIGHLIGHT"), B.ROW_HL)
  f.rowHL:SetAllPoints(f)
  f:HookScript("OnEnter", function() rowCursor(true) end)
  f:HookScript("OnLeave", function() rowCursor(false) end)
  f:HookScript("OnHide", function() rowCursor(false) end)
  return f
end


HEAD_HELP = {
  rank = { "Place", "Their place in this list." },
  move = { "Move", "Places up or down since a week back." },
  name = { "Name", "Their name in class colour. A small blue dot: their card was shared with you." },
  guild = { "Guild", "Their guild." },
  spec = { "Spec", "Their spec." },
  level = { "Level", "Their level." },
  ilvl = { "Item level", "The average item level of their gear." },
  points = { HPI.BRAND, "The score of their gear for their spec. Higher is better." },
  stars = { "Stars", "The stars you gave them." },
  ench = { "Enchanted", "How many of their items carry an enchant." },
  delta = { "Week", "How much they gained over the week (or all time)." },
  seen = { "Seen", "How long ago you last saw them." },
  seenin = { "Last seen at", "Where and how long ago they were last seen: by you, or by whoever shared their card. " ..
    "Hover a row for the subzone and who saw them." },
}
local function buildPlayers(pg)
  local f = board
  f.playersPage = pg

  f.classButtons = {}
  local all = chip(pg, "All", 32, 24, nil)
  all.class, all.icon = false, false
  all.ring = all.edge
  all:SetPoint("TOPLEFT", pg, "TOPLEFT", 10, -36)
  all:SetScript("OnClick", function() S.class, S.spec = nil, nil; changed() end)
  hover(all, "All classes", { "Shows players of every class." }, nil, { hint = "Click to show them" })
  f.classButtons[1] = all
  for i, cls in ipairs(B.CLASSES) do
    local b = CreateFrame("Button", nil, pg)
    b:SetSize(24, 24)
    b:SetPoint("TOPLEFT", pg, "TOPLEFT", 48 + (i - 1) * 26, -36)
    b.class, b.label = cls, false
    b.ring = solid(b:CreateTexture(nil, "BACKGROUND"), { 1, 0.82, 0, 1 })
    b.ring:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
    b.ring:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
    b.ring:Hide()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints(b)
    HPI.ClassIcon(b.icon, cls)
    b:SetScript("OnClick", function() S.class, S.spec = cls, nil; changed() end)
    hover(b, function() return HPI.BoardColorName(HPI.ClassText(cls), cls) end, function()
      local n = S.meta and type(S.meta.classes) == "table" and S.meta.classes[cls]
      return { { (plainNum(n) and n or 0) .. " stored", 0.8, 0.8, 0.8 } }
    end, nil, { hint = "Click to show only them", anchor = "ANCHOR_BOTTOM" })
    f.classButtons[#f.classButtons + 1] = b
  end

  f.specChips = {}
  local sx = 290
  for i = 1, 5 do
    local w = i == 1 and 30 or 58
    local b = chip(pg, i == 1 and "All" or "", w, 20, nil)
    b.spec = false
    b:SetPoint("TOPLEFT", pg, "TOPLEFT", sx, -38)
    b:SetScript("OnClick", function(self) S.spec = self.spec or nil; changed() end)
    hover(b, function(self)
      local sp = rawget(self, "spec")
      return sp and HPI.SpecLabel(S.class, sp) or "All specs"
    end, function(self)
      return { rawget(self, "spec") and "Shows only this spec." or "Shows every spec of the class." }
    end, nil, { hint = "Click to pick it" })
    sx = sx + w + 2
    f.specChips[i] = b
  end
  f.guild = chip(pg, "Guild", 48, 20, function() S.guildOnly = not S.guildOnly; changed() end)
  f.guild:SetPoint("TOPLEFT", pg, "TOPLEFT", 506, -38)
  f.top = chip(pg, "Level 60", 62, 20, function() S.topLevelOnly = not S.topLevelOnly; changed() end)
  f.top:SetPoint("TOPLEFT", pg, "TOPLEFT", 558, -38)
  hover(f.guild, "Guild only", { "Shows only players in your guild." }, nil, { hint = "Click to turn it on or off" })
  hover(f.top, "Level 60", { "Shows only level 60 players." }, nil, { hint = "Click to turn it on or off" })
  local search = CreateFrame("EditBox", nil, pg, "InputBoxTemplate")
  search:SetSize(134, 20)
  search:SetPoint("TOPLEFT", pg, "TOPLEFT", 632, -38)
  search:SetAutoFocus(false)
  search:SetMaxLetters(24)
  search.hint = fs(search, "GameFontDisableSmall")
  search.hint:SetPoint("LEFT", search, "LEFT", 2, 0)
  search.hint:SetText("Search names, guilds")
  search:SetScript("OnTextChanged", function(self)
    local t = self:GetText()
    S.search = type(t) == "string" and t or ""
    if S.search == "" then self.hint:Show() else self.hint:Hide() end
    S.offset = 0
    HPI.BoardRefresh(true)
  end)
  search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  f.search = search
  hover(search, "Search", { "Type part of a name or a guild to find them." }, nil, { hint = "Click to type" })


  f.tabs = {}
  f.tabs.points = chip(pg, HPI.BRAND, 96, 22, function() S.tab = "points"; changed() end)
  f.tabs.points:SetPoint("TOPLEFT", pg, "TOPLEFT", 10, -66)
  f.tabs.ilvl = chip(pg, "Item level", 90, 22, function() S.tab = "ilvl"; changed() end)
  f.tabs.ilvl:SetPoint("TOPLEFT", pg, "TOPLEFT", 110, -66)
  f.tabs.progress = chip(pg, "Most progressed", 128, 22, function()
    if S.tab ~= "week" and S.tab ~= "alltime" then S.tab = (bdb().prog == "alltime") and "alltime" or "week" end
    changed()
  end)
  f.tabs.progress:SetPoint("TOPLEFT", pg, "TOPLEFT", 204, -66)
  f.tabs.week = chip(pg, "Week", 52, 18, function() S.tab = "week"; bdb().prog = "week"; changed() end)
  f.tabs.week:SetPoint("TOPLEFT", pg, "TOPLEFT", 342, -68)
  f.tabs.alltime = chip(pg, "All time", 66, 18, function() S.tab = "alltime"; bdb().prog = "alltime"; changed() end)
  f.tabs.alltime:SetPoint("TOPLEFT", pg, "TOPLEFT", 396, -68)


  f.tabs.recent = chip(pg, "Recent", 66, 22, function() S.tab = "recent"; changed() end)
  f.tabs.recent:SetPoint("TOPLEFT", pg, "TOPLEFT", 466, -66)
  local function within(k) return function() S.recentWithin = S.recentWithin ~= k and k or nil; bdb().recent = S.recentWithin or false; changed() end end
  f.tabs.recent_hour = chip(pg, "Last hour", 70, 18, within("hour"))
  f.tabs.recent_hour:SetPoint("TOPLEFT", pg, "TOPLEFT", 538, -68)
  f.tabs.recent_today = chip(pg, "Today", 52, 18, within("today"))
  f.tabs.recent_today:SetPoint("TOPLEFT", pg, "TOPLEFT", 612, -68)
  f.tabs.recent_hour:Hide(); f.tabs.recent_today:Hide()
  hover(f.tabs.recent, "Recent", { "Players by when you last saw them, newest first: when, where, their " .. HPI.BRAND ..
    ", item level and spec." }, nil, { hint = "Click to show them" })
  hover(f.tabs.recent_hour, "Last hour", { "Only players seen in the last hour." }, nil, { hint = "Click to turn it on or off", glow = false })
  hover(f.tabs.recent_today, "Today", { "Only players seen today." }, nil, { hint = "Click to turn it on or off", glow = false })

  f.guildChip = chip(pg, "", 250, 20, function() HPI.BoardOpenGuild(nil) end)
  f.guildChip:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -12, -67)
  setPicked(f.guildChip, true)
  f.guildChip:Hide()
  hover(f.tabs.points, HPI.BRAND, { "Ranks players by " .. HPI.BRAND .. ", the score of their gear for their spec." }, nil,
    { hint = "Click to rank by it" })
  hover(f.tabs.ilvl, "Item level", { "Ranks players by the average item level of their gear." }, nil,
    { hint = "Click to rank by it" })
  hover(f.tabs.progress, "Most progressed", { "Ranks players by how much their gear improved." }, nil,
    { hint = "Click to rank by it" })
  hover(f.tabs.week, "Week", { "Progress in the last 7 days." }, nil, { hint = "Click to pick it" })
  hover(f.tabs.alltime, "All time", { "Progress since you first saw them." }, nil, { hint = "Click to pick it" })
  hover(f.guildChip, "Open guild", { "The list shows only this guild." }, nil, { hint = "Click to show everyone again" })
  local tabLine = solid(pg:CreateTexture(nil, "ARTWORK"), B.LINE)
  tabLine:SetPoint("TOPLEFT", pg, "TOPLEFT", 8, -88)
  tabLine:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -8, -88)
  tabLine:SetHeight(1)
  f.gstrip = CreateFrame("Frame", nil, pg)
  f.gstrip:SetPoint("TOPLEFT", pg, "TOPLEFT", 8, -92)
  f.gstrip:SetSize(B.ROW_W + 10, B.GSTRIP - 6)
  f.gstrip:Hide()


  f.heads, f.headHover = {}, {}
  for _, col in ipairs(B.COLS) do
    local h = fs(pg, "GameFontNormalSmall", col.justify)
    h:SetPoint("TOPLEFT", pg, "TOPLEFT", B.ROW_X + col.x, -94)
    h:SetWidth(col.w)
    h:SetText(col.head)
    f.heads[col.key] = h

    local hh = CreateFrame("Frame", nil, pg)
    hh:SetSize(col.w, 14)
    hh:SetPoint("TOPLEFT", pg, "TOPLEFT", B.ROW_X + col.x, -92)
    hover(hh, HEAD_HELP[col.key][1], { HEAD_HELP[col.key][2] }, nil, { hint = false, brighten = h,
      anchor = "ANCHOR_BOTTOM" })
    f.headHover[col.key] = hh
  end


  f.rows = {}
  for i = 1, B.ROWS do f.rows[i] = makeRow(pg, i, -B.LIST_TOP - (i - 1) * B.ROW_H) end
  local pinY = -B.LIST_TOP - B.ROWS * B.ROW_H - 3
  f.pinLine = solid(pg:CreateTexture(nil, "ARTWORK"), B.LINE)
  f.pinLine:SetPoint("TOPLEFT", pg, "TOPLEFT", 8, pinY + 2)
  f.pinLine:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -8, pinY + 2)
  f.pinLine:SetHeight(1)
  f.pinned = makeRow(pg, 0, pinY)
  f.pinned:Hide()
  f.empty = fs(pg, "GameFontHighlight", "CENTER")
  f.empty:SetPoint("TOP", pg, "TOP", 0, -200)
  f.empty:SetWidth(B.W - 80)
  f.empty:SetTextColor(0.6, 0.6, 0.62)
  f.empty:Hide()
  f.footer = fs(pg, "GameFontDisableSmall", "LEFT")
  f.footer:SetPoint("BOTTOMLEFT", pg, "BOTTOMLEFT", 12, 5)
  f.footer:SetWidth(B.W - 12 - 190 - 118 - 8) -- up to the "Show under 10" button, never beneath it
  f.hint = fs(pg, "GameFontDisableSmall", "RIGHT")
  f.hint:SetPoint("BOTTOMRIGHT", pg, "BOTTOMRIGHT", -12, 5)
  f.hint:SetText("Click a player to see their card")

  f.lowChip = chip(pg, "Show under 10", 118, 16, function()
    S.lowLevels = not S.lowLevels
    bdb().lowLevels = S.lowLevels
    S.offset = 0
    buildList()
  end)
  f.lowChip:SetPoint("BOTTOMRIGHT", pg, "BOTTOMRIGHT", -190, 3)
  f.lowChip:Hide()
  hover(f.lowChip, "Players under level 10", { "Low-level characters (bank and mail alts) are left out of the list.",
    "Click to show them, click again to hide them." }, nil, { hint = false })


  local sc = CreateFrame("Slider", nil, pg)
  sc:SetPoint("TOPLEFT", pg, "TOPLEFT", B.ROW_X + B.ROW_W + 4, -B.LIST_TOP)
  sc:SetSize(10, B.ROWS * B.ROW_H)
  pcall(sc.SetOrientation, sc, "VERTICAL")
  pcall(sc.SetValueStep, sc, 1)
  sc.track = solid(sc:CreateTexture(nil, "BACKGROUND"), { 0, 0, 0, 0.5 })
  sc.track:SetAllPoints(sc)
  sc.thumb = solid(sc:CreateTexture(nil, "OVERLAY"), { B.EDGE[1], B.EDGE[2], B.EDGE[3], 0.9 })
  sc.thumb:SetSize(10, 28)
  pcall(sc.SetThumbTexture, sc, sc.thumb)
  sc.max, sc.painting = 0, false
  sc:SetScript("OnValueChanged", function(self, v)
    if self.painting or not plainNum(v) then return end
    scrollTo(v)
  end)
  f.scroll = sc
  hover(sc, "Scroll", { "Drag it, or turn the mouse wheel over the list." }, nil, { glow = false })
  pg.wheel = function(delta) scrollTo(S.offset - delta * B.WHEEL) end
  layoutList()
end

HPI.WindowAddTab("players", buildPlayers, function() paintControls(); layoutList(); buildList() end,
  { label = "Players", order = 10 })

HPI.WindowAddTab("settings", function(pg) if HPI.SettingsBuild then HPI.SettingsBuild(pg) end end,
  function(pg) if HPI.SettingsRefresh then HPI.SettingsRefresh(pg) end end, { label = "Settings", order = 90 })


local function savePos(f)
  pcall(f.StopMovingOrSizing, f)
  local ok, point, _, rel, x, y = pcall(f.GetPoint, f)
  if ok and type(point) == "string" and plainNum(x) and plainNum(y) then
    local d = bdb()
    d.point, d.rel, d.x, d.y = point, type(rel) == "string" and rel or point, x, y
  end
end

local function create()
  local f = CreateFrame("Frame", HPI.WINDOW_NAME, UIParent, "BackdropTemplate")
  board = f
  f:SetSize(B.W, B.H + B.REPORT_HEADER)
  f:SetFrameStrata("DIALOG")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetClampedToScreen(true)
  f:SetScript("OnDragStart", function(self) pcall(self.StartMoving, self) end)
  f:SetScript("OnDragStop", savePos)
  if f.SetBackdrop then
    pcall(f.SetBackdrop, f, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8",
      edgeSize = 1 })
    pcall(f.SetBackdropColor, f, B.PANEL[1], B.PANEL[2], B.PANEL[3], B.PANEL[4])
    pcall(f.SetBackdropBorderColor, f, B.EDGE[1], B.EDGE[2], B.EDGE[3], B.EDGE[4])
  end
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, HPI.WINDOW_NAME) end

  local band = solid(f:CreateTexture(nil, "BORDER"), B.BAND)
  band:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
  band:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
  band:SetHeight(B.TITLE_H)
  local bandLine = solid(f:CreateTexture(nil, "ARTWORK"), B.LINE)
  bandLine:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -B.TITLE_H - 1)
  bandLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -B.TITLE_H - 1)
  bandLine:SetHeight(1)
  f.title = fs(f, "GameFontNormalLarge", "LEFT")
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -7)
  f.title:SetText(hex(HPI.BRAND, GOLD))
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 1)
  f.close = close
  f.feedback = chip(f, "Feedback / Bug", 110, 20, function() HPI.FeedbackOpen("bug") end)
  f.feedback:SetPoint("TOPRIGHT", f, "TOPLEFT", B.W - 34, -4)
  hover(f.feedback, "Report a bug", { "Write a report, copy it, then paste it on the page. Nothing is sent automatically." })
  hover(close, "Close", { "Closes the window. Escape closes it too." }, nil, { glow = false })

  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, delta)
    if not plainNum(delta) then return end
    for _, t in ipairs(TABS) do
      if t.name == current and t.page and type(rawget(t.page, "wheel")) == "function" then pcall(t.page.wheel, delta) end
    end
  end)
  f:SetScript("OnHide", function() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end)
  layoutChips()

  local d = bdb()
  if d.tab == "points" or d.tab == "ilvl" or d.tab == "week" or d.tab == "alltime" or d.tab == "recent" then S.tab = d.tab end
  if d.recent == "hour" or d.recent == "today" then S.recentWithin = d.recent end
  if d.class == false then S.class = nil
  elseif type(d.class) == "string" and CLASS_COORDS[d.class] then S.class = d.class
  else
    local _, mine = HPI.Safe(UnitClass, "player")
    S.class = CLASS_COORDS[mine] and mine or nil
  end
  S.lowLevels = d.lowLevels == true
  f:Hide()
end

local function place()
  local d = bdb()
  board:ClearAllPoints()
  if type(d.point) == "string" and plainNum(d.x) and plainNum(d.y) then
    board:SetPoint(d.point, UIParent, type(d.rel) == "string" and d.rel or d.point, d.x, d.y)
  else
    board:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  end
end


function HPI.WindowEnsure()
  if not HPI.db then return nil end
  if not board then create() end
  return board
end


function HPI.WindowLayout()
  if not board then return end
  local SH = HPI.SHEET
  local card = SH and HPI.SheetPaneShown and HPI.SheetPaneShown()
  board:SetSize(B.W + (card and SH.W or 0), math.max(B.H + B.REPORT_HEADER, card and SH.H or 0))

  if board.close then
    local ok, lv = pcall(board.GetFrameLevel, board)
    pcall(board.close.SetFrameLevel, board.close, (ok and plainNum(lv) and lv or 1) + 20)
  end
end


function HPI.WindowShow(tab)
  if not HPI.WindowEnsure() then return nil end

  if HPI.RebuildPartials then pcall(HPI.RebuildPartials, "board") end
  if not board:IsShown() then place(); board:Show() end
  HPI.WindowLayout()
  HPI.WindowTab(tab or bdb().main or "players")
  if HPI.InfoHint then pcall(HPI.InfoHint, board) end
  return board
end

function HPI.WindowHide() if board then board:Hide() end end
function HPI.WindowFrame() return board end
function HPI.WindowShown() return board ~= nil and board:IsShown() end


function HPI.BoardToggle(tab)
  if not HPI.db then return end
  if board and board:IsShown() and not tab then board:Hide(); return end
  HPI.WindowShow(tab)
end


function HPI.BoardOpenGuild(guild)
  S.guild = type(guild) == "string" and guild ~= "" and guild or nil
  S.offset = 0
  if not HPI.WindowShown() or current ~= "players" then HPI.WindowShow("players") else changed() end
end
function HPI.BoardGuild() return S.guild end


local rebuildCost, pendingQuick = 0, false
local function rebuildNow()
  if current == "players" then buildList()
  else
    lastBuild = HPI.Clock()
    for _, t in ipairs(TABS) do if t.name == current then refreshTab(t) end end
  end
end
local function rebuild()
  local clk = type(debugprofilestop) == "function" and debugprofilestop or nil
  local t0 = clk and clk()
  rebuildNow()
  rebuildCost = clk and (clk() - t0) / 1000 or 0
end
function HPI.BoardRefresh(quick)
  if not board or not board:IsShown() then return end
  local gap = quick == true and B.REFRESH or math.max(B.REFRESH, math.min(10, rebuildCost * 20))
  local wait = gap - (HPI.Clock() - (lastBuild or -100))
  if wait <= 0 then rebuild(); return end
  if quick == true then
    if pendingQuick then return end
    pendingQuick = true
    return HPI.After(wait, function()
      pendingQuick = false
      if board and board:IsShown() then rebuild() end
    end)
  end
  if pending then return end
  pending = true
  HPI.After(wait, function()
    pending = false
    if board and board:IsShown() then rebuild() end
  end)
end

function HPI.BoardFrame() return board end
function HPI.BoardShown() return board ~= nil and board:IsShown() end
