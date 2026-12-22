local ADDON, HPI = ...
if not HPI.IsForever() then return end
local BW = { PREFIX = "CSBoard", GIVE_UP = 7200, MAX_ROWS = 3000, MAX_MSGS = 800, LINE_MAX = 200 }
local CLASSES = { WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true, SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true }
local S = { inbox = {} }
HPI.BoardWireState = S
local function num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function now() return (HPI.Now and HPI.Now()) or (time and time()) or 0 end
local function takeOn() return not (HPI.db and type(HPI.db.settings) == "table" and HPI.db.settings.boardTake == false) end
if HPI.DEFAULTS and HPI.DEFAULTS.settings and HPI.DEFAULTS.settings.boardTake == nil then HPI.DEFAULTS.settings.boardTake = true end
if HPI.SETTING_SPEC then HPI.SETTING_SPEC.boardTake = HPI.SETTING_SPEC.boardTake or { kind = "bool" } end
if type(HPI.SETTING_ORDER) == "table" then HPI.SETTING_ORDER[#HPI.SETTING_ORDER + 1] = "boardTake" end
for _, g in ipairs(type(HPI.SETTINGS_GROUPS) == "table" and HPI.SETTINGS_GROUPS or {}) do
  if g.id == "sync" and type(g.items) == "table" then g.items[#g.items + 1] = { key = "boardTake" } end
end
local base = HPI.SettingHelp
if type(base) == "function" then
  HPI.SettingHelp = function(id)
    if id ~= "boardTake" then return base(id) end
    local out = base(id); out = type(out) == "table" and out or { kind = "bool" }
    out.label, out.what = "Take guild members' boards", "Keeps the latest finished scores a guild member's ChaseScore sent."
    out.on, out.off = "Their players show on your board with no scoring done by your game.", "Your board lists only the players you have read yourself."
    return out
  end
end

local function validLine(l)
  if type(l) ~= "string" or #l > BW.LINE_MAX then return nil end
  local key, name, sur, class, spec, sc, il, lv, guild, t =
    l:match("^([^%^]+)%^([^%^]*)%^([^%^]*)%^([^%^]+)%^([^%^]+)%^(%d+)%^([%d%.]*)%^(%d*)%^([^%^]*)%^(%d*)$")
  if not key or not CLASSES[class] or #spec > 24 or #key > 64 then return nil end
  return key, name, sur, class, spec, sc, il, lv, guild, t
end
local function finish(sender, b)
  local rows, guilds, gi = {}, {}, {}
  for i = 1, b.n do
    for l in (b.parts[i] .. "~"):gmatch("([^~]*)~") do
      local key, name, sur, class, spec, sc, il, lv, guild, t = validLine(l)
      if key and #rows < BW.MAX_ROWS then
        local g = ""
        if guild ~= "" then
          if not gi[guild] then guilds[#guilds + 1] = guild; gi[guild] = #guilds end
          g = tostring(gi[guild])
        end
        rows[#rows + 1] = table.concat({ key, "", name, sur, class, spec, sc, il, lv, g, t, "1" }, "\t")
      end
    end
  end
  if #rows == 0 then return end
  local old = HPI.db.wireBoard
  if type(old) == "table" and num(old.made) and old.made > b.made then return end
  HPI.db.wireBoard = { v = 1, made = b.made, from = sender, guilds = guilds, wvs = { b.wv ~= "" and b.wv or nil }, rows = rows }
end
function HPI.BoardWireReceive(prefix, text, channel, sender)
  if prefix ~= BW.PREFIX or channel ~= "GUILD" or not HPI.db or not takeOn() then return end
  if type(text) ~= "string" or type(sender) ~= "string" or sender == "" then return end
  local me = HPI.Plain and HPI.Plain(HPI.Safe(UnitName, "player"), "string") or nil
  if me and (sender == me or sender:match("^([^%-]+)") == me) then return end
  local t = now()
  for s, b in pairs(S.inbox) do if t - b.at > BW.GIVE_UP then S.inbox[s] = nil end end
  local kind, id, a, rest = text:match("^([HD])%^(%d+)%^(%d+)%^(.*)$")
  if not kind then return end
  if kind == "H" then
    local made, wv = rest:match("^(%d+)%^(.*)$")
    local n = tonumber(a)
    if not made or not n or n < 1 or n > BW.MAX_MSGS then return end
    S.inbox[sender] = { id = id, n = n, made = tonumber(made), wv = wv:sub(1, 32), parts = {}, got = 0, at = t }
  else
    local b = S.inbox[sender]
    local i = tonumber(a)
    if not b or b.id ~= id or not i or i < 1 or i > b.n or b.parts[i] then return end
    b.parts[i] = rest
    b.got = b.got + 1
    if b.got == b.n then S.inbox[sender] = nil; pcall(finish, sender, b) end
  end
end


if type(CreateFrame) == "function" then
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "CHAT_MSG_ADDON"); pcall(f.RegisterEvent, f, "PLAYER_LOGIN")
  f:SetScript("OnEvent", function(_, event, ...)
    if event == "CHAT_MSG_ADDON" then if not HPI.OFF then pcall(HPI.BoardWireReceive, ...) end
    elseif event == "PLAYER_LOGIN" then
      local reg = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or rawget(_G, "RegisterAddonMessagePrefix")
      if type(reg) == "function" then pcall(reg, BW.PREFIX) end
    end
  end)
end
