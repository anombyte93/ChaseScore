 
 
 
 
 
 
local ADDON, HPI = ...

local DAY = 86400
local WHITE, GREY, GREEN, YELLOW, ORANGE, RED, GOLD = "e8e8e8", "9a9a9a", "40c040", "ffd030", "ff9020", "ff4040", "ffd100"
local SOFT = "c8c8c8"
 
 
local RED_IN, GREEN_IN = "ff3c3c", "3cc03c"

 
 
HPI.DANGER = {
  deadlyAbove = 3,           
  easyBelow = 5,             
  levelUp = 1.5,             
  levelDown = -1,            
  ilvlPer = 1, ilvlCap = 10,  
  ilvlWhy = 0.5,             
  pointsMinKnown = 5,        
  pointsPer = 20, pointsCap = 6,  
  pointsWhy = 5,             
  rankPer = 0.4,             
  hk = { { 5000, 2 }, { 1000, 1 } },  
  pvpPiecePer = 0.5, pvpPieceCap = 3,  
  enchHigh = 0.8, enchHighAdd = 1,  
  enchLow = 0.3, enchLowMinSlots = 4, enchLowAdd = -1,  
  enemyPer = 1, enemyCap = 3,  
  kos = 1,                   
  bands = { { -4, "Easy" }, { 3, "Even" }, { 8, "Dangerous" } },  
}
HPI.DANGER_HEX = { Easy = GREEN, Even = YELLOW, Dangerous = ORANGE, Deadly = RED, Unknown = GREY }

HPI.OUTFIT_MAX, HPI.OUTFIT_MATCH, HPI.OUTFIT_KIND_MIN = 3, 0.6, 3
HPI.GUILD_KILLS_EVERY = 60  
HPI.GLANCE_MAX, HPI.INTEL_MAX = 4, 40  
HPI.LAYER_FRESH = 30 * 60  

local OUTFIT_SKIP = { [4] = true, [19] = true }  

local function num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function str(v) return type(v) == "string" and v ~= "" and not (HPI.IsSecret and HPI.IsSecret(v)) end
local function clamp(x, lo, hi) if x < lo then return lo elseif x > hi then return hi end return x end
local function r1(x)
  local s = string.format("%.1f", math.floor(x * 10 + 0.5) / 10):gsub("%.0$", "")
  return s
end
local function times(n) return n == 1 and "once" or (n == 2 and "twice" or (n .. " times")) end
local function thousands(n) return HPI.Thousands and HPI.Thousands(n) or tostring(n) end
local function colour(hex, s) return "|cff" .. hex .. s .. "|r" end
local function dateText(t)
  if not num(t) then return nil end
  local ok, s = pcall(os.date, "%d %b", t)
  if not ok or type(s) ~= "string" then return nil end
  return (s:gsub("^0", ""))
end

 
 
local function idsOf(code)
  local set, n = {}, 0
  if type(code) ~= "string" then return set, 0 end
  for slot, id in code:gmatch("(%d+)=(%d+)") do
    slot, id = tonumber(slot), tonumber(id)
    if slot and id and id > 0 and not OUTFIT_SKIP[slot] and not set[id] then set[id] = true; n = n + 1 end
  end
  return set, n
end
HPI.OutfitIds = idsOf

 
local function slotsOf(code)
  local out = {}
  if type(code) ~= "string" then return out end
  for slot, id in code:gmatch("(%d+)=(%d+)") do
    slot, id = tonumber(slot), tonumber(id)
    if slot and id and id > 0 then out[slot] = id end
  end
  return out
end

