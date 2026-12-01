 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
local ADDON, HPI = ...

local A = {}
HPI.Ask = A

A.WINDOW, A.SEND_WAIT = 5, 120           
A.WAIT_MIN, A.WAIT_MAX = 0.3, 2          
A.ANSWER_GAP, A.ANSWER_LATE = 600, 4     
A.PENDING_CAP, A.SEEN_CAP = 20, 500      
A.ASK_PER_MIN, A.OPEN_CAP = 6, 8         
A.MAX_PLACE, A.MAX_AGE, A.MAX_MSG = 60, 400 * 86400, 255
A.FIELDS = { "grouped", "lastT", "lastPlace", "stars", "runs", "dps", "hps", "fights", "ilvl", "ilvlT", "seenT",
  "seenPlace" }
local KIND = { grouped = "count", lastT = "time", lastPlace = "place", stars = "stars", runs = "count", dps = "big",
  hps = "big", fights = "count", ilvl = "ilvl", ilvlT = "time", seenT = "time", seenPlace = "place" }

local function finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function round(v) return math.floor(v + 0.5) end
local function oneDecimal(v)
  local r = round(v * 10)
  if r % 10 == 0 then return tostring(r / 10) end
  return string.format("%d.%d", math.floor(r / 10), r % 10)
end

 
local function cutUtf8(s, max)
  if #s <= max then return s end
  local j = max
  while j > 0 and string.byte(s, j + 1) and string.byte(s, j + 1) >= 128 and string.byte(s, j + 1) < 192 do j = j - 1 end
  return string.sub(s, 1, j)
end
local function placeText(v, max)
  if type(v) ~= "string" then return "" end
  local s = string.gsub(v, "[|%c]", " ")
  s = string.gsub(string.gsub(s, "^%s+", ""), "%s+$", "")
  s = cutUtf8(s, max)
  return (string.gsub(s, "%s+$", ""))
end

 
local function encodeField(kind, v, now)
  if kind == "place" then return "" end
  if not finite(v) then return "" end
  if kind == "count" then
    if v < 0 or v > 99999 then return "" end
    return tostring(round(v))
  elseif kind == "big" then
    if v < 0 or v > 999999 then return "" end
    return tostring(round(v))
  elseif kind == "stars" then
    if v < 1 or v > 5 then return "" end
    return oneDecimal(v)
  elseif kind == "ilvl" then
    if v <= 0 or v > 400 then return "" end
    return oneDecimal(v)
  elseif kind == "time" then
    if not finite(now) then return "" end
    local age = math.max(0, round(now - v))
    if age > A.MAX_AGE then return "" end
    return tostring(age)
  end
  return ""
