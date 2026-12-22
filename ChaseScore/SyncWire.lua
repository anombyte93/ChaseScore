








local ADDON, HPI = ...

if not HPI.IsForever() then return end

local Y = HPI.Sync
local TICK, HELLO_AFTER, GROUP_HELLO_AFTER, GROUP_HELLO_GAP = 0.2, 60, 10, 600
local PUSH_KEY_GAP, PENDING_CAP, OWN_GAP, WANT_MARK_AFTER = 600, 1000, 120, 600

local W = { inited = false, loading = false, loadingUntil = 0, pending = {}, pendingN = 0, pushAt = {}, lastPush = -1e9,
  ownDirty = false, ownAt = -1e9, ownCode = nil, applying = false, grouped = false, groupHelloAt = nil,
  lastGroupHello = -1e9, helloAt = nil, wantStamp = nil, wantMarkAt = nil, tickError = false, sentRoutes = {}, pendingDropped = 0 }
HPI.SyncWireState = W

local function settings() return HPI.db and HPI.db.settings or {} end
local function on() return HPI.db ~= nil and settings().sync ~= false end
local function share() return settings().syncShare ~= false end
local function friends() return on() and settings().syncFriends ~= false and HPI.BNOn ~= nil and HPI.BNOn() end
local function clock() return HPI.Clock() end

local function syncDB()
  local db = HPI.db
  if type(db.sync) ~= "table" then db.sync = { v = 1 } end
  return db.sync
end


local function inCombat()
  if HPI.Safe(InCombatLockdown) ~= false then return true end
  if HPI.Safe(UnitAffectingCombat, "player") ~= false then return true end
  return false
end

local function chatLockdown()
  local f = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
  if type(f) ~= "function" then return false end
  return HPI.Safe(f) ~= false
end

local function homeArg() return rawget(_G, "LE_PARTY_CATEGORY_HOME") end

local function groupChannel()
  if HPI.Safe(IsInRaid, homeArg()) == true then return "RAID" end
  if HPI.Safe(IsInGroup, homeArg()) == true then return "PARTY" end
  return nil
end

