










local ADDON, HPI = ...

local GR = { TICK = 15, MIN_TOGETHER = 120, BREAK_GRACE = 60, OUT_GRACE = 900, STALE = 900, RUN_MAX = 50,
  FIGHT_MAX = 30, BY_MAX = 2000, RUNS_PER_PLAYER = 20, SLOT = 300, STEP_CAP = 60, OFFER_FOR = 3600 }
HPI.GROUPS = GR




HPI.RUN_FINALS = {
  [33] = { "archmage arugal" }, [36] = { "edwin vancleef" }, [43] = { "mutanus the devourer" },
  [47] = { "charlga razorflank" }, [48] = { "aku'mai" }, [70] = { "archaedas" }, [90] = { "mekgineer thermaplugg" },
  [109] = { "shade of eranikus" }, [129] = { "amnennar the coldbringer" },
  [189] = { "bloodmage thalnos", "arcanist doan", "herod", "high inquisitor whitemane" },
  [209] = { "chief ukorz sandscalp" }, [229] = { "overlord wyrmthalak", "general drakkisath" },
  [230] = { "emperor dagran thaurissan" }, [249] = { "onyxia" }, [289] = { "darkmaster gandling" },
  [309] = { "hakkar" }, [329] = { "balnazzar", "baron rivendare" }, [349] = { "princess theradras" },
  [409] = { "ragnaros" }, [429] = { "alzzin the wildshaper", "prince tortheldrin", "king gordok" },
  [469] = { "nefarian" }, [509] = { "ossirian the unscarred" }, [531] = { "c'thun" }, [533] = { "kel'thuzad" },
}
local FINAL_BY_NAME = {
  ["shadowfang keep"] = 33, ["the deadmines"] = 36, ["wailing caverns"] = 43, ["razorfen kraul"] = 47,
  ["blackfathom deeps"] = 48, ["uldaman"] = 70, ["gnomeregan"] = 90, ["the temple of atal'hakkar"] = 109,
  ["sunken temple"] = 109, ["razorfen downs"] = 129, ["scarlet monastery"] = 189, ["zul'farrak"] = 209,
  ["blackrock spire"] = 229, ["blackrock depths"] = 230, ["onyxia's lair"] = 249, ["scholomance"] = 289,
  ["zul'gurub"] = 309, ["stratholme"] = 329, ["maraudon"] = 349, ["molten core"] = 409, ["dire maul"] = 429,
  ["blackwing lair"] = 469, ["ruins of ahn'qiraj"] = 509, ["ahn'qiraj"] = 531, ["temple of ahn'qiraj"] = 531,
  ["naxxramas"] = 533,
}

local function num(v) return type(v) == "number" and v == v end
local function low(s) return type(s) == "string" and s:lower() or nil end

local function finalsFor(map, inst)
  local f = num(map) and HPI.RUN_FINALS[map]
  if f then return f end
  local id = FINAL_BY_NAME[low(inst) or ""]
  return id and HPI.RUN_FINALS[id] or nil
end
function HPI.RunFinalKnown(map, inst) return finalsFor(map, inst) ~= nil end
function HPI.RunIsFinal(map, inst, boss)
  local f = finalsFor(map, inst)
  local b = low(boss)
  if not f or not b then return false end
  for _, n in ipairs(f) do if n == b then return true end end
  return false
end


function HPI.RunHash(s)
  local h = 5381
  for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
  return string.format("%04x%04x", math.floor(h / 65536), h % 65536)
end