end

 
function A.Encode(key, ans, now)
  if type(ans) ~= "table" or type(key) ~= "string" then return nil end
  local f, any = {}, false
  for i, name in ipairs(A.FIELDS) do
    f[i] = encodeField(KIND[name], ans[name], now)
    if f[i] ~= "" then any = true end
  end
  if not any then return nil end
  local head = "1|A|" .. key .. "|"
  local text = head .. table.concat(f, "|")
   
  local order = { 12, 3 }
  for _, i in ipairs(order) do
    if #text <= A.MAX_MSG then break end
    local over = #text - A.MAX_MSG
    f[i] = placeText(f[i], math.max(0, #f[i] - over))
    text = head .. table.concat(f, "|")
  end
  if #text > A.MAX_MSG then return nil end
  for _, v in ipairs(f) do if v ~= "" then return text end end
  return nil
end

local function num(s, pattern, maxLen)
  if type(s) ~= "string" or #s > maxLen or not string.match(s, pattern) then return nil end
  return tonumber(s)
end

 
function A.Decode(rest, now)
  if type(rest) ~= "string" or #rest > A.MAX_MSG then return nil end
  local f, i = {}, 1
  while true do
    local j = string.find(rest, "|", i, true)
    if not j then f[#f + 1] = string.sub(rest, i); break end
    f[#f + 1] = string.sub(rest, i, j - 1)
    i = j + 1
  end
  if #f ~= #A.FIELDS then return nil end
  local out, any = {}, false
  for k, name in ipairs(A.FIELDS) do
    local s, kind, v = f[k], KIND[name], nil
    if s ~= "" then
      if kind == "place" then
        if #s > A.MAX_PLACE or string.find(s, "%c") then return nil end
        v = s
      elseif kind == "count" then v = num(s, "^%d+$", 5)
      elseif kind == "big" then v = num(s, "^%d+$", 6)
      elseif kind == "stars" then
        v = num(s, "^%d%.?%d?$", 3)
        if v and (v < 1 or v > 5 or string.match(s, "%.$")) then v = nil end
      elseif kind == "ilvl" then
        v = num(s, "^%d+%.?%d?$", 5)
        if v and (v <= 0 or v > 400 or string.match(s, "%.$")) then v = nil end
      elseif kind == "time" then
        local age = num(s, "^%d+$", 9)
        if age and age <= A.MAX_AGE and finite(now) then v = now - age end
      end
      if v == nil then return nil end
      out[name] = v
      any = true
    end
  end
  return any and out or nil
end

 
 
 
function A.New(env)
  return { env = env, open = {}, openN = 0, askTimes = {}, due = {}, seen = {}, seenN = 0,
    stats = { asked = 0, answered = 0, heard = 0, late = 0, bad = 0, refused = 0 } }
end

local function lower(s) return string.lower((string.gsub(tostring(s), " ", "-"))) end

local function finish(st, key)
  local a = st.open[key]
  if not a then return end
  st.open[key] = nil
  st.openN = st.openN - 1
  if a.onDone then pcall(a.onDone, a.n) end
end

 
function A.Ask(st, key, onAnswer, onDone)
  local env = st.env
  if not env.syncOn() then return false, "Sync is off (Settings, Sharing and sync)." end
  if not env.askOn() then return false, "Asking other addon users is off (Settings, Sharing and sync)." end
  if not (HPI.Sync and HPI.Sync.ValidKey(key)) then return false, "That is not a player name the addon knows." end
  local now = env.clock()
  local a = st.open[key]
  if a then  
    a.onAnswer, a.onDone = onAnswer, onDone
    return true
  end
  local routes = env.routes() or {}
  if #routes == 0 then
    return false, "No one to ask: you are not in a guild and no Battle.net friend with " .. HPI.BRAND .. " has said hello."
  end
  local keep = {}
  for _, t in ipairs(st.askTimes) do if now - t < 60 then keep[#keep + 1] = t end end
  st.askTimes = keep
  if #keep >= A.ASK_PER_MIN then return false, "Too many asks this minute; try again in a moment." end
  if st.openN >= A.OPEN_CAP then return false, "Too many asks open; wait a few seconds." end
  a = { key = key, onAnswer = onAnswer, onDone = onDone, asked = now, sentAt = nil, from = {}, n = 0 }
  local function sent(t) if not a.sentAt then a.sentAt = t end end
  local queued = 0
  for _, ch in ipairs(routes) do
    if env.queue(HPI.Sync.AskMsg(key), ch, sent) then queued = queued + 1 end
  end
  if queued == 0 then return false, "No one to ask right now." end
  st.open[key] = a
  st.openN = st.openN + 1
  st.askTimes[#st.askTimes + 1] = now
  st.stats.asked = st.stats.asked + 1
  if env.inFight() then return false, "In a fight: the ask goes out when the fight ends." end
  return true
end

local function onQ(st, m, channel, sender)
  local env = st.env
  if not env.syncOn() or not env.answerOn() then return end
  local fn = env.answerFn()
  if type(fn) ~= "function" then return end
  local now = env.clock()
  local rk = lower(sender) .. "\1" .. m.key
  local last = st.seen[rk]
  if last and now - last < A.ANSWER_GAP then st.stats.refused = st.stats.refused + 1; return end
  for _, d in ipairs(st.due) do if d.rk == rk then return end end
  if #st.due >= A.PENDING_CAP then st.stats.refused = st.stats.refused + 1; return end
  st.due[#st.due + 1] = { rk = rk, key = m.key, channel = channel, got = now,
    at = now + A.WAIT_MIN + (env.rand() or 0) * (A.WAIT_MAX - A.WAIT_MIN) }
end

local function remember(st, rk, now)
  if not st.seen[rk] then
    if st.seenN >= A.SEEN_CAP then
      for k, t in pairs(st.seen) do if now - t >= A.ANSWER_GAP then st.seen[k] = nil; st.seenN = st.seenN - 1 end end
      if st.seenN >= A.SEEN_CAP then return end
    end
    st.seenN = st.seenN + 1
  end
  st.seen[rk] = now
end

local function onA(st, m, channel, sender)
  local a = st.open[m.key]
  if not a then return end
  local now = st.env.clock()
  if not a.sentAt or now > a.sentAt + A.WINDOW then st.stats.late = st.stats.late + 1; return end
  local ans = A.Decode(m.rest, st.env.now())
  if not ans then st.stats.bad = st.stats.bad + 1; return end
  local name = st.env.name(sender, channel) or sender
  local id = lower(name)
  if a.from[id] then return end
  a.from[id] = true
  a.n = a.n + 1
  st.stats.heard = st.stats.heard + 1
  if a.onAnswer then pcall(a.onAnswer, ans, name) end
end

 
function A.OnMessage(st, m, channel, sender)
  if type(m) ~= "table" then return end
  if channel ~= "GUILD" and not (HPI.Sync and HPI.Sync.IsBN(channel)) then return end
  if m.kind == "Q" then onQ(st, m, channel, sender) elseif m.kind == "A" then onA(st, m, channel, sender) end
end

local function answerDue(st, now)
  local env = st.env
  local i = 1
  while i <= #st.due do
    local d = st.due[i]
    if now - d.got > A.ANSWER_LATE then
      table.remove(st.due, i)
      st.stats.late = st.stats.late + 1
    elseif now >= d.at and env.canSend() and not env.inFight() then
      table.remove(st.due, i)
      remember(st, d.rk, now)
      local fn = env.answerFn()
      local ok, ans = false, nil
      if type(fn) == "function" then ok, ans = pcall(fn, d.key) end
      local text = ok and type(ans) == "table" and A.Encode(d.key, ans, env.now()) or nil
      if text and env.queue(text, d.channel) then st.stats.answered = st.stats.answered + 1 end
    else
      i = i + 1
    end
  end
end

 
function A.Tick(st)
  local now = st.env.clock()
  local ended = {}
  for key, a in pairs(st.open) do
    if (a.sentAt and now >= a.sentAt + A.WINDOW) or (not a.sentAt and now - a.asked > A.SEND_WAIT) then
      ended[#ended + 1] = key
    end
  end
  for _, key in ipairs(ended) do finish(st, key) end
  if #st.due > 0 then answerDue(st, now) end
end

function A.Status(st)
  local s = st.stats
  return { open = st.openN, waiting = #st.due, asked = s.asked, answered = s.answered, heard = s.heard, late = s.late,
    bad = s.bad, refused = s.refused }
end

 
 
local handler
function A.Handler() return handler end
function HPI.NetOnAsk(fn)
  if type(fn) == "function" then handler = fn end
end

 
 
 
function HPI.NetAsk(key, onAnswer, onDone)
  local W = HPI.SyncWireState
  local st = W and W.ask
  if not st then return false, "Sync is not running." end
  local ok, a, b = pcall(A.Ask, st, key, onAnswer, onDone)
  if not ok then return false, "The ask could not be sent." end
  return a, b
end
