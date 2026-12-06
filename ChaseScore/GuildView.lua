












local ADDON, HPI = ...

if not HPI.IsForever() then return end

local B = HPI.BOARD
local chip, setPicked, solid, fs = HPI.UIChip, HPI.UIPicked, HPI.UISolid, HPI.UIText
local GOLD, WHITE, GREY, GREEN = B.HEX.GOLD, B.HEX.WHITE, B.HEX.GREY, B.HEX.GREEN
local function hex(text, h) return "|cff" .. h .. tostring(text) .. "|r" end
local function plainNum(v) return type(v) == "number" and v == v end
local function ilvlText(x) return HPI.IlvlText and HPI.IlvlText(x) or string.format("%.1f", x) end
local function thousands(x) return HPI.Thousands and HPI.Thousands(x) or tostring(math.floor(x + 0.5)) end
local function tipHide() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end
local function openCard(key) if type(key) == "string" and HPI.SheetOpen then pcall(HPI.SheetOpen, key) end end
local function own() return HPI.BoardOwnOpts and HPI.BoardOwnOpts() or nil end
local function hover(...) if HPI.Hoverable then return HPI.Hoverable(...) end end
local CARD_HINT = "Click to open their card"


local GV = { ROWS = 24, ROW_H = 16, TOP = 84 }
HPI.GUILDVIEW = GV
GV.COLS = {
  { key = "rank", x = 4, w = 24, justify = "RIGHT", head = "#", sort = nil },
  { key = "guild", x = 34, w = 150, justify = "LEFT", head = "Guild", sort = "name" },
  { key = "seen", x = 188, w = 40, justify = "RIGHT", head = "Seen", sort = "seen" },
  { key = "geared", x = 232, w = 46, justify = "RIGHT", head = "Geared", sort = "geared" },
  { key = "ilvl", x = 282, w = 58, justify = "RIGHT", head = "Item level", sort = "ilvl" },
  { key = "points", x = 344, w = 66, justify = "RIGHT", head = HPI.BRAND, sort = "points" },
  { key = "best", x = 416, w = 118, justify = "LEFT", head = "Best player", sort = "best" },
  { key = "classes", x = 538, w = 62, justify = "LEFT", head = "Classes", sort = nil },
  { key = "week", x = 604, w = 126, justify = "RIGHT", head = "Week", sort = "week" },
}
local G = { sort = "ilvl", top = false, search = "", offset = 0, rows = {}, meta = {} }


local GUILD_HEAD_HELP = { rank = "The guild's place. A place needs 10 players with their gear read.", guild = "The guild's name.",
  seen = "Players of this guild you have seen.", geared = "Players of this guild with their gear read.",
  ilvl = "Average item level of its top 10 level 60s. * = fewer than 10 seen yet.",
  points = "Average " .. HPI.BRAND .. " of its top 10 level 60s. * = fewer than 10 seen yet.",
  best = "Its player with the highest " .. HPI.BRAND .. ".", classes = "Its classes, as a coloured bar.",
  week = "Its item level gain this week (click again for all time)." }
local gpage


