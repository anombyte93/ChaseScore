



























local ADDON, HPI = ...

local function num(v) return type(v) == "number" and v == v end
local function n0(v) return num(v) and v or 0 end
local function hexText(h, s) return "|cff" .. h .. tostring(s) .. "|r" end


local NEW_DEFAULTS = { bestGear = true, srcOverlay = true, srcSets = true, srcPopout = true, srcTipSets = true }
local NEW_SPEC = { bestGear = { kind = "bool" }, srcOverlay = { kind = "bool" }, srcSets = { kind = "bool" },
  srcPopout = { kind = "bool" }, srcTipSets = { kind = "bool" } }
local NEW_ORDER = { "bestGear", "srcOverlay", "srcSets", "srcPopout", "srcTipSets" }
if type(HPI.DEFAULTS) == "table" and type(HPI.DEFAULTS.settings) == "table" then
  for k, v in pairs(NEW_DEFAULTS) do if HPI.DEFAULTS.settings[k] == nil then HPI.DEFAULTS.settings[k] = v end end
end
if type(HPI.SETTING_SPEC) == "table" then
  for k, v in pairs(NEW_SPEC) do if HPI.SETTING_SPEC[k] == nil then HPI.SETTING_SPEC[k] = v end end
end
if type(HPI.SETTING_ORDER) == "table" then
  local have = {}
  for _, k in ipairs(HPI.SETTING_ORDER) do have[k] = true end
  for _, k in ipairs(NEW_ORDER) do if not have[k] then HPI.SETTING_ORDER[#HPI.SETTING_ORDER + 1] = k end end
end
local function setting(k)
  local s = HPI.db and HPI.db.settings
  if type(s) == "table" and s[k] ~= nil then return s[k] end
  return NEW_DEFAULTS[k]
end


if type(HPI.BADGE_STAT_ICON) == "table" then
  local add = { FIRE_RES = "Spell_Fire_FireArmor", NATURE_RES = "Spell_Nature_ProtectionformNature",
    FROST_RES = "Spell_Frost_FrostWard", SHADOW_RES = "Spell_Shadow_AntiShadow", ARCANE_RES = "Spell_Nature_StarFall",
    EXPERTISE = "Ability_Parry", WEAPON_SKILL = "INV_Sword_04" }
  for k, v in pairs(add) do if HPI.BADGE_STAT_ICON[k] == nil then HPI.BADGE_STAT_ICON[k] = v end end
end


HPI.SRC_STATS = { "STR", "AGI", "STA", "INT", "SPI", "ATTACK_POWER", "AP_TOTAL", "SPELL_POWER", "HEALING", "CRIT", "HIT",
  "DEFENSE", "ARMOR", "FIRE_RES", "NATURE_RES", "FROST_RES", "SHADOW_RES", "ARCANE_RES", "EXPERTISE", "WEAPON_SKILL",
  "points" }
local PCT = { CRIT = true, HIT = true, SPELL_CRIT = true, SPELL_HIT = true, DODGE = true, PARRY = true, BLOCK = true,
  HASTE = true, EXPERTISE = true }
local RES = { FIRE_RES = true, NATURE_RES = true, FROST_RES = true, SHADOW_RES = true, ARCANE_RES = true }
function HPI.SrcWord(tok)
  if tok == "points" then return HPI.BRAND end
  local W = HPI.RECORD_WORD or {}
  return W[tok] or tok
end
local function valText(tok, v)
  if not num(v) then return "-" end
  if PCT[tok] then
    local r = math.floor(v * 10 + 0.5) / 10
    return (string.format("%.1f", r):gsub("%.0$", "")) .. "%"
  end
  local r = math.floor(v * 10 + 0.5) / 10
  if r == math.floor(r) then return tostring(math.floor(r)) end
  return string.format("%.1f", r)
end
HPI.SrcValText = valText
local function signed(tok, v) return (v < 0 and "-" or "+") .. valText(tok, math.abs(v)) end


local CLICK = {}
for _, t in ipairs(HPI.SRC_STATS) do CLICK[t] = true end
function HPI.SrcClickable(k) return type(k) == "string" and CLICK[k] == true end





function HPI.IsUtility(it)
  if type(it) ~= "table" then return nil end
  local id, e = tonumber(it.id), tonumber(it.ench)
  if not id and type(it.link) == "string" then
    local p = HPI.ParseLink and HPI.ParseLink(it.link)
    if p then id, e = p.id, p.ench end
  end
  if it.loc == "INVTYPE_BODY" then return "shirt" end
  if it.loc == "INVTYPE_TABARD" then return "tabard" end
  local U, E = HPI.UTILITY_ITEMS or {}, HPI.UTILITY_ENCHANTS or {}
  if id and U[id] then return U[id] end
  if e and e > 0 and E[e] then return "riding or fishing enchant (" .. E[e] .. ")" end
  return nil
end


local UTIL_SLOT = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [4] = "Shirt", [5] = "Chest", [6] = "Waist", [7] = "Legs",
  [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Ring", [12] = "Ring", [13] = "Trinket", [14] = "Trinket",
  [15] = "Back", [16] = "Main hand", [17] = "Off hand", [18] = "Ranged", [19] = "Tabard" }
function HPI.SheetUtilRows(util)
  local out = {}
  if type(util) ~= "table" or not util[1] then return out end
  out[1] = { head = "Vanity & utility" }
  for _, u in ipairs(util) do
    local it = u.item or {}
    local CI = C_Item or {}
    local nm = HPI.Safe and HPI.Safe(CI.GetItemInfo or GetItemInfo, it.link or it.id)
    if type(nm) ~= "string" or nm == "" then nm = type(it.link) == "string" and it.link:match("%[(.-)%]") or ("item " .. tostring(it.id)) end
    out[#out + 1] = { label = nm, value = "|cff9d9d9d" .. (UTIL_SLOT[u.slot] or "") .. "|r", wide = true,
      util = "Not counted: " .. tostring(u.why) .. ". Worn on " .. (UTIL_SLOT[u.slot] or "a slot") .. "." }
  end
  return out
end




local SET_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
function HPI.SetsWorn(items)
  local by, out = {}, {}
  if type(items) ~= "table" then return out end
  local SO, SD = HPI.ITEM_SET_OF or {}, HPI.ITEM_SETS or {}
  for _, slot in ipairs(SET_SLOTS) do
    local it = items[slot]
    local id = type(it) == "table" and tonumber(it.id)
    local sid = id and SO[id]
    if sid and SD[sid] then
      local e = by[sid]
      if not e then e = { id = sid, set = SD[sid], n = 0, slots = {}, ids = {} }; by[sid] = e; out[#out + 1] = e end
      e.slots[#e.slots + 1] = slot
      if not e.ids[id] then e.ids[id] = true; e.n = e.n + 1 end
    end
  end
  for _, e in ipairs(out) do
    e.active, e.st = {}, {}
    for _, b in ipairs(e.set.b or {}) do
      if e.n >= (b.k or 99) then
        e.active[#e.active + 1] = b
        for tok, v in pairs(b.st or {}) do if num(v) then e.st[tok] = (e.st[tok] or 0) + v end end
      end
    end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end


local function skillsOf(id) return (HPI.EQUIP_SKILL or {})[tonumber(id) or -1] end




function HPI.CardStatExtras(insp, enchCounted)
  local items = type(insp) == "table" and insp.items
  if type(items) ~= "table" then return nil end
  local sx, any = {}, false
  local function add(tok, v) if num(v) and v ~= 0 then sx[tok] = (sx[tok] or 0) + v; any = true end end
  local kinds = {}
  for _, slot in ipairs(SET_SLOTS) do
    local it = items[slot]
    if type(it) == "table" then
      local e = tonumber(it.ench)
      if not enchCounted and e and e > 0 then for tok, v in pairs((HPI.ENCHANT_RES or {})[e] or {}) do add(tok, v) end end
      add("EXPERTISE", (HPI.EQUIP_EXPERTISE or {})[tonumber(it.id) or -1])
      for _, k in ipairs(skillsOf(it.id) or {}) do kinds[k[1]] = (kinds[k[1]] or 0) + k[2] end
    end
  end
  local setSkill = 0
  for _, s in ipairs(HPI.SetsWorn(items)) do
    for tok, v in pairs(s.st) do
      if tok == "WEAPON_SKILL" then setSkill = setSkill + v else add(tok, v) end
    end
  end
  local bestK, bestV = nil, 0
  for k, v in pairs(kinds) do if v > bestV or (v == bestV and bestK and k < bestK) then bestK, bestV = k, v end end
  if bestV + setSkill > 0 then sx.WEAPON_SKILL = bestV + setSkill; sx._skill = bestK; any = true end
  return any and sx or nil
end



function HPI.RecordStatValue(card, tok)
  if type(card) ~= "table" or type(card.totals) ~= "table" then return nil end
  local function get(k)
    local v = n0(card.totals[k])
    if type(card.extra) == "table" then v = v + n0(card.extra[k]) end
    if type(card.sx) == "table" then v = v + n0(card.sx[k]) end
    return v
  end
  if tok == "AP_TOTAL" then
    local f = card.class and HPI.AP_PER and HPI.AP_PER[card.class]
    if type(f) ~= "table" then return nil end
    return get("ATTACK_POWER") + get("STR") * f.str + get("AGI") * f.agi
  end

  if tok == "EXPERTISE" then return type(card.sx) == "table" and n0(card.sx.EXPERTISE) or 0 end
  return get(tok)
end


local SINGLE = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 15, 18 }
local PAIRS = { { 11, 12 }, { 13, 14 } }
local codeCache, codeN = {}, 0


local function itemsOfCode(code, cachedOnly, kept)
  if type(code) ~= "string" then return nil end
  local c = codeCache[code]
  if c then return c end
  local g = HPI.GearDecode and HPI.GearDecode(code)
  if not g then return nil end
  local CI = C_Item or {}
  local isCached = cachedOnly and type(CI.IsItemDataCachedByID) == "function" and CI.IsItemDataCachedByID or nil
  local out, whole = {}, true
  for slot, str in pairs(g) do
    local p = HPI.ParseLink and HPI.ParseLink(str)
    if isCached and p and HPI.Safe(isCached, p.id) ~= true then
      out[slot] = { id = p.id, ench = p.ench, link = str }
      whole = false
    else


      local ok, it
      if kept then ok, it = pcall(HPI.ReadItemKept, str, slot, kept, cachedOnly)
      else ok, it = pcall(HPI.ReadItem, str, slot) end
      if ok and type(it) == "table" then
        out[slot] = it
        if it.q == nil then whole = false end
      end
    end
  end
  if whole then
    codeN = codeN + 1
    if codeN > 600 then codeCache, codeN = {}, 0 end
    codeCache[code] = out
  end
  return out
end





local histCache, histGen, histBuilds = {}, {}, 0


local HIST_CACHE_MAX = 256
local histOrder = {}
local function histTouch(key)
  for i, k in ipairs(histOrder) do if k == key then table.remove(histOrder, i); break end end
  histOrder[#histOrder + 1] = key
  while #histOrder > HIST_CACHE_MAX do histCache[table.remove(histOrder, 1)] = nil end
end
local function history(key, L)
  local out = {}
  local db = HPI.db
  if type(key) ~= "string" or type(db) ~= "table" then return out end
  L = L or (HPI.SnapList and HPI.SnapList(db, key))
  local marks = type(L) == "table" and L.marks
  local curT = type(L) == "table" and L.cur and L.cur.t
  local ol = type(db.outfits) == "table" and db.outfits[key]
  local nOl = type(ol) == "table" and #ol or 0

  local parts = { tostring(curT) }
  if type(marks) == "table" then
    for i, m in ipairs(marks) do parts[#parts + 1] = type(m) == "table" and tostring(m.t) or "?" end
  else
    parts[#parts + 1] = "0"
  end
  local sets = type(L) == "table" and type(L.sets) == "table" and L.sets or {}
  local setSpecs = {}
  for sp in pairs(sets) do setSpecs[#setSpecs + 1] = sp end
  table.sort(setSpecs)
  for _, sp in ipairs(setSpecs) do parts[#parts + 1] = sp .. tostring(type(sets[sp]) == "table" and sets[sp].t) end
  for i, o in ipairs(type(ol) == "table" and ol or {}) do parts[#parts + 1] = type(o) == "table" and tostring(o.last) or "?" end
  local stamp = table.concat(parts, "|")
  local c = histCache[key]
  if c and c.stamp == stamp and c.gen == (histGen[key] or 0) then return c.out end
  local seen = {}
  local function put(code, t)
    if type(code) == "string" and not seen[code] then seen[code] = true; out[#out + 1] = { code = code, t = n0(t) } end
  end
  if type(L) == "table" then
    if type(L.cur) == "table" then put(L.cur.gear, L.cur.t) end
    for i = #(L.marks or {}), 1, -1 do local m = L.marks[i]; if type(m) == "table" then put(m.gear, m.t) end end
  end
  for _, o in ipairs(type(ol) == "table" and ol or {}) do if type(o) == "table" then put(o.gear, o.last) end end
  for _, sp in ipairs(setSpecs) do if type(sets[sp]) == "table" then put(sets[sp].gear, sets[sp].t) end end
  table.sort(out, function(a, b) return a.t > b.t end)
  histBuilds = histBuilds + 1
  histCache[key] = { stamp = stamp, gen = histGen[key] or 0, out = out }
  histTouch(key)
  return out
end

function HPI.HistoryLooks(key)
  local out = {}
  for _, h in ipairs(history(key) or {}) do out[#out + 1] = h.code end
  return out
end
function HPI.HistoryForget(key)
  if key ~= nil then
    histCache[key], histGen[key] = nil, (histGen[key] or 0) + 1
    for i, k in ipairs(histOrder) do if k == key then table.remove(histOrder, i); break end end
  else histCache, histGen, histOrder = {}, {}, {} end
end

function HPI.HistoryBuilds() return histBuilds end

function HPI.HistCacheSize() return #histOrder end






local BEST_CACHE_MAX = 64
local bestCache = {}
local bestOrder = {}
local bestBuilds = 0







function HPI.BestInspect(rec, key, opts)
  local insp = type(rec) == "table" and rec.inspect
  if type(insp) ~= "table" or type(insp.items) ~= "table" then return insp end
  opts = opts or {}
  key = key or rec.key




  local kept = opts.kept or (HPI.KeptFor and HPI.KeptFor(rec)) or nil
  local fallback = opts.reader or HPI.ReadCachedStats or HPI.ReadRawStats
  local reader = kept and HPI.KeptReader and HPI.KeptReader(kept, fallback) or fallback
  local cachedOnly = opts.cachedOnly
  if cachedOnly == nil then cachedOnly = fallback == HPI.ReadCachedStats end
  local ec = opts.enchCounted
  if ec == nil and HPI.EnchantCounted then ec = HPI.EnchantCounted() end
  local wantBest = setting("bestGear") ~= false
  local L = wantBest and key and HPI.SnapList and HPI.db and HPI.SnapList(HPI.db, key) or nil
  local stamp = tostring(insp.t) .. ":" .. tostring(key) .. ":" .. tostring(wantBest) .. ":" ..
    tostring(type(L) == "table" and #(L.marks or {}) or 0) .. ":" .. tostring(type(L) == "table" and L.cur and L.cur.t) ..
    ":" .. tostring(opts.spec) .. ":" .. tostring(HPI.WEIGHTS_VERSION)
  local ownSet = opts.spec and type(L) == "table" and type(L.sets) == "table" and L.sets[opts.spec] or nil
  if type(ownSet) ~= "table" or type(ownSet.gear) ~= "string" then ownSet = nil end
  if ownSet then stamp = stamp .. ":" .. tostring(ownSet.t) end
  local ck = tostring(key) .. "\1" .. stamp
  local c = bestCache[ck]
  if c and c.items == insp.items then return c.out end
  local w = opts.spec and HPI.WeightsFor and HPI.WeightsFor(opts.class or rec.class, opts.spec) or nil
  local function value(it, slot)
    local ok, st = pcall(HPI.ItemStatsFor, it, slot, reader, ec)
    if not ok or type(st) ~= "table" then return nil end
    if w then return HPI.StatPointsRaw(st, w) end
    return n0(it.ilvl)
  end
  local cur = insp.items
  local present, empty = insp.present or {}, insp.empty or {}
  local util = {}
  for slot, it in pairs(cur) do
    local why = type(it) == "table" and HPI.IsUtility(it)
    if why then util[#util + 1] = { slot = slot, item = it, why = why } end
  end
  table.sort(util, function(a, b) return a.slot < b.slot end)
  local looks = {}
  if wantBest then
    for _, h in ipairs(history(key, L)) do
      local items = itemsOfCode(h.code, reader == HPI.ReadCachedStats or cachedOnly, kept)
      if items then looks[#looks + 1] = { items = items, t = h.t } end
    end
  end
  local items, from, bestN = {}, {}, 0
  local function usable(it) return type(it) == "table" and not HPI.IsUtility(it) end

  for _, slot in ipairs(SINGLE) do
    local it = cur[slot]
    local best, bv
    if usable(it) then best, bv = it, value(it, slot) end
    if not (best and bv == nil) then
      for _, lk in ipairs(looks) do
        local x = lk.items[slot]
        if usable(x) then
          local v = value(x, slot)
          if v and (not bv or v > bv + 1e-9) then best, bv, from[slot] = x, v, lk.t end
        end
      end
    end
    items[slot] = best
  end

  for _, pr in ipairs(PAIRS) do
    local a, b = cur[pr[1]], cur[pr[2]]
    local stuck = (usable(a) and value(a, pr[1]) == nil) or (usable(b) and value(b, pr[2]) == nil)
    if stuck then
      items[pr[1]] = usable(a) and a or nil; items[pr[2]] = usable(b) and b or nil
    else
      local pool = {}
      local function put(x, slot, t, isCur)
        if not usable(x) then return end
        local v = value(x, slot)
        if not v then return end
        local id = tonumber(x.id) or 0
        for _, e in ipairs(pool) do


          if e.id == id and not (isCur and e.cur) then
            if v > e.v + 1e-9 then e.it, e.v, e.t, e.cur = x, v, t, isCur end
            return
          end
        end
        pool[#pool + 1] = { it = x, v = v, id = id, t = t, cur = isCur, n = #pool }
      end
      put(a, pr[1], nil, true); put(b, pr[2], nil, true)
      for _, lk in ipairs(looks) do put(lk.items[pr[1]], pr[1], lk.t); put(lk.items[pr[2]], pr[2], lk.t) end
      table.sort(pool, function(x, y) if math.abs(x.v - y.v) > 1e-9 then return x.v > y.v end return x.n < y.n end)
      for i = 1, 2 do
        local e = pool[i]
        items[pr[i]] = e and e.it or nil
        if e and not e.cur then from[pr[i]] = e.t end
      end
    end
  end

  do
    local mh, oh = cur[16], cur[17]
    local bm, bo, bv, bt
    local okCur = (mh == nil or usable(mh)) and (oh == nil or usable(oh))
    if okCur and (mh or oh) then
      local v1, v2 = mh and value(mh, 16), oh and value(oh, 17)
      bm, bo = mh, oh
      if (mh and v1 == nil) or (oh and v2 == nil) then bv = nil else bv = HPI.HandsValue(mh, oh, v1, v2, w) end
    end
    if not ((bm or bo) and bv == nil) then
      for _, lk in ipairs(looks) do
        local m, o = lk.items[16], lk.items[17]
        if (m or o) and (m == nil or usable(m)) and (o == nil or usable(o)) then
          local v1, v2 = m and value(m, 16), o and value(o, 17)
          if not ((m and v1 == nil) or (o and v2 == nil)) then
            local v = HPI.HandsValue(m, o, v1, v2, w)
            if not bv or v > bv + 1e-9 then bm, bo, bv, bt = m, o, v, lk.t end
          end
        end
      end
    end
    items[16], items[17] = bm, bo
    if bt then from[16], from[17] = bt, bt end
  end



  if (ownSet or rec.own) and w then
    local class = opts.class or rec.class
    local function sum(its)
      local p, e = {}, {}
      for _, slot in ipairs(HPI.Rules.READ_SLOTS) do if its[slot] then p[slot] = true else e[slot] = true end end
      local okT, tot = pcall(HPI.GearTotals, { t = insp.t, level = insp.level, items = its, present = p, empty = e }, reader, ec,
        { class = class, spec = opts.spec })
      if not okT or type(tot) ~= "table" or tot.partial then return nil end
      local okX, ex = pcall(HPI.ScoreExtras, its, class, opts.spec, w, reader, ec)
      return okX and HPI.StatPointsRaw(tot.t, w) + ex.total or nil
    end
    local function whole(its)
      if type(its) ~= "table" then return nil end
      local clean = {}
      for _, slot in ipairs(HPI.Rules.READ_SLOTS) do
        if its == cur and present[slot] and not cur[slot] then return nil end
        if usable(its[slot]) then clean[slot] = its[slot] end
      end
      return sum(clean), clean
    end
    local top = sum(items)
    local function offer(its, t)
      if not top then return end
      local v, clean = whole(its)
      if not v or v <= top + 1e-9 then return end
      top, items, from = v, clean, {}
      local function on(slot, x) local c = cur[slot]; return type(c) == "table" and c.id == x.id and (c.ench or 0) == (x.ench or 0) end
      for slot, x in pairs(t and clean or {}) do
        local twin = slot == 11 and 12 or slot == 12 and 11 or slot == 13 and 14 or slot == 14 and 13 or slot
        if not on(slot, x) and not on(twin, x) then from[slot] = t end
      end
    end
    offer(cur, nil)
    if ownSet then offer(itemsOfCode(ownSet.gear, reader == HPI.ReadCachedStats or cachedOnly, kept), ownSet.t) end
  end
  local out = {}
  for k, v in pairs(insp) do out[k] = v end
  local np, ne = {}, {}
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do
    if items[slot] then np[slot] = true
    elseif type(cur[slot]) == "table" and HPI.IsUtility(cur[slot]) then ne[slot] = true








    elseif type(cur[slot]) == "table" then ne[slot] = true
    elseif present[slot] and cur[slot] == nil then np[slot] = true
    elseif empty[slot] then ne[slot] = true end
  end
  for slot in pairs(from) do if items[slot] then bestN = bestN + 1 end end
  out.items, out.present, out.empty, out.util, out.from, out.bestN = items, np, ne, util, from, bestN > 0 and bestN or nil


  if bestCache[ck] == nil then
    bestOrder[#bestOrder + 1] = ck
    while #bestOrder > BEST_CACHE_MAX do bestCache[table.remove(bestOrder, 1)] = nil end
  end
  bestCache[ck] = { items = insp.items, out = out }
  bestBuilds = bestBuilds + 1
  return out
end

function HPI.BestBuilds() return bestBuilds end

function HPI.BestCacheSize() return #bestOrder end



function HPI.ScoredGearCode(rec, key, kept)
  if type(rec) ~= "table" or type(rec.inspect) ~= "table" then return nil end
  local spec = HPI.SpecFor and HPI.SpecFor(rec) or nil
  local best = HPI.BestInspect(rec, key, { class = rec.class, spec = spec, kept = kept, cachedOnly = true })
  return best and HPI.GearCode and HPI.GearCode(best) or nil
end
function HPI.OwnScoredGearCode()
  local rec = HPI.OwnRecord and HPI.OwnRecord()
  local card = HPI.OwnCard and HPI.OwnCard()
  if type(rec) ~= "table" or type(rec.inspect) ~= "table" then return nil end
  local best = HPI.BestInspect(rec, rec.key, { class = rec.class, spec = card and card.spec })
  return best and HPI.GearCode and HPI.GearCode(best) or nil
end




function HPI.BestGear(id)
  local own = id == "player" or (HPI.PlayerGUID and id == HPI.PlayerGUID()) or (HPI.OwnKey and id == HPI.OwnKey())
  local rec, key
  if own then
    rec = HPI.OwnRecord and HPI.OwnRecord()
    key = rec and rec.key
  else
    key = (HPI.db and HPI.db.players and HPI.db.players[id]) and id or (HPI.KeyForGUID and HPI.KeyForGUID(id))
    rec = key and HPI.db.players[key]
  end
  if type(rec) ~= "table" or type(rec.inspect) ~= "table" then return nil end
  local card = own and HPI.OwnCard and HPI.OwnCard() or nil
  local spec = card and card.spec or (HPI.SpecFor and HPI.SpecFor(rec)) or nil
  local best = HPI.BestInspect(rec, key, { class = rec.class, spec = spec })
  if type(best) ~= "table" then return nil end
  return { key = key, items = best.items, from = best.from or {}, util = best.util or {}, class = rec.class, spec = spec }
end



function HPI.OwnGearSettled()
  if HPI.Safe and HPI.Safe(IsMounted) == true then return false, "mounted" end
  local at = HPI.ownGearChangedAt
  if num(at) and HPI.Clock and HPI.Clock() - at < (HPI.OWN_SETTLE or 3) - 0.01 then return false, "swapping" end
  for _, slot in ipairs(HPI.Rules and HPI.Rules.READ_SLOTS or {}) do
    local link = HPI.Plain(HPI.Safe(GetInventoryItemLink, "player", slot), "string")
    local p = link and HPI.ParseLink(link)
    local why = p and HPI.IsUtility({ id = p.id, ench = p.ench })

    if why and why ~= "commission" and why ~= "shirt" and why ~= "tabard" then return false, why end
  end
  return true
end



function HPI.RevalueCards(db, y)
  local out = {}
  for key, p in pairs(type(db) == "table" and type(db.players) == "table" and db.players or {}) do
    if y then y() end
    local c = type(p) == "table" and p.pts
    if type(c) == "table" and c.v == HPI.CARD_V and not c.partial then
      local h = { card = c, key = key, guid = p.guid, level = p.level,
        name = HPI.FullName and HPI.FullName(p) or p.name }
      out[key] = h
      if type(p.guid) == "string" then out[p.guid] = h end
    end
  end
  local own = HPI.OwnCard and HPI.OwnCard(true)
  local me = HPI.PlayerGUID and HPI.PlayerGUID()
  if type(own) == "table" and not own.partial and me then
    local h = { card = own, guid = me, key = HPI.OwnKey and HPI.OwnKey() or nil,
      name = HPI.OwnFullName and HPI.OwnFullName() or nil, level = HPI.Plain(HPI.Safe(UnitLevel, "player"), "number") }
    local okg, g = pcall(HPI.OwnScoredGearCode)
    if okg then h.gear = g end
    out[me] = h
    if h.key then out[h.key] = h end
  end
  return out
end


local function mapped(raw)
  if type(raw) ~= "table" then return nil end
  local st, dps, ok, show = HPI.MapItemStats(raw)
  if not ok then return nil end
  for k, v in pairs(show or {}) do st[k] = (st[k] or 0) + v end
  return st, dps
end
local function withDps(t, dps, slot, it)
  if dps and t then
    if slot == 16 then t.MH_DPS = dps
    elseif slot == 17 and type(it) == "table" and it.cls == (HPI.Rules and HPI.Rules.CLASS_WEAPON) then t.OH_DPS = dps
    elseif slot == 18 then t.RANGED_DPS = dps end
  end
  return t
end

local function plainLink(link)
  local id = type(link) == "string" and link:match("item:(%d+)")
  return id and ("item:" .. id) or nil
end
local function hasSuffix(link)
  local body = type(link) == "string" and link:match("item:([%-%d:]*)") or ""
  local f, i = {}, 0
  for x in (body .. ":"):gmatch("([^:]*):") do i = i + 1; f[i] = x end
  return (tonumber(f[7] or "") or 0) ~= 0 or (tonumber(f[13] or "") or 0) > 0
end
local function pick(t, tok, class, w)
  if type(t) ~= "table" then return 0 end
  if tok == "points" then return w and HPI.StatPointsRaw(t, w) or 0 end
  if tok == "AP_TOTAL" then
    local f = class and HPI.AP_PER and HPI.AP_PER[class]
    if type(f) ~= "table" then return 0 end
    return n0(t.ATTACK_POWER) + n0(t.STR) * f.str + n0(t.AGI) * f.agi
  end
  return n0(t[tok])
end







function HPI.StatSourceModel(items, tok, opts)
  opts = opts or {}
  local reader = opts.reader or HPI.ReadRawStats
  local ec = opts.enchCounted
  if ec == nil and HPI.EnchantCounted then ec = HPI.EnchantCounted() end
  local class = opts.class
  local w, scale
  if tok == "points" then
    w = HPI.WeightsFor and HPI.WeightsFor(class, opts.spec)
    local bis = HPI.BisRawFor(class, opts.spec, opts.level)
    scale = bis and 1000 / bis or nil
  end
  local res = { tok = tok, rows = {}, sets = {}, total = 0, unread = 0, util = opts.util or {} }
  if type(items) ~= "table" then return res end
  local rowBy = {}
  local kinds, kindRows = {}, {}
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do
    local it = items[slot]
    if type(it) == "table" then
      local row = { slot = slot, item = it, base = 0, suffix = 0, ench = 0, set = 0, equip = 0, total = 0 }
      local okr, raw = pcall(reader, it.link)
      local g, dps = mapped(okr and raw or nil)
      if not g then
        res.unread = res.unread + 1
        row.unread = true
      else
        withDps(g, dps, slot, it)
        local e = tonumber(it.ench)
        local et = {}
        if e and e > 0 then
          for k, v in pairs((HPI.ENCHANT_STATS or {})[e] or {}) do et[k] = (et[k] or 0) + v end
          if not ec then for k, v in pairs((HPI.ENCHANT_RES or {})[e] or {}) do et[k] = (et[k] or 0) + v end end
          row.enchId = e
        end
        local itemV = pick(g, tok, class, w)
        local enchV = pick(et, tok, class, w)
        if ec then itemV = itemV - pick((HPI.ENCHANT_STATS or {})[e] or {}, tok, class, w) end
        local baseV = itemV
        if hasSuffix(it.link) then
          local okb, rawB = pcall(reader, plainLink(it.link))
          local b, bdps = mapped(okb and rawB or nil)
          if b then withDps(b, bdps, slot, it); baseV = pick(b, tok, class, w) end
        end
        row.base, row.suffix, row.ench = baseV, itemV - baseV, enchV

        if HPI.TrinketOnUse then
          local okU, u = pcall(HPI.TrinketOnUse, it, slot, { class = class, spec = opts.spec })
          if okU and type(u) == "table" and type(u.stats) == "table" then
            row.onUse, row.onuse = u, pick(u.stats, tok, class, w)
          end
        end
        if tok == "points" and w then
          local sim = HPI.SIM_ITEM and HPI.SIM_ITEM[tonumber(it.id) or -1]
          if sim and w[sim] then row.onuse, row.simmed = n0(row.onuse) + w[sim], true end
        end
        if tok == "EXPERTISE" then row.equip = n0((HPI.EQUIP_EXPERTISE or {})[tonumber(it.id) or -1]) end
        if tok == "WEAPON_SKILL" then
          for _, k in ipairs(skillsOf(it.id) or {}) do
            kinds[k[1]] = (kinds[k[1]] or 0) + k[2]
            kindRows[k[1]] = kindRows[k[1]] or {}
            kindRows[k[1]][slot] = (kindRows[k[1]][slot] or 0) + k[2]
          end
        end
      end
      res.rows[#res.rows + 1] = row
      rowBy[slot] = row
    end
  end
  if tok == "WEAPON_SKILL" then
    local bestK, bestV = nil, 0
    for k, v in pairs(kinds) do if v > bestV or (v == bestV and bestK and k < bestK) then bestK, bestV = k, v end end
    res.skill = bestK
    for slot, v in pairs(bestK and kindRows[bestK] or {}) do rowBy[slot].equip = v end
  end

  for _, s in ipairs(HPI.SetsWorn(items)) do
    local v = 0
    local lines = {}
    for _, b in ipairs(s.active) do
      local bv = tok ~= "points" and pick(b.st or {}, tok, class) or 0
      if tok == "WEAPON_SKILL" then bv = n0((b.st or {}).WEAPON_SKILL) end
      if bv ~= 0 then v = v + bv; lines[#lines + 1] = { k = b.k, t = b.t, v = bv } end
    end
    local entry = { id = s.id, name = s.set.n, n = s.n, max = #(s.set.p or {}), slots = s.slots, value = v, lines = lines,
      active = s.active, bonuses = s.set.b }
    res.sets[#res.sets + 1] = entry
    if v ~= 0 and #s.slots > 0 then
      local share = {}
      if v == math.floor(v) then
        local each, extra = math.floor(v / #s.slots), v - math.floor(v / #s.slots) * #s.slots
        for i = 1, #s.slots do share[i] = each + (i <= extra and 1 or 0) end
      else
        for i = 1, #s.slots do share[i] = v / #s.slots end
      end
      for i, slot in ipairs(s.slots) do
        local r = rowBy[slot]
        if r then r.set = r.set + share[i]; r.setId = s.id end
      end
    end
    for _, slot in ipairs(s.slots) do if rowBy[slot] and not rowBy[slot].setId then rowBy[slot].setId = s.id end end
  end


  if tok == "points" and w and scale and HPI.ScoreExtras then
    local okE, ex = pcall(HPI.ScoreExtras, items, class, opts.spec, w, reader, ec)
    if okE and type(ex) == "table" then
      for slot, v in pairs(ex.slots) do if rowBy[slot] then rowBy[slot].equip = rowBy[slot].equip + v * scale end end
      if (ex.hands or 0) ~= 0 then res.hands = ex.hands * scale end
      for _, e in ipairs(res.sets) do
        local v = (ex.sets[e.id] or 0) * scale
        if v ~= 0 and #e.slots > 0 then
          e.value = e.value + v
          for _, slot in ipairs(e.slots) do
            local r = rowBy[slot]
            if r then r.set = r.set + v / #e.slots; r.setId = r.setId or e.id end
          end
        end
      end
    end
  end
  for _, r in ipairs(res.rows) do
    if tok == "points" then
      r.base, r.suffix, r.ench = r.base * (scale or 0), r.suffix * (scale or 0), r.ench * (scale or 0)
      r.onuse = n0(r.onuse) * (scale or 0)
    end
    r.total = r.base + r.suffix + r.ench + r.set + r.equip + n0(r.onuse)
    res.total = res.total + r.total
  end
  if tok == "points" and w and scale and HPI.HIT_CAP and HPI.HIT_CAP[w] then
    local okT, tot = pcall(HPI.GearTotals, { items = items }, reader, ec, { class = class, spec = opts.spec })
    if okT and type(tot) == "table" then
      res.overHit = HPI.HitOver(tot.t, w)
      res.over = res.overHit * (w.HIT or 0) * scale
      res.total = res.total - res.over
    end
  end
  return res
end


function HPI.RecordOf(class, tok, id, key)
  local r = HPI.db and HPI.db.records
  if type(r) ~= "table" then return nil end
  local R = type(r.class) == "table" and type(r.class[class]) == "table" and r.class[class][tok]
  if type(R) ~= "table" then return nil end
  if (id and (R.guid == id or R.key == id)) or (key and (R.key == key or R.guid == key)) then return R end
  return nil, R
end


local KIT_PAIRS = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }



HPI.BIS_NEAR = 950
function HPI.BisTier(class, spec, items, points)
  local kit = HPI.BisKit and HPI.BisKit(class, spec)
  if type(kit) ~= "table" or type(items) ~= "table" then return nil end
  local match, of, short = 0, 0, {}
  for slot, k in pairs(kit) do
    of = of + 1
    local it = items[slot]
    local ok = type(it) == "table" and tonumber(it.id) == k.id
    local other = KIT_PAIRS[slot]
    if not ok and other and type(items[other]) == "table" and tonumber(items[other].id) == k.id then
      it, ok = items[other], (kit[other] == nil or kit[other].id ~= k.id or tonumber((items[slot] or {}).id) == k.id)
    end
    if ok and type(k.ench) == "table" then
      local e = tonumber(it.ench) or 0
      local hit = false
      for _, x in ipairs(k.ench.ids or {}) do if x == e then hit = true end end

      if not hit and e > 0 and not (k.ench.ids and k.ench.ids[1]) then hit = true end
      if not hit and e > 0 and not hit then

        local mine = (HPI.ENCHANT_STATS or {})[e] or {}
        hit = true
        for t, v in pairs(k.ench.st or {}) do if t ~= "WEAPON_DMG" and n0(mine[t]) < v then hit = false end end
      end
      ok = hit
    end
    if ok then match = match + 1 else short[#short + 1] = slot end
  end
  table.sort(short)
  local tier
  if match == of and of > 0 and n0(points) >= 1000 then tier = "pure"
  elseif n0(points) >= HPI.BIS_NEAR then tier = "near" end
  return { tier = tier, match = match, of = of, short = short }
end


function HPI.BisBadge(t, points)
  if type(t) ~= "table" or not t.tier then return nil end
  if t.tier == "pure" then return "[Pure BiS]" end
  return "[Near BiS " .. (HPI.Thousands and HPI.Thousands(HPI.CapScore(points)) or tostring(HPI.CapScore(points))) .. "]"
end

if type(HPI.Badges) == "function" and not HPI.pin21Badges then
  HPI.pin21Badges = HPI.Badges
  HPI.Badges = function(rec, ctx)
    local out = HPI.pin21Badges(rec, ctx)
    local card = type(rec) == "table" and type(rec.pts) == "table" and rec.pts or nil
    if card and num(card.points) and card.points >= HPI.BIS_NEAR and not card.partial and not card.guessed then
      local ok, t = pcall(function()
        local best = HPI.BestInspect(rec, nil, { class = rec.class, spec = card.spec })
        return HPI.BisTier(rec.class, card.spec, best and best.items, card.points)
      end)
      local b = ok and HPI.BisBadge(t, card.points)
      if b and type(out) == "table" then out[#out + 1] = b end
    end
    return out
  end
end


local GREEN, GREY_C, OWNED, HEAD = { 0.1, 1, 0.1 }, { 0.5, 0.5, 0.5 }, { 1, 1, 0.6 }, { 1, 0.82, 0 }

local INV_SLOT = { [1] = 1, [2] = 2, [3] = 3, [5] = 5, [20] = 5, [6] = 6, [7] = 7, [8] = 8, [9] = 9, [10] = 10,
  [11] = 11, [12] = 13, [16] = 15, [13] = 16, [17] = 16, [21] = 16, [22] = 17, [14] = 17, [23] = 17, [15] = 18,
  [25] = 18, [26] = 18, [28] = 18 }



function HPI.SetTipFix(lines, id, items)
  local sid = (HPI.ITEM_SET_OF or {})[tonumber(id) or -1]
  local S = sid and (HPI.ITEM_SETS or {})[sid]
  if not S or type(lines) ~= "table" or type(items) ~= "table" then return nil end
  local worn, wornIds, wornSlots = 0, {}, {}
  for _, slot in ipairs(SET_SLOTS) do
    local it = items[slot]
    local iid = type(it) == "table" and tonumber(it.id)
    if iid and (HPI.ITEM_SET_OF or {})[iid] == sid then
      if not wornIds[iid] then wornIds[iid] = true; worn = worn + 1 end
      wornSlots[slot] = true
    end
  end
  local names = {}
  for i, n in ipairs(S.pn or {}) do names[n] = i end
  local inBlock = false
  for _, L in ipairs(lines) do
    local text = type(L.text) == "string" and L.text or ""
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local nm, a, b = plain:match("^(.-) %((%d+)/(%d+)%)%s*$")
    if nm and nm == S.n then
      inBlock = true
      L.set(nm .. " (" .. worn .. "/" .. b .. ")")
      L.color(HEAD[1], HEAD[2], HEAD[3])
    elseif inBlock then
      local trimmed = plain:gsub("^%s+", ""):gsub("%s+$", "")
      local k = plain:match("^%((%d+)%) Set:")
      local i = names[trimmed]
      if k then
        local c = worn >= tonumber(k) and GREEN or GREY_C
        L.color(c[1], c[2], c[3])
      elseif i then
        local pid = S.p[i]
        local own = wornIds[pid] == true
        if not own then
          local slot = INV_SLOT[(S.pt or {})[i] or -1]
          if slot and (wornSlots[slot] or (slot == 11 and wornSlots[12]) or (slot == 13 and wornSlots[14])) then own = true end
        end
        local c = own and OWNED or GREY_C
        L.color(c[1], c[2], c[3])
      elseif trimmed ~= "" then
        inBlock = false
      end
    end
  end
  return worn
end


if not (HPI.IsForever and HPI.IsForever()) then return end

local SLOT_NAME = { [1] = "HeadSlot", [2] = "NeckSlot", [3] = "ShoulderSlot", [5] = "ChestSlot", [6] = "WaistSlot",
  [7] = "LegsSlot", [8] = "FeetSlot", [9] = "WristSlot", [10] = "HandsSlot", [11] = "Finger0Slot", [12] = "Finger1Slot",
  [13] = "Trinket0Slot", [14] = "Trinket1Slot", [15] = "BackSlot", [16] = "MainHandSlot", [17] = "SecondaryHandSlot",
  [18] = "RangedSlot" }

local SET_COLOURS = { { 0.2, 0.85, 0.35 }, { 0.3, 0.6, 1 }, { 0.75, 0.4, 1 }, { 1, 0.55, 0.15 }, { 1, 0.3, 0.4 } }
local STAT_HEX = { STR = "ff7d5a", AGI = "6cff6c", STA = "ffd24d", INT = "6cb6ff", SPI = "c8a2ff", ATTACK_POWER = "ff9d5c",
  AP_TOTAL = "ff9d5c", SPELL_POWER = "b38cff", HEALING = "7dffb0", CRIT = "ff5c5c", HIT = "ffe066", DEFENSE = "a0c8ff",
  ARMOR = "d0d0d0", FIRE_RES = "ff6a33", NATURE_RES = "5cff5c", FROST_RES = "7fd4ff", SHADOW_RES = "b070ff",
  ARCANE_RES = "ff8cff", EXPERTISE = "ffb84d", WEAPON_SKILL = "e6e6e6", points = "ffd100" }
local ENCH_ICON = "Interface\\Icons\\Trade_Engraving"
local W_POP, ROW_H = 430, 15

local view = { key = nil, tok = nil, frames = nil, items = nil }
local pop, overlays = nil, {}

local function inCombat() return HPI.Safe(InCombatLockdown) ~= false end
local function rgbOf(h) return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 end


local function slotFrames(kind)
  local out = {}
  if kind == "sheet" then
    local s = HPI.SheetFrame and HPI.SheetFrame()
    for slot, b in pairs(type(s) == "table" and type(s.slots) == "table" and s.slots or {}) do out[slot] = b end
    return out
  end
  local prefix = kind == "inspect" and "Inspect" or "Character"
  for slot, name in pairs(SLOT_NAME) do
    local f = HPI.Global and HPI.Global(prefix .. name) or _G[prefix .. name]
    if type(f) == "table" then out[slot] = f end
  end
  return out
end

local function overlayFor(b)
  local o = overlays[b]
  if o then return o end
  o = CreateFrame("Frame", nil, b)
  o:SetAllPoints(b)
  local okL, lv = pcall(b.GetFrameLevel, b)
  pcall(o.SetFrameLevel, o, (okL and tonumber(lv) or 1) + 5)
  o.num = o:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  o.num:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", -1, 2)
  o.enchIcon = o:CreateTexture(nil, "OVERLAY")
  o.enchIcon:SetSize(11, 11)
  o.enchIcon:SetPoint("TOPLEFT", o, "TOPLEFT", 1, -1)
  o.enchIcon:SetTexture(ENCH_ICON)
  o.ench = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  o.ench:SetPoint("LEFT", o.enchIcon, "RIGHT", 1, 0)
  o.edge = {}
  for i = 1, 4 do o.edge[i] = o:CreateTexture(nil, "OVERLAY") end
  o.edge[1]:SetPoint("TOPLEFT", o, "TOPLEFT", -2, 2); o.edge[1]:SetPoint("TOPRIGHT", o, "TOPRIGHT", 2, 2); o.edge[1]:SetHeight(2)
  o.edge[2]:SetPoint("BOTTOMLEFT", o, "BOTTOMLEFT", -2, -2); o.edge[2]:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", 2, -2)
  o.edge[2]:SetHeight(2)
  o.edge[3]:SetPoint("TOPLEFT", o, "TOPLEFT", -2, 2); o.edge[3]:SetPoint("BOTTOMLEFT", o, "BOTTOMLEFT", -2, -2); o.edge[3]:SetWidth(2)
  o.edge[4]:SetPoint("TOPRIGHT", o, "TOPRIGHT", 2, 2); o.edge[4]:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", 2, -2); o.edge[4]:SetWidth(2)
  o.slotButton = b
  o.pin = {}
  overlays[b] = o

  if b.HookScript then
    b:HookScript("OnEnter", function() if o.pin.setId and o:IsShown() then HPI.SrcLightSet(o.pin.setId, true) end end)
    b:HookScript("OnLeave", function() if o.pin.setId and o:IsShown() then HPI.SrcLightSet(o.pin.setId, false) end end)
  end
  return o
end

local function hideOverlays()
  for _, o in pairs(overlays) do o:Hide(); o.pin.setId = nil end
  if pop and pop.chips then for _, c in ipairs(pop.chips) do c:Hide() end end
end

local litN = 0
function HPI.SrcLitCount() return litN end
function HPI.SrcLightSet(setId, on)
  litN = 0
  for _, o in pairs(overlays) do
    if o:IsShown() and o.pin.setId then
      local lit = on and o.pin.setId == setId
      if lit then litN = litN + 1 end
      for _, e in ipairs(o.edge) do
        local c = o.pin.setColour or { 1, 1, 1 }
        e:SetColorTexture(c[1], c[2], c[3], (not on or lit) and 1 or 0.25)
        if lit then e:SetHeight(3) end
      end
      pcall(o.SetAlpha, o, (not on or lit) and 1 or 0.45)
    end
  end
  if pop and pop.chips then
    for _, c in ipairs(pop.chips) do if c:IsShown() then pcall(c.SetAlpha, c, (not on or c.setId == setId) and 1 or 0.4) end end
  end
end


local function resolve(id, tok)
  local own = id == "player" or (HPI.PlayerGUID and id == HPI.PlayerGUID()) or (HPI.OwnKey and id == HPI.OwnKey())
  local st = { tok = tok, own = own }
  if own then
    st.key, st.guid = HPI.OwnKey and HPI.OwnKey(), HPI.PlayerGUID and HPI.PlayerGUID()
    local rec = HPI.OwnRecord and HPI.OwnRecord()
    st.card = HPI.OwnCard and HPI.OwnCard()
    st.rec, st.class = rec, rec and rec.class
    st.name = HPI.OwnFullName and HPI.OwnFullName() or (rec and rec.name)
  else
    st.key = (HPI.db and HPI.db.players and HPI.db.players[id]) and id or (HPI.KeyForGUID and HPI.KeyForGUID(id))
    st.rec = st.key and HPI.db.players[st.key]
    if type(st.rec) ~= "table" then return nil end
    st.guid, st.class = st.rec.guid, st.rec.class
    st.name = HPI.FullName and HPI.FullName(st.rec) or st.rec.name
    local ok, card = pcall(HPI.CardFor, st.rec, HPI.CardOpts and HPI.CardOpts() or {})
    st.card = ok and card or nil
  end
  if type(st.rec) ~= "table" or type(st.rec.inspect) ~= "table" then return nil end
  st.spec = st.card and st.card.spec or (HPI.SpecFor and HPI.SpecFor(st.rec))
  local best = HPI.BestInspect(st.rec, st.key, { class = st.class, spec = st.spec })
  st.items, st.util, st.from = best and best.items or st.rec.inspect.items, best and best.util or {}, best and best.from or {}
  st.now = tok == "points" and HPI.ShowCardRaw(st.card, HPI.RowLevel(st.rec, st.card)) or (st.card and HPI.RecordStatValue(st.card, tok))

  if tok ~= "points" then
    local R = HPI.RecordOf(st.class, tok, st.guid, st.key)
    if R then
      st.record = R
      local items = R.g and HPI.GearDecode and HPI.GearDecode(R.g) and itemsOfCode(R.g)
      if items then st.recItems = items end
    end
  else
    local r = HPI.db and HPI.db.records
    local e = type(r) == "table" and type(r.spec) == "table" and r.spec[tostring(st.class) .. ":" .. tostring(st.spec)]
    local R = type(e) == "table" and e.points
    if type(R) == "table" and ((st.guid and R.guid == st.guid) or (st.key and R.key == st.key)) then st.record = R end
  end
  local items = st.recItems or st.items
  st.model = HPI.StatSourceModel(items, tok, { class = st.class, spec = st.spec, util = st.util, level = HPI.RowLevel(st.rec, st.card) })
  return st
end
HPI.SrcResolve = resolve

local function paintOverlay(st, kind)
  hideOverlays()
  if setting("srcOverlay") == false then return end
  local frames = slotFrames(kind)
  local tok = st.tok
  local hex = STAT_HEX[tok] or "ffffff"
  local setColour, ci = {}, 0
  for _, s in ipairs(st.model.sets) do
    if #s.slots >= 1 then ci = ci + 1; setColour[s.id] = SET_COLOURS[(ci - 1) % #SET_COLOURS + 1] end
  end
  for _, r in ipairs(st.model.rows) do
    local b = frames[r.slot]
    if b then
      local o = overlayFor(b)
      local itemPart = r.base + r.suffix + r.equip
      o.num:SetText(itemPart ~= 0 and hexText(hex, signed(tok, itemPart)) or "")
      if r.ench ~= 0 then
        o.enchIcon:Show(); o.ench:SetText(hexText("e6ccff", signed(tok, r.ench))); o.ench:Show()
      else o.enchIcon:Hide(); o.ench:Hide() end
      o.pin.setId = setting("srcSets") ~= false and r.setId or nil
      o.pin.setColour = o.pin.setId and setColour[o.pin.setId] or nil
      for _, e in ipairs(o.edge) do
        if o.pin.setColour then e:SetColorTexture(o.pin.setColour[1], o.pin.setColour[2], o.pin.setColour[3], 1); e:Show() else e:Hide() end
      end
      o:Show()
    end
  end
  st.setColour = setColour
end


local COLS = { { "slot", 58 }, { "item", 132 }, { "base", 36 }, { "suffix", 38 }, { "ench", 38 }, { "set", 34 },
  { "total", 44 } }
local function makePop()
  local f = CreateFrame("Frame", "ChaseScoreStatSources", UIParent, "BackdropTemplate")
  f:SetSize(W_POP, 300)
  f:SetPoint("CENTER", UIParent, "CENTER", 260, 40)
  f:SetFrameStrata("DIALOG")
  f:EnableMouse(true)
  f:SetMovable(true)
  pcall(f.RegisterForDrag, f, "LeftButton")
  f:SetScript("OnDragStart", function(self) pcall(self.StartMoving, self) end)
  f:SetScript("OnDragStop", function(self) pcall(self.StopMovingOrSizing, self) end)
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints(f)
  f.bg:SetColorTexture(0.045, 0.038, 0.03, 0.96)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
  f.title:SetJustifyH("LEFT")
  f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.sub:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -26)
  f.sub:SetJustifyH("LEFT")
  f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 2)
  f.close:SetScript("OnClick", function() HPI.HideStatSources() end)

  f.prev = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  f.prev:SetSize(22, 18); f.prev:SetText("<")
  f.prev:SetPoint("TOPRIGHT", f, "TOPRIGHT", -78, -8)
  f.next = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  f.next:SetSize(22, 18); f.next:SetText(">")
  f.next:SetPoint("TOPRIGHT", f, "TOPRIGHT", -28, -8)
  local function step(d)
    local list, at = HPI.SRC_STATS, 1
    for i, t in ipairs(list) do if t == view.tok then at = i end end
    local nt = list[(at - 1 + d) % #list + 1]
    if view.key then HPI.ShowStatSources(view.id or view.key, nt) end
  end
  f.prev:SetScript("OnClick", function() step(-1) end)
  f.next:SetScript("OnClick", function() step(1) end)
  f.head = {}
  local x = 10
  for i, c in ipairs(COLS) do
    local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h:SetPoint("TOPLEFT", f, "TOPLEFT", x, -46)
    h:SetWidth(c[2]); h:SetJustifyH(i <= 2 and "LEFT" or "RIGHT")
    h:SetText(({ slot = "Slot", item = "Item", base = "Base", suffix = "Suffix", ench = "Ench", set = "Set",
      total = "Total" })[c[1]])
    f.head[i] = h
    x = x + c[2] + 4
  end
  f.rows, f.chips = {}, {}
  return f
end

local function rowAt(f, i)
  local r = f.rows[i]
  if r then return r end
  r = { cells = {} }
  local x = 10
  for j, c in ipairs(COLS) do
    local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetWidth(c[2]); fs:SetJustifyH(j <= 2 and "LEFT" or "RIGHT")
    pcall(fs.SetWordWrap, fs, false)
    r.cells[j] = fs
    r.x = r.x or {}
    r.x[j] = x
    x = x + c[2] + 4
  end
  f.rows[i] = r
  return r
end

local function itemName(it)
  if type(it) ~= "table" then return "" end
  local CI = C_Item or {}
  local nm = HPI.Safe(CI.GetItemInfo or GetItemInfo, it.link or it.id)
  if type(nm) == "string" and nm ~= "" then return nm end
  local l = type(it.link) == "string" and it.link:match("%[(.-)%]")
  return l or ("item " .. tostring(it.id))
end



function HPI.StatSourceLines(st)
  local tok, m = st.tok, st.model
  local word = HPI.SrcWord(tok)
  local out = { rows = {}, sets = {}, util = {}, foot = {} }
  out.title = "Where " .. (st.own and "your" or ((st.name or "their") .. "'s")) .. " " .. word .. " comes from"
  if tok == "points" then out.title = out.title .. " (raw CS contributions)" end
  if tok == "WEAPON_SKILL" and m.skill then out.title = out.title .. " (" .. m.skill .. ")" end
  local SN = HPI.Rules and HPI.Rules.SLOT_NAMES or {}

  local shown = {}
  if tok == "points" then
    local want = math.floor(m.total + 0.5)
    local sum, rem = 0, {}
    for i, r in ipairs(m.rows) do
      shown[i] = math.floor(r.total); sum = sum + shown[i]; rem[#rem + 1] = { i = i, f = r.total - shown[i] }
    end
    table.sort(rem, function(a, b) if a.f ~= b.f then return a.f > b.f end return a.i < b.i end)
    local k = 1
    while sum < want and rem[k] do shown[rem[k].i] = shown[rem[k].i] + 1; sum = sum + 1; k = k + 1 end
    out.sumOk = sum == want
  else
    local sum = 0
    for i, r in ipairs(m.rows) do shown[i] = r.total; sum = sum + r.total end
    out.sumOk = math.abs(sum - m.total) < 1e-6
  end
  for i, r in ipairs(m.rows) do
    if r.total ~= 0 or r.unread then
      out.rows[#out.rows + 1] = {
        SN[r.slot] or tostring(r.slot), itemName(r.item),
        r.unread and "?" or valText(tok, r.base + r.equip + n0(r.onuse)), r.suffix ~= 0 and valText(tok, r.suffix) or "",
        r.ench ~= 0 and valText(tok, r.ench) or "", r.set ~= 0 and valText(tok, r.set) or "",
        r.unread and "not loaded" or valText(tok, shown[i]), slot = r.slot, setId = r.setId }
    end
  end


  out.onUse = {}
  local function two(tok, v)
    if not num(v) then return "-" end
    local s = string.format("%.2f", v):gsub("%.?0+$", "")
    return s .. (PCT[tok] and "%" or "")
  end
  for _, r in ipairs(m.rows) do
    local u = r.onUse
    if type(u) == "table" then
      local word = r.slot == 13 and "Trinket0" or r.slot == 14 and "Trinket1" or
        (HPI.Rules and HPI.Rules.SLOT_NAMES and HPI.Rules.SLOT_NAMES[r.slot]) or tostring(r.slot)
      local what = {}
      for _, l in ipairs(u.lines or {}) do
        what[#what + 1] = string.format("+%s %s (%s for %ss / %ss cd, %s)", two(l.tok, l.amount * l.dur / l.cd),
          HPI.SrcWord(l.tok), two(l.tok, l.amount), l.dur, l.cd, l.how)
      end
      if u.source == "measured" then
        what[#what + 1] = string.format("+%s %s (%s, valued at the spec's DPS weight)", two("MH_DPS", u.stats.MH_DPS),
          HPI.SrcWord("MH_DPS"), u.how)
      elseif u.source == "unknown" then
        local first = ""
        for _, l in ipairs(u.skipped or {}) do if first == "" or l:match("^Use:") then first = l end end
        what[1] = u.how .. " (" .. first:sub(1, 60) .. (#first > 60 and "..." or "") .. ")"
      elseif not what[1] then what[1] = u.how or u.source end
      out.onUse[#out.onUse + 1] = { text = word .. ": " .. itemName(r.item) .. "  " .. table.concat(what, "; "),
        slot = r.slot, unknown = u.source == "unknown" }
    end
  end
  for _, s in ipairs(m.sets) do
    local parts = {}
    for _, l in ipairs(s.lines) do parts[#parts + 1] = "(" .. l.k .. ") " .. signed(tok, l.v) end
    local text = s.name .. " " .. s.n .. "/" .. s.max .. (s.value ~= 0 and ("  Set: " .. signed(tok, s.value) ..
      "  " .. table.concat(parts, ", ")) or "  (no " .. word .. " from it)")
    out.sets[#out.sets + 1] = { text = text, setId = s.id, value = s.value }
  end
  for _, u in ipairs(m.util or {}) do
    out.util[#out.util + 1] = (SN[u.slot] or tostring(u.slot)) .. ": " .. itemName(u.item) .. " (" .. u.why .. ")"
  end
  local total = m.total
  if tok == "points" then
    out.foot[#out.foot + 1] = { text = "Total " .. HPI.Thousands(HPI.CapScore(total)) .. " = " .. HPI.BRAND .. " " ..
      (num(st.now) and HPI.Thousands(HPI.CapScore(st.now)) or "?") .. "  (set bonuses are not in " .. HPI.BRAND .. ")", hex = "ffd100" }
    if total > 1000 then
      out.foot[#out.foot + 1] = { text = "raw CS " .. HPI.Thousands(total) .. " (uncapped contributions)", hex = "9d9d9d" }
    end
  else
    out.foot[#out.foot + 1] = { text = "Total " .. valText(tok, total), hex = "ffffff" }
  end
  if tok == "WEAPON_SKILL" and HPI.WEAPON_SKILL_SOURCE then
    out.foot[#out.foot + 1] = { text = "In " .. (HPI.BRAND or "ChaseScore") .. ": " .. HPI.WEAPON_SKILL_SOURCE, hex = "9d9d9d" }
  end
  if st.record then
    local same = math.abs(n0(st.record.v) - total) < 0.05 or (tok == "points")
    local when = st.record.t and HPI.AgeText and HPI.Now and (HPI.AgeText(HPI.Now() - st.record.t) .. " ago") or ""
    out.foot[#out.foot + 1] = { text = "Record " .. (tok == "points" and HPI.Thousands(HPI.CapScore(HPI.LevelValue(st.record.v, st.class, st.spec, HPI.RowLevel(st.rec, st.card)))) or valText(tok, st.record.v)) ..
      ", set " .. when .. (st.recItems and " with the gear shown" or "") .. (same and "  (matches)" or "  (does not match: see above)"),
      hex = same and "40c040" or "ff4040" }
    if st.recItems and num(st.now) and math.abs(st.now - n0(st.record.v)) > 0.05 then
      out.foot[#out.foot + 1] = { text = "With what is worn now: " .. (tok == "points" and HPI.Thousands(HPI.CapScore(st.now)) or valText(tok, st.now)), hex = "c8c8c8" }
    end
  end
  return out
end

local function paintPop(st)
  if setting("srcPopout") == false then if pop then pop:Hide() end return end
  pop = pop or makePop()
  local L = HPI.StatSourceLines(st)
  pop.title:SetText(L.title)
  pop.sub:SetText(hexText("9d9d9d", "Click a stat on the card or a record badge. " ..
    (st.from and next(st.from) and "Some slots are older gear: their best seen." or "")))
  local y = -62
  local n = 0
  local function line(cells, hex)
    n = n + 1
    local r = rowAt(pop, n)
    for j, fs in ipairs(r.cells) do
      fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", pop, "TOPLEFT", r.x[j], y)
      local t = cells[j] or ""
      fs:SetText(hex and t ~= "" and hexText(hex, t) or t); fs:Show()
    end
    y = y - ROW_H
  end
  for _, c in ipairs(L.rows) do line(c) end
  if L.onUse and L.onUse[1] then
    y = y - 4
    line({ "On-use trinkets (averaged over the cooldown)" }, "9d9d9d")
    for _, u in ipairs(L.onUse) do line({ u.text }, u.unknown and "ff9f40" or "8a8a8a") end
  end
  y = y - 4
  for i, s in ipairs(L.sets) do
    local chip = pop.chips[i]
    if not chip then
      chip = CreateFrame("Button", nil, pop)
      chip:SetSize(W_POP - 20, ROW_H)
      chip.text = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      chip.text:SetPoint("LEFT", chip, "LEFT", 14, 0); chip.text:SetJustifyH("LEFT")
      chip.swatch = chip:CreateTexture(nil, "OVERLAY")
      chip.swatch:SetSize(9, 9); chip.swatch:SetPoint("LEFT", chip, "LEFT", 0, 0)
      chip:SetScript("OnEnter", function(self) HPI.SrcLightSet(self.setId, true) end)
      chip:SetScript("OnLeave", function(self) HPI.SrcLightSet(self.setId, false) end)
      pop.chips[i] = chip
    end
    chip:ClearAllPoints(); chip:SetPoint("TOPLEFT", pop, "TOPLEFT", 10, y)
    chip.setId = s.setId
    local c = st.setColour and st.setColour[s.setId] or { 0.8, 0.8, 0.8 }
    chip.swatch:SetColorTexture(c[1], c[2], c[3], 1)
    chip.text:SetText(s.text)
    chip:Show()
    y = y - ROW_H
  end
  for i = #L.sets + 1, #pop.chips do pop.chips[i]:Hide() end
  if L.util[1] then
    y = y - 4
    line({ "Vanity & utility (not counted)" }, "9d9d9d")
    for _, u in ipairs(L.util) do line({ u }, "8a8a8a") end
  end
  y = y - 4
  for _, f in ipairs(L.foot) do line({ f.text }, f.hex) end
  for i = n + 1, #pop.rows do for _, fs in ipairs(pop.rows[i].cells) do fs:Hide() end end
  pop:SetHeight(-y + 10)
  pop:Show()
end



local function pickDoll(st)
  local cf = HPI.Global and HPI.Global("CharacterFrame") or nil
  if st.own and type(cf) == "table" and cf.IsShown and cf:IsShown() then return "character" end
  local inf = HPI.Global and HPI.Global("InspectFrame") or nil
  if not st.own and type(inf) == "table" and inf.IsShown and inf:IsShown() and inf.unit then
    local g = HPI.Plain(HPI.Safe(UnitGUID, inf.unit), "string")
    if g and g == st.guid then return "inspect" end
  end
  if HPI.SheetOpen and st.key then
    local cur = HPI.SheetKey and HPI.SheetKey()
    if cur ~= st.key then
      if HPI.OpenCard then pcall(HPI.OpenCard, st.key) else pcall(HPI.SheetOpen, st.key) end
    end
  end
  return "sheet"
end



function HPI.ShowStatSources(id, tok)
  if inCombat() then return nil, "in combat" end
  tok = tok or "points"
  local ok, st = pcall(resolve, id, tok)
  if not ok or not st then return nil, ok and "no gear stored" or tostring(st) end
  view.id, view.key, view.tok, view.st = id, st.key, tok, st
  local kind = pickDoll(st)
  view.kind = kind
  local okO, eO = pcall(paintOverlay, st, kind)
  local okP, eP = pcall(paintPop, st)
  view.err = (not okO and tostring(eO)) or (not okP and tostring(eP)) or nil
  return st
end

function HPI.HideStatSources()
  hideOverlays()
  if pop then pop:Hide() end
  view.key, view.tok, view.st = nil, nil, nil
end
function HPI.StatSourcesView() return view end




local function itemsForOwner(owner)
  if type(owner) ~= "table" then return nil end
  if type(owner.pin21Items) == "table" then return owner.pin21Items end
  local name = owner.GetName and owner:GetName()
  if type(name) == "string" and name:match("^Inspect.+Slot$") then
    local inf = HPI.Global and HPI.Global("InspectFrame")
    local unit = type(inf) == "table" and inf.unit
    if type(unit) ~= "string" then return nil end
    local items = {}
    for slot in pairs(SLOT_NAME) do
      local link = HPI.Plain(HPI.Safe(GetInventoryItemLink, unit, slot), "string")
      local p = link and HPI.ParseLink(link)
      if p then items[slot] = { id = p.id, ench = p.ench, link = link } end
    end
    return items
  end
  local sh = HPI.SheetFrame and HPI.SheetFrame()
  if type(sh) == "table" and type(sh.slots) == "table" and type(owner.slot) == "number" and sh.slots[owner.slot] == owner then
    local sv = HPI.SheetView and HPI.SheetView()
    if type(sv) == "table" and sv.pin21Own then return nil end
    return type(sv) == "table" and type(sv.pin21Items) == "table" and sv.pin21Items or nil
  end
  return nil
end

local function tipLines(tip)
  local out = {}
  local name = tip.GetName and tip:GetName()
  local n = tip.NumLines and tip:NumLines() or 0
  for i = 1, n do
    local fs = name and (HPI.Global and HPI.Global(name .. "TextLeft" .. i))
    if type(fs) == "table" and fs.GetText then
      out[#out + 1] = { text = fs:GetText(), set = function(t) fs:SetText(t) end,
        color = function(r, g, b) fs:SetTextColor(r, g, b) end }
    end
  end
  return out
end

local function onItemTip(tip, data)
  if setting("srcTipSets") == false then return end
  if type(tip) ~= "table" or not tip.GetOwner then return end
  local owner = tip:GetOwner()
  local items = itemsForOwner(owner)
  if not items then return end
  local id = type(data) == "table" and data.id
  if not num(id) and tip.GetItem then
    local _, link = tip:GetItem()
    local p = link and HPI.ParseLink(link)
    id = p and p.id
  end
  if not num(id) then return end
  pcall(HPI.SetTipFix, tipLines(tip), id, items)
end
HPI.SrcItemTip = onItemTip

do
  local TDP = HPI.Global and HPI.Global("TooltipDataProcessor")
  local E = HPI.Global and HPI.Global("Enum")
  local kind = type(E) == "table" and type(E.TooltipDataType) == "table" and E.TooltipDataType.Item
  if type(TDP) == "table" and type(TDP.AddTooltipPostCall) == "function" and kind ~= nil then
    pcall(TDP.AddTooltipPostCall, kind, HPI.PerfFn("StatSources:itemtip", function(tip, data) pcall(onItemTip, tip, data) end))
  elseif type(GameTooltip) == "table" and GameTooltip.HookScript then
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tip) pcall(onItemTip, tip, nil) end)
  end
end
