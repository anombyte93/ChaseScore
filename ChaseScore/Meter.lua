 
 
 
 
 
 
 
local ADDON, HPI = ...

local MT = { RETRY = { 2, 5, 9, 14 }, MIN_DUR = 4, MAX_NEW = 3, TANK_SHARE = 0.4 }
HPI.METER = MT

local function num(v) return type(v) == "number" and v == v end

function HPI.MeterApi()
  local dm = HPI.Global("C_DamageMeter")
  if type(dm) == "table" and type(dm.GetAvailableCombatSessions) == "function" and
    type(dm.GetCombatSessionFromID) == "function" then return dm end
  return nil
end

 
local function fld(t, k)
  if t == nil or HPI.IsSecret(t) then return nil, true end
  local ok, v = pcall(function() return t[k] end)
  if not ok or HPI.IsSecret(v) then return nil, true end
  return v, false
end

 
local function readType(dm, id, typ)
  local ok, s = pcall(dm.GetCombatSessionFromID, id, typ)
  if not ok or s == nil then return nil end
  if HPI.IsSecret(s) then return "secret" end
  local dur, sec = fld(s, "durationSeconds")
  if sec then return "secret" end
  local list, sec2 = fld(s, "combatSources")
  if sec2 then return "secret" end
  local out = { dur = num(dur) and dur or nil, src = {} }
  if type(list) ~= "table" then return out end
  for _, c in ipairs(list) do
    local guid, g1 = fld(c, "sourceGUID")
    local name, g2 = fld(c, "name")
    local ps, g3 = fld(c, "amountPerSecond")
    local total, g4 = fld(c, "totalAmount")
    if g1 and g2 then return "secret" end
    if g3 and g4 then return "secret" end
    local me = fld(c, "isLocalPlayer")
    local dt = fld(c, "deathTimeSeconds")
    local dr = fld(c, "deathRecapID")
    out.src[#out.src + 1] = { guid = type(guid) == "string" and guid or nil, name = type(name) == "string" and name or nil,
      self = me == true, ps = num(ps) and ps or nil, total = num(total) and total or nil,
      dead = num(dt) and dt > 0 or false, recap = num(dr) and dr > 0 or false }
  end
  return out
end

 
 
