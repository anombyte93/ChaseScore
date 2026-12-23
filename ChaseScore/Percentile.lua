


















local ADDON, HPI = ...

HPI.PCT_BANDS = { { 100, "e5cc80", "gold" }, { 99, "e268a8", "pink" }, { 95, "ff8000", "orange" },
  { 75, "a335ee", "purple" }, { 50, "0070ff", "blue" }, { 25, "1eff00", "green" }, { -math.huge, "666666", "grey" } }
HPI.PCT_MIN_SEEN = 10
HPI.GUILD_TOP = 25
HPI.GUILD_RANKED = 25
HPI.GUILD_MIN_RANKED = 3
HPI.PCT_REBUILD = 60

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
  local keys, nk = HPI.KeysOf(players, not y and pctKeys or nil)
  for ki = 1, nk do
    if y and ki % 32 == 0 then y() end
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
    local okL, list = pcall(HPI.BoardList)
    for li, r in ipairs(okL and type(list) == "table" and list or {}) do
      if y and li % 64 == 0 then y() end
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
    table.sort(a, desc)
  end
  local yn = 0
  for name, vals in pairs(byGuild) do
    yn = yn + 1
    if y and yn % 64 == 0 then y() end
    table.sort(vals, desc)
    local n = math.min(#vals, HPI.GUILD_TOP)
    local sum = 0
    for i = 1, n do sum = sum + vals[i] end
    local e = { avg = sum / n, n = n, seen = #vals, vals = vals }
    e.ranked = e.seen >= HPI.GUILD_RANKED
    out.guild[name] = e
    if e.ranked then out.ranked[#out.ranked + 1] = e.avg end
  end
  table.sort(out.ranked, desc)
  local of = #out.ranked
  for _, e in pairs(out.guild) do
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
function HPI.PctForget() IX.idx, IX.at = nil, nil end





function HPI.PctSliced(db)
  if IX.job and not IX.job.done then return IX.job end
  local gen, at, old = HPI.RECORDS_GEN, HPI.Clock and HPI.Clock() or 0, IX.idx
  local h = HPI.SliceRun("Percentile", function(y) return HPI.PctBuild(db.players, y) end, function(idx, job)
    if IX.job == job then IX.job = nil end
    if not idx or job.cancelled or HPI.db ~= db then return end
    IX.idx, IX.at, IX.gen, IX.db = idx, at, gen, db

    if IX.idx ~= old and HPI.PlatesRefreshSoon then pcall(HPI.PlatesRefreshSoon, 0.3) end
  end)
  if not h.done then IX.job = h end
  return h
end
function HPI.PctIndex(force, sync, slice)
  local db = HPI.db
  if type(db) ~= "table" then return nil end
  local now = HPI.Clock and HPI.Clock() or 0
  local stale = force or not IX.idx or IX.db ~= db or IX.gen ~= HPI.RECORDS_GEN or not IX.at or
    now - IX.at >= HPI.PCT_REBUILD
  if stale and (IX.idx == nil or not HPI.CanCompute or HPI.CanCompute()) then
    if slice and not force and IX.idx ~= nil and IX.db == db and HPI.StaggerOn and HPI.StaggerOn() then
      return IX.idx, HPI.PctSliced(db)
    end
    if not force and not sync and IX.idx ~= nil and IX.db == db and HPI.StaggerOn and HPI.StaggerOn() then
      if not IX.pending then
        IX.pending = true
        HPI.PerfAfter("Percentile", HPI.STAGGER_GAP, function()
          IX.pending = false
          if HPI.db ~= db then return end
          if HPI.CanCompute and not HPI.CanCompute() then return end
          HPI.PctSliced(db)
        end)
      end
      return IX.idx
    end
    if IX.job then IX.job.cancelled = true; IX.job = nil end
    local ok, idx = pcall(HPI.PctBuild, db.players)
    if ok and idx then IX.idx, IX.at, IX.gen, IX.db = idx, now, HPI.RECORDS_GEN, db end
  end
  return IX.idx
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
