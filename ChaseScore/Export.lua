












local ADDON, HPI = ...

HPI.EXPORT_WSE_VERSION = "v3.2.22"


local SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local SKIP_LOC = { INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_BODY = true, INVTYPE_TABARD = true,
  INVTYPE_AMMO = true, INVTYPE_NON_EQUIP = true, INVTYPE_NON_EQUIP_IGNORE = true, INVTYPE_PROFESSION_TOOL = true,
  INVTYPE_PROFESSION_GEAR = true }
local RACES = { Scourge = "Undead", Undead = "Undead", NightElf = "Night Elf", BloodElf = "Blood Elf", Human = "Human",
  Orc = "Orc", Dwarf = "Dwarf", Tauren = "Tauren", Gnome = "Gnome", Troll = "Troll" }
local PROFS = { Alchemy = true, Blacksmithing = true, Enchanting = true, Engineering = true, Herbalism = true,
  Inscription = true, Leatherworking = true, Mining = true, Skinning = true, Tailoring = true }


local function isSuffix(n)
  for _, r in ipairs(HPI.EXPORT_SUFFIX or {}) do
    if n >= r[1] and n <= r[2] then return true end
  end
  return false
end


function HPI.ExportParseLink(link)
  if type(link) ~= "string" or HPI.IsSecret(link) then return nil end
  local body = link:match("item:([%-%d:]+)")
  if not body then return nil end
  local f, i = {}, 0
  for x in (body .. ":"):gmatch("([^:]*):") do i = i + 1; f[i] = x end
  local id = tonumber(f[1])
  if not id or id <= 0 then return nil end
  local ench = tonumber(f[2] or "") or 0
  if ench < 0 then ench = 0 end
  local suffix = 0
  local n = tonumber(f[13] or "") or 0
  for k = 14, 13 + n do
    local b = tonumber(f[k] or "")
    if b and isSuffix(b) then suffix = b; break end
  end
  if suffix == 0 then
    local old = tonumber(f[7] or "") or 0
    if old ~= 0 and isSuffix(math.abs(old)) then suffix = math.abs(old) end
  end
  return { id = id, enchant = ench, randomSuffix = suffix }
end

local function pack(p) return p.id .. ":" .. p.enchant .. ":" .. p.randomSuffix end
local function unpackItem(s)
  local a, b, c = tostring(s):match("^(%d+):(%d+):(%d+)$")
  if not a then return nil end
  return { id = tonumber(a), enchant = tonumber(b), randomSuffix = tonumber(c) }
end


local treeIndex = {}
local function indexOf(class)
  if treeIndex[class] then return treeIndex[class] end
  local trees = HPI.EXPORT_TREES and HPI.EXPORT_TREES[class]
  if type(trees) ~= "table" then return nil end
  local byDef, bySpell = {}, {}
  for t, list in ipairs(trees) do
    for j = 1, #list, 2 do
      local slot = { t, (j + 1) / 2 }
      if list[j] ~= 0 then byDef[list[j]] = slot end
      if list[j + 1] ~= 0 then bySpell[list[j + 1]] = slot end
    end
  end
  treeIndex[class] = { trees = trees, byDef = byDef, bySpell = bySpell }
  return treeIndex[class]
end
function HPI.ExportTalentString(class, ranksByDef, ranksBySpell)
  local ix = indexOf(class)
  if not ix then return nil end
  local pts = {}
  for t, list in ipairs(ix.trees) do
    pts[t] = {}
    for j = 1, #list / 2 do pts[t][j] = 0 end
  end
  local function put(map, by)
    for k, r in pairs(by or {}) do
      local s = map[k]
      if s and type(r) == "number" and r > 0 then pts[s[1]][s[2]] = math.min(9, math.floor(r)) end
    end
  end
  put(ix.bySpell, ranksBySpell)
  put(ix.byDef, ranksByDef)
  local out = {}
  for t = 1, #pts do out[t] = (table.concat(pts[t]):gsub("0+$", "")) end
  return (table.concat(out, "-"):gsub("%-+$", ""))
end

