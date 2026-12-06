











































local ADDON, HPI = ...

local S = {}
HPI.Sync = S

S.PREFIX, S.PROTO = "HPI1", 1
S.MAX_MSG, S.CHUNK, S.MAX_CHUNKS = 255, 238, 16
S.SEND_EVERY, S.BURST, S.PER_MIN, S.QUEUE_CAP = 1.2, 4, 30, 600
S.CHUNK_TTL, S.MAX_ASM, S.MAX_ASM_SENDER = 30, 64, 4
S.FUTURE, S.OLDEST, S.FRESH_DAYS = 600, 90 * 86400, 30 * 86400
S.APPLY_PER_SEC, S.APPLY_CAP, S.LOAD_TRIES, S.LOAD_GAP = 5, 300, 12, 2



S.LOAD_GAP_MAX = 30


S.APPLY_PER_TICK = 1
S.WAIT_MIN, S.WAIT_MAX, S.ANSWER_MAX, S.QUIET, S.MAX_DEFER = 2, 10, 150, 30, 20
S.WANT_GAP, S.THROTTLE_HOLD = 600, 10
S.MAX_LEVEL, S.MAX_KEY, S.MAX_SENDER, S.MAX_SLOT_BODY = 60, 48, 48, 120
S.MAX_GUILD, S.MAX_GUILD_WAIT = 48, 64
S.MAX_ZONE = 48


S.SEEN_ANSWER = 10
S.CHANNELS = { GUILD = true, PARTY = true, RAID = true }
S.BN_MAX_PEERS, S.BN_CROSS, S.BN_REPLY_GAP = 10, 30, 60
S.CLASSES = { WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true, SHAMAN = true, MAGE = true,
  WARLOCK = true, DRUID = true }


