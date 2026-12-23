










local ADDON, HPI = ...

HPI.PLATE_GOLD = "ffd100"
HPI.PLATE_HOLDER_TTL = 30
HPI.PLATE_STATS = { builds = 0, holderBuilds = 0 }
HPI.PLATE_CROWN = "Interface\\GroupFrame\\UI-Group-LeaderIcon"
HPI.PLATE_STAT_MODES = { records = true, all = true, off = true }


HPI.PLATE_SILVER = "c8ccd4"
HPI.PLATE_GUILD_MIN = 3
HPI.PLATE_CARDS_GEN = 0

function HPI.PlateCardsChanged() HPI.PLATE_CARDS_GEN = HPI.PLATE_CARDS_GEN + 1 end
HPI.PLATE_CARDS_SOFT = 0
function HPI.PlateCardsChangedSoft() HPI.PLATE_CARDS_SOFT = HPI.PLATE_CARDS_SOFT + 1 end


if type(HPI.RECORD_STAT_WORD) == "table" and HPI.RECORD_STAT_WORD.AP_TOTAL == nil then
  HPI.RECORD_STAT_WORD.AP_TOTAL = "Total attack power"
end

local GOLD_FIELDS = { SPELL_POWER = true, CRIT = true, AP_TOTAL = true }

local function plainNum(v) return type(v) == "number" and v == v end



