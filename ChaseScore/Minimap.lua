 
 
 
 
 
 
 
 
local ADDON, HPI = ...

if not HPI.IsForever() then return end

local MM = { SIZE = 31, ICON = 20, BORDER = 53, ANGLE = 200, PAD = 10, NAME = "ChaseScoreMinimapButton" }
HPI.MINIMAP = MM

 
HPI.DEFAULTS = HPI.DEFAULTS or { settings = {} }
HPI.DEFAULTS.settings = HPI.DEFAULTS.settings or {}
if HPI.DEFAULTS.settings.minimapButton == nil then HPI.DEFAULTS.settings.minimapButton = true end
if HPI.SETTING_SPEC and not HPI.SETTING_SPEC.minimapButton then HPI.SETTING_SPEC.minimapButton = { kind = "bool" } end

function HPI.MinimapWanted()
  local s = HPI.db and HPI.db.settings
  return not (s and s.minimapButton == false)
end

 
local function store()
  if not HPI.db then return nil end
  local m = HPI.db.minimap
  if type(m) ~= "table" then m = {}; HPI.db.minimap = m end
  if type(m.minimapPos) ~= "number" or m.minimapPos ~= m.minimapPos then m.minimapPos = MM.ANGLE end
  m.hide = not HPI.MinimapWanted()
  return m
end
HPI.MinimapStore = store

 
function HPI.MinimapAngle(cx, cy, x, y)
  local a = math.deg((math.atan2 or math.atan)(y - cy, x - cx))
  if a < 0 then a = a + 360 end
  return math.floor(a * 10 + 0.5) / 10
end
function HPI.MinimapOffset(angle, radius)
  local r = math.rad(tonumber(angle) or MM.ANGLE)
  radius = tonumber(radius) or 80
  return math.floor(math.cos(r) * radius * 10 + 0.5) / 10, math.floor(math.sin(r) * radius * 10 + 0.5) / 10
end
local function radius(map)
  local w = map and HPI.Plain(HPI.Safe(map.GetWidth, map), "number")
  if not w or w <= 0 then w = 140 end
  return w / 2 + MM.PAD
end

 
function HPI.MinimapClick(button)
  if button == "RightButton" then
    if HPI.WindowShow then HPI.WindowShow("settings") end
    return "settings"
  end
  if HPI.WindowShown and HPI.WindowShown() then
    if HPI.WindowHide then HPI.WindowHide() end
    return "hide"
  end
  if HPI.WindowShow then HPI.WindowShow() end
  return "board"
end
MM.LINES = { "Left-click: open or close the board.", "Right-click: all settings.",
  "Drag: move it round the minimap." }
function HPI.MinimapTooltip(tt)
  if type(tt) ~= "table" then return false end
  local title = (HPI.LogoMarkup and (HPI.LogoMarkup(16) .. " ") or "") .. HPI.BRAND
  pcall(tt.SetText, tt, title, 1, 0.82, 0)
  for _, l in ipairs(MM.LINES) do pcall(tt.AddLine, tt, l, 1, 1, 1, true) end
  return true
end

 
function HPI.MinimapButtonMake(parent, name, preview)
  local b = CreateFrame("Button", name, parent)
  b:SetSize(MM.SIZE, MM.SIZE)
  pcall(b.SetFrameStrata, b, "MEDIUM")
  pcall(b.SetFrameLevel, b, 8)
  b.back = b:CreateTexture(nil, "BACKGROUND")
  pcall(b.back.SetTexture, b.back, "Interface\\Minimap\\UI-Minimap-Background")
  b.back:SetSize(MM.ICON + 4, MM.ICON + 4)
  b.back:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(MM.ICON, MM.ICON)
  b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
  pcall(b.icon.SetTexture, b.icon, HPI.LogoPath and HPI.LogoPath() or "Interface\\Icons\\INV_Misc_QuestionMark")
  b.border = b:CreateTexture(nil, "OVERLAY")
  b.border:SetSize(MM.BORDER, MM.BORDER)
  b.border:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
  pcall(b.border.SetTexture, b.border, "Interface\\Minimap\\MiniMap-TrackingBorder")
  pcall(b.SetHighlightTexture, b, "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  if preview then return b end
  pcall(b.RegisterForClicks, b, "LeftButtonUp", "RightButtonUp")
  pcall(b.RegisterForDrag, b, "LeftButton")
  b:SetScript("OnClick", function(_, button) pcall(HPI.MinimapClick, button) end)
  b:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    pcall(GameTooltip.SetOwner, GameTooltip, self, "ANCHOR_LEFT")
    HPI.MinimapTooltip(GameTooltip)
    pcall(GameTooltip.Show, GameTooltip)
  end)
  b:SetScript("OnLeave", function() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end)
  b:SetScript("OnDragStart", function(self)
    self.dragging = true
    HPI.PerfFrame(self, "Minimap")
    self:SetScript("OnUpdate", function(s) pcall(HPI.MinimapDragStep, s) end)
  end)
  b:SetScript("OnDragStop", function(self)
    self.dragging = false
    HPI.PerfFrame(self, "Minimap")
    self:SetScript("OnUpdate", nil)
    pcall(HPI.MinimapDragStep, self)
  end)
  return b
