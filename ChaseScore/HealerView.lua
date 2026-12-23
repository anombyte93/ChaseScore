




local ADDON, HPI = ...

local floor = math.floor
local function round(x) return floor(x + 0.5) end
local function num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function th(x) return HPI.Thousands and HPI.Thousands(x) or tostring(round(x)) end
local GOLD, WHITE, GREY, GREEN = "ffd100", "e8e8e8", "8a8a90", "40c040"
HPI.HEALER_LINE_CHARS = 108

local function mp5Text(v) return v == floor(v) and tostring(v) or string.format("%.1f", v) end




function HPI.HealerWhyEntries(st)
  local E = {}
  st = type(st) == "table" and st or {}
  local card = st.card
  local class = (type(card) == "table" and card.class) or st.class
  if not (HPI.IsHealerClass and HPI.IsHealerClass(class)) then return E end
  local rec = st.p
  if not rec and st.own and HPI.OwnRecord then rec = HPI.OwnRecord() end
  local spec = (type(card) == "table" and card.spec) or (st.nums and st.nums.spec)
  local function line(text, hex, right, rhex)
    text = tostring(text)
    if right or #text <= HPI.HEALER_LINE_CHARS then
      E[#E + 1] = { kind = "line", text = text, hex = hex or WHITE, right = right, rhex = rhex or GREY }
      return
    end
    local first = true
    while #text > 0 do
      local room = HPI.HEALER_LINE_CHARS - (first and 0 or 2)
      local piece = text
      if #text > room then
        local at = room
        while at > 1 and text:sub(at, at) ~= " " do at = at - 1 end
        if at <= 1 then at = room end
        piece = text:sub(1, at)
      end
      text = text:sub(#piece + 1):gsub("^%s+", "")
      E[#E + 1] = { kind = "line", text = (first and "" or "  ") .. piece:gsub("%s+$", ""), hex = hex or WHITE }
      first = false
    end
  end
  local s = HPI.HealerFor and HPI.HealerFor(rec or { class = class }, card)
  if not s then
    E[#E + 1] = { kind = "head", text = "Healer" }
    line("Healing power and mana: still reading their gear.", GREY)
    return E
  end
  local isHealer = HPI.IsHealerSpec(class, spec)
  local cs = isHealer and HPI.HealerScore(card, class, spec) or nil
  E[#E + 1] = { kind = "head", text = "Healer", right = cs and ("CS " .. th(cs)) or nil }
  local right
  if isHealer and HPI.HealerRows then
    local okr, rows, hm = pcall(HPI.HealerRows, HPI.db, { minLevel = 0, own = HPI.BoardOwnOpts and HPI.BoardOwnOpts() })
    if okr and type(rows) == "table" then
      local key = st.key
      for _, r in ipairs(rows) do
        if r.key == key then
          right = #rows <= 1 and "first healer seen" or (HPI.Ordinal(r.rank) .. " of " .. (type(hm) == "table" and hm.bands and hm.bands[r.band] or #rows) .. " healers seen")
        end
      end
    end
  end
  line(HPI.HealerLine(s), WHITE, right, GREY)
  line("Intellect " .. th(s.int) .. ", Spirit " .. th(s.spi) .. " from gear", "c8c8c8")
  local lv = (s.baseAbout and "about, scaled by level" or "level 60, Forever client")
  line("Mana = base " .. th(s.base or 0) .. " (" .. lv .. ") + Intellect " .. th(s.int) .. " x " ..
    HPI.HEAL_MANA_PER_INT .. " = " .. th(s.intMana) .. " (classic - may differ) + " .. th(s.flat) .. " on items", "c8c8c8")
  local set = s.set or {}
  if set.sets and set.sets[1] then
    local bits = {}
    for _, k in ipairs({ { "HEALING", "healing" }, { "MP5", "mp5" }, { "INT", "Intellect" }, { "SPI", "Spirit" },
      { "MANA", "mana" } }) do
      if num(set[k[1]]) and set[k[1]] > 0 then bits[#bits + 1] = "+" .. th(set[k[1]]) .. " " .. k[2] end
    end
    line("Set bonuses counted: " .. table.concat(bits, ", "), GREEN)
  end

  line("Raw healing composite (not CS): " .. HPI.HEALER_FORMULA .. " = " .. th(s.number) .. ".", "c8c8c8")
  if not isHealer then
    line("Not a healing spec (" .. (HPI.SpecLabel and HPI.SpecLabel(class, spec) or tostring(spec)) ..
      "): not on the Healers board.", GREY)
  end
  line("Gear only: items, enchants and set bonuses. Never buffs, talents or the character sheet." ..
    (s.partial and " Some items are still loading (~)." or ""), GREY)
  return E
end

if type(HPI.WhyEntries) == "function" then
  local baseEntries = HPI.WhyEntries
  HPI.WhyEntries = function(st)
    local E = baseEntries(st)
    if type(E) ~= "table" then return E end
    local ok, add = pcall(HPI.HealerWhyEntries, st)
    if not ok or type(add) ~= "table" or not add[1] then return E end
    local at = #E + 1
    for i, e in ipairs(E) do if e.kind == "head" and e.text == "How the score works" then at = i; break end end
    for j, e in ipairs(add) do table.insert(E, at + j - 1, e) end
    return E
  end
end
if type(HPI.WhyHowLines) == "function" then
  local baseHow = HPI.WhyHowLines

  HPI.WhyHowLines = function(class, spec)
    local out = baseHow(class, spec)
    if type(out) ~= "table" or (class and spec) then return out end
    out[#out + 1] = HPI.HEALER_HOW_LINE
    return out
  end
end


function HPI.HealerCells(r)
  r = type(r) == "table" and r or {}
  local about = r.about and "~" or ""
  return {
    rank = num(r.rank) and tostring(r.rank) or "",
    name = HPI.BoardColorName and HPI.BoardColorName(r.name or "?", r.class) or tostring(r.name or "?"),
    guild = r.guild or "",
    spec = ((HPI.SpecShort and HPI.SpecShort(r.class, r.spec)) or tostring(r.spec or "")) .. (r.guessed and "?" or ""),
    level = num(r.level) and tostring(r.level) or "",
    number = num(r.number) and (about .. th(HPI.CapScore(r.number))) or "-",
    hp = num(r.hp) and (about .. th(r.hp)) or "-",
    mana = num(r.mana) and ((r.about or r.baseAbout) and "~" or "") .. th(r.mana) or "-",
    mp5 = num(r.mp5) and mp5Text(r.mp5) or "-",
    ilvl = num(r.ilvl) and (HPI.IlvlText and HPI.IlvlText(r.ilvl) or string.format("%.1f", r.ilvl)) or "-",
  }
end


if not (HPI.IsForever and HPI.IsForever()) or not HPI.WindowAddTab then return end

local B = HPI.BOARD
local chip, setPicked, solid, fs = HPI.UIChip, HPI.UIPicked, HPI.UISolid, HPI.UIText
local function hex(text, h) return "|cff" .. h .. tostring(text) .. "|r" end
local function hover(...) if HPI.Hoverable then return HPI.Hoverable(...) end end
local function openWhy(key)
  if type(key) == "string" and HPI.SheetOpen then pcall(HPI.SheetOpen, key, nil, true, "why") end
end

local HV = { ROWS = 24, ROW_H = 16, TOP = 84 }
HPI.HEALERVIEW = HV
HV.COLS = {
  { key = "rank", x = 4, w = 24, justify = "RIGHT", head = "#" },
  { key = "name", x = 34, w = 130, justify = "LEFT", head = "Name" },
  { key = "guild", x = 168, w = 96, justify = "LEFT", head = "Guild" },
  { key = "spec", x = 268, w = 74, justify = "LEFT", head = "Spec" },
  { key = "level", x = 344, w = 30, justify = "CENTER", head = "Level" },
  { key = "number", x = 378, w = 62, justify = "RIGHT", head = "CS" },
  { key = "hp", x = 446, w = 84, justify = "RIGHT", head = "Healing power" },
  { key = "mana", x = 536, w = 76, justify = "RIGHT", head = "Mana (gear)" },
  { key = "mp5", x = 618, w = 40, justify = "RIGHT", head = "mp5" },
  { key = "ilvl", x = 664, w = 62, justify = "RIGHT", head = "Item level" },
}
local HEAD_HELP = { rank = "Their place among the healers you have seen.", name = "Click a name for their card's Why tab.",
  guild = "Their guild.", spec = "Their healing spec (? = guessed: no talents read yet).", level = "Their level.",
  number = HPI.HEALER_CS_HOW .. ". Gear only.",
  hp = "Healing from their gear: items, enchants and set bonuses. Never buffs.",
  mana = "Base mana + Intellect from gear x 15 (classic - may differ) + mana on items. ~ = about.",
  mp5 = "Mana per 5 sec from their gear and set bonuses.", ilvl = "Their average item level." }
local H = { top = false, search = "", offset = 0, rows = {}, meta = {} }
local hpage

local function paint()
  if not hpage then return end
  for i, f in ipairs(hpage.rows) do
    local r = H.rows[H.offset + i]
    if r then
      local c = HPI.HealerCells(r)
      f.cells.rank:SetText(hex(c.rank, r.rank <= 3 and GOLD or GREY))
      f.cells.name:SetText(c.name)
      f.cells.guild:SetText(hex(c.guild, GREY))
      f.cells.spec:SetText(hex(c.spec, WHITE))
      f.cells.level:SetText(hex(c.level, WHITE))
      f.cells.number:SetText(hex(c.number, GOLD))
      f.cells.hp:SetText(hex(c.hp, WHITE))
      f.cells.mana:SetText(hex(c.mana, WHITE))
      f.cells.mp5:SetText(hex(c.mp5, WHITE))
      f.cells.ilvl:SetText(hex(c.ilvl, WHITE))
      if r.self then f.own:Show() else f.own:Hide() end
      f.data = r
      f:Show()
    else
      f.data = false
      f:Hide()
    end
  end
  local m = H.meta
  hpage.footer:SetText(tostring(m.shown or 0) .. " healers shown" .. ((m.guessed or 0) > 0 and
    (", " .. m.guessed .. " with a guessed spec (?)") or "") .. ". " .. HPI.HEALER_CS_HOW .. ".")
  if #H.rows == 0 then
    hpage.empty:SetText("Healers you look at show here: Holy and Discipline priests, Holy paladins, Restoration druids " ..
      "and shamans.")
    hpage.empty:Show()
  else hpage.empty:Hide() end
  setPicked(hpage.top, H.top)
end

local function buildRows()
  local rows, meta
  local ok, r, m = pcall(HPI.HealerRows, HPI.db, { topLevelOnly = H.top, search = H.search ~= "" and H.search or nil,
    own = HPI.BoardOwnOpts and HPI.BoardOwnOpts() or nil })
  if ok and type(r) == "table" then rows, meta = r, m end
  H.rows, H.meta = rows or {}, type(meta) == "table" and meta or {}
  H.offset = math.max(0, math.min(H.offset, #H.rows - HV.ROWS))
  paint()
end
HPI.HealerViewRefresh = buildRows

local function rowTip(self)
  local r = rawget(self, "data")
  if type(r) ~= "table" then return {} end
  local out = { (r.about and "~" or "") .. "Healing power " .. th(r.hp) .. ", Mana " .. ((r.about or r.baseAbout) and "~" or "") ..
    th(r.mana) .. " (gear), mp5 " .. mp5Text(r.mp5), HPI.BRAND .. " " .. (num(r.number) and th(HPI.CapScore(r.number)) or "-") }
  if num(r.rankRaw) and r.rankRaw > 1000 then out[#out + 1] = "raw CS " .. th(r.rankRaw) end
  if r.guessed then out[#out + 1] = "Spec guessed: no talents read yet." end
  return out
end

local function row(pg, i)
  local f = CreateFrame("Button", nil, pg)
  f:SetSize(B.ROW_W, HV.ROW_H)
  f:SetPoint("TOPLEFT", pg, "TOPLEFT", B.ROW_X, -HV.TOP - (i - 1) * HV.ROW_H)
  f.stripe = solid(f:CreateTexture(nil, "BACKGROUND"), B.STRIPE)
  f.stripe:SetAllPoints(f)
  if i % 2 == 1 then f.stripe:Hide() end
  f.own = solid(f:CreateTexture(nil, "BORDER"), B.OWN)
  f.own:SetAllPoints(f)
  f.own:Hide()
  f.cells = {}
  for _, col in ipairs(HV.COLS) do
    local c = fs(f, "GameFontHighlightSmall", col.justify)
    c:SetPoint("LEFT", f, "LEFT", col.x, 0)
    c:SetWidth(col.w)
    f.cells[col.key] = c
  end
  f.data = false
  f:SetScript("OnClick", function(self) if type(self.data) == "table" then openWhy(self.data.key) end end)
  hover(f, function(self) local r = rawget(self, "data"); return type(r) == "table" and r.name or "" end, rowTip, nil,
    { hint = "Click to open their card's Why tab", brighten = f.cells.name })
  return f
end

local function build(pg)
  hpage = pg
  pg.title = fs(pg, "GameFontNormal", "LEFT")
  pg.title:SetPoint("TOPLEFT", pg, "TOPLEFT", 12, -40)
  pg.title:SetText("Healers, ranked by " .. HPI.BRAND .. " with their spec's weights")
  pg.top = chip(pg, "Level 60", 62, 20, function() H.top = not H.top; H.offset = 0; buildRows() end)
  pg.top:SetPoint("TOPLEFT", pg, "TOPLEFT", 558, -37)
  hover(pg.top, "Level 60", { "Shows only level 60 healers." }, nil, { hint = "Click to turn it on or off", glow = false })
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
    H.search = type(t) == "string" and t or ""
    if H.search == "" then self.hint:Show() else self.hint:Hide() end
    H.offset = 0
    buildRows()
  end)
  search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  pg.search = search
  hover(search, "Search names", { "Type part of a name or guild to find them." }, nil, { hint = "Click to type" })
  local ln = solid(pg:CreateTexture(nil, "ARTWORK"), B.LINE)
  ln:SetPoint("TOPLEFT", pg, "TOPLEFT", 8, -62); ln:SetPoint("TOPRIGHT", pg, "TOPRIGHT", -8, -62); ln:SetHeight(1)
  pg.heads = {}
  for _, col in ipairs(HV.COLS) do
    local h = CreateFrame("Button", nil, pg)
    h:SetSize(col.w, 16)
    h:SetPoint("TOPLEFT", pg, "TOPLEFT", B.ROW_X + col.x, -66)
    h.label = fs(h, "GameFontNormalSmall", col.justify)
    h.label:SetAllPoints(h)
    h.label:SetText(col.head)
    hover(h, col.key == "rank" and "Place" or col.head, { HEAD_HELP[col.key] }, nil, { hint = false, brighten = h.label })
    pg.heads[col.key] = h
  end
  pg.rows = {}
  for i = 1, HV.ROWS do pg.rows[i] = row(pg, i) end
  pg.empty = fs(pg, "GameFontHighlight", "CENTER")
  pg.empty:SetPoint("TOP", pg, "TOP", 0, -200)
  pg.empty:SetWidth(B.W - 80)
  pg.empty:SetTextColor(0.6, 0.6, 0.62)
  pg.empty:Hide()
  pg.footer = fs(pg, "GameFontDisableSmall", "LEFT")
  pg.footer:SetPoint("BOTTOMLEFT", pg, "BOTTOMLEFT", 12, 5)
  pg.wheel = function(delta)
    local max = math.max(0, #H.rows - HV.ROWS)
    local off = math.max(0, math.min(max, H.offset - delta * B.WHEEL))
    if off ~= H.offset then H.offset = off; paint() end
  end
end



if not HPI.RoleViewTab then
  HPI.WindowAddTab("healers", build, function() buildRows() end, { label = "Healers", order = 25 })
end


function HPI.HealerBoardTab() return "healers" end
