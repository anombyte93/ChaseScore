





local ADDON, HPI = ...
HPI.ARMORY_LOCALE = { us = "en-us", eu = "en-gb", kr = "ko-kr", tw = "zh-tw" }
function HPI.ArmoryRegion()
  local s = type(HPI.db) == "table" and HPI.db.settings
  local r = type(s) == "table" and s.region
  return HPI.ARMORY_LOCALE[r] and r or "us"
end

function HPI.ArmorySlug(full)
  if type(full) ~= "string" or (HPI.IsSecret and HPI.IsSecret(full)) then return nil end
  local first, sur = full:match("^%s*([^%s%-]+)[%s%-]+([^%s%-]+)%s*$")
  if not first then return nil end
  local both = first .. sur
  if both:find("[%c%p%d]") then return nil end
  return (first .. "-" .. sur):lower()
end
local function enc(s) return (s:gsub("[\128-\255]", function(c) return string.format("%%%02X", c:byte()) end)) end
function HPI.ArmoryURL(full, region)
  local slug = HPI.ArmorySlug(full)
  if not slug then return nil end
  region = HPI.ARMORY_LOCALE[region] and region or HPI.ArmoryRegion()
  return "https://worldofwarcraft.blizzard.com/" .. HPI.ARMORY_LOCALE[region] .. "/forever/" .. region ..
    "/armory/character/" .. enc(slug)
end
local box
function HPI.ArmoryShow(full)
  local url = HPI.ArmoryURL(full)
  if not url then
    if HPI.Print then HPI.Print("No armory link: the full name (first name and surname) isn't known.") end
    return false
  end
  if not CreateFrame then return false end
  if not box then
    box = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    box:SetSize(470, 74)
    box:SetPoint("CENTER")
    if box.SetFrameStrata then box:SetFrameStrata("DIALOG") end
    if box.SetBackdrop then
      pcall(box.SetBackdrop, box, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
      pcall(box.SetBackdropColor, box, 0.05, 0.04, 0.03, 0.95)
    end
    box.note = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    box.note:SetPoint("TOPLEFT", box, "TOPLEFT", 10, -8)
    box.note:SetText("Ctrl+C to copy, Escape to close. The armory shows level 10+, as of their last logout.")
    box.edit = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
    box.edit:SetSize(440, 22)
    box.edit:SetPoint("TOPLEFT", box, "TOPLEFT", 16, -30)
    if box.edit.SetAutoFocus then box.edit:SetAutoFocus(true) end
    box.edit:SetScript("OnEscapePressed", function() box:Hide() end)
    box.edit:SetScript("OnEnterPressed", function() box:Hide() end)
  end
  box.url = url
  box.edit:SetText(url)
  box:Show()
  if box.edit.SetFocus then box.edit:SetFocus() end
  if box.edit.HighlightText then box.edit:HighlightText() end
  return true
end
HPI.ArmoryBox = function() return box end






function HPI.ArmoryWant() return false end
function HPI.ArmoryWantFromSearch() return 0 end

if HPI.SlashAdd then HPI.SlashAdd("armory", function()
  local full
  if UnitExists and UnitIsPlayer and HPI.Safe(UnitExists, "target") and HPI.Safe(UnitIsPlayer, "target") then
    local n, s = HPI.Safe(UnitName, "target")
    n, s = HPI.Plain(n, "string"), HPI.Plain(s, "string")
    if n and s and s ~= "" then full = n .. " " .. s end
  end
  if not full and HPI.SheetShownName then full = HPI.SheetShownName() end
  if not full and HPI.OwnFullName then full = HPI.OwnFullName() end
  HPI.ArmoryShow(full)
end, "/cs armory - the Blizzard armory link for your target, the card on screen or you") end
