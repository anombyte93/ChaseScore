












local ADDON, HPI = ...
if not (HPI.IsForever and HPI.IsForever()) then return end

local PL = HPI.PLANNER or {}
local V = { W = 700, H = 500, ROW_H = 21, CAND_ROWS = 11, CAND_W = 330 }
PL.VIEW = V
local GOLD, WHITE, GREY, GREEN, RED = "ffd100", "e8e8e8", "9d9d9d", "40c040", "ff6060"
local function hx(h, s) return "|cff" .. tostring(h or WHITE) .. tostring(s) .. "|r" end
local function num(v) return type(v) == "number" and v == v end
local f
local st

local function signed(d, fmt)
  if not num(d) then return "" end
  local s = string.format(fmt or "%+d", d)
  if d > 1e-6 then return hx(GREEN, s) elseif d < -1e-6 then return hx(RED, s) end
  return hx(GREY, s)
end

local function itemName(it)
  local link = HPI.PlanLinkOf(it)
  if not link then return nil end
  if link:find("|Hitem:", 1, true) then return link end
  local CI = HPI.Global("C_Item")
  local get = (type(CI) == "table" and CI.GetItemInfo) or HPI.Global("GetItemInfo")
  local _, full = HPI.Safe(get, link)
  if type(full) == "string" and not (HPI.IsSecret and HPI.IsSecret(full)) then return full end
  return "[item " .. tostring(it.id) .. "]"
end
local function iconOf(it)
  local id = type(it) == "table" and tonumber(it.id)
  if not id then return nil end
  local CI = HPI.Global("C_Item")
  local g = (type(CI) == "table" and CI.GetItemIconByID) or HPI.Global("GetItemIcon")
  return HPI.Plain(HPI.Safe(g, id))
