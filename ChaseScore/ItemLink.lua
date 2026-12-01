 
 
 
 
 
 
 
 
 
 
 
 
local ADDON, HPI = ...

HPI.ITEM_URL_BASE = "https://www.wowhead.com/forever/item="
HPI.ITEM_CLICK_HINT = "Ctrl-click: open link   Alt-click: try on   Shift-click: link in chat"
HPI.LINK_NONE_HINT = "Tip: install Forever Codex to look items up in game."

 
function HPI.ItemIdOf(x)
  if type(x) == "number" then return x > 0 and math.floor(x) or nil end
  if type(x) ~= "string" then return nil end
  local id = tonumber(x:match("item:(%d+)"))
  return id and id > 0 and id or nil
end

function HPI.ItemURL(x)
  local id = HPI.ItemIdOf(x)
  return id and (HPI.ITEM_URL_BASE .. id) or nil
end

local function G(name) return HPI.Global and HPI.Global(name) or _G[name] end
local function loaded(addon)
  local CA = G("C_AddOns")
  local f = (type(CA) == "table" and CA.IsAddOnLoaded) or G("IsAddOnLoaded")
  if type(f) ~= "function" then return false end
  local ok, a = pcall(f, addon)
  return ok and a == true
end
 
local function nameOf(link)
  local CI = G("C_Item")
  local get = (type(CI) == "table" and CI.GetItemInfo) or G("GetItemInfo")
  local ok, name = pcall(get, HPI.ItemString and HPI.ItemString(link) or link)
  if ok and type(name) == "string" and name ~= "" then return name end
  return type(link) == "string" and link:match("|h%[(.-)%]|h") or nil
end

 
HPI.LINK_TARGETS = {
  { key = "journal", addon = "ForeverDungeonJournal", label = "Dungeon Journal", open = function(id)
      local F = G("ForeverDungeonJournal_NS")
      if type(F) == "table" and type(F.OpenItemSource) == "function" then
        local ok, r = pcall(F.OpenItemSource, id)
        if ok and r ~= false then return true end
      end
      local t = type(F) == "table" and F.ToggleJournal
      if type(t) == "function" then pcall(t); return true end
      return false
    end },
  { key = "atlasloot", addon = "AtlasLootClassic", label = "AtlasLoot", open = function()
      local A = G("AtlasLoot")
      local gui = type(A) == "table" and A.GUI
      if type(gui) == "table" and type(gui.Toggle) == "function" then return (pcall(gui.Toggle, gui)) end
      return false
    end },
  { key = "codex", addon = "ClassicCodex", label = "Forever Codex", open = function(_, name)
      local S = G("SlashCmdList")
      local f = type(S) == "table" and S.CODEX
      if type(f) == "function" and name then return (pcall(f, "item " .. name)) end
      return false
    end },
}

 
function HPI.LinkTargets()
  local out = {}
  for _, t in ipairs(HPI.LINK_TARGETS) do if loaded(t.addon) then out[#out + 1] = t end end
  return out
end

 
local box
local function build()
  local f = CreateFrame("Frame", "ChaseScoreLinkBox", UIParent)
  f:SetSize(420, 112)
  f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
  pcall(f.SetFrameStrata, f, "DIALOG")
  pcall(f.SetToplevel, f, true)
  pcall(f.EnableMouse, f, true)
  pcall(f.SetMovable, f, true)
  pcall(f.RegisterForDrag, f, "LeftButton")
  f:SetScript("OnDragStart", function(self) pcall(self.StartMoving, self) end)
  f:SetScript("OnDragStop", function(self) pcall(self.StopMovingOrSizing, self) end)
  local solid = HPI.UISolid or function(t, c) t:SetColorTexture(c[1], c[2], c[3], c[4]) return t end
  local B = HPI.BOARD or {}
  solid(f:CreateTexture(nil, "BACKGROUND"), B.PANEL or { 0.045, 0.038, 0.03, 0.97 }):SetAllPoints(f)
  local edge = solid(f:CreateTexture(nil, "BORDER"), B.EDGE or { 0.62, 0.5, 0.22, 1 })
  edge:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0); edge:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0); edge:SetHeight(2)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
  f.title:SetPoint("TOPRIGHT", f, "TOPRIGHT", -30, -8)
  f.title:SetJustifyH("LEFT")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 2)
  close:SetScript("OnClick", function() f:Hide() end)
  f.close = close
  local e = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  e:SetSize(396, 20)
  e:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -30)
  pcall(e.SetAutoFocus, e, false)
   
  e:SetScript("OnTextChanged", function(self, user)
    if user and f.want and self:GetText() ~= f.want then self:SetText(f.want); pcall(self.HighlightText, self) end
  end)
  e:SetScript("OnEscapePressed", function() f:Hide() end)
  e:SetScript("OnEditFocusGained", function(self) pcall(self.HighlightText, self) end)
  f.url = e
  f.copy = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.copy:SetPoint("TOPLEFT", e, "BOTTOMLEFT", -4, -4)
  f.copy:SetJustifyH("LEFT")
  f.copy:SetText("Ctrl+C to copy, then paste it in your browser.")
  f.targets = {}
  local chip = HPI.UIChip
  for i = 1, #HPI.LINK_TARGETS do
    local b = chip and chip(f, "", 128, 20, nil) or CreateFrame("Button", nil, f)
    if not b.label then
      b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
    end
    b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10 + (i - 1) * 134, 10)
    b:SetScript("OnClick", function(self)
      if self.target and f.id then self.target.open(f.id, f.name) end
    end)
    b:Hide()
    f.targets[i] = b
  end
  f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 14)
  f.hint:SetJustifyH("LEFT")
  f.hint:SetTextColor(1, 0.82, 0)
  f.hint:SetText(HPI.LINK_NONE_HINT)
  f.hint:Hide()
  local special = G("UISpecialFrames")
  if type(special) == "table" then table.insert(special, "ChaseScoreLinkBox") end
  f:Hide()
  return f
