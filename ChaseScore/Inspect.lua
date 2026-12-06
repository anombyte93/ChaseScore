


local ADDON, HPI = ...

local TIMEOUT, FAIL_HOLD, MAX_QUEUE, MAX_AGE, BG_EVERY, MAX_GAP = 4.0, 30, 20, 60, 5, 16
local READS = { 0, 0.3, 1.0 }
local READ_MAX_AGE = TIMEOUT + READS[#READS] + 2
local GROUP_EVERY, GROUP_KEEP = 2, 3








local BG_FAST, BG_KEEP, FAST_GAP, RATE_WINDOW = 1.0, 3, 1.5, 300
HPI.INSPECT_TIERS = { "60 new", "60 stale", "new", "stale", "60 fresh", "fresh" }

local Q = { list = {}, inflight = nil, gap = 2.0, lastNotify = -1e9, timeouts = 0, failed = {}, lastDrop = nil,
  sessions = {}, lastBg = -1e9, mo = nil, gen = 0, done = {}, seen = nil, seenAt = nil, waste = 0, group = {} }
HPI.Q = Q

local TOKENS = { "target", "mouseover", "focus" }
for i = 1, 4 do TOKENS[#TOKENS + 1] = "party" .. i end
for i = 1, 40 do TOKENS[#TOKENS + 1] = "raid" .. i end
for i = 1, 40 do TOKENS[#TOKENS + 1] = "nameplate" .. i end

local function clock() return HPI.Clock() end
local function clockNow() return HPI.Clock() end
local function settings() return HPI.db and HPI.db.settings or HPI.DEFAULTS.settings end
local function fast() return settings().inspectFast ~= false end
local function minGap()
  local g = tonumber(settings().minGap) or 2.0
  if g < 1.5 then g = 1.5 elseif g > 10 then g = 10 end
  if fast() and g > FAST_GAP then g = FAST_GAP end
  return g
end


function HPI.InspectFrameShown()
  local f = InspectFrame
  if not f then return false end
  local ok, shown = pcall(f.IsShown, f)
  if not ok or HPI.IsSecret(shown) then return true end
  return shown == true
end

local function inCombat()
  if HPI.Safe(InCombatLockdown) ~= false then return true end
  if HPI.Safe(UnitAffectingCombat, "player") ~= false then return true end
  return false
end








HPI.FIND_MISS_HOLD = 2
local tokCache, tokCacheN = {}, 0
local missAt, missN = {}, 0

function HPI.FindUnitFresh(guid)
  if guid == nil then
    if missN > 0 then missAt, missN = {}, 0 end
  elseif missAt[guid] ~= nil then
    missAt[guid] = nil
    missN = missN - 1
  end
end
function HPI.FindUnit(guid)
  if type(guid) ~= "string" then return nil end
  local t = tokCache[guid]
  if t and HPI.Safe(UnitGUID, t) == guid then return t end
  local party = HPI.Safe(IsInGroup) ~= false
  local raid = party and HPI.Safe(IsInRaid) ~= false
  local m = missAt[guid]
  local held = m ~= nil and clockNow() - m < HPI.FIND_MISS_HOLD
  for i, tok in ipairs(TOKENS) do

    if (i >= 4 and i <= 7 and not party) or (i >= 8 and i <= 47 and not raid) then

    elseif i >= 8 and held then
      return nil
    elseif HPI.Safe(UnitGUID, tok) == guid then
      if not tokCache[guid] then
        tokCacheN = tokCacheN + 1
        if tokCacheN > 500 then tokCache, tokCacheN = {}, 1 end
      end
      tokCache[guid] = tok
      return tok
    end
  end
  if m == nil then
    missN = missN + 1
    if missN > 500 then missAt, missN = {}, 1 end
  end
  missAt[guid] = clockNow()
  return nil
end

local function isFresh(p, level)
  local insp = p and p.inspect
  if not insp or type(insp.t) ~= "number" then return false end
  if HPI.Now() - insp.t >= (tonumber(settings().freshFor) or 1800) then return false end
  return insp.level == level
end


function HPI.InspectTier(p, level, now)
  local st = settings()
  local maxLevel = HPI.MAX_LEVEL or 60
  local top = st.inspect60First == false or (type(level) == "number" and level >= maxLevel)
  local insp = type(p) == "table" and p.inspect or nil
  local has = type(insp) == "table" and type(insp.t) == "number" and type(insp.items) == "table" and next(insp.items) ~= nil
  if not has then return top and 1 or 3, nil end
  local age = (now or HPI.Now()) - insp.t
  if age >= (tonumber(st.freshFor) or 1800) or insp.level ~= level then return top and 2 or 4, insp.t end
  return top and 5 or 6, insp.t
end

local function sortQueue()
  table.sort(Q.list, function(a, b)
    if a.prio ~= b.prio then return a.prio < b.prio end
    local ta, tb = a.tier or 9, b.tier or 9
    if ta ~= tb then return ta < tb end
    local ia, ib = a.it or -1, b.it or -1
    if ia ~= ib then return ia < ib end
    return a.t > b.t
  end)
end



function HPI.Enqueue(unit, prio, allowFresh)
  if not HPI.db then return false, "not loaded" end
  prio = prio or 2
  local id = HPI.Identity(unit)
  if not id then return false, "not a readable player" end
  if not id.level then return false, "level not readable" end
  local p = HPI.Touch(id)
  if not p then return false, "not stored" end
  local now = clock()
  local tier, it = HPI.InspectTier(p, id.level, HPI.Now())
  if prio ~= 0 and isFresh(p, id.level) then
    local min = HPI.InspectFreshMin and HPI.InspectFreshMin() or tonumber(settings().inspectFreshMin) or 300
    if not (allowFresh and it and HPI.Now() - it >= min) then return false, "inspected recently" end
  end
  local f = Q.failed[id.guid]
  if f and now - f < FAIL_HOLD then return false, "no answer in the last 30 s" end
  if Q.inflight and Q.inflight.guid == id.guid then return false, "already inspecting" end
  for _, e in ipairs(Q.list) do
    if e.guid == id.guid then
      if prio < e.prio then e.prio = prio; e.t = now end
      e.tier, e.it = tier, it
      return true, "already queued"
    end
  end
  Q.list[#Q.list + 1] = { guid = id.guid, key = id.key, prio = prio, t = now, tier = tier, it = it, lvl = id.level }
  if HPI.InspectWake then HPI.InspectWake() end
  if #Q.list > MAX_QUEUE then
    sortQueue()
    table.remove(Q.list)
  end
  return true
end

local function canInspect(unit)
  local can = HPI.Safe(CanInspect, unit, false) == true
  if HPI.db and HPI.db.probes.enemyInspect == nil and HPI.Safe(UnitIsPVP, unit) == true then
    local theirs, mine = HPI.Safe(UnitFactionGroup, unit), HPI.Safe(UnitFactionGroup, "player")
    if type(theirs) == "string" and type(mine) == "string" and theirs ~= mine then HPI.Probe("enemyInspect", can) end
  end
  return can
end





local function inRange(unit)
  if HPI.Safe(InCombatLockdown) ~= false then return true end
  local ok, r = pcall(CheckInteractDistance, unit, 1)
  if not ok or HPI.IsSecret(r) then return true end
  return r == true or r == 1
end




local function shape(...)
  local n = select("#", ...)
  local t = {}
  for i = 1, math.min(n, 20) do
    local v = select(i, ...)
    local k = type(v)
    t[i] = (HPI.IsSecret(v) and "x") or (k == "number" and "n") or (k == "string" and "s") or (k == "boolean" and "b") or
      (k == "table" and "t") or "x"
  end
  return n .. ":" .. table.concat(t)
end
local function shapeProbe(name, fn, ...)
  if type(fn) ~= "function" or not HPI.db then return end
  local r = { pcall(fn, ...) }
  if r[1] and select("#", unpack(r, 2)) > 0 then HPI.db.probes[name] = shape(unpack(r, 2)) end
end




function HPI.ReadSeason() return nil end
function HPI.ReadRankPoints(unit) return nil end

local function readHonor(s, unit)
  if not HPI.FlagLive("honor") then return end

  local today, _, _, _, life, _, raw = HPI.Safe(GetInspectHonorData)
  if type(raw) ~= "number" then raw = nil end
  if type(life) ~= "number" then life = nil end
  if type(today) ~= "number" or today < 0 then today = nil end
  if not (HPI.db and HPI.db.probes.honorShape) then shapeProbe("honorShape", GetInspectHonorData) end
  if raw then pcall(HPI.RankRawProbe, HPI.db, raw) end

  local rank = raw and HPI.PvpRank and HPI.PvpRank(raw) or nil
  if s.honorEvent or rank or (life and life > 0) then
    s.honor = { rank = rank or 0, lifetimeHK = life or 0, todayHK = today, t = HPI.Now() }
    if raw and raw ~= (rank or 0) then s.honor.raw = raw end
    local season = HPI.ReadSeason()
    if type(season) == "number" or type(season) == "string" then s.honor.season = season end
    local pts, ptsMax = HPI.ReadRankPoints(unit)
    if type(pts) == "number" then s.honor.points = pts end
    if type(ptsMax) == "number" then s.honor.pointsMax = ptsMax end
    s.honorTabClosed = not HPI.InspectFrameShown()
  end
end



function HPI.RankRawProbe(db, raw)
  if type(db) ~= "table" or type(db.probes) ~= "table" or type(raw) ~= "number" or raw ~= raw then return end
  if HPI.IsSecret and HPI.IsSecret(raw) then return end
  local pr = db.probes.rankRaw
  if type(pr) ~= "table" or type(pr.seen) ~= "table" then pr = { n = 0, seen = {} }; db.probes.rankRaw = pr end
  raw = math.floor(raw)
  if pr.seen[raw] == nil then
    local k = 0
    for _ in pairs(pr.seen) do k = k + 1 end
    if k >= 24 then return end
  end
  pr.n = (tonumber(pr.n) or 0) + 1
  pr.seen[raw] = (pr.seen[raw] or 0) + 1
end



local function readGuild(s, unit)
  local fn = HPI.Global("GetInspectGuildInfo")
  if type(fn) == "function" then
    if not (HPI.db and HPI.db.probes.guildShape) then shapeProbe("guildShape", fn, unit) end
    local r = { pcall(fn, unit) }
    if r[1] then
      local nums = {}
      for i = 2, math.min(#r, 6) do if type(r[i]) == "number" and not HPI.IsSecret(r[i]) then nums[#nums + 1] = r[i] end end
      local size = nums[2] or nums[1]
      if size and size >= 1 and size <= 1000 and size % 1 == 0 then s.guildSize = size end
    end
  end
  local guild = HPI.Plain(HPI.Safe(GetGuildInfo, unit), "string")
  if guild and guild ~= "" then s.guildFaction = HPI.Plain(HPI.Safe(UnitFactionGroup, unit), "string") end
end

local function doRead(s, final)
  local unit = HPI.FindUnit(s.guid)
  if not unit then return end
  s.reads = s.reads + 1
  local id = HPI.Identity(unit)
  if id then
    if id.level then s.level = id.level end
    if id.class then s.class = id.class end

    local _, key = HPI.Touch(id)
    if not s.key then s.key = key end
  end
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do
    local itemID = HPI.Safe(GetInventoryItemID, unit, slot)
    if type(itemID) == "number" and itemID > 0 then
      s.present[slot] = true
      local link = HPI.Safe(GetInventoryItemLink, unit, slot)
      if type(link) == "string" then
        local old = s.items[slot]




        if not (old and old.link == link and old.q and old.ilvl and old.st) then
          local rec = HPI.ReadItem(link, slot)
          if rec and (not old or rec.ilvl or not old.ilvl) then s.items[slot] = rec end
        else
          Q.readsSkipped = (Q.readsSkipped or 0) + 1
        end
      end
    else
      s.nilCount[slot] = (s.nilCount[slot] or 0) + 1
    end
  end
  if HPI.FlagLive("talents") then


    local want = s.class and HPI.TalentLayoutWanted and HPI.TalentLayoutWanted(HPI.db, s.class) or false
    local t, layout = HPI.ReadTalents(want, s.class)
    if t then s.talents = t end
    if layout and s.class and HPI.TalentLayoutPut then HPI.TalentLayoutPut(HPI.db, s.class, layout) end
  end
  if final then readHonor(s, unit); pcall(readGuild, s, unit) end
end



local GROUP_COUNTS = { "passes", "read", "far", "cannot", "failed", "busy", "fresh" }
local COUNT_MAX = 2147483647
local function groupProbe(wall)
  local db = HPI.db
  if not db then return nil end
  if type(db.probes) ~= "table" then db.probes = {} end
  local prev = db.probes.grp
  local last = type(prev) == "table" and HPI.Plain(prev.last, "number")
  local keep = last and last == last and last < math.huge and math.floor(last / 86400) == math.floor(wall / 86400)
  local p = { last = wall }
  for _, k in ipairs(GROUP_COUNTS) do
    local n = keep and HPI.Plain(prev[k], "number") or 0
    p[k] = n and n == n and n >= 0 and math.min(COUNT_MAX, math.floor(n)) or 0
  end
  db.probes.grp = p
  return p
end
local function groupCount(p, reason)
  if p and p[reason] ~= nil then p[reason] = math.min(COUNT_MAX, p[reason] + 1) end
end
local function groupRead(guid, wall)
  local found = false
  for _, r in pairs(Q.group) do
    if r.guid == guid then
      r.reason, r.at, r.gate, r.retryAt, r.waiting, r.inspecting = "read", wall, nil, nil, nil, nil
      found = true
    end
  end
  if found then groupCount(groupProbe(wall), "read") end
end

local function finish(s)
  if s.done then return end
  s.done = true
  if s.ours then
    if not HPI.InspectFrameShown() then pcall(ClearInspectPlayer) end
    if Q.inflight == s then Q.inflight = nil end
    Q.timeouts = 0
    Q.gap = minGap()
  else
    Q.sessions[s.guid] = nil
  end
  local p = s.key and HPI.db and HPI.db.players[s.key]
  if not p then return end
  local resolved = 0
  for _ in pairs(s.items) do resolved = resolved + 1 end
  if resolved == 0 then return end
  if s.ours then
    Q.done[#Q.done + 1] = { t = clock(), tier = s.tier, lvl = s.level }
    while #Q.done > 400 do table.remove(Q.done, 1) end
  end
  local empty = {}
  for slot, n in pairs(s.nilCount) do
    if n >= #READS and not s.present[slot] then empty[slot] = true end
  end
  local prev = p.inspect
  local insp = { t = HPI.Now(), level = s.level or p.level, items = s.items, present = s.present, empty = empty,
    talents = s.talents, honor = s.honor }
  if not insp.talents and prev and prev.talents then insp.talents = prev.talents end
  if not insp.honor and prev and prev.honor then insp.honor = prev.honor end

  if HPI.FlagLive("talents") then
    HPI.FlagResult("talents", s.talents ~= nil)
    if s.talents then HPI.Probe("talentsOnInspect", true, true) else HPI.Probe("talentsOnInspect", false) end
  end
  if HPI.FlagLive("honor") then
    HPI.FlagResult("honor", s.honor ~= nil)
    if s.honor then HPI.Probe("honorWithoutTab", s.honorTabClosed == true) else HPI.Probe("honorWithoutTab", false) end
  end
  p.inspect = insp
  p.provenance, p.hops, insp.provenance, p.originProvenance = 'inspected', 0, 'inspected', 'inspected'
  p.src, p.by = nil, nil
  groupRead(s.guid, insp.t)
  if s.guildSize then p.guildSize = s.guildSize end
  if s.guildFaction then p.guildFaction = s.guildFaction end
  if s.class and not p.class then p.class = s.class end
  local ok, v = pcall(HPI.Score, p, HPI.Rubric, HPI.Now(), { pvpCeiling = settings().pvpCeiling == true })
  if ok and v then p.verdict = v else p.verdict = nil end
  if HPI.OnInspectData then HPI:OnInspectData(s.key) end
end


local function guardedRead(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    if HPI.CaptureError then pcall(HPI.CaptureError, "inspect read", err) end
    Q.readErrors = (Q.readErrors or 0) + 1
    if not Q.readError then Q.readError = HPI.IsSecret(err) and "unreadable inspect error" or tostring(err) end
  end
end
local function finishRead(s)
  guardedRead(finish, s)

  s.done = true
  if Q.inflight == s then Q.inflight = nil end
  if Q.sessions[s.guid] == s then Q.sessions[s.guid] = nil end
end
local function expired(s, now)
  return s.done or now - s.t > READ_MAX_AGE
end
local function startReads(s)
  s.items, s.present, s.nilCount, s.reads = {}, {}, {}, 0
  if HPI.InspectWake then HPI.InspectWake() end
  for i, delay in ipairs(READS) do
    local final = i == #READS
    if delay == 0 then guardedRead(doRead, s, final)
    else
      HPI.After(delay, function()
        if s.done then return end
        guardedRead(doRead, s, final)
        if final then finishRead(s) end
      end)
    end
  end
end


function HPI.OnInspectReady(guid)
  if type(guid) ~= "string" or HPI.IsSecret(guid) or not HPI.db then return end
  local s = Q.inflight
  if s and s.guid == guid then
    if expired(s, clock()) then finishRead(s)
    else
      if s.ready then return end
      s.ready = true
      startReads(s)
      return
    end
  end
  s = Q.sessions[guid]
  if s then
    if not expired(s, clock()) then return end
    finishRead(s)
  end
  if not HPI.FindUnit(guid) then return end
  s = { guid = guid, ours = false, t = clock(), key = HPI.KeyForGUID(guid) }
  Q.sessions[guid] = s
  s.ready = true
  startReads(s)
end

function HPI.OnInspectHonor()
  local function mark(s)
    if s and s.ready and not s.done then s.honorEvent = true; readHonor(s) end
  end
  mark(Q.inflight)
  for _, s in pairs(Q.sessions) do mark(s) end
end


function HPI.OnCombatStart()
  local s = Q.inflight
  if not s then return end
  if s.ready then finishRead(s) else Q.inflight = nil end
end

local function timeout(s, now)
  Q.inflight = nil
  s.done = true
  Q.failed[s.guid] = now

  local unit = HPI.FindUnit(s.guid)
  if fast() and (not unit or not inRange(unit)) then Q.waste = Q.waste + 1; return end
  Q.lastDrop = { t = HPI.Now(), gap = Q.gap }
  HPI.ProbeDropAtGap(Q.gap)
  Q.timeouts = Q.timeouts + 1
  if Q.timeouts >= 3 then
    Q.gap = math.min(Q.gap * 2, MAX_GAP)
    Q.timeouts = 0
  end
end

local function send(e, unit, index)
  local ok = pcall(NotifyInspect, unit)
  table.remove(Q.list, index)
  local now = clock()
  if not ok then Q.failed[e.guid] = now; return end
  Q.lastNotify = now
  Q.gen = Q.gen + 1
  Q.inflight = { guid = e.guid, key = e.key, t = now, ours = true, gen = Q.gen, prio = e.prio, tier = e.tier }
end

function HPI.OnMouseover()
  local g = HPI.Plain(HPI.Safe(UnitGUID, "mouseover"), "string")
  Q.mo = g and { guid = g, t = clock() } or nil
  if Q.mo and HPI.InspectWake then HPI.InspectWake() end
end




function HPI.InspectGroupSweep(force)
  if not HPI.db then return end
  local raid = HPI.Safe(IsInRaid) == true
  if not settings().autoInspectGroup or not (raid or HPI.Safe(IsInGroup) == true) then
    Q.groupNeeded, Q.group, Q.lastGroupDiag = 0, {}, nil
    return
  end
  local now = clock()
  if not force and Q.lastGroup and now - Q.lastGroup < GROUP_EVERY then return end
  local gate
  if inCombat() then gate = "combat"
  elseif HPI.InspectFrameShown() then gate = "inspect window"
  elseif HPI.Safe(UnitIsDeadOrGhost, "player") == true then gate = "dead"
  elseif HPI.Safe(UnitOnTaxi, "player") == true then gate = "taxi" end
  if gate then
    Q.groupNeeded = math.max(Q.groupNeeded or 0, 1)

    if not force and Q.lastGroupDiag and now - Q.lastGroupDiag < GROUP_EVERY then return end
  else
    Q.lastGroup = now
  end
  Q.lastGroupDiag = now
  local out, needed, reasons = {}, 0, {}
  local players, wall, me = HPI.db.players, HPI.Now(), HPI.PlayerGUID()
  local probe = groupProbe(wall)
  groupCount(probe, "passes")
  local minFresh = HPI.InspectFreshMin and HPI.InspectFreshMin() or tonumber(settings().inspectFreshMin) or 300
  local function fresh(r, p, it)

    r.reason, r.at = p and p.src == nil and HPI.sessionStart and it and it >= HPI.sessionStart and "read" or "fresh", it
  end
  for i = 1, raid and 40 or 4 do
    local tok = (raid and "raid" or "party") .. i
    local guid = HPI.Plain(HPI.Safe(UnitGUID, tok), "string")
    if guid and guid ~= me then
      local r = { guid = guid }
      reasons[tok] = r
      if gate then r.reason, r.gate = "busy", gate
      else
        local key = HPI.KeyForGUID(guid)
        local p = key and players[key]
        local tier, it = HPI.InspectTier(p, p and p.level, wall)
        if tier <= 4 then needed = needed + 1 end
        if tier <= 4 or not it or wall - it >= minFresh then
          local level = HPI.Plain(HPI.Safe(UnitLevel, tok), "number")
          local f = Q.failed[guid]
          if not level or level <= 0 then r.reason = "no data"
          elseif f and now - f < FAIL_HOLD then r.reason, r.retryAt = "failed", f + FAIL_HOLD
          elseif Q.inflight and Q.inflight.guid == guid then r.reason, r.inspecting = "queued", true
          elseif not inRange(tok) then r.reason = "far"
          elseif not canInspect(tok) then r.reason = "cannot"
          else
            tier, it = HPI.InspectTier(p, level, wall)
            if tier <= 4 or not it or wall - it >= minFresh then
              r.reason, r.waiting = "queued", not HPI.IsQueued(guid)
              out[#out + 1] = { tok = tok, guid = guid, tier = tier, it = it or -1, row = r }
            else fresh(r, p, it) end
          end
        else fresh(r, p, it) end
      end

      if r.reason ~= "read" then groupCount(probe, r.reason) end
    elseif not guid and HPI.Safe(UnitExists, tok) == true then
      reasons[tok] = { reason = gate and "busy" or "no data", gate = gate }
      if gate then groupCount(probe, "busy") else needed = needed + 1 end
    end
  end
  Q.group = reasons
  if gate then return end
  Q.groupNeeded = needed
  table.sort(out, function(a, b) if a.tier ~= b.tier then return a.tier < b.tier end return a.it < b.it end)
  local queued = 0
  for _, e in ipairs(Q.list) do if e.prio == 3 then queued = queued + 1 end end
  for _, c in ipairs(out) do
    if queued >= GROUP_KEEP then break end
    local ok, why = HPI.Enqueue(c.tok, 3, true)
    if ok then
      c.row.waiting = not HPI.IsQueued(c.guid)
      queued = 0
      for _, e in ipairs(Q.list) do if e.prio == 3 then queued = queued + 1 end end
    elseif why == "inspected recently" then
      local key = HPI.KeyForGUID(c.guid)
      local p = key and players[key]
      fresh(c.row, p, p and p.inspect and p.inspect.t)
    elseif why ~= "already inspecting" then
      c.row.reason = "no data"
    end
  end
end


function HPI.GroupInspectLine(unit)
  local guid = HPI.Plain(HPI.Safe(UnitGUID, unit), "string")
  local r = Q.group[unit]
  if r and r.guid ~= guid then r = nil end
  if not r and guid then
    for _, row in pairs(Q.group) do if row.guid == guid then r = row; break end end
  end
  if not r then return nil end
  local reason, words = r.reason
  if reason == "read" or reason == "fresh" then
    local age = math.max(0, HPI.Now() - (r.at or HPI.Now()))
    words = age < 60 and "read just now" or ("read " .. math.floor(age / 60) .. " min ago")
  elseif reason == "far" then words = "too far to inspect"
  elseif reason == "cannot" then words = "cannot inspect"
  elseif reason == "failed" then words = "retry in " .. math.max(0, math.ceil((r.retryAt or clock()) - clock())) .. " s"
  elseif reason == "busy" then words = "waiting: " .. r.gate
  elseif reason == "queued" then
    words = r.inspecting and "inspecting now" or (r.waiting and "waiting for inspect" or "queued for inspect")
  else words = "no inspect data" end
  return (HPI.BRAND or "ChaseScore") .. ": " .. words
end
function HPI.GroupInspectSummary()
  local counts, parts = {}, {}
  for _, r in pairs(Q.group) do
    local reason = r.reason == "queued" and r.waiting and "waiting" or r.reason
    counts[reason] = (counts[reason] or 0) + 1
  end
  for _, pair in ipairs({ { "read", "read" }, { "fresh", "fresh" }, { "far", "too far" }, { "cannot", "cannot" },
    { "failed", "failed" }, { "queued", "queued" }, { "waiting", "waiting" }, { "busy", "busy" }, { "no data", "no data" } }) do
    if counts[pair[1]] then parts[#parts + 1] = counts[pair[1]] .. " " .. pair[2] end
  end
  if #parts > 0 then return "Group: " .. table.concat(parts, ", ") end
end

function HPI.OnGroupRoster()
  HPI.InspectGroupSweep(true)
  if HPI.InspectWake then HPI.InspectWake() end
end


local function candidates(now)
  local out, seen = {}, { 0, 0, 0, 0, 0, 0 }
  local players = HPI.db and HPI.db.players or {}
  local minFresh = HPI.InspectFreshMin and HPI.InspectFreshMin() or tonumber(settings().inspectFreshMin) or 300
  local wall = HPI.Now()
  for i = 1, 40 do
    local tok = "nameplate" .. i
    if HPI.Safe(UnitExists, tok) and HPI.Safe(UnitIsPlayer, tok) == true then
      local guid = HPI.Plain(HPI.Safe(UnitGUID, tok), "string")
      local level = HPI.Plain(HPI.Safe(UnitLevel, tok), "number")
      if guid and level and level > 0 and guid ~= HPI.PlayerGUID() then
        local key = HPI.KeyForGUID and HPI.KeyForGUID(guid)
        local tier, it = HPI.InspectTier(key and players[key], level, wall)
        seen[tier] = seen[tier] + 1
        local f = Q.failed[guid]
        local ok = not (f and now - f < FAIL_HOLD) and not (Q.inflight and Q.inflight.guid == guid) and
          not ((tier == 5 or tier == 6) and it and wall - it < minFresh) and inRange(tok)
        if ok then out[#out + 1] = { tok = tok, tier = tier, it = it or -1 } end
      end
    end
  end
  table.sort(out, function(a, b) if a.tier ~= b.tier then return a.tier < b.tier end return a.it < b.it end)
  Q.seen, Q.seenAt = seen, now
  return out
end
HPI.InspectCandidates = candidates

local function backgroundScan(now)
  local st = settings()
  local quick = fast()
  if not st.backgroundScan or now - Q.lastBg < (quick and BG_FAST or BG_EVERY) then return end
  if HPI.CityPaused and HPI.CityPaused() then return end
  if not st.scanInRestArea and HPI.Safe(IsResting) ~= false then return end
  for _, e in ipairs(Q.list) do if e.prio <= 3 then return end end

  for i = #Q.list, 1, -1 do
    local e = Q.list[i]
    if e.prio >= 4 then
      local u = HPI.FindUnit(e.guid)
      if not u or not inRange(u) then table.remove(Q.list, i) end
    end
  end
  local queued = 0
  for _, e in ipairs(Q.list) do if e.prio >= 4 then queued = queued + 1 end end
  local want = quick and BG_KEEP or 1
  if queued >= want then return end
  Q.lastBg = now
  for _, c in ipairs(candidates(now)) do
    local ok, why = HPI.Enqueue(c.tok, 4, true)
    if ok and why == nil then
      queued = queued + 1
      if queued >= want then return end
    end
  end
end



function HPI.InspectIdle()
  if Q.inflight or #Q.list > 0 or Q.mo then return false end
  local st = settings()
  if st.autoInspectGroup and (Q.groupNeeded or 0) > 0 then return false end
  if next(Q.sessions) then return false end
  if not st.backgroundScan then return true end
  if HPI.CityPaused and HPI.CityPaused() then return true end
  if not st.scanInRestArea and HPI.Safe(IsResting) ~= false then return true end
  return false
end

function HPI.InspectTick()
  if not HPI.db then return end
  local now = clock()
  local s = Q.inflight
  if s and s.ready and expired(s, now) then finishRead(s)
  elseif s and not s.ready and now - s.t >= TIMEOUT then timeout(s, now) end
  for _, manual in pairs(Q.sessions) do if expired(manual, now) then finishRead(manual) end end
  for i = #Q.list, 1, -1 do
    local e = Q.list[i]
    local drop = now - e.t > MAX_AGE
    if not drop and e.prio == 3 then
      local p = HPI.db.players[e.key]
      local tier, it = HPI.InspectTier(p, e.lvl, HPI.Now())
      local minFresh = HPI.InspectFreshMin and HPI.InspectFreshMin() or tonumber(settings().inspectFreshMin) or 300
      drop = tier >= 5 and it and HPI.Now() - it < minFresh
      if not drop then
        local u = settings().autoInspectGroup and HPI.FindUnit(e.guid)
        drop = not u or not inRange(u)
      end
    end
    if drop then table.remove(Q.list, i) end
  end
  for guid, t in pairs(Q.failed) do if now - t >= FAIL_HOLD then Q.failed[guid] = nil end end
  if Q.mo and now - Q.mo.t >= 0.3 then
    if settings().autoInspectMouseover and HPI.Safe(UnitGUID, "mouseover") == Q.mo.guid then HPI.Enqueue("mouseover", 2) end
    Q.mo = nil
  end
  HPI.InspectGroupSweep()
  backgroundScan(now)
  if Q.inflight or #Q.list == 0 then return end
  if inCombat() or HPI.InspectFrameShown() then return end
  if now - Q.lastNotify < Q.gap then return end
  if HPI.Safe(UnitIsDeadOrGhost, "player") == true or HPI.Safe(UnitOnTaxi, "player") == true then return end
  sortQueue()
  for i, e in ipairs(Q.list) do
    local unit = HPI.FindUnit(e.guid)
    if unit and canInspect(unit) and inRange(unit) then send(e, unit, i); return end
  end
end


function HPI.NoteNotify() Q.lastNotify = clock() end

function HPI.QueueStatus()
  local inflight
  if Q.inflight then
    local p = Q.inflight.key and HPI.db.players[Q.inflight.key]
    inflight = HPI.ClassText(p and p.class) .. " " .. HPI.LevelText(p and p.level)
  end
  local out = { length = #Q.list, inflight = inflight, gap = Q.gap, lastDrop = Q.lastDrop }
  for k, v in pairs(HPI.QueueStats()) do out[k] = v end
  return out
end



function HPI.QueueStats(now)
  now = now or clock()
  local n, n60, first = 0, 0, nil
  local maxLevel = HPI.MAX_LEVEL or 60
  for _, d in ipairs(Q.done) do
    if now - d.t <= RATE_WINDOW then
      n = n + 1
      if type(d.lvl) == "number" and d.lvl >= maxLevel then n60 = n60 + 1 end
      if not first or d.t < first then first = d.t end
    end
  end
  local mins = 0
  if first then mins = math.min(RATE_WINDOW, math.max(60, now - first)) / 60 end
  local s = Q.seen or { 0, 0, 0, 0, 0, 0 }
  return { perMin = mins > 0 and n / mins or 0, done = n, done60 = n60, waiting = #Q.list, todo60 = s[1] + s[2],
    todo = s[3] + s[4], fresh = s[5] + s[6], wasted = Q.waste, fast = fast(), gap = Q.gap }
end


function HPI.QueueLine(now)
  local st = HPI.QueueStats(now)
  local line = string.format("Inspect %.1f/min, level 60s to read %d, others %d, waiting %d, gap %.1f s%s", st.perMin,
    st.todo60, st.todo, st.waiting, st.gap, st.fast and "" or " (fast scan off)")
  if Q.readErrors then line = line .. "; read errors " .. Q.readErrors .. ": " .. (Q.readError or "unknown") end
  return line
end

function HPI.IsQueued(guid)
  if not guid then return false end
  if Q.inflight and Q.inflight.guid == guid then return true end
  for _, e in ipairs(Q.list) do if e.guid == guid then return true end end
  return false
end

function HPI.ResetQueue() Q.gap = minGap() end