end
local function tipItem(owner, it, extra)
  local link = HPI.PlanLinkOf(it)
  if not (link and GameTooltip) then return end
  pcall(function()
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(HPI.ItemString and HPI.ItemString(link) or link)
    if extra then GameTooltip:AddLine(extra, 0.25, 0.75, 0.25, true) end
    GameTooltip:AddLine(HPI.ITEM_CLICK_HINT or "", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
end
local function tipHide() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end


local paint
local function paintSlots()
  for _, b in ipairs(f.slotRows) do
    local it = st.cur[b.slot]
    local base = st.base[b.slot]
    local changed = (base and base.id) ~= (it and it.id) or (base and base.ench) ~= (it and it.ench)
    b.icon:SetTexture(iconOf(it) or "Interface\\Icons\\INV_Misc_QuestionMark")
    if it then b.icon:Show() else b.icon:Hide() end
    b.text:SetText(hx(GREY, (PL.SLOT_NAME[b.slot] or b.slot) .. ": ") .. (it and (itemName(it) or "?") or hx(GREY, "empty")))
    b.ilvl:SetText(it and num(it.ilvl) and hx(changed and GREEN or GREY, math.floor(it.ilvl)) or "")
    if HPI.UIPicked and b.face then HPI.UIPicked(b, b.slot == f.slot) end
  end
end

local function paintCands()
  local list = f.slot and HPI.PlanCandidates(st, f.slot) or {}
  f.cands = list
  f.candHead:SetText(f.slot and hx(GOLD, "For " .. (PL.SLOT_NAME[f.slot] or f.slot) .. " (" .. #list .. ")") ..
    hx(GREY, "  click to put it in") or hx(GREY, "Click a slot on the left to see what can go there."))
  local off = f.candOff or 0
  for i, r in ipairs(f.candRows) do
    local c = list[off + i]
    r.cand = c
    if c then
      r.icon:SetTexture(iconOf(c.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
      r.icon:Show()
      r.text:SetText(itemName(c.item) or "?")
      local g = c.same and hx(GREY, "worn") or (num(c.gain) and signed(c.gain) .. hx(GREY, " " .. (HPI.BRAND_SHORT or "CS")))
        or (c.wait and hx(GREY, "...") or "")
      r.right:SetText(g .. "  " .. hx(GREY, c.tag or ""))
      r:Show()
    else
      r:Hide()
    end
  end
end

local function paintNumbers()
  local d = HPI.PlanDelta(st)
  local L = {}
  local brand = HPI.BRAND or "ChaseScore"
  if d and d.combat and not d.points then
    d = d.kept
    L[#L + 1] = hx(GREY, "In combat: the numbers from before the fight.")
  end
  if not d or not d.points then
    L[#L + 1] = hx(GREY, "Not worked out yet.")
  else
    local p = d.points
    local hexA = d.rankA and d.rankA.hex or WHITE
    local hexB = d.rankB and d.rankB.hex or WHITE
    if d.partial then
      L[#L + 1] = hx(GOLD, brand .. ": ") .. hx(GREY, "... (an item is still loading)")
    elseif num(p.a) or num(p.b) then
      L[#L + 1] = hx(GOLD, brand .. ": ") .. hx(hexA, num(p.a) and HPI.CapScore(p.a) or "?") .. " -> " .. hx(hexB, num(p.b) and HPI.CapScore(p.b) or "?") ..
        (num(p.d) and ("  " .. signed(p.d)) or "")
    else
      L[#L + 1] = hx(GOLD, brand .. ": ") .. hx(GREY, "no weights or BiS list for this spec; stats and item level only")
    end
    local pa, pb = d.rankA and d.rankA.pct, d.rankB and d.rankB.pct
    if num(pb) and HPI.PercentileWords then
      L[#L + 1] = hx(GOLD, "Percentile: ") .. (num(pa) and hx(hexA, HPI.PercentileWords(pa)) .. " -> " or "") ..
        hx(hexB, HPI.PercentileWords(pb))
    end
    if d.rankText then
      local SW = HPI.SpecWord or function(s) return s end
      L[#L + 1] = hx(GOLD, "Rank: ") .. d.rankText .. hx(GREY, " " .. SW(st.spec or "") .. " " ..
        (st.class and st.class:sub(1, 1) .. st.class:sub(2):lower() or ""))
    end
    local i = d.ilvl
    if num(i.b) then
      L[#L + 1] = hx(GOLD, "Average item level: ") .. (num(i.a) and string.format("%.1f -> ", i.a) or "") ..
        string.format("%.1f", i.b) .. (num(i.d) and ("  " .. signed(i.d, "%+.1f")) or "")
    end
    for _, e in ipairs(d.est or {}) do L[#L + 1] = hx(WHITE, e) end
    for _, s in ipairs(d.sets or {}) do
      L[#L + 1] = hx(GOLD, "Set: ") .. s.text .. ((s.d or 0) ~= 0 and ("  " .. signed(s.d)) or "")
    end
    local shown = 0
    for _, s in ipairs(d.stats or {}) do
      if shown >= 8 then break end
      shown = shown + 1
      L[#L + 1] = hx(GREY, s.label .. " ") .. string.format("%g -> %g", math.floor(s.a * 10 + 0.5) / 10,
        math.floor(s.b * 10 + 0.5) / 10) .. "  " .. signed(s.d, math.abs(s.d) < 10 and "%+.1f" or "%+d")
    end
    if #(d.stats or {}) == 0 then L[#L + 1] = hx(GREY, "No stat changed yet: click a slot and pick an item.") end
  end
  for idx, fsx in ipairs(f.lines) do fsx:SetText(L[idx] or "") end
end

local function paintTop()
  local SW = HPI.SpecWord or function(s) return s end
  f.title:SetText(hx(GOLD, "Gear planner: ") .. tostring(st.name or st.key) .. hx(GREY, "  (" .. SW(st.spec or "?") .. ")"))
  local specs = HPI.PlanSpecs(st.class)
  local step = #specs > 3 and 66 or 88
  for i, c in ipairs(f.specChips) do
    local sp = specs[i]
    c.spec = sp
    c:SetWidth(step - 4)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", f, "TOPLEFT", 12 + (i - 1) * step, -30)
    if sp then
      c.label:SetText(SW(sp))
      c:Show()
      if HPI.UIPicked then HPI.UIPicked(c, sp == st.spec) end
    else c:Hide() end
  end
  local sets = HPI.PlanSets(st)
  for i, c in ipairs(f.setChips) do
    local s = sets[i]
    c.setId = s and s.id
    if s then
      c.label:SetText(s.label)
      c:Show()
      if HPI.UIPicked then HPI.UIPicked(c, s.id == st.setId) end
    else c:Hide() end
  end
  local names = HPI.PlanNames(st)
  for i, c in ipairs(f.planChips) do
    local n = names[i]
    c.planName = n and n.name
    if n then c.label:SetText(n.name); c:Show() else c:Hide() end
  end
end

paint = function()
  if not (f and st) then return end
  paintTop()
  paintSlots()
  paintNumbers()
  paintCands()
end
PL.Paint = function() if f and f:IsShown() then paint() end end


local function chip(parent, text, w, fn)
  local c = HPI.UIChip and HPI.UIChip(parent, text, w, 18, fn) or CreateFrame("Button", nil, parent)
  if not c.label then
    c.label = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    c.label:SetPoint("CENTER", c, "CENTER", 0, 0)
    c.label:SetText(text)
  end
  if fn then c:SetScript("OnClick", fn) end
  return c
end

local function build()
  local solid = HPI.UISolid or function(t, c) t:SetColorTexture(c[1], c[2], c[3], c[4]) return t end
  local fs = HPI.UIText or function(p, t, j) local x = p:CreateFontString(nil, "OVERLAY", t); x:SetJustifyH(j or "LEFT"); return x end
  local B = HPI.BOARD or {}
  f = CreateFrame("Frame", "ChaseScorePlanner", UIParent)
  f:SetSize(V.W, V.H)
  f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
  pcall(f.SetFrameStrata, f, "HIGH")
  pcall(f.SetToplevel, f, true)
  f:EnableMouse(true)
  f:SetMovable(true)
  pcall(f.RegisterForDrag, f, "LeftButton")
  f:SetScript("OnDragStart", function(self) pcall(self.StartMoving, self) end)
  f:SetScript("OnDragStop", function(self) pcall(self.StopMovingOrSizing, self) end)
  solid(f:CreateTexture(nil, "BACKGROUND"), B.PANEL or { 0.045, 0.038, 0.03, 0.97 }):SetAllPoints(f)
  local edge = solid(f:CreateTexture(nil, "BORDER"), B.EDGE or { 0.62, 0.5, 0.22, 1 })
  edge:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0); edge:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0); edge:SetHeight(2)
  f.title = fs(f, "GameFontNormal", "LEFT")
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -8)
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 2)
  close:SetScript("OnClick", function() f:Hide() end)
  f.close = close

  f.specChips = {}
  for i = 1, 4 do
    local c = chip(f, "", 84, function(self)
      if self.spec then HPI.PlanSpec(st, self.spec); paint() end
    end)
    c:SetPoint("TOPLEFT", f, "TOPLEFT", 12 + (i - 1) * 88, -30)
    f.specChips[i] = c
  end
  f.setChips = {}
  for i = 1, 4 do
    local c = chip(f, "", 112, function(self)
      if self.setId and HPI.PlanUse(st, self.setId) then paint()
      elseif self.setId then HPI.Print("Not known for this player yet.") end
    end)
    c:SetPoint("TOPLEFT", f, "TOPLEFT", 12 + 3 * 88 + 8 + (i - 1) * 104, -30)
    c:SetWidth(100)
    f.setChips[i] = c
  end

  f.slotRows = {}
  for i, slot in ipairs(PL.SLOTS) do
    local b = chip(f, nil, 320, nil)
    b:SetHeight(V.ROW_H - 2)
    b:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -56 - (i - 1) * V.ROW_H)
    b.slot = slot
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", b, "LEFT", 2, 0)
    b.text = fs(b, "GameFontHighlightSmall", "LEFT")
    b.text:SetPoint("LEFT", b, "LEFT", 22, 0)
    b.text:SetWidth(262)
    b.ilvl = fs(b, "GameFontHighlightSmall", "RIGHT")
    b.ilvl:SetPoint("RIGHT", b, "RIGHT", -4, 0)
    pcall(b.RegisterForClicks, b, "LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
      local it = st.cur[self.slot]
      local link = it and HPI.PlanLinkOf(it)
      if link and HPI.ItemClick and HPI.ItemClick(link, button) then return end
      if button == "RightButton" then HPI.PlanPut(st, self.slot, nil); paint(); return end
      f.slot, f.candOff = self.slot, 0
      paint()
    end)
    b:SetScript("OnEnter", function(self)
      if st and st.cur[self.slot] then tipItem(self, st.cur[self.slot], "Click: what can go here. Right-click: empty it.") end
    end)
    b:SetScript("OnLeave", tipHide)
    f.slotRows[i] = b
  end

  f.lines = {}
  local x0 = 12 + 320 + 18
  for i = 1, 17 do
    local l = fs(f, "GameFontHighlightSmall", "LEFT")
    l:SetPoint("TOPLEFT", f, "TOPLEFT", x0, -56 - (i - 1) * 14)
    l:SetWidth(V.W - x0 - 12)
    f.lines[i] = l
  end

  f.candHead = fs(f, "GameFontNormalSmall", "LEFT")
  f.candHead:SetPoint("TOPLEFT", f, "TOPLEFT", x0, -56 - 17 * 14 - 6)
  f.candRows = {}
  for i = 1, V.CAND_ROWS do
    local r = chip(f, nil, V.W - x0 - 12, nil)
    r:SetHeight(V.ROW_H - 3)
    r:SetPoint("TOPLEFT", f, "TOPLEFT", x0, -56 - 17 * 14 - 22 - (i - 1) * (V.ROW_H - 2))
    r.icon = r:CreateTexture(nil, "OVERLAY")
    r.icon:SetSize(14, 14)
    r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
    r.text = fs(r, "GameFontHighlightSmall", "LEFT")
    r.text:SetPoint("LEFT", r, "LEFT", 20, 0)
    r.text:SetWidth(180)
    r.right = fs(r, "GameFontHighlightSmall", "RIGHT")
    r.right:SetPoint("RIGHT", r, "RIGHT", -4, 0)
    r:SetScript("OnClick", function(self, button)
      local c = self.cand
      if not c then return end
      if c.link and HPI.ItemClick and HPI.ItemClick(c.link, button) then return end
      HPI.PlanPut(st, f.slot, c.item)
      paint()
    end)
    r:SetScript("OnEnter", function(self)
      local c = self.cand
      if c then tipItem(self, c.item, c.tag and ("From: " .. c.tag) or nil) end
    end)
    r:SetScript("OnLeave", tipHide)
    r:Hide()
    f.candRows[i] = r
  end
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, delta)
    local n = #(f.cands or {})
    local off = math.max(0, math.min(math.max(0, n - V.CAND_ROWS), (f.candOff or 0) - (tonumber(delta) or 0) * 3))
    if off ~= f.candOff then f.candOff = off; paintCands() end
  end)

  local yb = 12
  f.nameBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  f.nameBox:SetSize(110, 18)
  f.nameBox:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, yb + 20)
  pcall(f.nameBox.SetAutoFocus, f.nameBox, false)
  pcall(f.nameBox.SetMaxLetters, f.nameBox, 24)
  f.nameBox:SetScript("OnEscapePressed", function(self) pcall(self.ClearFocus, self) end)
  f.save = chip(f, "Save", 50, function()
    local name = f.nameBox:GetText()
    if type(name) ~= "string" or name:gsub("%s", "") == "" then name = "Plan " .. (#HPI.PlanNames(st) + 1) end
    if HPI.PlanSave(st, name) then HPI.Print("Saved the plan \"" .. name .. "\".") end
    pcall(f.nameBox.ClearFocus, f.nameBox)
    paint()
  end)
  f.save:SetPoint("LEFT", f.nameBox, "RIGHT", 6, 0)
  f.reset = chip(f, "Reset", 50, function() HPI.PlanReset(st); paint() end)
  f.reset:SetPoint("LEFT", f.save, "RIGHT", 6, 0)
  f.planChips = {}
  for i = 1, PL.NAMES_MAX do
    local c = chip(f, "", 62, nil)
    pcall(c.RegisterForClicks, c, "LeftButtonUp", "RightButtonUp")
    c:SetScript("OnClick", function(self, button)
      if not self.planName then return end
      if button == "RightButton" then HPI.PlanDelete(st, self.planName)
      else HPI.PlanLoad(st, self.planName) end
      paint()
    end)
    c:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12 + 238 + (i - 1) * 44, yb + 20)
    c:SetWidth(42)
    c:Hide()
    f.planChips[i] = c
  end
  f.hint = fs(f, "GameFontDisableSmall", "LEFT")
  f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, yb)
  f.hint:SetText((HPI.ITEM_CLICK_HINT or "Ctrl-click: open link") ..
    "   Shift-click an item in your bags: try it here.   Saved plans: click to load, right-click to delete.")
  local special = HPI.Global("UISpecialFrames")
  if type(special) == "table" then table.insert(special, "ChaseScorePlanner") end
  f:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  f:RegisterEvent("PLAYER_REGEN_ENABLED")
  f:SetScript("OnEvent", function(self)
    if not self:IsShown() or not st then return end

    if self.soon then return end
    self.soon = true
    HPI.After(1, function() self.soon = nil; if self:IsShown() then pcall(paint) end end, "PlannerView:paint")
  end)
  f:Hide()
  return f
end


function HPI.OpenPlanner(key, spec)
  if type(key) ~= "string" then return nil end
  local plan = HPI.PlanOpen(key, spec)
  if not plan then HPI.Print("No gear known for that player yet: inspect them first."); return nil end
  st = plan
  if not f then build() end
  f.slot, f.candOff = nil, 0
  f:Show()
  local ok, err = pcall(paint)
  if not ok and HPI.Probe then pcall(HPI.Probe, "planner", tostring(err), true) end
  return f
end
function HPI.PlannerState() return st end
function HPI.PlannerFrame() return f end


function HPI.PlannerButton(parent, getKey, text, w)
  if type(parent) ~= "table" then return nil end
  local b = chip(parent, text or "Gear planner", w or 84, function()
    local key, spec = getKey()
    if key then HPI.OpenPlanner(key, spec) end
  end)
  b:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    pcall(function()
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine("Gear planner", 1, 0.82, 0)
      GameTooltip:AddLine("Swap gear in and out and see " .. (HPI.BRAND or "ChaseScore") .. ", rank, item level, stats " ..
        "and the est. DPS change.", 1, 1, 1, true)
      GameTooltip:Show()
    end)
  end)
  b:SetScript("OnLeave", tipHide)
  return b
end


if hooksecurefunc then
  pcall(hooksecurefunc, "ChatEdit_InsertLink", function(link)
    if HPI.itemLinkFromUs or not (f and f:IsShown() and st) then return end
    if type(link) ~= "string" or not link:find("|Hitem:", 1, true) then return end
    if HPI.CanCompute and not HPI.CanCompute() then return end
    local ok, slot = pcall(HPI.PlanLink, st, link)
    if ok and slot then f.slot, f.candOff = slot, 0; pcall(paint) end
  end)
end



if type(HPI.GearSeenPaint) == "function" and not rawget(HPI, "plannerSpecsHooked") then
  HPI.plannerSpecsHooked = true
  local orig = HPI.GearSeenPaint
  HPI.GearSeenPaint = function(p, gst, ...)

    if HPI.CanCompute and not HPI.CanCompute() then return orig(p, gst, ...) end
    local r = orig(p, gst, ...)
    pcall(function()
      if type(p) ~= "table" or type(p.gs) ~= "table" then return end
      if not rawget(p, "planBtn") then
        p.planBtn = HPI.PlannerButton(p, function()
          local tab = p.gs.tab
          return p.gs.key, (tab ~= "all") and tab or nil
        end)
        p.planBtn:SetPoint("TOPRIGHT", p, "TOPRIGHT", -8, -6)
        p.planNote = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        p.planNote:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -8, 4)
        p.planNote:SetText("Ctrl-click an item: open link")
      end
      p.planBtn:Show()
      p.planNote:Show()
    end)
    return r
  end
end


if type(HPI.SheetOpen) == "function" and not rawget(HPI, "plannerCardHooked") then
  HPI.plannerCardHooked = true
  local orig = HPI.SheetOpen
  HPI.SheetOpen = function(key, ...)
    local r = orig(key, ...)
    pcall(function()
      local sheet = HPI.SheetFrame and HPI.SheetFrame()
      if type(sheet) ~= "table" then return end
      if not rawget(sheet, "planBtn") then
        sheet.planBtn = HPI.PlannerButton(sheet, function()
          local v = HPI.SheetView and HPI.SheetView()
          return v and v.key or nil, nil
        end, "Planner", 56)
        local ranged = type(rawget(sheet, "slots")) == "table" and sheet.slots[18]
        if ranged then sheet.planBtn:SetPoint("LEFT", ranged, "RIGHT", 10, 0)
        else sheet.planBtn:SetPoint("BOTTOMLEFT", sheet, "BOTTOMLEFT", 10, 10) end
      end
      local v = HPI.SheetView and HPI.SheetView()
      HPI.UIShowIf(sheet.planBtn, not (v and (v.inner == "why" or v.inner == "specs")))
    end)
    return r
  end
end

if HPI.SlashAdd then
  HPI.SlashAdd("plan", function(rest)
    rest = type(rest) == "string" and rest:gsub("^%s+", ""):gsub("%s+$", "") or ""
    local key
    if rest == "" or rest:lower() == "me" then key = HPI.OwnKey and HPI.OwnKey()
    else key = HPI.FindPlayer and HPI.FindPlayer(rest) end
    if not key then HPI.Print("No player by that name is stored."); return end
    HPI.OpenPlanner(key)
  end, "/cs plan [name | me] - the gear planner: swap gear and see the score, rank, item level and stats change")
end
