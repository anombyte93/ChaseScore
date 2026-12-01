

local ADDON, HPI = ...

local function layerCall(where, fn, ...)
  local ok, value = pcall(fn, ...)
  if not ok and HPI.CaptureError then pcall(HPI.CaptureError, where, value) end
  return ok, value
end

local MAX_ROWS = 20


local DEBOUNCE = 60

local function zone()
  local z = HPI.Plain(HPI.Safe(GetRealZoneText), "string")
  local s = HPI.Plain(HPI.Safe(GetSubZoneText), "string")
  return z, (s ~= "" and s or nil)
end






function HPI.AddSighting(p, how, level)
  local now = HPI.Now()
  local z, sub = zone()
  p.seen = p.seen or {}
  local top = p.seen[1]
  local gap = tonumber(HPI.db.settings.seenGap) or 600
  local cur = HPI.LayerFor and HPI.LayerFor(z, now) or nil
  local visit = cur and cur.since or nil
  if top and top.zone == z and top.lv == visit and (now - (top.t or 0)) < gap then
    if (now - (p.last or 0)) >= DEBOUNCE or p.count == 0 then p.count = (p.count or 0) + 1 end
    p.last = now
    if type(level) == "number" then top.level = level end
    if sub then top.sub = sub end
    return
  end
  local row = { t = now, zone = z, sub = sub, how = how, level = level, lid = cur and cur.id or nil, lv = visit }
  table.insert(p.seen, 1, row)
  while #p.seen > MAX_ROWS do table.remove(p.seen) end
  if cur and HPI.LayerNoteRow then HPI.LayerNoteRow(cur, row, now) end
  p.count = (p.count or 0) + 1
  p.last = now
end


function HPI.Sight(unit, how)
  if not HPI.db then return nil end
  local id = HPI.Identity(unit)
  if not id then return nil end
  if how == "nameplate" and id.levelSecret then HPI.Probe("levelSecretOnPlate", true) end
  local g, rank = HPI.Safe(GetGuildInfo, unit)
  if type(g) == "string" and g ~= "" then id.guild, id.guildRank = g, HPI.Plain(rank, "string") end
  local p, key = HPI.Touch(id)
  if not p then return nil end
  HPI.UpdateRelations(p, unit, id.guid)
  HPI.AddSighting(p, how, id.level)
  return p, key
end


function HPI.SightGUID(guid, how)
  if not HPI.db or type(guid) ~= "string" or HPI.IsSecret(guid) then return nil end
  if guid:sub(1, 7) ~= "Player-" or guid == HPI.PlayerGUID() then return nil end
  local _, class, _, _, _, name, realm = HPI.Safe(GetPlayerInfoByGUID, guid)
  local key = HPI.KeyForGUID(guid)
  if type(name) ~= "string" or name == "" then
    if not key then return nil end
    local p = HPI.db.players[key]
    HPI.AddSighting(p, how, nil)
    return p, key
  end


  local k2, sur, real = HPI.NameParts(name, HPI.Plain(realm, "string"))
  local id = { name = name, sur = sur, realm = real, guid = guid, key = key or k2, class = HPI.Plain(class, "string") }
  if key then id.sur, id.realm = nil, nil end
  if not id.key then return nil end
  local p, k = HPI.Touch(id)
  if not p then return nil end
  HPI.AddSighting(p, how, nil)
  return p, k
end






function HPI.SeenWhere(p)
  local s = type(p) == "table" and type(p.seen) == "table" and p.seen[1]
  if type(s) ~= "table" or type(s.zone) ~= "string" or s.zone == "" then return nil end
  local t = type(s.t) == "number" and s.t or nil
  if type(p.last) == "number" and (not t or p.last > t) then t = p.last end
  local sub = type(s.sub) == "string" and s.sub ~= "" and s.sub ~= s.zone and s.sub or nil
  return s.zone, sub, t, HPI.LayerOfRow and HPI.LayerOfRow(s) or nil
end

