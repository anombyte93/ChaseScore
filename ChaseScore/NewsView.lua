



local ADDON, HPI = ...

if not HPI.IsForever() then return end

local B = HPI.BOARD
if not (B and HPI.UIChip and HPI.UIText and HPI.UISolid) then return end
local V = { W = 560, HEAD = 104, PAD = 18, CARD_H = 60, GAP = 8, ICON = 40, FOOT = 50, CARDS = 5, BTN_W = 84, NAME = "ChaseScoreNews" }
HPI.NEWSVIEW = V
local GOLD, WHITE, GREY = B.HEX.GOLD, B.HEX.WHITE, B.HEX.GREY
local solid, text, chip = HPI.UISolid, HPI.UIText, HPI.UIChip
local function hex(t, h) return "|cff" .. h .. tostring(t) .. "|r" end

local win
local entries, page = {}, 1


local function blend(t, dir, a, b)
  t:SetColorTexture(1, 1, 1, 1)
  local ok = type(CreateColor) == "function" and type(t.SetGradient) == "function" and
    pcall(t.SetGradient, t, dir, CreateColor(a[1], a[2], a[3], a[4]), CreateColor(b[1], b[2], b[3], b[4]))
  if not ok then local c = a[4] > b[4] and a or b; t:SetColorTexture(c[1], c[2], c[3], c[4] * 0.5) end
end

local function fade(region, delay, len, from, to, loop)
  local ok, g = pcall(region.CreateAnimationGroup, region)
  if not ok or type(g) ~= "table" then return nil end
  local ok2 = pcall(function()
    local a = g:CreateAnimation("Alpha")
    a:SetFromAlpha(from); a:SetToAlpha(to); a:SetDuration(len)
    if delay > 0 then a:SetStartDelay(delay) end
    a:SetSmoothing("IN_OUT")
    if loop then g:SetLooping("BOUNCE") else g:SetToFinalAlpha(true) end
  end)
  return ok2 and g or nil
end

local function makeCard(f, i)
  local r = CreateFrame("Frame", nil, f)
  r:SetSize(V.W - 2 * V.PAD, V.CARD_H)
  r:SetPoint("TOPLEFT", f, "TOPLEFT", V.PAD, -(V.HEAD + 10 + (i - 1) * (V.CARD_H + V.GAP)))
  r.face = solid(r:CreateTexture(nil, "BACKGROUND"), { 0.1, 0.085, 0.06, 0.95 })
  r.face:SetAllPoints(r)
  r.shine = r:CreateTexture(nil, "BORDER")
  r.shine:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
  r.shine:SetPoint("BOTTOMRIGHT", r, "BOTTOM", 0, 0)
  blend(r.shine, "HORIZONTAL", { 0.62, 0.5, 0.22, 0.16 }, { 0.62, 0.5, 0.22, 0 })
  r.edge = solid(r:CreateTexture(nil, "ARTWORK"), B.EDGE)
  r.edge:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
  r.edge:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
  r.edge:SetWidth(3)
  r.rim = solid(r:CreateTexture(nil, "ARTWORK"), B.EDGE)
  r.rim:SetSize(V.ICON + 2, V.ICON + 2)
  r.rim:SetPoint("LEFT", r, "LEFT", 13, 0)
  r.icon = r:CreateTexture(nil, "OVERLAY")
  r.icon:SetSize(V.ICON, V.ICON)
  r.icon:SetPoint("CENTER", r.rim, "CENTER", 0, 0)
  pcall(r.icon.SetTexCoord, r.icon, 0.08, 0.92, 0.08, 0.92)
  r.title = text(r, "GameFontNormal", "LEFT")
  r.title:SetPoint("TOPLEFT", r, "TOPLEFT", 68, -9)
  r.line = text(r, "GameFontHighlightSmall", "LEFT")
  r.line:SetPoint("TOPLEFT", r, "TOPLEFT", 68, -27)
  pcall(r.line.SetWordWrap, r.line, true)
  pcall(r.line.SetJustifyV, r.line, "TOP")
  r.go = chip(r, "Show me", V.BTN_W, 22, function()
    local it = r.item
    if not (it and it.go) then return end
    HPI.NewsViewHide()
    pcall(it.go)
  end)
  r.go:SetPoint("RIGHT", r, "RIGHT", -12, 0)
  r.goRim = solid(r:CreateTexture(nil, "ARTWORK"), { B.EDGE[1], B.EDGE[2], B.EDGE[3], 0.9 })
  r.goRim:SetPoint("TOPLEFT", r.go, "TOPLEFT", -1, 1)
  r.goRim:SetPoint("BOTTOMRIGHT", r.go, "BOTTOMRIGHT", 1, -1)
  if r.go.face then r.go.face:SetColorTexture(0.2, 0.155, 0.06, 1) end
  r.anim = fade(r, 0.12 + i * 0.09, 0.28, 0, 1) or false
  return r
end