local function split(s, sep)
  local out, i = {}, 1
  while true do
    local j = string.find(s, sep, i, true)
    if not j then out[#out + 1] = string.sub(s, i); return out end
    out[#out + 1] = string.sub(s, i, j - 1)
    i = j + 1
  end
end
S.Split = split

local function int(s, maxDigits)
  if type(s) ~= "string" or not string.match(s, "^%d+$") or #s > (maxDigits or 10) then return nil end
  return tonumber(s)
end


local function cleanText(s, max)
  return type(s) == "string" and #s >= 1 and #s <= max and not string.find(s, "[|%c]")
end
S.CleanText = cleanText

function S.ValidKey(key)
  if not cleanText(key, S.MAX_KEY) then return false end

  if string.find(key, "%s%-") or string.find(key, "%s$") or string.find(key, "%s%s") then return false end
  return string.match(key, "^[^%-%s:;=][^%-:;=]*%-[^%s:;=][^:;=]*$") ~= nil
end


function S.VersionNewer(a, b)
  if type(a) ~= "string" or type(b) ~= "string" then return false end
  local pa, pb = split(a, "."), split(b, ".")
  for i = 1, math.max(#pa, #pb) do
    local x, y = tonumber(pa[i]) or 0, tonumber(pb[i]) or 0
    if x ~= y then return x > y end
  end
  return false
end



function S.SenderIs(sender, key)
  if type(sender) ~= "string" or type(key) ~= "string" then return false end
  local s = string.lower((string.gsub(sender, " ", "-")))
  local k = string.lower(key)
  if s == k or s == string.gsub(k, " ", "-") then return true end
  local name = string.match(k, "^([^%-]+)%-")
  return name ~= nil and s == (string.gsub(name, " ", "-"))
end


local function talText(t)
  if type(t) ~= "table" then return "" end
  if #t == 3 and type(t[1]) == "number" then return t[1] .. "/" .. t[2] .. "/" .. t[3] end
  local p = t.points
  if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" and type(p[3]) == "number" then
    return p[1] .. "/" .. p[2] .. "/" .. p[3]
  end
  return ""
end
S.TalText = talText


function S.EncodeRow(r)
  local flags = S.ProvenanceFlags and S.ProvenanceFlags(r) or (r.self and "s" or "")
  return table.concat({ flags, tostring(r.key or ""), tostring(r.class or ""), tostring(r.race or ""),
    r.sex and tostring(r.sex) or "", tostring(r.level or ""), tostring(r.t or ""), talText(r.tal), tostring(r.gear or "") },
    "|")
end


function S.DecodeRow(payload, now, decode)
  if type(payload) ~= "string" or #payload > S.MAX_CHUNKS * S.CHUNK then return nil, "size" end
  local f = split(payload, "|")
  if #f ~= 9 then return nil, "fields" end
  local flags, key, class, race, sex, level, t, tal, gear = f[1], f[2], f[3], f[4], f[5], f[6], f[7], f[8], f[9]
  local provenance, hops, originProvenance
  if flags ~= "" and flags ~= "s" then
    if S.ReadProvenance then provenance, hops, originProvenance = S.ReadProvenance(flags) end
    if not provenance then return nil, "flags" end
  end
  if not S.ValidKey(key) then return nil, "key" end
  if not S.CLASSES[class] then return nil, "class" end
  if race ~= "" and not (string.match(race, "^%a+$") and #race <= 20) then return nil, "race" end
  if sex ~= "" and sex ~= "2" and sex ~= "3" then return nil, "sex" end
  local lv = int(level, 2)
  if not lv or lv < 1 or lv > S.MAX_LEVEL then return nil, "level" end
  local tm = int(t, 10)
  if not tm then return nil, "time" end
  if type(now) == "number" then
    if tm > now + S.FUTURE then return nil, "future" end
    if tm < now - S.OLDEST then return nil, "old" end
  end
  local talents
  if tal ~= "" then
    local a, b, c = string.match(tal, "^(%d%d?)/(%d%d?)/(%d%d?)$")
    a, b, c = tonumber(a), tonumber(b), tonumber(c)
    if not a or a + b + c > lv then return nil, "talents" end
    talents = { a, b, c }
  end
  if gear == "" or #gear > 19 * (S.MAX_SLOT_BODY + 4) then return nil, "gear" end
  local okd, slots = pcall(decode or function() return nil end, gear)
  if not okd or type(slots) ~= "table" then return nil, "gear" end
  local n = 0
  for slot, s in pairs(slots) do
    if type(slot) ~= "number" or slot < 1 or slot > 19 or slot ~= math.floor(slot) then return nil, "gear" end
    if type(s) ~= "string" or not string.match(s, "^item:%-?%d+[%-%d:]*$") or #s > S.MAX_SLOT_BODY + 5 then
      return nil, "gear"
    end
    n = n + 1
  end
  if n < 1 or n > 19 then return nil, "gear" end
  return { self = flags == "s", key = key, class = class, race = race ~= "" and race or nil,
    provenance = provenance, hops = hops, originProvenance = originProvenance,
    sex = sex ~= "" and tonumber(sex) or nil, level = lv, t = tm, tal = talents, gear = gear, slots = slots }
end


function S.RowOf(key, p, gearCode)
  if type(p) ~= "table" or type(p.inspect) ~= "table" or type(p.inspect.t) ~= "number" then return nil end
  local ok, gear = pcall(gearCode, p.inspect)
  if not ok or type(gear) ~= "string" or gear == "" then return nil end
  local level = p.inspect.level or p.level
  local hops = p.hops
  if p.provenance and p.src ~= nil then
    hops = (hops or 0) + 1
    if hops > 2 or (p.provenance == 'reported' and hops > 1) then return nil end
  end
  return { self = false, key = key, class = p.class, race = p.race, sex = (p.sex == 2 or p.sex == 3) and p.sex or nil,
    level = level, t = math.floor(p.inspect.t), tal = p.inspect.talents, gear = gear,
    guild = S.ValidGuild(p.guild) and p.guild or nil, seen = S.SeenOf(p),
    provenance = p.src ~= nil and p.provenance or nil, hops = hops,
    originProvenance = p.originProvenance }
end



function S.SeenOf(p)
  local s = type(p) == "table" and type(p.seen) == "table" and p.seen[1]
  if type(s) ~= "table" or not cleanText(s.zone, S.MAX_ZONE) then return nil end
  local t = type(s.t) == "number" and s.t or nil
  if type(p.last) == "number" and (not t or p.last > t) then t = p.last end
  if not t or t ~= t or t < 0 then return nil end
  local sub = cleanText(s.sub, S.MAX_ZONE) and s.sub ~= s.zone and s.sub or nil
  return { t = math.floor(t), zone = s.zone, sub = sub, layer = S.ValidLayer(s.lid) }
end

function S.ValidLayer(v)
  if type(v) == "string" and #v <= 24 and string.match(v, "^%d+%-%d+$") then return v end
  if type(v) == "string" then v = string.match(v, "^%d+$") and tonumber(v) or nil end
  if type(v) == "number" and v == v and v >= 1 and v < 1e7 and v == math.floor(v) then return v end
  return nil
end





function S.AnswerRows(db, t0, max, heard, opts)
  opts = opts or {}
  heard = heard or {}
  local out = {}
  local own = opts.ownRow
  if type(own) == "table" and type(own.t) == "number" and own.t > t0 and not (heard[own.key] and heard[own.key] >= own.t) then
    out[1] = own
  end
  if opts.share == false then return out end

  local keepN = max + 20
  local list = {}
  local function before(at, akey, bt, bkey) if at ~= bt then return at > bt end return akey < bkey end
  for key, p in pairs(db and db.players or {}) do
    local insp = type(p) == "table" and p.inspect
    local t = type(insp) == "table" and insp.t
    if type(t) == "number" and t > t0 and (p.src == nil or p.src == "self") and not (heard[key] and heard[key] >= t) then
      local n = #list
      if n < keepN or before(t, key, list[n].t, list[n].key) then
        local lo, hi = 1, n + 1
        while lo < hi do
          local mid = math.floor((lo + hi) / 2)
          if before(list[mid].t, list[mid].key, t, key) then lo = mid + 1 else hi = mid end
        end
        table.insert(list, lo, { key = key, t = t })
        if #list > keepN then list[#list] = nil end
      end
    end
  end
  for _, e in ipairs(list) do
    if #out >= max then break end
    local r = S.RowOf(e.key, db.players[e.key], opts.gearCode)
    if r and S.DecodeRow(S.EncodeRow(r), nil, HPI.GearDecode) then out[#out + 1] = r end
  end
  return out
end


function S.HelloMsg(version, rows, newest, reply)
  return "1|H|" .. tostring(version) .. "|" .. math.floor(tonumber(rows) or 0) .. "|" .. math.floor(tonumber(newest) or 0)
    .. (reply and "|r" or "")
end
function S.AskMsg(key) return "1|Q|" .. tostring(key) end


function S.IsBN(ch) return type(ch) == "string" and string.match(ch, "^BN:%d+$") ~= nil and #ch <= 16 end
function S.RouteOk(ch) return S.CHANNELS[ch] == true or S.IsBN(ch) end
function S.WantMsg(t0) return "1|W|" .. math.floor(tonumber(t0) or 0) end


function S.Chunks(id, payload)
  local parts, i, n = {}, 1, #payload
  while i <= n do
    local j = math.min(n, i + S.CHUNK - 1)
    while j < n and j > i and string.byte(payload, j + 1) >= 128 and string.byte(payload, j + 1) < 192 do j = j - 1 end
    parts[#parts + 1] = string.sub(payload, i, j)
    i = j + 1
    if #parts > S.MAX_CHUNKS then return nil end
  end
  local out = {}
  for k, part in ipairs(parts) do out[k] = "1|S|" .. id .. "|" .. k .. "/" .. #parts .. "|" .. part end
  return out
end


function S.SeenMsg(id, seen)
  if type(seen) ~= "table" or type(seen.t) ~= "number" or seen.t < 0 or not cleanText(seen.zone, S.MAX_ZONE) then
    return nil
  end
  local sub = cleanText(seen.sub, S.MAX_ZONE) and seen.sub or ""
  return "1|Z|" .. id .. "|" .. math.floor(seen.t) .. "|" .. seen.zone .. "|" .. sub
end


function S.LayerMsg(id, seen)
  local L = type(seen) == "table" and S.ValidLayer(seen.layer)
  if not L then return nil end
  return "1|Y|" .. id .. "|" .. L
end


function S.GuildMsg(id, guild) return "1|G|" .. id .. "|" .. guild end
function S.ValidGuild(g)
  return cleanText(g, S.MAX_GUILD) and not string.find(g, "^%s") and not string.find(g, "%s$")
end



function S.Parse(text)
  if type(text) ~= "string" or #text < 3 or #text > S.MAX_MSG then return nil, "size" end
  local proto = string.match(text, "^(%d+)|")
  if not proto then return nil, "malformed" end
  if proto ~= tostring(S.PROTO) then return nil, "proto", tonumber(proto) end
  local kind = string.sub(text, 3, 4)
  if kind == "H|" then
    local v, rows, newest, r = string.match(text, "^1|H|(%d[%d%.]*)|(%d+)|(%d+)(.*)$")
    rows, newest = int(rows, 9), int(newest, 10)
    if not v or #v > 16 or not rows or not newest or (r ~= "" and r ~= "|r") then return nil, "malformed" end
    return { kind = "H", version = v, rows = rows, newest = newest, reply = r == "|r" }
  elseif kind == "W|" then
    local t0 = int(string.match(text, "^1|W|(%d+)$"), 10)
    if not t0 then return nil, "malformed" end
    return { kind = "W", t0 = t0 }
  elseif kind == "S|" then
    local id, i, n, payload = string.match(text, "^1|S|(%w+)|(%d+)/(%d+)|(.+)$")
    i, n = int(i, 2), int(n, 2)
    if not id or #id > 4 or not i or not n or i < 1 or n < 1 or i > n or n > S.MAX_CHUNKS then return nil, "malformed" end
    return { kind = "S", id = id, i = i, n = n, payload = payload }
  elseif kind == "G|" then
    local id, guild = string.match(text, "^1|G|(%w+)|(.+)$")
    if not id or #id > 4 or not S.ValidGuild(guild) then return nil, "malformed" end
    return { kind = "G", id = id, guild = guild }
  elseif kind == "Z|" then
    local id, t, zone, sub = string.match(text, "^1|Z|(%w+)|(%d+)|([^|]+)|([^|]*)$")
    t = int(t, 10)
    if not id or #id > 4 or not t or not cleanText(zone, S.MAX_ZONE) or (sub ~= "" and not cleanText(sub, S.MAX_ZONE)) then
      return nil, "malformed"
    end
    return { kind = "Z", id = id, seen = { t = t, zone = zone, sub = sub ~= "" and sub ~= zone and sub or nil } }
  elseif kind == "Y|" then
    local id, L = string.match(text, "^1|Y|(%w+)|([%d%-]+)$")
    L = S.ValidLayer(L)
    if not id or #id > 4 or not L then return nil, "malformed" end
    return { kind = "Y", id = id, layer = L }
  elseif kind == "Q|" then
    local key = string.match(text, "^1|Q|(.+)$")
    if not S.ValidKey(key) then return nil, "malformed" end
    return { kind = "Q", key = key }
  elseif kind == "A|" then
    local key, rest = string.match(text, "^1|A|([^|]+)|(.*)$")
    if not S.ValidKey(key) then return nil, "malformed" end
    return { kind = "A", key = key, rest = rest }

  end
  return nil, "malformed"
end



function S.NewBudget() return { tokens = S.BURST, at = nil, times = {} } end
function S.BudgetReady(b, now)
  if b.at then b.tokens = math.min(S.BURST, b.tokens + (now - b.at) / S.SEND_EVERY) end
  b.at = now
  local keep = {}
  for _, t in ipairs(b.times) do if now - t < 60 then keep[#keep + 1] = t end end
  b.times = keep
  return b.tokens >= 1 and #keep < S.PER_MIN
end
function S.BudgetTake(b, now)
  b.tokens = b.tokens - 1
  b.times[#b.times + 1] = now
  if b.persist and b.epochNow then
    local epoch, keep = b.epochNow(), {}
    for _, t in ipairs(b.persist.times or {}) do if epoch - t < 61 then keep[#keep + 1] = t end end
    keep[#keep + 1] = epoch
    while #keep > S.PER_MIN do table.remove(keep, 1) end
    b.persist.times = keep
  end
end





function S.New(env)
  return { env = env, budget = S.NewBudget(), q = {}, qn = 0, asm = {}, asmN = 0, asmBy = {}, applyQ = {}, heard = {},
    peers = {}, peerN = 0, wants = {}, activity = {}, lastWant = {}, applyTimes = {}, nextId = 0, holdUntil = 0,
    closed = {}, routeRetry = {}, noticed = false, guildWait = {}, guildWaitN = 0, bn = {}, bnHeardN = 0, bnSaidN = 0,
    stats = { sent = 0, rowsSent = 0, rowsIn = 0, bad = 0, dropped = 0, expired = 0, echo = 0, notLoaded = 0,
      refused = 0, bnOver = 0 } }
end

local function clock(st) return st.env.clock() end
local function received(st, channel, kind, reason)
  if st.env.probeRecv then st.env.probeRecv(channel, kind, reason) end
end

local function newId(st)
  st.nextId = (st.nextId + 1) % 46656
  local n, s, digits = st.nextId, "", "0123456789abcdefghijklmnopqrstuvwxyz"
  repeat
    local d = n % 36
    s = string.sub(digits, d + 1, d + 1) .. s
    n = math.floor(n / 36)
  until n == 0
  return s
end

local function rowDiscarded(st, item)
  if item.row and st.env.rowDiscarded then pcall(st.env.rowDiscarded, item.key, item.t, item.channel) end
end
local function dropOldest(st)
  local at

  for i, it in ipairs(st.q) do
    if it.i == 1 and not it.sending then
      at = at or i
      if not it.live then at = i; break end
    end
  end
  if not at then return false end
  local item = table.remove(st.q, at)
  if item then
    st.qn = st.qn - (#item.msgs - item.i + 1)
    st.stats.dropped = st.stats.dropped + 1
    rowDiscarded(st, item)
  end
  return true
end

local function frontAt(st, live)
  local at = st.q[1] and (st.q[1].i > 1 or st.q[1].sending) and 2 or 1
  if live then
    while st.q[at] and not st.q[at].row do at = at + 1 end
  end
  return at
end
local function enqueue(st, item, front)

  if front then table.insert(st.q, frontAt(st, item.live), item) else st.q[#st.q + 1] = item end
  st.qn = st.qn + #item.msgs
  while st.qn > S.QUEUE_CAP and #st.q > 1 do if not dropOldest(st) then break end end
end


local function friendsOn(st) return st.env.friends ~= nil and st.env.friends() == true end
local function bnOpen(st, ch)
  local e = st.bn[ch]
  return friendsOn(st) and e ~= nil and e.heard ~= nil
end
local function routeOpen(st, ch)
  if st.env.routeOpen and st.env.routeOpen(ch) then return true end
  if S.CHANNELS[ch] then return true end
  return S.IsBN(ch) and bnOpen(st, ch)
end


function S.RouteReadyAt(st, ch)
  if st.closed[ch] or not routeOpen(st, ch) then return math.huge end
  return st.routeRetry[ch] or 0
end


function S.BNHeard(st)
  local out = {}
  if not friendsOn(st) then return out end
  for ch, e in pairs(st.bn) do if e.heard then out[#out + 1] = ch end end
  table.sort(out)
  return out
end



function S.QueueText(st, text, channel, front, onSent)
  if type(text) ~= "string" or #text > S.MAX_MSG or not routeOpen(st, channel) then return false end
  enqueue(st, { msgs = { text }, i = 1, channel = channel, onSent = onSent }, front)
  return true
end


function S.HelloBN(st, channel, rows, newest)
  local env = st.env
  if not env.on() or not friendsOn(st) or not S.IsBN(channel) then return false end
  local e = st.bn[channel]
  if e and e.said then return false end
  if not e then e = {}; st.bn[channel] = e end
  e.said = clock(st)
  st.bnSaidN = st.bnSaidN + 1
  enqueue(st, { msgs = { S.HelloMsg(env.version, rows, newest) }, i = 1, channel = channel }, true)
  return true
end


function S.QueueRow(st, row, channel, noSeen, live)
  if not routeOpen(st, channel) then return false end

  if channel == "GUILD" and st.env.guildDead and st.env.guildDead() and not (st.env.guildTry and st.env.guildTry()) then
    if st.env.probeGuildSkip then st.env.probeGuildSkip() end
    return false
  end


  for i = #st.q, 1, -1 do
    local it = st.q[i]
    if it.row and it.channel == channel and it.key == row.key then
      if it.t >= row.t then
        if live then
          it.live = true
          if it.i == 1 and not it.sending then
            table.remove(st.q, i)
            table.insert(st.q, frontAt(st, true), it)
          end
        end
        return true
      elseif it.i == 1 and not it.sending then
        table.remove(st.q, i)
        st.qn = st.qn - #it.msgs
        rowDiscarded(st, it)
      end
    end
  end
  local payload = S.EncodeRow(row)
  local id = newId(st)
  local msgs = S.Chunks(id, payload)
  if not msgs then return false end


  local whisper = type(channel) == "string" and channel:sub(1, 8) == "WHISPER:"
  if S.ValidGuild(row.guild) and not whisper then msgs[#msgs + 1] = S.GuildMsg(id, row.guild) end
  local z = nil
  if z then table.insert(msgs, 1, z) end
  local y = z and S.LayerMsg(id, row.seen)
  if y then table.insert(msgs, 1, y) end
  enqueue(st, { msgs = msgs, i = 1, channel = channel, key = row.key, t = row.t, row = true, live = live }, live)
  return true
end


function S.SendHello(st, rows, newest, channels)
  local env = st.env
  if not env.on() then return 0 end
  local n = 0
  for _, ch in ipairs(channels or env.channels()) do
    if S.CHANNELS[ch] then
      enqueue(st, { msgs = { S.WantMsg(env.wantT0()) }, i = 1, channel = ch }, true)
      enqueue(st, { msgs = { S.HelloMsg(env.version, rows, newest) }, i = 1, channel = ch }, true)
      st.lastWant[ch] = clock(st)
      n = n + 1
    end
  end
  if n > 0 and env.markWant then env.markWant() end
  return n
end


function S.Push(st, row, live, sent, noSeen)
  local env = st.env
  if not env.on() then return 0 end
  local n = 0
  local function queue(ch)
    if live and S.RouteReadyAt(st, ch) > clock(st) then return end
    if not (sent and sent[ch] and sent[ch] >= row.t) and S.QueueRow(st, row, ch, noSeen, live) then n = n + 1 end
  end
  for _, ch in ipairs(env.channels()) do queue(ch) end
  for _, ch in ipairs(S.BNHeard(st)) do queue(ch) end
  for _, ch in ipairs(env.ownRoutes and env.ownRoutes() or {}) do queue(ch) end
  return n
end



local function notice(st)
  if st.noticed then return end
  st.noticed = true
  if st.env.notice then st.env.notice("A newer " .. HPI.BRAND .. " is out: a guildmate or group member has it.") end
end

local function peer(st, sender)
  if not st.peers[sender] then st.peers[sender] = true; st.peerN = st.peerN + 1 end
end


local function suppress(st, row, channel)
  if not st.heard[row.key] or st.heard[row.key] < row.t then st.heard[row.key] = row.t end


  local want = st.wants[channel]
  if want then
    want.heard = want.heard or {}
    local heard = want.heard
    if not heard[row.key] or heard[row.key] < row.t then heard[row.key] = row.t end
  end
  for i = #st.q, 1, -1 do
    local it = st.q[i]
    if it.row and it.channel == channel and it.key == row.key and it.t <= row.t and it.i == 1 and not it.sending then
      table.remove(st.q, i)
      st.qn = st.qn - #it.msgs
      rowDiscarded(st, it)
    end
  end
end

local function queueApply(st, row, sender, id, channel)
  for _, e in ipairs(st.applyQ) do
    if e.row.key == row.key and e.row.t == row.t then received(st, channel, "rejected", "duplicate"); return end
  end
  st.applyQ[#st.applyQ + 1] = { row = row, sender = sender, tries = 0, at = 0, id = id, channel = channel }
  while #st.applyQ > S.APPLY_CAP do
    local e = table.remove(st.applyQ, 1)
    received(st, e.channel, "rejected", "overflow")
    st.stats.dropped = st.stats.dropped + 1
  end
end

local function asmDrop(st, k)
  local a = st.asm[k]
  if not a then return end
  st.asm[k] = nil
  st.asmN = st.asmN - 1
  st.asmBy[a.sender] = (st.asmBy[a.sender] or 1) - 1
  if st.asmBy[a.sender] <= 0 then st.asmBy[a.sender] = nil end
end

local function onChunk(st, m, channel, sender)
  local now = clock(st)
  st.activity[channel] = now
  local k = sender .. "\1" .. m.id
  local a = st.asm[k]
  if a and a.n ~= m.n then
    asmDrop(st, k); st.stats.bad = st.stats.bad + 1; received(st, channel, "rejected", "row"); return
  end
  if not a then
    if (st.asmBy[sender] or 0) >= S.MAX_ASM_SENDER then
      st.stats.dropped = st.stats.dropped + 1; received(st, channel, "rejected", "overflow"); return
    end
    if st.asmN >= S.MAX_ASM then
      local oldK, oldT
      for key, e in pairs(st.asm) do if not oldT or e.t < oldT then oldK, oldT = key, e.t end end
      received(st, st.asm[oldK].channel, "rejected", "overflow")
      asmDrop(st, oldK)
      st.stats.dropped = st.stats.dropped + 1
    end
    a = { n = m.n, got = 0, parts = {}, t = now, sender = sender, channel = channel }
    st.asm[k] = a
    st.asmN = st.asmN + 1
    st.asmBy[sender] = (st.asmBy[sender] or 0) + 1
  end
  if a.parts[m.i] then return end
  a.parts[m.i] = m.payload
  a.got = a.got + 1
  if a.got < a.n then return end
  asmDrop(st, k)
  received(st, channel, "rows")
  if st.env.fromHub and st.env.fromHub(sender) then received(st, channel, "hubRows") end
  local row = S.DecodeRow(table.concat(a.parts), st.env.now(), HPI.GearDecode)
  if not row then st.stats.bad = st.stats.bad + 1; received(st, channel, "rejected", "row"); return end
  if row.self and not S.SenderIs(sender, row.key) then row.self = false end
  suppress(st, row, channel)

  local gw = st.guildWait[k]
  if gw then
    row.guild = gw.guild
    if not row.self then row.seen = gw.seen end
    if row.seen and gw.layer then row.seen.layer = gw.layer end
    st.guildWait[k] = nil; st.guildWaitN = st.guildWaitN - 1
  end
  queueApply(st, row, sender, m.id, channel)
end
S.ReceiveChunk = onChunk


local function onGuild(st, m, sender)
  for _, e in ipairs(st.applyQ) do
    if e.sender == sender and e.id == m.id then e.row.guild = m.guild; return end
  end
  local k = sender .. "\1" .. m.id
  if not st.guildWait[k] then
    if st.guildWaitN >= S.MAX_GUILD_WAIT then st.stats.dropped = st.stats.dropped + 1; return end
    st.guildWaitN = st.guildWaitN + 1
    st.guildWait[k] = {}
  end
  local w = st.guildWait[k]
  w.guild, w.t = m.guild, clock(st)
end


local function onSeen(st, m, sender)
  for _, e in ipairs(st.applyQ) do
    if e.sender == sender and e.id == m.id then
      if not e.row.self then e.row.seen = m.seen end
      return
    end
  end
  local k = sender .. "\1" .. m.id
  if not st.guildWait[k] then
    if st.guildWaitN >= S.MAX_GUILD_WAIT then st.stats.dropped = st.stats.dropped + 1; return end
    st.guildWaitN = st.guildWaitN + 1
    st.guildWait[k] = {}
  end
  local w = st.guildWait[k]
  w.seen, w.t = m.seen, clock(st)
end


local function onLayer(st, m, sender)
  for _, e in ipairs(st.applyQ) do
    if e.sender == sender and e.id == m.id then
      if type(e.row.seen) == "table" then e.row.seen.layer = m.layer end
      return
    end
  end
  local k = sender .. "\1" .. m.id
  if not st.guildWait[k] then
    if st.guildWaitN >= S.MAX_GUILD_WAIT then st.stats.dropped = st.stats.dropped + 1; return end
    st.guildWaitN = st.guildWaitN + 1
    st.guildWait[k] = {}
  end
  local w = st.guildWait[k]
  w.layer, w.t = m.layer, clock(st)
end


local function bnReply(st, channel, e, now)
  e.replied, e.replyDue = now, nil
  if not e.said then e.said = now; st.bnSaidN = st.bnSaidN + 1 end
  local rows, newest = 0, 0
  if st.env.stored then rows, newest = st.env.stored() end
  enqueue(st, { msgs = { S.HelloMsg(st.env.version, rows, newest, true) }, i = 1, channel = channel }, true)
end



local function onBNHello(st, m, channel)
  local now = clock(st)
  local e = st.bn[channel]
  if not (e and e.heard) then
    if st.bnHeardN >= S.BN_MAX_PEERS then st.stats.bnOver = st.stats.bnOver + 1; return false end
    if not e then e = {}; st.bn[channel] = e end
    st.bnHeardN = st.bnHeardN + 1
  end
  e.heard = now
  if not m.reply and (not e.said or now - e.said > S.BN_CROSS) then

    if (e.replied and now - e.replied < S.BN_REPLY_GAP) or not st.env.canSend() then e.replyDue = true
    else bnReply(st, channel, e, now) end
  end
  return true
end

function S.OnMessage(st, text, channel, sender)
  local env = st.env
  if not env.on() then return end
  local bn = S.IsBN(channel)
  if not S.CHANNELS[channel] and not bn then return end
  if bn and not friendsOn(st) then return end
  if not cleanText(sender, S.MAX_SENDER) then received(st, channel, "rejected", "sender"); return end
  if not bn and env.isOwn(sender) then
    st.stats.echo = st.stats.echo + 1
    received(st, channel, "echo")
    return
  end
  local m, why, proto = S.Parse(text)
  if not m then
    received(st, channel, "rejected", why)
    if why == "proto" then
      if proto and proto > S.PROTO then notice(st) end
    else
      st.stats.bad = st.stats.bad + 1
    end
    return
  end
  if m.kind == "Q" or m.kind == "A" then
    if (channel == "GUILD" or bn) and env.onAsk then env.onAsk(m, channel, sender) end
    return
  end
  if bn and m.kind == "H" and not onBNHello(st, m, channel) then return end
  peer(st, sender)
  if m.kind == "H" then
    if S.VersionNewer(m.version, env.version) then notice(st) end
    local last = st.lastWant[channel]
    if m.newest > env.wantT0() and (not last or clock(st) - last >= S.WANT_GAP) then
      st.lastWant[channel] = clock(st)
      enqueue(st, { msgs = { S.WantMsg(env.wantT0()) }, i = 1, channel = channel }, true)
    end
  elseif m.kind == "W" then
    local w = st.wants[channel]
    if w then
      w.heard = {}
      if m.t0 < w.t0 then w.t0 = m.t0 end
    else
      local r = env.rand()
      st.wants[channel] = { t0 = m.t0, at = clock(st) + S.WAIT_MIN + r * (S.WAIT_MAX - S.WAIT_MIN), defers = 0 }
    end
  elseif m.kind == "G" then
    onGuild(st, m, sender)
  elseif m.kind == "Z" then
    onSeen(st, m, sender)
  elseif m.kind == "Y" then
    onLayer(st, m, sender)
  else
    onChunk(st, m, channel, sender)
  end
end

local function sendOne(st, now)
  local flight = st.flight
  if flight and flight.result == nil then return end
  local item = flight and flight.item
  if not item then

    for i, it in ipairs(st.q) do
      if st.closed[it.channel] or (S.IsBN(it.channel) and not friendsOn(st)) or
        (type(it.channel) == 'string' and it.channel:sub(1, 8) == 'WHISPER:' and not routeOpen(st, it.channel)) then
        table.remove(st.q, i)
        st.qn = st.qn - (#it.msgs - it.i + 1)
        rowDiscarded(st, it)
        return
      end
      if S.RouteReadyAt(st, it.channel) <= now or (S.IsBN(it.channel) and not it.row and not st.routeRetry[it.channel]) then
        item = it
        if i > 1 then table.remove(st.q, i); table.insert(st.q, 1, it) end
        break
      end
    end
    if not item then return end
    flight = { item = item, at = now }
    st.flight, item.sending = flight, true
    local res = st.env.send(item.msgs[item.i], item.channel, function(outcome)
      if st.flight == flight and flight.result == nil then flight.result = outcome end
    end)
    S.BudgetTake(st.budget, now)
    if res == "pending" then
      if flight.result == nil then return end
    else flight.result = res end
  end
  local res = flight.result
  st.flight, item.sending = nil, nil
  if st.env.probeSent then st.env.probeSent(item.channel, res) end
  if res ~= "ok" and res ~= "unknown" then
    st.stats.refused = st.stats.refused + 1
    if res == "closed" then st.closed[item.channel] = true
    else st.routeRetry[item.channel] = now + (res == "throttle" and S.THROTTLE_HOLD or 30) end


    table.remove(st.q, 1)
    st.qn = st.qn - (#item.msgs - item.i + 1)
    if item.live or res == "closed" then rowDiscarded(st, item)
    else item.i = 1; enqueue(st, item) end
    return
  end
  st.routeRetry[item.channel] = nil
  st.stats.sent = st.stats.sent + 1
  item.i = item.i + 1
  st.qn = st.qn - 1
  if item.onSent then pcall(item.onSent, now); item.onSent = nil end
  if item.i > #item.msgs then
    table.remove(st.q, 1)
    if item.row then
      st.stats.rowsSent = st.stats.rowsSent + 1
      if st.env.rowSent then pcall(st.env.rowSent, item.key, item.t, item.channel) end
    end
  end
end

local function answerWants(st, now)
  for ch, w in pairs(st.wants) do
    if now >= w.at then
      local busy = st.activity[ch] and now - st.activity[ch] < S.QUIET
      if busy and w.defers < S.MAX_DEFER then
        w.at = now + S.QUIET
        w.defers = w.defers + 1
      elseif not routeOpen(st, ch) then
        st.wants[ch] = nil
      elseif ch == "GUILD" and st.env.guildDead and st.env.guildDead() then
        st.wants[ch] = nil
        if st.env.probeGuildSkip then st.env.probeGuildSkip("guildSkipWant") end
      else
        st.wants[ch] = nil
        local rows = st.env.answerRows(w.t0, S.ANSWER_MAX, w.heard or {}) or {}
        for i = 1, math.min(#rows, S.ANSWER_MAX) do S.QueueRow(st, rows[i], ch, i > S.SEEN_ANSWER) end
      end
    end
  end
end

local function applySome(st, now)
  if #st.applyQ == 0 or not st.env.canApply() then return end
  local keep = {}
  for _, t in ipairs(st.applyTimes) do if now - t < 1 then keep[#keep + 1] = t end end
  st.applyTimes = keep
  local i, did = 1, 0
  while #st.applyTimes < S.APPLY_PER_SEC and i <= #st.applyQ and did < S.APPLY_PER_TICK do
    local e = st.applyQ[i]
    if e.at > now then
      i = i + 1
    else
      did = did + 1
      table.remove(st.applyQ, i)
      st.applyTimes[#st.applyTimes + 1] = now
      local ok, res = pcall(st.env.apply, e.row, e.sender)
      if not ok then
        st.stats.bad = st.stats.bad + 1
        received(st, e.channel, "rejected", "error")
      elseif res == "wait" then
        e.tries = e.tries + 1
        if e.tries >= S.LOAD_TRIES then
          st.stats.notLoaded = st.stats.notLoaded + 1; received(st, e.channel, "rejected", "wait")
        else e.at = now + math.min(S.LOAD_GAP_MAX, S.LOAD_GAP * 2 ^ (e.tries - 1)); st.applyQ[#st.applyQ + 1] = e end
      elseif res == "applied" or res == "snap" or res == "old" then
        st.stats.rowsIn = st.stats.rowsIn + 1
        if res == "old" then received(st, e.channel, "rejected", "old") else received(st, e.channel, "applied") end
      else received(st, e.channel, "rejected", res)
      end
    end
  end
end


function S.Tick(st)
  local env = st.env
  if not env.on() then return end
  local now = clock(st)
  for k, a in pairs(st.asm) do
    if now - a.t > S.CHUNK_TTL then
      received(st, a.channel, "rejected", "expired"); asmDrop(st, k); st.stats.expired = st.stats.expired + 1
    end
  end
  for k, g in pairs(st.guildWait) do
    if now - g.t > S.CHUNK_TTL then st.guildWait[k] = nil; st.guildWaitN = st.guildWaitN - 1 end
  end
  local canSend = env.canSend()
  for ch, e in pairs(st.bn) do
    if e.replyDue and canSend and (not e.replied or now - e.replied >= S.BN_REPLY_GAP) and friendsOn(st) then
      bnReply(st, ch, e, now)
    end
  end
  if canSend then answerWants(st, now) end
  if st.flight or (#st.q > 0 and now >= st.holdUntil and canSend and S.BudgetReady(st.budget, now)) then sendOne(st, now) end
  applySome(st, now)
end


function S.Reopen(st)
  st.closed, st.routeRetry = {}, {}
  if st.env.routesChanged then pcall(st.env.routesChanged) end
end


function S.Clear(st)
  st.flight = nil
  st.q, st.qn, st.applyQ, st.wants, st.asm, st.asmN, st.asmBy = {}, 0, {}, {}, {}, 0, {}
  st.guildWait, st.guildWaitN = {}, 0
  if st.env.routesChanged then pcall(st.env.routesChanged) end
end

function S.Status(st)
  local s = st.stats
  return { peers = st.peerN, sent = s.sent, rowsSent = s.rowsSent, rowsIn = s.rowsIn, queue = st.qn, rowsQueued = #st.q,
    applyQ = #st.applyQ, bad = s.bad, dropped = s.dropped, expired = s.expired, echo = s.echo, notLoaded = s.notLoaded,
    refused = s.refused, bnHeard = st.bnHeardN, bnSaid = st.bnSaidN, bnOver = s.bnOver }
end







local READ = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }

local function ready(rec) return type(rec) == "table" and type(rec.q) == "number" and type(rec.ilvl) == "number" end

local function snapInto(db, key, rec, card, src, deps)
  if type(card) ~= "table" or card.partial or not deps.snapOf or not deps.snapMerge then return nil end
  local snap = deps.snapOf(rec, card, key)
  if type(snap) ~= "table" then return nil end
  snap.src = src
  return deps.snapMerge(db, key, snap)
end



function S.SeenInto(p, row, sender, now)
  local s = type(row) == "table" and not row.self and row.seen
  if type(p) ~= "table" or type(s) ~= "table" or type(s.t) ~= "number" or not cleanText(s.zone, S.MAX_ZONE) then return end
  if not cleanText(sender, S.MAX_SENDER) then return end
  if type(now) == "number" and (s.t > now + S.FUTURE or s.t < now - S.OLDEST) then return end
  local have = type(p.seenBy) == "table" and tonumber(p.seenBy.t) or nil
  if have and have >= s.t then return end
  p.seenBy = { t = s.t, zone = s.zone, sub = cleanText(s.sub, S.MAX_ZONE) and s.sub or nil, by = sender,
    layer = S.ValidLayer(s.layer) }
end

function S.ApplyRow(db, row, sender, deps)
  if type(db) ~= "table" or type(row) ~= "table" or type(deps) ~= "table" then return "bad" end
  if not S.ValidKey(row.key) then return "bad" end
  local provenance = S.ApplyProvenance and S.ApplyProvenance(db, row, sender)
  if provenance == false then return "bad" end



  if provenance == "reported" and S.Protected(db.players and db.players[row.key]) then return "protected" end
  if type(deps.ownKeys) == "table" and deps.ownKeys[string.lower(row.key)] then return "own" end
  local slots = row.slots or (deps.decode and deps.decode(row.gear))
  if type(slots) ~= "table" then return "bad" end
  local items, present, empty = {}, {}, {}
  for slot, link in pairs(slots) do
    if provenance then
      local id = type(link) == 'string' and tonumber(link:match('^item:(%d+)'))
      if not id or id < 1 or id > 9999999 then return 'bad' end
    end
    local rec = deps.readItem(link, slot)
    if type(rec) ~= "table" then return "bad" end
    if provenance and not S.SafeItem(rec) then return 'bad' end
    if not ready(rec) then return "wait" end
    items[slot], present[slot] = rec, true
  end
  for _, slot in ipairs(deps.readSlots or READ) do if not present[slot] then empty[slot] = true end end
  local talents
  if row.tal then talents = { points = { row.tal[1], row.tal[2], row.tal[3] }, spent = row.tal[1] + row.tal[2] + row.tal[3] } end
  local insp = { t = row.t, level = row.level, items = items, present = present, empty = empty, talents = talents,
    provenance = provenance }
  local src = row.self and "self" or "sync"
  local now = deps.now()
  db.players = db.players or {}
  local p = db.players[row.key]
  local have = type(p) == "table" and type(p.inspect) == "table" and tonumber(p.inspect.t) or nil
  if (have and have >= row.t) or now - row.t > S.FRESH_DAYS then

    if type(p) ~= "table" then return "stale" end
    if provenance == 'reported' then return 'old' end
    S.SeenInto(p, row, sender, now)
    local tmp = { name = p.name, sur = p.sur, realm = p.realm, class = row.class, level = row.level, inspect = insp,
      guild = row.guild or p.guild }
    tmp.verdict = deps.score and deps.score(tmp) or nil
    local card = deps.buildCard and deps.buildCard(tmp)
    local r = snapInto(db, row.key, tmp, card, src, deps)
    if r and deps.refresh then deps.refresh() end
    return r and "snap" or "old"
  end
  if type(p) ~= "table" then

    local name, part = string.match(row.key, "^([^%-]+)%-(.+)$")
    local real = deps.realm and deps.realm() or nil
    local sur = part ~= real and part or nil
    p = { name = name, sur = sur, realm = real, first = row.t, last = row.t, count = 0, seen = {}, rel = {}, note = "" }
    db.players[row.key] = p
  end
  local prev = p.inspect
  if type(prev) == "table" then
    if not insp.talents and prev.talents and prev.level == row.level then insp.talents = prev.talents end
    if prev.honor then insp.honor = prev.honor end
  end
  p.inspect, p.pts = insp, nil
  p.class, p.level = row.class, row.level
  if row.race then p.race = row.race end
  if row.sex then p.sex = row.sex end
  if S.ValidGuild(row.guild) then p.guild = row.guild end
  p.src, p.by = src, sender
  if provenance then
    p.provenance, p.hops = provenance, row.hops or 0
    p.originProvenance = row.originProvenance or row.provenance or provenance
  end
  S.SeenInto(p, row, sender, now)

  p.verdict = nil
  local card
  if provenance ~= 'reported' then
    p.verdict = deps.score and deps.score(p) or nil
    if deps.onCard and not provenance then deps.onCard(row.key); return "applied" end
    card = deps.cardFor and deps.cardFor(p)
    if provenance then p.pts = card end
  end
  if type(card) == "table" and not card.partial and provenance ~= 'reported' then
    snapInto(db, row.key, p, card, src, deps)
    if deps.records then deps.records(p, card, row.key, sender) end
  end
  if deps.refresh then deps.refresh() end
  return "applied"
end