local function gearCode(insp)
  if HPI.GearCode then return HPI.GearCode(insp) end
  local items = type(insp) == "table" and insp.items
  if type(items) ~= "table" then return nil end
  local parts = {}
  for slot = 1, 19 do
    local it = items[slot]
    if type(it) == "table" and num(it.id) and it.id > 0 then parts[#parts + 1] = slot .. "=" .. it.id end
  end
  return #parts > 0 and table.concat(parts, ";") or nil
end

local function share(a, na, b, nb)
  if na == 0 or nb == 0 then return 0 end
  local common = 0
  for id in pairs(a) do if b[id] then common = common + 1 end end
  return common / math.max(na, nb)
end

local function pvpCount(set)
  local n, P = 0, HPI.PVP_ITEMS or {}
  for id in pairs(set) do if P[id] then n = n + 1 end end
  return n
end
local function raidCount(set)
  local n, L, B, I = 0, HPI.BOSS_LOOT or {}, HPI.BOSS_NAMES or {}, HPI.BOSS_INSTANCES or {}
  for id in pairs(set) do
    local b = L[id] and B[L[id]]
    local inst = b and I[b[2]]
    if inst and inst.raid then n = n + 1 end
  end
  return n
end

function HPI.OutfitKind(pvp, raid)
  if (pvp or 0) >= HPI.OUTFIT_KIND_MIN then return "PvP" end
  if (raid or 0) >= HPI.OUTFIT_KIND_MIN then return "Raid" end
  return "Gear"
end

 
 
 
 
function HPI.OutfitMerge(db, key, rec, card, now)
  if type(db) ~= "table" or type(key) ~= "string" or type(rec) ~= "table" or type(rec.inspect) ~= "table" then return nil end
  if type(card) == "table" and card.partial then return nil end
  local code = gearCode(rec.inspect)
  local set, n = idsOf(code)
  if n == 0 then return nil end
  local t = num(rec.inspect.t) and rec.inspect.t or now or 0
  if type(db.outfits) ~= "table" then db.outfits = {} end
  local list = db.outfits[key]
  if type(list) ~= "table" then list = {}; db.outfits[key] = list end
  local best, bestShare = nil, 0
  for _, o in ipairs(list) do
    local os_, on = idsOf(o.gear)
    local s = share(set, n, os_, on)
    if s > bestShare then best, bestShare = o, s end
  end
  local o = best
  if not o or bestShare < HPI.OUTFIT_MATCH then
    if #list >= HPI.OUTFIT_MAX then
      local oldest = 1
      for i, x in ipairs(list) do if (x.last or 0) < (list[oldest].last or 0) then oldest = i end end
      table.remove(list, oldest)
    end
    o = { first = t, last = t - 1, seen = 0 }
    list[#list + 1] = o
  end
  if t ~= o.last then o.seen = (o.seen or 0) + 1 end
  if t >= (o.last or 0) then
     
    o.gear, o.last = code, t
    local c = type(card) == "table" and card or {}
    o.ilvl = num(c.ilvl) and c.ilvl or o.ilvl
    o.points, o.spec, o.wv = num(c.points) and c.points or nil, c.spec, c.wv
    o.pvpPieces, o.raidPieces = pvpCount(set), raidCount(set)
    o.kind = HPI.OutfitKind(o.pvpPieces, o.raidPieces)
    o.guild = str(rec.guild) and rec.guild or nil
     
    local lv = num(rec.inspect.level) and rec.inspect.level or (num(rec.level) and rec.level or nil)
    if lv and lv > 0 then o.level = lv end
    o.by = (rec.src == "sync" or rec.src == "self") and str(rec.by) and rec.by or nil
  end
  if t < (o.first or t) then o.first = t end
  return o
end

 
function HPI.Outfits(db, key)
  local list = type(db) == "table" and type(db.outfits) == "table" and db.outfits[key]
  local out = {}
  if type(list) ~= "table" then return out end
  for _, o in ipairs(list) do if type(o) == "table" and type(o.gear) == "string" then out[#out + 1] = o end end
  table.sort(out, function(a, b)
    local pa, pb = a.kind == "PvP", b.kind == "PvP"
    if pa ~= pb then return pa end
    local ia, ib = num(a.ilvl) and a.ilvl or -1, num(b.ilvl) and b.ilvl or -1
    if ia ~= ib then return ia > ib end
    return (a.last or 0) > (b.last or 0)
  end)
  return out
end

 
function HPI.OutfitPrune(db)
  if type(db) ~= "table" or type(db.outfits) ~= "table" then return 0 end
  local n = 0
  for key in pairs(db.outfits) do
    if type(db.players) ~= "table" or type(db.players[key]) ~= "table" then db.outfits[key] = nil; n = n + 1 end
  end
  return n
end

 
 
 
function HPI.PvpGear(db, key)
  local out = { now = {}, before = {} }
  local P = HPI.PVP_ITEMS or {}
  local p = type(db) == "table" and type(db.players) == "table" and db.players[key]
  local worn = {}
  local insp = type(p) == "table" and p.inspect
  if type(insp) == "table" and type(insp.items) == "table" then
    for slot = 1, 19 do
      local it = insp.items[slot]
      local id = type(it) == "table" and it.id
      if num(id) and P[id] and not worn[id] then
        worn[id] = true
        out.now[#out.now + 1] = { slot = slot, id = id, rank = P[id] ~= true and P[id] or nil }
      end
    end
  end
  local seen = {}
  local function from(code, first, last)
    if not num(first) then return end
    last = num(last) and last or first
    for _, id in pairs(slotsOf(code)) do
      if P[id] and not worn[id] then
        local e = seen[id]
        if not e then e = { id = id, first = first, last = last }; seen[id] = e; out.before[#out.before + 1] = e
        else
          if first < e.first then e.first = first end
          if last > e.last then e.last = last end
        end
      end
    end
  end
  for _, o in ipairs(HPI.Outfits(db, key)) do from(o.gear, o.first, o.last) end
  if HPI.SnapList then
    local ok, e = pcall(HPI.SnapList, db, key)
    if ok and type(e) == "table" then
      for _, m in ipairs(type(e.marks) == "table" and e.marks or {}) do if type(m) == "table" then from(m.gear, m.t, m.t) end end
      if type(e.cur) == "table" then from(e.cur.gear, e.cur.t, e.cur.t) end
    end
  end
  table.sort(out.before, function(a, b) return a.last > b.last end)
  return out
end

 
local GK = { members = nil, at = nil, by = {} }
HPI.guildKillCache = GK

local function guildsOfRow(db, key, p)
  local set = {}
  if str(p.guild) then set[p.guild] = true end
  local list = type(db.outfits) == "table" and db.outfits[key]
  for _, o in ipairs(type(list) == "table" and list or {}) do if type(o) == "table" and str(o.guild) then set[o.guild] = true end end
  local S = type(db.snaps) == "table" and type(db.snaps.by) == "table" and db.snaps.by[key]
  if type(S) == "table" then
    for _, m in ipairs(type(S.marks) == "table" and S.marks or {}) do if type(m) == "table" and str(m.guild) then set[m.guild] = true end end
    if type(S.cur) == "table" and str(S.cur.guild) then set[S.cur.guild] = true end
  end
  return set
end

 
local function memberIndex(db, now)
  if GK.members and GK.db == db and GK.at and now - GK.at < HPI.GUILD_KILLS_EVERY then return GK.members end
  local idx = {}
  for key, p in pairs(type(db.players) == "table" and db.players or {}) do
    if type(p) == "table" then
      for g in pairs(guildsOfRow(db, key, p)) do
        local l = idx[g]
        if not l then l = {}; idx[g] = l end
        l[#l + 1] = key
      end
    end
  end
  GK.members, GK.at, GK.db = idx, now, db
  GK.by = {}
  return idx
end

 
 
local function memberItems(db, key, p, guild)
  local set, any = {}, false
  local list = type(db.outfits) == "table" and db.outfits[key]
  local hasOutfits = type(list) == "table" and list[1] ~= nil
  for _, o in ipairs(hasOutfits and list or {}) do
    if type(o) == "table" and o.guild == guild then
      for id in pairs(idsOf(o.gear)) do set[id] = true; any = true end
    end
  end
  local S = type(db.snaps) == "table" and type(db.snaps.by) == "table" and db.snaps.by[key]
  if type(S) == "table" then
    local function add(m) if type(m) == "table" and m.guild == guild then for id in pairs(idsOf(m.gear)) do set[id] = true; any = true end end end
    for _, m in ipairs(type(S.marks) == "table" and S.marks or {}) do add(m) end
    add(S.cur)
  end
  if not hasOutfits and p.guild == guild and type(p.inspect) == "table" then
    for id in pairs(idsOf(gearCode(p.inspect))) do set[id] = true; any = true end
  end
  return set, any
end

local function build(db, guild, members)
  local L, B, I = HPI.BOSS_LOOT or {}, HPI.BOSS_NAMES or {}, HPI.BOSS_INSTANCES or {}
  local byBoss = {}  
  local basis = 0
  for _, key in ipairs(members or {}) do
    local p = db.players[key]
    if type(p) == "table" then
      local set, any = memberItems(db, key, p, guild)
      if any then basis = basis + 1 end
      local mine = {}
      for id in pairs(set) do
        local b = L[id]
        if b and B[b] then
          local e = byBoss[b]
          if not e then e = { members = 0, items = {} }; byBoss[b] = e end
          e.items[id] = true
          if not mine[b] then mine[b] = true; e.members = e.members + 1 end
        end
      end
    end
  end
  local insts = {}
  for b, e in pairs(byBoss) do
    local ii = B[b][2]
    local inst = I[ii]
    if inst then
      local r = insts[ii]
      if not r then
        r = { name = inst[1], raid = inst.raid == true, tier = inst.tier or 0, total = inst.total or 0, bosses = 0, maybe = 0,
          list = {} }
        insts[ii] = r
      end
      local ids = {}
      for id in pairs(e.items) do ids[#ids + 1] = id end
      table.sort(ids)
      local likely = e.members >= 2
      r.list[#r.list + 1] = { boss = B[b][1], members = e.members, items = ids, maybe = not likely or nil, idx = b }
      if likely then r.bosses = r.bosses + 1 else r.maybe = r.maybe + 1 end
    end
  end
  local out = { raids = {}, dungeons = {}, basis = basis, members = #(members or {}), guild = guild }
  for _, r in pairs(insts) do
    table.sort(r.list, function(a, b) return a.idx < b.idx end)
    for _, x in ipairs(r.list) do x.idx = nil end
    if r.raid then out.raids[#out.raids + 1] = r else out.dungeons[#out.dungeons + 1] = r end
  end
  local function order(a, b)
    if a.tier ~= b.tier then return a.tier > b.tier end
    if a.bosses ~= b.bosses then return a.bosses > b.bosses end
    return a.name < b.name
  end
  table.sort(out.raids, order)
  table.sort(out.dungeons, order)
  return out
end

 
 
 
function HPI.GuildKills(db, guild, opts)
  opts = opts or {}
  if type(db) ~= "table" or not str(guild) then return nil end
  local now = opts.now or (HPI.Now and HPI.Now()) or 0
  local can = opts.canCompute
  if can == nil then can = not HPI.CanCompute or HPI.CanCompute() end
  local c = GK.db == db and GK.by[guild]
  if c and (not can or now - c.at < HPI.GUILD_KILLS_EVERY) then return c.res end
  if not can then return nil end
  local idx = memberIndex(db, now)
  local res = build(db, guild, idx[guild])
  GK.by[guild] = { at = now, res = res }
  return res
end

 
function HPI.FurthestRaid(kills)
  for _, r in ipairs(type(kills) == "table" and kills.raids or {}) do if r.bosses > 0 then return r end end
  return nil
end

 
 
function HPI.GuildKillsFromLogs(guild)
  return nil
end

 
 
 
local function prank(v)
  if HPI.PvpRank then return HPI.PvpRank(v) end
  return num(v) and v >= 1 and v <= 14 and math.floor(v) or nil
end
HPI.RankOf = prank

function HPI.RankTitle(rank, faction, sex)
  rank = prank(rank)
  if not rank or (faction ~= "Horde" and faction ~= "Alliance") then return nil end
  local female = sex == 3
  local g = "PVP_RANK_" .. (rank + 4) .. "_" .. (faction == "Horde" and "0" or "1")
  local live = HPI.Global and (female and HPI.Global(g .. "_FEMALE") or HPI.Global(g))
  if str(live) then return live end
  local T = HPI.PVP_TITLES or {}
  local list = female and T[faction .. "F"] or T[faction]
  local s = type(list) == "table" and list[rank]
  if not str(s) and female then s = type(T[faction]) == "table" and T[faction][rank] end
  return str(s) and s or nil
end

 
function HPI.RankIcon(rank, size)
  rank = prank(rank)
  if not rank then return nil end
  return "|TInterface\\PvPRankBadges\\PvPRank" .. string.format("%02d", rank) .. ":" .. (size or 14) .. ":" ..
    (size or 14) .. "|t"
end

 
 
 
function HPI.Danger(them, me)
  local D = HPI.DANGER
  them, me = type(them) == "table" and them or {}, type(me) == "table" and me or {}
  local why, score, signals = {}, 0, 0
  local override
  local lv, mlv = num(them.level) and them.level or nil, num(me.level) and me.level or nil
  local d = (lv and mlv) and (lv - mlv) or nil
  if them.skull then
    override = "Deadly"
    why[#why + 1] = "Level ??, far above you"
  elseif d and d >= D.deadlyAbove then
    override = "Deadly"
    why[#why + 1] = d .. " levels above you"
  elseif d and -d >= D.easyBelow then
    override = "Easy"
    why[#why + 1] = (-d) .. " levels below you"
  elseif d and d ~= 0 then
    score = score + (d > 0 and D.levelUp * d or D.levelDown * -d)
    why[#why + 1] = math.abs(d) .. (math.abs(d) == 1 and " level " or " levels ") .. (d > 0 and "above" or "below") .. " you"
  end
  local haveIlvl = num(them.ilvl) and num(me.ilvl)
  if haveIlvl then
    local gap = them.ilvl - me.ilvl
    score = score + clamp(gap * D.ilvlPer, -D.ilvlCap, D.ilvlCap)
    if math.abs(gap) >= D.ilvlWhy then
      why[#why + 1] = r1(math.abs(gap)) .. " item levels " .. (gap > 0 and "above" or "below") .. " you"
    else
      why[#why + 1] = "Item level about the same as yours"
    end
  end
  if num(them.points) and num(them.specAvg) and them.specAvg > 0 and num(them.specN) and them.specN >= D.pointsMinKnown then
    local pct = (them.points / them.specAvg - 1) * 100
    score = score + clamp(pct / 100 * D.pointsPer, -D.pointsCap, D.pointsCap)
    signals = signals + 1
    if math.abs(pct) >= D.pointsWhy then
      why[#why + 1] = HPI.BRAND .. " " .. math.floor(math.abs(pct) + 0.5) .. "% " .. (pct > 0 and "above" or "below") ..
        " the " .. (them.specBracket and (them.specBracket .. " ") or "") .. (them.specLabel or "spec") .. " average"
    end
  end
  if num(them.rank) and them.rank > 0 then
    score = score + them.rank * D.rankPer
    signals = signals + 1
    why[#why + 1] = "Rank " .. them.rank .. (str(them.rankTitle) and (", " .. them.rankTitle) or "")
  end
  if num(them.lifetimeHK) and them.lifetimeHK > 0 then
    for _, step in ipairs(D.hk) do
      if them.lifetimeHK >= step[1] then score = score + step[2]; break end
    end
    signals = signals + 1
    why[#why + 1] = thousands(them.lifetimeHK) .. " lifetime kills"
  end
  if num(them.pvpPieces) and them.pvpPieces > 0 then
    score = score + math.min(D.pvpPieceCap, them.pvpPieces * D.pvpPiecePer)
    signals = signals + 1
    why[#why + 1] = them.pvpPieces .. (them.pvpPieces == 1 and " PvP piece" or " PvP pieces")
  end
  if num(them.x) and num(them.y) and them.y > 0 then
    local s = them.x / them.y
    if s >= D.enchHigh then score = score + D.enchHighAdd; signals = signals + 1; why[#why + 1] = "Enchanted " .. them.x .. " of " .. them.y
    elseif s <= D.enchLow and them.y >= D.enchLowMinSlots then
      score = score + D.enchLowAdd; signals = signals + 1; why[#why + 1] = "Enchanted " .. them.x .. " of " .. them.y
    end
  end
  local k = (num(them.killedYou) and them.killedYou or 0) + (num(them.spyLoses) and them.spyLoses or 0)
  local y = (num(them.youKilled) and them.youKilled or 0) + (num(them.spyWins) and them.spyWins or 0)
  if k > 0 or y > 0 then
    score = score + clamp((k - y) * D.enemyPer, -D.enemyCap, D.enemyCap)
    signals = signals + 1
    local bits = {}
    if k > 0 then bits[#bits + 1] = "killed you " .. times(k) end
    if y > 0 then bits[#bits + 1] = "you killed them " .. times(y) end
    why[#why + 1] = (table.concat(bits, ", "):gsub("^%l", string.upper))
  end
  if them.kos then
    score = score + D.kos
    signals = signals + 1
    why[#why + 1] = "On your kill-on-sight list"
  end
  score = math.floor(score * 10 + 0.5) / 10
  if override then return { word = override, score = score, why = why } end
   
  if not haveIlvl and not (d and signals > 0) then return { word = "Unknown", score = nil, why = why } end
  local word = "Deadly"
  for _, b in ipairs(D.bands) do
    if (b[2] == "Easy" and score <= b[1]) or (b[2] ~= "Easy" and score < b[1]) then word = b[2]; break end
  end
  return { word = word, score = score, why = why }
end

 
 
local function bestOutfits(outfits)
  local pvp, other
  for _, o in ipairs(outfits or {}) do
    if num(o.ilvl) then
      if o.kind == "PvP" then if not pvp then pvp = o end
      elseif not other then other = o end
    end
  end
  return pvp, other
end
HPI.BestOutfits = bestOutfits

 
function HPI.DangerInput(v)
  local p, card = v.p or {}, v.card
  local pvp, other = bestOutfits(v.outfits)
  local ilvl = (pvp and pvp.ilvl) or (other and other.ilvl) or (card and not card.ilvlPartial and num(card.ilvl) and card.ilvl)
  if not ilvl and not card and type(p.inspect) == "table" and HPI.AvgItemLevel then
    local ok, a, partial = pcall(HPI.AvgItemLevel, p.inspect)
    if ok and num(a) and not partial then ilvl = a end
  end
  local honor = type(p.inspect) == "table" and type(p.inspect.honor) == "table" and p.inspect.honor or {}
  local live = v.live or {}
  local pieces = v.pvp and #v.pvp.now or 0
  if pvp and num(pvp.pvpPieces) and pvp.pvpPieces > pieces then pieces = pvp.pvpPieces end
  local faction = live.faction or p.faction
  return {
    level = num(live.level) and live.level or (num(p.level) and p.level or nil), skull = live.skull,
    ilvl = ilvl or nil,
    points = card and not card.partial and not card.guessed and num(card.points) and card.points or nil,
    specAvg = v.specAvg, specN = v.specN, specBracket = v.specBracket,  
    specLabel = card and HPI.SpecLabel and HPI.SpecLabel(card.class, card.spec) or nil,
    rank = prank(honor.rank),
    rankTitle = prank(honor.rank) and HPI.RankTitle(honor.rank, faction, live.sex or p.sex) or nil,
    lifetimeHK = num(honor.lifetimeHK) and honor.lifetimeHK or nil,
    pvpPieces = pieces,
    x = card and card.x, y = card and card.y,
    killedYou = v.enemy and tonumber(v.enemy.killedYou), youKilled = v.enemy and tonumber(v.enemy.youKilled),
    kos = v.spy and v.spy.kos or nil, spyWins = v.spy and v.spy.wins, spyLoses = v.spy and v.spy.loses,
  }
end

local function ilvlVs(x, mine)
  local s = r1(x)
  if not num(mine) then return s end
  local gap = x - mine
  if gap > 0.5 then return colour(RED_IN, s) elseif gap < -0.5 then return colour(GREEN_IN, s) end
  return s
end

 
local function ilvlLine(v)
  local mine = v.me and num(v.me.ilvl) and v.me.ilvl or nil
  local you = mine and (" You " .. r1(mine) .. ".") or ""
  local pvp, other = bestOutfits(v.outfits)
  if pvp and other then
    return "Item level: PvP " .. ilvlVs(pvp.ilvl, mine) .. ", " .. other.kind .. " " .. ilvlVs(other.ilvl, mine) .. "." .. you
  end
  local one = pvp or other
  local x = one and one.ilvl
  local about = false
  if not x and v.card and num(v.card.ilvl) then x, about = v.card.ilvl, v.card.ilvlPartial == true end
  if not num(x) and not v.card and v.p and type(v.p.inspect) == "table" and HPI.AvgItemLevel then
     
    local ok, a, partial = pcall(HPI.AvgItemLevel, v.p.inspect)
    if ok and num(a) then x, about = a, partial == true end
  end
  if not num(x) then return nil end
  return "Item level " .. (about and "about " or "") .. ilvlVs(x, mine) .. "." .. you
end

local function logsWords(logs)
  local bits = {}
  for _, r in ipairs(type(logs) == "table" and type(logs.raids) == "table" and logs.raids or {}) do
    if type(r) == "table" and str(r.name) and num(r.bosses) then
      bits[#bits + 1] = (num(r.total) and r.total > 1 and (r.bosses .. " of " .. r.total .. " ") or "") .. r.name
    end
  end
  return #bits > 0 and table.concat(bits, ", ") or nil
end

 
 
 
 
 
 
 
 
 
 
local function ilvlShort(v)
  local mine = v.me and num(v.me.ilvl) and v.me.ilvl or nil
  local you = mine and (", you " .. r1(mine)) or ""
  local pvp, other = bestOutfits(v.outfits)
  if pvp and other then
    return "Item level PvP " .. ilvlVs(pvp.ilvl, mine) .. ", " .. other.kind .. " " .. ilvlVs(other.ilvl, mine) .. you
  end
  local one = pvp or other
  local x = one and one.ilvl
  local about = false
  if not x and v.card and num(v.card.ilvl) then x, about = v.card.ilvl, v.card.ilvlPartial == true end
  if not num(x) and not v.card and v.p and type(v.p.inspect) == "table" and HPI.AvgItemLevel then
    local ok, a, partial = pcall(HPI.AvgItemLevel, v.p.inspect)
    if ok and num(a) then x, about = a, partial == true end
  end
  if not num(x) then return nil end
  return "Item level " .. (about and "about " or "") .. ilvlVs(x, mine) .. you
end
HPI.GlanceIlvl = ilvlShort

function HPI.GlanceLines(v)
  v = v or {}
  local p, live, card = v.p or {}, v.live or {}, v.card
  local lines = {}
  local dg = v.danger or HPI.Danger(HPI.DangerInput(v), v.me)
  local honor = type(p.inspect) == "table" and type(p.inspect.honor) == "table" and p.inspect.honor or {}
  local rank = prank(honor.rank)
   
  local class = (card and str(card.class) and card.class) or (str(live.class) and live.class) or (str(p.class) and p.class) or nil
  local level = num(live.level) and live.level or (not live.skull and num(p.level) and p.level or nil)
  local who = (class and HPI.ClassText(class) or "Player")
  if card and str(card.spec) and HPI.SpecWord then
    who = HPI.SpecWord(card.spec) .. (card.guessed and "?" or "") .. " " .. who
  end
  who = who .. (live.skull and " ??" or (level and (" " .. level) or ""))
  if rank then who = (HPI.RankIcon(rank) or "") .. " " .. who end
  local right, rhex
  if card and num(card.points) and not card.partial then
    rhex = (HPI.RatScoreHexFor and HPI.RatScoreHexFor(card.points, card.class, card.spec)) or  
      (HPI.RatScoreHex and HPI.RatScoreHex(card.points)) or WHITE
    right = HPI.BRAND .. " " .. thousands(card.points)
    if num(v.rank) and num(v.rankN) then
      local place = v.rankN <= 1 and "first seen" or
        ((HPI.Ordinal and HPI.Ordinal(v.rank) or tostring(v.rank)) .. " of " .. v.rankN)
      right = right .. colour(GREY, ", " .. place)
    end
  elseif card and card.partial then right, rhex = HPI.BRAND .. " still reading", GREY
  elseif card then right, rhex = HPI.BRAND .. " not known", GREY
  elseif type(p.inspect) == "table" and type(p.inspect.items) == "table" and next(p.inspect.items) then
    right, rhex = HPI.BRAND .. " after the fight", GREY
  else right, rhex = "Not inspected yet", GREY end
  lines[1] = { text = who, hex = WHITE, right = right, rhex = rhex }
   
  local il = ilvlShort(v)
  local x, y = card and card.x, card and card.y
  local ench, ehex
  if num(x) and num(y) and y > 0 then
    ench = "Enchanted " .. x .. " of " .. y
    ehex = (x == y and GREEN) or (2 * x < y and RED) or YELLOW
  end
  if il or ench then lines[#lines + 1] = { text = il or "Item level not known", hex = il and WHITE or GREY, right = ench, rhex = ehex } end
   
  if str(v.held) then
    local s = "Record holder: " .. v.held
    lines[#lines + 1] = { text = HPI.FitText and HPI.FitText(s, 44) or s, hex = GOLD }
  end
   
  local logs = logsWords(v.logs)
  local far = HPI.FurthestRaid(v.kills)
  local kills
  if logs then kills = "killed (logs): " .. logs
  elseif far then kills = "guild likely " .. (far.total > 1 and (far.bosses .. " of " .. far.total .. " ") or "") .. far.name end
  if dg.word ~= "Unknown" then
    lines[#lines + 1] = { text = dg.word, hex = HPI.DANGER_HEX[dg.word] or GREY, right = kills, rhex = SOFT }
  elseif kills then
    lines[#lines + 1] = { text = (kills:gsub("^%l", string.upper)), hex = SOFT }
  end
  while #lines > HPI.GLANCE_MAX do table.remove(lines) end
  return lines, dg
end

local SLOT_WORD = { [1] = "head", [2] = "neck", [3] = "shoulders", [5] = "chest", [6] = "waist", [7] = "legs", [8] = "feet",
  [9] = "wrists", [10] = "hands", [11] = "ring", [12] = "ring", [13] = "trinket", [14] = "trinket", [15] = "back",
  [16] = "main hand", [17] = "off hand", [18] = "ranged" }

 
local function ageWords(t, now, by)
  local bits = {}
  if num(t) and num(now) and now - t >= DAY then bits[#bits + 1] = "seen " .. (HPI.AgoWords and HPI.AgoWords(now - t) or "") end
  if str(by) then
    local who = HPI.SenderName and HPI.SenderName(by) or by
    if bits[1] then bits[1] = bits[1] .. " by " .. who else bits[1] = "seen by " .. who end
  end
  return bits[1]
end
HPI.GearAgeWords = ageWords

 
 
function HPI.LayerWords(layer, now, cur)
  if type(layer) ~= "table" or layer.id == nil or not num(layer.t) or not num(now) then return nil end
  local age = now - layer.t
  if age < 0 or age >= HPI.LAYER_FRESH then return nil end
  local when = age < 60 and "just now" or (HPI.AgoWords and HPI.AgoWords(age) or "")
  if cur ~= nil and tostring(cur) ~= tostring(layer.id) then return "On a layer you have left, " .. when end
  return "On your layer, " .. when
end

 
 
 
function HPI.IntelRows(v, dg)
  v = v or {}
  local p = v.p or {}
  local now = v.now
  local rows = {}
  local N = HPI.ROW_CHARS or 40
   
   
  local function add(text, hex, right, rhex)
    if HPI.FitText and not text:find("|", 1, true) then text = HPI.FitText(text, N) end
    rows[#rows + 1] = { text = text, hex = hex or SOFT, right = right, rhex = rhex }
  end
  dg = dg or HPI.Danger(HPI.DangerInput(v), v.me)
  add("Danger: " .. dg.word, HPI.DANGER_HEX[dg.word] or GREY)
  for _, w in ipairs(dg.why) do add("  " .. w, GREY) end
  if dg.word == "Unknown" and not dg.why[1] then add("  Not enough known about them yet", GREY) end
   
  local mine = v.me and num(v.me.ilvl) and v.me.ilvl or nil
  for _, o in ipairs(v.outfits or {}) do
    if num(o.ilvl) then
      local s = o.kind .. " outfit: item level " .. ilvlVs(o.ilvl, mine)
      if mine then
        local gap = o.ilvl - mine
        s = s .. (math.abs(gap) < 0.5 and ", about yours" or (", " .. r1(math.abs(gap)) .. (gap > 0 and " above" or " below") .. " you"))
      end
      local age = ageWords(o.last, now, o.by)
      add(s, WHITE, (o.seen and o.seen > 1) and (o.seen .. " looks") or nil, GREY)
      if age then add("  " .. age, GREY) end
    end
  end
   
  local pg = v.pvp or { now = {}, before = {} }
  local function name(id)
    local n = v.item and v.item(id)
    return str(n) and n or ("item " .. id)
  end
  if #pg.now > 0 then
    local words = {}
    for _, e in ipairs(pg.now) do words[#words + 1] = SLOT_WORD[e.slot] or "gear" end
    add("PvP gear: " .. #pg.now .. " worn now (" .. table.concat(words, ", ") .. ")", GOLD)
    for _, e in ipairs(pg.now) do add("  " .. name(e.id) .. (e.rank and (", rank " .. e.rank) or ""), SOFT) end
  end
  if #pg.before > 0 then
    add("PvP gear worn before: " .. #pg.before .. " (last " .. (dateText(pg.before[1].last) or "?") .. ")", GOLD)
    for i, e in ipairs(pg.before) do
      if i > 6 then add("  and " .. (#pg.before - 6) .. " more", GREY); break end
      local a, b = dateText(e.first), dateText(e.last)
      add("  " .. name(e.id), SOFT, (a and b and a ~= b) and (a .. " to " .. b) or b, GREY)
    end
  end
   
  local honor = type(p.inspect) == "table" and type(p.inspect.honor) == "table" and p.inspect.honor or nil
   
  if honor then
    local live = v.live or {}
    local age = ageWords(honor.t, now, nil)
    local head
    if prank(honor.rank) then
      local rk = prank(honor.rank)
      local title = HPI.RankTitle(rk, live.faction or p.faction, live.sex or p.sex)
      head = (HPI.RankIcon(rk) or "") .. " Rank " .. rk .. (title and (" " .. title) or "")
    elseif num(honor.rank) then head = "No PvP rank" end
    if str(honor.season) or num(honor.season) then head = (head and (head .. ", season ") or "Season ") .. tostring(honor.season) end
    if head then add(head, GOLD, age, GREY); age = nil end
    local k = {}
    if num(honor.lifetimeHK) then k[#k + 1] = thousands(honor.lifetimeHK) .. " kills" end
    if num(honor.todayHK) then k[#k + 1] = thousands(honor.todayHK) .. " today" end
    if k[1] then add((table.concat(k, ", "):gsub("^%l", string.upper)), WHITE, age, GREY); age = nil end
    if num(honor.points) and num(honor.pointsMax) and honor.pointsMax > 0 then
      add("Rank points " .. thousands(honor.points) .. " of " .. thousands(honor.pointsMax), WHITE)
    elseif num(honor.points) then add("Rank points " .. thousands(honor.points), WHITE) end
  end
   
  local guild = str(p.guild) and p.guild or nil
  if guild then
     
    local gr = type(v.guildRow) == "table" and v.guildRow or {}
    local head = (HPI.FitText and HPI.FitText(guild, 26) or guild) .. (num(gr.seen) and (", " .. gr.seen .. " seen") or "")
    add(head, WHITE, (num(gr.rank) and num(gr.of)) and (HPI.Ordinal(gr.rank) .. " of " .. gr.of .. " guilds") or nil, GREY)
    local more = {}
    if num(gr.avgIlvl) then more[#more + 1] = "item level " .. r1(gr.avgIlvl) .. " average" end
    if num(p.guildSize) then more[#more + 1] = thousands(p.guildSize) .. " members" end
    if more[1] then add("  " .. table.concat(more, ", "), SOFT) end
    local logs = logsWords(v.logs)
    if logs then add("Killed (logs): " .. logs, GOLD) end
    local k = v.kills
    if type(k) == "table" then
       
      local any = false
      for _, r in ipairs(k.raids) do
        any = true
        add((r.bosses > 0 and "Likely killed: " or "Maybe killed: ") .. r.name, r.bosses > 0 and GOLD or GREY,
          r.total > 1 and ((r.bosses > 0 and r.bosses or r.maybe) .. " of " .. r.total) or nil, GREY)
        for _, b in ipairs(r.list) do
          add("  " .. b.boss .. ": " .. b.members .. (b.members == 1 and " member" or " members") .. (b.maybe and " (maybe)" or ""),
            b.maybe and GREY or SOFT)
        end
      end
      local dsum = {}
      for _, r in ipairs(k.dungeons) do
        if r.bosses > 0 then any = true; add("Dungeon: " .. r.name, SOFT, r.total > 1 and (r.bosses .. " of " .. r.total) or nil, GREY) end
      end
      if k.basis and k.basis > 0 and any then
        add("  from the gear of " .. k.basis .. (k.basis == 1 and " member" or " members"), GREY)
      end
    end
  end
  local lw = HPI.LayerWords(p.layer, now, v.layerNow)
  if lw then add(lw, GREY) end
  return rows, dg
end
