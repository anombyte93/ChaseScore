













local ADDON, HPI = ...

if not HPI.IsForever() then return end

local B = HPI.BOARD
if not (B and HPI.WindowAddTab and HPI.UIChip) then return end

local IV = { LIST_X = 10, LIST_Y = -40, LIST_W = 172, ITEM_H = 24, DIV_X = 192, X = 206, W = 560, TITLE_Y = -40,
  BODY_GAP = 14, LINE_GAP = 8, PIC_GAP = 16, SHOW_Y = -360, TRY_Y = -412, RESULT_Y = -462, SHOW_N = 4, TRY_N = 6,
  LINES_N = 6, DEMO_SECS = 8, LINE_FONT = "GameFontHighlight", NOTE_FONT = "GameFontHighlight" }
HPI.INFOVIEW = IV
local GOLD, WHITE, GREY = B.HEX.GOLD, B.HEX.WHITE, B.HEX.GREY

local function hex(t, h) return "|cff" .. h .. tostring(t) .. "|r" end
local function num(v) return type(v) == "number" and v == v end
local function say(msg) HPI.Print(msg) end
local function calm() return not HPI.CanCompute or HPI.CanCompute() end
local function chipW(text) return 18 + 7 * #text end
local function rgb(h)
  if HPI.RGB then return HPI.RGB(h) end
  return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255
end

local page
local S = { topic = "start", demo = nil, demoToken = 0, more = false }



local function ownWhy()
  local key = HPI.OwnKey and HPI.OwnKey()
  if not key then say("Your name is not readable yet; try again in a moment."); return end
  if not (HPI.SheetOpen and HPI.SheetOpen(key, nil, true, "why")) then
    say(calm() and "Your gear is not read yet; try again in a moment." or "Not while fighting.")
  end
end
local function ownCard()
  local key = HPI.OwnKey and HPI.OwnKey()
  if not key then say("Your name is not readable yet; try again in a moment."); return end
  if not (HPI.SheetOpen and HPI.SheetOpen(key)) then
    say(calm() and "Your gear is not readable yet; try again in a moment." or "Not while fighting.")
  end
end

local function setResult(text)
  if page and page.result then page.result:SetText(text or "") end
end


function HPI.InfoRun(cmd)
  if type(cmd) ~= "string" then return false end
  say("Info: ran " .. cmd)
  local msg = cmd:gsub("^/%a+%s*", "")
  local ok = pcall(HPI.Slash, msg)
  setResult(ok and ("Ran " .. cmd .. ". Its answer is in your chat.") or ("Ran " .. cmd .. "."))
  return ok
end


function HPI.InfoPrefill(text)
  local open = ChatFrame_OpenChat
  if type(open) == "function" and pcall(open, text) then
    setResult("It is in your chat box. Press Enter to send it.")
    return true
  end
  say("Type " .. text .. " in chat.")
  setResult("Type " .. text .. " in chat.")
  return false
end


local function showOwnTip(btn)
  local t = GameTooltip
  if not t then return end
  local lines = HPI.OwnLines and select(2, pcall(HPI.OwnLines, false)) or nil
  pcall(function()
    t:SetOwner(btn, "ANCHOR_RIGHT")
    t:ClearLines()
    t:AddLine("Your hover box, as others with " .. HPI.BRAND .. " see you", 1, 0.82, 0)
    local n = 0
    for _, l in ipairs(type(lines) == "table" and lines or {}) do
      if type(l) == "table" and l.text then
        n = n + 1
        local r, g, b = HPI.RGB(l.hex or WHITE)
        if l.right then
          local rr, rg, rb = HPI.RGB(l.rhex or GREY)
          t:AddDoubleLine(l.text, l.right, r, g, b, rr, rg, rb)
        else t:AddLine(l.text, r, g, b) end
      end
    end
    if n == 0 then t:AddLine("Open your card once and your own gear is read.", 0.8, 0.8, 0.8) end
    t:Show()
  end)
  setResult("This is your own hover box. Point at a player to see theirs.")
end


local demo
function HPI.InfoDemoFrame() return demo end
function HPI.InfoDemoState() return S.demo end

