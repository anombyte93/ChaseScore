 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
local ADDON, HPI = ...

local GLOW = { 1, 0.82, 0, 0.13 }
local DIM = 0.86  

local function call(v, frame)
  if type(v) == "function" then
    local ok, r = pcall(v, frame)
    return ok and r or nil
  end
  return v
end
local function tip() return GameTooltip end

local function showTip(frame)
  local h = rawget(frame, "hpiHover")
  local t = tip()
  if not (h and t) then return false end
  local title = call(h.title, frame)
  if type(title) ~= "string" or title == "" then return false end
  local lines = call(h.lines, frame)
  pcall(function()
    t:SetOwner(frame, h.anchor or "ANCHOR_RIGHT")
    t:ClearLines()
    t:AddLine(title, 1, 0.82, 0)
    for _, l in ipairs(type(lines) == "table" and lines or {}) do
      if type(l) == "table" then t:AddLine(tostring(l[1] or l.text or ""), l[2] or 0.9, l[3] or 0.9, l[4] or 0.9, true)
      elseif l ~= nil and l ~= "" then t:AddLine(tostring(l), 0.86, 0.86, 0.86, true) end
    end
    local hint = call(h.hint, frame)
    if type(hint) == "string" and hint ~= "" then t:AddLine(hint, 0.55, 0.55, 0.58) end
    t:Show()
  end)
  return true
end

local function brighten(frame, on)
  local h = rawget(frame, "hpiHover")
  for _, fs in ipairs(h and h.brighten or {}) do pcall(fs.SetAlpha, fs, on and 1 or DIM) end
end

function HPI.Hoverable(frame, title, lines, onClick, opts)
  if type(frame) ~= "table" then return frame end
  opts = type(opts) == "table" and opts or {}
  local first = rawget(frame, "hpiHover") == nil
  local h = rawget(frame, "hpiHover") or {}
  h.title, h.lines, h.anchor = title, lines, opts.anchor or h.anchor
  if opts.hint ~= nil then h.hint = opts.hint or nil elseif first then h.hint = nil end
  if opts.shift then h.shift = opts.shift end
  local b = opts.brighten
  if b then h.brighten = (type(b) == "table" and b[1] ~= nil and not b.SetText) and b or { b } end
  for _, fs in ipairs(h.brighten or {}) do pcall(fs.SetAlpha, fs, DIM) end
  frame.hpiHover = h
  if opts.glow ~= false and not rawget(frame, "hoverGlow") and frame.CreateTexture then
    local g = frame:CreateTexture(nil, "BACKGROUND", nil, 7)
    pcall(g.SetColorTexture, g, GLOW[1], GLOW[2], GLOW[3], GLOW[4])
    pcall(g.SetAllPoints, g, frame)
    g:Hide()
    frame.hoverGlow = g
  end
  if frame.EnableMouse then pcall(frame.EnableMouse, frame, true) end
  if first then
    local oldEnter = frame.GetScript and frame:GetScript("OnEnter") or nil
    local oldLeave = frame.GetScript and frame:GetScript("OnLeave") or nil
    h.oldEnter, h.oldLeave = oldEnter, oldLeave
    frame:SetScript("OnEnter", function(self, ...)
      local hh = rawget(self, "hpiHover")
      hh.over = true
      if rawget(self, "hoverGlow") then self.hoverGlow:Show() end
      brighten(self, true)
      if not showTip(self) and hh.oldEnter then pcall(hh.oldEnter, self, ...) end
    end)
    frame:SetScript("OnLeave", function(self, ...)
      local hh = rawget(self, "hpiHover")
      hh.over = false
      if rawget(self, "hoverGlow") then self.hoverGlow:Hide() end
      brighten(self, false)
      if hh.oldLeave then pcall(hh.oldLeave, self, ...) end
      local t = tip()
      if t then pcall(t.Hide, t) end
    end)
  end
  if onClick then h.click = onClick
  elseif not h.wrapped and frame.GetScript then h.click = frame:GetScript("OnClick") end
  if (onClick or h.shift) and not h.wrapped then
    h.wrapped = true
    frame:SetScript("OnClick", function(self, button, ...)
      local hh = rawget(self, "hpiHover")
      if hh.shift and HPI.Safe and HPI.Safe(IsShiftKeyDown) == true then pcall(hh.shift, self); return end
      if hh.click then hh.click(self, button, ...) end
    end)
  end
  return frame
end

function HPI.HoverSet(frame, title, lines)
  local h = type(frame) == "table" and rawget(frame, "hpiHover")
  if not h then return false end
  h.title, h.lines = title, lines
  if h.over then showTip(frame) end
  return true
end

function HPI.HoverShown(frame)
  local h = type(frame) == "table" and rawget(frame, "hpiHover")
  return h ~= nil and h.over == true
end
