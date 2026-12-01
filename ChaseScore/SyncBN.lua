 
 
 
 
 
 
 
 
 
 
 
 
local ADDON, HPI = ...

local B = {}
HPI.SyncBN = B
B.MAX_FRIENDS, B.MAX_ACCOUNTS, B.MAX_HELLO, B.QUIET, B.LATE_HELLO, B.MAX_NAME = 500, 5, 20, 2, 60, 48

 
 
function B.Exchangeable(info, client, project)
  local F = HPI.Field
  if type(info) ~= "table" then return nil end
  if F(info, "isOnline") ~= true then return nil end
  local prog = F(info, "clientProgram")
  if type(prog) ~= "string" or prog ~= (client or "WoW") then return nil end
  if F(info, "isInCurrentRegion") == false then return nil end
  local proj = F(info, "wowProjectID")
  if type(project) == "number" and type(proj) == "number" and proj ~= project then return nil end
  local id = F(info, "gameAccountID")
  if type(id) ~= "number" or id < 0 or id ~= math.floor(id) or id > 1e12 then return nil end
  local name = F(info, "characterName")
  if type(name) ~= "string" or name == "" or #name > B.MAX_NAME or string.find(name, "[|%c]") then return nil end
  local unknown = rawget(_G, "UNKNOWNOBJECT")
  if unknown and name == unknown then return nil end
  return id, name
end

if not HPI.IsForever() then return end  

local Y = HPI.Sync
local N = { inited = false, frame = nil, dirty = true, last = -1e9, list = {}, n = 0, seen = {}, early = {},
  helloN = 0, reads = 0, unknown = 0, sendKind = nil, heardOnce = false, sentOnce = false }
HPI.SyncBNState = N

local function clock() return HPI.Clock() end
local function settings() return HPI.db and HPI.db.settings or {} end
local function inCombat()
  if HPI.Safe(InCombatLockdown) ~= false then return true end
  if HPI.Safe(UnitAffectingCombat, "player") ~= false then return true end
  return false
end
local function wire() return HPI.SyncWireState end

 
local function sendKind()
  local C = rawget(_G, "C_BattleNet")
  if type(C) == "table" and type(C.SendGameData) == "function" then return "c" end
  if type(rawget(_G, "BNSendGameData")) == "function" then return "g" end
  return nil
end

local function connected()
  local f = rawget(_G, "BNFeaturesEnabledAndConnected")
  if type(f) ~= "function" then return true end  
  return HPI.Safe(f) == true
end

 
function HPI.BNOn()
  return HPI.db ~= nil and settings().sync ~= false and settings().syncFriends ~= false and N.sendKind ~= nil
end

 
local function readList()
  N.reads = N.reads + 1
  N.dirty = false
  local list, n = {}, 0
  if not connected() then N.list, N.n = list, 0; return end
  local count = HPI.Plain(HPI.Safe(BNGetNumFriends), "number") or 0
  local C = rawget(_G, "C_BattleNet") or {}
  local numGA, getGA, getAcc = C.GetFriendNumGameAccounts, C.GetFriendGameAccountInfo, C.GetFriendAccountInfo
  local client = rawget(_G, "BNET_CLIENT_WOW") or "WoW"
  local project = rawget(_G, "WOW_PROJECT_ID")
  local function take(info)
    local id, name = B.Exchangeable(info, client, project)
    if id and not list[id] then list[id] = name; n = n + 1 end
  end
  for i = 1, math.min(count, B.MAX_FRIENDS) do
    if type(numGA) == "function" and type(getGA) == "function" then
      local k = HPI.Plain(HPI.Safe(numGA, i), "number") or 0
      for j = 1, math.min(k, B.MAX_ACCOUNTS) do take(HPI.Safe(getGA, i, j)) end
    elseif type(getAcc) == "function" then
      take(HPI.Field(HPI.Safe(getAcc, i), "gameAccountInfo"))
    end
  end
  local now = clock()
  local W = wire()
  for id in pairs(list) do
     
    if not N.seen[id] then N.seen[id] = now; N.early[id] = N.reads == 1 or (W ~= nil and W.helloAt ~= nil) end
     
    if W and W.st and W.st.closed then W.st.closed["BN:" .. id] = nil end
  end
  N.list, N.n = list, n
