


















local ADDON, HPI = ...

HPI.PCT_BANDS = { { 100, "e5cc80", "gold" }, { 99, "e268a8", "pink" }, { 95, "ff8000", "orange" },
  { 75, "a335ee", "purple" }, { 50, "0070ff", "blue" }, { 25, "1eff00", "green" }, { -math.huge, "666666", "grey" } }
HPI.PCT_MIN_SEEN = 10
HPI.GUILD_TOP = 25
HPI.GUILD_RANKED = 25
HPI.GUILD_MIN_RANKED = 3
HPI.PCT_REBUILD = 300
HPI.PCT_GEN_GAP = 120

local function num(v) return type(v) == "number" and v == v end
local function str(v) return type(v) == "string" and v ~= "" end

function HPI.PercentileColor(pct)
  if not num(pct) then return HPI.PCT_BANDS[#HPI.PCT_BANDS][2], "grey" end
  for _, b in ipairs(HPI.PCT_BANDS) do if pct >= b[1] then return b[2], b[3] end end
  return HPI.PCT_BANDS[#HPI.PCT_BANDS][2], "grey"
end

function HPI.PercentileOf(rank, n)
  if not (num(rank) and num(n)) or n < 1 then return nil end
  if n <= 1 or rank <= 1 then return 100 end
  local p = math.floor(100 * (n - rank) / (n - 1))
  if p >= 100 then p = 99 end
  if p < 0 then p = 0 end
  return p
end

function HPI.PercentileWords(pct)
  if not num(pct) then return nil end
  if pct >= 100 then return "#1" end
  if pct >= 50 then return "top " .. math.max(1, math.ceil(100 - pct)) .. "%" end
  return "bottom " .. math.max(1, math.ceil(pct + 1)) .. "%"
end


local function usable(card)
  return type(card) == "table" and card.v == HPI.CARD_V and card.wv == HPI.WEIGHTS_VERSION and not card.partial and
    num(card.points) and card.class ~= nil and card.spec ~= nil
end
HPI.PctCardUsable = usable
local function levelOf(p, card)
  local l = p.level
  if not num(l) and type(p.inspect) == "table" then l = p.inspect.level end
  if not num(l) then l = card.level end
  return num(l) and l or nil
end
local function valueOf(p, card)
  local raw = HPI.ScoreRaw(card)
  local v = HPI.RankValue and HPI.RankValue(p, card) or raw
  return num(v) and v or raw
end
local function desc(a, b) return a > b end
local function countAbove(arr, v)
  local lo, hi = 1, #arr + 1
  while lo < hi do
    local mid = math.floor((lo + hi) / 2)
    if arr[mid] > v then lo = mid + 1 else hi = mid end
  end
  return lo - 1
end
HPI.PctCountAbove = countAbove



local pctKeys = {}
function HPI.PctBuild(players, y)
  local out = { spec = {}, guild = {}, ranked = {} }
  local byGuild = {}
  players = type(players) == "table" and players or {}
  local keys, nk = HPI.KeysOf(players, not y and pctKeys or nil, y)
  for ki = 1, nk do
    if y and ki % 8 == 0 then y() end
    local p = players[keys[ki]]
    local card = type(p) == "table" and p.pts
    if usable(card) and not card.guessed and (not HPI.RankEligible or HPI.RankEligible(p)) then
      local v = valueOf(p, card)
      local lvl = levelOf(p, card)
      if lvl then
        local k = tostring(card.class) .. ":" .. tostring(HPI.RankSpec(card.spec, lvl))
        local a = out.spec[k]
        if not a then a = {}; out.spec[k] = a end
        a[#a + 1] = HPI.LevelValue(v, card.class, card.spec, lvl)
      end
      if str(p.guild) then
        local g = byGuild[p.guild]
        if not g then g = {}; byGuild[p.guild] = g end
        g[#g + 1] = v
      end
    end
  end
  if not y then for i = 1, nk do pctKeys[i] = nil end end

  if HPI.BoardList then
    local list
    if y then list = HPI.BoardList(y)
    else
      local ok, rows = pcall(HPI.BoardList)
      if ok then list = rows end
    end
    for li, r in ipairs(type(list) == "table" and list or {}) do
      if y and li % 8 == 0 then y() end
      local p = players[r.key]
      local c = type(p) == "table" and p.pts or nil
      local counted = usable(c) and not c.guessed and c.spec == r.spec
      local v = not counted and HPI.BoardListPoints(r) or nil
      if v then
        if num(r.level) then
          local k = tostring(r.class) .. ":" .. tostring(HPI.RankSpec(r.spec, r.level))
          local a = out.spec[k]
          if not a then a = {}; out.spec[k] = a end
          a[#a + 1] = HPI.LevelValue(v, r.class, r.spec, r.level)
        end
        if str(r.guild) and not usable(c) then
          local g = byGuild[r.guild]
          if not g then g = {}; byGuild[r.guild] = g end
          g[#g + 1] = v
        end
      end
    end
  end
  for _, a in pairs(out.spec) do
    if y then y() end
    HPI.SortSliced(a, desc, y)
  end
  local yn = 0
  for name, vals in pairs(byGuild) do
    yn = yn + 1
    if y and yn % 8 == 0 then y() end
    HPI.SortSliced(vals, desc, y)
    local n = math.min(#vals, HPI.GUILD_TOP)
    local sum = 0
    for i = 1, n do sum = sum + vals[i] end
    local e = { avg = sum / n, n = n, seen = #vals, vals = vals }
    e.ranked = e.seen >= HPI.GUILD_RANKED
    out.guild[name] = e
    if e.ranked then out.ranked[#out.ranked + 1] = e.avg end
  end
  HPI.SortSliced(out.ranked, desc, y)
  local of = #out.ranked
  yn = 0
  for _, e in pairs(out.guild) do
    yn = yn + 1
    if y and yn % 8 == 0 then y() end
    local above = countAbove(out.ranked, e.avg)
    if e.ranked then e.rank, e.of = above + 1, of end
    if of >= HPI.GUILD_MIN_RANKED then
      e.pct = HPI.PercentileOf(above + 1, e.ranked and of or of + 1)
      e.hex = HPI.PercentileColor(e.pct)
    else
      e.few = true
      e.hex = HPI.RatScoreHex and HPI.RatScoreHex(e.avg) or "ffffff"
      if e.hex == "9d9d9d" then e.hex = "666666" end
    end
  end
  return out
end

local IX = { idx = nil, at = nil, gen = nil, db = nil }
HPI.PctState = IX

local PF = { started = false, ready = false }
HPI.PctFirst = PF
HPI.PCT_FIRST_AFTER, HPI.PCT_FIRST_RETRY = 30, 5
local function firstTry()
  if IX.idx or not HPI.db then return end
  if HPI.CanCompute and not HPI.CanCompute() then HPI.PerfAfter("Percentile", HPI.PCT_FIRST_RETRY, firstTry); return end
  PF.ready = true
  HPI.PctSliced(HPI.db)
end
function HPI.PctFirstStart()
  if PF.started or IX.idx then return end

  PF.started = true
  PF.at = HPI.Clock and HPI.Clock() or 0
  HPI.PerfAfter("Percentile", HPI.PCT_FIRST_AFTER, firstTry)
end
function HPI.PctForget()
  if IX.job then
    IX.job.cancelled = true
    if IX.job.inner then IX.job.inner.cancelled = true end
    IX.job = nil
  end
  IX.request, IX.pending = nil, false
  IX.idx, IX.at = nil, nil
end


local function pctRun(work, done)
  local h = { sliceJob = true, done = false }
  local function finish(result)
    h.done = true
    done(result, h)
  end

  local launch = HPI.PerfFn("Percentile", function()
    h.inner = HPI.SliceRun("Percentile", work, finish)
  end)
  local start
  start = HPI.TimerErrorGuard("Percentile", function()
    if h.cancelled or HPI.OFF then return finish(nil) end
    if HPI.CanCompute and not HPI.CanCompute() then return C_Timer.After(0.5, start) end
    launch()
  end)
  C_Timer.After(HPI.STAGGER_GAP, start)
  return h
end
function HPI.PctSliced(db)
  local players = db.players
  if IX.job and not IX.job.done then
    if not IX.job.cancelled and IX.job.db == db and IX.job.players == players then return IX.job end
    IX.job.cancelled = true
    if IX.job.inner then IX.job.inner.cancelled = true end
  end
  local gen, at, old = HPI.RECORDS_GEN, HPI.Clock and HPI.Clock() or 0, IX.idx
  local boardGen
  local h = pctRun(function(y)

    gen, at = HPI.RECORDS_GEN, HPI.Clock and HPI.Clock() or 0
    if y and HPI.BoardList then HPI.BoardList(y) end
    boardGen = HPI.BOARD_LIST_GEN
    return HPI.PctBuild(players, y)
  end, function(idx, job)
    if IX.job == job then IX.job = nil end
    if not idx or job.cancelled or HPI.db ~= db or db.players ~= players then return end
    IX.idx, IX.at, IX.gen, IX.db, IX.boardGen, IX.players = idx, at, gen, db, boardGen, players
    if IX.idx ~= old and HPI.PlatesRefreshSoon then pcall(HPI.PlatesRefreshSoon, 0.3) end
  end)
  if not h.done then h.db, h.players = db, players; IX.job = h end
  return h
end
function HPI.PctIndex(force, sync, slice)
  local db = HPI.db
  if type(db) ~= "table" then return nil end
  local now = HPI.Clock and HPI.Clock() or 0
  local kept = IX.db == db and IX.players == db.players and IX.idx or nil
  if not kept then
    if not PF.started then HPI.PctFirstStart() end

    if PF.started and now - (PF.at or 0) >= HPI.PCT_FIRST_AFTER then PF.ready = true end
    if (force or PF.ready) and not HPI.OFF then return nil, HPI.PctSliced(db) end
    return nil
  end
  local age = IX.at and now - IX.at or HPI.PCT_REBUILD
  local changed = IX.gen ~= HPI.RECORDS_GEN or IX.boardGen ~= HPI.BOARD_LIST_GEN
  local stale = force or changed or age >= HPI.PCT_REBUILD or age < 0
  if stale and not HPI.OFF then
    local wait = not force and changed and math.max(0, HPI.PCT_GEN_GAP - age) or 0
    if (slice or sync or force) and wait == 0 then return kept, HPI.PctSliced(db) end
    if not IX.pending and not (IX.job and not IX.job.done) then
      IX.pending = true
      local request = {}
      IX.request = request
      C_Timer.After(math.max(HPI.STAGGER_GAP, wait), function()
        if IX.request ~= request then return end
        IX.request, IX.pending = nil, false
        if HPI.OFF or HPI.db ~= db or IX.players ~= db.players then return end

        local elapsed = (HPI.Clock and HPI.Clock() or 0) - (IX.at or 0)
        local dirty = IX.gen ~= HPI.RECORDS_GEN or IX.boardGen ~= HPI.BOARD_LIST_GEN
        if (dirty and elapsed >= HPI.PCT_GEN_GAP) or elapsed >= HPI.PCT_REBUILD then HPI.PctSliced(db) end
      end)
    end
  end
  return kept
end

function HPI.SpecPercentileOf(class, spec, value, level, shown)
  if not (class and spec and num(value)) then return nil, { few = true, n = 0 } end
  local idx = HPI.PctIndex()
  local a = idx and idx.spec[tostring(class) .. ":" .. tostring(HPI.RankSpec(spec, level))]
  if not shown then value = HPI.LevelValue(value, class, spec, level) end
  local n = a and #a or 0
  if n < HPI.PCT_MIN_SEEN then return nil, { few = true, n = n } end
  local rank = countAbove(a, value) + 1
  local nn = math.max(n, rank)
  return HPI.PercentileOf(rank, nn), { rank = rank, n = nn }
end

function HPI.SpecPercentile(id)
  local db = HPI.db
  if not (db and id) then return nil, { few = true, n = 0 } end
  local p, card
  local me = HPI.PlayerGUID and HPI.PlayerGUID()
  if (me and id == me) or (HPI.OwnKey and id == HPI.OwnKey()) then
    card = HPI.OwnCard and HPI.OwnCard() or nil
  else
    p = db.players[id]
    if not p and HPI.KeyForGUID then
      local k = HPI.KeyForGUID(id)
      p = k and db.players[k]
    end
    if HPI.RankEligible and not HPI.RankEligible(p) then return nil, { few = true, n = 0 } end
    card = type(p) == "table" and p.pts or nil
  end
  if not (type(card) == "table" and num(card.points) and not card.partial) then return nil, { few = true, n = 0 } end
  local v = valueOf(p, card)
  local pct, info = HPI.SpecPercentileOf(card.class, card.spec, v, HPI.RowLevel(p, card))
  info.points, info.class, info.spec = card.points, card.class, card.spec
  return pct, info
end


HPI.PCT_GREY = "666666"
local function oneGrey(hex)
  if type(hex) ~= "string" then return HPI.PCT_GREY end
  hex = hex:gsub("^#", ""):lower()
  if hex == "9d9d9d" then return HPI.PCT_GREY end
  return hex
end
function HPI.RatScoreHexFor(points, class, spec, level, shown)
  if not num(points) then return HPI.PCT_GREY, nil, true end
  if not shown then points = HPI.LevelValue(points, class, spec, level) end
  local pct = HPI.SpecPercentileOf(class, spec, points, level, true)
  if pct then return (HPI.PercentileColor(pct)), pct, false end
  return oneGrey(HPI.RatScoreHex and HPI.RatScoreHex(points) or "ffffff"), nil, true
end

function HPI.GuildStat(guild)
  if not str(guild) then return nil end
  local idx = HPI.PctIndex()
  return idx and idx.guild[guild] or nil
end
function HPI.GuildHex(guild)
  if HPI.db and HPI.db.settings and HPI.db.settings.guildColor == false then return nil end
  local e = HPI.GuildStat(guild)
  return e and e.hex or nil
end


function HPI.GuildPlace(guild, value)
  if not num(value) then return nil end
  local e = HPI.GuildStat(guild)
  local vals = e and e.vals
  if type(vals) ~= "table" or #vals == 0 then return nil end
  local rank = countAbove(vals, value) + 1
  return rank, math.max(#vals, rank)
end

function HPI.GuildMark(guild)
  local e = HPI.GuildStat(guild)
  if not e then return "" end
  if not e.ranked then return "(" .. e.seen .. " seen)" end
  if num(e.rank) and num(e.of) then return "#" .. e.rank .. " of " .. e.of end
  return ""
end
