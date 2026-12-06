












local ADDON, HPI = ...
HPI.MEDAL_PATH = { "Interface\\AddOns\\ChaseScore\\Media\\MedalGold",
  "Interface\\AddOns\\ChaseScore\\Media\\MedalSilver", "Interface\\AddOns\\ChaseScore\\Media\\MedalBronze" }
HPI.MEDAL_WORD = { "Gold", "Silver", "Bronze" }
HPI.MEDAL_HEX = { "ffd100", "c8ccd4", "cd7f32" }
HPI.MEDAL_TTL = 30

local function plainNum(v) return type(v) == "number" and v == v and v > -math.huge and v < math.huge end
local ORDINAL = { "1st", "2nd", "3rd" }

local function usable(c)
  return type(c) == "table" and c.v == HPI.CARD_V and c.wv == HPI.WEIGHTS_VERSION and not c.partial and
    type(c.totals) == "table"
end
local function statOf(c, tok)
  if HPI.RecordStatValue then return HPI.RecordStatValue(c, tok) end
  if tok == "AP_TOTAL" then return HPI.ApTotal and HPI.ApTotal(c.class, c.totals) or nil end
  return c.totals[tok]
end



local function offer(g, v, id, key)
  if not (plainNum(v) and v > 0) then return end
  g.n = g.n + 1
  local vs, k = g.v, #g.v
  if k >= 3 and v < vs[3] - 1e-9 then return end
  local pos = k + 1
  while pos > 1 and vs[pos - 1] < v do pos = pos - 1 end
  table.insert(vs, pos, v); table.insert(g.id, pos, id); table.insert(g.key, pos, key)

  local i = #vs
  while i > 3 do
    local above = 0
    for j = 1, i - 1 do if vs[j] - vs[i] > 1e-9 then above = above + 1 end end
    if above + 1 > 3 then vs[i], g.id[i], g.key[i] = nil, nil, nil; i = i - 1 else break end
  end
end
local function group(t, a, b, scope, class, spec, m)
  local ta = t[a]
  if not ta then ta = {}; t[a] = ta end
  local g = ta[b]
  if not g then g = { scope = scope, class = class, spec = spec, m = m, n = 0, v = {}, id = {}, key = {} }; ta[b] = g end
  return g
end