end

 
function HPI.MinimapPlace(b, map, angle)
  if not (b and map) then return end
  local x, y = HPI.MinimapOffset(angle, radius(map))
  b:ClearAllPoints()
  b:SetPoint("CENTER", map, "CENTER", x, y)
end
 
function HPI.MinimapDragStep(b)
  local map, m = _G.Minimap, store()
  if not (map and m and GetCursorPosition) then return nil end
  local mx, my = GetCursorPosition()
  local s = HPI.Plain(HPI.Safe(map.GetEffectiveScale, map), "number") or 1
  local cx, cy = HPI.Safe(map.GetCenter, map)
  if not (HPI.Plain(cx, "number") and HPI.Plain(cy, "number") and HPI.Plain(mx, "number")) then return nil end
  m.minimapPos = HPI.MinimapAngle(cx, cy, mx / s, my / s)
  HPI.MinimapPlace(b, map, m.minimapPos)
  return m.minimapPos
end

 
function HPI.MinimapButton()
  if MM.lib and MM.lib.GetMinimapButton then
    local ok, b = pcall(MM.lib.GetMinimapButton, MM.lib, HPI.BRAND)
    if ok and b then return b end
  end
  return MM.button
end
function HPI.MinimapRefresh()
  local m = store()
  if not m then return false end
  if MM.lib then
    pcall(MM.lib.Refresh, MM.lib, HPI.BRAND, m)
    if m.hide then pcall(MM.lib.Hide, MM.lib, HPI.BRAND) else pcall(MM.lib.Show, MM.lib, HPI.BRAND) end
    return true
  end
  local b = MM.button
  if not b then return false end
  HPI.MinimapPlace(b, _G.Minimap, m.minimapPos)
  if m.hide then b:Hide() else b:Show() end
  return true
end

function HPI.MinimapInit()
  if MM.made then return HPI.MinimapButton() end
  local m = store()
  if not m then return nil end
  MM.made = true
  local LS = _G.LibStub
  local function lib(name)
    if type(LS) ~= "table" or type(LS.GetLibrary) ~= "function" then return nil end
    local ok, l = pcall(LS.GetLibrary, LS, name, true)
    return ok and type(l) == "table" and l or nil
  end
  local ldb, icon = lib("LibDataBroker-1.1"), lib("LibDBIcon-1.0")
  if type(ldb) == "table" and type(icon) == "table" and ldb.NewDataObject and icon.Register then
    local ok = pcall(function()
      local obj = ldb:NewDataObject(HPI.BRAND, { type = "launcher", label = HPI.BRAND,
        icon = HPI.LogoPath and HPI.LogoPath() or nil,
        OnClick = function(_, button) pcall(HPI.MinimapClick, button) end,
        OnTooltipShow = function(tt) HPI.MinimapTooltip(tt) end })
      icon:Register(HPI.BRAND, obj, m)
    end)
    if ok then MM.lib, MM.via = icon, "LibDBIcon"; HPI.MinimapRefresh(); return HPI.MinimapButton() end
  end
  local map = _G.Minimap
  if not map then MM.made = false; return nil end
  MM.button = HPI.MinimapButtonMake(map, MM.NAME, false)
  MM.via = "own"
  HPI.MinimapRefresh()
  return MM.button
end

 
local setOrig = HPI.SetSetting
if type(setOrig) == "function" then
  HPI.SetSetting = function(key, ...)
    local a, b = setOrig(key, ...)
    if key == "minimapButton" then pcall(HPI.MinimapRefresh) end
    return a, b
  end
end

local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "PLAYER_LOGIN")
HPI.PerfFrame(ev, "Minimap")
ev:SetScript("OnEvent", function() pcall(HPI.MinimapInit) end)
