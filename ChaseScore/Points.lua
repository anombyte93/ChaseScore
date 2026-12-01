 
 
 
 
 
 
local ADDON, HPI = ...

 
HPI.POINTS_WEIGHTS = {
  { key = "gear", name = "Gear", max = 55,
    note = "each slot vs the Forever BiS list for the spec and level bracket; the list's pick = full slot points, "
      .. "else the item's stat value for the spec vs the BiS piece (item level and quality when stats are unknown)" },
  { key = "enchants", name = "Enchants", max = 15,
    note = "each slot the list enchants: your enchant's stat value vs the listed enchant; none = 0" },
  { key = "talents", name = "Talents/Spec", max = 20,
    note = "depth in the main tree and its capstone (8), points in the main tree (6), gear fits the spec (6)" },
  { key = "level", name = "Level", max = 10,
    note = "level vs the top of the bracket (6), no unspent talent points (4)" },
}
 
HPI.POINTS_SKILL = { per = 0.5, bestBonus = 5, bestAt = 95 }

local W = {}
for _, w in ipairs(HPI.POINTS_WEIGHTS) do W[w.key] = w end
local floor, abs, max, min = math.floor, math.abs, math.max, math.min

 
local SLOT_W = { [1] = 1, [2] = 0.6, [3] = 0.8, [15] = 0.6, [5] = 1, [9] = 0.6, [10] = 0.8, [6] = 0.8, [7] = 1,
  [8] = 0.8, [11] = 0.6, [12] = 0.6, [13] = 0.6, [14] = 0.6 }
local WEAPON_W, RANGED_W = 2.4, 0.4
local HUNTER_WEAPON_W, HUNTER_RANGED_W = 1.2, 1.6
local ARMOR_SLOTS = { { 1, "head" }, { 2, "neck" }, { 3, "shoulder" }, { 15, "back" }, { 5, "chest" }, { 9, "wrist" },
  { 10, "hands" }, { 6, "waist" }, { 7, "legs" }, { 8, "feet" }, { 11, "finger", 1 }, { 12, "finger", 2 },
  { 13, "trinket", 1 }, { 14, "trinket", 2 } }
local SLOT_NAMES = { [1] = "head", [2] = "neck", [3] = "shoulder", [5] = "chest", [6] = "waist", [7] = "legs",
  [8] = "feet", [9] = "wrist", [10] = "hands", [11] = "ring 1", [12] = "ring 2", [13] = "trinket 1", [14] = "trinket 2",
  [15] = "back", [16] = "main hand", [17] = "off hand", [18] = "ranged" }
local OH_KEYS = { "off-hand", "held", "shield" }

 
local UNIT = { STR = 1, AGI = 1, STA = 1, INT = 1, SPI = 1, ATTACK_POWER = 0.5, RANGED_ATTACK_POWER = 0.4,
  SPELL_POWER = 0.9, HEALING = 0.5, HIT = 10, CRIT = 10, MP5 = 2, DEFENSE = 1, BLOCK = 0.3, ARMOR = 0.02,
  WEAPON_DMG = 2, DODGE = 10, FIRE_DAMAGE = 0.9, FROST_DAMAGE = 0.9, NATURE_DAMAGE = 0.9, ARCANE_DAMAGE = 0.9,
  SHADOW_DAMAGE = 0.9 }
local ROLE = { primary = 1, secondary = 0.6, bad = 0, other = 0.25 }
local QF = { [0] = 0.5, [1] = 0.6, [2] = 0.75, [3] = 0.88, [4] = 1, [5] = 1.05 }

local function round(x) return floor(x + 0.5) end
local function clamp01(x)
  if type(x) ~= "number" or x ~= x or x < 0 then return 0 end
  if x > 1 then return 1 end
  return x
end
 
local function fmt(x)
  if abs(x - round(x)) < 0.05 then return tostring(round(x)) end
  return string.format("%.1f", x)
end
HPI.PointsFmt = fmt

function HPI.Ordinal(p)
  local n = round(p)
  local m100, m10 = n % 100, n % 10
  local suf = "th"
  if m100 < 11 or m100 > 13 then
    if m10 == 1 then suf = "st" elseif m10 == 2 then suf = "nd" elseif m10 == 3 then suf = "rd" end
  end
  return n .. suf
