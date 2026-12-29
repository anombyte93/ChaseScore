








local ADDON, HPI = ...

if not HPI.IsForever() then return end
local B = HPI.BOARD
if not (B and HPI.WindowAddTab and HPI.UIChip and HPI.WeightsEvidenceRows) then return end

local WV = { CLASS_Y = -36, SPEC_Y = -60, TITLE_Y = -88, SURE_Y = -108, HEAD_Y = -126, HEAD_H = 56, COLS_Y = -188,
  ROWS_Y = -204, ROW_H = 15, ROWS = 16, BTN_Y = -452, FOOT_Y = -482, WHEEL = 3 }
WV.COLS = { { "name", 10, 118, "Stat" }, { "n", 130, 52, "Weight" }, { "raw", 190, 120, "Source number" },
  { "edit", 314, 52, "Yours" }, { "sure", 376, 196, "How sure" }, { "check", 576, 198, "Our sim check" } }
HPI.WEIGHTSVIEW = WV
local GOLD, WHITE, GREY = B.HEX.GOLD, B.HEX.WHITE, B.HEX.GREY
local GREEN, ORANGE = "40c040", "ff9a30"
local function hex(t, h) return "|cff" .. h .. tostring(t) .. "|r" end
local function chipW(text) return 18 + 7 * #text end
local CLASSES = { "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }

local S = { class = nil, spec = nil, offset = 0, edits = {}, status = "" }
local page

local function className(c) return (HPI.Rules and HPI.Rules.CLASS_NAMES and HPI.Rules.CLASS_NAMES[c]) or c end
local function specsOf(class)
  local out = {}
  local row = HPI.Rubric and HPI.Rubric.classes and HPI.Rubric.classes[class]
  for _, s in ipairs(row and row.tree_order or {}) do if HPI.WEIGHTS[class] and HPI.WEIGHTS[class][s] then out[#out + 1] = s end end
  if class == "DRUID" and HPI.WEIGHTS.DRUID and HPI.WEIGHTS.DRUID.Bear then out[#out + 1] = "Bear" end
  if not out[1] then for s in pairs(HPI.WEIGHTS[class] or {}) do out[#out + 1] = s end; table.sort(out) end
  return out
end

local function ownSpec()
  local card = HPI.OwnCard and select(2, pcall(HPI.OwnCard)) or nil
  if type(card) == "table" and card.class and card.spec and HPI.WEIGHTS[card.class] and HPI.WEIGHTS[card.class][card.spec] then
    return card.class, card.spec
  end
  local _, mine = HPI.Safe(UnitClass, "player")
  if type(mine) == "string" and HPI.WEIGHTS[mine] then return mine, specsOf(mine)[1] end
  return "WARRIOR", "Protection"
end
local function pick(class, spec)
  if not (class and HPI.WEIGHTS[class]) then class, spec = ownSpec() end
  if not (spec and HPI.WEIGHTS[class][spec]) then spec = specsOf(class)[1] end
  if class ~= S.class or spec ~= S.spec then S.edits, S.offset = {}, 0 end
  S.class, S.spec = class, spec
end
function HPI.WeightsViewState() return { class = S.class, spec = S.spec, offset = S.offset, status = S.status } end


local function shownValue(r)
  if S.edits[r.tok] ~= nil then return S.edits[r.tok] end
  local v = r.mine ~= nil and r.mine or r.n or 0
  return HPI.WeightsNum(v, 3)
end
local function setStatus(t) S.status = t or "" end

local paint

local function save()
  local w, bad = {}, nil
  for _, r in ipairs(HPI.WeightsEvidenceRows(S.class, S.spec)) do
    local t = tostring(shownValue(r)):gsub("^%s+", ""):gsub("%s+$", "")
    local v = t == "" and 0 or tonumber(t)
    if not v or v ~= v or v < 0 or v > HPI.WEIGHTS_MAX then bad = bad or r.name else w[r.tok] = v end
  end
  if bad then setStatus(hex("Not saved: " .. bad .. " needs a number from 0 to " .. HPI.WEIGHTS_MAX .. ".", ORANGE)); paint(); return false end
  local ok, why = HPI.WeightsSave(S.class, S.spec, w)
  S.edits = {}
  setStatus(ok and hex("Saved. Every " .. HPI.BRAND .. " for " .. HPI.SpecLabel(S.class, S.spec) ..
    " now uses your weights.", GREEN) or hex("Not saved: " .. tostring(why) .. ".", ORANGE))
  paint()
  return ok
end
local function reset()
  local had = HPI.WeightsReset(S.class, S.spec)
  S.edits = {}
  setStatus(had and hex("Your weights for " .. HPI.SpecLabel(S.class, S.spec) .. " are gone; the source weights are back.", GREEN)
    or "These are the source weights already.")
  paint()
end
local function useMine(on)
  HPI.WeightsUseMine(on)
  setStatus(on and (HPI.WeightsMineAny() and hex("Using your weights where you saved some.", GREEN) or
    "Using your weights once you save some.") or hex("Using the source weights everywhere.", GREEN))
  paint()
end
local function share(on)
  HPI.WeightsShareOn(on)
  setStatus(on and "Share my weights is on: the code box shows your weights for this spec to copy." or
    "Share my weights is off: nothing leaves your computer.")
  paint()
end
local function useCode()
  local box = page and page.wCode
  local text = box and box:GetText() or ""
  local class, spec, w = HPI.WeightsDecode(text)
  if not class then setStatus(hex("That code did not work: " .. tostring(spec) .. ".", ORANGE)); paint(); return false end
  pick(class, spec)
  local ok = HPI.WeightsSave(class, spec, w)
  setStatus(ok and hex("Saved the pasted weights as yours for " .. HPI.SpecLabel(class, spec) .. ".", GREEN) or
    hex("That code did not work.", ORANGE))
  paint()
  return ok
end
HPI.WeightsViewSave, HPI.WeightsViewReset, HPI.WeightsViewUse, HPI.WeightsViewShare, HPI.WeightsViewUseCode =
  save, reset, useMine, share, useCode


paint = function()
  local pg = page
  if not pg then return end
  pick(S.class, S.spec)
  for _, c in ipairs(pg.wClass) do HPI.UIPicked(c, c.wValue == S.class) end
  local specs = specsOf(S.class)
  local x = 0
  for i, c in ipairs(pg.wSpec) do
    local s = specs[i]
    if s then
      c.wValue = s
      c.label:SetText(s)
      c:SetWidth(chipW(s))
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", pg, "TOPLEFT", 10 + x, WV.SPEC_Y)
      x = x + chipW(s) + 4
      HPI.UIPicked(c, s == S.spec)
      c:Show()
    else c.wValue = false; c:Hide() end
  end
  local head = HPI.WeightsEvidenceHead(S.class, S.spec)
  local on = HPI.WeightsMineOn(S.class, S.spec)
  local saved = HPI.WeightsSaved(S.class, S.spec)
  pg.wTitle:SetText(hex(HPI.SpecLabel(S.class, S.spec), GOLD) .. "  " .. hex(on and "scored with your weights" or
    "scored with the source weights", on and ORANGE or GREY))
  pg.wSure:SetText(hex("Source: ", GOLD) .. tostring(head.source) .. hex("   How sure: ", GOLD) .. tostring(head.sure))
  pg.wHead:SetText(table.concat(head.lines, " "))

  local rows = HPI.WeightsEvidenceRows(S.class, S.spec)
  local maxOff = math.max(0, #rows - WV.ROWS)
  if S.offset > maxOff then S.offset = maxOff end
  if S.offset < 0 then S.offset = 0 end
  pg.wRowsShown = {}
  for i, f in ipairs(pg.wRows) do
    local r = rows[S.offset + i]
    if r then
      pg.wRowsShown[i] = r
      f.wTok = r.tok
      local dim = not r.has and GREY or WHITE
      f.cells.name:SetText(hex(r.name, dim))
      f.cells.n:SetText(hex((r.n and HPI.WeightsNum(r.n, 3)) or "0", (r.n or 0) > 0 and WHITE or GREY))
      f.cells.raw:SetText(hex(r.rawText or "-", GREY))
      f.cells.sure:SetText(hex(r.sure, r.has and ((r.sure:find("^sim") or r.sure:find("^wowsims")) and GREEN or "c8c8c8") or ORANGE))
      f.cells.check:SetText(hex(r.check and r.check:gsub("^sim per point: ", "") or "", GREY))
      f.edit.wTok = r.tok
      f.edit.wSetting = true
      f.edit:SetText(tostring(shownValue(r)))
      f.edit.wSetting = false
      f.wTip = { r.name, { "Weight " .. HPI.BRAND .. " uses: " .. ((r.n and HPI.WeightsNum(r.n, 3)) or "0") ..
        (r.mine ~= nil and (", yours " .. HPI.WeightsNum(r.mine, 3)) or ""),
        "Source number: " .. (r.rawText or "none"), "How sure: " .. r.sure, r.check or nil } }
      f:Show()
    else
      f.wTok = false
      f:Hide()
    end
  end
  pg.wMore:SetText(#rows > WV.ROWS and hex(string.format("Stats %d to %d of %d: scroll for the rest", S.offset + 1,
    math.min(#rows, S.offset + WV.ROWS), #rows), GREY) or "")

  local m = HPI.WeightsMineDB()
  HPI.UIPicked(pg.wUseMine, m and m.use == true)
  HPI.UIPicked(pg.wUseSource, not (m and m.use))
  HPI.UIPicked(pg.wShare, m and m.share == true)
  pg.wShare.label:SetText(m and m.share and "Share my weights: on" or "Share my weights: off")
  pg.wReset.label:SetText(saved and "Reset to source" or "Reset to source")
  local code = HPI.WeightsCode(S.class, S.spec)
  if not rawget(pg, "wCodeTyping") then pg.wCode:SetText(code or "") end
  pg.wCodeHint:SetText((code or (pg.wCode:GetText() or "") ~= "") and "" or
    (m and m.share and "Save weights for this spec to get a code, or paste one" or "Paste a code someone gave you"))
  pg.wStatus:SetText(S.status or "")
  pg.wSaved:SetText(saved and hex("Saved " .. (HPI.AgeText and HPI.Now and saved.t and (HPI.AgeText(HPI.Now() - saved.t) .. " ago") or ""), GREY) or
    hex("No weights of yours for this spec", GREY))
end
HPI.WeightsViewPaint = function() paint() end
function HPI.WeightsViewRows() return page and page.wRowsShown or {} end
function HPI.WeightsViewPage() return page end


local function build(pg)
  page = pg
  local chip, fs = HPI.UIChip, HPI.UIText
  local hover = HPI.Hoverable or function(f) return f end
  pg.wClass, pg.wSpec = {}, {}
  local x = 0
  for _, c in ipairs(CLASSES) do
    local label = className(c)
    local b = chip(pg, label, chipW(label), 20, function() S.status = ""; pick(c, nil); paint() end)
    b.wValue = c
    b:SetPoint("TOPLEFT", pg, "TOPLEFT", 10 + x, WV.CLASS_Y)
    hover(b, label, { "Shows the weights of the " .. label .. " specs." }, nil, { hint = "Click to pick it", brighten = b.label })
    x = x + chipW(label) + 4
    pg.wClass[#pg.wClass + 1] = b
  end
  local my = chip(pg, "My spec", chipW("My spec"), 20, function() S.status = ""; pick(ownSpec()); paint() end)
  my:SetPoint("TOPLEFT", pg, "TOPLEFT", 10 + x + 10, WV.CLASS_Y)
  hover(my, "My spec", { "Back to your own class and spec." }, nil, { hint = "Click to pick it", brighten = my.label })
  for i = 1, 4 do
    local b = chip(pg, "", 80, 20, function(self)
      local s = rawget(self, "wValue")
      if s then S.status = ""; pick(S.class, s); paint() end
    end)
    b.wValue = false
    hover(b, function(self) return rawget(self, "wValue") or "" end, { "Shows this spec's weights." }, nil,
      { hint = "Click to pick it", brighten = b.label })
    b:Hide()
    pg.wSpec[i] = b
  end
  pg.wTitle = fs(pg, "GameFontNormalLarge", "LEFT")
  pg.wTitle:SetPoint("TOPLEFT", pg, "TOPLEFT", 10, WV.TITLE_Y)
  pg.wSure = fs(pg, "GameFontHighlightSmall", "LEFT")
  pg.wSure:SetPoint("TOPLEFT", pg, "TOPLEFT", 10, WV.SURE_Y)
  pg.wSure:SetWidth(B.W - 20)
  pg.wHead = fs(pg, "GameFontDisableSmall", "LEFT")
  pg.wHead:SetPoint("TOPLEFT", pg, "TOPLEFT", 10, WV.HEAD_Y)
  pg.wHead:SetSize(B.W - 20, WV.HEAD_H)
  pcall(pg.wHead.SetWordWrap, pg.wHead, true)
  pcall(pg.wHead.SetJustifyV, pg.wHead, "TOP")

  local HELP = { name = "The stat.", n = "The weight " .. HPI.BRAND .. " uses from the source, scaled so the spec's best main stat is 1.",
    raw = "The number as the source gives it: per point, per rating point or per 1%.",
    edit = "Your own weight. Type a number, then click Save as my weights.",
    sure = "How sure the source number is: a sim with its error, a preset or a published scale with no error, or no evidence.",
    check = "Prot only: what our own sims on the same gear say each point does to threat, damage taken and TMI." }
  for _, c in ipairs(WV.COLS) do
    local h = CreateFrame("Frame", nil, pg)
    h:SetPoint("TOPLEFT", pg, "TOPLEFT", c[2], WV.COLS_Y)
    h:SetSize(c[3], 14)
    local t = fs(h, "GameFontNormalSmall", "LEFT")
    t:SetPoint("LEFT", h, "LEFT", 0, 0)
    t:SetText(c[4])
    hover(h, c[4], { HELP[c[1]] }, nil, { brighten = t })
  end
  pg.wRows = {}
  for i = 1, WV.ROWS do
    local f = CreateFrame("Frame", nil, pg)
    f:SetPoint("TOPLEFT", pg, "TOPLEFT", 6, WV.ROWS_Y - (i - 1) * WV.ROW_H)
    f:SetSize(B.W - 12, WV.ROW_H)
    f.cells = {}
    for _, c in ipairs(WV.COLS) do
      if c[1] ~= "edit" then
        local t = fs(f, "GameFontHighlightSmall", c[1] == "n" and "RIGHT" or "LEFT")
        t:SetPoint("TOPLEFT", f, "TOPLEFT", c[2] - 6, -1)
        t:SetSize(c[3], WV.ROW_H)
        f.cells[c[1]] = t
      end
    end
    local e = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    e:SetSize(WV.COLS[4][3] - 6, WV.ROW_H - 1)
    e:SetPoint("TOPLEFT", f, "TOPLEFT", WV.COLS[4][2] - 2, 0)
    e:SetAutoFocus(false)
    e:SetMaxLetters(8)
    e:SetScript("OnTextChanged", function(self)
      if rawget(self, "wSetting") then return end
      local tok = rawget(self, "wTok")
      if tok then S.edits[tok] = self:GetText() or "" end
    end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnTabPressed", function(self)
      self:ClearFocus()
      local nxt = pg.wRows[i + 1]
      if nxt and nxt.edit and nxt:IsShown() then pcall(nxt.edit.SetFocus, nxt.edit) end
    end)
    hover(e, "Your weight", { "Type your own weight for this stat, then click Save as my weights." }, nil, { hint = "Click to type" })
    f.edit = e
    hover(f, function(self) local t = rawget(self, "wTip"); return t and t[1] or "" end,
      function(self) local t = rawget(self, "wTip"); return t and t[2] or {} end)
    f:Hide()
    pg.wRows[i] = f
  end
  pg.wMore = fs(pg, "GameFontDisableSmall", "LEFT")
  pg.wMore:SetPoint("TOPLEFT", pg, "TOPLEFT", 10, WV.ROWS_Y - WV.ROWS * WV.ROW_H - 2)
  pg.wheel = function(delta) S.offset = S.offset - delta * WV.WHEEL; paint() end

  local bx = 10
  local function button(label, w, fn, tip)
    local b = chip(pg, label, w or chipW(label), 22, fn)
    b:SetPoint("TOPLEFT", pg, "TOPLEFT", bx, WV.BTN_Y)
    bx = bx + (w or chipW(label)) + 6
    hover(b, label, tip, nil, { hint = "Click to do it", brighten = b.label })
    return b
  end
  pg.wSave = button("Save as my weights", nil, function() save() end,
    { "Saves the Yours column as your weights for this spec, with the time.", "Every score, rank, record and Why line " ..
      "for this spec then uses them, marked (your weights)." })
  pg.wReset = button("Reset to source", nil, function() reset() end,
    { "Forgets your weights for this spec; the source weights come back." })
  bx = bx + 12
  pg.wUseMine = button("Use my weights", nil, function() useMine(true) end,
    { "Scores use your saved weights for every spec you saved some for." })
  pg.wUseSource = button("Use source weights", nil, function() useMine(false) end,
    { "Scores use the source weights everywhere. Your saved weights are kept." })
  bx = bx + 12
  pg.wShare = button("Share my weights: off", chipW("Share my weights: off"), function()
    local m = HPI.WeightsMineDB(); share(not (m and m.share)) end,
    { "Off (the default): your weights never leave your computer; sync never sends them.",
      "On: the code box shows your weights for this spec as a code you can copy and paste to someone." })
  pg.wSaved = fs(pg, "GameFontDisableSmall", "LEFT")
  pg.wSaved:SetPoint("TOPLEFT", pg, "TOPLEFT", 10, WV.BTN_Y - 26)
  pg.wStatus = fs(pg, "GameFontHighlightSmall", "LEFT")
  pg.wStatus:SetPoint("TOPLEFT", pg, "TOPLEFT", 10, WV.FOOT_Y - 12)
  pg.wStatus:SetWidth(430)
  local code = CreateFrame("EditBox", nil, pg, "InputBoxTemplate")
  code:SetSize(220, 20)
  code:SetPoint("TOPLEFT", pg, "TOPLEFT", 456, WV.FOOT_Y - 6)
  code:SetAutoFocus(false)
  code:SetMaxLetters(600)
  code:SetScript("OnEditFocusGained", function(self) rawset(pg, "wCodeTyping", true); pcall(self.HighlightText, self) end)
  code:SetScript("OnEditFocusLost", function() rawset(pg, "wCodeTyping", false) end)
  code:SetScript("OnTextChanged", function(self)
    if pg.wCodeHint then if (self:GetText() or "") == "" then pg.wCodeHint:Show() else pg.wCodeHint:Hide() end end
  end)
  code:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  code:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  hover(code, "Weights code", { "With Share my weights on, your weights for this spec show here: press Ctrl+C to copy.",
    "Paste a code someone gave you, then click Use code." }, nil, { hint = "Click to copy or paste" })
  pg.wCode = code
  pg.wCodeHint = fs(code, "GameFontDisableSmall", "LEFT")
  pg.wCodeHint:SetPoint("LEFT", code, "LEFT", 2, 0)
  local use = chip(pg, "Use code", chipW("Use code"), 22, function() useCode() end)
  use:SetPoint("TOPLEFT", pg, "TOPLEFT", 684, WV.FOOT_Y - 5)
  hover(use, "Use code", { "Saves the pasted code's weights as yours for its spec." }, nil, { hint = "Click to do it", brighten = use.label })
  pg.wUseCode = use
  if not S.class then pick(ownSpec()) end
  paint()
end

HPI.WindowAddTab("weights", build, function() paint() end, { label = "Weights", order = 85 })


function HPI.WeightsOpen(text)
  local class, spec
  if type(text) == "string" and text:match("%S") then
    class, spec = HPI.WeightsFindSpec(text)
    if not class then return false, "No spec called \"" .. text .. "\"; the Weights tab has buttons for every class and spec." end
  else class, spec = ownSpec() end
  pick(class, spec)
  S.status = ""
  if not HPI.WindowShow then return false, "The window is not ready yet." end
  HPI.WindowShow("weights")
  paint()
  return true
end



local tag
local function tagText()
  local m = HPI.WeightsMineDB()
  if not (m and m.use) then return nil end
  local list = {}
  for k, e in pairs(m.specs) do
    if type(e) == "table" and e.w then
      local c, s = k:match("^(%u+):(.+)$")
      if c then list[#list + 1] = HPI.SpecLabel(c, s) end
    end
  end
  if not list[1] then return nil end
  table.sort(list)
  return HPI.BRAND .. " (your weights) for " .. table.concat(list, ", ") .. ". Click to see or change them."
end
function HPI.WeightsTagRefresh()
  local board = HPI.WindowFrame and HPI.WindowFrame()
  if not board then return nil end
  local text = tagText()
  if not tag then
    if not text then return nil end
    tag = CreateFrame("Button", nil, board)
    tag:SetSize(B.W - 20, 16)
    tag:SetPoint("BOTTOMLEFT", board, "TOPLEFT", 4, 2)
    tag.fs = HPI.UIText(tag, "GameFontNormalSmall", "LEFT")
    tag.fs:SetPoint("LEFT", tag, "LEFT", 0, 0)
    tag:SetScript("OnClick", function() HPI.WeightsOpen() end)
    if HPI.Hoverable then HPI.Hoverable(tag, "Your weights", { "Some specs are scored with weights you saved.",
      "The Weights tab switches back to the source weights." }, nil, { hint = "Click to open the Weights tab" }) end
  end
  tag.fs:SetText(text and hex(text, ORANGE) or "")
  if text then tag:Show() else tag:Hide() end
  return text
end
function HPI.WeightsTag() return tag end
local origShow = HPI.WindowShow
if type(origShow) == "function" then
  HPI.WindowShow = function(...)
    local r = origShow(...)
    pcall(HPI.WeightsTagRefresh)
    return r
  end
end


local cardBtn
local function cardSpec()
  local v = HPI.SheetView and HPI.SheetView()
  local key = type(v) == "table" and v.key
  local p = key and HPI.db and HPI.db.players[key]
  local c = type(p) == "table" and p.pts
  if type(c) == "table" and c.class and c.spec then return c.class, c.spec end
  if type(p) == "table" and p.class and HPI.SpecFor then return p.class, (HPI.SpecFor(p)) end
  return nil
end
function HPI.WeightsCardButton()
  local sheet = HPI.SheetFrame and HPI.SheetFrame()
  if not sheet then return nil end
  if cardBtn then return cardBtn end
  cardBtn = HPI.UIChip(sheet, "Weights", 60, 18, function()
    local c, s = cardSpec()
    if c then pick(c, s) end
    S.status = ""
    HPI.WindowShow("weights")
    paint()
  end)
  cardBtn:SetPoint("TOPRIGHT", sheet, "TOPRIGHT", -58, -6)
  if HPI.Hoverable then HPI.Hoverable(cardBtn, "Weights", { "Where this spec's weights come from, how sure they are, " ..
    "and your own numbers." }, nil, { hint = "Click to open the Weights tab", brighten = cardBtn.label }) end
  return cardBtn
end
local origSheet = HPI.SheetOpen
if type(origSheet) == "function" then
  HPI.SheetOpen = function(...)
    local a, b = origSheet(...)
    pcall(HPI.WeightsCardButton)
    return a, b
  end
end


local origPlate = HPI.PlateRatScore
if type(origPlate) == "function" then
  local starred = setmetatable({}, { __mode = "k" })
  HPI.PlateRatScore = function(p)
    local e = origPlate(p)
    local c = type(p) == "table" and p.pts
    if not (e and type(c) == "table" and c.words == HPI.WEIGHTS_MINE_WORDS) then return e end
    local s = starred[e]
    if not s then s = { v = e.v, text = e.text .. "*", hex = e.hex }; starred[e] = s end
    return s
  end
end


function HPI.WeightsChanged()
  if page then pcall(paint) end
  pcall(HPI.WeightsTagRefresh)
  if HPI.BoardRefresh then pcall(HPI.BoardRefresh) end
  if HPI.SheetRefresh then pcall(HPI.SheetRefresh) end
  if HPI.PlatesRefresh then pcall(HPI.PlatesRefresh) end
end