local function targetLine()
  local id = HPI.Identity and HPI.Identity("target")
  if not id then return nil end
  local p = HPI.db.players[id.key]
  if type(p) ~= "table" and HPI.KeyForGUID then
    local k = HPI.KeyForGUID(id.guid)
    p = k and HPI.db.players[k]
  end
  if type(p) ~= "table" then return false end

  local rec = HPI.PlateRecord and HPI.PlateRecord(p, id.key, HPI.db.players, HPI.Now(), HPI.db.settings.platePct)
  local rs = HPI.PlateRatScore and HPI.PlateRatScore(p)
  if rec or rs then
    local bits = {}
    if rec then bits[#bits + 1] = rec.text end
    if rs then bits[#bits + 1] = hex(HPI.BRAND .. " " .. rs.text, rs.hex) end
    return table.concat(bits, "  "), rec and rec.crownKind or nil
  end
  local pts = type(p.pts) == "table" and p.pts or nil
  if pts and (num(pts.ilvl) or num(pts.points)) then
    local bits = {}
    if num(pts.ilvl) then bits[#bits + 1] = "Item level " .. HPI.IlvlText(pts.ilvl) end
    if num(pts.points) then bits[#bits + 1] = HPI.BRAND .. " " .. HPI.Thousands(HPI.ShowCard(pts, p.level)) end
    return table.concat(bits, "  "), nil
  end
  return false
end

local function demoOn(plate, text, kind)
  if not demo then
    demo = CreateFrame("Frame", nil, plate)
    demo:SetSize(1, 1)
    demo.line = demo:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    demo.line:SetPoint("BOTTOM", demo, "BOTTOM", 0, 0)
    demo.crown = demo:CreateTexture(nil, "OVERLAY")
    demo.crown:SetSize(14, 14)
    demo.crown:SetTexture(HPI.PLATE_CROWN or "Interface\\GroupFrame\\UI-Group-LeaderIcon")
    demo.crown:SetPoint("RIGHT", demo.line, "LEFT", -2, 0)
  end
  pcall(demo.SetParent, demo, plate)
  demo:ClearAllPoints()
  demo:SetPoint("BOTTOM", plate, "TOP", 0, 22)
  pcall(demo.SetFrameStrata, demo, "HIGH")
  demo.line:SetText(text)
  demo.line:SetTextColor(1, 1, 1)
  if kind == "silver" then demo.crown:SetVertexColor(0.78, 0.8, 0.83) else demo.crown:SetVertexColor(1, 1, 1) end
  if kind then demo.crown:Show() else demo.crown:Hide() end
  demo:Show()
  S.demoToken = S.demoToken + 1
  local token = S.demoToken
  HPI.After(IV.DEMO_SECS, function() if demo and S.demoToken == token then demo:Hide() end end)
end



function HPI.InfoDemoPlate()
  if not calm() then say("Not while fighting."); setResult("Not while fighting."); S.demo = "fight"; return "fight" end
  local plate
  if HPI.Safe(UnitIsPlayer, "target") == true and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
    plate = HPI.Safe(C_NamePlate.GetNamePlateForUnit, "target")
  end
  if type(plate) == "table" and not HPI.IsSecret(plate) then
    local text, kind = targetLine()
    if text then
      demoOn(plate, text, kind)
      S.demo = "target"
      setResult("Look over your target's nameplate: their line shows for a few seconds.")
      return "target"
    end
    setResult("Your target's gear is not read yet. The example here is a record holder's plate.")
  else
    setResult("No player targeted, so the example here shows how it looks. Target a player and click again.")
  end
  if page and page.mock then page.mock:Show() end
  S.demo = "page"
  return "page"
end



local function notes(parent, x, w, words)
  local out, prev = {}, nil
  for i, text in ipairs(words) do
    local t = HPI.UIText(parent, IV.NOTE_FONT, "LEFT")
    pcall(t.SetWordWrap, t, true)
    pcall(t.SetJustifyV, t, "TOP")
    t:SetWidth(w)
    if prev then t:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -IV.LINE_GAP)
    else t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -6) end
    t:SetText(text)
    out[i], prev = t, t
  end
  return out
end


local function hoverBox(parent, w, h, title, lines)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(w, h)
  if HPI.Hoverable then HPI.Hoverable(f, title, lines, nil, { hint = false }) end
  return f
end



local function buildMock(parent)
  local solid, fs = HPI.UISolid, HPI.UIText
  local m = CreateFrame("Frame", nil, parent)
  m:SetSize(IV.W, 132)
  m.bar = solid(m:CreateTexture(nil, "ARTWORK"), { 0.78, 0.12, 0.1, 1 })
  m.bar:SetSize(150, 10)
  m.bar:SetPoint("TOPLEFT", m, "TOPLEFT", 60, -64)
  m.barEdge = solid(m:CreateTexture(nil, "BORDER"), { 0, 0, 0, 1 })
  m.barEdge:SetPoint("TOPLEFT", m.bar, "TOPLEFT", -1, 1)
  m.barEdge:SetPoint("BOTTOMRIGHT", m.bar, "BOTTOMRIGHT", 1, -1)
  m.name = fs(m, "GameFontNormalSmall", "CENTER")
  m.name:SetPoint("BOTTOM", m.bar, "TOP", 0, 3)
  m.name:SetText(hex("Example player", "f58cba"))
  m.score = fs(m, "GameFontNormal", "CENTER")
  m.score:SetPoint("TOP", m.bar, "BOTTOM", 0, -2)
  m.score:SetText(hex("962", HPI.RatScoreHex and HPI.RatScoreHex(962) or "ff8000"))
  m.rank = m:CreateTexture(nil, "OVERLAY")
  m.rank:SetSize(14, 14)
  m.rank:SetTexture((HPI.RankBadgePath and HPI.RankBadgePath(10)) or "Interface\\PvPRankBadges\\PvPRank10")
  m.rank:SetPoint("RIGHT", m.name, "LEFT", -8, 0)
  m.ring = m:CreateTexture(nil, "ARTWORK")
  m.ring:SetSize(26, 26)
  m.ring:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  pcall(m.ring.SetBlendMode, m.ring, "ADD")
  pcall(m.ring.SetVertexColor, m.ring, 1, 0.82, 0.2, 0.9)
  m.ring:SetPoint("CENTER", m.rank, "CENTER", 0, 0)
  m.line = fs(m, "GameFontNormalSmall", "CENTER")
  m.line:SetPoint("BOTTOM", m.name, "TOP", 0, 6)
  m.line:SetText(hex("#1 Holy, #1 iLvl", GOLD))
  m.line:SetTextColor(1, 1, 1)
  m.crown = m:CreateTexture(nil, "OVERLAY")
  m.crown:SetSize(14, 14)
  m.crown:SetTexture(HPI.PLATE_CROWN or "Interface\\GroupFrame\\UI-Group-LeaderIcon")
  m.crown:SetPoint("RIGHT", m.line, "LEFT", -2, 0)
  m.notes = notes(m, 290, IV.W - 290, {
    hex("Crown", GOLD) .. ": the best of their class and spec.",
    hex("Badge", GOLD) .. ": PvP rank. Gold ring at rank 10 and up.",
    hex("Number", GOLD) .. ": their " .. HPI.BRAND .. ", in its band colour.",
  })
  return m
end


local function buildMockTip(parent)
  local solid, fs = HPI.UISolid, HPI.UIText
  local m = CreateFrame("Frame", nil, parent)
  m:SetSize(IV.W, 138)
  m.box = CreateFrame("Frame", nil, m)
  m.box:SetPoint("TOPLEFT", m, "TOPLEFT", 0, 0)
  m.box:SetSize(262, 138)
  m.edge = solid(m.box:CreateTexture(nil, "BACKGROUND"), { 0.5, 0.5, 0.55, 0.9 })
  m.edge:SetPoint("TOPLEFT", m.box, "TOPLEFT", -1, 1)
  m.edge:SetPoint("BOTTOMRIGHT", m.box, "BOTTOMRIGHT", 1, -1)
  m.bg = solid(m.box:CreateTexture(nil, "BORDER"), { 0.02, 0.02, 0.06, 0.97 })
  m.bg:SetAllPoints(m.box)
  m.lines = {}
  local rows = {
    { hex("Example player", "f58cba"), nil },
    { (HPI.RankIcon and HPI.RankIcon(10) or "") .. " Holy Paladin 60", hex(HPI.BRAND .. " 962", "ff8000") },
    { "Item level 62.4, you 58.9", hex("1st of 41", GREY) },
    { hex("Enchanted 7 of 11", "ffd040"), nil },
    { hex("Record holder: #1 Holy", GOLD), nil },
    { hex("Dangerous", "ff8020"), nil },
    { hex("Hold Shift for more", GREY), nil },
  }
  for i, r in ipairs(rows) do
    local l = fs(m.box, "GameFontHighlightSmall", "LEFT")
    l:SetPoint("TOPLEFT", m.box, "TOPLEFT", 8, -8 - (i - 1) * 17)
    l:SetText(r[1])
    local rt = fs(m.box, "GameFontHighlightSmall", "RIGHT")
    rt:SetPoint("TOPRIGHT", m.box, "TOPRIGHT", -8, -8 - (i - 1) * 17)
    rt:SetText(r[2] or "")
    m.lines[i] = { l, rt }
  end
  m.side = notes(m, 280, IV.W - 280, {
    "Top: their spec, " .. HPI.BRAND .. " and place among that spec.",
    "Then their item level next to yours, and enchants.",
    "Hold Shift for everything else.",
  })
  return m
end


local function buildScore(parent)
  local solid, fs = HPI.UISolid, HPI.UIText
  local m = CreateFrame("Frame", nil, parent)
  m:SetSize(IV.W, 150)
  local function caption(text, y)
    local c = fs(m, "GameFontNormal", "LEFT")
    c:SetPoint("TOPLEFT", m, "TOPLEFT", 0, y)
    c:SetText(text)
    return c
  end

  m.ratCap = caption(HPI.BRAND, -2)
  local bands = {}
  for i = #(HPI.RAT_BANDS or {}), 1, -1 do bands[#bands + 1] = HPI.RAT_BANDS[i] end
  local QUAL = { "grey, like a poor item", "white, like a common item", "green, like an uncommon item",
    "blue, like a rare item", "purple, like an epic item", "orange, like a legendary item" }


  local pctBands = type(HPI.PCT_BANDS) == "table" and HPI.PCT_BANDS[1] ~= nil
  if pctBands then
    bands = {}
    for i = #HPI.PCT_BANDS, 1, -1 do bands[#bands + 1] = HPI.PCT_BANDS[i] end
  end
  m.rat = {}
  local SW = pctBands and math.floor((IV.W - 110) / #bands) or 66
  for i, b in ipairs(bands) do
    local lo = i == 1 and 0 or b[1]
    local hi = bands[i + 1] and (bands[i + 1][1] - 1) or nil
    local range = hi and (HPI.Thousands(lo) .. " to " .. HPI.Thousands(hi)) or (HPI.Thousands(lo) .. " and up")
    local say = { "The number shows " .. (QUAL[i] or "in this colour") .. "." }
    local tick = HPI.Thousands(lo)
    if pctBands then
      if lo >= 100 then range, tick = "#1, the record holder", "#1"
      elseif hi and hi == lo then range = "Better than " .. lo .. "% of their spec"
      else range = "Better than " .. lo .. "% to " .. (hi or 99) .. "% of their spec" end
      say = { "Level 60s of the same class and spec you have seen, " .. (b[3] or "") .. " as Warcraft Logs colours a parse.",
        "Under 10 seen of a spec the number keeps its old colour and says few seen." }
    end
    local seg = hoverBox(m, SW - 2, 12, range, say)
    seg:SetPoint("TOPLEFT", m, "TOPLEFT", 110 + (i - 1) * SW, -4)
    seg.fill = solid(seg:CreateTexture(nil, "ARTWORK"), { rgb(b[2]) })
    seg.fill:SetAllPoints(seg)
    seg.tick = fs(m, "GameFontHighlightSmall", "LEFT")
    seg.tick:SetPoint("TOPLEFT", seg, "BOTTOMLEFT", 0, -3)
    seg.tick:SetText(hex(tick, b[2]))
    m.rat[i] = seg
  end
  m.ratEnd = fs(m, "GameFontHighlightSmall", "RIGHT")
  m.ratEnd:SetPoint("TOPRIGHT", m.rat[#m.rat] or m, "BOTTOMRIGHT", 0, -3)
  m.ratEnd:SetText(pctBands and "" or hex("1,000", GOLD))

  m.wordCap = caption("The word", -50)
  local SB = HPI.SCORE_BANDS or { bad = { 0, 39 }, weak = { 40, 59 }, ok = { 60, 79 }, good = { 80, 100 } }
  local WORDS = { "bad", "weak", "ok", "good" }
  local MEAN = { bad = "Far from what the spec needs.", weak = "Some parts are missing or old.",
    ok = "Fine, with room to grow.", good = "Every part checks out." }
  m.word = {}
  local WW = 108
  for i, w in ipairs(WORDS) do
    local h = HPI.ScoreHex and HPI.ScoreHex(w) or "ffffff"
    local seg = hoverBox(m, WW - 2, 12, w .. ", " .. SB[w][1] .. " to " .. SB[w][2], { MEAN[w] })
    seg:SetPoint("TOPLEFT", m, "TOPLEFT", 110 + (i - 1) * WW, -52)
    seg.fill = solid(seg:CreateTexture(nil, "ARTWORK"), { rgb(h) })
    seg.fill:SetAllPoints(seg)
    seg.tick = fs(m, "GameFontHighlightSmall", "LEFT")
    seg.tick:SetPoint("TOPLEFT", seg, "BOTTOMLEFT", 0, -3)
    seg.tick:SetText(hex(w .. " " .. SB[w][1] .. "-" .. SB[w][2], h))
    m.word[i] = seg
  end

  m.partCap = caption("It checks", -100)
  local PARTS = {
    { "Gear fit", "The pieces carry the stats the spec uses, and the right weapon." },
    { "Spec", "The talents are a real build: one main tree, no points left over." },
    { "Gear level", "Average item level for their level." },
    { "Enchants", "Every slot that should have an enchant has one." },
  }
  m.parts = {}
  local x = 110
  for i, p in ipairs(PARTS) do
    local w = chipW(p[1]) + 6
    local f = hoverBox(m, w, 22, p[1], { p[2] })
    f:SetPoint("TOPLEFT", m, "TOPLEFT", x, -96)
    f.face = solid(f:CreateTexture(nil, "BACKGROUND"), { 0.1, 0.085, 0.06, 0.95 })
    f.face:SetAllPoints(f)
    f.label = fs(f, "GameFontNormal", "CENTER")
    f.label:SetPoint("CENTER", f, "CENTER", 0, 0)
    f.label:SetText(p[1])
    x = x + w + 6
    m.parts[i] = f
  end
  m.partHint = fs(m, "GameFontDisableSmall", "LEFT")
  m.partHint:SetPoint("TOPLEFT", m, "TOPLEFT", 110, -124)
  m.partHint:SetText("Hover a part or a colour to see what it means.")
  return m
end


local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local SRC_HEX = { sim = "40c040", pawn = "ffd030", healer_rule = "69ccf0", mine = "ffffff" }
local SRC_WORD = { sim = "Simmed for Forever", pawn = "Published scale", healer_rule = "Healing rule", mine = "Your own" }
local function specsOf(class)
  local out = {}
  for sp, row in pairs((HPI.WEIGHTS or {})[class] or {}) do if type(row) == "table" then out[#out + 1] = sp end end
  table.sort(out)
  return out
end
local function cellKind(class, spec)
  if HPI.WeightsMineOn and HPI.WeightsMineOn(class, spec) then return "mine" end
  local row = HPI.WEIGHTS and HPI.WEIGHTS[class] and HPI.WEIGHTS[class][spec]
  return type(row) == "table" and row.src or nil
end
local function buildWeights(parent)
  local solid, fs = HPI.UISolid, HPI.UIText
  local m = CreateFrame("Frame", nil, parent)
  local ROW, CW, CX = 17, 140, 96

  m.legend = {}
  local x = 0
  for i, k in ipairs({ "sim", "pawn", "mine" }) do
    local sw = solid(m:CreateTexture(nil, "ARTWORK"), { rgb(SRC_HEX[k]) })
    sw:SetSize(10, 10)
    sw:SetPoint("TOPLEFT", m, "TOPLEFT", x, -3)
    local t = fs(m, "GameFontHighlight", "LEFT")
    t:SetPoint("TOPLEFT", m, "TOPLEFT", x + 14, -2)
    t:SetText(SRC_WORD[k])
    m.legend[i] = { sw, t }
    x = x + 14 + 8 * #SRC_WORD[k] + 18
  end
  m.cells, m.rows = {}, {}
  local y = -24
  for _, class in ipairs(CLASS_ORDER) do
    local specs = specsOf(class)
    if specs[1] then
      local cn = fs(m, "GameFontHighlight", "LEFT")
      cn:SetPoint("TOPLEFT", m, "TOPLEFT", 0, y - 2)
      cn:SetText(hex((HPI.Rules and HPI.Rules.CLASS_NAMES and HPI.Rules.CLASS_NAMES[class]) or class,
        HPI.ClassHex and HPI.ClassHex(class) or "ffffff"))
      m.rows[#m.rows + 1] = cn
      for i, sp in ipairs(specs) do
        local label = HPI.SpecLabel and HPI.SpecLabel(class, sp) or sp
        local CW = #specs > 3 and math.floor(CW * 3 / #specs) or CW
        local c = hoverBox(m, CW - 6, ROW - 1, label, function()
          return { HPI.WeightsSourceLine and HPI.WeightsSourceLine(class, sp) or label }
        end)
        c:SetPoint("TOPLEFT", m, "TOPLEFT", CX + (i - 1) * CW, y)
        c.face = solid(c:CreateTexture(nil, "BACKGROUND"), { 1, 1, 1, 0.04 })
        c.face:SetAllPoints(c)
        c.dot = solid(c:CreateTexture(nil, "ARTWORK"), { 1, 1, 1, 1 })
        c.dot:SetSize(8, 8)
        c.dot:SetPoint("LEFT", c, "LEFT", 4, 0)
        c.label = fs(c, "GameFontHighlight", "LEFT")
        c.label:SetPoint("LEFT", c, "LEFT", 16, 0)
        c.class, c.spec = class, sp
        m.cells[#m.cells + 1] = c
      end
      y = y - ROW
    end
  end
  m:SetSize(IV.W, -y + 2)
  return m
end
local function paintWeights(m)
  for _, c in ipairs(m.cells) do
    local k = cellKind(c.class, c.spec) or "none"
    local h = SRC_HEX[k] or "8a8a90"
    c.label:SetText(hex((HPI.SpecShort and HPI.SpecShort(c.class, c.spec)) or c.spec, h))
    pcall(c.dot.SetColorTexture, c.dot, rgb(h))
  end
end
function HPI.InfoWeightCells() return page and page.pics and page.pics.weights and page.pics.weights.cells or {} end


local function buildPlayers(parent)
  local solid, fs = HPI.UISolid, HPI.UIText
  local m = CreateFrame("Frame", nil, parent)
  local rows = {
    { "1", "e6b422", "Holy Paladin", "PALADIN", 962 },
    { "2", "c0c0c8", "Fury Warrior", "WARRIOR", 948 },
    { "3", "c8803c", "Frost Mage", "MAGE", 921 },
    { "41", nil, "You, Prot Warrior", "WARRIOR", 770, true },
  }
  m.rows = {}
  for i, r in ipairs(rows) do
    local y = -(i - 1) * 20 - (r[6] and 8 or 0)
    local bg = solid(m:CreateTexture(nil, "BACKGROUND"), r[6] and { 0.32, 0.25, 0.08, 0.6 } or { 1, 1, 1, 0.04 })
    bg:SetPoint("TOPLEFT", m, "TOPLEFT", 0, y)
    bg:SetSize(330, 18)
    local rk = fs(m, "GameFontNormal", "CENTER")
    rk:SetPoint("TOPLEFT", m, "TOPLEFT", 4, y - 3)
    rk:SetWidth(26)
    rk:SetText(r[2] and hex(r[1], r[2]) or r[1])
    local sp = fs(m, "GameFontHighlight", "LEFT")
    sp:SetPoint("TOPLEFT", m, "TOPLEFT", 40, y - 3)
    sp:SetText(hex(r[3], HPI.ClassHex and HPI.ClassHex(r[4]) or "ffffff"))
    local n = fs(m, "GameFontHighlight", "RIGHT")
    n:SetPoint("TOPRIGHT", m, "TOPLEFT", 324, y - 3)
    n:SetText(hex(HPI.Thousands(HPI.CapScore(r[5])), HPI.RatScoreHex and HPI.RatScoreHex(r[5]) or "ffffff"))
    m.rows[i] = { bg, rk, sp, n }
  end
  m:SetSize(IV.W, 90)
  return m
end


local function buildCard(parent)
  local solid, fs = HPI.UISolid, HPI.UIText
  local m = CreateFrame("Frame", nil, parent)
  m.tabs = {}
  local x = 0
  for i, t in ipairs({ "Gear", "Over time", "Talents", "Notes" }) do
    local w = chipW(t) + 8
    local bg = solid(m:CreateTexture(nil, "BACKGROUND"), i == 1 and { 0.32, 0.25, 0.08, 0.9 } or { 0.1, 0.085, 0.06, 0.95 })
    bg:SetPoint("TOPLEFT", m, "TOPLEFT", x, 0)
    bg:SetSize(w, 22)
    local l = fs(m, "GameFontNormal", "CENTER")
    l:SetPoint("CENTER", bg, "CENTER", 0, 0)
    l:SetText(t)
    m.tabs[i] = { bg, l }
    x = x + w + 4
  end
  m:SetSize(IV.W, 24)
  return m
end


local function buildRecords(parent)
  local fs = HPI.UIText
  local m = CreateFrame("Frame", nil, parent)
  m.crown = m:CreateTexture(nil, "OVERLAY")
  m.crown:SetSize(16, 16)
  m.crown:SetTexture(HPI.PLATE_CROWN or "Interface\\GroupFrame\\UI-Group-LeaderIcon")
  m.crown:SetPoint("TOPLEFT", m, "TOPLEFT", 0, -1)
  m.line = fs(m, "GameFontHighlightLarge", "LEFT")
  m.line:SetPoint("TOPLEFT", m, "TOPLEFT", 22, 0)
  m.line:SetText(hex("#1 Holy Paladin", GOLD) .. "  " .. hex("1,000", HPI.RatScoreHex and HPI.RatScoreHex(1301) or "ff8000") ..
    "  " .. hex("was 1,000", GREY))
  m:SetSize(IV.W, 22)
  return m
end


local function buildGuilds(parent)
  local solid, fs = HPI.UISolid, HPI.UIText
  local m = CreateFrame("Frame", nil, parent)
  local share = { WARRIOR = 5, PALADIN = 3, HUNTER = 2, ROGUE = 3, PRIEST = 4, MAGE = 3, WARLOCK = 2, DRUID = 2 }
  local x, unit = 0, 10
  m.segs = {}
  for _, c in ipairs(CLASS_ORDER) do
    if share[c] then
      local t = solid(m:CreateTexture(nil, "ARTWORK"), { rgb(HPI.ClassHex and HPI.ClassHex(c) or "ffffff") })
      t:SetPoint("TOPLEFT", m, "TOPLEFT", x, -3)
      t:SetSize(share[c] * unit, 12)
      m.segs[#m.segs + 1] = t
      x = x + share[c] * unit
    end
  end
  m.cap = fs(m, "GameFontHighlight", "LEFT")
  m.cap:SetPoint("TOPLEFT", m, "TOPLEFT", x + 12, -2)
  m.cap:SetText("One colour per class")
  m:SetSize(IV.W, 20)
  return m
end





local MORE = { label = "More", more = true, what = "A few more lines about this, in place of the picture." }

HPI.INFO_TOPICS = {
  { id = "start", title = "Start here", pic = "tip", lines = {
      HPI.BRAND .. " scores a player's gear for their spec. Higher is better, and it is the same number everywhere.",
      "Target, inspect or group with a player and their gear is read. They then show in this window, on their " ..
        "nameplate and in your hover box.",
      "Hover anything in this window to see what it does. Pick a topic on the left to learn each part." },
    show = { { label = "Open my card", fn = ownCard, what = "Your own gear, item level and " .. HPI.BRAND .. "." },
      { label = "Open Players", tab = "players", what = "Everyone you have read, ranked." },
      { label = "What's new", fn = function() if HPI.NewsOpen then HPI.NewsOpen("info") end end,
        what = "What changed in the last updates." } } },


  { id = "score", title = "How the score works", pic = "score", lines = {
      HPI.BRAND .. " adds up the stats on their gear, weighted for their spec.",
      "1,000 is the best gear for their spec and level. Only gear and enchants count." },
    more = function() return HPI.InfoScoreMore() end,
    show = { { label = "Why my score", fn = ownWhy,
      what = "Your card's Why tab: each part of your score and every slot against the best item." }, MORE } },

  { id = "weights", title = "Weights", pic = "weights", lines = {
      "Each spec's weights say how much each stat is worth to it.",
      "Hover a spec to see where its numbers come from." },
    more = {
      "Type your own numbers on the Weights tab, then Save as my weights.",
      "Every score, rank and record then uses yours.",
      "Use source weights switches back; Reset to source forgets yours.",
      "Yours stay on your computer unless you turn on Share my weights." },
    show = { { label = "Open Weights", tab = "weights", what = "The Weights tab: every stat, its evidence and your own numbers." },
      MORE } },
  { id = "hover", title = "The hover box", pic = "tip", lines = {
      "Point at a player and this box shows." },
    more = {
      "With Shift, " .. HPI.BRAND .. " is green below you and red above you.",
      "Yellow: about the same as you.",
      "Record holder: a gold line, only for the top players.",
      "Last line: Easy, Even, Dangerous or Deadly to fight." },
    show = { { label = "Show my hover box", own = true, what = "Your own hover box, as others see you." }, MORE },
    seg = "tip" },
  { id = "plates", title = "Nameplates", pic = "plate", lines = {
      "What a player's nameplate shows, from their gear." },
    more = {
      "Gold crown: first. Silver crown: in the top percent.",
      "Everyone else shows only the number.",
      "Settings sets the top percent, 1 by default.",
      "A crown needs 5 players of that spec seen." },
    show = { { label = "Show on my target", plate = true,
      what = "Puts their label and " .. HPI.BRAND .. " over your target's nameplate for a few seconds." }, MORE },
    seg = "plate" },
  { id = "players", title = "Players table", pic = "players", lines = {
      "Everyone you have read, ranked by " .. HPI.BRAND .. ".",
      "Pick a class and spec to compare like with like.",
      "Your own row is lit and stays at the bottom." },
    more = {
      "Sort by " .. HPI.BRAND .. ", item level or most progressed.",
      "Guild and Level 60 narrow the list.",
      "The search box finds a name or a guild.",
      "A blue dot: shared with you by another player." },
    show = { { label = "Open Players", tab = "players", what = "The ranked table of everyone you have read." }, MORE } },
  { id = "card", title = "Card", pic = "card", lines = {
      "A player's gear like the character pane, with " .. HPI.BRAND .. ".",
      "Hover a slot to see the item.",
      "Thumbs, stars and notes you leave come back when you meet them." },
    more = {
      "Over time: how their gear grew, week by week.",
      "Talents: their build, tree by tree.",
      "The arrow folds the card away." },
    show = { { label = "Open my card", fn = ownCard, what = "Your own card." }, MORE } },
  { id = "records", title = "Records", pic = "records", lines = {
      "The best " .. HPI.BRAND .. " and item level seen for every spec.",
      "A sound and a pop-up tell you when a record falls.",
      "Hover a record to see who held it before." },
    more = {
      "The best of each stat is kept for every class too.",
      "Recently broken shows who took a record and when.",
      "Click a record for their card." },
    show = { { label = "Open Records", tab = "records", what = "The record holders, by spec and class." },
      { label = "Play the record sound", fn = function() if HPI.PlayRecordSound then HPI.PlayRecordSound() end end,
        what = "The sound you hear as a record falls." }, MORE } },
  { id = "guilds", title = "Guilds", pic = "guilds", lines = {
      "Guilds ranked by their players' item level and " .. HPI.BRAND .. ".",
      "A guild needs 3 players with gear to get a place.",
      "Click a guild to see its players." },
    show = { { label = "Open Guilds", tab = "guilds", what = "Guilds ranked by their players' gear." } } },
  { id = "vet", title = "Vet", lines = {
      "Check a player before you invite them.",
      "Times you grouped, your thumbs and stars, their item level.",
      "After a run, give each player 1 to 5 stars." },
    more = {
      "Others with " .. HPI.BRAND .. " can answer too.",
      "Each answer says who said it.",
      "Their answers never change your numbers." },
    show = { { label = "Open Vet", tab = "vet", what = "Your history with a player, and what others say." }, MORE } },
  { id = "runs", title = "Runs", lines = {
      "Your dungeon runs, newest first.",
      "Pick a run: everyone side by side, damage, healing, deaths.",
      "Step through it one boss pull at a time." },
    more = {
      "Read from your combat log after each run.",
      "Interrupts, dispels and stars are there too.",
      "Below: who died to what, and the fire and falls they took." },
    show = { { label = "Open Runs", tab = "runs", what = "Your runs, pull by pull." }, MORE } },
  { id = "settings", title = "Settings", lines = {
      "Everything the addon reads, shows and shares.",
      "Hover any setting to see what it does. Changes save at once.",
      "Each group has Reset to defaults, which asks first." },
    show = { { label = "Open Settings", tab = "settings",
      what = "Hover any setting there to see what it does and its default." },
      { label = "Run setup again", fn = function() if HPI.SetupOpen then HPI.SetupOpen("info", 1) end end,
        what = "The first-run setup, page by page." },
      { label = "Show me around", fn = function() if HPI.SetupTour then HPI.SetupTour("info") end end,
        what = "Your card, with the setup's gold pointer on each part again." } } },


}
local BY_ID = {}
for _, t in ipairs(HPI.INFO_TOPICS) do BY_ID[t.id] = t end


function HPI.InfoScoreMore()
  local th = HPI.Rubric and HPI.Rubric.thresholds or {}
  local gl = th.gear_level or {}
  local out = {
    hex("Gear fit", GOLD) .. ": the pieces carry the stats the spec uses.",
    hex("Spec", GOLD) .. ": the talents are a real build, one main tree.",
    hex("Gear level", GOLD) .. ": average item level" .. (num(gl.l60_good) and
      (", good at 60 from " .. gl.l60_good .. ", ok from " .. tostring(gl.l60_ok)) or "") .. ".",
    hex("Enchants", GOLD) .. ": every slot that should have one has one.",
  }
  if HPI.HEALER_HOW_LINE then out[#out + 1] = HPI.HEALER_HOW_LINE end
  local card = HPI.OwnCard and select(2, pcall(HPI.OwnCard)) or nil
  if type(card) == "table" and card.class and card.spec then
    local label = HPI.SpecLabel and HPI.SpecLabel(card.class, card.spec) or tostring(card.spec)
    local words
    if HPI.WeightsMineOn and HPI.WeightsMineOn(card.class, card.spec) then words = "your own numbers"
    elseif HPI.WeightsEvidenceHead then
      local ok, head = pcall(HPI.WeightsEvidenceHead, card.class, card.spec)
      words = ok and type(head) == "table" and head.source or nil
    end
    if words then
      local l = "Your weights (" .. label .. "): " .. tostring(words) .. "."
      if #l > 140 then l = l:sub(1, 137) .. "..." end
      out[#out + 1] = l
    end
  end
  return out
end


function HPI.InfoHowText()
  local t = BY_ID.score
  local out = {}
  for _, l in ipairs(t.lines) do out[#out + 1] = l end
  for _, l in ipairs(HPI.InfoScoreMore()) do out[#out + 1] = l end
  return table.concat(out, "\n")
end

local function moreOf(t)
  local m = t.more
  if type(m) == "function" then
    local ok, r = pcall(m)
    m = ok and r or nil
  end
  return type(m) == "table" and m or nil
end


local SEGS = {
  plate = { label = "Crown over plates:", setting = "plateStats",
    { "records", "Top players", HPI.BRAND_SLASH .. " plates records", "The crown and label over the top players of each class and spec." },
    { "off", "Off", HPI.BRAND_SLASH .. " plates stats off", "No crown or label. The " .. HPI.BRAND .. " under the name stays." } },
  tip = { label = "Hover box size:", setting = "tooltipMode",
    { "short", "Short", HPI.BRAND_SLASH .. " tooltip short", "Three plain lines; hold Shift for everything." },
    { "full", "Full", HPI.BRAND_SLASH .. " tooltip full", "Everything, all the time." } },
}

local function paintSeg(chips, seg)
  local cur = HPI.db and HPI.db.settings[seg.setting]
  if seg.setting == "plateStats" and cur == "all" then cur = "records" end
  for _, c in ipairs(chips) do
    c.picked = c.value == cur
    HPI.UIPicked(c, c.picked)
  end
end

local function paint()
  local pg = page
  if not pg then return end
  local t = BY_ID[S.topic] or HPI.INFO_TOPICS[1]
  for _, b in ipairs(pg.topics) do HPI.UIPicked(b, b.id == t.id) end
  pg.title:SetText(t.title)
  local more = S.more and moreOf(t) or nil

  local words = more or t.lines or {}
  local prev = pg.title
  for i, l in ipairs(pg.lines) do
    l:ClearAllPoints()
    if words[i] then
      l:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, prev == pg.title and -IV.BODY_GAP or -IV.LINE_GAP)
      l:SetText(words[i])
      l:Show()
      prev = l
    else
      l:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.X, IV.TITLE_Y)
      l:SetText("")
      l:Hide()
    end
  end

  local picName = not more and t.pic or nil
  if picName == "weights" then paintWeights(pg.pics.weights) end
  for name, pic in pairs(pg.pics) do
    if name == picName then
      pic:ClearAllPoints()
      pic:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -IV.PIC_GAP)
      pic:Show()
    else pic:Hide() end
  end
  if t.pic ~= "plate" and S.demo == "page" then S.demo = nil end

  local x = 0
  for i, c in ipairs(pg.show) do
    local e = t.show and t.show[i]
    if e and e.more and not moreOf(t) then e = nil end
    if e then
      local label = e.more and (S.more and "Back" or "More") or e.label
      c.label:SetText(label)
      c:SetWidth(chipW(label))
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.X + x, IV.SHOW_Y - 16)
      x = x + chipW(label) + 6
      c.entry, c.tab = e, e.tab or false
      c.tipTitle = label
      c.tipLines = { e.more and (S.more and "Back to the picture." or e.what) or e.what }
      c.tipHint = e.tab and "Click to open it" or (e.plate and "Click to show it") or "Click to see it"
      c:Show()
    else c.entry, c.tab = false, false; c:Hide() end
  end
  HPI.UIShowIf(pg.showHead, t.show ~= nil or t.seg ~= nil)

  for name, chips in pairs(pg.segs) do
    local on = t.seg == name
    if on then
      pg.segLabel:SetText(SEGS[name].label)
      pg.segLabel:ClearAllPoints()
      pg.segLabel:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.X + x + 10, IV.SHOW_Y - 20)
      local sx = x + 18 + 6 * #SEGS[name].label
      for _, c in ipairs(chips) do
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.X + sx, IV.SHOW_Y - 16)
        sx = sx + c.w + 2
      end
      paintSeg(chips, SEGS[name])
    end
    for _, c in ipairs(chips) do HPI.UIShowIf(c, on) end
  end
  HPI.UIShowIf(pg.segLabel, t.seg ~= nil)

  x = 0
  for i, c in ipairs(pg.try) do
    local e = t.try and t.try[i]
    if e then
      local label = e.cmd or e.label
      c.label:SetText(label)
      c:SetWidth(chipW(label))
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.X + x, IV.TRY_Y - 16)
      x = x + chipW(label) + 6
      c.entry = e
      c.tipTitle = e.prefill and (e.prefill:gsub("%s+$", "")) or e.cmd
      c.tipLines = { e.what }
      c.tipHint = e.prefill and "Click to put it in your chat box, then press Enter to send it." or
        "Click to run it. Its answer shows in your chat."
      c:Show()
    else c.entry = false; c:Hide() end
  end
  pg.tryHead:SetText("Try it")
  HPI.UIShowIf(pg.tryHead, t.try ~= nil)
end


function HPI.InfoOpen(id)
  if id and BY_ID[id] then S.topic, S.more = id, false end
  HPI.WindowShow("info")
end
function HPI.InfoState() return { topic = S.topic, demo = S.demo, more = S.more } end

function HPI.InfoMore(on)
  S.more = on and true or false
  paint()
  return S.more
end

local function build(pg)
  page = pg
  local chip, solid, fs = HPI.UIChip, HPI.UISolid, HPI.UIText
  local hover = HPI.Hoverable or function(f) return f end

  pg.topics = {}
  for i, t in ipairs(HPI.INFO_TOPICS) do
    local b = chip(pg, t.title, IV.LIST_W, IV.ITEM_H - 2, function()
      S.topic, S.demo, S.more = t.id, nil, false
      setResult("")
      paint()
    end)
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", b, "LEFT", 10, 0)
    b.label:SetJustifyH("LEFT")
    b:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.LIST_X, IV.LIST_Y - (i - 1) * IV.ITEM_H)
    b.id = t.id
    hover(b, nil, nil, nil, { hint = false, brighten = b.label })
    pg.topics[i] = b
  end
  local div = solid(pg:CreateTexture(nil, "ARTWORK"), B.LINE)
  div:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.DIV_X, -36)
  div:SetSize(1, 474)
  pg.listFoot = fs(pg, "GameFontDisableSmall", "LEFT")
  pg.listFoot:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.LIST_X + 2, IV.LIST_Y - #HPI.INFO_TOPICS * IV.ITEM_H - 10)
  pg.listFoot:SetWidth(IV.LIST_W)
  pcall(pg.listFoot.SetWordWrap, pg.listFoot, true)
  pg.listFoot:SetText("Hover anything in the window to see what it does.")

  pg.title = fs(pg, "GameFontNormalLarge", "LEFT")
  pg.title:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.X, IV.TITLE_Y)
  pg.lines = {}
  for i = 1, IV.LINES_N do
    local l = fs(pg, IV.LINE_FONT, "LEFT")
    l:SetWidth(IV.W)
    pcall(l.SetWordWrap, l, true)
    pcall(l.SetJustifyV, l, "TOP")
    l:Hide()
    pg.lines[i] = l
  end
  pg.pics = { tip = buildMockTip(pg), plate = buildMock(pg), score = buildScore(pg), weights = buildWeights(pg),
    players = buildPlayers(pg), card = buildCard(pg), records = buildRecords(pg), guilds = buildGuilds(pg) }
  for _, p in pairs(pg.pics) do p:Hide() end
  pg.mock, pg.mockTip = pg.pics.plate, pg.pics.tip
  local line = solid(pg:CreateTexture(nil, "ARTWORK"), B.LINE)
  line:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.X, IV.SHOW_Y + 6)
  line:SetSize(IV.W, 1)

  pg.showHead = fs(pg, "GameFontNormalSmall", "LEFT")
  pg.showHead:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.X, IV.SHOW_Y)
  pg.showHead:SetText("Show me")
  local function tipOf(self) return rawget(self, "tipTitle") end
  local function linesOf(self) return rawget(self, "tipLines") end
  local function hintOf(self) return rawget(self, "tipHint") end
  pg.show = {}
  for i = 1, IV.SHOW_N do
    local c = chip(pg, "", 80, 22, function(self)
      local e = rawget(self, "entry")
      if not e then return end
      if e.more then HPI.InfoMore(not S.more)
      elseif e.tab then HPI.WindowTab(e.tab)
      elseif e.fn then e.fn()
      elseif e.own then showOwnTip(self)
      elseif e.plate then HPI.InfoDemoPlate() end
    end)
    c.entry, c.tab = false, false
    hover(c, tipOf, linesOf, nil, { hint = hintOf, brighten = c.label })
    c:Hide()
    pg.show[i] = c
  end
  pg.segLabel = fs(pg, "GameFontNormalSmall", "LEFT")
  pg.segs = {}
  for name, seg in pairs(SEGS) do
    local chips = {}
    for i, o in ipairs(seg) do
      local w = chipW(o[2])
      local c = chip(pg, o[2], w, 22, function(self)

        local okSet = HPI.SetSetting and HPI.SetSetting(seg.setting, o[1])
        if not okSet and HPI.db then HPI.db.settings[seg.setting] = o[1] end
        if HPI.PlatesRefresh then pcall(HPI.PlatesRefresh) end
        setResult(o[2] .. " is on now.")
        paintSeg(chips, seg)
      end)
      c.value, c.w, c.picked = o[1], w, false
      hover(c, o[2], { o[4] }, nil, { hint = "Click to pick it", brighten = c.label })
      c:Hide()
      chips[i] = c
    end
    pg.segs[name] = chips
  end
  pg.plateChips, pg.tipChips = pg.segs.plate, pg.segs.tip

  pg.tryHead = fs(pg, "GameFontNormalSmall", "LEFT")
  pg.tryHead:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.X, IV.TRY_Y)
  pg.try = {}
  for i = 1, IV.TRY_N do
    local c = chip(pg, "", 80, 22, function(self)
      local e = rawget(self, "entry")
      if not e then return end
      if e.prefill then HPI.InfoPrefill(e.prefill) else HPI.InfoRun(e.cmd) end
    end)
    c.entry = false
    hover(c, tipOf, linesOf, nil, { hint = hintOf, brighten = c.label })
    c:Hide()
    pg.try[i] = c
  end
  pg.result = fs(pg, "GameFontHighlightSmall", "LEFT")
  pg.result:SetPoint("TOPLEFT", pg, "TOPLEFT", IV.X, IV.RESULT_Y)
  pg.result:SetWidth(IV.W)
  pg.result:SetTextColor(1, 0.82, 0)
  pg.foot = fs(pg, "GameFontDisableSmall", "LEFT")
  pg.foot:SetPoint("BOTTOMLEFT", pg, "BOTTOMLEFT", 10, 8)
  pg.foot:SetText("Feedback / Bug: copy your report, then paste it on the page.")
  pg.feedback = chip(pg, "Report a bug", 110, 20, function() HPI.FeedbackOpen("bug") end)
  pg.feedback:SetPoint("BOTTOMRIGHT", pg, "BOTTOMRIGHT", -12, 6)
  paint()