end

 
function HPI.OpenItemLink(link)
  local id = HPI.ItemIdOf(link)
  if not id then return nil end
  box = box or build()
  local name = nameOf(type(link) == "string" and link or ("item:" .. id))
  box.id, box.name, box.want = id, name, HPI.ItemURL(id)
  box.title:SetText((type(link) == "string" and link:find("|Hitem:", 1, true) and link) or name or ("Item " .. id))
  box.url:SetText(box.want)
  local list = HPI.LinkTargets()
  for i, b in ipairs(box.targets) do
    local t = list[i]
    b.target = t
    if t then b.label:SetText(t.label); b:Show() else b:Hide() end
  end
  if list[1] then box.hint:Hide() else box.hint:Show() end
  box:Show()
  pcall(box.url.SetFocus, box.url)
  pcall(box.url.HighlightText, box.url)
  return box
end

 
local function down(name)
  local f = G(name)
  if type(f) ~= "function" then return false end
  local ok, v = pcall(f)
  return ok and v == true
end

 
function HPI.ItemClick(link, button)
  if not HPI.ItemIdOf(link) then return nil end
  local ctrl, alt, shift = down("IsControlKeyDown"), down("IsAltKeyDown"), down("IsShiftKeyDown")
  local full = (HPI.ChatLinkFor and HPI.ChatLinkFor(link)) or link
  if alt then
    local d = G("DressUpItemLink")
    if type(d) == "function" then pcall(d, full) end
    return "dress"
  end
  if shift then
    local ins = G("ChatEdit_InsertLink")
    local ok, r = false, nil
    HPI.itemLinkFromUs = true  
    if type(ins) == "function" then ok, r = pcall(ins, full) end
    HPI.itemLinkFromUs = nil
    if not (ok and r) then
      local h = G("HandleModifiedItemClick")
      if type(h) == "function" then pcall(h, full) end
    end
    return "chat"
  end
  if ctrl then HPI.OpenItemLink(full); return "link" end
  return nil
end