local function ago(sec)
  if HPI.AgoWords then return HPI.AgoWords(sec) end
  if type(sec) ~= "number" or sec < 0 then sec = 0 end
  if sec < 3600 then return math.max(1, math.floor(sec / 60)) .. " min ago" end
  if sec < 86400 then return math.floor(sec / 3600) .. " h ago" end
  local d = math.floor(sec / 86400)
  return d .. (d == 1 and " day ago" or " days ago")
end









function HPI.LastSeen(p)
  if type(p) ~= "table" then return nil end
  local best
  local z, sub, t, layer = HPI.SeenWhere(p)
  if z then best = { zone = z, sub = sub, t = t, layer = layer } end
  local b = p.seenBy
  if type(b) == "table" and type(b.zone) == "string" and b.zone ~= "" and type(b.by) == "string" and b.by ~= "" and
    type(b.t) == "number" and (not best or not best.t or b.t > best.t) then
    best = { zone = b.zone, sub = type(b.sub) == "string" and b.sub ~= "" and b.sub ~= b.zone and b.sub or nil, t = b.t,
      by = b.by, layer = HPI.LayerKey and HPI.LayerKey(b.layer) or nil }
  end
  if best then return best end
  if (p.src == "sync") and type(p.by) == "string" and p.by ~= "" then
    local it = type(p.inspect) == "table" and tonumber(p.inspect.t) or nil
    return { t = it or (type(p.last) == "number" and p.last or nil), by = p.by }
  end
  return nil
end




function HPI.LastSeenAtText(zone, sub, t, now, layer)
  local known = type(zone) == "string" and zone ~= ""
  local s = "Last seen at " .. (known and zone or "an unknown zone")
  if known and type(sub) == "string" and sub ~= "" and sub ~= zone then s = s .. ", " .. sub end
  local lt = HPI.LayerLabel and HPI.LayerLabel(layer) or nil
  if lt then s = s .. ", layer " .. lt end
  if type(t) == "number" and type(now) == "number" then s = s .. ", " .. ago(now - t) end
  return s
end


function HPI.LastSeenByText(by)
  if type(by) ~= "string" or by == "" then return "Last seen by you" end
  local n = HPI.SenderName and HPI.SenderName(by) or nil
  return "Last seen by " .. (type(n) == "string" and n ~= "" and n or by)
end


function HPI.SeenWhereText(zone, sub, t, now)
  if type(zone) ~= "string" or zone == "" then return nil end
  return HPI.LastSeenAtText(zone, sub, t, now)
end






























local LY = { KEEP_RELOAD = 120, STATS_MAX = 300, DAYS_MAX = 14, KNOWN_TTL = 3600,
  STALE_FOR = 10, SHARD_QUIET = 3, BORDER_QUIET = 15, LOGIN_BORDER = 10, VOTES = 5, POLL_FOR = 240, PRIVATE_BUILD = 71037,
  PERTH = 8 * 3600, BAND_SHARE = 0.75, BAND_MIN = 3, REGION_MIN = 6, REGION_DAYS = 3, REGION_SHARE = 0.75,
  REGION_MARGIN = 0.15, BASE_MIN = 30, LAYER_MIN = 8, LAYER_DAYS = 2, LAYER_OF = 0.6 }
HPI.LAYER = LY
LY.NEAR = { "softinteract", "softfriend", "softenemy", "npc", "focus" }
LY.RESCAN = { 2, 5, 12 }



LY.REGIONS = { { key = "oceanic", from = 16, to = 24 }, { key = "the Americas", from = 7, to = 16 },
  { key = "Europe", from = 1, to = 7 } }


function HPI.LayerNum(v)
  if type(v) == "number" and v == v and v >= 1 and v < 1e7 and v == math.floor(v) then return v end
  return nil
end

function HPI.LayerId(v)
  if type(v) == "string" and #v <= 24 and string.match(v, "^%d+%-%d+$") then return v end
  return nil
end

function HPI.LayerKey(v) return HPI.LayerId(v) or HPI.LayerNum(v) end

function HPI.LayerOfRow(r)
  if type(r) ~= "table" then return nil end
  return HPI.LayerId(r.lid) or HPI.LayerNum(r.layer)