end

 
local STAT_WORDS = {
  { "all stats", { "STR", "AGI", "STA", "INT", "SPI" } }, { "healing spells", { "HEALING" } },
  { "damage spells", { "SPELL_POWER" } }, { "spell power", { "SPELL_POWER" } }, { "spell damage", { "SPELL_POWER" } },
  { "healing", { "HEALING" } }, { "attack power", { "ATTACK_POWER" } }, { "weapon damage", { "WEAPON_DMG" } },
  { "strength", { "STR" } }, { "agility", { "AGI" } }, { "stamina", { "STA" } }, { "intellect", { "INT" } },
  { "spirit", { "SPI" } }, { "defense", { "DEFENSE" } }, { "armor", { "ARMOR" } }, { "fire damage", { "FIRE_DAMAGE" } },
  { "frost damage", { "FROST_DAMAGE" } }, { "nature damage", { "NATURE_DAMAGE" } },
  { "arcane damage", { "ARCANE_DAMAGE" } }, { "shadow damage", { "SHADOW_DAMAGE" } }, { "mana", { "MP5" } },
  { "damage", { "WEAPON_DMG" } }, { "dodge", { "DODGE" } }, { "hit", { "HIT" } },
}
local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
local function startsWith(s, p) return s:sub(1, #p) == p end
local function endsWith(s, p) return #s >= #p and s:sub(-#p) == p end

function HPI.EnchantStats(text)
  local st = {}
  if type(text) ~= "string" then return st end
  local t = text:lower():gsub("reinforced armor", "armor"):gsub("increases ", "")
  t = t:gsub(" and ", ",")
  for rawPart in (t .. ","):gmatch("([^,]*),") do
    local part = trim(rawPart):gsub("^%(+", ""):gsub("%)+$", "")
    local amt, words = part:match("%+(%d+)%s+([a-z ]+)")
    if amt then
      words = trim(words)
    else
      words, amt = part:match("^([a-z ]-)%s*%(?%+(%d+)")
      if words then words = trim(words) end
    end
    amt = tonumber(amt)
    if amt and words and words ~= "" then
      for _, sw in ipairs(STAT_WORDS) do
        if endsWith(words, sw[1]) or startsWith(words, sw[1]) then
          for _, tok in ipairs(sw[2]) do st[tok] = (st[tok] or 0) + amt end
          break
        end
      end
    end
  end
  return st
end

 
local function roleMap(specRow)
  local m = {}
  for _, k in ipairs(specRow and specRow.secondary or {}) do m[k] = "secondary" end
  for _, k in ipairs(specRow and specRow.primary or {}) do m[k] = "primary" end
  for _, k in ipairs(specRow and specRow.bad or {}) do m[k] = "bad" end
  return m
end

 
local function statValue(st, dps, roles, slot)
  local v = 0
  for k, amt in pairs(st or {}) do
    if type(amt) == "number" and UNIT[k] then v = v + amt * UNIT[k] * ROLE[roles[k] or "other"] end
  end
  if type(dps) == "number" and dps > 0 then
    if slot == 18 then
      v = v + dps * 3 * ROLE[roles.RANGED_WEAPON_DPS or "other"]
    elseif slot == 16 or slot == 17 then
      v = v + dps * 3 * ROLE[roles.WEAPON_DPS or "other"]
    end
  end
  return v
end

local function bisRow(id) return HPI.BiS and HPI.BiS.items and HPI.BiS.items[id] end
local function itemName(it)
  if type(it) ~= "table" then return "?" end
  local n = type(it.link) == "string" and it.link:match("%[(.-)%]")
  if n and n ~= "" then return n end
  local row = bisRow(it.id)
  if row and row.n and row.n ~= "" then return row.n end
  if type(it.name) == "string" then return it.name end
  return "item " .. tostring(it.id)
end
local function nameOf(id)
  local row = bisRow(id)
  return row and row.n and row.n ~= "" and row.n or ("item " .. tostring(id))
end
 
local function itemStats(it)
  if type(it.st) == "table" and next(it.st) ~= nil then return it.st, it.dps, "stats" end
  local row = bisRow(it.id)
  if row and type(row.st) == "table" and next(row.st) ~= nil then return row.st, it.dps or row.dps, "stats" end
  return nil, it.dps, nil
end
local function ilvlScore(il, q)
  if type(il) ~= "number" then return nil end
  return il * (QF[q or 2] or 0.75)
end

local function inSet(list, id)
  for _, v in ipairs(list or {}) do if v == id then return true end end
  return false
end

 
local function refStats(ref, id)
  local sx = ref.sx and ref.sx[id]
  local row = bisRow(id)
  if sx then return sx, row and row.dps end
  return row and row.st, row and row.dps
end
local function slotRatio(it, ref, roles, slot, pair)
  local bestId, bestV = ref.best[1] or ref.ids[1], -1
  for _, id in ipairs(ref.best) do
    local st, dps = refStats(ref, id)
    local v = statValue(st, dps, roles, slot)
    if v > bestV then bestId, bestV = id, v end
  end
  local isBest = inSet(ref.best, it.id) or (pair and inSet({ ref.ids[1], ref.ids[2], ref.ids[3], ref.ids[4] }, it.id))
  if isBest then
     
    if ref.sx and ref.sx[it.id] and type(it.st) == "table" and next(it.st) ~= nil then
      local want = statValue(ref.sx[it.id], nil, roles, slot)
      local got = statValue(it.st, it.dps, roles, slot)
      if want > 0 and got < want then
        return clamp01(got / want), string.format("BiS item, other suffix %d%%", round(clamp01(got / want) * 100))
      end
    end
    return 1, "BiS"
  end
   
  local st, dps = itemStats(it)
  if st and bestV > 0 then
    local v = statValue(st, dps, roles, slot)
    return clamp01(v / bestV), string.format("vs BiS %s, by stats %d%%", nameOf(bestId), round(clamp01(v / bestV) * 100)),
      bestId
  end
  local brow = bisRow(bestId)
  local mine, theirs = ilvlScore(it.ilvl, it.q), brow and ilvlScore(brow.il, brow.q)
  if mine and theirs and theirs > 0 then
    local r = clamp01(mine / theirs)
    return r, string.format("vs BiS %s, by item level %s vs %s (stats not known) %d%%", nameOf(bestId), tostring(it.ilvl),
      tostring(brow.il), round(r * 100)), bestId
  end
  return 0.5, "vs BiS " .. nameOf(bestId) .. ", value not known: half", bestId
end

 
local function bracketOf(level)
  local b = HPI.BiS.levels[1]
  for _, L in ipairs(HPI.BiS.levels) do if level >= L then b = L end end
  return b
end
local function bracketTop(b)
  for i, L in ipairs(HPI.BiS.levels) do
    if L == b then return HPI.BiS.levels[i + 1] and HPI.BiS.levels[i + 1] - 1 or L end
  end
  return b
end
local function listFor(cls, spec, b)
  local sp = HPI.BiS.specs[cls] and HPI.BiS.specs[cls][spec]
  local byLevel = sp and HPI.BiS.lists[sp.slug]
  return byLevel and byLevel[b], sp
end

local function specFromTalents(clsRow, t)
  if type(t) ~= "table" or type(t.points) ~= "table" or (t.spent or 0) <= 0 then return nil end
  local main, best = 1, -1
  for i = 1, 3 do
    local p = t.points[i] or 0
    if p > best then main, best = i, p end
  end
  return clsRow.tree_order[main], main
end

 
local function guessSpec(cls, clsRow, items, b)
  local bestSpec, bestN, bestV = nil, -1, -1
  for _, spec in ipairs(clsRow.tree_order) do
    local list = listFor(cls, spec, b)
    if list then
      local n, v = 0, 0
      local roles = roleMap(clsRow.specs[spec])
      for slot, it in pairs(items) do
        for _, s in pairs(list.slots) do if inSet(s.ids, it.id) then n = n + 1; break end end
        local st, dps = itemStats(it)
        v = v + statValue(st, dps, roles, slot)
      end
      if n > bestN or (n == bestN and v > bestV) then bestSpec, bestN, bestV = spec, n, v end
    end
  end
  return bestSpec
end

 
 
 
local function line(g, text, pts, mx, key, info)
  g.lines[#g.lines + 1] = { text = text .. ": " .. fmt(pts) .. "/" .. fmt(mx), pts = pts, max = mx, key = key, info = info }
  g.pts = g.pts + pts
end
local function newGroup(key)
  return { key = key, name = W[key].name, max = W[key].max, pts = 0, lines = {} }
end

local function gearGroup(res, cls, list, insp, roles)
  local g = newGroup("gear")
  local rows = {}  
  for _, a in ipairs(ARMOR_SLOTS) do
    local ref = list.slots[a[2]]
    if ref and (a[3] ~= 2 or #ref.ids >= 2) then rows[#rows + 1] = { slot = a[1], ref = ref, w = SLOT_W[a[1]], pair = a[3] } end
  end
  local hunter = cls == "HUNTER"
  local weaponW = hunter and HUNTER_WEAPON_W or WEAPON_W
  local twoRef, mhRef = list.slots["two-hand"], list.slots["main-hand"]
  local mh = insp.items[16]
  local ohRef
  for _, k in ipairs(OH_KEYS) do if list.slots[k] then ohRef = ohRef or list.slots[k] end end
  if twoRef or mhRef then
    local twoEquipped = mh and mh.loc == "INVTYPE_2HWEAPON"
    if twoEquipped or not ohRef or (mh == nil and not mhRef) then
      rows[#rows + 1] = { slot = 16, ref = (twoEquipped and twoRef) or (not twoEquipped and mhRef) or twoRef or mhRef,
        w = weaponW, label = twoEquipped and "two-hand" or nil }
    else
      rows[#rows + 1] = { slot = 16, ref = mhRef or twoRef, w = weaponW * 2 / 3 }
      local want = { INVTYPE_SHIELD = "shield", INVTYPE_HOLDABLE = "held" }
      local oh = insp.items[17]
      local ref = oh and list.slots[want[oh.loc or ""] or "off-hand"] or ohRef
      rows[#rows + 1] = { slot = 17, ref = ref or ohRef, w = weaponW / 3, anyOH = true }
    end
  end
  local rref = list.slots.ranged or list.slots.relic
  if rref then rows[#rows + 1] = { slot = 18, ref = rref, w = hunter and HUNTER_RANGED_W or RANGED_W } end
  local sumW = 0
  for _, r in ipairs(rows) do sumW = sumW + r.w end
  if sumW <= 0 then
    line(g, "no Forever list rows for this spec and level", g.max, g.max, "none", { none = true })
    return g
  end
  for _, r in ipairs(rows) do
    local mx = g.max * r.w / sumW
    local it = insp.items[r.slot]
    local name = SLOT_NAMES[r.slot] .. (r.label and (" (" .. r.label .. ")") or "")
    if it then
      local ratio, note, bestId = slotRatio(it, r.ref, roles, r.slot, r.pair)
      if r.anyOH and ratio < 1 then
        for _, k in ipairs(OH_KEYS) do
          if list.slots[k] and inSet(list.slots[k].best, it.id) then ratio, note, bestId = 1, "BiS", nil end
        end
      end
      line(g, name .. ": " .. itemName(it) .. " (" .. note .. ")", mx * ratio, mx, r.slot,
        { slot = r.slot, label = r.label, item = itemName(it), ratio = ratio, bis = bestId and nameOf(bestId) or nil })
    elseif insp.present and insp.present[r.slot] then
      res.partial = true
      line(g, name .. ": worn but not read", 0, mx, r.slot, { slot = r.slot, label = r.label, unknown = true })
    else
      local bis = nameOf(r.ref.best[1] or r.ref.ids[1])
      line(g, name .. ": empty (BiS " .. bis .. ")", 0, mx, r.slot,
        { slot = r.slot, label = r.label, empty = true, ratio = 0, bis = bis })
    end
  end
  return g
end

local function enchantValue(st, roles)
  return statValue(st, nil, roles, nil)
end

local function enchantGroup(res, list, insp, roles)
  local g = newGroup("enchants")
  local bySlot, order = {}, {}
  for _, e in ipairs(list.ench or {}) do
    for _, slot in ipairs(e.slots or {}) do
      if insp.items[slot] then
        if not bySlot[slot] then order[#order + 1] = slot; bySlot[slot] = {} end
        local t = bySlot[slot]
        t[#t + 1] = e
      end
    end
  end
  table.sort(order)
  if #order == 0 then
    line(g, "nothing the Forever list enchants is worn at this level", g.max, g.max, "none", { none = true })
    return g
  end
  local mx = g.max / #order
  local table_ = HPI.BiS.enchants or {}
  for _, slot in ipairs(order) do
    local it = insp.items[slot]
    local listed = bySlot[slot]
    local best, bestV = listed[1], -1
    for _, e in ipairs(listed) do
      local v = enchantValue(e.st, roles)
      if v > bestV then best, bestV = e, v end
    end
    local id = type(it.ench) == "number" and it.ench or 0
    local name = SLOT_NAMES[slot]
    if id == 0 then
      line(g, name .. ": none (list: " .. best.text .. ")", 0, mx, slot, { slot = slot, none = true, listed = best.text })
    else
      local known = table_[id]
      local ratio, note, info
      for _, e in ipairs(listed) do if inSet(e.ids, id) then ratio = 1 end end
      if ratio then
        note = (known and known.n or best.text) .. " (Classic enchant table), as listed"
        info = { name = known and known.n or best.text }
      elseif known then
        local v = enchantValue(known.st, roles)
        if bestV > 0 then ratio = clamp01(v / bestV) else ratio = 0.5 end
        note = known.n .. " (Classic enchant table) vs " .. best.text
        info = { name = known.n }
      else
        local forever
        for _, e in ipairs(listed) do if #(e.ids or {}) == 0 then forever = e end end
        if forever then
          ratio, note = 1, "enchant " .. id .. " (not in the Classic table; the listed " .. forever.text ..
            " is Forever-only: counted as listed)"
          info = { name = forever.text, asListed = true }
        else
          ratio, note = 0.5, "enchant " .. id .. " (not in the Classic table: half) vs " .. best.text
          info = { unknown = true }
        end
      end
      info.slot, info.id, info.ratio, info.listed = slot, id, ratio, best.text
      line(g, name .. ": " .. note, mx * ratio, mx, slot, info)
    end
  end
  return g
end

local function itemFits(it, roles, list)
  for _, s in pairs(list.slots) do if inSet(s.ids, it.id) then return true end end
  local st = itemStats(it)
  local toks = {}
  if st then for k in pairs(st) do toks[#toks + 1] = k end else toks = it.toks or {} end
  if #toks == 0 then return nil end
  for _, k in ipairs(toks) do if roles[k] == "bad" then return false end end
  return true
end

local function talentGroup(res, clsRow, spec, main, t, level, list, insp, roles)
  local g = newGroup("talents")
  local th = HPI.Rubric.thresholds.spec
  local avail = max(0, level - 9)
  local expMain = min(avail, th.max_points or 51)
  if not main then
    res.partial = true
    line(g, "talents not read: depth and capstone", 0, 8, "depth", { unknown = true })
    line(g, "talents not read: points in the main tree", 0, 6, "focus", { unknown = true })
  elseif expMain <= 0 then
    line(g, "no talent points at this level", 8, 8, "depth", { noTalents = true })
    line(g, "no talent points at this level", 6, 6, "focus", { noTalents = true })
  else
    local deep = t.deepest and t.deepest[main] or 0
    local expTier = min(7, floor(expMain / 5) + 1)
    local cap = t.capstone and t.capstone[main]
    local r, text
    if level >= (th.cap_level or 45) and cap ~= nil then
      r = cap and 1 or 0.7 * clamp01(deep / 7)
      text = spec .. (cap and ": capstone taken" or ": no capstone (deepest tier " .. deep .. ")")
    else
      r = clamp01(deep / expTier)
      text = spec .. ": deepest tier " .. deep .. " of " .. expTier .. " reachable"
    end
    if t.approx then text = text .. " (from talent tab totals)" end
    line(g, text, 8 * r, 8, "depth", { cap = (level >= (th.cap_level or 45) and cap ~= nil) and cap or nil, deep = deep,
      expTier = expTier })
    local mp = t.points[main] or 0
    line(g, mp .. " of " .. expMain .. " possible points in " .. spec, 6 * clamp01(mp / expMain), 6, "focus",
      { mp = mp, expMain = expMain })
  end
  local on, n = 0, 0
  for _, it in pairs(insp.items) do
    local f = itemFits(it, roles, list)
    if f ~= nil then n = n + 1; if f then on = on + 1 end end
  end
  if n == 0 then
    line(g, "gear fits " .. spec .. ": no stat pieces read", 0, 6, "fit", { unknown = true })
    res.partial = true
  else
    line(g, "gear fits " .. spec .. (res.specGuessed and " (spec guessed from gear)" or "") .. ": " .. on .. " of " .. n ..
      " stat pieces", 6 * on / n, 6, "fit", { on = on, n = n })
  end
  return g
end

local function levelGroup(res, level, b, t, main)
  local g = newGroup("level")
  local top = bracketTop(b)
  line(g, "level " .. level .. " in the " .. b .. "-" .. top .. " bracket", 6 * clamp01(1 - (top - level) / 10), 6, "level",
    { level = level, from = b, top = top })
  if not main then
    line(g, "unspent talent points: talents not read", 0, 4, "unspent", { unknown = true })
  else
    local unspent = max(0, max(0, level - 9) - (t.spent or 0))
    line(g, unspent .. " unspent talent points", 4 * clamp01(1 - unspent / 4), 4, "unspent", { unspent = unspent })
  end
  return g
end

local function skillLines(wcl)
  local out, sum = {}, 0
  local function add(text, pts, info) out[#out + 1] = { text = text, pts = pts, info = info }; sum = sum + pts end
  if type(wcl) ~= "table" then
    add("skill: not checked yet", 0, { unknown = true })
  elseif wcl.found == false then
    add("not on Warcraft Logs: +0", 0, { notFound = true })
  elseif type(wcl.medianPerfAvg) ~= "number" then
    add("Warcraft Logs: no ranked fights yet: +0", 0, { noFights = true })
  else
    local med = max(0, wcl.medianPerfAvg)
    local p = med * HPI.POINTS_SKILL.per
    local zone = type(wcl.zone) == "string" and wcl.zone ~= "" and (" (" .. wcl.zone .. ")") or ""
    add(string.format("Warcraft Logs: median %s percentile over %s ranked fights%s: +%s", HPI.Ordinal(med),
      tostring(wcl.rankedFights or "?"), zone, fmt(p)), p, { median = med })
    if type(wcl.bestPerfAvg) == "number" and wcl.bestPerfAvg >= HPI.POINTS_SKILL.bestAt then
      add(string.format("Warcraft Logs: best average %s percentile (%d+): +%d", HPI.Ordinal(wcl.bestPerfAvg),
        HPI.POINTS_SKILL.bestAt, HPI.POINTS_SKILL.bestBonus), HPI.POINTS_SKILL.bestBonus, { best = wcl.bestPerfAvg })
    end
  end
  return out, sum
end

 
 
 
function HPI.Points(rec, opts)
  opts = opts or {}
  if not HPI.BiS or not HPI.Rubric then return nil, "no data" end
  local insp = type(rec) == "table" and rec.inspect
  if type(insp) ~= "table" or type(insp.items) ~= "table" then return nil, "not inspected yet" end
  local level = insp.level or rec.level
  if type(level) ~= "number" or level < 1 then return nil, "level not known" end
  local cls = rec.class
  local clsRow = cls and HPI.Rubric.classes[cls]
  if not clsRow or not HPI.BiS.specs[cls] then return nil, "class not known" end
  local res = { level = level, partial = false, groups = {} }
  local b = bracketOf(level)
  res.bracket = b
  local t = insp.talents
  local spec, main = specFromTalents(clsRow, t)
  if not spec then
    spec = guessSpec(cls, clsRow, insp.items, b) or clsRow.tree_order[1]
    res.specGuessed = true
  end
  res.spec = spec
  local list, sp = listFor(cls, spec, b)
  if not list then return nil, "no Forever list" end
  res.borrowed = sp.borrowed == true
  local roles = roleMap(clsRow.specs[spec])
  res.groups[1] = gearGroup(res, cls, list, insp, roles)
  res.groups[2] = enchantGroup(res, list, insp, roles)
  res.groups[3] = talentGroup(res, clsRow, spec, main, t, level, list, insp, roles)
  res.groups[4] = levelGroup(res, level, b, t, main)
  local build = 0
  for _, g in ipairs(res.groups) do build = build + g.pts end
  res.build = build
  res.skillLines, res.skill = skillLines(opts.wcl)
  res.total = res.build + res.skill
  return res
end

 
function HPI.WCLFor(rec)
  local data = _G and _G.ChaseScoreWCL
  if type(data) ~= "table" or type(data.players) ~= "table" or type(rec) ~= "table" then return nil end
   
  local part = type(rec.sur) == "string" and rec.sur or rec.realm
  if type(rec.name) ~= "string" or type(part) ~= "string" then return nil end
  local row = data.players[rec.name .. "-" .. part]
  return type(row) == "table" and row or nil
end

 
function HPI.PointsFor(rec, now, curLevel)
  local insp = type(rec) == "table" and rec.inspect
  if type(insp) ~= "table" then return nil, "not inspected yet" end
  local days = ((now or 0) - (insp.t or 0)) / 86400
  if days > 30 then return nil, "last checked " .. floor(days) .. "d ago" end
  local lv = insp.level or rec.level
  if type(curLevel) == "number" and curLevel > 0 and type(lv) == "number" and abs(curLevel - lv) >= 3 then
    return nil, "levelled " .. abs(curLevel - lv) .. " since the last check"
  end
  local ok, res, why = pcall(HPI.Points, rec, { now = now, wcl = HPI.WCLFor(rec) })
  if not ok then return nil, "could not score" end
  return res, why
end

 
function HPI.PointsText(res)
  if type(res) ~= "table" then return "?" end
  return (res.partial and "~" or "") .. tostring(round(res.total))
end

 
function HPI.PointsHex(total, own)
  if type(total) ~= "number" or type(own) ~= "number" then return "e0e0e0" end
  local d = round(total) - round(own)
  if d >= 15 then return "ff4040" end
  if d >= 6 then return "ff9a30" end
  if d >= -5 then return "ffd030" end
  return "40c040"
end

 
function HPI.PointsTop(res, n)
  local rows = {}
  for _, g in ipairs(res.groups) do rows[#rows + 1] = { g.pts, g.name .. " " .. fmt(g.pts) .. "/" .. fmt(g.max) } end
  rows[#rows + 1] = { res.skill, "Skill +" .. fmt(res.skill) .. " (Warcraft Logs)" }
  table.sort(rows, function(a, b) return a[1] > b[1] end)
  local out = {}
  for i = 1, min(n or 3, #rows) do out[i] = rows[i][2] end
  return out
end

 
function HPI.PointsExplain(res, ownTotal)
  local out = {}
  out[#out + 1] = string.format("points %s = build %s/100 + skill %s (%s%s, level %d vs the level-%d Forever BiS list%s)",
    HPI.PointsText(res), fmt(res.build), fmt(res.skill), res.spec, res.specGuessed and "?" or "", res.level, res.bracket,
    res.borrowed and ", borrowed list" or "")
  for _, g in ipairs(res.groups) do
    out[#out + 1] = g.name .. " " .. fmt(g.pts) .. "/" .. fmt(g.max)
    for _, l in ipairs(g.lines) do out[#out + 1] = "  " .. l.text end
  end
  out[#out + 1] = "Skill (Warcraft Logs) +" .. fmt(res.skill)
  for _, l in ipairs(res.skillLines) do out[#out + 1] = "  " .. l.text end
  out[#out + 1] = type(ownTotal) == "number" and ("Your total " .. fmt(ownTotal)) or "Your total: not known"
  return out
end

function HPI.WeightsLines()
  local out = { "points = build (0-100, perfect for the class/spec at that level) + skill (on top):" }
  for _, w in ipairs(HPI.POINTS_WEIGHTS) do out[#out + 1] = "  " .. w.name .. " " .. w.max .. " - " .. w.note end
  out[#out + 1] = string.format("  Skill +0..%d - Warcraft Logs median performance / 2, +%d when the best average is %d+;"
    .. " not on Warcraft Logs +0", 50 + HPI.POINTS_SKILL.bestBonus, HPI.POINTS_SKILL.bestBonus, HPI.POINTS_SKILL.bestAt)
  out[#out + 1] = "  colour vs your own total: 15+ above red, 6+ above orange, within 5 yellow, below green; ~ = parts not read"
  return out
end