function HPI.RunId(inst, t, keys)
  inst = type(inst) == "table" and inst or {}
  local list = {}
  for _, k in ipairs(type(keys) == "table" and keys or {}) do if type(k) == "string" then list[#list + 1] = k end end
  table.sort(list)
  local slot = math.floor((num(t) and t or 0) / GR.SLOT)
  local where = num(inst.id) and inst.id > 0 and tostring(inst.id) or (low(inst.name) or "?")
  return (num(inst.id) and inst.id or 0) .. "-" .. slot .. "-" .. HPI.RunHash(where .. "|" .. slot .. "|" .. table.concat(list, ","))
end

function HPI.GroupsInit(db)
  if type(db) ~= "table" then return nil end
  local G = db.groups
  if type(G) ~= "table" then G = {}; db.groups = G end
  G.v = 1
  if type(G.by) ~= "table" then G.by = {} end
  if type(G.runs) ~= "table" then G.runs = {} end
  if type(G.order) ~= "table" then G.order = {} end
  if G.cur ~= nil and type(G.cur) ~= "table" then G.cur = nil end
  if G.rate ~= nil and type(G.rate) ~= "table" then G.rate = nil end
  local n = 0
  for _ in pairs(G.by) do n = n + 1 end
  G.nby = n
  return G
end

local function groups(db)
  if type(db) ~= "table" then return nil end
  if type(db.groups) ~= "table" or type(db.groups.by) ~= "table" then HPI.GroupsInit(db) end
  return db.groups
end


function HPI.RunMemberStats(fights, key)
  local s = { fights = 0, d = 0, h = 0, deaths = 0, roles = {} }
  for _, f in ipairs(type(fights) == "table" and fights or {}) do
    local e = type(f.m) == "table" and f.m[key]
    if type(e) == "table" then
      s.fights = s.fights + 1
      s.d = s.d + (num(e.d) and e.d or 0)
      s.h = s.h + (num(e.h) and e.h or 0)
      if e.x == 1 then s.deaths = s.deaths + 1 end
      if e.r then s.roles[e.r] = (s.roles[e.r] or 0) + 1 end
    end
  end
  local best, bn = nil, 0
  for _, r in ipairs({ "t", "h", "d" }) do if (s.roles[r] or 0) > bn then best, bn = r, s.roles[r] end end
  s.role = best
  if s.fights > 0 then s.dps, s.hps = s.d / s.fights, s.h / s.fights end
  return s
end

local function accrue(cur, now)
  local dt = now - (cur.last or now)
  if dt > GR.STEP_CAP then dt = GR.STEP_CAP end
  if dt > 0 then
    for key in pairs(cur.here or {}) do
      local m = cur.m[key]
      if m then m.sec = (m.sec or 0) + dt end
    end
  end
  cur.last = now
end

local function pruneBy(G)
  while (G.nby or 0) > GR.BY_MAX do
    local oldK, oldT
    for k, b in pairs(G.by) do
      local t = num(b.last) and b.last or 0
      if not oldT or t < oldT then oldK, oldT = k, t end
    end
    if not oldK then break end
    G.by[oldK] = nil
    G.nby = G.nby - 1
  end
end


local function close(G, cur, t1)
  G.cur = nil
  local isRun = cur.inst ~= nil
  local counted = {}
  for key, m in pairs(cur.m or {}) do
    if (m.sec or 0) >= GR.MIN_TOGETHER or m.boss or m.fought then counted[#counted + 1] = key end
  end
  if #counted == 0 then return nil end
  table.sort(counted)
  local outcome
  if isRun then
    if cur.final then outcome = "finished"
    elseif (cur.bosses or 0) == 0 or HPI.RunFinalKnown(cur.map, cur.inst) then outcome = "fell apart"
    else outcome = "ended" end
  end
  local run
  if isRun then
    local id = cur.id or HPI.RunId({ id = cur.map, name = cur.inst }, cur.s0, counted)
    while G.runs[id] do id = id .. "x" end
    run = { id = id, inst = cur.inst, map = cur.map, t0 = cur.t0, t1 = t1, outcome = outcome, bosses = cur.bosses or 0,
      final = cur.final or nil, m = {}, fights = cur.fights or {},
      mine = cur.mine, rateState = cur.rateState, ratePrompted = cur.ratePrompted }
    for _, key in ipairs(counted) do
      local m = cur.m[key]
      local st = HPI.RunMemberStats(run.fights, key)
      run.m[key] = { name = m.name, sur = m.sur, class = m.class, role = st.role, min = math.floor((m.sec or 0) / 60 + 0.5) }
    end
    G.runs[id] = run
    G.order[#G.order + 1] = id
    while #G.order > GR.RUN_MAX do
      local old = table.remove(G.order, 1)
      G.runs[old] = nil
    end
    if type(G.rate) == "table" and G.rate.id == cur.id then G.rate.id = id end
  end
  for _, key in ipairs(counted) do
    local m = cur.m[key]
    local b = G.by[key]
    if not b then b = { n = 0, min = 0 }; G.by[key] = b; G.nby = (G.nby or 0) + 1 end
    b.name, b.sur, b.class = m.name or b.name, m.sur or b.sur, m.class or b.class
    b.n = (b.n or 0) + 1
    b.first = b.first or cur.t0
    b.last = t1
    b.place = cur.inst or cur.zone or b.place
    b.min = (b.min or 0) + math.floor((m.sec or 0) / 60 + 0.5)
    if run then
      b.runs = type(b.runs) == "table" and b.runs or {}
      table.insert(b.runs, 1, run.id)
      while #b.runs > GR.RUNS_PER_PLAYER do table.remove(b.runs) end
      b.nr = (b.nr or 0) + 1
      if outcome == "finished" then b.fin = (b.fin or 0) + 1
      elseif outcome == "fell apart" then b.fell = (b.fell or 0) + 1
      else b.ended = (b.ended or 0) + 1 end
    end
    local st = HPI.RunMemberStats(cur.fights, key)
    if st.fights > 0 then
      b.fights = (b.fights or 0) + st.fights
      b.dps = (b.dps or 0) + st.d
      b.hps = (b.hps or 0) + st.h
      b.deaths = (b.deaths or 0) + st.deaths
      for r, c in pairs(st.roles) do b["r" .. r] = (b["r" .. r] or 0) + c end
    end
  end
  pruneBy(G)
  return { run = run, offer = run ~= nil and (run.bosses or 0) >= 1 and not cur.offered, counted = #counted }
end

local function newCur(w, now)
  local inst = type(w.inst) == "table" and w.inst or nil
  return { t0 = now, s0 = num(w.server) and w.server or now, last = now, here = {}, m = {}, bosses = 0, killed = {},
    fights = {}, inst = inst and (inst.name or "?") or nil, map = inst and num(inst.id) and inst.id or nil,
    zone = w.zone, self = w.self }
end



function HPI.GroupsStep(db, w, now)
  local G = groups(db)
  if not G or not num(now) then return nil end
  w = type(w) == "table" and w or {}
  local closed
  local cur = G.cur
  if cur and now - math.max(cur.last or 0, cur.touch or 0) > GR.STALE then
    closed = close(G, cur, cur.last or now); cur = nil
  end
  if cur then accrue(cur, now) end
  local members = {}
  for _, m in ipairs(type(w.members) == "table" and w.members or {}) do
    if type(m) == "table" and type(m.key) == "string" and m.key ~= w.self then members[#members + 1] = m end
  end
  if not w.grouped or #members == 0 then
    if cur then
      cur.here = {}
      cur.brokeAt = cur.brokeAt or now
      if now - cur.brokeAt >= GR.BREAK_GRACE then closed = close(G, cur, cur.brokeAt) or closed end
    end
    return closed
  end
  local inst = type(w.inst) == "table" and w.inst or nil
  if cur then
    local shared = false
    for _, m in ipairs(members) do if cur.m[m.key] then shared = true; break end end
    if not shared then
      closed = close(G, cur, cur.brokeAt or now) or closed; cur = nil
    elseif inst and (not cur.inst or (cur.map and num(inst.id) and inst.id ~= cur.map) or
      (not cur.map and low(inst.name) ~= low(cur.inst))) then

      closed = close(G, cur, cur.outAt or now) or closed; cur = nil
    elseif not inst and cur.inst then

      cur.outAt = cur.outAt or now
      if now - cur.outAt >= GR.OUT_GRACE then closed = close(G, cur, cur.outAt) or closed; cur = nil end
    else
      cur.outAt = nil
    end
  end
  if not cur then
    cur = newCur(w, now)
    G.cur = cur
  end
  cur.brokeAt = nil
  if not cur.inst then cur.zone = w.zone or cur.zone end
  local here = {}
  for _, m in ipairs(members) do
    here[m.key] = true
    local e = cur.m[m.key]
    if not e then e = { sec = 0 }; cur.m[m.key] = e end
    e.name, e.sur, e.class, e.guid = m.name or e.name, m.sur or e.sur, m.class or e.class, m.guid or e.guid
  end
  cur.here = here
  return closed
end



function HPI.GroupsBoss(db, e, now, server, selfKey)
  local G = groups(db)
  local cur = G and G.cur
  if not cur or not cur.inst or type(e) ~= "table" or not e.success then return nil end
  local k = num(e.id) and e.id or low(e.name)
  if k == nil or cur.killed[k] then return nil end
  cur.killed[k] = true
  cur.bosses = (cur.bosses or 0) + 1
  cur.touch = now
  for key in pairs(cur.here or {}) do if cur.m[key] then cur.m[key].boss = true end end
  if not cur.anchored then
    local keys = {}
    for key in pairs(cur.here or {}) do keys[#keys + 1] = key end
    if type(selfKey) == "string" then keys[#keys + 1] = selfKey end
    cur.id = HPI.RunId({ id = cur.map, name = cur.inst }, num(server) and server or now, keys)
    cur.anchored = true
  end
  cur.pendingBoss = type(e.name) == "string" and e.name or nil
  if HPI.RunIsFinal(cur.map, cur.inst, e.name) then cur.final = true; return "final" end
  return "boss"
end


function HPI.GroupsFight(db, f)
  local G = groups(db)
  local cur = G and G.cur
  if not cur or type(f) ~= "table" or type(f.m) ~= "table" then return false end
  if not f.b and cur.pendingBoss then f.b = cur.pendingBoss end
  cur.pendingBoss = nil
  local n = 0
  for _ in pairs(cur.here or {}) do n = n + 1 end
  if n > 5 and not f.b then return false end
  for key in pairs(f.m) do if cur.m[key] then cur.m[key].fought = true end end
  cur.fights[#cur.fights + 1] = f
  if #cur.fights > GR.FIGHT_MAX then
    local drop = 1
    for i, x in ipairs(cur.fights) do if not x.b then drop = i; break end end
    table.remove(cur.fights, drop)
  end
  return true
end


function HPI.RunView(db, id)
  local G = groups(db)
  if not G or id == nil then return nil end
  if G.runs[id] then return G.runs[id] end
  local cur = G.cur
  if cur and cur.id == id then
    local m = {}
    for key, e in pairs(cur.m) do
      local st = HPI.RunMemberStats(cur.fights, key)
      m[key] = { name = e.name, sur = e.sur, class = e.class, role = st.role, min = math.floor((e.sec or 0) / 60 + 0.5) }
    end
    return { id = cur.id, inst = cur.inst, map = cur.map, t0 = cur.t0, outcome = cur.final and "finished" or nil,
      bosses = cur.bosses, m = m, fights = cur.fights, live = true }
  end
  return nil
end


function HPI.GroupRecent(db, n)
  local G = groups(db)
  local out, seen = {}, {}
  if not G then return out end
  if G.cur then
    for key, e in pairs(G.cur.m) do
      if (G.cur.here or {})[key] then
        seen[key] = true
        local b = G.by[key] or {}
        out[#out + 1] = { key = key, name = e.name, sur = e.sur, class = e.class, last = G.cur.last, n = b.n or 0,
          place = G.cur.inst or G.cur.zone, now = true }
      end
    end
  end
  for key, b in pairs(G.by) do
    if not seen[key] then
      out[#out + 1] = { key = key, name = b.name, sur = b.sur, class = b.class, last = b.last, n = b.n, place = b.place }
    end
  end
  table.sort(out, function(a, b)
    if (a.now or false) ~= (b.now or false) then return a.now == true end
    if (a.last or 0) ~= (b.last or 0) then return (a.last or 0) > (b.last or 0) end
    return a.key < b.key
  end)
  while #out > (num(n) and n or 20) do table.remove(out) end
  return out
end

local ROLE_WORD = { t = "tank", h = "healer", d = "damage" }
HPI.ROLE_WORD = ROLE_WORD


function HPI.GroupRunLine(run, key)
  if type(run) ~= "table" then return "" end
  local s = HPI.DayText(run.t0) .. " " .. tostring(run.inst or "?") .. ", " .. tostring(run.outcome or "in progress")
  local st = HPI.RunMemberStats(run.fights, key)
  if st.fights > 0 then
    if st.role == "h" then s = s .. ", " .. HPI.Thousands(math.floor(st.hps + 0.5)) .. " healing per second"
    else s = s .. ", " .. HPI.Thousands(math.floor(st.dps + 0.5)) .. " damage per second" end
    s = s .. ", " .. st.deaths .. (st.deaths == 1 and " death" or " deaths")
  end
  local v = HPI.VoteGet and HPI.db and HPI.VoteGet(HPI.db, run.id, key)
  if v then s = s .. ", " .. v .. (v == 1 and " star" or " stars") end
  return s
end


function HPI.GroupSelfKey()
  local forms = HPI.OwnKeys and HPI.OwnKeys() or {}
  return forms[2] or forms[1]
end


local function serverNow()
  if HPI.ServerNow then return HPI.ServerNow() end
  return HPI.Now()
end


function HPI.GroupsWorld()
  local w = { grouped = false, members = {}, self = HPI.GroupSelfKey(), server = serverNow() }
  w.zone = HPI.Plain(HPI.Safe(GetRealZoneText), "string")
  local name, itype, _, _, _, _, _, id = HPI.Safe(GetInstanceInfo)
  if (itype == "party" or itype == "raid") and type(name) == "string" and name ~= "" then
    w.inst = { id = num(id) and id or nil, name = name, kind = itype }
  end
  if HPI.Safe(IsInGroup) ~= true then return w end
  w.grouped = true
  local raid = HPI.Safe(IsInRaid) == true
  local units = {}
  if raid then for i = 1, 40 do units[#units + 1] = "raid" .. i end
  else for i = 1, 4 do units[#units + 1] = "party" .. i end end
  for _, u in ipairs(units) do
    if HPI.Safe(UnitExists, u) then
      local id2 = HPI.Identity(u)
      if id2 and id2.key then
        w.members[#w.members + 1] = { key = id2.key, name = id2.name, sur = id2.sur, class = id2.class, guid = id2.guid }
      end
    end
  end
  return w
end

local function afterClose(closed)
  if type(closed) == "table" and closed.run then
    HPI.Probe("groupRuns", (tonumber(HPI.db.probes.groupRuns) or 0) + 1, true)
    if closed.offer and HPI.RateOffer then pcall(HPI.RateOffer, closed.run.id, true) end
  end
  if closed and HPI.BoardRefresh then pcall(HPI.BoardRefresh) end
end

function HPI.GroupsTick()
  if not HPI.db then return end
  local ok, closed = pcall(HPI.GroupsStep, HPI.db, HPI.GroupsWorld(), HPI.Now())
  if ok then afterClose(closed) else HPI.hookErrors = HPI.hookErrors or {}; HPI.hookErrors.GroupsTick = tostring(closed) end
end

function HPI.GroupsOnEncounter(id, name, _, _, success)
  if not HPI.db then return end
  if HPI.IsSecret(id) or HPI.IsSecret(name) or HPI.IsSecret(success) then return end
  HPI.Probe("encounterEnd", "yes", true)
  HPI.GroupsTick()
  local ok = success == 1 or success == true
  local r = HPI.GroupsBoss(HPI.db, { id = HPI.Plain(id, "number"), name = HPI.Plain(name, "string"), success = ok },
    HPI.Now(), serverNow(), HPI.GroupSelfKey())
  if r == "final" and HPI.RateOffer then
    local cur = HPI.db.groups.cur
    if cur then cur.offered = true; pcall(HPI.RateOffer, cur.id) end
  end
end


local rosterPending = false
local function onRoster()
  if HPI.GroupsWake then HPI.GroupsWake() end
  if HPI.Safe(IsInRaid) ~= true then HPI.GroupsTick(); return end
  if rosterPending then return end
  rosterPending = true
  HPI.After(1, function() rosterPending = false; HPI.GroupsTick() end)
end

local evf
local handlers = {
  GROUP_ROSTER_UPDATE = onRoster,
  ZONE_CHANGED_NEW_AREA = function() HPI.GroupsTick(); HPI.GroupsWake() end,
  PLAYER_ENTERING_WORLD = function() HPI.GroupsTick(); HPI.GroupsWake() end,
  ENCOUNTER_END = function(...) HPI.GroupsOnEncounter(...) end,

  BOSS_KILL = function(id, name) HPI.GroupsOnEncounter(id, name, nil, nil, 1) end,
  PLAYER_REGEN_ENABLED = function()
    if HPI.MeterAfterCombat then pcall(HPI.MeterAfterCombat) end
    if HPI.RateAfterCombat then pcall(HPI.RateAfterCombat) end
  end,
  CHAT_MSG_CHANNEL = function(...) if HPI.VetOnChat then HPI.VetOnChat("channel", ...) end end,
  CHAT_MSG_WHISPER = function(...) if HPI.VetOnChat then HPI.VetOnChat("whisper", ...) end end,
  CHAT_MSG_SAY = function(...) if HPI.VetOnChat then HPI.VetOnChat("say", ...) end end,
  CHAT_MSG_YELL = function(...) if HPI.VetOnChat then HPI.VetOnChat("yell", ...) end end,
}


function HPI.GroupsStart()
  if not HPI.db then return end
  HPI.GroupsInit(HPI.db)
  if HPI.MeterApi then HPI.Probe("meterApi", HPI.MeterApi() and "yes" or "no", true) end
  if not evf and CreateFrame then
    evf = CreateFrame("Frame")
    HPI.PerfFrame(evf, "Groups")
    evf:SetScript("OnEvent", function(_, event, ...)
      local h = handlers[event]
      if not h then return end
      local ok, err = pcall(h, ...)
      if not ok then HPI.hookErrors = HPI.hookErrors or {}; HPI.hookErrors["groups:" .. event] = tostring(err) end
    end)
    for e in pairs(handlers) do pcall(evf.RegisterEvent, evf, e) end
  end
  HPI.GroupsTick()
  HPI.GroupsWake()
end



function HPI.GroupsBusy()
  if HPI.Safe(IsInGroup) == true then return true end
  local g = HPI.db and HPI.db.groups
  return type(g) == "table" and g.cur ~= nil
end
function HPI.GroupsWake()
  if HPI.groupsTicker or not (C_Timer and C_Timer.NewTicker) then return end
  if not HPI.GroupsBusy() then return end
  HPI.groupsTicker = HPI.PerfTicker("Groups", GR.TICK, function()
    HPI.GroupsTick()
    if not HPI.GroupsBusy() and HPI.groupsTicker then
      pcall(HPI.groupsTicker.Cancel, HPI.groupsTicker)
      HPI.groupsTicker = nil
    end
  end)
end