end

function HPI.LayerLabel(v)
  local id = HPI.LayerId(v)
  if id then return id end
  local n = HPI.LayerNum(v)
  if n then return n .. " (old count)" end
  return nil
end
local function perthHour(t) return math.floor(((t + LY.PERTH) % 86400) / 3600) end
local function perthDay(t) return math.floor((t + LY.PERTH) / 86400) end
HPI.PerthHour, HPI.PerthDay = perthHour, perthDay




function HPI.LayerInfo(db)
  db = db or HPI.db
  if type(db) ~= "table" then return nil end
  local li = db.layerInfo
  if type(li) ~= "table" then li = {}; db.layerInfo = li end
  if type(li.stats) ~= "table" then li.stats = {} end
  if type(li.known) ~= "table" then li.known = {} end
  if li.cur ~= nil and (type(li.cur) ~= "table" or (li.cur.id ~= nil and not HPI.LayerId(li.cur.id))) then li.cur = nil end
  return li
end


local run = { rows = {}, votes = {}, voted = {} }

local R = { shardAt = -1000, borderAt = -1000, loginAt = -1000, shardSeen = {}, borderSeen = {}, stale = nil }
HPI.LayerReader = R
local function runReset() run = { rows = {}, votes = {}, voted = {} } end
local function clock() return HPI.Safe(GetTime) or 0 end