function HPI.ExportRaceName()
  local name, tok = HPI.Safe(UnitRace, "player")
  tok = HPI.Plain(tok, "string")
  if tok and RACES[tok] then return RACES[tok] end
  return HPI.Plain(name, "string")
end


local function q(s)
  return '"' .. tostring(s):gsub('[%c"\\]', function(c)
    if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" elseif c == "\n" then return "\\n" end
    return string.format("\\u%04x", c:byte())
  end) .. '"'
end
local function itemJson(p, where)
  if not p then return "null" end
  local t = { '"id":' .. p.id }
  if p.enchant > 0 then t[#t + 1] = '"enchant":' .. p.enchant end
  if p.randomSuffix > 0 then t[#t + 1] = '"randomSuffix":' .. p.randomSuffix end
  if where then t[#t + 1] = '"where":' .. q(where) end
  return "{" .. table.concat(t, ",") .. "}"
end


local state = { v = 1 }
function HPI.ExportState() return state end

local function wearable(link)
  local CI = HPI.Global("C_Item")
  local get = (type(CI) == "table" and CI.GetItemInfoInstant) or HPI.Global("GetItemInfoInstant")
  local _, _, _, loc, _, classID = HPI.Safe(get, link)
  if type(loc) ~= "string" or loc == "" or SKIP_LOC[loc] then return false end
  if type(classID) == "number" and classID ~= 2 and classID ~= 4 then return false end
  return true
end
local function take(list, link)
  link = HPI.Plain(link, "string")
  if not link or not wearable(link) then return end
  local p = HPI.ExportParseLink(link)
  if p then list[#list + 1] = pack(p) end
end

local function inCombat()
  return HPI.Safe(HPI.Global("InCombatLockdown")) == true or HPI.Safe(HPI.Global("UnitAffectingCombat"), "player") == true
end

local function readGear()
  local items = {}
  local get = HPI.Global("GetInventoryItemLink")
  for i, slot in ipairs(SLOTS) do
    local link = HPI.Plain(HPI.Safe(get, "player", slot), "string")
    local p = link and HPI.ExportParseLink(link)
    items[i] = p and pack(p) or false
  end
  state.gear = { t = HPI.Now(), items = items }
end

local function container()
  local C = HPI.Global("C_Container")
  local num = (type(C) == "table" and C.GetContainerNumSlots) or HPI.Global("GetContainerNumSlots")
  local link = (type(C) == "table" and C.GetContainerItemLink) or HPI.Global("GetContainerItemLink")
  return num, link
end
local function readBagList(ids)
  local num, link = container()
  local items = {}
  for _, b in ipairs(ids) do
    local n = HPI.Plain(HPI.Safe(num, b), "number") or 0
    for s = 1, math.min(n, 200) do take(items, HPI.Safe(link, b, s)) end
  end
  return items
end
local function bagIdx(k) local E = HPI.Global("Enum.BagIndex"); return type(E) == "table" and HPI.Field(E, k) or nil end
local function bankIds()
  local ids, seen = {}, {}
  local function add(b) if type(b) == "number" and not seen[b] then seen[b] = true; ids[#ids + 1] = b end end
  add(bagIdx("Bank") or -1)
  local nb, nbank = tonumber(HPI.Global("NUM_BAG_SLOTS")) or 4, tonumber(HPI.Global("NUM_BANKBAGSLOTS")) or 7
  for i = 1, nbank do add(bagIdx("BankBag_" .. i) or (nb + i)) end
  add(bagIdx("Reagentbank"))
  return ids, seen
end
local function bagIds()
  local ids = {}
  local _, bank = bankIds()
  local nb = tonumber(HPI.Global("NUM_BAG_SLOTS")) or 4
  for b = 0, nb do ids[#ids + 1] = b end
  local rb = bagIdx("ReagentBag")
  if type(rb) == "number" and rb > nb and not bank[rb] then ids[#ids + 1] = rb end
  return ids
end
local function readBags() state.bags = { t = HPI.Now(), items = readBagList(bagIds()) } end
local function readBank() state.bank = { t = HPI.Now(), items = readBagList((bankIds())) } end
local function readMail()
  local n = HPI.Plain(HPI.Safe(HPI.Global("GetInboxNumItems")), "number") or 0
  local get = HPI.Global("GetInboxItemLink")
  local per = tonumber(HPI.Global("ATTACHMENTS_MAX_RECEIVE")) or 12
  local items = {}
  for i = 1, math.min(n, 100) do
    for a = 1, per do take(items, HPI.Safe(get, i, a)) end
  end
  state.mail = { t = HPI.Now(), items = items }
end

local function readTalents()
  local CC, CT = HPI.Global("C_ClassTalents"), HPI.Global("C_Traits")
  if type(CC) ~= "table" or type(CT) ~= "table" then return end
  local cfg = HPI.Plain(HPI.Safe(CC.GetActiveConfigID), "number")
  if not cfg then return end
  local treeIDs = HPI.Field(HPI.Safe(CT.GetConfigInfo, cfg), "treeIDs")
  if type(treeIDs) ~= "table" then return end
  local byDef, bySpell, any = {}, {}, false
  for _, tree in ipairs(treeIDs) do
    local nodes = HPI.Plain(tree, "number") and HPI.Safe(CT.GetTreeNodes, tree)
    if type(nodes) ~= "table" then return end
    for _, node in ipairs(nodes) do
      local info = HPI.Plain(node, "number") and HPI.Safe(CT.GetNodeInfo, cfg, node)
      local r = HPI.Plain(HPI.Field(info, "ranksPurchased"), "number") or 0
      if r == 0 then r = HPI.Plain(HPI.Field(info, "activeRank"), "number") or 0 end
      if r > 0 then
        local entry = HPI.Field(HPI.Field(info, "activeEntry"), "entryID")
        if type(entry) ~= "number" then
          local list = HPI.Field(info, "entryIDs")
          entry = type(list) == "table" and HPI.Plain(list[1], "number") or nil
        end
        local def = entry and HPI.Plain(HPI.Field(HPI.Safe(CT.GetEntryInfo, cfg, entry), "definitionID"), "number")
        if def then
          byDef[def] = r; any = true
          local sp = HPI.Plain(HPI.Field(HPI.Safe(CT.GetDefinitionInfo, def), "spellID"), "number")
          if sp and sp > 0 then bySpell[sp] = r end
        end
      end
    end
  end
  local _, class = HPI.Safe(UnitClass, "player")
  local s = HPI.ExportTalentString(HPI.Plain(class, "string") or "", byDef, bySpell)
  if s and (any or s == "") then state.talents = { t = HPI.Now(), s = s } end
end

local function readProfs()
  local out = {}
  local n = HPI.Plain(HPI.Safe(HPI.Global("GetNumSkillLines")), "number") or 0
  local get = HPI.Global("GetSkillLineInfo")
  for i = 1, math.min(n, 100) do
    local name, header, _, rank = HPI.Safe(get, i)
    if type(name) == "string" and not header and PROFS[name] and type(rank) == "number" then
      out[#out + 1] = { name = name, level = rank }
    end
  end
  state.profs = { t = HPI.Now(), list = out }
end


local function seenJson()
  local t = {}
  for _, k in ipairs({ "gear", "bags", "bank", "mail", "talents" }) do
    if type(state[k]) == "table" and state[k].t then t[#t + 1] = q(k) .. ":" .. state[k].t end
  end
  return "{" .. table.concat(t, ",") .. "}"
end
local function owned(withWhere)
  local t = {}
  for _, part in ipairs({ { "bags", "bag" }, { "bank", "bank" }, { "mail", "mail" } }) do
    local s = state[part[1]]
    for _, it in ipairs(type(s) == "table" and s.items or {}) do
      local p = unpackItem(it)
      if p then t[#t + 1] = itemJson(p, withWhere and part[2] or nil) end
    end
  end
  return "[" .. table.concat(t, ",") .. "]"
end

function HPI.ExportJson()
  local _, class = HPI.Safe(UnitClass, "player")
  class = HPI.Plain(class, "string") or ""
  local f = { '"version":' .. q(HPI.EXPORT_WSE_VERSION), '"flavor":"forever"' }
  local name = HPI.Plain(HPI.Safe(UnitName, "player"), "string")
  if name then f[#f + 1] = '"name":' .. q(name) end
  local realm = HPI.Plain(HPI.Safe(HPI.Global("GetRealmName")), "string")
  if realm then f[#f + 1] = '"realm":' .. q(realm) end
  f[#f + 1] = '"class":' .. q(class:sub(1, 1) .. class:sub(2):lower())
  local race = HPI.ExportRaceName()
  if race then f[#f + 1] = '"race":' .. q(race) end
  local level = HPI.Plain(HPI.Safe(UnitLevel, "player"), "number")
  if level then f[#f + 1] = '"level":' .. level end
  f[#f + 1] = '"talents":' .. q(state.talents and state.talents.s or "")
  if state.profs then
    local p = {}
    for _, x in ipairs(state.profs.list) do p[#p + 1] = '{"name":' .. q(x.name) .. ',"level":' .. x.level .. "}" end
    f[#f + 1] = '"professions":[' .. table.concat(p, ",") .. "]"
  end
  if state.gear then
    local g = {}
    for i = 1, #SLOTS do g[i] = itemJson(state.gear.items[i] and unpackItem(state.gear.items[i]) or nil) end
    f[#f + 1] = '"gear":{"items":[' .. table.concat(g, ",") .. "]}"
  end
  f[#f + 1] = '"chasescore":{"v":1,"addon":' .. q(HPI.VERSION or "") .. ',"exported":' .. HPI.Now() ..
    ',"seen":' .. seenJson() .. ',"owned":' .. owned(true) .. "}"
  return "{" .. table.concat(f, ",") .. "}"
end
function HPI.ExportBagsJson() return '{"items":' .. owned(false) .. "}" end

local function charDB()
  local c = rawget(_G, "ChaseScoreCharDB")
  if type(c) ~= "table" then c = {}; ChaseScoreCharDB = c end
  return c
end


local function wornIn(json)
  local list = type(json) == "string" and json:match('"gear":{"items":(%b[])')
  return list ~= nil and list:find('"id":', 1, true) ~= nil
end
function HPI.ExportWrite()
  local c = charDB()
  local json = HPI.ExportJson()
  if not wornIn(json) and type(c.gearExport) == "table" and wornIn(c.gearExport.json) then return c.gearExport end
  c.gearExport = { v = 1, t = HPI.Now(), json = json, bags = HPI.ExportBagsJson() }
  return c.gearExport
end


local READ = { gear = readGear, bags = readBags, bank = readBank, mail = readMail, talents = readTalents, profs = readProfs }
local ORDER = { "gear", "bags", "bank", "mail", "talents", "profs" }
local dirty, queued, bankOpen, mailOpen = {}, false, false, false
local function flush()
  queued = false
  if inCombat() then return end
  for _, k in ipairs(ORDER) do
    if dirty[k] then
      dirty[k] = nil
      local ok, err = pcall(READ[k])
      if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "export " .. k, err) end
    end
  end
end
local function mark(...)
  for i = 1, select("#", ...) do dirty[select(i, ...)] = true end
  if queued then return end
  queued = true
  local T = HPI.Global("C_Timer")
  if type(T) == "table" and type(T.After) == "function" then T.After(1, flush) else flush() end
end



local function hasItem(part)
  for _, x in pairs(type(part) == "table" and part.items or {}) do if x then return true end end
  return false
end
local function lastRead(k)
  local was = state[k]
  local ok = pcall(READ[k])
  if (not ok or not hasItem(state[k])) and hasItem(was) then state[k] = was end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED",
  "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "MAIL_SHOW", "MAIL_INBOX_UPDATE", "MAIL_CLOSED", "TRAIT_CONFIG_UPDATED",
  "CHARACTER_POINTS_CHANGED", "SKILL_LINES_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_ENTERING_WORLD" then mark("gear", "bags", "talents", "profs")
  elseif e == "PLAYER_EQUIPMENT_CHANGED" then mark("gear", "bags")
  elseif e == "BAG_UPDATE_DELAYED" then if bankOpen then mark("bags", "bank") else mark("bags") end
  elseif e == "BANKFRAME_OPENED" then bankOpen = true; mark("bank", "bags")
  elseif e == "BANKFRAME_CLOSED" then bankOpen = false
  elseif e == "PLAYERBANKSLOTS_CHANGED" then if bankOpen then mark("bank") end
  elseif e == "MAIL_SHOW" then mailOpen = true
  elseif e == "MAIL_INBOX_UPDATE" then if mailOpen then mark("mail") end
  elseif e == "MAIL_CLOSED" then mailOpen = false
  elseif e == "TRAIT_CONFIG_UPDATED" or e == "CHARACTER_POINTS_CHANGED" then mark("talents")
  elseif e == "SKILL_LINES_CHANGED" then mark("profs")
  elseif e == "PLAYER_REGEN_ENABLED" then if next(dirty) then mark() end
  elseif e == "PLAYER_LOGOUT" then
    if not inCombat() then lastRead("gear"); lastRead("bags"); if bankOpen then lastRead("bank") end end
    local ok, err = pcall(HPI.ExportWrite)
    if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "export write", err) end
  end
end)


local win
local function build()
  local f = CreateFrame("Frame", "ChaseScoreExport", UIParent, "BackdropTemplate")
  f:SetSize(560, 420); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
  f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(f); bg:SetColorTexture(0.05, 0.05, 0.06, 0.96)
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -14); title:SetText("ChaseScore: export your gear")
  f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.note:SetPoint("TOPLEFT", 16, -40); f.note:SetWidth(528); f.note:SetJustifyH("LEFT")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -4, -4)
  local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 16, -84); scroll:SetSize(504, 280)
  local b = CreateFrame("EditBox", nil, scroll)
  b:SetMultiLine(true); b:SetFontObject("ChatFontNormal"); b:SetSize(504, 280); b:SetAutoFocus(false)
  b:SetScript("OnEscapePressed", function(self) self:ClearFocus(); f:Hide() end)
  b:SetScript("OnTextChanged", function(self) if self:GetText() ~= self.readText then self:SetText(self.readText or "") end end)
  b:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  b:SetScript("OnMouseUp", function(self) self:HighlightText() end)
  scroll:SetScrollChild(b)
  f.box = b
  local function button(text, x, fn)
    local btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btn:SetSize(160, 24); btn:SetPoint("BOTTOMLEFT", x, 14); btn:SetText(text); btn:SetScript("OnClick", fn)
    return btn
  end
  button("Character (wowsims)", 16, function() HPI.ExportShow("char") end)
  button("Bag items only", 184, function() HPI.ExportShow("bags") end)
  return f
end
function HPI.ExportShow(which)
  if inCombat() then print("|cffffd100ChaseScore|r: export opens after combat."); return end
  dirty.gear, dirty.bags, dirty.profs = true, true, true
  if bankOpen then dirty.bank = true end
  if mailOpen then dirty.mail = true end
  flush()
  win = win or build()
  local text = which == "bags" and HPI.ExportBagsJson() or HPI.ExportJson()
  win.box.readText = text; win.box:SetText(text)
  local seen = {}
  for _, k in ipairs({ "bank", "mail" }) do
    local s = state[k]
    seen[#seen + 1] = k .. ": " .. (s and s.t and date and date("%d %b %H:%M", s.t) or "not seen yet, open it once")
  end
  win.note:SetText((which == "bags" and "Paste into wowsims: Bulk tab, Import bag items." or
    "Paste into wowsims: Import, Addon.") .. " Ctrl+C to copy.\n" .. table.concat(seen, "   "))
  win:Show(); win.box:SetFocus(); win.box:HighlightText()
end
if HPI.SlashAdd then
  HPI.SlashAdd("export", function(rest) HPI.ExportShow(rest == "bags" and "bags" or "char") end,
    "/cs export - your gear, bags, bank, talents for wowsims and the guide site (copy box)")
end