local function signature(map)
  local ids = {}
  for id, h in pairs(map) do
    local f = {}
    for k, v in pairs(h) do
      if type(v) == "table" then for sk in pairs(v) do f[#f + 1] = k .. "=" .. sk end
      else f[#f + 1] = k .. "=" .. tostring(v) end
    end
    table.sort(f)
    ids[#ids + 1] = id .. "{" .. table.concat(f, ",") .. "}"
  end
  table.sort(ids)
  return table.concat(ids, ";")
end
local holders = { records = nil, gen = -1, t = nil, map = nil, sig = nil }

local function mark(map, R, field, sub)
  if type(R) ~= "table" or not plainNum(R.v) then return end
  local seen = {}
  for _, id in ipairs({ R.guid, R.key }) do
    if type(id) == "string" and id ~= "" and not seen[id] then
      seen[id] = true
      local h = map[id]
      if not h then h = { n = 0 }; map[id] = h end
      h.n = h.n + 1
      if sub then
        h[field] = h[field] or {}
        h[field][sub] = true
      elseif GOLD_FIELDS[field] then
        h[field] = true
      end
    end
  end
end

function HPI.PlateHolders(records, now)
  if type(records) ~= "table" then return {} end
  local fresh = holders.map and holders.records == records and holders.gen == HPI.RECORDS_GEN and
    not (plainNum(now) and plainNum(holders.t) and now - holders.t > HPI.PLATE_HOLDER_TTL)
  if fresh then return holders.map end
  local map = {}
  for specKey, e in pairs(type(records.spec) == "table" and records.spec or {}) do
    if type(e) == "table" then
      mark(map, e.points, "points", specKey)
      mark(map, e.ilvl, "ilvl", specKey)
    end
  end
  for _, c in pairs(type(records.class) == "table" and records.class or {}) do
    if type(c) == "table" then for tok, R in pairs(c) do mark(map, R, tok) end end
  end

  local sig = signature(map)
  if holders.map and holders.records == records and holders.sig == sig then map = holders.map end
  holders.records, holders.gen, holders.t, holders.map, holders.sig = records, HPI.RECORDS_GEN,
    plainNum(now) and now or nil, map, sig
  HPI.PLATE_STATS.holderBuilds = HPI.PLATE_STATS.holderBuilds + 1
  return map
end





local gbest = { players = nil, gen = -1, t = nil, map = nil, sig = nil }
local function usableCard(card)
  return type(card) == "table" and card.v == HPI.CARD_V and card.wv == HPI.WEIGHTS_VERSION and not card.partial and
    type(card.totals) == "table"
end
function HPI.PlateGuildBests(players, now)
  if type(players) ~= "table" then return {} end
  local fresh = gbest.map and gbest.players == players and gbest.gen == HPI.PLATE_CARDS_GEN and
    not (plainNum(now) and plainNum(gbest.t) and now - gbest.t > HPI.PLATE_HOLDER_TTL)
  if fresh then return gbest.map end
  local byGuild = {}
  for key, p in pairs(players) do
    if type(p) == "table" and type(p.guild) == "string" and p.guild ~= "" and usableCard(p.pts) and
      (not HPI.RankEligible or HPI.RankEligible(p)) then
      local g = byGuild[p.guild]
      if not g then g = {}; byGuild[p.guild] = g end
      g[#g + 1] = { key = key, p = p, c = p.pts }
    end
  end
  local map = {}
  local function give(m, field, sub)
    for _, id in ipairs({ HPI.RowId and HPI.RowId(m.p, m.key) or nil, m.key }) do
      if type(id) == "string" and id ~= "" then
        local h = map[id]
        if not h then h = { n = 0 }; map[id] = h end
        if sub then
          h[field] = h[field] or {}
          if not h[field][sub] then h[field][sub] = true; h.n = h.n + 1 end
        elseif not h[field] then h[field] = true; h.n = h.n + 1 end
      end
    end
  end
  for _, members in pairs(byGuild) do
    if #members >= HPI.PLATE_GUILD_MIN then
      local best = {}
      local function consider(gk, v, m)
        if not plainNum(v) or v <= 0 then return end
        local b = best[gk]
        if not b or v > b.v + 1e-9 then best[gk] = { v = v, list = { m } }
        elseif math.abs(v - b.v) <= 1e-9 then b.list[#b.list + 1] = m end
      end
      for _, m in ipairs(members) do
        local c = m.c
        local sk = tostring(c.class) .. ":" .. tostring(c.spec)
        consider("points\0" .. sk, HPI.ScoreRaw(c), m)
        consider("ilvl\0" .. sk, c.ilvl, m)
        consider("SPELL_POWER\0" .. tostring(c.class), c.totals.SPELL_POWER, m)
        consider("CRIT\0" .. tostring(c.class), c.totals.CRIT, m)
        consider("AP_TOTAL\0" .. tostring(c.class), HPI.ApTotal and HPI.ApTotal(c.class, c.totals), m)
      end
      for gk, b in pairs(best) do
        local field, sub = gk:match("^(.-)%z(.*)$")
        for _, m in ipairs(b.list) do give(m, field, (field == "points" or field == "ilvl") and sub or nil) end
      end
    end
  end
  local sig = signature(map)
  if gbest.map and gbest.players == players and gbest.sig == sig then map = gbest.map end
  gbest.players, gbest.gen, gbest.t, gbest.map, gbest.sig = players, HPI.PLATE_CARDS_GEN, plainNum(now) and now or nil,
    map, sig
  HPI.PLATE_STATS.guildBuilds = (HPI.PLATE_STATS.guildBuilds or 0) + 1
  return map
end



local function gold(s, on, guildOn)
  if on then return "|cff" .. HPI.PLATE_GOLD .. s .. "|r" end
  if guildOn then return "|cff" .. HPI.PLATE_SILVER .. s .. "|r" end
  return s
end


local function usable(card)
  return type(card) == "table" and card.v == HPI.CARD_V and card.wv == HPI.WEIGHTS_VERSION and not card.partial and
    type(card.totals) == "table"
end
HPI.PlateCardUsable = usable

function HPI.PlateLineText(card, held, gheld)
  if type(card) ~= "table" or type(card.totals) ~= "table" then return nil end
  held = type(held) == "table" and held or {}
  gheld = type(gheld) == "table" and gheld or {}
  local sk = tostring(card.class) .. ":" .. tostring(card.spec)
  local parts = {}
  if plainNum(card.ilvl) and card.ilvl > 0 then
    parts[#parts + 1] = gold(tostring(math.floor(card.ilvl + 0.5)), held.ilvl and held.ilvl[sk], gheld.ilvl and gheld.ilvl[sk])
  end
  local sp = card.totals.SPELL_POWER
  if plainNum(sp) and sp >= 0.5 then parts[#parts + 1] = "SP " .. gold(HPI.Thousands(sp), held.SPELL_POWER, gheld.SPELL_POWER) end
  local crit = card.totals.CRIT
  if plainNum(crit) and crit >= 0.05 then parts[#parts + 1] = "Crit " .. gold(HPI.PctText(crit), held.CRIT, gheld.CRIT) end
  local ap = HPI.ApTotal and HPI.ApTotal(card.class, card.totals)
  if plainNum(ap) and ap >= 0.5 then parts[#parts + 1] = "AP " .. gold(HPI.Thousands(ap), held.AP_TOTAL, gheld.AP_TOTAL) end
  if plainNum(card.points) then
    parts[#parts + 1] = gold(HPI.Thousands(HPI.ShowCard(card)), held.points and held.points[sk], gheld.points and gheld.points[sk])
  end
  if not parts[1] then return nil end
  return table.concat(parts, "  ")
end



local cache = {}
local NONE = {}
function HPI.PlateLine(p, key, mode, records, now, players)
  if mode == "off" or not HPI.PLATE_STAT_MODES[mode] or type(p) ~= "table" then return nil end
  local card = p.pts
  if not usable(card) then return nil end
  local map = HPI.PlateHolders(records, now)
  local gmap = players and HPI.PlateGuildBests(players, now) or NONE
  local id = HPI.RowId and HPI.RowId(p, key) or key
  local slot = id or key
  if slot == nil then return nil end
  local e = cache[slot]
  if not (e and e.card == card and e.map == map and e.gmap == gmap) then
    local held = (id and map[id]) or (key and map[key]) or nil
    local gheld = (id and gmap[id]) or (key and gmap[key]) or nil
    local text = HPI.PlateLineText(card, held, gheld)
    local kind = (held ~= nil and held.n > 0 and "gold") or (gheld ~= nil and gheld.n > 0 and "silver") or nil
    e = { card = card, map = map, gmap = gmap,
      out = text and { text = text, crown = kind ~= nil, crownKind = kind } or false }
    cache[slot] = e
    HPI.PLATE_STATS.builds = HPI.PLATE_STATS.builds + 1
  end
  local out = e.out
  if not out then return nil end
  if mode == "records" and not out.crown then return nil end
  return out
end





function HPI.PlateRankOf(liveRaw, p)
  if plainNum(liveRaw) and liveRaw >= 5 then
    local r = HPI.PvpRank(liveRaw - 4)
    if r then return r, "live" end
  end
  local h = type(p) == "table" and type(p.inspect) == "table" and p.inspect.honor
  local r = type(h) == "table" and HPI.PvpRank(h.rank) or nil
  if r then return r, "stored" end
  return nil
end


function HPI.RankBadgePath(rank)
  rank = HPI.PvpRank(rank)
  if not rank then return nil end
  return string.format("Interface\\PvPRankBadges\\PvPRank%02d", rank)
end

















HPI.PLATE_TOP_PCT = 1
HPI.PLATE_TOP_METRICS = { "points", "ilvl", "SPELL_POWER", "CRIT", "AP_TOTAL" }
HPI.PLATE_TOP_WORD = { ilvl = "iLvl", SPELL_POWER = "SP", CRIT = "Crit", AP_TOTAL = "AP" }
HPI.PLATE_TOP_MAX = 2



HPI.RAT_BANDS = { { 950, "ff8000" }, { 850, "b84cff" }, { 700, "3d9bff" }, { 500, "1eff00" }, { 250, "ffffff" },
  { -math.huge, "9d9d9d" } }

function HPI.RatScoreHex(points)
  if not plainNum(points) then return "9d9d9d" end
  for _, b in ipairs(HPI.RAT_BANDS) do if points >= b[1] then return b[2] end end
  return "9d9d9d"
end

function HPI.RatScoreOf(p)
  local c = type(p) == "table" and p.pts or nil
  if not usable(c) or not plainNum(c.points) then return nil end
  return HPI.ShowCard(c, HPI.RowLevel(p, c))
end

local ratCache = setmetatable({}, { __mode = "k" })
function HPI.PlateRatScore(p)
  local c = type(p) == "table" and p.pts or nil
  if not usable(c) or not plainNum(c.points) then return nil end
  local v = HPI.ShowCard(c, HPI.RowLevel(p, c))
  if not v then return nil end
  local e = ratCache[c]
  if e and e.v == v then return e end
  e = { v = v, text = HPI.Thousands(v), hex = HPI.RatScoreHex(v) }
  ratCache[c] = e
  return e
end

local function pctOf(pct)
  pct = tonumber(pct) or HPI.PLATE_TOP_PCT
  if pct ~= pct or pct <= 0 then pct = HPI.PLATE_TOP_PCT end
  if pct > 100 then pct = 100 end
  return pct
end


function HPI.TopAllowed(n, pct)
  if not plainNum(n) or n < (HPI.REC_MIN_SEEN or 5) then return 0 end
  return math.max(1, math.floor(n * pctOf(pct) / 100 + 1e-9))
end

local function metricValue(p, c, m)
  if m == "points" then return HPI.RankValue and HPI.RankValue(p, c) or HPI.ScoreRaw(c) end
  if m == "ilvl" then return (not c.ilvlPartial) and c.ilvl or nil end
  if m == "AP_TOTAL" then return HPI.ApTotal and HPI.ApTotal(c.class, c.totals) or nil end
  return c.totals[m]
end
local METRIC_ORDER = {}
for i, m in ipairs(HPI.PLATE_TOP_METRICS) do METRIC_ORDER[m] = i end




local stand = { players = nil, gen = -1, pct = nil, t = nil, map = nil, sig = nil }

local standGroups, standSorted, standRankOf = {}, {}, {}
local SPEC_KEYS, NO_CLASS = {}, {}
local function specKeyOf(class, spec)
  local ck = class == nil and NO_CLASS or class
  local t = SPEC_KEYS[ck]
  if not t then t = {}; SPEC_KEYS[ck] = t end
  local k = t[spec]
  if not k then k = tostring(class) .. ":" .. tostring(spec); t[spec] = k end
  return k
end
HPI.PLATE_STAND_MIN = 30


function HPI.PlateStanding(players, now, pct, canCompute, sync, slice)
  if type(players) ~= "table" then return {} end
  pct = pctOf(pct)

  if canCompute == false and stand.map and stand.players == players and stand.pct == pct then return stand.map end



  local softOk = stand.soft == HPI.PLATE_CARDS_SOFT or (plainNum(now) and plainNum(stand.t) and
    (now - stand.t < HPI.PLATE_STAND_MIN or (HPI.CityPaused and HPI.CityPaused())))
  local fresh = stand.map and stand.players == players and stand.gen == HPI.PLATE_CARDS_GEN and stand.pct == pct and
    softOk and not (plainNum(now) and plainNum(stand.t) and now - stand.t > HPI.PLATE_HOLDER_TTL)
  if fresh then return stand.map end
  if slice and stand.map and stand.players == players and stand.pct == pct and HPI.StaggerOn and HPI.StaggerOn() then
    return stand.map, HPI.PlateStandingSliced(players, pct)
  end





  if not sync and stand.map and stand.players == players and stand.pct == pct and stand.gen == HPI.PLATE_CARDS_GEN and
    HPI.StaggerOn and HPI.StaggerOn() then
    if not stand.pending then
      stand.pending = true
      HPI.PerfAfter("RecordPlates", HPI.STAGGER_GAP, function()
        stand.pending = false
        if not (HPI.db and HPI.db.players == players) then return end
        HPI.PlateStandingSliced(players, pct)
      end)
    end
    return stand.map
  end
  return HPI.PlateStandingBuild(players, now, pct)
end



local standJob
function HPI.PlateStandingSliced(players, pct)
  if standJob and not standJob.done then return standJob end
  pct = pctOf(pct)
  local old = stand.map
  local h = HPI.SliceRun("RecordPlates", function(y) return HPI.PlateStandingBuild(players, HPI.Now(), pct, y) end,
    function(map, job)
      if standJob == job then standJob = nil end
      if map and map ~= old and HPI.PlatesRefreshSoon then pcall(HPI.PlatesRefreshSoon, 0.3) end
    end)
  if not h.done then standJob = h end
  return h
end
local standKeys = {}
function HPI.PlateStandingBuild(players, now, pct, y)
  if not y and standJob then standJob.cancelled = true; standJob = nil end





  local counts = { spec = {}, class = {} }
  local cClass, cSpec = counts.class, counts.spec
  local METRICS = HPI.PLATE_TOP_METRICS
  local nM = #METRICS
  local RowId, RankValue, ApTotal = HPI.RowId, HPI.RankValue, HPI.ApTotal
  local CARD_V, WV = HPI.CARD_V, HPI.WEIGHTS_VERSION
  local groups = standGroups
  for _, g in pairs(groups) do
    g.n = 0
    for i = 1, nM do g.cnt[i] = 0 end
  end
  local keys, nk = HPI.KeysOf(players, not y and standKeys or nil)
  for ki = 1, nk do
    if y and ki % 32 == 0 then y() end
    local key = keys[ki]
    local p = players[key]
    local c = type(p) == "table" and p.pts or nil

    if type(c) == "table" and c.v == CARD_V and c.wv == WV and not c.partial and type(c.totals) == "table" and
      (not HPI.RankEligible or HPI.RankEligible(p)) then
      local class = c.class
      if class then cClass[class] = (cClass[class] or 0) + 1 end
      if not c.guessed and c.spec then
        local sk = specKeyOf(class, c.spec)
        cSpec[sk] = (cSpec[sk] or 0) + 1
        local g = groups[sk]
        if not g then

          g = { n = 0, id = {}, key = {}, vals = {}, cnt = {} }
          for i = 1, nM do g.vals[i], g.cnt[i] = {}, 0 end
          groups[sk] = g
        end
        local row = g.n + 1
        g.n = row
        g.id[row], g.key[row] = RowId and RowId(p, key) or key, key
        local totals = c.totals
        for i = 1, nM do
          local m = METRICS[i]
          local v
          if m == "points" then v = RankValue and RankValue(p, c) or HPI.ScoreRaw(c)
          elseif m == "ilvl" then v = (not c.ilvlPartial) and c.ilvl or nil
          elseif m == "AP_TOTAL" then v = ApTotal and ApTotal(class, totals) or nil
          else v = totals[m] end
          if type(v) == "number" and v == v and v > 0 then
            g.vals[i][row] = v
            g.cnt[i] = g.cnt[i] + 1
          else
            g.vals[i][row] = 0
          end
        end
      end
    end
  end
  local map = {}
  local function give(idk, e)
    if type(idk) ~= "string" or idk == "" then return end
    local l = map[idk]
    if not l then l = {}; map[idk] = l end
    l[#l + 1] = e
  end
  local sorted, rankOf = standSorted, standRankOf
  for _, g in pairs(groups) do
    if y then y() end
    local rows = g.n
    for i = 1, rows > 0 and nM or 0 do
      local n = g.cnt[i]
      local allowed = n > 0 and HPI.TopAllowed(n, pct) or 0
      if allowed > 0 then
        local vals = g.vals[i]
        local k = 0
        for j = 1, rows do
          local x = vals[j]
          if x > 0 then k = k + 1; sorted[k] = x end
        end
        for j = #sorted, k + 1, -1 do sorted[j] = nil end
        table.sort(sorted)

        for x in pairs(rankOf) do rankOf[x] = nil end
        local rank, cut = 1, nil
        for j = n, 1, -1 do
          local x = sorted[j]
          local pos = n - j + 1
          if pos > 1 and sorted[j + 1] - x > 1e-9 then rank = pos end
          if rank > allowed then break end
          if rankOf[x] == nil then rankOf[x] = rank end
          cut = x
        end
        local m = METRICS[i]
        local ids, keys = g.id, g.key
        for j = 1, rows do
          local x = vals[j]
          if x > 0 and x >= cut then
            local e = { m = m, rank = rankOf[x], n = n }
            give(ids[j], e)
            if keys[j] ~= ids[j] then give(keys[j], e) end
          end
        end
      end
    end
  end

  for _, g in pairs(groups) do
    for j = #g.id, g.n + 1, -1 do
      g.id[j], g.key[j] = nil, nil
      for i = 1, nM do g.vals[i][j] = nil end
    end
  end
  local yn = 0
  for _, l in pairs(map) do
    yn = yn + 1
    if y and yn % 256 == 0 then y() end
    table.sort(l, function(a, b)
      if a.rank ~= b.rank then return a.rank < b.rank end
      return METRIC_ORDER[a.m] < METRIC_ORDER[b.m]
    end)
  end
  local ids = {}
  for idk, l in pairs(map) do
    yn = yn + 1
    if y and yn % 256 == 0 then y() end
    local f = {}
    for _, e in ipairs(l) do f[#f + 1] = e.m .. ":" .. e.rank .. ":" .. e.n end
    ids[#ids + 1] = idk .. "{" .. table.concat(f, ",") .. "}"
  end
  table.sort(ids)
  local sig = table.concat(ids, ";")
  if stand.map and stand.players == players and stand.pct == pct and stand.sig == sig then map = stand.map end
  stand.players, stand.gen, stand.pct, stand.t, stand.map, stand.sig = players, HPI.PLATE_CARDS_GEN, pct,
    plainNum(now) and now or nil, map, sig
  stand.counts = counts
  stand.soft = HPI.PLATE_CARDS_SOFT
  HPI.PLATE_STATS.standBuilds = (HPI.PLATE_STATS.standBuilds or 0) + 1
  return map
end

function HPI.PlateStandingMap() return stand.map end

function HPI.PlateCounts() return stand.counts or { spec = {}, class = {} } end

local function pctWord(pct)
  pct = pctOf(pct)
  local s = string.format("%.1f", pct):gsub("%.0$", "")
  return s
end
function HPI.TopLabel(e, spec, pct)
  if type(e) ~= "table" then return nil end
  local word = e.m == "points" and (HPI.SpecWord and HPI.SpecWord(spec) or tostring(spec)) or HPI.PLATE_TOP_WORD[e.m]
  if not word then return nil end
  if e.rank == 1 then return "#1 " .. word end
  return "Top " .. pctWord(pct) .. "% " .. word
end

local function standingOf(map, p, key)
  local id = HPI.RowId and HPI.RowId(p, key) or key
  return (id and map[id]) or (key and map[key]) or nil
end



local recCache = {}
function HPI.PlateRecord(p, key, players, now, pct, canCompute)
  if type(p) ~= "table" then return nil end
  local c = p.pts
  if not usable(c) or c.guessed then return nil end
  pct = pctOf(pct)
  local map = HPI.PlateStanding(players, now, pct, canCompute)
  local slot = (HPI.RowId and HPI.RowId(p, key)) or key
  if slot == nil then return nil end
  local e = recCache[slot]
  if not (e and e.card == c and e.map == map and e.pct == pct) then
    local list = standingOf(map, p, key)
    local out = false
    if list and list[1] then
      local parts, first = {}, list[1].rank == 1
      for _, x in ipairs(list) do
        if #parts >= HPI.PLATE_TOP_MAX then break end
        local s = HPI.TopLabel(x, c.spec, pct)
        if s then parts[#parts + 1] = s end
      end
      if parts[1] then
        local hex = first and HPI.PLATE_GOLD or HPI.PLATE_SILVER
        out = { text = "|cff" .. hex .. table.concat(parts, ", ") .. "|r", plain = table.concat(parts, ", "), crown = true,
          crownKind = first and "gold" or "silver" }
      end
    end
    e = { card = c, map = map, pct = pct, out = out }
    recCache[slot] = e
    HPI.PLATE_STATS.recBuilds = (HPI.PLATE_STATS.recBuilds or 0) + 1
  end
  return e.out or nil
end





function HPI.RecordHolderWords(p, key, players, records, now, pct, canCompute)
  if type(p) ~= "table" then return nil end
  local c = p.pts
  local parts, have = {}, {}
  local map = HPI.PlateStanding(players, now, pct, canCompute)
  local counts = HPI.PlateCounts()
  local MIN = HPI.REC_MIN_SEEN or 5
  if usable(c) and not c.guessed then
    for _, x in ipairs(standingOf(map, p, key) or {}) do
      local s = HPI.TopLabel(x, c.spec, pct)
      if s then parts[#parts + 1] = s; if x.rank == 1 then have[x.m] = true end end
    end
  end
  local id = HPI.RowId and HPI.RowId(p, key) or key
  local function mine(R)
    return type(R) == "table" and plainNum(R.v) and ((id ~= nil and (R.guid == id or R.key == id)) or
      (key ~= nil and R.key == key))
  end
  local class = (type(c) == "table" and c.class) or p.class
  if type(records) == "table" and class then
    for sk, e in pairs(type(records.spec) == "table" and records.spec or {}) do
      if type(e) == "table" and type(sk) == "string" and sk:sub(1, #class + 1) == class .. ":" and
        (counts.spec[sk] or 0) >= MIN then
        local spec = sk:sub(#class + 2)
        if mine(e.points) and not (have.points and c and c.spec == spec) then
          parts[#parts + 1] = (HPI.SpecWord and HPI.SpecWord(spec) or spec) .. " " .. HPI.BRAND .. " record"
        end
        if mine(e.ilvl) and not (have.ilvl and c and c.spec == spec) then parts[#parts + 1] = "iLvl record" end
      end
    end
    local cr = type(records.class) == "table" and records.class[class]
    if type(cr) == "table" and (counts.class[class] or 0) >= MIN then
      for _, tok in ipairs(HPI.RECORD_STATS or {}) do
        if mine(cr[tok]) and not have[tok] then
          parts[#parts + 1] = (HPI.PLATE_TOP_WORD[tok] or (HPI.RECORD_WORD and HPI.RECORD_WORD[tok]) or tok) .. " record"
        end
      end
    end
  end
  if not parts[1] then return nil end
  local shown = {}
  for i = 1, math.min(3, #parts) do shown[i] = parts[i] end
  local s = table.concat(shown, ", ")
  if #parts > 3 then s = s .. ", +" .. (#parts - 3) end
  return s
end