local function prune(li)
  local keys = {}
  for k in pairs(li.stats) do keys[#keys + 1] = k end
  if #keys > LY.STATS_MAX then
    table.sort(keys, function(a, b) return (li.stats[a].last or 0) > (li.stats[b].last or 0) end)
    for i = LY.STATS_MAX + 1, #keys do li.stats[keys[i]] = nil end
  end
  local now = HPI.Now()
  for id, k in pairs(li.known) do
    if type(k) ~= "table" or now - (tonumber(k.last) or 0) > LY.KNOWN_TTL then li.known[id] = nil end
  end
end


function HPI.LayerBegin(why, now, z, db)
  local li = HPI.LayerInfo(db)
  if not li then return nil end
  runReset()
  if type(z) ~= "string" or z == "" then li.cur = nil; return nil end
  li.cur = { zone = z, since = now, at = now, why = why }
  prune(li)
  return li.cur
end

local function inInstance() return HPI.Safe(IsInInstance) == true end
local function zoneNow() return (zone()) end



function HPI.LayerFor(z, now)
  if not HPI.db or type(z) ~= "string" or z == "" or inInstance() then return nil end
  local li = HPI.LayerInfo()
  local cur = li.cur
  if not cur or cur.zone ~= z then cur = HPI.LayerBegin(cur and "zone" or "first", now, z) end
  if HPI.LayerFromLayerSwap then HPI.LayerFromLayerSwap(cur) end
  return cur
end

local function statsOf(li, key, z)
  local s = li.stats[key]
  if type(s) ~= "table" then s = { zone = z, n = 0, h = {}, dl = {} }; li.stats[key] = s end
  s.h = type(s.h) == "table" and s.h or {}
  s.dl = type(s.dl) == "table" and s.dl or {}
  return s
end
local function addDay(dl, d)
  for _, x in ipairs(dl) do if x == d then return end end
  dl[#dl + 1] = d
  table.sort(dl)
  while #dl > LY.DAYS_MAX do table.remove(dl, 1) end
end
local function count(li, key, z, t)
  local s = statsOf(li, key, z)
  s.n = s.n + 1
  s.first = s.first and math.min(s.first, t) or t
  s.last = math.max(s.last or 0, t)
  local h = perthHour(t) + 1
  s.h[h] = (s.h[h] or 0) + 1
  addDay(s.dl, perthDay(t))
end
local function merge(li, from, to)
  local a, b = li.stats[from], li.stats[to]
  if type(a) ~= "table" then return end
  if type(b) ~= "table" then li.stats[to] = a; li.stats[from] = nil; return end
  b.n = (b.n or 0) + (a.n or 0)
  for h = 1, 24 do
    local x = type(a.h) == "table" and a.h[h] or nil
    if x then b.h[h] = (b.h[h] or 0) + x end
  end
  if a.first then b.first = b.first and math.min(b.first, a.first) or a.first end
  b.last = math.max(b.last or 0, a.last or 0)
  for _, d in ipairs(type(a.dl) == "table" and a.dl or {}) do addDay(b.dl, d) end
  li.stats[from] = nil
end


function HPI.LayerNoteRow(cur, row, now)
  local li = HPI.LayerInfo()
  if not li or li.cur ~= cur then return end
  cur.at = now
  run.rows[#run.rows + 1] = row
  if HPI.LayerId(row.lid) then count(li, row.lid, cur.zone, row.t or now) end
end


function HPI.LayerSetId(id, src)
  id = HPI.LayerId(id)
  local li = HPI.db and HPI.LayerInfo()
  local cur = li and li.cur
  if not id or not cur or cur.id == id then return end
  local old = cur.id
  cur.id, cur.src = id, src
  li.known[id] = { zone = cur.zone, last = HPI.Now() }
  if old then merge(li, old, id) end
  for _, r in ipairs(run.rows) do
    if r.lid == nil then r.lid = id; count(li, id, cur.zone, r.t or HPI.Now())
    elseif r.lid == old then r.lid = id end
  end
end



function HPI.LayerCanon(id, z)
  local li = HPI.LayerInfo()
  if not li or li.known[id] then return id end
  local key = string.match(id, "^(%d+)%-")
  local now = HPI.Now()
  for other, k in pairs(li.known) do
    if type(k) == "table" and k.zone == z and now - (tonumber(k.last) or 0) <= LY.KNOWN_TTL and
      string.match(other, "^(%d+)%-") == key then return other end
  end
  return id
end


local private
function HPI.LayerPrivate()
  if private == nil then
    local _, build = HPI.Safe(GetBuildInfo)
    private = (tonumber(build) or 0) >= LY.PRIVATE_BUILD
  end
  return private
end

local function guidOf(unit) return HPI.Plain(HPI.Safe(UnitGUID, unit), "string") end


function HPI.LayerObserve(unit, given)
  local li = HPI.db and HPI.LayerInfo()
  local cur = li and li.cur
  if not cur or inInstance() then return end
  local guid = given or (unit and guidOf(unit))
  if type(guid) ~= "string" then return end
  local kind, server, zuid = string.match(guid, "^(%a+)%-%d+%-(%d+)%-%d+%-(%d+)%-")
  if (kind ~= "Creature" and kind ~= "Vehicle") or not server then return end
  if not given and unit and HPI.Safe(UnitPlayerControlled, unit) == true then return end
  local t = clock()
  local st = R.stale
  if st and t < st.untilAt and st.guid[guid] then return end
  if cur.id and (HPI.LayerPrivate() or cur.src == "LayerSwap") then
    li.known[cur.id] = li.known[cur.id] or { zone = cur.zone }
    li.known[cur.id].last = HPI.Now()
    return
  end
  local id = server .. "-" .. zuid
  local sinceShard = t - R.shardAt
  local calm = (sinceShard >= LY.STALE_FOR or (sinceShard >= LY.SHARD_QUIET and not R.shardSeen[guid]))
    and t - R.borderAt >= LY.BORDER_QUIET and not R.borderSeen[guid]
  if run.voted[guid] then
    if not cur.id and calm then HPI.LayerSetId(HPI.LayerCanon(id, cur.zone), "read") end
    return
  end
  run.voted[guid] = true
  run.votes[#run.votes + 1] = id
  if #run.votes > LY.VOTES then table.remove(run.votes, 1) end
  local n = 0
  for _, v in ipairs(run.votes) do if string.match(v, "^(%d+)%-") == server then n = n + 1 end end
  if not cur.id then
    if n >= (calm and 1 or 2) then HPI.LayerSetId(HPI.LayerCanon(id, cur.zone), "read") end
  elseif cur.id ~= id and n >= 3 then
    HPI.LayerSetId(HPI.LayerCanon(id, cur.zone), "read")
  end
end


function HPI.LayerScan(noMouse)
  for i = 1, 40 do
    local u = "nameplate" .. i
    if HPI.Safe(UnitExists, u) == true then HPI.LayerObserve(u) end
  end
  HPI.LayerObserve("target")
  if not noMouse then HPI.LayerObserve("mouseover") end
  for _, u in ipairs(LY.NEAR) do HPI.LayerObserve(u) end
end

local function inView()
  local set = {}
  for guid in pairs(run.voted) do set[guid] = true end
  for i = 1, 40 do local g = guidOf("nameplate" .. i); if g then set[g] = true end end
  for _, u in ipairs({ "target", "mouseover" }) do local g = guidOf(u); if g then set[g] = true end end
  return set
end


function HPI.LayerSwapCurrent(cur)
  local db = rawget(_G, "LayerSwapDB")
  local ls = type(db) == "table" and db.layers
  if type(ls) ~= "table" or type(cur) ~= "table" then return nil end
  local best, bestAt, bestFirst
  for id, l in pairs(ls) do
    if type(l) == "table" and HPI.LayerId(id) and l.zone == cur.zone and type(l.last) == "number" and
      l.last >= (cur.since or 0) then
      local f = tonumber(l.first) or 0
      if not bestAt or l.last > bestAt or (l.last == bestAt and f > bestFirst) then best, bestAt, bestFirst = id, l.last, f end
    end
  end
  return best, best and ls[best].n or nil
end

function HPI.LayerSwapNumber(cur)
  local _, n = HPI.LayerSwapCurrent(cur)
  return n
end
function HPI.LayerFromLayerSwap(cur)
  local id = HPI.LayerSwapCurrent(cur)
  if id and id ~= cur.id then HPI.LayerSetId(id, "LayerSwap") end
end


function HPI.LayerEvent(ev, a1, a2)
  if not HPI.db then return end
  local now, t = HPI.Now(), clock()
  local li = HPI.LayerInfo()
  if ev == "PLAYER_LOGOUT" then
    if li.cur then li.cur.at = now end
    return
  end
  local z = zoneNow()
  local cur = li.cur
  if ev == "SHARD_TRANSFER" then
    R.shardSeen = inView()
    R.stale = cur and cur.id and { untilAt = t + LY.STALE_FOR, guid = R.shardSeen } or nil
    R.shardAt = t
  elseif ev == "ZONE_CHANGED_NEW_AREA" then
    local seen = {}
    for i = 1, 40 do local g = guidOf("nameplate" .. i); if g then seen[g] = true end end
    for _, u in ipairs({ "target", "mouseover" }) do local g = guidOf(u); if g then seen[g] = true end end
    R.borderSeen = seen
    if t - R.loginAt >= LY.LOGIN_BORDER then R.borderAt = t end
  elseif ev == "PLAYER_ENTERING_WORLD" and a1 == true then
    R.loginAt = t
  end
  if inInstance() then
    if cur then runReset() end
    li.cur = nil
    return
  end
  if ev == "PLAYER_ENTERING_WORLD" then
    local keep = cur and cur.zone == z and cur.id and
      ((a2 == true and now - (cur.at or 0) <= LY.KEEP_RELOAD) or (a1 ~= true and a2 ~= true))
    if keep then cur.at = now
    else HPI.LayerBegin(a1 == true and "login" or (a2 == true and "reload" or "loading"), now, z) end
  else
    HPI.LayerBegin(ev == "SHARD_TRANSFER" and "move" or "zone", now, z)
  end
  R.pollFrom = t
  if ev ~= "ZONE_CHANGED_NEW_AREA" and C_Timer and C_Timer.After then
    for _, s in ipairs(LY.RESCAN) do
      HPI.PerfAfter("Seen", s, function() if clock() - R.borderAt >= LY.BORDER_QUIET then layerCall("layer scan", HPI.LayerScan) end end)
    end
  end
end


function HPI.LayerPoll()
  local li = HPI.db and HPI.LayerInfo()
  local cur = li and li.cur
  if not cur then return end
  HPI.LayerFromLayerSwap(cur)
  if cur.id or inInstance() then return end
  local t = clock()
  if t - (R.pollFrom or R.loginAt) > LY.POLL_FOR or t - R.borderAt < LY.BORDER_QUIET then return end
  HPI.LayerScan(true)
end



local layerTicker, layerRate
function HPI.LayerPollWant()
  local li = HPI.db and HPI.LayerInfo()
  local cur = li and li.cur
  if not cur then return (clock() - R.loginAt <= LY.POLL_FOR or R.loginAt < 0) and "fast" or nil end
  if not cur.id and not inInstance() then
    local t = clock()
    if t - (R.pollFrom or R.loginAt) <= LY.POLL_FOR then return "fast" end
  end
  if type(rawget(_G, "LayerSwapDB")) == "table" then return "slow" end
  return nil
end
local function layerTick()
  layerCall("layer poll", HPI.LayerPoll)
  local ok, want = layerCall("layer poll choice", HPI.LayerPollWant)
  if ok and want ~= layerRate then HPI.LayerWake(want or false) end
end

function HPI.LayerWake(want)
  if want == nil then
    local ok, w = pcall(HPI.LayerPollWant)
    want = ok and w or false
  end
  if want == layerRate and (layerTicker or not want) then return end
  if layerTicker then pcall(layerTicker.Cancel, layerTicker) end
  layerTicker, layerRate = nil, want or nil
  if want and C_Timer and C_Timer.NewTicker then
    layerTicker = HPI.PerfTicker(want == "fast" and "Seen:layer" or "Seen:layerswap", want == "fast" and 1 or 5, layerTick)
  end
end

local UNIT_EVENTS = { PLAYER_TARGET_CHANGED = "target", UPDATE_MOUSEOVER_UNIT = "mouseover" }
local NEAR_EVENTS = { PLAYER_SOFT_INTERACT_CHANGED = true, PLAYER_SOFT_FRIEND_CHANGED = true,
  PLAYER_SOFT_ENEMY_CHANGED = true, PLAYER_FOCUS_CHANGED = true, GOSSIP_SHOW = true, MERCHANT_SHOW = true,
  QUEST_GREETING = true, QUEST_DETAIL = true }
local CHAT_EVENTS = { CHAT_MSG_MONSTER_SAY = true, CHAT_MSG_MONSTER_YELL = true, CHAT_MSG_MONSTER_EMOTE = true }
function HPI.LayerOnEvent(ev, ...)
  if ev == "NAME_PLATE_UNIT_ADDED" then
    local u = ...
    if type(u) == "string" and clock() - R.borderAt >= LY.BORDER_QUIET then HPI.LayerObserve(u) end
  elseif UNIT_EVENTS[ev] then HPI.LayerObserve(UNIT_EVENTS[ev])
  elseif NEAR_EVENTS[ev] then
    if clock() - R.borderAt >= LY.BORDER_QUIET then for _, u in ipairs(LY.NEAR) do HPI.LayerObserve(u) end end
  elseif CHAT_EVENTS[ev] then
    local g = select(12, ...)
    if type(g) == "string" and not HPI.IsSecret(g) and clock() - R.borderAt >= LY.BORDER_QUIET then
      HPI.LayerObserve(nil, g)
    end
  else HPI.LayerEvent(ev, ...); HPI.LayerWake() end
end

if type(CreateFrame) == "function" and HPI.IsForever and HPI.IsForever() then
  local lf = CreateFrame("Frame")
  for _, e in ipairs({ "SHARD_TRANSFER", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT",
    "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_SOFT_INTERACT_CHANGED",
    "PLAYER_SOFT_FRIEND_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED", "PLAYER_FOCUS_CHANGED", "GOSSIP_SHOW", "MERCHANT_SHOW",
    "QUEST_GREETING", "QUEST_DETAIL", "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_EMOTE" }) do
    pcall(lf.RegisterEvent, lf, e)
  end
  HPI.PerfFrame(lf, "Seen")
  lf:SetScript("OnEvent", function(_, ev, ...) pcall(HPI.LayerOnEvent, ev, ...) end)
  HPI.LayerWake("fast")
end


function HPI.LayerNow()
  local li = HPI.db and HPI.LayerInfo()
  local cur = li and li.cur
  if not cur or inInstance() or cur.zone ~= zoneNow() then return nil end
  return cur.id, cur
end


local function countIn(h, from, to)
  local c = 0
  for x = from, to - 1 do c = c + (h[x % 24 + 1] or 0) end
  return c
end

local function bestRegion(h, n)
  if n <= 0 then return nil end
  local best, bs, bc
  for _, r in ipairs(LY.REGIONS) do
    local c = countIn(h, r.from, r.to)
    if not best or c > bc then best, bs, bc = r, c / n, c end
  end
  return best, bs, bc
end

function HPI.LayerBaseline(db)
  local li = HPI.LayerInfo(db)
  local h, n = {}, 0
  for _, s in pairs(li and li.stats or {}) do
    if type(s) == "table" and type(s.h) == "table" then
      for x = 1, 24 do local c = tonumber(s.h[x]) or 0; h[x] = (h[x] or 0) + c; n = n + c end
    end
  end
  return h, n
end
local function decide(h, n, days, minN, minDays, db)
  local r, share, c = bestRegion(h, n)
  if not r or n < minN or days < minDays then return nil, "few", r, share, c end
  if share < LY.REGION_SHARE then return nil, "spread", r, share, c end
  local bh, bn = HPI.LayerBaseline(db)
  if bn < LY.BASE_MIN then return nil, "base", r, share, c end
  local base = countIn(bh, r.from, r.to) / bn
  if share - base < LY.REGION_MARGIN then return nil, "same", r, share, c end
  return r.key, "ok", r, share, c
end



function HPI.LayerTag(db, n)
  local li = HPI.LayerInfo(db)
  local s = li and HPI.LayerKey(n) and li.stats[n]
  if type(s) ~= "table" or type(s.h) ~= "table" then return nil end
  local tag = decide(s.h, tonumber(s.n) or 0, type(s.dl) == "table" and #s.dl or 0, LY.LAYER_MIN, LY.LAYER_DAYS, db)
  return tag
end



function HPI.SeenTrend(p, db)
  local rows = type(p) == "table" and type(p.seen) == "table" and p.seen or {}
  local h, n, dayset, days, byLayer = {}, 0, {}, 0, {}
  for _, r in ipairs(rows) do
    local t = type(r) == "table" and tonumber(r.t)
    if t then
      n = n + 1
      local x = perthHour(t) + 1
      h[x] = (h[x] or 0) + 1
      local d = perthDay(t)
      if not dayset[d] then dayset[d] = true; days = days + 1 end
      local L = HPI.LayerOfRow(r)
      if L then byLayer[L] = (byLayer[L] or 0) + 1 end
    end
  end
  local tr = { n = n, days = days }
  if n >= LY.BAND_MIN then
    local need = math.ceil(LY.BAND_SHARE * n)
    for w = 1, 24 do
      local bestS, bestC
      for s0 = 0, 23 do
        local c = countIn(h, s0, s0 + w)
        if c >= need and (not bestC or c > bestC) then bestS, bestC = s0, c end
      end
      if bestS then tr.from, tr.to, tr.inBand = bestS, bestS + w, bestC; break end
    end
  end
  local region, why, r, share, c = decide(h, n, days, LY.REGION_MIN, LY.REGION_DAYS, db)
  tr.region, tr.why, tr.share, tr.rn, tr.near = region, why, share, c, r and r.key or nil
  local topL, topC = nil, 0
  for L, k in pairs(byLayer) do
    if k > topC or (k == topC and topL and tostring(L) > tostring(topL)) then topL, topC = L, k end
  end
  if topL and n > 0 and topC / n >= LY.LAYER_OF then tr.layer, tr.layerTag = topL, HPI.LayerTag(db, topL) end
  return tr
end

local function hh(x) return string.format("%02d:00", x % 24) end

function HPI.SeenTrendLines(tr)
  if type(tr) ~= "table" or (tr.n or 0) == 0 then
    return "Play time: no sightings of your own yet", "Region: not enough data"
  end
  local ev = "from " .. tr.n .. (tr.n == 1 and " sighting" or " sightings") .. ", " .. tr.days ..
    (tr.days == 1 and " day" or " days")
  local a
  if tr.from then
    a = (tr.to - tr.from >= 24 and "Seen at all hours" or ("Usually on " .. hh(tr.from) .. "-" .. hh(tr.to) .. " Perth"))
      .. " (" .. ev .. ")"
  else a = "Play time: not enough data (" .. ev .. ")" end
  local b
  if tr.region then
    b = "Region: likely " .. tr.region .. " (" .. tr.rn .. " of " .. tr.n .. " in its evening)"
  elseif tr.why == "same" then b = "Region: not enough data (you play at those hours too)"
  else b = "Region: not enough data" end
  if tr.layer and tr.layerTag then
    b = b .. "; mostly on layer " .. HPI.LayerLabel(tr.layer) .. " (" .. HPI.LayerTagWords(tr.layerTag) .. ")"
  end
  return a, b
end

function HPI.LayerTagWords(tag)
  if tag == "oceanic" then return "an oceanic layer" end
  if tag == "the Americas" then return "an Americas layer" end
  if tag == "Europe" then return "a European layer" end
  return "a layer"
end


function HPI.SeenTrendLine(tr)
  if type(tr) ~= "table" or (tr.n or 0) == 0 then return "Region: not enough data" end
  local band = tr.from and (tr.to - tr.from >= 24 and "Seen at all hours" or ("Usually on " .. hh(tr.from) .. "-" ..
    hh(tr.to) .. " Perth")) or "Play time: not enough data"
  local reg = tr.region and ("likely " .. tr.region) or "not enough data"
  if tr.layer and tr.layerTag then reg = reg .. ", " .. HPI.LayerTagWords(tr.layerTag) end
  return band .. ", region: " .. reg .. " (from " .. tr.n .. (tr.n == 1 and " sighting)" or " sightings)")
end



function HPI.SeenHistoryLines(p, now, max)
  local out = {}
  local rows = type(p) == "table" and type(p.seen) == "table" and p.seen or {}
  for i = 1, math.min(#rows, max or 6) do
    local r = rows[i]
    if type(r) == "table" and type(r.zone) == "string" then
      local L = HPI.LayerLabel(HPI.LayerOfRow(r))
      local t = tonumber(r.t)
      if i == 1 and type(p.last) == "number" and (not t or p.last > t) then t = p.last end
      out[#out + 1] = (L and ("layer " .. L .. ", ") or "") .. r.zone ..
        (t and type(now) == "number" and (", " .. ago(now - t)) or "")
    end
  end
  return out
end




function HPI.SightingsAt(db, z, L, t0)
  local out = {}
  local players = type(db) == "table" and type(db.players) == "table" and db.players or {}
  local function take(key, t, zz, sub, layer, by, how)
    if zz ~= z or type(t) ~= "number" or (t0 and t < t0) then return end
    if L and HPI.LayerKey(layer) ~= L then return end
    out[#out + 1] = { key = key, t = t, zone = zz, sub = sub, layer = HPI.LayerKey(layer), by = by, how = how }
  end
  for key, p in pairs(players) do
    if type(p) == "table" then
      for i, r in ipairs(type(p.seen) == "table" and p.seen or {}) do
        if type(r) == "table" then
          local t = tonumber(r.t)
          if i == 1 and type(p.last) == "number" and (not t or p.last > t) then t = p.last end
          take(key, t, r.zone, r.sub, HPI.LayerOfRow(r), nil, r.how)
        end
      end
      local b = p.seenBy
      if type(b) == "table" then take(key, tonumber(b.t), b.zone, b.sub, b.layer, b.by, "shared") end
    end
  end
  table.sort(out, function(a, b) if a.t ~= b.t then return a.t > b.t end return tostring(a.key) < tostring(b.key) end)
  return out
end
