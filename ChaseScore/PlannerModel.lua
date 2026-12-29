






















local ADDON, HPI = ...

local PL = {}
HPI.PLANNER = PL
PL.NAMES_MAX, PL.PLAYERS_MAX, PL.CANDS_MAX = 10, 40, 30
PL.AP_PER_DPS = 14
PL.SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
PL.SLOT_NAME = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
  [9] = "Wrist", [10] = "Hands", [11] = "Ring", [12] = "Ring", [13] = "Trinket", [14] = "Trinket", [15] = "Back",
  [16] = "Main hand", [17] = "Off hand", [18] = "Ranged" }
PL.LABEL = { STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit",
  ATTACK_POWER = "Attack power", RANGED_ATTACK_POWER = "Ranged attack power", CRIT = "Crit", HIT = "Hit",
  HASTE = "Haste", EXPERTISE = "Expertise", DEFENSE = "Defense", DODGE = "Dodge", PARRY = "Parry", BLOCK = "Block",
  BLOCK_VALUE = "Block value", ARMOR = "Armor", MH_DPS = "Main-hand DPS", OH_DPS = "Off-hand DPS",
  SPELL_POWER = "Spell power", HEALING = "Healing", MP5 = "Mana per 5", WEAPON_DPS = "Weapon DPS" }
PL.TAG = { now = "now", seen = "seen on them", best = "their best", bis = "BiS", bags = "in your bags", linked = "linked" }

local function num(v) return type(v) == "number" and v == v end
local function round(x) return math.floor(x + 0.5) end
local function copy(t) local o = {}; for k, v in pairs(type(t) == "table" and t or {}) do o[k] = v end; return o end
local function slots() return (HPI.Rules and HPI.Rules.READ_SLOTS) or PL.SLOTS end
local function computeOK() return not HPI.CanCompute or HPI.CanCompute() end


function HPI.PlanItem(x, slot)
  if type(x) == "table" then return x end
  if type(x) == "number" then x = "item:" .. x end
  if type(x) ~= "string" or not x:find("item:%d+") then return nil end
  local ok, it = pcall(HPI.ReadItem, x, slot)
  return ok and type(it) == "table" and it or nil
end
local asItem = HPI.PlanItem
function HPI.PlanLinkOf(it)
  if type(it) ~= "table" then return nil end
  if type(it.link) == "string" then return it.link end
  return num(tonumber(it.id)) and ("item:" .. it.id .. ((num(it.ench) and it.ench > 0) and (":" .. it.ench) or "")) or nil
end
local linkOf = HPI.PlanLinkOf
local function keyOf(it)
  if type(it) ~= "table" then return "-" end
  return tostring(it.id) .. ":" .. tostring(it.ench or 0) .. ":" .. tostring(it.suffix or "")
end

local function slotsOf(it)
  local loc = type(it) == "table" and it.loc
  return loc and HPI.GS_SLOTS and HPI.GS_SLOTS[loc] or nil
end
function HPI.PlanFits(it, slot)
  local s = slotsOf(it)
  if not s then return false end
  for _, x in ipairs(s) do if x == slot then return true end end
  return false
end
local fits = HPI.PlanFits


