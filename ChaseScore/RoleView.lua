






local ADDON, HPI = ...

local function num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function th(x) return HPI.Thousands and HPI.Thousands(x) or tostring(math.floor(x + 0.5)) end
local GOLD, SILVER, BRONZE, WHITE, GREY, DIM = "ffd100", "c7c7cf", "d08a4a", "e8e8e8", "8a8a90", "6a6a70"


HPI.ROLEVIEW_COLS = {
  tank = {
    { key = "rank", x = 4, w = 24, justify = "RIGHT", head = "#" },
    { key = "name", x = 34, w = 130, justify = "LEFT", head = "Name" },
    { key = "guild", x = 168, w = 96, justify = "LEFT", head = "Guild" },
    { key = "spec", x = 268, w = 70, justify = "LEFT", head = "Spec" },
    { key = "level", x = 340, w = 34, justify = "CENTER", head = "Level" },
    { key = "score", x = 378, w = 62, justify = "RIGHT", head = "Tank " .. HPI.BRAND },
    { key = "ilvl", x = 450, w = 58, justify = "RIGHT", head = "Item level" },
    { key = "seen", x = 520, w = 208, justify = "LEFT", head = "Last seen" },
  },
  heal = {
    { key = "rank", x = 4, w = 24, justify = "RIGHT", head = "#" },
    { key = "name", x = 34, w = 124, justify = "LEFT", head = "Name" },
    { key = "spec", x = 162, w = 64, justify = "LEFT", head = "Spec" },
    { key = "level", x = 228, w = 34, justify = "CENTER", head = "Level" },
    { key = "number", x = 264, w = 54, justify = "RIGHT", head = "CS" },
    { key = "hp", x = 322, w = 80, justify = "RIGHT", head = "Healing power" },
    { key = "mana", x = 406, w = 72, justify = "RIGHT", head = "Mana (gear)" },
    { key = "mp5", x = 482, w = 34, justify = "RIGHT", head = "mp5" },
    { key = "ilvl", x = 520, w = 58, justify = "RIGHT", head = "Item level" },
    { key = "seen", x = 588, w = 140, justify = "LEFT", head = "Last seen" },
  },
}
do
  local d = {}
  for i, c in ipairs(HPI.ROLEVIEW_COLS.tank) do
    d[i] = {}
    for k, v in pairs(c) do d[i][k] = v end
  end
  d[6].head = HPI.BRAND
  HPI.ROLEVIEW_COLS.dps = d
end
HPI.ROLEVIEW_CELL_KEYS = { "rank", "name", "guild", "spec", "level", "score", "number", "hp", "mana", "mp5", "ilvl", "seen" }

HPI.ROLEVIEW_TITLE = {
  tank = "Tanks, ranked by " .. HPI.BRAND .. " with tank weights",
  dps = "Damage dealers, ranked by " .. HPI.BRAND .. " with their spec's weights",
  heal = "Healers, ranked by " .. HPI.BRAND .. " with their spec's weights",
}
HPI.ROLEVIEW_HOW = {
  tank = "Tank weights: wowsims Forever, by our own rule: enough threat first, then the most health and avoidance.",
  dps = HPI.BRAND .. " 1,000 = the best gear for their spec: at 60 raid gear, under 60 the best for their level.",
  heal = nil,
}
HPI.ROLEVIEW_EMPTY = {
  tank = "Tanks you look at show here: Prot warriors and paladins, Feral druids.",
  dps = "Damage dealers you look at show here.",
  heal = "Healers you look at show here: Holy and Discipline priests, Holy paladins, Restoration druids and shamans.",
}