local paint
local function create()
  local f = CreateFrame("Frame", V.NAME, UIParent, "BackdropTemplate")
  f:SetWidth(V.W)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetClampedToScreen(true)
  f:SetScript("OnDragStart", function(self) pcall(self.StartMoving, self) end)
  f:SetScript("OnDragStop", function(self) pcall(self.StopMovingOrSizing, self) end)
  f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  if f.SetBackdrop then
    pcall(f.SetBackdrop, f, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    pcall(f.SetBackdropColor, f, B.PANEL[1], B.PANEL[2], B.PANEL[3], 0.98)
    pcall(f.SetBackdropBorderColor, f, B.EDGE[1], B.EDGE[2], B.EDGE[3], B.EDGE[4])
  end
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, V.NAME) end

  f.head = f:CreateTexture(nil, "BORDER")
  f.head:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
  f.head:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
  f.head:SetHeight(V.HEAD - 1)
  blend(f.head, "VERTICAL", { 0.13, 0.1, 0.045, 0.35 }, { 0.42, 0.32, 0.1, 0.85 })
  f.rule = solid(f:CreateTexture(nil, "ARTWORK"), B.EDGE)
  f.rule:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -V.HEAD)
  f.rule:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -V.HEAD)
  f.rule:SetHeight(1)
  f.glow = f:CreateTexture(nil, "ARTWORK")
  f.glow:SetSize(118, 118)
  f.glow:SetPoint("CENTER", f, "TOPLEFT", 62, -52)
  f.glow:SetTexture("Interface\\Cooldown\\star4")
  pcall(f.glow.SetBlendMode, f.glow, "ADD")
  f.glow:SetVertexColor(1, 0.78, 0.25, 0.55)
  f.glowAnim = fade(f.glow, 0, 1.8, 0.35, 0.9, true) or false
  f.logo = f:CreateTexture(nil, "OVERLAY")
  f.logo:SetSize(76, 76)
  f.logo:SetPoint("CENTER", f, "TOPLEFT", 62, -52)
  if HPI.LogoPath then f.logo:SetTexture(HPI.LogoPath(nil, true)) end
  f.kicker = text(f, "GameFontHighlightSmall", "LEFT")
  f.kicker:SetPoint("TOPLEFT", f, "TOPLEFT", 116, -22)
  f.title = text(f, "GameFontNormalHuge", "LEFT")
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 116, -40)
  f.sub = text(f, "GameFontHighlightSmall", "LEFT")
  f.sub:SetPoint("TOPLEFT", f, "TOPLEFT", 116, -70)
  f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 1)
  f.cards = {}
  for i = 1, V.CARDS do f.cards[i] = makeCard(f, i) end

  f.tick = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
  f.tick:SetSize(22, 22)
  f.tick:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", V.PAD - 3, 14)
  f.tick:SetScript("OnClick", function(self) HPI.NewsPopupSet(self:GetChecked() and true or false) end)
  f.tickText = text(f, "GameFontHighlightSmall", "LEFT")
  f.tickText:SetPoint("LEFT", f.tick, "RIGHT", 4, 0)
  f.tickText:SetText(hex("Show this after an update", GREY))
  f.newer = chip(f, "Newer", 60, 22, function() if page > 1 then page = page - 1; paint() end end)
  f.older = chip(f, "Older", 60, 22, function() if entries[page + 1] then page = page + 1; paint() end end)
  f.ok = chip(f, "Got it", 110, 26, function() HPI.NewsViewHide() end)
  f.ok:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -V.PAD, 12)
  if HPI.UIPicked then HPI.UIPicked(f.ok, true) end
  f.older:SetPoint("RIGHT", f.ok, "LEFT", -12, 0)
  f.newer:SetPoint("RIGHT", f.older, "LEFT", -6, 0)
  f:Hide()
  return f
end

function paint()
  local e = entries[page]
  if not (win and e) then return end
  local ver = page == 1 and HPI.NewsVersion and HPI.NewsVersion() or nil
  win.kicker:SetText(hex("WHAT'S NEW IN " .. tostring(HPI.BRAND or "ChaseScore"):upper(), GOLD))
  win.title:SetText(hex(e.title, WHITE))
  win.sub:SetText(hex((ver and ("Version " .. ver .. "  -  ") or "") .. e.date, "b8ab8c"))
  for i, r in ipairs(win.cards) do
    local it = e.items[i]
    r.item = it
    if it then
      r.icon:SetTexture(it.icon)
      r.title:SetText(hex(it.title, GOLD))
      local w = V.W - 2 * V.PAD - 68 - 14
      if it.go then
        r.go.label:SetText(it.label or "Show me")
        r.go:Show()
        r.goRim:Show()
        w = w - V.BTN_W - 12
      else r.go:Hide(); r.goRim:Hide() end
      r.line:SetWidth(w)
      r.line:SetText(hex(it.line, "d8d2c4"))
      r:Show()
      if r.anim then r:SetAlpha(0); pcall(r.anim.Stop, r.anim); if not pcall(r.anim.Play, r.anim) then r:SetAlpha(1) end end
    else r:Hide() end
  end
  win:SetHeight(V.HEAD + 10 + #e.items * (V.CARD_H + V.GAP) + V.FOOT)
  local many = #entries > 1
  HPI.UIShowIf(win.newer, many and page > 1)
  HPI.UIShowIf(win.older, many and entries[page + 1] ~= nil)
  win.tick:SetChecked(HPI.NewsPopupOn())
end

function HPI.NewsViewShow(es, i)
  entries, page = es, i or 1
  win = win or create()
  win:Show()
  paint()
  if win.glowAnim then pcall(win.glowAnim.Play, win.glowAnim) end

  HPI.After(1.5, function() for _, r in ipairs(win.cards) do r:SetAlpha(1) end end, "News:cards")
  return win:IsShown() and true or false
end
function HPI.NewsViewHide() if win then win:Hide() end end
function HPI.NewsViewShown() return win ~= nil and win:IsShown() and true or false end
function HPI.NewsViewFrame() return win end
