





local ADDON, HPI = ...

if not HPI.IsForever() then return end

local SHOW, FADE, BELOW = 8, 2, 3
local frame

local function fontOf()
  local font, size, flags
  local ef = UIErrorsFrame
  if type(ef) == "table" and type(ef.GetFont) == "function" then
    local ok, path, height, style = pcall(ef.GetFont, ef)
    if ok then
      font = type(path) == "string" and path or nil
      size = type(height) == "number" and height or nil
      flags = type(style) == "string" and style ~= "" and style or nil
    end
  end
  return font or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", (size or 20) + 2, flags or "OUTLINE"
end

local function make()
  if frame then return frame end
  local ok, f = pcall(CreateFrame, "MessageFrame", nil, UIParent)
  if ok and f then frame = f end
  return frame
end

function HPI.ToastInit() return make() ~= nil end


function HPI.Toast(text)
  if type(text) ~= "string" or text == "" then return false end


  if HPI.Light and HPI.Light() and not (HPI.LightPopups and HPI.LightPopups()) then return false end
  local f = make()
  if not f then return false end
  local font, size, flags = fontOf()
  local ok = pcall(function()
    f:Clear()
    f:SetSize(1000, size + 4)
    f:SetFont(font, size, flags)
    f:SetJustifyH("CENTER")
    f:SetJustifyV("MIDDLE")
    f:SetInsertMode("BOTTOM")
    f:SetTimeVisible(SHOW)
    f:SetFadeDuration(FADE)
    f:SetFading(true)
    f:ClearAllPoints()
    if UIErrorsFrame then
      f:SetPoint("TOP", UIErrorsFrame, "BOTTOM", 0, -4 - BELOW * (size + 6))
    else
      f:SetPoint("TOP", UIParent, "TOP", 0, -160 - BELOW * (size + 6))
    end
    f:AddMessage(text, 1, 0.82, 0)
  end)
  return ok
end