function HPI.RoleCells(row, role, now)
  local c, h = {}, {}
  row = type(row) == "table" and row or {}
  local r = tonumber(row.rank)
  c.rank = r and tostring(r) or "-"
  h.rank = (r == 1 and GOLD) or (r == 2 and SILVER) or (r == 3 and BRONZE) or GREY
  c.name = HPI.BoardColorName and HPI.BoardColorName(row.name or "?", row.class) or tostring(row.name or "?")
  c.guild, h.guild = type(row.guild) == "string" and row.guild or "", GREY
  local spec = HPI.SpecShort and HPI.SpecShort(row.class, row.spec) or tostring(row.spec or "")
  if role == "tank" and row.class == "DRUID" and row.spec == "Feral Combat" then spec = "Bear" end
  if spec == "" then spec = "?" elseif row.guessed or row.either then spec = spec .. "?" end
  c.spec, h.spec = spec, WHITE
  c.level, h.level = num(row.level) and tostring(row.level) or "??", WHITE
  local about = row.about and "~" or ""
  local sc = num(row.score) and (about .. th(HPI.CapScore(row.score))) or "-"
  c.score, h.score = sc, row.about and SILVER or GOLD
  c.number, h.number = sc, GOLD
  if role == "heal" then
    local hc = HPI.HealerCells and HPI.HealerCells(row) or {}
    c.hp, c.mana, c.mp5 = hc.hp or "-", hc.mana or "-", hc.mp5 or "-"
    h.hp, h.mana, h.mp5 = WHITE, WHITE, WHITE
  end
  c.ilvl = num(row.ilvl) and ((row.ilvlAbout and "~" or "") .. (HPI.IlvlText and HPI.IlvlText(row.ilvl) or
    string.format("%.1f", row.ilvl))) or "-"
  h.ilvl = WHITE
  local cells = HPI.BoardCells and HPI.BoardCells(row, "points", now) or {}
  c.seen, h.seen = cells.seenIn or "", GREY
  c.seenTip, c.seenByTip, c.inspectedText = cells.seenTip, cells.seenByTip, cells.inspectedText
  if row.unknown then
    for k in pairs(h) do h[k] = DIM end
    c.name = "|cff" .. DIM .. tostring(row.name or "?") .. "|r"
  end
  return c, h
end