function HPI.MeterRead(dm, st, opts)
  opts = opts or {}
  local ok, list = pcall(dm.GetAvailableCombatSessions)
  if not ok or list == nil then return "none", {} end
  if HPI.IsSecret(list) or type(list) ~= "table" then return "secret", {} end
  local ids = {}
  for _, s in ipairs(list) do
    local id = fld(s, "sessionID")
    if num(id) then ids[#ids + 1] = id end
  end
  table.sort(ids)
  local newest = ids[#ids]
  if not newest then return "none", {} end
  local last = st.last
  if num(last) and newest < last then last = nil end  
  local want = {}
  if not num(last) then want = { newest }
  else for _, id in ipairs(ids) do if id > last then want[#want + 1] = id end end end
  while #want > MT.MAX_NEW do table.remove(want, 1) end
  if #want == 0 then return "none", {}, newest end
  local T = opts.types or {}
  local fights, counts = {}, { sources = 0, death = {} }
  for _, id in ipairs(want) do
    local dmg = readType(dm, id, T.damage or 0)
    if dmg == "secret" then return "secret", fights, nil, counts end
    local heal = T.healing and readType(dm, id, T.healing) or nil
    if heal == "secret" then return "secret", fights, nil, counts end
    local taken = T.taken and readType(dm, id, T.taken) or nil
    if taken == "secret" then taken = nil end
    if type(dmg) == "table" and num(dmg.dur) and dmg.dur >= MT.MIN_DUR then
      local m, takenBy, takenAll = {}, {}, 0
      local function entry(c)
        local key = opts.keyFor and opts.keyFor(c.guid, c.name, c.self)
        if not key then return nil end
        m[key] = m[key] or { d = 0 }
        return m[key]
      end
      local function rate(c, dur) return c.ps or (c.total and dur > 0 and c.total / dur) or 0 end
      for _, c in ipairs(dmg.src) do
        local e = entry(c)
        if e then
          e.d = math.floor(rate(c, dmg.dur) + 0.5)
          if c.dead or c.recap then
            e.x = 1
            if c.dead then counts.death.time = true end
            if c.recap then counts.death.recap = true end
          end
        end
      end
      if type(heal) == "table" then
        for _, c in ipairs(heal.src) do
          local e = entry(c)
          local h = rate(c, dmg.dur)
          if e and h > 0 then e.h = math.floor(h + 0.5) end
        end
      end
      if type(taken) == "table" then
        for _, c in ipairs(taken.src) do
          local key = opts.keyFor and opts.keyFor(c.guid, c.name, c.self)
          local v = c.total or ((c.ps or 0) * dmg.dur)
          if key and v > 0 then takenBy[key] = (takenBy[key] or 0) + v; takenAll = takenAll + v end
        end
      end
      local n, topK, topV = 0, nil, 0
      for k in pairs(m) do
        n = n + 1
        if (takenBy[k] or 0) > topV then topK, topV = k, takenBy[k] end
      end
      for k, e in pairs(m) do
        if (e.h or 0) > (e.d or 0) then e.r = "h"
        elseif k == topK and n >= 3 and takenAll > 0 and topV / takenAll >= MT.TANK_SHARE then e.r = "t"
        else e.r = "d" end
      end
      counts.sources = counts.sources + #dmg.src
      if next(m) then fights[#fights + 1] = { s = math.floor(dmg.dur + 0.5), m = m } end
    end
  end
  return "ok", fights, want[#want], counts
end

 
local busy = false
local function grouped()
  local G = HPI.db and HPI.db.groups
  local cur = G and G.cur
  return cur ~= nil and next(cur.here or {}) ~= nil
end
local function calm()
  return HPI.CanCompute() and HPI.Safe(UnitAffectingCombat, "player") ~= true
end

local function keyFor(cur, selfKey)
  local byGuid, byName = {}, {}
  for key, e in pairs(cur.m or {}) do
    if e.guid then byGuid[e.guid] = key end
    if e.name then byName[e.name] = key end
  end
  local mine = HPI.PlayerGUID and HPI.PlayerGUID()
  return function(guid, name, isSelf)
    if isSelf or (guid and guid == mine) then return selfKey end
    if guid and byGuid[guid] then return byGuid[guid] end
    if name then
      local first = name:match("^([^%s%-]+)") or name
      return byName[name] or byName[first]
    end
    return nil
  end
end

local function attempt(i)
  local dm = HPI.MeterApi()
  local G = HPI.db and HPI.db.groups
  local cur = G and G.cur
  if not dm or not cur or not grouped() or not calm() then busy = false; return end
  local E = HPI.Global("Enum.DamageMeterType")
  local types = { damage = 0 }
  if type(E) == "table" then
    types.damage = num(E.DamageDone) and E.DamageDone or 0
    types.healing = num(E.HealingDone) and E.HealingDone or nil
    types.taken = num(E.DamageTaken) and E.DamageTaken or nil
  end
  local st = { last = cur.meterLast }
  local ok, status, fights, newest, counts = pcall(HPI.MeterRead, dm, st, { keyFor = keyFor(cur, HPI.GroupSelfKey()),
    types = types })
  if not ok then busy = false; return end
  local P = HPI.db.probes
  if status == "secret" then
    if i < #MT.RETRY then
      HPI.After(MT.RETRY[i + 1] - MT.RETRY[i], function() attempt(i + 1) end)
      return
    end
     
    local n = (tonumber((tostring(P.meterSecret or ""):match("(%d+)"))) or 0) + 1
    HPI.Probe("meterSecret", "yes " .. n, true)
    local ok2, list = pcall(dm.GetAvailableCombatSessions)
    if ok2 and type(list) == "table" and not HPI.IsSecret(list) then
      for _, s in ipairs(list) do
        local id = fld(s, "sessionID")
        if num(id) and (not num(cur.meterLast) or id > cur.meterLast) then cur.meterLast = id end
      end
    end
    busy = false
    return
  end
  if newest then cur.meterLast = newest end
  if status == "ok" then
    if P.meterSecret == nil then HPI.Probe("meterSecret", "no", true) end
    local stored = 0
    for _, f in ipairs(fights or {}) do
      f.t = HPI.Now()
      if HPI.GroupsFight(HPI.db, f) then stored = stored + 1 end
    end
    HPI.Probe("meterSessions", (tonumber(P.meterSessions) or 0) + #(fights or {}), true)
    if counts then
      HPI.Probe("meterSources", counts.sources, true)
      local d = counts.death or {}
      local was = P.meterDeath
      local t = d.time or was == "time" or was == "both"
      local r = d.recap or was == "recap" or was == "both"
      HPI.Probe("meterDeath", (t and r and "both") or (t and "time") or (r and "recap") or "none", true)
    end
    if stored > 0 and HPI.BoardRefresh then pcall(HPI.BoardRefresh) end
  end
  busy = false
end

 
function HPI.MeterAfterCombat()
  if busy or not HPI.db or not HPI.MeterApi() or not grouped() then return end
  busy = true
  HPI.After(MT.RETRY[1], function() attempt(1) end)
end