function HPI.MedalsBuild(players, now, y)
  local specG, classG = {}, {}
  local min = HPI.REC_MIN_SEEN or 5
  local stats = HPI.RECORD_STATS or {}
  local RowId, RankValue, Elig = HPI.RowId, HPI.RankValue, HPI.RankEligible
  local seen = 0
  if type(players) == "table" then
    for key, p in pairs(players) do
      seen = seen + 1
      if y and seen % 64 == 0 then y() end
      local c = type(p) == "table" and p.pts or nil
      if usable(c) and c.class and not (Elig and not Elig(p)) then
        local class = c.class
        local id = RowId and RowId(p, key) or key
        if not c.guessed and c.spec then
          offer(group(specG, class, c.spec .. "\0points", "spec", class, c.spec, "points"),
            RankValue and RankValue(p, c) or HPI.ScoreRaw(c), id, key)
          if not c.ilvlPartial then offer(group(specG, class, c.spec .. "\0ilvl", "spec", class, c.spec, "ilvl"), c.ilvl, id, key) end
        end
        for _, tok in ipairs(stats) do offer(group(classG, class, tok, "class", class, nil, tok), statOf(c, tok), id, key) end
      end
    end
  end
  local map = {}
  local function give(k, e)
    if type(k) ~= "string" or k == "" then return end
    local l = map[k]
    if not l then l = {}; map[k] = l end
    for _, x in ipairs(l) do if x == e then return end end
    l[#l + 1] = e
  end
  for _, t in ipairs({ specG, classG }) do
    for _, ta in pairs(t) do
      for _, g in pairs(ta) do
        if g.n >= min then
          for i = 1, #g.v do
            local above = 0
            for j = 1, i - 1 do if g.v[j] - g.v[i] > 1e-9 then above = above + 1 end end
            local rank = above + 1
            if rank <= 3 then
              local e = { scope = g.scope, m = g.m, rank = rank, n = g.n, class = g.class, spec = g.spec }
              give(g.id[i], e)
              if g.key[i] ~= g.id[i] then give(g.key[i], e) end
            end
          end
        end
      end
    end
  end
  local ORDER = { points = 1, ilvl = 2 }
  for _, l in pairs(map) do
    table.sort(l, function(a, b)
      if a.rank ~= b.rank then return a.rank < b.rank end
      local oa, ob = ORDER[a.m] or 3, ORDER[b.m] or 3
      if oa ~= ob then return oa < ob end
      return tostring(a.m) < tostring(b.m)
    end)
  end
  return map
end

local cache = { players = nil, gen = nil, t = nil, map = nil, job = nil }
local function cardsGen() return tostring(HPI.PLATE_CARDS_GEN) .. ":" .. tostring(HPI.RECORDS_GEN) end
function HPI.MedalsReset() cache.players, cache.gen, cache.t, cache.map, cache.job = nil, nil, nil, nil, nil end
local function current(now)
  local players = HPI.db and HPI.db.players
  if type(players) ~= "table" then return {} end
  local combat = HPI.Safe and InCombatLockdown and HPI.Safe(InCombatLockdown) == true
  if cache.map and cache.players == players and (combat or (cache.gen == cardsGen() and
    not (plainNum(now) and plainNum(cache.t) and now - cache.t > HPI.MEDAL_TTL))) then return cache.map end
  if combat and cache.map then return cache.map end
  local gen = cardsGen()



  if HPI.SliceRun and HPI.StaggerOn and HPI.StaggerOn() then
    local kept = cache.players == players and cache.map or nil
    if not (cache.job and not cache.job.done) then
      cache.job = HPI.SliceRun("Medals", function(y) return HPI.MedalsBuild(players, now, y) end, function(map)
        if not map then return end
        local first = cache.map == nil
        cache.map, cache.players, cache.gen, cache.t = map, players, gen, plainNum(now) and now or nil
        if first then
          if HPI.SheetShown and HPI.SheetShown() and HPI.SheetRefresh then pcall(HPI.SheetRefresh) end
          if HPI.BoardShown and HPI.BoardShown() and HPI.BoardRefresh then pcall(HPI.BoardRefresh) end
        end
      end)
    end
    return cache.map and cache.players == players and cache.map or kept or {}
  end
  cache.map = HPI.MedalsBuild(players, now)
  cache.players, cache.gen, cache.t = players, gen, plainNum(now) and now or nil
  return cache.map
end
function HPI.MedalsFor(rec, key, now)
  local map = current(now or (HPI.Now and HPI.Now()))
  local id = HPI.RowId and HPI.RowId(rec, key) or key
  return (id and map[id]) or (key and map[key]) or {}
end

function HPI.MedalIcon(rank, size)
  local p = HPI.MEDAL_PATH[rank]
  if not p then return "" end
  size = size or 14
  return "|T" .. p .. ":" .. size .. ":" .. size .. "|t"
end
function HPI.MedalIcons(list, max, size)
  if type(list) ~= "table" then return "" end
  local out = {}
  for i = 1, math.min(#list, max or 3) do out[#out + 1] = HPI.MedalIcon(list[i].rank, size) end
  return table.concat(out, "")
end
local function what(e)
  if e.m == "points" then return HPI.BRAND or "ChaseScore" end
  if e.m == "ilvl" then return "item level" end
  return (HPI.RECORD_WORD and HPI.RECORD_WORD[e.m]) or tostring(e.m)
end
function HPI.MedalText(e)
  if type(e) ~= "table" or not HPI.MEDAL_WORD[e.rank] then return nil end
  local who
  if e.scope == "spec" then who = HPI.SpecLabel and HPI.SpecLabel(e.class, e.spec) or tostring(e.spec)
  else who = HPI.ClassLabel and HPI.ClassLabel(e.class) or (e.class and (e.class:sub(1, 1) .. e.class:sub(2):lower())) or "?" end
  return HPI.MEDAL_WORD[e.rank] .. ": " .. ORDINAL[e.rank] .. " of " .. tostring(e.n) .. " " .. who ..
    (e.n > 1 and "s" or "") .. " by " .. what(e)
end

function HPI.MedalLine(list)
  if type(list) ~= "table" or not list[1] then return nil end
  local t = HPI.MedalIcons(list, 3, 12) .. " " .. (HPI.MedalText(list[1]) or "")
  if #list > 1 then t = t .. "  +" .. (#list - 1) .. " more" end
  return { text = t, hex = HPI.MEDAL_HEX[list[1].rank] }
end