local function channels()
  local out = {}
  if HPI.Safe(IsInGuild) == true then out[#out + 1] = "GUILD" end
  local g = groupChannel()
  if g then out[#out + 1] = g end
  return out
end



local function ownForms()
  if HPI.OwnKeys then return HPI.OwnKeys() end
  return {}
end


local function wireKey()
  local f = ownForms()
  return f[2] or f[1]
end

local function ownKeySet()
  local set = {}
  for _, k in ipairs(ownForms()) do set[string.lower(k)] = true end
  return set
end

local function isOwn(sender)
  local f = ownForms()
  if f.raw and sender == f.raw then return true end
  for _, k in ipairs(f) do if Y.SenderIs(sender, k) then return true end end
  return false
end

local function version()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
  local v = HPI.Plain(HPI.Safe(get, ADDON, "Version"), "string")
  local n = v and v:match("^(%d[%d%.]*%d)")
  if n then return n end
  return type(HPI.VERSION) == "string" and HPI.VERSION:match("^(%d[%d%.]*%d)") or "0.6.0"
end


local RESULT = { throttle = { 3, 8, 11 }, closed = { 4, 5, 7, 10 } }
do
  local E = Enum and Enum.SendAddonMessageResult
  if type(E) == "table" then
    RESULT = { throttle = { E.AddonMessageThrottle, E.ChannelThrottle, E.AddOnMessageLockdown },
      closed = { E.InvalidChatType, E.NotInGroup, E.InvalidChannel, E.NotInGuild } }
  end
end
local function isIn(list, v) for _, x in pairs(list) do if x == v then return true end end return false end



local PROBE_MAX = 999999999
local REASONS = { size = true, malformed = true, proto = true, sender = true, row = true, duplicate = true,
  overflow = true, expired = true, bad = true, own = true, stale = true, old = true, wait = true, error = true }
local function probes()
  local db, day = HPI.db, math.floor(HPI.Now() / 86400)
  if type(db.probes) ~= "table" then db.probes = {} end
  local p = db.probes.sync
  if type(p) ~= "table" or p.day ~= day then
    p = { day = day, sent = {}, recv = {}, pendingMax = 0, oldestPendingAge = 0 }
    for _, ch in ipairs({ "GUILD", "PARTY", "RAID", "BN", "OTHER" }) do
      p.sent[ch] = { ok = 0, throttled = 0, failed = 0, unknown = 0 }
      p.recv[ch] = { rows = 0, applied = 0, rejected = {} }
    end
    db.probes.sync = p
  end
  return p
end
local function probeChannel(ch) return Y.IsBN(ch) and "BN" or (Y.CHANNELS[ch] and ch or "OTHER") end
local function bump(t, k) t[k] = math.min(PROBE_MAX, (tonumber(t[k]) or 0) + 1) end
local function probeSent(ch, outcome)
  local field = outcome == "ok" and "ok" or outcome == "unknown" and "unknown" or
    outcome == "throttle" and "throttled" or "failed"
  bump(probes().sent[probeChannel(ch)], field)
end
local function probeRecv(ch, kind, reason)
  if ch == 'GUILD' and kind == 'echo' then W.guildEcho = (W.guildEcho or 0) + 1 end
  if (ch == 'PARTY' or ch == 'RAID') and kind == 'echo' then W.groupEcho[ch] = clock() end
  local r = probes().recv[probeChannel(ch)]
  if kind == "rejected" then bump(r.rejected, REASONS[reason] and reason or "other") else bump(r, kind) end
end
local function probePending()
  local p = probes()
  p.pendingMax = math.min(PROBE_MAX, math.max(p.pendingMax, W.pendingN))

  if W.oldestPending and W.pendingN > 0 then
    p.oldestPendingAge = math.min(PROBE_MAX, math.max(p.oldestPendingAge, HPI.Now() - W.oldestPending))
  end
end
local function result(res)
  if HPI.IsSecret(res) then return "unknown" end
  if res == true or res == ((Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success) or 0) then return "ok" end
  if res == false then return "error" end
  if isIn(RESULT.throttle, res) then return "throttle" end
  if isIn(RESULT.closed, res) then return "closed" end
  if type(res) == "number" then return "error" end
  return "unknown"
end
local function nativeResult(ok, ...)
  if not ok then return "error" end
  return result(select(-1, nil, ...))
end



local function packN(...) return { n = select("#", ...), ... } end
local function probeCode(channel, r)
  local p = probes()
  local ch = probeChannel(channel)
  p.codes = type(p.codes) == "table" and p.codes or {}
  local t = type(p.codes[ch]) == "table" and p.codes[ch] or {}
  p.codes[ch] = t
  local key
  if not r[1] then key = "pcallError" else
    local v = r.n > 1 and r[r.n] or nil
    if HPI.IsSecret(v) then key = "secret"
    elseif type(v) == "number" and v == v and v == math.floor(v) and math.abs(v) < 1000 then key = v
    elseif v == true then key = "true" elseif v == false then key = "false" elseif v == nil then key = "nil"
    else key = "other" end
  end
  t[key] = math.min(PROBE_MAX, (tonumber(t[key]) or 0) + 1)
  local isReg = C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered
  if type(isReg) == "function" then
    local ok, v = pcall(isReg, Y.PREFIX)
    if ok and not HPI.IsSecret(v) then p.prefixReg = v and 1 or 0 end
  end
end
local function send(text, channel, done)
  do
    local C = rawget(_G, "ChatThrottleLib")
    probes().ctl = type(C) == "table" and tonumber(C.version) or 0
  end
  if Y.IsBN and Y.IsBN(channel) then
    local res = HPI.BNSend and HPI.BNSend(text, channel) or "closed"
    return res == "ok" and "unknown" or res
  end
  if channel == "GUILD" and HPI.Safe(IsInGuild) ~= true then return "closed" end
  if channel == "GUILD" and not W.guildFirstSent then W.guildFirstSent = clock() end
  if (channel == "PARTY" or channel == "RAID") and groupChannel() ~= channel then return "closed" end
  local CTL = rawget(_G, "ChatThrottleLib")

  local target = type(channel) == 'string' and channel:match('^WHISPER:(.+)$')
  if target then channel = 'WHISPER' end
  if not target and type(CTL) == "table" and type(CTL.SendAddonMessage) == "function" then

    if type(CTL.version) == "number" and CTL.version >= 32 then
      local ok = pcall(CTL.SendAddonMessage, CTL, "BULK", Y.PREFIX, text, channel, nil, nil,
        function(_, didSend, code) done(code ~= nil and result(code) or (didSend == false and "error" or "unknown")) end)
      return ok and "pending" or "error"
    end





    local native = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or rawget(_G, "SendAddonMessage")
    if type(native) ~= "function" then
      local ok = pcall(CTL.SendAddonMessage, CTL, "BULK", Y.PREFIX, text, channel)
      return ok and "unknown" or "error"
    end
    probes().ctlBypass = math.min(PROBE_MAX, (tonumber(probes().ctlBypass) or 0) + 1)
  end
  local f = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or rawget(_G, "SendAddonMessage")
  if type(f) ~= "function" then return "closed" end
  local r = packN(pcall(f, Y.PREFIX, text, channel, target))
  probeCode(channel, r)
  return nativeResult(unpack(r, 1, r.n))
end


local function ownRow()
  if not (HPI.SnapList and HPI.OwnKey) then return nil end
  local key = HPI.OwnKey()
  local cur = key and HPI.SnapList(HPI.db, key).cur
  if type(cur) ~= "table" or type(cur.gear) ~= "string" or type(cur.t) ~= "number" then return nil end
  local _, class = HPI.Safe(UnitClass, "player")
  local _, race = HPI.Safe(UnitRace, "player")
  local sex = HPI.Plain(HPI.Safe(UnitSex, "player"), "number")
  local a, b, c = tostring(cur.tal or ""):match("^(%d+)/(%d+)/(%d+)$")
  local row = { self = true, key = wireKey(), class = HPI.Plain(class, "string"), race = HPI.Plain(race, "string"),
    sex = (sex == 2 or sex == 3) and sex or nil, level = cur.level, t = math.floor(cur.t),
    tal = a and { tonumber(a), tonumber(b), tonumber(c) } or nil, gear = cur.gear }

  local g = HPI.Plain(HPI.Safe(GetGuildInfo, "player"), "string")
  if g and Y.ValidGuild and Y.ValidGuild(g) then row.guild = g end
  if row.race and not row.race:match("^%a+$") then row.race = nil end
  if not row.key or not Y.DecodeRow(Y.EncodeRow(row), nil, HPI.GearDecode) then return nil end
  return row
end

local function stored()
  local n, newest = 0, 0
  for _, p in pairs(HPI.db.players) do
    local t = type(p) == "table" and type(p.inspect) == "table" and p.inspect.t
    if type(t) == "number" then
      n = n + 1
      if t > newest then newest = t end
    end
  end
  return n, newest
end

HPI.SNAPSHOT_SLACK = 3600
local function snapshotMade()
  if HPI.Light then local okl, light = pcall(HPI.Light); if not okl or light then return nil end end
  local b = rawget(_G, "ChaseScoreBoard")
  if type(b) ~= "table" or type(b.rows) ~= "table" or b.rows[1] == nil then return nil end
  local made = tonumber(b.made)
  if not made or made ~= made or made <= 0 or made > HPI.Now() + Y.FUTURE then return nil end
  return made
end
HPI.SyncSnapshotMade = snapshotMade
local function wantT0()
  local s = syncDB()
  local floor = HPI.Now() - 30 * 86400
  if type(s.lastWant) == "number" then return math.max(floor, s.lastWant - 86400) end
  local made = snapshotMade()
  if made then return math.max(floor, made - HPI.SNAPSHOT_SLACK) end
  return floor
end
HPI.SyncWantT0 = wantT0

local function refresh()
  if HPI.CallHook then HPI.CallHook("BoardRefresh") elseif HPI.BoardRefresh then pcall(HPI.BoardRefresh) end
end

local deps = {
  now = HPI.Now,
  decode = function(code) return HPI.GearDecode and HPI.GearDecode(code) end,
  readItem = function(link, slot) return HPI.ReadItem(link, slot) end,
  score = function(rec)
    local ok, v = pcall(HPI.Score, rec, HPI.Rubric, HPI.Now(), { pvpCeiling = settings().pvpCeiling == true })
    return ok and v or nil
  end,
  buildCard = function(rec)
    local o = HPI.CardOpts()
    local ok, c = pcall(HPI.BuildCard, rec, o.reader, o.enchCounted)
    return ok and c or nil
  end,
  snapOf = function(rec, card, key) return HPI.SnapOf and HPI.SnapOf(rec, card, key) end,
  snapMerge = function(db, key, snap) return HPI.SnapMerge and HPI.SnapMerge(db, key, snap) end,
  cardFor = function(p) return HPI.CardFor(p, HPI.CardOpts()) end,
  realm = function() return HPI.RealRealm and HPI.RealRealm() end,
  records = function(p, card, key) HPI.CardIntoRecords(p, card, HPI.RecIdx, HPI.db.records, HPI.Now(), key) end,
  refresh = refresh,
}

local function apply(row, sender)
  deps.ownKeys = ownKeySet()
  deps.readSlots = HPI.Rules and HPI.Rules.READ_SLOTS
  deps.onCard = HPI.OnCard and function(key) pcall(HPI.OnCard, key) end or nil
  W.applying = true
  local ok, res = pcall(Y.ApplyRow, HPI.db, row, sender, deps)
  W.applying = false
  if not ok then error(res, 0) end
  return res
end


local function pendingTime(key)
  local p = HPI.db.players[key]
  local t = type(p) == "table" and p.src == nil and type(p.inspect) == "table" and p.inspect.t
  return type(key) == "string" and Y.ValidKey(key) and type(t) == "number" and t == t and t > 0 and t < math.huge and math.floor(t) or nil
end
local function forgetPending(key)
  if W.pending[key] == W.oldestPending then W.oldestPending = nil end
  if W.pending[key] then W.pending[key] = nil; W.pendingN = W.pendingN - 1 end
  W.sentRoutes[key] = nil
end
local function restorePending()
  local db = syncDB()
  local list, examined = {}, 0
  for key in pairs(type(db.pending) == "table" and db.pending or {}) do
    examined = examined + 1
    local t = pendingTime(key)
    if t then list[#list + 1] = { key = key, t = t } end
    if examined >= PENDING_CAP then break end
  end
  table.sort(list, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.key < b.key end)
  W.pending, W.pendingN, W.nextPending, W.oldestPending = {}, 0, nil, nil
  for i = 1, math.min(#list, PENDING_CAP) do
    W.pending[list[i].key] = list[i].t; W.pendingN = W.pendingN + 1
    W.oldestPending = math.min(W.oldestPending or list[i].t, list[i].t)
  end
  db.pending = W.pending
  probePending()
end






local OWN_TTL, OWN_MAX = 600, 2
W.ownHeard = W.ownHeard or {}
local function serving()
  local v = settings().hubServe
  return v == true or v == 'hub' or v == 'node'
end
local function ownRoutes()
  local out = {}
  if not serving() or not HPI.MyCharName then return out end
  local now, list = clock(), {}
  for name, t in pairs(W.ownHeard) do
    if now - t < OWN_TTL then list[#list + 1] = { name = name, t = t } else W.ownHeard[name] = nil end
  end
  table.sort(list, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.name < b.name end)
  for i = 1, math.min(OWN_MAX, #list) do out[#out + 1] = 'WHISPER:' .. list[i].name end
  return out
end
local function noteOwn(sender)
  if not serving() or isOwn(sender) then return end
  local ok, mine = pcall(HPI.MyCharName or function() return nil end, sender)
  if ok and mine then
    W.ownHeard[sender] = clock()
    local ch = 'WHISPER:' .. sender
    if W.st then W.st.closed[ch], W.st.routeRetry[ch] = nil, nil end
  end
end

local function ownOffline(text)
  local tpl = rawget(_G, 'ERR_CHAT_PLAYER_NOT_FOUND_S')
  if type(text) ~= 'string' or HPI.IsSecret(text) or type(tpl) ~= 'string' then return end
  for name in pairs(W.ownHeard) do
    for _, form in ipairs({ name, (name:gsub('-', ' ')) }) do
      local okf, expected = pcall(string.format, tpl, form)
      if okf and text == expected then W.ownHeard[name] = nil; return end
    end
  end
end




local GUILD_DEAD_WAIT, GUILD_TRY_GAP = 60, 300
W.guildEcho = W.guildEcho or 0
local function guildDead()
  if W.guildEcho > 0 or not W.guildFirstSent or clock() - W.guildFirstSent < GUILD_DEAD_WAIT then return false end
  return #ownRoutes() > 0
end






local GROUP_ECHO_TTL = 600
W.groupEcho, W.ownCovered = W.groupEcho or {}, W.ownCovered or {}
local function inMyGroup(name, g)
  local n = g == 'RAID' and math.min(40, tonumber(HPI.Safe(GetNumGroupMembers)) or 0) or 4
  local realms = { HPI.Plain(HPI.Safe(GetNormalizedRealmName), 'string'), HPI.Plain(HPI.Safe(GetRealmName), 'string') }
  for i = 1, n do
    local un, ur = HPI.Safe(UnitName, (g == 'RAID' and 'raid' or 'party') .. i)
    un, ur = HPI.Plain(un, 'string'), HPI.Plain(ur, 'string')
    if un then
      if Y.SenderIs(name, un) then return true end
      for _, r in ipairs(ur and ur ~= '' and { ur } or realms) do
        if Y.SenderIs(name, un .. '-' .. r) then return true end
      end
    end
  end
  return false
end
local COVER_CACHE = 2
W.coverSeen = W.coverSeen or {}
local function groupCovers(name)
  local g = groupChannel()
  local t = g and W.groupEcho[g]
  if not t or clock() - t >= GROUP_ECHO_TTL then return false end
  local c = W.coverSeen[name]
  if c and c.g == g and clock() - c.at < COVER_CACHE then return c.yes end
  local ok, yes = pcall(inMyGroup, name, g)
  yes = ok and yes == true
  W.coverSeen[name] = { g = g, at = clock(), yes = yes }
  return yes
end

local function rowOwnRoutes()
  local out = {}
  for _, ch in ipairs(ownRoutes()) do
    local name = ch:sub(9)
    local covered = groupCovers(name)
    if covered ~= (W.ownCovered[name] == true) then
      W.ownCovered[name] = covered or nil
      if covered then local p = probes(); p.ownGroupCover = math.min(PROBE_MAX, (tonumber(p.ownGroupCover) or 0) + 1) end
    end
    if not covered then out[#out + 1] = ch end
  end
  return out
end
local function currentRoutes()
  local routes = channels()
  if guildDead() then
    for i = #routes, 1, -1 do if routes[i] == 'GUILD' then table.remove(routes, i) end end
  end
  for _, ch in ipairs(Y.BNHeard(W.st)) do routes[#routes + 1] = ch end
  for _, ch in ipairs(rowOwnRoutes()) do routes[#routes + 1] = ch end
  return routes
end

local function satisfied(key, routes, want)
  if not W.pending[key] then return true end
  want = want or pendingTime(key)
  if not want then forgetPending(key); return true end
  if #routes == 0 then return false end
  local sent = W.sentRoutes[key] or {}
  for _, ch in ipairs(routes) do if not sent[ch] or sent[ch] < want then return false end end
  forgetPending(key)
  W.pushAt[key] = clock()
  return true
end
local function routesChanged()
  local routes = currentRoutes()
  W.routeStamp, W.nextPending = table.concat(routes, "\1"), nil
  for key in pairs(W.pending) do satisfied(key, routes) end
  return routes
end
local function rowSent(key, t, channel)
  if not W.pending[key] then return end
  local sent = W.sentRoutes[key] or {}
  W.sentRoutes[key] = sent
  sent[channel] = math.max(sent[channel] or 0, t)
  W.nextPending = nil
  satisfied(key, currentRoutes())
end
local function rowDiscarded(key)
  if not W.pending[key] then return end
  W.nextPending = nil
  satisfied(key, currentRoutes())
end

local env = {
  clock = clock, now = HPI.Now, rand = function() return math.random() end,
  rowSent = rowSent, rowDiscarded = rowDiscarded, routesChanged = routesChanged,
  fromHub = function(sender)
    local h = settings().hub
    return type(h) == "string" and h ~= "" and Y.SenderIs(sender, h) or false
  end,
  probeSent = probeSent, probeRecv = probeRecv,
  canSend = function() return on() and not W.loading and clock() >= W.loadingUntil and not inCombat() and not chatLockdown() end,
  canApply = function() return HPI.CanCompute() end,
  channels = channels, send = send, isOwn = isOwn, on = on, share = share, ownRow = ownRow,
  ownRoutes = rowOwnRoutes,
  guildDead = guildDead,


  guildTry = function()
    local now = clock()
    if not W.guildTryAt then W.guildTryAt = now; return false end
    if now - W.guildTryAt < GUILD_TRY_GAP then return false end
    W.guildTryAt = now
    local p = probes(); p.guildTry = math.min(PROBE_MAX, (tonumber(p.guildTry) or 0) + 1)
    return true
  end,
  probeGuildSkip = function(k)
    k = k == "guildSkipWant" and k or "guildSkip"
    local p = probes(); p[k] = math.min(PROBE_MAX, (tonumber(p[k]) or 0) + 1)
  end,
  routeOpen = function(ch)
    if type(ch) ~= 'string' or ch:sub(1, 8) ~= 'WHISPER:' then return false end
    for _, r in ipairs(ownRoutes()) do if r == ch then return true end end
    return false
  end,
  answerRows = function(t0, max, heard)
    return Y.AnswerRows(HPI.db, t0, max, heard, { share = share(), ownRow = ownRow(), gearCode = HPI.GearCode })
  end,
  apply = apply, wantT0 = wantT0,
  markWant = function() W.wantStamp = HPI.Now(); W.wantMarkAt = clock() + WANT_MARK_AFTER end,
  notice = function(text) HPI.Print(text) end,
  friends = friends, stored = stored,
  onAsk = function(m, channel, sender) if W.ask and HPI.Ask then HPI.Ask.OnMessage(W.ask, m, channel, sender) end end,
}


local askEnv = {
  clock = clock, now = HPI.Now, rand = function() return math.random() end,
  syncOn = on,
  askOn = function() return settings().vetAsk ~= false end,
  answerOn = function() return settings().vetAnswer ~= false end,
  inFight = inCombat,
  canSend = env.canSend,
  routes = function()
    local out = {}
    if HPI.Safe(IsInGuild) == true then out[#out + 1] = "GUILD" end
    for _, ch in ipairs(Y.BNHeard(W.st)) do out[#out + 1] = ch end
    return out
  end,
  queue = function(text, channel, onSent) return Y.QueueText(W.st, text, channel, true, onSent) end,
  answerFn = function() return HPI.Ask and HPI.Ask.Handler() end,
  name = function(sender, channel)
    if Y.IsBN(channel) then return sender end
    return HPI.SenderName and HPI.SenderName(sender) or sender
  end,
}


local function pushPending(now)
  if W.pendingN == 0 or not on() or not share() or not env.canSend() then return end
  local routes = currentRoutes()
  if W.routeStamp ~= table.concat(routes, "\1") then routes = routesChanged() end
  if W.nextPending and now < W.nextPending then return end
  for _, it in ipairs(W.st.q) do if it.live then return end end


  if W.yieldItem then
    for _, it in ipairs(W.st.q) do
      if it == W.yieldItem and Y.RouteReadyAt(W.st, it.channel) <= now then return end
    end
    W.yieldItem = nil
  elseif W.lastLive then
    W.lastLive = false
    for _, it in ipairs(W.st.q) do
      if it.row and not it.live and Y.RouteReadyAt(W.st, it.channel) <= now then W.yieldItem = it; return end
    end
  end
  local best, bestT, old, oldT, nextAt = nil, nil, nil, nil, math.huge
  W.oldestPending = nil
  for key in pairs(W.pending) do
    local t = pendingTime(key)
    if not t then forgetPending(key)
    elseif not satisfied(key, routes, t) then
      W.oldestPending = math.min(W.oldestPending or t, t)
      local sent, routeAt = W.sentRoutes[key] or {}, math.huge
      for _, ch in ipairs(routes) do
        if not sent[ch] or sent[ch] < t then routeAt = math.min(routeAt, Y.RouteReadyAt(W.st, ch)) end
      end
      local at = math.max(W.pushAt[key] and W.pushAt[key] + PUSH_KEY_GAP or 0, routeAt)
      nextAt = math.min(nextAt, at)
      if at <= now then
        if not bestT or t > bestT or (t == bestT and key < best) then best, bestT = key, t end
        if not oldT or t < oldT or (t == oldT and key < old) then old, oldT = key, t end
      end
    end
  end
  probePending()
  if not best then W.nextPending = nextAt; return end
  local compact = false
  if old and old ~= best then

    compact = W.pickOld == true
    W.pickOld = not W.pickOld
    if compact then best, bestT = old, oldT end
  end
  local row = Y.RowOf(best, HPI.db.players[best], HPI.GearCode)
  if not row or not Y.DecodeRow(Y.EncodeRow(row), nil, HPI.GearDecode) then forgetPending(best); return end
  if Y.Push(W.st, row, true, W.sentRoutes[best], compact) == 0 then satisfied(best, currentRoutes())
  else W.lastLive = true end
end

local function pushOwn(now)
  if not W.ownDirty or now - W.ownAt < OWN_GAP or not on() then return end
  W.ownDirty = false
  local row = ownRow()
  if not row or row.gear == W.ownCode then return end
  if Y.Push(W.st, row) > 0 then W.ownCode, W.ownAt = row.gear, now end
end

local function tick()
  if not HPI.db or not W.st then return end
  local now = clock()
  if not W.probeAt or now >= W.probeAt then probePending(); W.probeAt = now + 1 end
  if W.wantMarkAt and now >= W.wantMarkAt then syncDB().lastWant = W.wantStamp; W.wantMarkAt = nil end
  if not on() then
    if W.ask and HPI.Ask then HPI.Ask.Tick(W.ask) end
    return
  end
  if W.helloAt and now >= W.helloAt and env.canSend() then
    W.helloAt = nil
    local n, newest = stored()
    Y.SendHello(W.st, n, newest)
  end
  if W.groupHelloAt and now >= W.groupHelloAt and env.canSend() then
    W.groupHelloAt = nil
    local g = groupChannel()
    if g then
      local n, newest = stored()
      Y.SendHello(W.st, n, newest, { g })
      W.lastGroupHello = now
    end
  end
  if not W.helloAt then
    pushPending(now)
    pushOwn(now)
  end
  if HPI.BNTick then HPI.BNTick(not W.helloAt and env.canSend(), stored) end
  Y.Tick(W.st)
  if W.ask and HPI.Ask then HPI.Ask.Tick(W.ask) end
end


local handlers = {}

function handlers.CHAT_MSG_ADDON(prefix, text, channel, sender)
  if HPI.IsSecret(prefix) or prefix ~= Y.PREFIX then return end
  if HPI.IsSecret(text) or HPI.IsSecret(channel) or HPI.IsSecret(sender) then return end
  if type(text) ~= "string" or type(channel) ~= "string" or type(sender) ~= "string" then return end
  if channel == 'WHISPER' then
    if HPI.HubClientReceive and HPI.HubClientReceive(text, sender) then return end



    local k = text:match('^1|(%u)|')
    if k == 'H' or k == 'W' or k == 'Q' or k == 'S' then
      local had = W.ownHeard[sender]
      noteOwn(sender)
      if W.ownHeard[sender] ~= had then local p = probes(); p.ownWhisperHeard = math.min(PROBE_MAX, (tonumber(p.ownWhisperHeard) or 0) + 1) end


      if k == 'H' and text:sub(-2) == '|r' then return end
    end
    if HPI.HubReceive then HPI.HubReceive(text, sender) end
    return
  end
  noteOwn(sender)
  Y.OnMessage(W.st, text, channel, sender)
end

function handlers.GROUP_ROSTER_UPDATE()
  local g = groupChannel() ~= nil
  if g and not W.grouped and clock() - W.lastGroupHello >= GROUP_HELLO_GAP then
    W.groupHelloAt = clock() + GROUP_HELLO_AFTER
  end
  if g ~= W.grouped then Y.Reopen(W.st) end
  W.grouped = g
end
function handlers.PLAYER_GUILD_UPDATE() Y.Reopen(W.st) end
function handlers.LOADING_SCREEN_ENABLED() W.loading = true end
function handlers.PLAYER_LEAVING_WORLD() W.loading = true end
function handlers.LOADING_SCREEN_DISABLED() W.loading = false; W.loadingUntil = clock() + 2 end
function handlers.PLAYER_ENTERING_WORLD() W.loading = false; W.loadingUntil = clock() + 2 end


function HPI.SyncInit()
  if W.inited or not HPI.db or not Y then return end
  W.inited = true
  W.st = Y.New(env)
  restorePending()
  if Y.BindSendBudget then Y.BindSendBudget(W.st.budget, syncDB(), HPI.Clock, HPI.Now) end
  env.version = version()
  local reg = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or rawget(_G, "RegisterAddonMessagePrefix")
  if type(reg) == "function" then pcall(reg, Y.PREFIX) end
  local f = CreateFrame("Frame")
  W.frame = f
  for _, e in ipairs({ "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "LOADING_SCREEN_ENABLED",
    "LOADING_SCREEN_DISABLED", "PLAYER_LEAVING_WORLD", "PLAYER_ENTERING_WORLD", "AUCTION_HOUSE_SHOW",
    "AUCTION_HOUSE_CLOSED", "PLAYER_REGEN_ENABLED", "CHAT_MSG_SYSTEM" }) do
    pcall(f.RegisterEvent, f, e)
  end
  HPI.PerfFrame(f, "SyncWire")
  f:SetScript("OnEvent", function(_, event, ...)
    local h = handlers[event]
    if h then pcall(h, ...) end
    if HPI.HubEvent then pcall(HPI.HubEvent, event) end
    if event == 'CHAT_MSG_SYSTEM' and HPI.HubClientSystem then pcall(HPI.HubClientSystem, ...) end
    if event == 'CHAT_MSG_SYSTEM' then pcall(ownOffline, ...) end
    if W.slow then HPI.SyncWake() end
  end)
  W.grouped = groupChannel() ~= nil
  W.helloAt = clock() + HELLO_AFTER
  if HPI.Ask then W.ask = HPI.Ask.New(askEnv) end
  if HPI.BNInit then pcall(HPI.BNInit) end

  local hubAdapter = { send = function(target, text, done) return send(text, 'WHISPER:' .. target, done) end,
    canSend = env.canSend, apply = apply, budget = W.st.budget, probeSent = probeSent,
    probeRecv = probeRecv, fromHub = env.fromHub }
  if HPI.HubInit then HPI.HubInit(hubAdapter) end
  if HPI.HubClientInit then HPI.HubClientInit(hubAdapter) end
  HPI.SyncWake()
end




local IDLE_TICK = 2
local function idle()
  local st = W.st
  if not st then return true end
  if W.helloAt or W.groupHelloAt or W.wantMarkAt or W.pendingN > 0 or W.ownDirty then return false end
  if (st.qn or 0) > 0 or #(st.q or {}) > 0 or #(st.applyQ or {}) > 0 then return false end
  if next(st.asm or {}) or next(st.guildWait or {}) or next(st.wants or {}) then return false end
  for _, e in pairs(st.bn or {}) do if e.replyDue then return false end end
  local a = W.ask
  if a and (next(a.open or {}) or #(a.due or {}) > 0) then return false end
  if HPI.BNIdle and not HPI.BNIdle() then return false end
  return true
end
HPI.SyncIdle = idle
local function run()
  local ok, err = pcall(tick)
  if HPI.HubClientPing then pcall(HPI.HubClientPing) end
  if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "sync", err) end
  if not ok and not W.tickError then
    W.tickError = true
    HPI.Print("sync error (shown once): " .. tostring(err))
  end
  local iok, quiet = pcall(idle)
  if not iok and HPI.CaptureError then pcall(HPI.CaptureError, "sync idle", quiet) end
  if iok and quiet and not W.slow then HPI.SyncWake(true) end
end

function HPI.SyncWake(slow)
  if not (C_Timer and C_Timer.NewTicker) or not W.st then return end
  slow = slow == true
  if W.ticker and W.slow == slow then return end
  if W.ticker then pcall(W.ticker.Cancel, W.ticker) end
  W.slow = slow
  W.ticker = HPI.PerfTicker(slow and "SyncWire:idle" or "SyncWire", slow and IDLE_TICK or TICK, run)
end


function HPI.SyncOnInspect(key)
  if W.st and not W.applying and HPI.HubClientInspect then HPI.HubClientInspect(key) end
  if not W.st or W.applying or not on() or not share() or type(key) ~= "string" then return end
  local t = pendingTime(key)
  if not t then return end
  if not W.pending[key] then
    if W.pendingN >= PENDING_CAP then
      local oldest, oldT
      for k, tm in pairs(W.pending) do
        if not oldT or tm < oldT or (tm == oldT and k > oldest) then oldest, oldT = k, tm end
      end
      W.pendingDropped = W.pendingDropped + 1
      if oldT and (t < oldT or (t == oldT and key > oldest)) then return end
      forgetPending(oldest)
    end
    W.pendingN = W.pendingN + 1
  end
  W.pending[key] = t
  W.oldestPending = math.min(W.oldestPending or t, t)
  probePending()
  W.nextPending = nil
  if W.slow then HPI.SyncWake() end
end


function HPI.SyncOnOwn()
  if not W.st then return end
  W.ownDirty = true
  if W.slow then HPI.SyncWake() end
end

function HPI.SyncStatus() return W.st and Y.Status(W.st) or nil end


local function friendsLine(say)
  local b = HPI.BNStatus and HPI.BNStatus()
  if not b or not b.has then
    say("Battle.net friends: this client has no Battle.net addon messages; guild and group only.")
  elseif settings().syncFriends == false then
    say("Battle.net friends: off (/pi sync friends on).")
  else
    say(string.format("Battle.net friends: on, %d with " .. HPI.BRAND .. " heard this session, %d online in WoW.", #b.heard,
      b.online))
  end
  say(string.format("Asks about a player: asking %s, answering %s.", settings().vetAsk == false and "off" or "on",
    settings().vetAnswer == false and "off" or "on"))
end


function HPI.SyncSlash(rest)
  local say = HPI.Print
  local v = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local function set(key, value)
    if HPI.SetSetting and HPI.SETTING_SPEC and HPI.SETTING_SPEC[key] then return HPI.SetSetting(key, value) end
    HPI.db.settings[key] = value == "on"
    return true
  end
  if v == "" then
    if not on() then say("Sync is off. /pi sync on shares with guild and group members who have " .. HPI.BRAND .. "."); return end
    say(share() and "Sync is on: sharing what you inspect with guild and group members who have " .. HPI.BRAND .. "." or
      "Sync is on: sharing only your own character.")
    local s = W.st and Y.Status(W.st) or { peers = 0, rowsSent = 0, rowsIn = 0, queue = 0, applyQ = 0 }
    say(string.format("This session: %d %s heard, %d sent, %d received, %d waiting.", s.peers,
      s.peers == 1 and "player" or "players", s.rowsSent, s.rowsIn, s.queue + s.applyQ))
    friendsLine(say)
  elseif v == "on" or v == "off" then
    set("sync", v)
    if v == "off" then
      if W.st then Y.Clear(W.st) end
      say("Sync off: nothing is sent or received.")
    else
      if W.st and not W.helloAt then W.helloAt = clock() + 5 end
      say("Sync on.")
    end
  elseif v == "share on" or v == "share off" then
    set("syncShare", v == "share on" and "on" or "off")
    say(v == "share on" and "Sharing what you inspect: on." or "Sharing only your own character.")
  elseif v == "friends" then
    local b = HPI.BNStatus and HPI.BNStatus()
    if not b or not b.has then
      say("This client has no Battle.net addon messages: friends cannot sync. Guild and group still do.")
    elseif settings().syncFriends == false then
      say("Battle.net friends sync is off. /pi sync friends on turns it on.")
    elseif #b.heard == 0 then
      say(string.format("No Battle.net friend with " .. HPI.BRAND .. " has answered yet (%d online in WoW, %d said hello to).",
        b.online, b.hellos))
    else
      say("Battle.net friends with " .. HPI.BRAND .. " this session: " .. table.concat(b.heard, ", ") .. ".")
    end
  elseif v == "friends on" or v == "friends off" then
    set("syncFriends", v == "friends on" and "on" or "off")
    say(v == "friends on" and "Battle.net friends sync: on." or "Battle.net friends sync: off; nothing goes to friends.")
  elseif v == "asks on" or v == "asks off" then
    set("vetAsk", v == "asks on" and "on" or "off")
    say(v == "asks on" and "Asking other addon users about a player: on." or "Asking other addon users: off.")
  elseif v == "answers on" or v == "answers off" then
    set("vetAnswer", v == "answers on" and "on" or "off")
    say(v == "answers on" and "Answering other addon users' asks: on." or "Answering other addon users' asks: off.")
  else
    say("use /pi sync, /pi sync on|off, share on|off, friends, friends on|off, asks on|off, answers on|off")
  end
end
