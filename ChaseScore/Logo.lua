 
 
 
 
 
 
 
 
 
local _, HPI = ...

 
HPI.LOGO = 1
 
HPI.LOGO_COMPARTMENT = true

local DIR = "Interface\\AddOns\\ChaseScore\\Media\\"

 
function HPI.LogoPath(n, big)
  n = tonumber(n or HPI.LOGO)
  if n ~= 1 and n ~= 2 and n ~= 3 then n = 1 end
  return DIR .. "RatScoreLogo" .. n .. (big and "_256" or "") .. ".tga"
end

 
function HPI.LogoMarkup(size)
  size = tonumber(size) or 14
  return "|T" .. HPI.LogoPath() .. ":" .. size .. ":" .. size .. "|t"
end

 
 
local function decorate(f)
  if not f or rawget(f, "logo") then return end
  local ok, tex = pcall(f.CreateTexture, f, nil, "ARTWORK")
  if not ok or not tex then return end
  f.logo = tex
  pcall(tex.SetSize, tex, 20, 20)
  pcall(tex.SetPoint, tex, "TOPLEFT", f, "TOPLEFT", 9, -5)
  pcall(tex.SetTexture, tex, HPI.LogoPath())
  local title = rawget(f, "title")
  if title then
    pcall(title.ClearAllPoints, title)
    pcall(title.SetPoint, title, "TOPLEFT", f, "TOPLEFT", 33, -7)
  end
end

local ensure = HPI.WindowEnsure
if type(ensure) == "function" then
  HPI.WindowEnsure = function(...)
    local f = ensure(...)
    if f then pcall(decorate, f) end
    return f
  end
end

 
local function compartment()
  if not HPI.LOGO_COMPARTMENT or HPI.logoCompartment then return end
  local acf = _G.AddonCompartmentFrame
  if type(acf) ~= "table" or type(acf.RegisterAddon) ~= "function" then return end
  local ok = pcall(acf.RegisterAddon, acf, {
    text = HPI.BRAND,
    icon = HPI.LogoPath(),
    notCheckable = true,
    registerForAnyClick = true,
    func = function() if HPI.BoardToggle then pcall(HPI.BoardToggle) end end,
    funcOnEnter = function(button)
      if not GameTooltip or not button then return end
      pcall(GameTooltip.SetOwner, GameTooltip, button, "ANCHOR_LEFT")
      pcall(GameTooltip.SetText, GameTooltip, HPI.BRAND)
      pcall(GameTooltip.AddLine, GameTooltip, "Click to open or close the " .. HPI.BRAND .. " window.", 1, 1, 1, true)
      pcall(GameTooltip.Show, GameTooltip)
    end,
    funcOnLeave = function() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end,
  })
  HPI.logoCompartment = ok
end

 
local ev = HPI.IsForever and HPI.IsForever() and CreateFrame and CreateFrame("Frame")
if ev then
  pcall(ev.RegisterEvent, ev, "PLAYER_LOGIN")
  HPI.PerfFrame(ev, "Logo")
  ev:SetScript("OnEvent", function() pcall(compartment) end)
end
 
