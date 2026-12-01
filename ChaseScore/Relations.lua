 
 
local ADDON, HPI = ...

HPI.bnetGUIDs = {}

 
 
 
 
HPI.BNET_QUIET = 2
local bnetDirty, bnetPending, bnetLast = false, false, 0

local function inCombat() return HPI.Safe(InCombatLockdown) ~= false end  

 
function HPI.RebuildBNet()
  local set = HPI.bnetGUIDs
  if type(set) ~= "table" then set = {}; HPI.bnetGUIDs = set end
  for g in pairs(set) do set[g] = nil end
  local n = HPI.Safe(BNGetNumFriends)
  local get = C_BattleNet and C_BattleNet.GetFriendAccountInfo
  if type(n) == "number" and get then
    for i = 1, math.min(n, 500) do
      local info = HPI.Safe(get, i)
      local g = HPI.Field(HPI.Field(info, "gameAccountInfo"), "playerGuid")
      if type(g) == "string" and g ~= "" then set[g] = true end
    end
  end
  bnetDirty = false
end

local function bnetQuiet()
  bnetPending = false
  if not bnetDirty then return end
  local quiet = HPI.Clock() - bnetLast
  if quiet > 0 and quiet < HPI.BNET_QUIET and C_Timer and C_Timer.After then  
    if pcall(HPI.PerfAfter, "Relations", HPI.BNET_QUIET - quiet, bnetQuiet) then bnetPending = true; return end
  end
  if not inCombat() then HPI.RebuildBNet() end
end

 
function HPI.BNetChanged()
  bnetDirty = true
  bnetLast = HPI.Clock()
  if bnetPending then return end
  if C_Timer and C_Timer.After and pcall(HPI.PerfAfter, "Relations", HPI.BNET_QUIET, bnetQuiet) then
    bnetPending = true
    return
  end
  if not inCombat() then HPI.RebuildBNet() end  
end

 
function HPI.BNetRebuildIfDirty()
  if bnetDirty and not inCombat() then HPI.RebuildBNet() end
end

local function plainBool(v)
  if v == nil or HPI.IsSecret(v) then return nil end
  return v and true or false
end

function HPI.IsRecentAlly(guid)
  if not guid or not HPI.FlagLive("recentAllies") then return nil end
  local fn = C_RecentAllies and C_RecentAllies.IsRecentAllyByGUID
  local ok, v = pcall(fn, guid)
  if not ok then
    HPI.FlagDisable("recentAllies", "IsRecentAllyByGUID errored")
    return nil
  end
  if HPI.IsSecret(v) then return nil end
  if v == true then HPI.Probe("recentAlliesBeforeTab", true) end
  return v == true
end

 
function HPI.LiveRelations(unit, guid)
  local rel = {}
  if unit then rel.guild = plainBool(HPI.Safe(UnitIsInMyGuild, unit)) end
  if guid then
    local isFriend = C_FriendList and C_FriendList.IsFriend
    rel.friend = plainBool(HPI.Safe(isFriend, guid))
    if not bnetDirty then rel.bnet = HPI.bnetGUIDs[guid] == true end  
    rel.ally = HPI.IsRecentAlly(guid)
  end
  local grouped = false
  if unit then
    grouped = HPI.Safe(UnitInParty, unit) == true or (HPI.Safe(UnitInRaid, unit) ~= nil)
  end
  return rel, grouped
end

 
function HPI.ReadRelations(unit, guid)
  local rel = {}
  if unit then rel.guild = plainBool(HPI.Safe(UnitIsInMyGuild, unit)) end
  if guid then
    local isFriend = C_FriendList and C_FriendList.IsFriend
    rel.friend = plainBool(HPI.Safe(isFriend, guid))
    HPI.BNetRebuildIfDirty()  
    if HPI.bnetGUIDs[guid] then rel.bnet = true end
  end
  local grouped = unit and (HPI.Safe(UnitInParty, unit) == true or HPI.Safe(UnitInRaid, unit) ~= nil) or false
  return rel, grouped
end

 
function HPI.UpdateRelations(p, unit, guid)
  if not p then return end
  local rel, grouped = HPI.LiveRelations(unit, guid)
  p.rel = p.rel or {}
  for k, v in pairs(rel) do if v ~= nil then p.rel[k] = v or nil end end
  if grouped then p.rel.grouped = HPI.Now() end
  if unit then
    local g, rank = HPI.Safe(GetGuildInfo, unit)
    if type(g) == "string" and g ~= "" then p.guild, p.guildRank = g, HPI.Plain(rank, "string") end
  end
end
