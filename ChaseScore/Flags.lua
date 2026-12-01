 
 
 
local ADDON, HPI = ...

HPI.FLAG_APIS = {
  talents = { "C_Traits.GetConfigInfo", "C_Traits.GetTreeNodes", "C_Traits.GetNodeInfo", "C_Traits.HasValidInspectData" },
  honor = { "GetInspectHonorData" },
  recentAllies = { "C_RecentAllies.IsRecentAllyByGUID" },
  achievements = { "SetAchievementComparisonUnit", "GetAchievementComparisonInfo" },
}
HPI.sessionOff = {}  
local SELF_DISABLE_AFTER = 5

function HPI.FlagMissing(name)
  for _, path in ipairs(HPI.FLAG_APIS[name] or {}) do
    if type(HPI.Global(path)) ~= "function" then return path end
  end
  return nil
end

function HPI.FlagSetting(name)
  local s = HPI.db and HPI.db.flags and HPI.db.flags[name]
  if s ~= "on" and s ~= "off" and s ~= "auto" then s = (HPI.DEFAULTS.flags[name] or "off") end
  return s
end

function HPI.FlagLive(name)
  local s = HPI.FlagSetting(name)
  if s == "off" then return false end
  if HPI.FlagMissing(name) then return false end
  if name == "achievements" then return false end  
  if s == "auto" and HPI.sessionOff[name] then return false end
  return true
end

 
function HPI.FlagWhy(name)
  local s = HPI.FlagSetting(name)
  local missing = HPI.FlagMissing(name)
  if missing then return "API missing: " .. missing end
  if s == "off" then return "set off" end
  if name == "achievements" then return "probe only" end
  if s == "auto" and HPI.sessionOff[name] then return HPI.sessionOff[name] end
  return nil
end

local function state(name)
  local fs = HPI.db and HPI.db.flagState
  if not fs then return {} end
  if type(fs[name]) ~= "table" then fs[name] = {} end
  return fs[name]
end

function HPI.FlagDisable(name, why)
  if HPI.FlagSetting(name) ~= "auto" then return end
  HPI.sessionOff[name] = why
  local st = state(name)
  st.disabledAt, st.why = HPI.Now(), why
end

 
function HPI.FlagResult(name, got)
  local st = state(name)
  st.tries = (st.tries or 0) + 1
  if got then
    st.hits = (st.hits or 0) + 1
    st.misses = 0
    return
  end
  st.misses = (st.misses or 0) + 1
  if st.misses >= SELF_DISABLE_AFTER then
    if name == "talents" then
      HPI.FlagDisable(name, "inspect returns no talent data")
      if HPI.db then HPI.db.probes.talentsOnInspect = false end
    elseif name == "honor" then
      HPI.FlagDisable(name, "inspect returns no honour data")
    end
  end
end

 
function HPI.Probe(name, value, force)
  local p = HPI.db and HPI.db.probes
  if not p then return end
  if p[name] == nil or force then p[name] = value end
end

function HPI.ProbeDropAtGap(gap)
  local p = HPI.db and HPI.db.probes
  if not p then return end
  if type(p.dropAtGap) ~= "number" or gap < p.dropAtGap then p.dropAtGap = gap end
end