end

 
local function changed() N.dirty = true; N.last = clock() end

 
function HPI.BNSend(text, channel)
  local id = tonumber(string.match(tostring(channel), "^BN:(%d+)$"))
  if not id or not HPI.BNOn() then return "closed" end
  if not N.list[id] then return "closed" end  
  local ok
  local CTL = rawget(_G, "ChatThrottleLib")
  if type(CTL) == "table" and type(CTL.BNSendGameData) == "function" then
    ok = pcall(CTL.BNSendGameData, CTL, "BULK", Y.PREFIX, text, "WHISPER", id)
  elseif N.sendKind == "c" then
    ok = pcall(C_BattleNet.SendGameData, id, Y.PREFIX, text)
  elseif N.sendKind == "g" then
    ok = pcall(BNSendGameData, id, Y.PREFIX, text)
  else
    return "closed"
  end
  if ok then
    if not N.sentOnce then N.sentOnce = true; HPI.Probe("bnSend", "sent", true) end
    return "ok"
  end
  if not N.sentOnce then HPI.Probe("bnSend", "error", true) end
  return "error"
end

 
local function onAddon(prefix, text, kind, id)
  if HPI.IsSecret(prefix) or prefix ~= Y.PREFIX then return end
  if HPI.IsSecret(text) or HPI.IsSecret(id) or type(text) ~= "string" or type(id) ~= "number" then return end
  local W = wire()
  if not (W and W.st) or not HPI.BNOn() then return end
  local name = N.list[id]
  if not name then N.unknown = N.unknown + 1; changed(); return end  
  if not N.heardOnce and Y.Parse(text) then N.heardOnce = true; HPI.Probe("bnHear", true, true) end
  Y.OnMessage(W.st, text, "BN:" .. id, name)
end

 
 
 
function HPI.BNIdle()
  local W = wire()
  if not (W and W.st) or not HPI.BNOn() then return true end
  if N.dirty then return false end
  if N.helloN >= B.MAX_HELLO then return true end
  for id in pairs(N.list) do
    local e = W.st.bn["BN:" .. id]
    if not (e and e.said) then return false end
  end
  return true
end

function HPI.BNTick(helloReady, stored)
  local W = wire()
  if not (W and W.st) or not HPI.BNOn() then return end
  local now = clock()
  if N.dirty and now - N.last >= B.QUIET and not inCombat() then readList() end
  if not helloReady or N.helloN >= B.MAX_HELLO then return end
  local rows, newest
  for id in pairs(N.list) do
    if N.helloN >= B.MAX_HELLO then break end
    local ch = "BN:" .. id
    local e = W.st.bn[ch]
    if not (e and e.said) and (N.early[id] or now - (N.seen[id] or now) >= B.LATE_HELLO) then
      if not rows then rows, newest = stored() end
      if Y.HelloBN(W.st, ch, rows, newest) then N.helloN = N.helloN + 1 end
    end
  end
end

 
function HPI.BNStatus()
  local W = wire()
  local names = {}
  if W and W.st then
    for _, ch in ipairs(Y.BNHeard(W.st)) do
      local id = tonumber(string.match(ch, "^BN:(%d+)$"))
      names[#names + 1] = N.list[id] or "a friend now offline"
    end
  end
  table.sort(names)
  return { on = HPI.BNOn(), has = N.sendKind ~= nil, online = N.n, heard = names, hellos = N.helloN,
    unknown = N.unknown }
end

 
function HPI.BNInit()
  if N.inited then return end
  N.inited = true
  N.sendKind = sendKind()
  HPI.Probe("bnSend", N.sendKind and "present" or "missing")
  HPI.Probe("bnHear", false)
  if not N.sendKind then return end  
  local f = CreateFrame("Frame")
  N.frame = f
  for _, e in ipairs({ "BN_CHAT_MSG_ADDON", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_ACCOUNT_ONLINE",
    "BN_FRIEND_ACCOUNT_OFFLINE", "BN_CONNECTED", "BN_DISCONNECTED", "FRIENDLIST_UPDATE" }) do
    pcall(f.RegisterEvent, f, e)
  end
  HPI.PerfFrame(f, "SyncBN")
  f:SetScript("OnEvent", function(_, event, ...)
    if event == "BN_CHAT_MSG_ADDON" then pcall(onAddon, ...) else changed() end
  end)
  changed()
end