function HPI.GuildShortLines(r)
  local out = {}
  if type(r) ~= "table" then return out end
  if r.ilvlShort then out[#out + 1] = "* Item level: only " .. tostring(r.ilvlN) .. " of " .. HPI.GUILD_ILVL_TOP ..
    " level 60s seen (the average of its top " .. HPI.GUILD_ILVL_TOP .. " level 60s once seen)" end
  if r.pointsShort then out[#out + 1] = "* " .. HPI.BRAND .. ": only " .. tostring(r.pointsN) .. " of " .. HPI.GUILD_TOP ..
    " level 60s seen (the average of its top " .. HPI.GUILD_TOP .. "; records need " .. HPI.GUILD_TOP .. ")" end
  return out
end







function HPI.GuildBoardHex(all)
  local list = {}
  for _, r in ipairs(type(all) == "table" and all or {}) do
    if type(r) == "table" and r.rank and type(r.avgPoints) == "number" then list[#list + 1] = r end
  end
  table.sort(list, function(a, b) return (a.avgScoreRaw or a.avgPoints) > (b.avgScoreRaw or b.avgPoints) end)
  local n, out = #list, {}
  for i, r in ipairs(list) do
    local above = i - 1
    while above > 0 and (list[above].avgScoreRaw or list[above].avgPoints) == (r.avgScoreRaw or r.avgPoints) do above = above - 1 end
    local pct = HPI.PercentileOf and HPI.PercentileOf(above + 1, n)
    if pct and HPI.PercentileColor then out[r.guild] = HPI.PercentileColor(pct) end
  end
  return out
end

function HPI.GuildCells(r)
  local c = {}
  r = type(r) == "table" and r or {}
  c.rank = plainNum(r.rank) and tostring(r.rank) or ""
  c.guild = tostring(r.guild or "?")
  c.seen = tostring(r.seen or 0)
  c.geared = tostring(r.geared or 0)
  c.ilvl = plainNum(r.avgIlvl) and ilvlText(r.avgIlvl) or "-"
  c.points = plainNum(r.avgPoints) and ((r.pointsAbout and "~" or "") .. thousands(HPI.CapScore(r.avgPoints))) or "-"

  if r.ilvlShort and c.ilvl ~= "-" then c.ilvl = c.ilvl .. "*" end
  if r.pointsShort and c.points ~= "-" then c.points = c.points .. "*" end
  if r.boardHex then c.guildHex = r.boardHex
  elseif HPI.GuildHex and c.guild ~= "?" then local ok, h = pcall(HPI.GuildHex, r.guild); if ok and h then c.guildHex = h end end
  c.best = r.best and HPI.BoardColorName(r.best.name or "?", r.best.class) or ""

  if r.best and r.best.byIlvl and c.best ~= "" then c.best = c.best .. " |cff8c8c8cby ilvl|r" end
  c.week = HPI.GuildWeekText and HPI.GuildWeekText(r.week) or ""
  return c
end

local function classBar(f, classes)
  local total = 0
  for _, cls in ipairs(B.CLASSES) do total = total + (classes and classes[cls] or 0) end
  local x = 0
  for i, cls in ipairs(B.CLASSES) do
    local seg = f.segs[i]
    local n = classes and classes[cls] or 0
    if n > 0 and total > 0 then
      local w = math.max(1, math.floor(n / total * 60 + 0.5))
      if x + w > 60 then w = 60 - x end
      local h = HPI.BoardClassHex(cls)
      seg:SetColorTexture(tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, 1)
      seg:ClearAllPoints(); seg:SetPoint("LEFT", f, "LEFT", 538 + x, 0); seg:SetSize(math.max(1, w), 8)
      if w > 0 then seg:Show() else seg:Hide() end
      x = x + w
    else seg:Hide() end
  end
end


local function guildTitle(f)
  local r = rawget(f, "data")
  return type(r) == "table" and ("<" .. tostring(r.guild) .. ">") or nil
end
local function guildLines(f)
  local r = rawget(f, "data")
  if type(r) ~= "table" then return {} end
  local out = { { r.seen .. " seen, " .. r.geared .. " with gear", 0.9, 0.9, 0.9 } }
  if plainNum(r.avgIlvl) then out[#out + 1] = "Item level " .. ilvlText(r.avgIlvl) .. ", " .. HPI.BRAND .. " " ..
    (plainNum(r.avgPoints) and ((r.pointsAbout and "about " or "") .. thousands(HPI.CapScore(r.avgPoints))) or "-") .. " on average" end
  for _, l in ipairs(HPI.GuildShortLines(r)) do out[#out + 1] = { l, 0.6, 0.6, 0.62 } end
  local mix = {}
  for _, cls in ipairs(B.CLASSES) do
    local n = r.classes and r.classes[cls]
    if n then mix[#mix + 1] = HPI.BoardColorName(HPI.ClassText(cls), cls) .. " " .. n end
  end
  if mix[1] then out[#out + 1] = { table.concat(mix, ", "), 1, 1, 1 } end
  if r.all and HPI.GuildWeekText then out[#out + 1] = { "All time: " .. HPI.GuildWeekText(r.all), 0.8, 0.8, 0.8 } end
  if not r.rank then out[#out + 1] = { "A place needs 3 players with gear", 0.6, 0.6, 0.62 } end
  return out
end


local valueTextFwd
local counts = { class = {}, spec = {}, at = nil }

local function countCards()
  counts.class, counts.spec = {}, {}
  for _, p in pairs(HPI.db and HPI.db.players or {}) do
    if type(p) == "table" and type(p.pts) == "table" and type(p.class) == "string" then
      counts.class[p.class] = (counts.class[p.class] or 0) + 1
      if type(p.pts.spec) == "string" then
        local k = p.class .. ":" .. p.pts.spec
        counts.spec[k] = (counts.spec[k] or 0) + 1
      end
    end
  end
end
local function recordOf(h, kind)
  local rec = HPI.db and HPI.db.records
  if type(rec) ~= "table" or type(h) ~= "table" then return nil end
  if h.token then
    local c = type(rec.class) == "table" and rec.class[h.class]
    return type(c) == "table" and c[h.token] or nil
  end
  if (kind == "points" or kind == "ilvl") and h.spec then
    local e = type(rec.spec) == "table" and rec.spec[tostring(h.class) .. ":" .. tostring(h.spec)]
    return type(e) == "table" and e[kind] or nil
  end
end
local function fmtKind(kind, v)
  if kind == "ilvl" then return ilvlText(v) end
  if kind == "points" then return thousands(HPI.CapScore(v)) end
  if kind == "stat" then return thousands(v) end
  return valueTextFwd(kind, v)
end


function HPI.RecordTip(h, kind, label)
  if type(h) ~= "table" then return nil, {} end
  local now = HPI.Now and HPI.Now() or 0
  local p = type(h.key) == "string" and HPI.db and HPI.db.players[h.key] or nil
  p = type(p) == "table" and p or nil
  local name = (p and HPI.FullName(p)) or h.name or "?"
  local class = (p and p.class) or h.class
  local out = {}
  if p and type(p.guild) == "string" and p.guild ~= "" then out[#out + 1] = { "<" .. p.guild .. ">", 0.6, 0.85, 0.6 } end
  local pts = p and type(p.pts) == "table" and p.pts or nil
  local spec = (pts and pts.spec) or h.spec
  local lvl = p and plainNum(p.level) and ("Level " .. p.level .. " ") or ""
  out[#out + 1] = { lvl .. (HPI.SpecLabel and HPI.SpecLabel(class, spec) or tostring(class)), 0.9, 0.9, 0.9 }
  if pts and (plainNum(pts.points) or plainNum(pts.ilvl)) then
    local bits = {}
    if plainNum(pts.points) then bits[#bits + 1] = HPI.BRAND .. " " .. thousands(HPI.CapScore(HPI.ScoreRaw(pts))) end
    if plainNum(pts.ilvl) then bits[#bits + 1] = "Item level " .. ilvlText(pts.ilvl) end
    out[#out + 1] = { table.concat(bits, "   "), 1, 1, 1 }
  end
  if plainNum(h.v) then
    local what
    if kind == "stat" or kind == "points" or kind == "ilvl" then what = tostring(label) .. " record " .. fmtKind(kind, h.v)
    else what = tostring(label) .. ": " .. fmtKind(kind, h.v) end
    if plainNum(h.t) then what = what .. ", set " .. HPI.DayText(h.t) .. ", " .. HPI.AgoWords(now - h.t) end
    out[#out + 1] = { what, 1, 0.82, 0 }
  end
  local R = recordOf(h, kind)
  local prev = type(R) == "table" and type(R.prev) == "table" and R.prev or nil
  if prev and plainNum(prev.v) then
    local s = "Was " .. fmtKind(kind, prev.v)
    if type(prev.name) == "string" and prev.name ~= "" then s = s .. ", " .. prev.name end
    if plainNum(prev.t) then s = s .. " (set " .. HPI.AgoWords(now - prev.t) .. ")" end
    out[#out + 1] = { s, 0.7, 0.7, 0.72 }
  end
  local n, who
  if (kind == "points" or kind == "ilvl") and h.spec then
    n = counts.spec[tostring(h.class) .. ":" .. tostring(h.spec)]
    who = HPI.SpecLabel(h.class, h.spec) .. "s"
  elseif kind == "stat" then
    n = counts.class[h.class]
    who = HPI.ClassText(h.class) .. "s"
  end
  if plainNum(n) and n > 0 then out[#out + 1] = { "1st of " .. n .. " " .. who .. " seen", 0.85, 0.85, 0.85 } end
  return HPI.BoardColorName(name, class), out
end


function HPI.RecordBestLink(key, token, class)
  local p = type(key) == "string" and HPI.db and HPI.db.players[key]
  local items = type(p) == "table" and type(p.inspect) == "table" and type(p.inspect.items) == "table" and p.inspect.items
  if not items then return nil end
  local best, bestV
  for slot, it in pairs(items) do
    if type(it) == "table" and type(it.link) == "string" then
      local v
      if token and HPI.ItemStatsFor and HPI.ReadRawStats then
        local st = HPI.ItemStatsFor(it, slot, HPI.ReadRawStats, true)
        if type(st) == "table" then
          if token == "AP_TOTAL" and HPI.ApTotal then v = HPI.ApTotal(class or p.class, st) else v = st[token] end
        end
      elseif not token then v = it.ilvl
      end
      if plainNum(v) and v > 0 and (not bestV or v > bestV or (v == bestV and slot < best.slot)) then
        best, bestV = { link = it.link, slot = slot }, v
      end
    end
  end
  return best and best.link or nil
end

local function linkInChat(link)
  if type(link) ~= "string" then
    if HPI.Print then HPI.Print("No stored item for that yet.") end
    return false
  end
  local ins = HPI.Global and HPI.Global("ChatEdit_InsertLink") or rawget(_G, "ChatEdit_InsertLink")
  if type(ins) == "function" then
    local ok, done = pcall(ins, link)
    if ok and done then return true end
  end
  local open = HPI.Global and HPI.Global("ChatFrame_OpenChat") or rawget(_G, "ChatFrame_OpenChat")
  if type(open) == "function" and pcall(open, link) then return true end
  return false
end
HPI.RecordLinkInChat = linkInChat



local function holderHover(f, getter, opts)
  opts = opts or {}
  return hover(f, function(self)
    local h, kind, label = getter(self)
    local t = h and HPI.RecordTip(h, kind, label)
    return t
  end, function(self)
    local h, kind, label = getter(self)
    local _, l = HPI.RecordTip(h, kind, label)
    if opts.before then local b = opts.before(self); if b then table.insert(l, 1, b) end end
    return l
  end, function(self)
    local h = getter(self)
    openCard(h and h.key or rawget(self, "key"))
  end, { hint = function(self)
    local h, kind = getter(self)
    if not h then return nil end
    return (kind == "stat") and (CARD_HINT .. ". Shift-click links their best item for it") or
      ((kind == "points" or kind == "ilvl") and (CARD_HINT .. ". Shift-click links their best item") or CARD_HINT)
  end, shift = function(self)
    local h, kind = getter(self)
    if not h then return end
    if kind == "stat" then linkInChat(HPI.RecordBestLink(h.key, h.token, h.class))
    elseif kind == "points" or kind == "ilvl" then linkInChat(HPI.RecordBestLink(h.key, nil, h.class))
    else openCard(h.key) end
  end, brighten = opts.brighten })
end

local function guildRow(pg, i)
  local f = CreateFrame("Button", nil, pg)
  f.pi7guild = true
  f:SetSize(B.ROW_W, GV.ROW_H)
  f:SetPoint("TOPLEFT", pg, "TOPLEFT", B.ROW_X, -GV.TOP - (i - 1) * GV.ROW_H)
  f.stripe = solid(f:CreateTexture(nil, "BACKGROUND"), B.STRIPE)
  f.stripe:SetAllPoints(f)
  if i % 2 == 1 then f.stripe:Hide() end
  f.own = solid(f:CreateTexture(nil, "BORDER"), B.OWN)
  f.own:SetAllPoints(f)
  f.own:Hide()
  f.cells = {}
  for _, col in ipairs(GV.COLS) do
    if col.key ~= "classes" then
      local c = fs(f, "GameFontHighlightSmall", col.justify)
      c:SetPoint("LEFT", f, "LEFT", col.x, 0)
      c:SetWidth(col.w)
      f.cells[col.key] = c
    end
  end
  f.segs = {}
  for k = 1, #B.CLASSES do f.segs[k] = solid(f:CreateTexture(nil, "ARTWORK"), { 1, 1, 1, 1 }); f.segs[k]:Hide() end

  f.bestBtn = CreateFrame("Button", nil, f)
  f.bestBtn:SetPoint("LEFT", f, "LEFT", 416, 0)
  f.bestBtn:SetSize(118, GV.ROW_H)
  f.bestBtn.key = false
  f.bestBtn:SetScript("OnClick", function(self) openCard(self.key) end)

  holderHover(f.bestBtn, function(self)
    local r = rawget(f, "data")
    local b = type(r) == "table" and r.best
    if type(b) ~= "table" then return nil end
    return { key = b.key, name = b.name, class = b.class }, "best", "Best player in <" .. tostring(r.guild) .. ">"
  end, { brighten = f.cells.best })
  f.data = false
  f:SetScript("OnClick", function(self) if type(self.data) == "table" then HPI.BoardOpenGuild(self.data.guild) end end)
  hover(f, guildTitle, guildLines, nil, { hint = "Click to see its players", brighten = f.cells.guild })
  return f
end

local function paintGuilds()
  if not gpage then return end
  for i, f in ipairs(gpage.rows) do
    local r = G.rows[G.offset + i]
    if r then
      local c = HPI.GuildCells(r)
      f.cells.rank:SetText(c.rank ~= "" and hex(c.rank, r.rank <= 3 and GOLD or GREY) or "")
      f.cells.guild:SetText(hex(c.guild, c.guildHex or (r.rank and WHITE or GREY)))
      f.cells.seen:SetText(hex(c.seen, WHITE))
      f.cells.geared:SetText(hex(c.geared, WHITE))
      f.cells.ilvl:SetText(hex(c.ilvl, WHITE))
      f.cells.points:SetText(hex(c.points, WHITE))
      f.cells.best:SetText(c.best)
      f.cells.week:SetText(c.week ~= "" and hex(c.week, GREEN) or "")
      classBar(f, r.classes)
      f.bestBtn.key = r.best and r.best.key or false
      if r.own then f.own:Show() else f.own:Hide() end
      f.data = r
      f:Show()
    else
      f.data = false
      f:Hide()
    end
  end
  local m = G.meta
  gpage.footer:SetText(tostring(m.total or 0) .. " guilds, " .. tostring(m.ranked or 0) ..
    " with a place (3 players with gear needed)")
  if #G.rows == 0 then
    gpage.empty:SetText((m.total or 0) > 0 and "No guild matches these filters." or
      "Players you look at show here, grouped by guild.")
    gpage.empty:Show()
  else gpage.empty:Hide() end
  setPicked(gpage.sortIlvl, G.sort == "ilvl")
  setPicked(gpage.sortWeek, G.sort == "week")
  setPicked(gpage.top, G.top)
  for _, col in ipairs(GV.COLS) do
    local h = gpage.heads[col.key]
    if col.sort == G.sort then h.label:SetTextColor(1, 0.82, 0) else h.label:SetTextColor(0.78, 0.74, 0.62) end
  end
  gpage.heads.week.label:SetText(G.sort == "all" and "All time" or "Week")
end

local function buildGuildRows()
  local rows, meta
  if HPI.GuildRows then
    local ok, r, m = pcall(HPI.GuildRows, HPI.db, { topLevelOnly = G.top, sort = G.sort,
      search = G.search ~= "" and G.search or nil, own = own() })
    if ok and type(r) == "table" then rows, meta = r, m end
  end
  G.rows, G.meta = rows or {}, type(meta) == "table" and meta or {}

  if HPI.GuildRows and HPI.GuildBoardHex then
    local ok, all = pcall(HPI.GuildRows, HPI.db, { topLevelOnly = G.top, sort = "points", own = own() })
    local map = ok and HPI.GuildBoardHex(all) or {}
    for _, r in ipairs(G.rows) do r.boardHex = map[r.guild] end
  end
  G.offset = math.max(0, math.min(G.offset, #G.rows - GV.ROWS))
  paintGuilds()
end

local function buildGuilds(pg)
  gpage = pg
  pg.sortIlvl = chip(pg, "Highest item level", 132, 22, function() G.sort = "ilvl"; G.offset = 0; buildGuildRows() end)
  pg.sortIlvl:SetPoint("TOPLEFT", pg, "TOPLEFT", 10, -36)
  pg.sortWeek = chip(pg, "Most progressed", 122, 22, function() G.sort = "week"; G.offset = 0; buildGuildRows() end)
  pg.sortWeek:SetPoint("TOPLEFT", pg, "TOPLEFT", 146, -36)
  pg.top = chip(pg, "Level 60", 62, 20, function() G.top = not G.top; buildGuildRows() end)
  pg.top:SetPoint("TOPLEFT", pg, "TOPLEFT", 558, -37)
  hover(pg.sortIlvl, "Highest item level", { "Ranks guilds by the average item level of their geared players." }, nil,
    { hint = "Click to rank by it", glow = false })
  hover(pg.sortWeek, "Most progressed", { "Ranks guilds by how much their item level rose this week. Click the Week head again for all time." },
    nil, { hint = "Click to rank by it", glow = false })
  hover(pg.top, "Level 60", { "Counts only level 60 players." }, nil, { hint = "Click to turn it on or off", glow = false })
  local search = CreateFrame("EditBox", nil, pg, "InputBoxTemplate")
  search:SetSize(134, 20)
  search:SetPoint("TOPLEFT", pg, "TOPLEFT", 632, -37)
  search:SetAutoFocus(false)
  search:SetMaxLetters(24)
  search.hint = fs(search, "GameFontDisableSmall")
  search.hint:SetPoint("LEFT", search, "LEFT", 2, 0)
  search.hint:SetText("Search guilds")
  search:SetScript("OnTextChanged", function(self)
    local t = self:GetText()
    G.search = type(t) == "string" and t or ""
    if G.search == "" then self.hint:Show() else self.hint:Hide() end
    G.offset = 0
    buildGuildRows()
  end)
  search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  pg.search = search
  hover(search, "Search guilds", { "Type part of a guild's name to find it." }, nil, { hint = "Click to type" })
  local line = solid(pg:CreateTexture(nil, "ARTWORK"), B.LINE)
  line:SetPoint("TOPLEFT", pg, "TOPLEFT", 8, -62); line:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -8, -62); line:SetHeight(1)

  pg.heads = {}
  for _, col in ipairs(GV.COLS) do
    local h = CreateFrame("Button", nil, pg)
    h:SetSize(col.w, 16)
    h:SetPoint("TOPLEFT", pg, "TOPLEFT", B.ROW_X + col.x, -66)
    h.label = fs(h, "GameFontNormalSmall", col.justify)
    h.label:SetAllPoints(h)
    h.label:SetText(col.head)
    h.sort = col.sort or false
    h:SetScript("OnClick", function(self)
      if not self.sort then return end
      if self.sort == "week" and G.sort == "week" then G.sort = "all" else G.sort = self.sort end
      G.offset = 0
      buildGuildRows()
    end)
    hover(h, col.key == "rank" and "Place" or col.head, { GUILD_HEAD_HELP[col.key] }, nil,
      { hint = col.sort and "Click to sort by it" or false, brighten = h.label })
    pg.heads[col.key] = h
  end
  pg.rows = {}
  for i = 1, GV.ROWS do pg.rows[i] = guildRow(pg, i) end
  pg.empty = fs(pg, "GameFontHighlight", "CENTER")
  pg.empty:SetPoint("TOP", pg, "TOP", 0, -200)
  pg.empty:SetWidth(B.W - 80)
  pg.empty:SetTextColor(0.6, 0.6, 0.62)
  pg.empty:Hide()
  pg.footer = fs(pg, "GameFontDisableSmall", "LEFT")
  pg.footer:SetPoint("BOTTOMLEFT", pg, "BOTTOMLEFT", 12, 5)
  pg.hint = fs(pg, "GameFontDisableSmall", "RIGHT")
  pg.hint:SetPoint("BOTTOMRIGHT", pg, "BOTTOMRIGHT", -12, 5)
  pg.hint:SetText("Click a guild to see its players. Click a name for their card.")
  pg.wheel = function(delta)
    local max = math.max(0, #G.rows - GV.ROWS)
    local off = math.max(0, math.min(max, G.offset - delta * B.WHEEL))
    if off ~= G.offset then G.offset = off; paintGuilds() end
  end
end

HPI.WindowAddTab("guilds", buildGuilds, function() buildGuildRows() end, { label = "Guilds", order = 20 })




local function strip(st)
  if rawget(st, "built") then return end
  st.built = true
  st.bg = solid(st:CreateTexture(nil, "BACKGROUND"), { 0, 0, 0, 0.35 })
  st.bg:SetAllPoints(st)
  st.name = fs(st, "GameFontNormal", "LEFT"); st.name:SetPoint("TOPLEFT", st, "TOPLEFT", 6, -4)
  st.size = fs(st, "GameFontDisableSmall", "LEFT"); st.size:SetPoint("LEFT", st.name, "RIGHT", 10, 0)
  st.line1 = fs(st, "GameFontHighlightSmall", "LEFT"); st.line1:SetPoint("TOPLEFT", st, "TOPLEFT", 6, -22)
  st.line2 = fs(st, "GameFontHighlightSmall", "LEFT"); st.line2:SetPoint("TOPLEFT", st, "TOPLEFT", 6, -38)
  st.line3 = fs(st, "GameFontHighlightSmall", "LEFT"); st.line3:SetPoint("TOPLEFT", st, "TOPLEFT", 6, -54)
  st.line1:SetWidth(500); st.line2:SetWidth(500); st.line3:SetWidth(720)
  st.chart = CreateFrame("Frame", nil, st)
  st.chart:SetSize(180, 30)
  st.chart:SetPoint("TOPRIGHT", st, "TOPRIGHT", -12, -6)
  st.chartNote = fs(st, "GameFontDisableSmall", "RIGHT")
  st.chartNote:SetPoint("TOPRIGHT", st, "TOPRIGHT", -12, -16)
end



function HPI.GuildKillsText(kills, logs)
  local function list(t, max)
    local out = {}
    for _, r in ipairs(type(t) == "table" and t or {}) do
      if type(r) == "table" and plainNum(r.bosses) and r.bosses > 0 and #out < max then
        out[#out + 1] = tostring(r.name) .. ((plainNum(r.total) and r.total > 1) and (" " .. r.bosses .. " of " .. r.total) or "")
      end
    end
    return out
  end
  local bits = {}
  if type(logs) == "table" then
    local l = list(logs.raids, 4)
    if l[1] then bits[#bits + 1] = "Killed (logs): " .. table.concat(l, ", ") .. "." end
  end
  if type(kills) == "table" then
    local l = list(kills.raids, 4)
    for _, d in ipairs(list(kills.dungeons, 4 - #l)) do l[#l + 1] = d end
    if l[1] then bits[#bits + 1] = "Likely killed: " .. table.concat(l, ", ") .. "." end
  end
  return bits[1] and table.concat(bits, "  ") or nil
end


function HPI.GuildStripText(r, ranked)
  if type(r) ~= "table" then return nil end
  local out = {}
  if plainNum(r.size) then
    out.size = r.size .. " members, " .. r.seen .. " seen by us" .. (type(r.faction) == "string" and (". " .. r.faction) or "")
  end
  local bits = { r.seen .. " seen", r.geared .. " with gear" }
  if plainNum(r.avgIlvl) then bits[#bits + 1] = "item level " .. ilvlText(r.avgIlvl) .. " average" ..
    (plainNum(r.maxIlvl) and (", highest " .. ilvlText(r.maxIlvl)) or "") end
  if plainNum(r.avgPoints) then bits[#bits + 1] = HPI.BRAND .. " " .. thousands(HPI.CapScore(r.avgPoints)) .. " average" end
  if r.rank then bits[#bits + 1] = HPI.Ordinal(r.rank) .. " of " .. tostring(ranked or "?") .. " guilds"
  else bits[#bits + 1] = "no place yet (3 players with gear needed)" end
  out.line1 = table.concat(bits, ". ") .. "."
  local mix = {}
  for _, cls in ipairs(B.CLASSES) do
    local n = r.classes and r.classes[cls]
    if n then mix[#mix + 1] = HPI.BoardColorName(HPI.ClassText(cls), cls) .. " " .. n end
  end
  local roles = r.roles or {}
  out.line2 = table.concat(mix, ", ") .. (mix[1] and ".  " or "") .. "Tanks " .. (roles.tank or 0) .. ", healers " ..
    (roles.heal or 0) .. ", damage " .. (roles.dps or 0) .. "."
  return out
end

function HPI.GuildStripPaint(st, guild)
  strip(st)
  local rows, meta = {}, {}
  if HPI.GuildRows then
    local ok, r, m = pcall(HPI.GuildRows, HPI.db, { own = own() })
    if ok and type(r) == "table" then rows, meta = r, m or {} end
  end
  local row
  for _, r in ipairs(rows) do if r.guild == guild then row = r; break end end
  st.name:SetText(hex("<" .. guild .. ">", GOLD))
  local t = row and HPI.GuildStripText(row, meta.ranked)
  st.size:SetText(t and t.size or "")
  st.line1:SetText(t and t.line1 or "No players of this guild with numbers yet.")
  st.line2:SetText(t and t.line2 or "")
  local kills, logs
  if HPI.GuildKills then
    local ok, k = pcall(HPI.GuildKills, HPI.db, guild)
    if ok then kills = k end
  end
  if HPI.GuildKillsFromLogs then
    local ok, l = pcall(HPI.GuildKillsFromLogs, guild)
    if ok then logs = l end
  end
  st.line3:SetText(HPI.GuildKillsText(kills, logs) or "")

  local hist = HPI.db and type(HPI.db.guildHist) == "table" and HPI.db.guildHist[guild] or nil
  local series = {}
  for _, e in ipairs(type(hist) == "table" and hist or {}) do
    if type(e) == "table" and plainNum(e[1]) and plainNum(e[2]) then series[#series + 1] = { e[1], e[2] } end
  end
  if row and plainNum(row.avgIlvl) and (not series[#series] or HPI.Now() > series[#series][1]) then
    series[#series + 1] = { HPI.Now(), row.avgIlvl }
  end
  local drawn = HPI.ChartDraw and HPI.ChartDraw(st.chart, series, 180, 30, { fmt = ilvlText, pad = 3 })
  if drawn then st.chartNote:SetText("") else st.chartNote:SetText("Its item level line starts next week.") end
  st.row = row or false
end


local RV = { TILE_W = 146, TILE_H = 66, TILES_Y = -66, SPEC_Y = -150, SPEC_ROWS = 11, ROW_H = 16, GRID_Y = -352,
  RECENT_X = 528, RECENT_W = 244 }
HPI.RECORDVIEW = RV
local R = { class = nil, offset = 0, data = { top = {}, specs = {}, stats = {}, recent = {} } }

RV.STAT_PAGES = {
  main = { "STR", "AGI", "STA", "INT", "SPI", "ATTACK_POWER", "AP_TOTAL", "SPELL_POWER", "HEALING", "CRIT", "HIT", "DEFENSE" },
  res = { "FIRE_RES", "NATURE_RES", "FROST_RES", "SHADOW_RES", "ARCANE_RES", "ARMOR", "EXPERTISE", "WEAPON_SKILL" },
}
R.statPage = "main"

function HPI.RecordGridCells(st, page)
  local out = {}
  if type(st) ~= "table" or type(st.list) ~= "table" then return out end
  local by = {}
  for _, e in ipairs(st.list) do if type(e) == "table" and e.token then by[e.token] = e end end
  for _, tok in ipairs(RV.STAT_PAGES[page] or RV.STAT_PAGES.main) do if by[tok] then out[#out + 1] = by[tok] end end
  return out
end
local rpage

local function holderText(h)
  if type(h) ~= "table" then return "" end
  local s = HPI.BoardColorName(h.name or "?", h.class)
  if h.shared then s = s .. hex(" shared", "6fa8dc") end
  return s
end
local function valueText(kind, v)
  if not plainNum(v) then return "-" end
  if kind == "ilvl" then return ilvlText(v) end
  if kind == "week" then return "+" .. ilvlText(v) .. " item level" end
  if kind == "pvp" then return "Rank " .. v end
  if kind == "stat" then return thousands(v) end
  return thousands(v)
end

valueTextFwd = valueText

local function nameButton(parent, w)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 16)
  b.text = fs(b, "GameFontHighlightSmall", "LEFT")
  b.text:SetAllPoints(b)
  b.key = false
  b:SetScript("OnClick", function(self) openCard(self.key) end)
  return b
end

local function tile(pg, i)
  local t = CreateFrame("Button", nil, pg)
  t.pi7tile = true
  t:SetSize(RV.TILE_W, RV.TILE_H)
  t:SetPoint("TOPLEFT", pg, "TOPLEFT", 8 + (i - 1) * (RV.TILE_W + 6), RV.TILES_Y)
  t.bg = solid(t:CreateTexture(nil, "BACKGROUND"), { 0.1, 0.085, 0.06, 0.95 })
  t.bg:SetAllPoints(t)
  t.edge = {}
  for k = 1, 4 do t.edge[k] = solid(t:CreateTexture(nil, "BORDER"), { 1, 0.82, 0, 1 }) end
  t.edge[1]:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0); t.edge[1]:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, 0); t.edge[1]:SetHeight(2)
  t.edge[2]:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 0, 0); t.edge[2]:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0)
  t.edge[2]:SetHeight(2)
  t.edge[3]:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0); t.edge[3]:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 0, 0); t.edge[3]:SetWidth(2)
  t.edge[4]:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, 0); t.edge[4]:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0); t.edge[4]:SetWidth(2)
  t.label = fs(t, "GameFontDisableSmall", "LEFT"); t.label:SetPoint("TOPLEFT", t, "TOPLEFT", 8, -6)
  t.value = fs(t, "GameFontHighlightLarge", "LEFT"); t.value:SetPoint("TOPLEFT", t, "TOPLEFT", 8, -19)
  t.name = fs(t, "GameFontHighlightSmall", "LEFT"); t.name:SetPoint("TOPLEFT", t, "TOPLEFT", 8, -38); t.name:SetWidth(RV.TILE_W - 12)
  t.when = fs(t, "GameFontDisableSmall", "LEFT"); t.when:SetPoint("TOPLEFT", t, "TOPLEFT", 8, -51); t.when:SetWidth(RV.TILE_W - 12)
  t.key = false
  t:SetScript("OnClick", function(self) openCard(self.key) end)
  holderHover(t, function(self) local x = rawget(self, "entry"); return x, x and x.kind, x and x.label end, { brighten = t.name })
  return t
end

local function specRow(pg, i)
  local f = CreateFrame("Frame", nil, pg)
  f.pi7rec = true
  f:SetSize(512, RV.ROW_H)
  f:SetPoint("TOPLEFT", pg, "TOPLEFT", 8, RV.SPEC_Y - 18 - (i - 1) * RV.ROW_H)
  f.stripe = solid(f:CreateTexture(nil, "BACKGROUND"), B.STRIPE)
  f.stripe:SetAllPoints(f)
  if i % 2 == 1 then f.stripe:Hide() end
  f.spec = fs(f, "GameFontNormalSmall", "LEFT"); f.spec:SetPoint("LEFT", f, "LEFT", 4, 0); f.spec:SetWidth(112)
  f.pName = nameButton(f, 112); f.pName:SetPoint("LEFT", f, "LEFT", 120, 0)
  holderHover(f.pName, function() local s = rawget(f, "entry"); return s and s.points, "points", HPI.BRAND end,
    { brighten = f.pName.text })
  f.pVal = fs(f, "GameFontHighlightSmall", "RIGHT"); f.pVal:SetPoint("LEFT", f, "LEFT", 234, 0); f.pVal:SetWidth(50)
  f.iName = nameButton(f, 112); f.iName:SetPoint("LEFT", f, "LEFT", 296, 0)
  holderHover(f.iName, function() local s = rawget(f, "entry"); return s and s.ilvl, "ilvl", "Item level" end,
    { brighten = f.iName.text })
  f.iVal = fs(f, "GameFontHighlightSmall", "RIGHT"); f.iVal:SetPoint("LEFT", f, "LEFT", 410, 0); f.iVal:SetWidth(44)
  f.known = fs(f, "GameFontHighlightSmall", "RIGHT"); f.known:SetPoint("LEFT", f, "LEFT", 462, 0); f.known:SetWidth(44)
  return f
end

local function paintRecords()
  if not rpage then return end
  local d = R.data
  for i, t in ipairs(rpage.tiles) do
    local x = d.top[i]
    if x then
      t.label:SetText(x.label or "")
      t.value:SetText(hex(valueText(x.kind, x.v), WHITE))
      t.name:SetText(holderText(x))
      local set = x.t and HPI.DayText and HPI.DayText(x.t) or nil
      t.when:SetText((set and ("Set " .. set .. ", ") or "") .. tostring(x.held or ""))
      for _, e in ipairs(t.edge) do if x.own then e:Show() else e:Hide() end end
      t.key = x.key or false
      t.entry = x
      t:Show()
    else t:Hide() end
  end
  local n = 0
  for i, f in ipairs(rpage.specRows) do
    local s = d.specs[R.offset + i]
    if s then
      f.spec:SetText(s.label)
      f.pName.text:SetText(holderText(s.points)); f.pName.key = s.points and s.points.key or false
      f.pVal:SetText(s.points and hex(thousands(HPI.CapScore(s.points.v)), WHITE) or "")
      f.iName.text:SetText(holderText(s.ilvl)); f.iName.key = s.ilvl and s.ilvl.key or false
      f.iVal:SetText(s.ilvl and hex(ilvlText(s.ilvl.v), WHITE) or "")
      f.known:SetText(plainNum(s.known) and hex(s.known, GREY) or "")
      f.entry = s
      f:Show()
      n = n + 1
    else f:Hide() end
  end
  HPI.UIShowIf(rpage.specEmpty, #d.specs == 0)

  local st = d.stats[1]
  local res = R.statPage == "res"
  local word = res and " resistances and more" or " stat records"
  rpage.gridHead:SetText(st and (HPI.BoardColorName(HPI.ClassText(st.class), st.class) .. hex(word, GOLD)) or
    hex(res and "Resistances and more" or "Stat records", GOLD))
  if rpage.statPageChip and rpage.statPageChip.label then
    rpage.statPageChip.label:SetText(res and "Main stats" or "Resistances")
  end
  local cells = HPI.RecordGridCells(st, R.statPage)
  for i, c in ipairs(rpage.grid) do
    local e = cells[i]
    if e then
      local v = e.token == "EXPERTISE" and plainNum(e.v) and (string.format("%.1f", e.v):gsub("%.0$", "") .. "%") or
        valueText("stat", e.v)
      c.label:SetText(e.label); c.value:SetText(hex(v, WHITE))
      c.who:SetText(holderText(e)); c.key = e.key or false
      c.entry = e
      c:Show()
    else c.entry = false; c:Hide() end
  end
  HPI.UIShowIf(rpage.gridEmpty, st == nil)
  for i, l in ipairs(rpage.recent) do
    local e = d.recent[i]
    if e then l.text:SetText(e.text); l.key = e.key or false; l.entry = e; l:Show() else l:Hide() end
  end
  rpage.recentEmpty:SetText(d.recentEmpty or "")
  HPI.UIShowIf(rpage.recentEmpty, d.recent[1] == nil)
  for _, cb in ipairs(rpage.classButtons) do
    local on = (cb.class == false and R.class == nil) or cb.class == R.class
    if cb.icon then cb.icon:SetAlpha(on and 1 or 0.45) end
    if on then cb.ring:Show() else cb.ring:Hide() end
    if cb.label then setPicked(cb, on) end
  end
end

local function buildRecordRows()
  local o = own() or {}
  local data
  if HPI.RecordRows then
    local ok, r = pcall(HPI.RecordRows, HPI.db, { own = { key = o.key, guid = o.guid, class = o.class }, class = R.class,
      counts = function(c, s) return HPI.SpecCount and HPI.RecIdx and HPI.SpecCount(HPI.RecIdx, c, s) or nil end })
    if ok and type(r) == "table" then data = r end
  end
  R.data = data or { top = {}, specs = {}, stats = {}, recent = {} }
  countCards()
  R.offset = math.max(0, math.min(R.offset, #R.data.specs - RV.SPEC_ROWS))
  paintRecords()
end

local function buildRecords(pg)
  rpage = pg
  pg.classButtons = {}
  local all = chip(pg, "All", 32, 24, function() R.class = nil; R.offset = 0; buildRecordRows() end)
  all.class, all.icon = false, false
  all.ring = all.edge
  all:SetPoint("TOPLEFT", pg, "TOPLEFT", 10, -36)
  hover(all, "All classes", { "Shows the records of every class." }, nil, { hint = "Click to show them", glow = false })
  pg.classButtons[1] = all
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
    b:SetScript("OnClick", function() R.class = cls; R.offset = 0; buildRecordRows() end)
    hover(b, function() return HPI.BoardColorName(HPI.ClassText(cls), cls) end,
      { "Shows " .. HPI.ClassText(cls) .. " records first, and their stat records." }, nil, { hint = "Click to pick it" })
    pg.classButtons[#pg.classButtons + 1] = b
  end
  pg.hintTop = fs(pg, "GameFontDisableSmall", "RIGHT")
  pg.hintTop:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -12, -44)
  pg.hintTop:SetText("Click a name to see their card")
  pg.tiles = {}
  for i = 1, 5 do pg.tiles[i] = tile(pg, i) end

  pg.specHead = fs(pg, "GameFontNormal", "LEFT")
  pg.specHead:SetPoint("TOPLEFT", pg, "TOPLEFT", 12, RV.SPEC_Y)
  pg.specHead:SetText(hex("By spec", GOLD))
  local heads = { { HPI.BRAND, 128 }, { "Item level", 304 }, { "Known", 470 } }
  for _, h in ipairs(heads) do
    local t = fs(pg, "GameFontDisableSmall", "LEFT")
    t:SetPoint("TOPLEFT", pg, "TOPLEFT", 8 + h[2], RV.SPEC_Y - 2)
    t:SetText(h[1])
  end
  pg.specRows = {}
  for i = 1, RV.SPEC_ROWS do pg.specRows[i] = specRow(pg, i) end
  pg.specEmpty = fs(pg, "GameFontHighlightSmall", "LEFT")
  pg.specEmpty:SetPoint("TOPLEFT", pg, "TOPLEFT", 12, RV.SPEC_Y - 22)
  pg.specEmpty:SetTextColor(0.6, 0.6, 0.62)
  pg.specEmpty:SetText("Records show here once players have been looked at.")

  pg.gridHead = fs(pg, "GameFontNormal", "LEFT")
  pg.gridHead:SetPoint("TOPLEFT", pg, "TOPLEFT", 12, RV.GRID_Y)
  pg.grid = {}
  for i = 1, 12 do
    local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
    local x, y = 12 + col * 172, RV.GRID_Y - 20 - row * 30

    local c = CreateFrame("Button", nil, pg)
    c.pi7cell = true
    c:SetSize(166, 28)
    c:SetPoint("TOPLEFT", pg, "TOPLEFT", x - 4, y + 2)
    c.label = fs(c, "GameFontNormalSmall", "LEFT"); c.label:SetPoint("TOPLEFT", c, "TOPLEFT", 4, -2)
    c.value = fs(c, "GameFontHighlightSmall", "RIGHT"); c.value:SetPoint("TOPLEFT", c, "TOPLEFT", 100, -2)
    c.value:SetWidth(64)
    c.who = fs(c, "GameFontHighlightSmall", "LEFT"); c.who:SetPoint("TOPLEFT", c, "TOPLEFT", 4, -15); c.who:SetWidth(160)
    c.key, c.entry = false, false
    c:SetScript("OnClick", function(self) openCard(self.key) end)
    holderHover(c, function(self) local e = rawget(self, "entry"); return e or nil, "stat", e and e.label end,
      { brighten = c.who })
    pg.grid[i] = c
  end

  pg.statPageChip = chip(pg, "Resistances", 92, 18, function()
    R.statPage = (R.statPage == "res") and "main" or "res"
    paintRecords()
  end)
  pg.statPageChip:SetPoint("TOPLEFT", pg, "TOPLEFT", 12 + 3 * 172 - 4 - 92, RV.GRID_Y + 3)
  pg.gridEmpty = fs(pg, "GameFontHighlightSmall", "LEFT")
  pg.gridEmpty:SetPoint("TOPLEFT", pg, "TOPLEFT", 12, RV.GRID_Y - 22)
  pg.gridEmpty:SetTextColor(0.6, 0.6, 0.62)
  pg.gridEmpty:SetText("No stat records for this class yet.")

  local vline = solid(pg:CreateTexture(nil, "ARTWORK"), B.LINE)
  vline:SetPoint("TOPLEFT", pg, "TOPLEFT", RV.RECENT_X - 8, RV.SPEC_Y + 4)
  vline:SetSize(1, 340)
  pg.recentHead = fs(pg, "GameFontNormal", "LEFT")
  pg.recentHead:SetPoint("TOPLEFT", pg, "TOPLEFT", RV.RECENT_X, RV.SPEC_Y)
  pg.recentHead:SetText(hex("Recently broken", GOLD))
  pg.recent = {}
  for i = 1, HPI.RECORD_RECENT or 10 do
    local l = CreateFrame("Button", nil, pg)
    l:SetSize(RV.RECENT_W, 30)
    l:SetPoint("TOPLEFT", pg, "TOPLEFT", RV.RECENT_X, RV.SPEC_Y - 18 - (i - 1) * 32)
    l.text = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l.text:SetJustifyH("LEFT")
    l.text:SetAllPoints(l)
    pcall(l.text.SetWordWrap, l.text, true)
    l.key = false
    l:SetScript("OnClick", function(self) openCard(self.key) end)
    holderHover(l, function(self)
      local e = rawget(self, "entry")
      if type(e) ~= "table" then return nil end
      return { key = e.key, name = e.name, class = e.class }, "broken", "Record"
    end, { brighten = l.text, before = function(self) local e = rawget(self, "entry"); return e and { e.text, 1, 0.82, 0 } end })
    pg.recent[i] = l
  end
  pg.recentEmpty = fs(pg, "GameFontHighlightSmall", "LEFT")
  pg.recentEmpty:SetPoint("TOPLEFT", pg, "TOPLEFT", RV.RECENT_X, RV.SPEC_Y - 20)
  pg.recentEmpty:SetWidth(RV.RECENT_W)
  pg.recentEmpty:SetTextColor(0.6, 0.6, 0.62)
  pg.wheel = function(delta)
    local max = math.max(0, #R.data.specs - RV.SPEC_ROWS)
    local off = math.max(0, math.min(max, R.offset - delta * 3))
    if off ~= R.offset then R.offset = off; paintRecords() end
  end
end

HPI.WindowAddTab("records", buildRecords, function() buildRecordRows() end, { label = "Records", order = 30 })