end

HPI.WindowAddTab("info", build, function()
  if HPI.InfoHintHide then HPI.InfoHintHide() end
  paint()
end, { label = "Info", order = 100 })

HPI.SlashAdd("info", function() HPI.InfoOpen() end, "/pi info - how everything works, with buttons to try it")


local hint
function HPI.InfoHintFrame() return hint end
function HPI.InfoHintHide() if hint then hint:Hide() end end


local function infoChipX()
  local x = 8
  for _, t in ipairs(HPI.WindowTabs()) do
    local w = 18 + 7 * #t.label
    if t.name == "info" then return x, w end
    x = x + w + 4
  end
  return x, 46
end

function HPI.InfoHint(board)
  local d = HPI.BoardDB and HPI.BoardDB()
  if type(d) ~= "table" or d.infoHint or type(board) ~= "table" then return false end
  d.infoHint = true
  if HPI.WindowCurrentTab() == "info" then return false end
  local solid, fs, chip = HPI.UISolid, HPI.UIText, HPI.UIChip
  if not hint then
    hint = CreateFrame("Frame", nil, board)
    hint:SetSize(270, 54)
    hint.edge = solid(hint:CreateTexture(nil, "BACKGROUND"), B.EDGE)
    hint.edge:SetPoint("TOPLEFT", hint, "TOPLEFT", -1, 1)
    hint.edge:SetPoint("BOTTOMRIGHT", hint, "BOTTOMRIGHT", 1, -1)
    hint.bg = solid(hint:CreateTexture(nil, "BORDER"), { 0.08, 0.065, 0.035, 0.98 })
    hint.bg:SetAllPoints(hint)
    hint.tip = solid(hint:CreateTexture(nil, "BORDER"), B.EDGE)
    hint.tip:SetSize(10, 6)
    hint.text = fs(hint, "GameFontNormal", "LEFT")
    hint.text:SetPoint("TOPLEFT", hint, "TOPLEFT", 10, -8)
    hint.text:SetText("New: Info tab, how everything works")
    hint.go = chip(hint, "Show me", 70, 20, function()
      hint:Hide()
      HPI.WindowTab("info")
    end)
    hint.go:SetPoint("BOTTOMLEFT", hint, "BOTTOMLEFT", 10, 6)
    HPI.UIPicked(hint.go, true)
    hint.close = chip(hint, "Not now", 64, 20, function() hint:Hide() end)
    hint.close:SetPoint("LEFT", hint.go, "RIGHT", 6, 0)
    if HPI.Hoverable then
      HPI.Hoverable(hint.go, "Info", { "How everything in the window works, with buttons to try it." }, nil,
        { hint = "Click to open it", brighten = hint.go.label })
      HPI.Hoverable(hint.close, "Not now", { "Hides this. The Info tab stays at the end of the tab row." }, nil,
        { hint = "Click to hide it", brighten = hint.close.label })
    end
    if board.HookScript then pcall(board.HookScript, board, "OnHide", function() if hint then hint:Hide() end end) end
  end
  local x, w = infoChipX()
  local left = math.max(8, math.min(B.W - 278, x + w - 270))
  hint:ClearAllPoints()
  hint:SetPoint("TOPLEFT", board, "TOPLEFT", left, -34 - (B.REPORT_HEADER or 0))
  hint.tip:ClearAllPoints()
  hint.tip:SetPoint("BOTTOM", hint, "TOPLEFT", x + w / 2 - left, 0)
  local ok, lv = pcall(board.GetFrameLevel, board)
  pcall(hint.SetFrameLevel, hint, (ok and num(lv) and lv or 1) + 40)
  hint:Show()
  return true
end