local function codeOf(items)
  local b = {}
  for _, s in ipairs(slots()) do b[#b + 1] = keyOf(items[s]) end
  return table.concat(b, ",")
end


local function specOf(rec)
  local ok, s = pcall(HPI.SpecFor, rec)
  return ok and s or nil
end
local function recOf(st)
  if st.own then return HPI.OwnRecord and HPI.OwnRecord() or st.rec end
  return HPI.db and HPI.db.players and HPI.db.players[st.key] or st.rec
end


local function cardItems(st)
  local rec = recOf(st)
  local insp = type(rec) == "table" and rec.inspect
  if type(insp) ~= "table" or type(insp.items) ~= "table" then return {} end
  if HPI.BestInspect then
    local ok, best = pcall(HPI.BestInspect, rec, rec.key or st.key, { class = st.class, spec = st.cardSpec,
      enchCounted = HPI.EnchantCounted and HPI.EnchantCounted() or false })
    if ok and type(best) == "table" and type(best.items) == "table" then return copy(best.items) end
  end
  return copy(insp.items)
end

function HPI.PlanLevel(st) return HPI.RowLevel(recOf(st)) end
local function bisItems(st, spec)
  local kit = HPI.BisKitFor(st.class, spec, HPI.PlanLevel(st))
  local out = {}
  for slot, k in pairs(type(kit) == "table" and kit or {}) do
    local it = num(k.id) and asItem("item:" .. k.id, slot)
    if it then out[slot] = it end
  end
  return out
end

function HPI.PlanSets(st)
  if type(st) ~= "table" then return {} end
  local SW = HPI.SpecWord or function(s) return s end
  local sp = SW(st.spec or "")
  local out = { { id = "card", label = "Card set" } }
  if st.spec then
    out[#out + 1] = { id = "wear", label = "Worn in " .. sp }
    out[#out + 1] = { id = "best", label = "Best owned for " .. sp }
    out[#out + 1] = { id = "bis", label = "BiS for " .. sp }
  end
  return out
end


function HPI.PlanSetItems(st, id)
  if id == "card" then return cardItems(st) end
  if id == "bis" then local b = bisItems(st, st.spec); return next(b) and b or nil end
  if id == "wear" or id == "best" then
    local ok, bg = pcall(HPI.BestGear, st.key, st.spec)
    if not ok or type(bg) ~= "table" then return nil end
    local items = id == "wear" and bg.wear or (bg.spec == st.spec and bg.items or nil)
    return type(items) == "table" and next(items) and copy(items) or nil
  end
  return nil
end

function HPI.PlanUse(st, id)
  local items = HPI.PlanSetItems(st, id)
  if not items then return false end
  st.setId, st.base, st.cur = id, items, copy(items)
  return true
end

function HPI.PlanReset(st)
  if type(st) ~= "table" then return end
  st.cur = copy(st.base)
end

function HPI.PlanSpecs(class)
  local row = HPI.Rubric and HPI.Rubric.classes and HPI.Rubric.classes[class]
  local out = {}
  for i, s in ipairs(row and row.tree_order or {}) do out[i] = s end
  if class == "DRUID" and HPI.WEIGHTS and HPI.WEIGHTS.DRUID and HPI.WEIGHTS.DRUID.Bear then out[#out + 1] = "Bear" end
  return out
end



local function ownSpec()
  local card = HPI.OwnCard and HPI.OwnCard()
  if type(card) == "table" and type(card.spec) == "string" and card.spec ~= "" and not card.guessed then return card.spec end
  return nil
end



function HPI.PlanOpen(key, spec)
  if type(key) ~= "string" or not HPI.db then return nil end
  local own = HPI.OwnKey and key == HPI.OwnKey() or false
  local rec = own and HPI.OwnRecord and HPI.OwnRecord() or (HPI.db.players and HPI.db.players[key])
  if type(rec) ~= "table" or not rec.class then return nil end
  local st = { key = key, own = own or nil, rec = rec, class = rec.class, level = tonumber(rec.level) or 60,
    name = rec.name, linked = {}, cache = {} }
  st.cardSpec = own and ownSpec() or specOf(rec)
  if type(spec) == "string" and spec ~= "" and spec ~= "all" then st.spec = spec else st.spec = st.cardSpec end
  if not st.spec then st.spec = HPI.PlanSpecs(st.class)[1] end
  if spec and spec ~= st.cardSpec and HPI.PlanUse(st, "wear") then return st end
  if not HPI.PlanUse(st, "card") then st.setId, st.base, st.cur = "card", {}, {} end
  return st
end


function HPI.PlanSpec(st, spec)
  if type(st) ~= "table" or type(spec) ~= "string" then return end
  st.spec = spec
end


function HPI.PlanPut(st, slot, item)
  if type(st) ~= "table" or not num(slot) then return {} end
  local it = item ~= nil and asItem(item, slot) or nil
  if item ~= nil and not it then return {} end
  st.cur[slot] = it
  local changed = { slot }
  if slot == 16 and type(it) == "table" and it.loc == "INVTYPE_2HWEAPON" and st.cur[17] then
    st.cur[17] = nil
    changed[#changed + 1] = 17
  elseif slot == 17 and it and type(st.cur[16]) == "table" and st.cur[16].loc == "INVTYPE_2HWEAPON" then
    st.cur[16] = nil
    changed[#changed + 1] = 16
  end
  return changed
end


function HPI.PlanScore(st, items, spec)
  if type(st) ~= "table" or type(items) ~= "table" then return nil end
  spec = spec or st.spec
  local code = codeOf(items) .. "|" .. tostring(spec) .. "|" .. tostring(HPI.WEIGHTS_VERSION) .. "|" .. tostring(HPI.PlanLevel(st))
  local hit = st.cache[code]
  if hit then return hit end
  if not computeOK() then return nil, "combat" end
  local present, empty = {}, {}
  for _, s in ipairs(slots()) do if items[s] then present[s] = true else empty[s] = true end end
  local insp = { items = items, present = present, empty = empty }
  local reader = HPI.ReadRawStats
  local ec = HPI.EnchantCounted and HPI.EnchantCounted() or false
  local tot = HPI.GearTotals(insp, reader, ec)
  local ilvl, ilvlPartial = HPI.AvgItemLevel(insp)
  local res = { totals = tot.t, partial = tot.partial == true, need = tot.need, ilvl = ilvl,
    ilvlPartial = ilvlPartial, spec = spec }
  if not res.partial then
    local sc = HPI.ScoreSet and HPI.ScoreSet(items, st.class, spec, { reader = reader, level = HPI.PlanLevel(st) })
    if type(sc) == "table" and num(sc.points) then
      res.points, res.raw, res.bis = sc.points, sc.raw, sc.bis
    else
      local w = HPI.WeightsFor and HPI.WeightsFor(st.class, spec)
      local b = HPI.BisRawFor(st.class, spec, HPI.PlanLevel(st))
      if w then res.raw = HPI.StatPointsRaw(tot.t, w) end
      if res.raw and b and b > 0 then res.bis, res.points = b, round(res.raw / b * 1000) end
    end
  end
  local okS, sets = pcall(HPI.SetsWorn or function() return {} end, items)
  res.sets = okS and sets or {}
  if not res.partial then st.cache[code] = res end
  return res
end


function HPI.PlanRank(st, points, spec)
  spec = spec or st.spec
  if not num(points) then return nil end
  local rank, of
  if HPI.RankFor then
    local ok, r, o = pcall(HPI.RankFor, points, st.class, spec, st.key, HPI.PlanLevel(st))
    if ok then rank, of = r, o end
  end
  local hex, pct
  if HPI.RatScoreHexFor then
    local ok, h, p = pcall(HPI.RatScoreHexFor, points, st.class, spec, HPI.PlanLevel(st), true)
    if ok then hex, pct = h, p end
  end
  if not pct and num(rank) and num(of) and HPI.PercentileOf then pct = HPI.PercentileOf(rank, of) end
  if not hex and pct and HPI.PercentileColor then hex = HPI.PercentileColor(pct) end
  return { rank = rank, of = of, hex = hex, pct = pct }
end

local function setLines(a, b)
  local out, had = {}, {}
  for _, e in ipairs(a or {}) do had[e.id] = e.n end
  for _, e in ipairs(b or {}) do
    local total = type(e.set) == "table" and type(e.set.p) == "table" and #e.set.p or nil
    local reached = 0
    for _, bo in ipairs(type(e.set) == "table" and e.set.b or {}) do if (bo.k or 99) <= e.n then reached = reached + 1 end end
    local name = type(e.set) == "table" and e.set.n or ("set " .. tostring(e.id))
    local was = had[e.id] or 0
    out[#out + 1] = { id = e.id, text = name .. " " .. e.n .. (total and ("/" .. total) or "") ..
      (reached > 0 and (", " .. reached .. (reached == 1 and " bonus" or " bonuses")) or ""), d = e.n - was }
    had[e.id] = nil
  end
  for id, n in pairs(had) do
    local s = HPI.ITEM_SETS and HPI.ITEM_SETS[id]
    out[#out + 1] = { id = id, text = (s and s.n or ("set " .. id)) .. " 0 (was " .. n .. ")", d = -n }
  end
  return out
end


local function estLines(st, a, b, spec)
  local out = {}
  if not (a and b and num(a.raw) and num(b.raw)) then return out end
  local w = HPI.WeightsFor and HPI.WeightsFor(st.class, spec) or {}
  local d = b.raw - a.raw
  local tank = spec == "Protection" or spec == "Bear"
  if st.class == "WARRIOR" or st.class == "ROGUE" or st.class == "HUNTER" or (st.class == "PALADIN" and spec == "Retribution") or
    (st.class == "SHAMAN" and spec == "Enhancement") or (st.class == "DRUID" and spec == "Feral") then
    local ap = num(w.ATTACK_POWER) and w.ATTACK_POWER > 0 and w.ATTACK_POWER or nil
    if ap and not tank then
      local dw = spec == "Fury" or st.class == "ROGUE"
      local dps = d / ap / PL.AP_PER_DPS * (dw and 1.5 or 1)
      out[#out + 1] = string.format("DPS est. %+.1f (weights x the change, not a sim)", dps)
    end
  end
  if tank then
    local sta = (b.totals.STA or 0) - (a.totals.STA or 0)
    local arm = (b.totals.ARMOR or 0) - (a.totals.ARMOR or 0)
    out[#out + 1] = string.format("Health est. %+d (Stamina x10), Armor %+d (est., not a sim)", round(sta * 10), round(arm))
  end
  if #out == 0 then
    out[#out + 1] = string.format("Weighted stat points %+d (est., weights x the change, not a sim)", round(d))
  end
  return out
end


function HPI.PlanDelta(st)
  if type(st) ~= "table" then return nil end
  local a, whyA = HPI.PlanScore(st, st.base)
  local b, whyB = HPI.PlanScore(st, st.cur)
  if not (a and b) then return { combat = (whyA == "combat" or whyB == "combat") or nil, kept = st.lastDelta } end
  local out = { a = a, b = b, partial = a.partial or b.partial or nil }
  out.points = { a = a.points, b = b.points, d = (num(a.points) and num(b.points)) and b.points - a.points or nil }
  out.ilvl = { a = a.ilvl, b = b.ilvl, d = (num(a.ilvl) and num(b.ilvl)) and b.ilvl - a.ilvl or nil }
  local ra, rb = HPI.PlanRank(st, a.points), HPI.PlanRank(st, b.points)
  out.rankA, out.rankB = ra, rb
  if ra and rb and num(ra.rank) and num(rb.rank) then
    out.rankText = "#" .. ra.rank .. " -> #" .. rb.rank .. (num(rb.of) and (" of " .. rb.of) or "")
  end

  local w = HPI.WeightsFor and HPI.WeightsFor(st.class, st.spec) or {}
  local stats, seen = {}, {}
  for _, t in ipairs({ a.totals, b.totals }) do
    for tok in pairs(t or {}) do
      if not seen[tok] and not HPI.SimToken(tok) then
        seen[tok] = true
        local x, y = (a.totals[tok] or 0), (b.totals[tok] or 0)
        if math.abs(y - x) > 1e-6 then
          stats[#stats + 1] = { tok = tok, label = PL.LABEL[tok] or tok, a = x, b = y, d = y - x, wd = math.abs((y - x) * (w[tok] or 0)) }
        end
      end
    end
  end
  table.sort(stats, function(p, q) if p.wd ~= q.wd then return p.wd > q.wd end return p.tok < q.tok end)
  out.stats = stats
  out.sets = setLines(a.sets, b.sets)
  out.est = estLines(st, a, b, st.spec)
  st.lastDelta = out
  return out
end


local function bagItems()
  local out = {}
  local C = HPI.Global and HPI.Global("C_Container")
  local nslots = type(C) == "table" and C.GetContainerNumSlots
  local link = type(C) == "table" and C.GetContainerItemLink
  if type(nslots) ~= "function" or type(link) ~= "function" then return out end
  for bag = 0, 4 do
    local n = HPI.Plain(HPI.Safe(nslots, bag), "number") or 0
    for i = 1, math.min(n, 40) do
      local l = HPI.Plain(HPI.Safe(link, bag, i), "string")
      if l and l:find("|Hitem:", 1, true) then out[#out + 1] = l end
    end
  end
  return out
end

function HPI.PlanCandidates(st, slot)
  if type(st) ~= "table" or not num(slot) then return {} end
  local out, have = {}, {}
  local function add(x, src)
    local it = asItem(x, slot)
    if type(it) ~= "table" then return end
    if src ~= "now" and not fits(it, slot) then return end
    local k = keyOf(it)
    if have[k] then return end
    have[k] = true
    out[#out + 1] = { item = it, link = linkOf(it), src = src, tag = PL.TAG[src] or src }
  end
  if st.base[slot] then add(st.base[slot], "now") end
  for _, it in ipairs(st.linked) do add(it, "linked") end
  local okB, bg = pcall(HPI.BestGear, st.key, st.spec)
  if okB and type(bg) == "table" and bg.spec == st.spec and type(bg.items) == "table" then
    for _, s in ipairs({ slot, slot == 11 and 12 or slot == 12 and 11 or slot == 13 and 14 or slot == 14 and 13 or slot == 16 and 17 or slot == 17 and 16 or nil }) do
      if bg.items[s] then add(bg.items[s], "best") end
    end
  end
  local okM, m = pcall(HPI.GearSeenModel, st.key)
  for _, r in ipairs(okM and type(m) == "table" and m.all or {}) do add(r.it, "seen") end
  for _, it in pairs(bisItems(st, st.spec)) do add(it, "bis") end
  if st.own then for _, l in ipairs(bagItems()) do add(l, "bags") end end

  local now = HPI.PlanScore(st, st.cur)
  for _, c in ipairs(out) do
    local tmp = { cur = copy(st.cur) }
    HPI.PlanPut(tmp, slot, c.item)
    local s = HPI.PlanScore(st, tmp.cur)
    if s and now and num(s.points) and num(now.points) then c.gain = s.points - now.points
    elseif s and s.partial then c.wait = true end
    c.same = keyOf(st.cur[slot]) == keyOf(c.item)
  end
  table.sort(out, function(p, q)
    if (p.gain ~= nil) ~= (q.gain ~= nil) then return p.gain ~= nil end
    if p.gain and q.gain and p.gain ~= q.gain then return p.gain > q.gain end
    return tostring(p.link) < tostring(q.link)
  end)
  for i = #out, PL.CANDS_MAX + 1, -1 do out[i] = nil end
  return out
end


function HPI.PlanLink(st, link)
  if type(st) ~= "table" then return nil end
  local it = asItem(link)
  local s = slotsOf(it)
  if not s then return nil end
  local pick = s[1]
  if #s > 1 then
    local w = HPI.WeightsFor and HPI.WeightsFor(st.class, st.spec)
    local low
    for _, x in ipairs(s) do
      local cur = st.cur[x]
      local v = 0
      if cur and w then
        local ok, t = pcall(HPI.ItemStatsFor, cur, x, HPI.ReadRawStats, HPI.EnchantCounted and HPI.EnchantCounted() or false)
        v = ok and type(t) == "table" and HPI.StatPointsRaw(t, w) or 0
      end
      if not cur then v = -1 end
      if low == nil or v < low then pick, low = x, v end
    end
  end
  local items = asItem(link, pick)
  table.insert(st.linked, 1, items)
  while #st.linked > 10 do table.remove(st.linked) end
  HPI.PlanPut(st, pick, items)
  return pick
end


local function store(make)
  if not HPI.db then return nil end
  if type(HPI.db.plans) ~= "table" then
    if not make then return nil end
    HPI.db.plans = {}
  end
  return HPI.db.plans
end

function HPI.PlanNames(st)
  local s = store(false)
  local mine = s and type(st) == "table" and s[st.key]
  local out = {}
  for name, p in pairs(type(mine) == "table" and mine or {}) do out[#out + 1] = { name = name, t = p.t or 0, spec = p.spec } end
  table.sort(out, function(a, b) return a.t > b.t end)
  return out
end

function HPI.PlanSave(st, name)
  if type(st) ~= "table" or type(name) ~= "string" then return nil end
  name = name:gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 24)
  if name == "" then return nil end
  local s = store(true)
  local mine = s[st.key]
  if type(mine) ~= "table" then mine = {}; s[st.key] = mine end
  local items = {}
  for slot, it in pairs(st.cur) do local l = linkOf(it); if l then items[slot] = HPI.ItemString and HPI.ItemString(l) or l end end
  local now = HPI.Now and HPI.Now() or 0
  if not mine[name] then

    local list = HPI.PlanNames(st)
    while #list >= PL.NAMES_MAX do mine[list[#list].name] = nil; table.remove(list) end
  end
  mine[name] = { t = now, spec = st.spec, items = items }

  local players = {}
  for k, v in pairs(s) do
    local newest = 0
    for _, p in pairs(type(v) == "table" and v or {}) do if type(p) == "table" and (p.t or 0) > newest then newest = p.t end end
    players[#players + 1] = { k = k, t = newest }
  end
  table.sort(players, function(a, b) return a.t > b.t end)
  for i = PL.PLAYERS_MAX + 1, #players do s[players[i].k] = nil end
  return name
end

function HPI.PlanLoad(st, name)
  local s = store(false)
  local p = s and type(st) == "table" and type(s[st.key]) == "table" and s[st.key][name]
  if type(p) ~= "table" or type(p.items) ~= "table" then return false end
  local items = {}
  for slot, l in pairs(p.items) do
    slot = tonumber(slot)
    local it = slot and asItem(l, slot)
    if it then items[slot] = it end
  end
  if type(p.spec) == "string" then st.spec = p.spec end
  st.cur = items
  return true
end

function HPI.PlanDelete(st, name)
  local s = store(false)
  if s and type(st) == "table" and type(s[st.key]) == "table" then s[st.key][name] = nil; return true end
  return false
end