function HPI.RoleTipLines(row, role)
  local out = {}
  if type(row) ~= "table" then return out end
  local lvl = num(row.level) and ("Level " .. row.level .. " ") or ""
  out[#out + 1] = lvl .. (HPI.SpecLabel and HPI.SpecLabel(row.class, row.spec) or tostring(row.spec or ""))
  if type(row.guild) == "string" and row.guild ~= "" then out[#out + 1] = "<" .. row.guild .. ">" end
  if row.unknown then
    local as = role == "tank" and "with their class's tank weights" or role == "dps" and
      ("as " .. (HPI.SpecLabel and HPI.SpecLabel(row.class, row.spec) or "their best damage spec") ..
        ", the damage spec their gear scores best in") or "with their class's healing spec weights"
    out[#out + 1] = "Spec not known (no talents read, no guess): shown under every role their class can do, scored " .. as ..
      ", with no place number."
  elseif row.either then
    out[#out + 1] = "Feral druids tank as bears or fight as cats; their talents do not say which, so they are on Tank " ..
      "(bear weights) and DPS (cat weights)."
  elseif row.guessed then
    out[#out + 1] = "Spec guessed from their gear (?): no talents read yet."
  end
  if role == "heal" then
    if HPI.HealerLine then
      local s = { hp = row.hp or 0, mana = row.mana or 0, mp5 = row.mp5 or 0, partial = row.about, baseAbout = row.baseAbout }
      local ok, line = pcall(HPI.HealerLine, s)
      if ok and line then out[#out + 1] = line end
    end
    if num(row.score) then out[#out + 1] = HPI.BRAND .. " " .. th(HPI.CapScore(row.score)) end
  elseif num(row.score) then
    out[#out + 1] = (role == "tank" and "Tank " or "") .. HPI.BRAND .. " " .. (row.about and "~" or "") ..
      th(HPI.CapScore(row.score)) .. (row.about and " (about: some items still loading)" or "")
  else
    out[#out + 1] = HPI.BRAND .. " after their gear loads."
  end
  local raw = row.rankRaw or row.scoreRaw or row.score
  if num(raw) and raw > 1000 then out[#out + 1] = "raw CS " .. th(raw) .. " (display capped at 1,000)" end
  return out
end


function HPI.RoleFooter(role, meta)
  meta = type(meta) == "table" and meta or {}
  local t = tostring(meta.shown or 0) .. " " .. (HPI.ROLE_PLURAL[role] or "players")
  if (meta.guessed or 0) > 0 then t = t .. ", " .. meta.guessed .. " guessed (?)" end
  if (meta.unknown or 0) > 0 then t = t .. ", " .. meta.unknown .. " no spec (grey)" end
  local how = role == "heal" and HPI.HEALER_CS_HOW or HPI.ROLEVIEW_FOOT[role]
  return t .. ". " .. (how or "")
end
HPI.ROLEVIEW_FOOT = {
  tank = "Weights: Prot Warrior wowsims; Prot Paladin, bear: Forever scales.",
  dps = HPI.BRAND .. " 1,000 = the best gear for their spec and level.",
}


local function rdb()
  local d = HPI.BoardDB and HPI.BoardDB() or (HPI.db and HPI.db.board) or {}
  if type(d.roles) ~= "table" then d.roles = {} end
  local r = d.roles
  if type(r.class) ~= "table" then r.class = {} end
  return r
end
HPI.RoleViewDB = rdb



function HPI.RoleViewDefault()
  local r = rdb()
  if HPI.ROLE_LABEL[r.role] then return r.role end
  if HPI.SetupRoles then
    local ok, roles = pcall(HPI.SetupRoles)
    local m = ok and type(roles) == "table" and roles.main or nil
    if m == "tank" then return "tank" elseif m == "healer" then return "heal" elseif m == "damage" then return "dps" end
  end
  local ok, card = pcall(function() return HPI.OwnCard and HPI.OwnCard() end)
  if ok and type(card) == "table" and card.guessed == false and card.spec then
    local o = HPI.RoleBoardOf(card.class, card.spec)
    if o then return o end
  end
  return "heal"
end


if not (HPI.IsForever and HPI.IsForever()) or not HPI.WindowAddTab then return end

local B = HPI.BOARD
local chip, setPicked, solid, fs = HPI.UIChip, HPI.UIPicked, HPI.UISolid, HPI.UIText
local function hex(text, h) return "|cff" .. h .. tostring(text) .. "|r" end
local function hover(...) if HPI.Hoverable then return HPI.Hoverable(...) end end

local RV = { ROWS = 22, ROW_H = 16, TOP = 104, PIN_Y = 462 }
HPI.ROLEVIEW = RV
local V = { role = nil, search = "", offset = 0, rows = {}, meta = {} }
local page

local function pickedClass() local c = rdb().class[V.role]; return type(c) == "string" and c or nil end

local function layoutHeads()
  if not page then return end
  local cols = HPI.ROLEVIEW_COLS[V.role]
  local used = {}
  for _, col in ipairs(cols) do used[col.key] = col end
  for key, h in pairs(page.heads) do
    local col = used[key]
    if col then
      h:ClearAllPoints()
      h:SetPoint("TOPLEFT", page, "TOPLEFT", B.ROW_X + col.x, -86)
      h:SetSize(col.w, 16)
      h.label:SetText(col.head)
      h:Show()
    else h:Hide() end
  end
  local function place(f)
    for key, c in pairs(f.cells) do
      local col = used[key]
      if col then
        c:ClearAllPoints()
        c:SetPoint("LEFT", f, "LEFT", col.x, 0)
        c:SetWidth(col.w)
        pcall(c.SetJustifyH, c, col.justify)
        c:Show()
      else c:SetText(""); c:Hide() end
    end
  end
  for _, f in ipairs(page.rows) do place(f) end
  place(page.pinned)
end

local function fill(f, r)
  local c, h = HPI.RoleCells(r, V.role, HPI.Now and HPI.Now() or nil)
  for key, cell in pairs(f.cells) do
    local t = c[key]
    if key == "name" then cell:SetText(t or "") else cell:SetText(t and hex(t, h[key] or WHITE) or "") end
  end
  if r.self then f.own:Show() else f.own:Hide() end
  f.data = r
  f.tips = c
end

local function paintControls()
  if not page then return end
  for _, role in ipairs(HPI.ROLE_ORDER) do setPicked(page.roleChips[role], V.role == role) end
  page.title:SetText(HPI.ROLEVIEW_TITLE[V.role])
  local band = rdb().band or "all"
  for _, b in ipairs(page.bandChips) do setPicked(b, b.band == band) end
  local can = {}
  for _, c in ipairs(HPI.RoleClasses(V.role)) do can[c] = true end
  local x, cur = 0, pickedClass()
  for _, b in ipairs(page.classChips) do
    if b.class == false or can[b.class] then
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", page, "TOPLEFT", page.classX + x, -60)
      x = x + b.w + 3
      b:Show()
      local on = (b.class == false and cur == nil) or b.class == cur
      setPicked(b, on)
      local icon = rawget(b, "icon")
      if icon then icon:SetAlpha(on and 1 or 0.45) end
    else b:Hide() end
  end
  setPicked(page.unknown, rdb().unknown ~= false)
end

local function paint()
  if not page then return end
  local ownVisible = false
  for i, f in ipairs(page.rows) do
    local r = V.rows[V.offset + i]
    if r then
      fill(f, r)
      if r.self then ownVisible = true end
      f:Show()
    else f.data = false; f:Hide() end
  end
  local mine = V.meta.ownRow
  if mine and not ownVisible then
    local r = {}
    for k, v in pairs(mine) do r[k] = v end
    r.rank = V.meta.ownRank
    fill(page.pinned, r)
    page.pinned:Show()
  else page.pinned.data = false; page.pinned:Hide() end
  page.footer:SetText(HPI.RoleFooter(V.role, V.meta))
  if #V.rows == 0 then
    local m = V.meta
    page.empty:SetText((m.total or 0) > 0 and "No one matches these filters." or HPI.ROLEVIEW_EMPTY[V.role])
    page.empty:Show()
  else page.empty:Hide() end
end

local function buildRows()
  if not V.role then V.role = HPI.RoleViewDefault() end
  local d = rdb()
  local bd = HPI.BoardDB and HPI.BoardDB() or {}
  local ok, r, m = pcall(HPI.RoleRows, HPI.db, V.role, { own = HPI.BoardOwnOpts and HPI.BoardOwnOpts() or nil,
    search = V.search ~= "" and V.search or nil, band = d.band, class = pickedClass(), showUnknown = d.unknown ~= false,
    minLevel = bd.lowLevels and 0 or nil })
  if ok and type(r) == "table" then V.rows, V.meta = r, type(m) == "table" and m or {}
  else V.rows, V.meta = {}, {}; if not ok then HPI.hookErrors = HPI.hookErrors or {}; HPI.hookErrors.roleRows = tostring(r) end end
  V.offset = math.max(0, math.min(V.offset, #V.rows - RV.ROWS))
  paintControls()
  paint()
end
HPI.RoleViewRefresh = buildRows


function HPI.RoleBoardPick(role)
  if not HPI.ROLE_LABEL[role] then return false end
  V.role = role
  rdb().role = role
  V.offset = 0
  if page then layoutHeads(); buildRows() end
  return true
end
function HPI.RoleBoardCurrent() return V.role end

function HPI.RoleBoardOpen(role)
  if role then HPI.RoleBoardPick(role) end
  if HPI.WindowShow then return HPI.WindowShow("healers") end
end

local function openCard(r)
  if type(r) ~= "table" or type(r.key) ~= "string" or not HPI.SheetOpen then return end
  if V.role == "heal" then pcall(HPI.SheetOpen, r.key, nil, true, "why") else pcall(HPI.SheetOpen, r.key) end
end

local function rowTip(self)
  local r = rawget(self, "data")
  if type(r) ~= "table" then return {} end
  local out = HPI.RoleTipLines(r, V.role)
  local c = rawget(self, "tips") or {}
  if c.seenTip then out[#out + 1] = c.seenTip end
  if c.seenByTip then out[#out + 1] = c.seenByTip end
  if c.inspectedText then out[#out + 1] = c.inspectedText end
  if r.self and not r.rank then out[#out + 1] = "You: not in these filters." end
  return out
end

local function makeRow(pg, y, stripe)
  local f = CreateFrame("Button", nil, pg)
  f:SetSize(B.ROW_W, RV.ROW_H)
  f:SetPoint("TOPLEFT", pg, "TOPLEFT", B.ROW_X, y)
  f.stripe = solid(f:CreateTexture(nil, "BACKGROUND"), B.STRIPE)
  f.stripe:SetAllPoints(f)
  if not stripe then f.stripe:Hide() end
  f.own = solid(f:CreateTexture(nil, "BORDER"), B.OWN)
  f.own:SetAllPoints(f)
  f.own:Hide()
  f.cells = {}
  for _, key in ipairs(HPI.ROLEVIEW_CELL_KEYS) do f.cells[key] = fs(f, "GameFontHighlightSmall", "LEFT") end
  f.data = false
  f:SetScript("OnClick", function(self) openCard(rawget(self, "data")) end)
  hover(f, function(self) local r = rawget(self, "data"); return type(r) == "table" and r.name or "" end, rowTip, nil,
    { hint = "Click to open their card", brighten = f.cells.name })
  return f
end

local CLASS_WORD = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }

local function build(pg)
  page = pg
  V.role = V.role or HPI.RoleViewDefault()

  pg.roleChips = {}
  local x = 12
  for _, role in ipairs(HPI.ROLE_ORDER) do
    local label = HPI.ROLE_LABEL[role]
    local w = 18 + 7 * #label
    local b = chip(pg, label, w, 20, function() HPI.RoleBoardPick(role) end)
    b:SetPoint("TOPLEFT", pg, "TOPLEFT", x, -37)
    b.role = role
    hover(b, label .. " board", { HPI.ROLEVIEW_TITLE[role] .. "." }, nil, { hint = "Click to show it", glow = false })
    pg.roleChips[role] = b
    x = x + w + 4
  end
  pg.title = fs(pg, "GameFontNormal", "LEFT")
  pg.title:SetPoint("TOPLEFT", pg, "TOPLEFT", x + 10, -40)
  local search = CreateFrame("EditBox", nil, pg, "InputBoxTemplate")
  search:SetSize(134, 20)
  search:SetPoint("TOPLEFT", pg, "TOPLEFT", 632, -37)
  search:SetAutoFocus(false)
  search:SetMaxLetters(24)
  search.hint = fs(search, "GameFontDisableSmall")
  search.hint:SetPoint("LEFT", search, "LEFT", 2, 0)
  search.hint:SetText("Search names")
  search:SetScript("OnTextChanged", function(self)
    local t = self:GetText()
    V.search = type(t) == "string" and t or ""
    if V.search == "" then self.hint:Show() else self.hint:Hide() end
    V.offset = 0
    buildRows()
  end)
  search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  pg.search = search
  hover(search, "Search names", { "Type part of a name or guild to find them." }, nil, { hint = "Click to type" })

  pg.bandChips = {}
  x = 12
  for _, band in ipairs(HPI.ROLE_BANDS) do
    local w = 14 + 6 * #band.label
    local b = chip(pg, band.label, w, 18, function()
      rdb().band = band.key
      V.offset = 0
      buildRows()
    end)
    b:SetPoint("TOPLEFT", pg, "TOPLEFT", x, -60)
    b.band = band.key
    hover(b, band.label, { band.lo and ("Only players of level " .. band.label .. ".") or "Players of every level." },
      nil, { hint = "Click to show them", glow = false })
    pg.bandChips[#pg.bandChips + 1] = b
    x = x + w + 3
  end

  pg.classX = x + 14
  pg.classChips = {}
  local function classChip(class)
    local b
    if class then
      b = CreateFrame("Button", nil, pg)
      b:SetSize(20, 18)
      b.w, b.label = 20, false
      b.face = solid(b:CreateTexture(nil, "BACKGROUND"), { 0.1, 0.085, 0.06, 0.95 })
      b.face:SetAllPoints(b)
      b.icon = b:CreateTexture(nil, "ARTWORK")
      b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -1)
      b.icon:SetSize(16, 16)
      if not (HPI.ClassIcon and HPI.ClassIcon(b.icon, class)) then
        b.label = fs(b, "GameFontNormalSmall", "CENTER")
        b.label:SetAllPoints(b)
        b.label:SetText(CLASS_WORD[class]:sub(1, 2))
      end
      b.active = solid(b:CreateTexture(nil, "BORDER"), { 0.32, 0.25, 0.08, 0.9 })
      b.active:SetAllPoints(b)
      b.active:Hide()
      b.edge = solid(b:CreateTexture(nil, "OVERLAY"), B.EDGE)
      b.edge:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
      b.edge:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
      b.edge:SetHeight(2)
      b.edge:Hide()
      b:SetScript("OnClick", function()
        local d = rdb()
        d.class[V.role] = d.class[V.role] ~= class and class or nil
        V.offset = 0
        buildRows()
      end)
    else
      b = chip(pg, "All classes", 74, 18, function() rdb().class[V.role] = nil; V.offset = 0; buildRows() end)
      b.w = 74
    end
    b.class = class or false
    hover(b, class and CLASS_WORD[class] or "All classes", { class and ("Only " .. CLASS_WORD[class]:lower() ..
      "s on this board. Click again for every class.") or "Every class on this board." }, nil,
      { hint = "Click to show them", glow = false })
    pg.classChips[#pg.classChips + 1] = b
  end
  classChip(nil)
  for _, c in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    classChip(c)
  end
  pg.unknown = chip(pg, "Spec not known", 98, 18, function()
    local d = rdb()
    d.unknown = d.unknown == false
    V.offset = 0
    buildRows()
  end)
  pg.unknown:SetPoint("TOPLEFT", pg, "TOPLEFT", 668, -60)
  hover(pg.unknown, "Spec not known", { "Players with no talents read and no spec guess, greyed, under every role " ..
    "their class can do. Click to hide or show them." }, nil, { hint = "Click to turn it on or off", glow = false })
  local ln = solid(pg:CreateTexture(nil, "ARTWORK"), B.LINE)
  ln:SetPoint("TOPLEFT", pg, "TOPLEFT", 8, -82); ln:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -8, -82); ln:SetHeight(1)
  pg.heads = {}
  local help = { rank = "Their place on this board.", name = "Click a name for their card.", guild = "Their guild.",
    spec = "Their spec (? = guessed: no talents read yet; Bear? = a Feral druid, bear or cat not known).",
    level = "Their level.", score = "Tank: " .. HPI.ROLEVIEW_HOW.tank .. " Damage: " .. HPI.ROLEVIEW_HOW.dps,
    number = (HPI.HEALER_CS_HOW or "ChaseScore") .. ". Gear only.",
    hp = "Healing from their gear: items, enchants and set bonuses. Never buffs.",
    mana = "Base mana + Intellect from gear x 15 (classic - may differ) + mana on items. ~ = about.",
    mp5 = "Mana per 5 sec from their gear and set bonuses.", ilvl = "Their average item level.",
    seen = "Where and when they were last seen." }
  local TITLE = { rank = "Place", name = "Name", guild = "Guild", spec = "Spec", level = "Level",
    score = HPI.BRAND, number = "ChaseScore", hp = "Healing power", mana = "Mana (gear)", mp5 = "mp5",
    ilvl = "Item level", seen = "Last seen" }
  for _, key in ipairs(HPI.ROLEVIEW_CELL_KEYS) do
    local h = CreateFrame("Button", nil, pg)
    h:SetSize(40, 16)
    h.label = fs(h, "GameFontNormalSmall", "LEFT")
    h.label:SetAllPoints(h)
    hover(h, TITLE[key] or key, { help[key] }, nil, { hint = false, brighten = h.label })
    pg.heads[key] = h
  end
  pg.rows = {}
  for i = 1, RV.ROWS do pg.rows[i] = makeRow(pg, -RV.TOP - (i - 1) * RV.ROW_H, i % 2 == 0) end

  pg.pinLine = solid(pg:CreateTexture(nil, "ARTWORK"), B.LINE)
  pg.pinLine:SetPoint("TOPLEFT", pg, "TOPLEFT", 8, -RV.PIN_Y + 3); pg.pinLine:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -8, -RV.PIN_Y + 3)
  pg.pinLine:SetHeight(1)
  pg.pinned = makeRow(pg, -RV.PIN_Y, false)
  pg.pinned:Hide()
  pg.empty = fs(pg, "GameFontHighlight", "CENTER")
  pg.empty:SetPoint("TOP", pg, "TOP", 0, -200)
  pg.empty:SetWidth(B.W - 80)
  pg.empty:SetTextColor(0.6, 0.6, 0.62)
  pg.empty:Hide()
  pg.footer = fs(pg, "GameFontDisableSmall", "LEFT")
  pg.footer:SetPoint("BOTTOMLEFT", pg, "BOTTOMLEFT", 12, 5)
  pg.wheel = function(delta)
    local max = math.max(0, #V.rows - RV.ROWS)
    local off = math.max(0, math.min(max, V.offset - delta * B.WHEEL))
    if off ~= V.offset then V.offset = off; paint() end
  end
  layoutHeads()
end

local function refresh()
  if page then layoutHeads() end
  buildRows()
end

HPI.RoleViewTab = HPI.WindowAddTab("healers", build, refresh, { label = "Roles", order = 25 })
