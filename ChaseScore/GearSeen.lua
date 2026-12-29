















local ADDON, HPI = ...
local timerGuard = HPI.TimerErrorGuard or function(_, fn) return fn end

HPI.GS_MAX = 150
local function num(v) return type(v) == "number" and v == v end
local function n0(v) return num(v) and v or 0 end


local function itemKey(body)
  local f, i = {}, 0
  for x in (tostring(body) .. ":"):gmatch("([^:]*):") do
    i = i + 1
    if i > 7 then break end
    f[i] = (x == "0") and "" or x
  end
  return table.concat(f, ":")
end
local function bodyOf(it)
  if type(it) ~= "table" then return nil end
  local b = type(it.link) == "string" and it.link:match("item:([%-%d:]+)") or nil
  if not b and num(it.id) then b = tostring(it.id) .. ((num(it.ench) and it.ench > 0) and (":" .. it.ench) or "") end
  return b and (b:gsub(":+$", "")) or nil
end


local function specOfLook(rec, card)
  if type(card) == "table" and type(card.spec) == "string" then return card.spec, card.guessed == true end
  local s, g = HPI.SpecFor and HPI.SpecFor(rec)
  return s, g
end

local function entryOf(db, key, make)
  if type(db) ~= "table" or type(key) ~= "string" then return nil end
  if type(db.gearSeen) ~= "table" then
    if not make then return nil end
    db.gearSeen = {}
  end
  local e = db.gearSeen[key]
  if type(e) ~= "table" or e.v ~= 1 then
    if not make then return nil end
    e = { v = 1, items = {}, looks = {} }
    db.gearSeen[key] = e
  end
  return e
end




local function noteItems(e, items, t, spec, guessed, gearCode)
  for slot, it in pairs(items) do
    if type(it) == "table" then
      local util = HPI.IsUtility and HPI.IsUtility(it) or nil
      local b = bodyOf(it)
      if b then
        local k = itemKey(b)
        local r = e.items[k]
        if not r then r = { s = slot, b = b, f = t, t = t, n = 0, sp = {} }; e.items[k] = r end
        if util then r.u = tostring(util) end
        if t < n0(r.f) then r.f = t end
        if t >= n0(r.t) then r.t, r.b, r.s = t, b, slot end
        r.n = r.n + 1
        if spec then r.sp[spec] = (r.sp[spec] or 0) + 1 end
      end
    end
  end
  if spec and gearCode then
    local L = e.looks[spec]
    if not L or t >= n0(L.t) then e.looks[spec] = { t = t, g = gearCode, q = guessed or nil } end
  end

  local list = {}
  for k, r in pairs(e.items) do list[#list + 1] = { k = k, t = n0(r.t) } end
  if #list > HPI.GS_MAX then
    table.sort(list, function(a, b) return a.t > b.t end)
    for i = HPI.GS_MAX + 1, #list do e.items[list[i].k] = nil end
  end
end


function HPI.GearSeenNote(db, key, rec, card, t)
  if HPI.FeatureOn and not HPI.FeatureOn("gearSeen") then return false end
  local insp = type(rec) == "table" and rec.inspect
  if type(insp) ~= "table" or type(insp.items) ~= "table" then return false end
  t = num(t) and t or (num(insp.t) and insp.t or (HPI.Now and HPI.Now()) or 0)
  local e = entryOf(db, key, true)
  if not e then return false end
  if e.lt == t then return false end
  e.lt = t
  local spec, guessed = specOfLook(rec, card)
  noteItems(e, insp.items, t, spec, guessed, HPI.GearCode and HPI.GearCode(insp))
  return true
end



function HPI.GearSeenPrune(db)
  if type(db) ~= "table" or type(db.gearSeen) ~= "table" then return 0 end
  local own = {}
  local saved = type(db.snaps) == "table" and db.snaps.own
  if type(saved) == "string" then own[saved] = true end
  for k in pairs(HPI.SnapMine and HPI.SnapMine(db) or {}) do own[k] = true end
  if HPI.OwnKeys then
    local ok, keys = pcall(HPI.OwnKeys)
    for _, k in ipairs(ok and type(keys) == "table" and keys or {}) do own[k] = true end
  end
  if HPI.OwnKey then
    local ok, k = pcall(HPI.OwnKey)
    if ok and type(k) == "string" then own[k] = true end
  end
  local players, n = type(db.players) == "table" and db.players or {}, 0
  for key in pairs(db.gearSeen) do
    if not own[key] and type(players[key]) ~= "table" then db.gearSeen[key] = nil; n = n + 1 end
  end
  return n
end
do
  local prune = HPI.Prune
  if type(prune) == "function" then
    function HPI.Prune(...)
      local dropped = prune(...)
      HPI.GearSeenPrune(HPI.db)
      return dropped
    end
  end
end


local function backfill(db, key)
  local e = entryOf(db, key, true)
  if not e or e.filled then return e end
  e.filled = true
  local L = HPI.SnapList and HPI.SnapList(db, key)
  local looks = {}
  if type(L) == "table" then
    for _, m in ipairs(L.marks or {}) do looks[#looks + 1] = m end
    if type(L.cur) == "table" then looks[#looks + 1] = L.cur end
  end
  for _, o in ipairs(type(db.outfits) == "table" and type(db.outfits[key]) == "table" and db.outfits[key] or {}) do
    if type(o) == "table" then looks[#looks + 1] = { gear = o.gear, t = o.last, spec = o.spec } end
  end
  local seen = {}
  for _, m in ipairs(looks) do
    if type(m) == "table" and type(m.gear) == "string" and not seen[m.gear .. tostring(m.t)] then
      seen[m.gear .. tostring(m.t)] = true
      local g = HPI.GearDecode and HPI.GearDecode(m.gear)
      if g then
        local items = {}
        for slot, str in pairs(g) do
          local p = HPI.ParseLink and HPI.ParseLink(str)
          if p then items[slot] = { id = p.id, ench = p.ench, link = str } end
        end
        noteItems(e, items, n0(m.t), type(m.spec) == "string" and m.spec or nil, m.guessed, m.gear)
      end
    end
  end
  return e
end


local KIT_PAIR = { { 11, 12 }, { 13, 14 } }
local SINGLE = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 15, 18 }

local DW = { WARRIOR = { Fury = true, Arms = true }, ROGUE = true, HUNTER = true, SHAMAN = { Enhancement = true } }
local function canDW(class, spec)
  local d = DW[class]
  return d == true or (type(d) == "table" and d[spec] == true)
end
local function isShield(it) return type(it) == "table" and it.loc == "INVTYPE_SHIELD" end
local function is2H(it) return type(it) == "table" and it.loc == "INVTYPE_2HWEAPON" end
local function isWeapon(it) return type(it) == "table" and it.cls == (HPI.Rules and HPI.Rules.CLASS_WEAPON) end
local function oneHand(it) return type(it) == "table" and HPI.Rules and HPI.Rules.ONE_HAND_LOCS[it.loc or ""] == true end
local function mhOk(it) return oneHand(it) and it.loc ~= "INVTYPE_WEAPONOFFHAND" end



local function readAll(e, util)
  local out, partial = {}, false
  for k, r in pairs(e.items) do
    if util or not r.u then
      local ok, it = pcall(HPI.ReadItem, "item:" .. r.b, r.s)
      if not ok or type(it) ~= "table" or not it.loc or not it.cls then partial = true end
      if ok and type(it) == "table" and (util or not (HPI.IsUtility and HPI.IsUtility(it))) then out[k] = { r = r, it = it } end
    end
  end
  return out, partial
end



local function bestSet(class, spec, all, w, reader, ec)
  local val, partial = {}, false
  local function v(x, slot)
    local key = tostring(x) .. ":" .. slot
    if val[key] == nil then
      local ok, st = pcall(HPI.ItemStatsFor, x.it, slot, reader, ec)
      val[key] = (ok and type(st) == "table") and HPI.StatPointsRaw(st, w) or false
      if val[key] == false then partial = true end
    end
    return val[key] or nil
  end
  local bySlot = {}
  for k, x in pairs(all) do
    local s = x.r.s
    if s == 12 then s = 11 elseif s == 14 then s = 13 elseif s == 17 and isWeapon(x.it) then s = 16 end
    bySlot[s] = bySlot[s] or {}
    table.insert(bySlot[s], x)
    if x.r.s == 16 or x.r.s == 17 then
      local o = (s == 16) and 17 or 16
      if isWeapon(x.it) and oneHand(x.it) then bySlot[o] = bySlot[o] or {}; table.insert(bySlot[o], x) end
    end
  end
  local set, from = {}, {}
  for _, slot in ipairs(SINGLE) do
    local best, bv
    for _, x in ipairs(bySlot[slot] or {}) do
      local xv = v(x, slot)
      if xv and (not bv or xv > bv) then best, bv = x, xv end
    end
    if best then set[slot] = best end
  end
  for _, pr in ipairs(KIT_PAIR) do
    local pool = {}
    for _, x in ipairs(bySlot[pr[1]] or {}) do local xv = v(x, pr[1]); if xv then pool[#pool + 1] = { x = x, v = xv } end end
    table.sort(pool, function(a, b) return a.v > b.v end)
    local seenId = {}
    local i = 1
    for _, p in ipairs(pool) do
      local id = p.x.it.id
      if not seenId[id] and i <= 2 then seenId[id] = true; set[pr[i]] = p.x; i = i + 1 end
    end
  end

  local hands = {}
  for _, x in ipairs(bySlot[16] or {}) do hands[#hands + 1] = x end
  local offs = {}
  for _, x in ipairs(bySlot[17] or {}) do offs[#offs + 1] = x end
  local best, bv, how
  local function try(m, o, kind)
    local a = m and v(m, 16)
    local b = o and v(o, 17)
    if (m and not a) or (o and not b) then return end
    local t = HPI.HandsValue(m and m.it, o and o.it, a, b, w)
    if not bv or t > bv then best, bv, how = { m, o }, t, kind end
  end
  local wants = (class == "WARRIOR" and spec == "Protection") and "shield" or
    ((class == "WARRIOR" and spec == "Arms") and "2h" or ((canDW(class, spec) and class == "WARRIOR") and "dw" or nil))
  local function pass(filter)
    for _, m in ipairs(hands) do
      if is2H(m.it) then if filter == nil or filter == "2h" then try(m, nil, "2h") end
      elseif mhOk(m.it) then
        if filter == nil then try(m, nil, "1h") end
        for _, o in ipairs(offs) do
          if o ~= m and o.it.id ~= m.it.id or (o ~= m and o.r ~= m.r) then
            local kind = isShield(o.it) and "shield" or (isWeapon(o.it) and "dw" or "held")
            local allowed = kind ~= "dw" or canDW(class, spec)
            if allowed and (filter == nil or filter == kind) then try(m, o, kind) end
          end
        end
      end
    end
  end
  if wants then pass(wants) end
  if not best then pass(nil) end
  if best then set[16], set[17] = best[1], best[2] end
  return set, how, partial
end

local function pointsOf(class, spec, items, reader, ec, level)
  local w = HPI.WeightsFor and HPI.WeightsFor(class, spec)
  local bis = HPI.BisRawFor(class, spec, level)
  if not w then return nil end
  local sum, partial, hit = 0, false, 0
  for slot, it in pairs(items) do
    local ok, st = pcall(HPI.ItemStatsFor, it, slot, reader, ec)
    if ok and type(st) == "table" then sum = sum + HPI.StatPointsRaw(st, w) else partial = true end
    if ok and type(st) == "table" then hit = hit + n0(st.HIT) end
  end
  sum = sum - HPI.HitOver({ HIT = hit }, w) * n0(w.HIT) + HPI.ScoreExtras(items, class, spec, w, reader, ec).total
  if not bis or partial then return nil, partial end
  return math.floor(sum / bis * 1000 + 0.5), partial
end






local modelCache, modelOrder, itemEpoch = {}, {}, 0
local function modelStamp(e)
  local rows = {}
  for k, r in pairs(e.items or {}) do
    local sp = {}
    for s, n in pairs(r.sp or {}) do sp[#sp + 1] = s .. "=" .. tostring(n) end
    table.sort(sp)
    rows[#rows + 1] = table.concat({ k, tostring(r.s), tostring(r.b), tostring(r.f), tostring(r.t),
      tostring(r.n), tostring(r.u), table.concat(sp, ",") }, "|")
  end
  for sp, L in pairs(e.looks or {}) do
    rows[#rows + 1] = sp .. "|" .. tostring(L.t) .. "|" .. tostring(L.g) .. "|" .. tostring(L.q)
  end
  table.sort(rows)
  return table.concat(rows, "\n")
end
local function memoReader(reader)
  local raw = {}
  return function(link)
    if raw[link] == nil then raw[link] = reader(link) or false end
    return raw[link] or nil
  end
end

function HPI.GearSeenModel(key, opts)
  opts = opts or {}
  local db = HPI.db
  local own = HPI.OwnKey and key == HPI.OwnKey()
  local rec = own and (HPI.OwnRecord and HPI.OwnRecord()) or (db and db.players and db.players[key])
  if type(rec) ~= "table" or not rec.class then return nil end
  local e = entryOf(db, key, false)
  if not e or not e.filled then e = backfill(db, key) end
  if not e then return nil end
  if type(rec.inspect) == "table" then
    local card = own and (HPI.OwnCard and HPI.OwnCard()) or rec.pts
    pcall(HPI.GearSeenNote, db, key, rec, card, rec.inspect.t)
  end
  local reader = opts.reader or HPI.ReadRawStats
  local ec = HPI.EnchantCounted and HPI.EnchantCounted() or false
  local stamp = not opts.reader and table.concat({ modelStamp(e), tostring(rec.class), tostring(rec.level),
    tostring(rec.name), tostring(own), tostring(HPI.WEIGHTS_VERSION), tostring(HPI.ENCHANT_DATA_VERSION),
    tostring(ec) }, "\n") or nil
  local cached = modelCache[key]
  local now = HPI.Clock and HPI.Clock() or 0
  if stamp and cached and cached.db == db and cached.reader == reader and cached.stamp == stamp and
    (not cached.partial or cached.epoch == itemEpoch) and
    now >= cached.at and now - cached.at < 10 then return cached.model end
  local sourceReader = reader
  reader = memoReader(reader)
  local shown, partial = readAll(e, true)
  local all = {}
  for k, x in pairs(shown) do if not (x.r.u or (HPI.IsUtility and HPI.IsUtility(x.it))) then all[k] = x end end
  local out = { all = {}, specs = {}, order = {}, class = rec.class, key = key, level = tonumber(rec.level) or 0,
    own = own or nil, name = rec.name }
  local SW = HPI.SpecWord or function(s) return s end
  for k, x in pairs(shown) do
    local parts = {}
    for sp, n in pairs(x.r.sp or {}) do parts[#parts + 1] = SW(sp) .. (n > 1 and (" " .. n) or "") end
    table.sort(parts)
    local util = x.r.u or (HPI.IsUtility and HPI.IsUtility(x.it)) or nil
    out.all[#out.all + 1] = { slot = x.r.s, it = x.it, f = x.r.f, t = x.r.t, n = x.r.n, specs = table.concat(parts, ", "),
      util = util and tostring(util) or nil }
  end
  table.sort(out.all, function(a, b) if a.slot ~= b.slot then return a.slot < b.slot end return n0(a.t) > n0(b.t) end)
  local row = HPI.Rubric and HPI.Rubric.classes and HPI.Rubric.classes[rec.class]
  for _, sp in ipairs(row and row.tree_order or {}) do
    out.order[#out.order + 1] = sp
    local S = {}
    local w = HPI.WeightsFor and HPI.WeightsFor(rec.class, sp)
    if w then
      S.best, S.hands, S.bestPartial = bestSet(rec.class, sp, all, w, reader, ec)
      partial = partial or S.bestPartial
      local bi = {}
      for slot, x in pairs(S.best) do bi[slot] = x.it end
      S.best = bi
      if not S.bestPartial then S.bestPts = pointsOf(rec.class, sp, bi, reader, ec, rec.level) end
    end
    local L = e.looks[sp]
    if type(L) == "table" and type(L.g) == "string" then
      local g = HPI.GearDecode and HPI.GearDecode(L.g)
      local wi = {}
      for slot, str in pairs(g or {}) do
        local ok, it = pcall(HPI.ReadItem, str, slot)
        if not ok or type(it) ~= "table" or not it.loc or not it.cls then partial = true end
        if ok and type(it) == "table" and not (HPI.IsUtility and HPI.IsUtility(it)) then wi[slot] = it end
      end
      S.wear, S.wearT, S.wearGuessed = wi, L.t, L.q == true
      if w then
        local wearPartial
        S.wearPts, wearPartial = pointsOf(rec.class, sp, wi, reader, ec, rec.level)
        partial = partial or wearPartial
      end

      S.up, S.gains = {}, {}
      if w and S.best then
        local joined = is2H(wi[16]) or is2H(S.best[16])
        local function value(it, slot)
          if not it then return 0 end
          local ok, st = pcall(HPI.ItemStatsFor, it, slot, reader, ec)
          return ok and type(st) == "table" and HPI.StatPointsRaw(st, w) or nil
        end
        local bis = HPI.BisRawFor(rec.class, sp, rec.level)
        for slot, b in pairs(S.best) do
          if not (joined and slot == 17) then
            local cur = wi[slot]
            local changed = not cur or tonumber(cur.id) ~= tonumber(b.id) or n0(cur.ench) ~= n0(b.ench)
            if changed or (joined and slot == 16) then
              local bv, cv = value(b, slot), value(cur, slot)
              if slot == 16 and bv and cv then
                bv, cv = bv + HPI.HandsLoss(S.best[16], S.best[17], w), cv + HPI.HandsLoss(wi[16], wi[17], w)
              end
              if joined and slot == 16 then
                local bo, co = value(S.best[17], 17), value(wi[17], 17)
                bv = bv and bo and bv + bo or nil
                cv = cv and co and cv + co or nil
              end
              if bv and cv then
                local gain = (bv - cv) * (bis and 1000 / bis or 1)
                S.gains[slot] = gain
                if gain > 1e-6 then S.up[#S.up + 1] = { slot = slot, from = cur, to = b, gain = gain } end
              end
            end
          end
        end
        table.sort(S.up, function(a, b) return a.gain > b.gain end)
      end
    end
    out.specs[sp] = S
  end
  if stamp then
    if not modelCache[key] then
      modelOrder[#modelOrder + 1] = key
      if #modelOrder > 8 then modelCache[table.remove(modelOrder, 1)] = nil end
    end
    modelCache[key] = { db = db, stamp = stamp, model = out, at = now, reader = sourceReader,
      partial = partial, epoch = itemEpoch }
  end
  return out
end

HPI.GS_SLOTS = { INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
  INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
  INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPON = { 16, 17 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 },
  INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 },
  INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 } }




function HPI.ScoreSet(set, class, spec, opts)
  opts = opts or {}
  if type(set) ~= "table" then return nil end
  local items, present = {}, {}
  for slot, v in pairs(set) do
    slot = tonumber(slot)
    if slot then
      if type(v) == "string" then
        local ok, it = pcall(HPI.ReadItem, v, slot)
        v = ok and it or nil
      end
      if type(v) == "table" then items[slot], present[slot] = v, true end
    end
  end
  local insp = { items = items, present = present, empty = {} }
  local reader = opts.reader or HPI.ReadRawStats
  local ec = HPI.EnchantCounted and HPI.EnchantCounted() or false
  local tot = HPI.GearTotals(insp, reader, ec)
  local ilvl, ilvlPartial = HPI.AvgItemLevel(insp)
  local w = HPI.WeightsFor and HPI.WeightsFor(class, spec)
  local bis = HPI.BisRawFor(class, spec, opts.level)
  local raw = w and HPI.StatPointsRaw(tot.t, w) + HPI.ScoreExtras(items, class, spec, w, reader, ec).total or nil
  return { points = (raw and bis and bis > 0) and math.floor(raw / bis * 1000 + 0.5) or nil, raw = raw, bis = bis,
    totals = tot.t, extra = tot.extra, partial = tot.partial, ilvl = ilvl, ilvlPartial = ilvlPartial }
end



function HPI.RankFor(points, class, spec, id, level)
  if not (HPI.RankIn and HPI.RecIdx) or type(points) ~= "number" then return nil end
  if not HPI.RankReady() then return nil end
  local guid = id
  if type(id) == "string" and HPI.db and HPI.db.players and type(HPI.db.players[id]) == "table" then
    guid = HPI.RowId and HPI.RowId(HPI.db.players[id], id) or id
  end
  if level == nil then
    local p = type(id) == "string" and HPI.db and HPI.db.players and HPI.db.players[id]
    level = type(p) == "table" and p.level or (HPI.OwnKey and id == HPI.OwnKey() and HPI.OwnRecord and (HPI.OwnRecord() or {}).level) or nil
  end
  return HPI.RankIn(HPI.RecIdx, class, HPI.RankSpec(spec, level), guid, points, id)
end



do
  local plain = HPI.BestGear
  function HPI.BestGear(id, spec)
    local r = plain and plain(id) or nil
    if not spec then return r end
    local key = r and r.key or id
    local ok, m = pcall(HPI.GearSeenModel, key)
    local S = ok and type(m) == "table" and m.specs[spec]
    if not (S and S.best) then return r end
    return { key = key, items = S.best, from = {}, util = r and r.util or {}, class = m.class, spec = spec,
      points = S.bestPts, hands = S.hands, wear = S.wear, wearPoints = S.wearPts }
  end
end


if not (HPI.IsForever and HPI.IsForever()) then return end

local itemEvents = CreateFrame("Frame")
itemEvents:RegisterEvent("GET_ITEM_INFO_RECEIVED")
if HPI.PerfFrame then HPI.PerfFrame(itemEvents, "GearSeen") end
if HPI.FeatureBind then HPI.FeatureBind("gearSeen", itemEvents, { "GET_ITEM_INFO_RECEIVED" }) end
itemEvents:SetScript("OnEvent", function() itemEpoch = itemEpoch + 1 end)

local GOLD, WHITE, GREY, GREEN, RED = "ffd100", "e8e8e8", "9d9d9d", "40c040", "ff6060"
local function hx(h, s) return "|cff" .. h .. tostring(s) .. "|r" end
local ROW_H, HEAD_H = 15, 20

local function itemName(it)
  if type(it) ~= "table" then return "-" end
  local CI = C_Item or {}
  local nm, link, q = HPI.Safe(CI.GetItemInfo or GetItemInfo, it.link or ("item:" .. tostring(it.id)))
  if type(nm) == "string" and nm ~= "" then
    local QC = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }
    return hx(QC[tonumber(q) or 1] or "ffffff", nm)
  end
  return "item " .. tostring(it.id)
end
local function linkOf(it)
  if type(it) ~= "table" then return nil end
  return type(it.link) == "string" and it.link or (it.id and ("item:" .. tostring(it.id))) or nil
end
local function dateText(t)
  if not num(t) or t <= 0 then return "-" end
  local ok, s = pcall(date, "%d %b", t)
  return ok and s or "-"
end


function HPI.GearSeenLines(m, tab)
  local L = {}
  if type(m) ~= "table" then return { { kind = "line", cells = { hx(GREY, "No gear seen on them yet.") } } } end
  local SN = HPI.Rules and HPI.Rules.SLOT_NAMES or {}
  local SW = HPI.SpecWord or function(s) return s end
  if tab == "all" then
    L[#L + 1] = { kind = "head", cells = { "Every item seen on them (" .. #m.all .. ")", "" } }
    L[#L + 1] = { kind = "cols", cells = { hx(GOLD, "Slot"), hx(GOLD, "Item"), hx(GOLD, "First"), hx(GOLD, "Last"),
      hx(GOLD, "Looks"), hx(GOLD, "In spec") } }
    for _, r in ipairs(m.all) do
      L[#L + 1] = { kind = "row", cells = { SN[r.slot] or tostring(r.slot), itemName(r.it), dateText(r.f), dateText(r.t),
        tostring(r.n or 0), r.util and hx(GREY, "vanity") or (r.specs ~= "" and r.specs or hx(GREY, "?")) },
        links = { [2] = linkOf(r.it) } }
    end
    return L
  end
  local S = m.specs[tab]
  if not S then return { { kind = "line", cells = { hx(GREY, "No weights for this spec.") } } } end

  local function rs(v)
    if not v then return "?" end
    local pts = HPI.CapScore(v)
    local t = HPI.Thousands(pts)
    if HPI.RatScoreHexFor then
      local ok, h, pct = pcall(HPI.RatScoreHexFor, v, m.class, tab, m.level, true)
      if ok and type(h) == "string" and pct then return "|cff" .. h:sub(-6) .. t .. "|r" end
    end
    return t
  end
  local wear = S.wear and rs(S.wearPts) or nil
  local best = rs(S.bestPts)
  L[#L + 1] = { kind = "head", cells = { SW(tab) .. ": best of what they own " .. best ..
    (wear and (", wear " .. wear) or ", never seen in this spec"), S.wearT and ("seen " .. dateText(S.wearT) ..
    (S.wearGuessed and " (spec from gear)" or "")) or "" } }
  if wear and (S.wearPts == nil or S.bestPts == nil) then
    L[#L + 1] = { kind = "line", cells = { hx(GREY, "Some item stats are still loading.") } }
  elseif wear then
    local n = S.up and #S.up or 0
    L[#L + 1] = { kind = "line", cells = { n == 0 and hx(GREEN, "Wearing their best for " .. SW(tab) .. ".") or
      hx(RED, n .. (n == 1 and " slot" or " slots") .. " could be better from items they own (" ..
      HPI.Thousands((S.bestPts or 0) - (S.wearPts or 0)) .. " " .. HPI.BRAND .. ").") } }
  end
  if S.hands then
    local W = { shield = "one-hand and shield", dw = "two weapons (dual wield)", ["2h"] = "a two-hander", ["1h"] = "one-hand",
      held = "one-hand and an off-hand item" }
    L[#L + 1] = { kind = "line", cells = { hx(GREY, "Weapons for " .. SW(tab) .. ": " .. (W[S.hands] or S.hands)) } }
  end
  L[#L + 1] = { kind = "cols", cells = { hx(GOLD, "Slot"), hx(GOLD, "What they wear in " .. SW(tab)), hx(GOLD, "Their best"),
    "", "", hx(GOLD, "Gain") } }
  local gain = {}
  for _, u in ipairs(S.up or {}) do gain[u.slot] = u.gain end
  for slot, v in pairs(S.gains or {}) do gain[slot] = v end
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do
    local a, b = S.wear and S.wear[slot], S.best and S.best[slot]
    if a or b then
      local same = a and b and tonumber(a.id) == tonumber(b.id)
      L[#L + 1] = { kind = "row", cells = { SN[slot] or tostring(slot), S.wear and itemName(a) or hx(GREY, "-"),
        same and hx(GREY, "same") or itemName(b), "", "", gain[slot] and hx(gain[slot] < 0 and RED or GREEN, string.format("%+d", math.floor(gain[slot] + 0.5))) or "" },
        links = { [2] = S.wear and linkOf(a) or nil, [3] = not same and linkOf(b) or nil } }
    end
  end

  return L
end




HPI.WOWHEAD_ITEM = "https://www.wowhead.com/forever/item="
local copyBox
local function showCopy(link)
  local id = tonumber(tostring(link):match("item:(%d+)"))
  if not id or not CreateFrame then return end
  if not copyBox then
    copyBox = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    copyBox:SetSize(380, 74)
    copyBox:SetPoint("CENTER")
    copyBox:SetFrameStrata("DIALOG")
    if copyBox.SetBackdrop then
      pcall(copyBox.SetBackdrop, copyBox, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
      pcall(copyBox.SetBackdropColor, copyBox, 0.05, 0.04, 0.03, 0.95)
    end
    copyBox.note = copyBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    copyBox.note:SetPoint("TOPLEFT", copyBox, "TOPLEFT", 10, -8)
    copyBox.note:SetText("Ctrl+C to copy, Escape to close. Forever Codex opens items in the game.")
    copyBox.edit = CreateFrame("EditBox", nil, copyBox, "InputBoxTemplate")
    copyBox.edit:SetSize(350, 22)
    copyBox.edit:SetPoint("TOPLEFT", copyBox, "TOPLEFT", 16, -30)
    copyBox.edit:SetAutoFocus(true)
    copyBox.edit:SetScript("OnEscapePressed", function() copyBox:Hide() end)
    copyBox.edit:SetScript("OnEnterPressed", function() copyBox:Hide() end)
  end
  copyBox.edit:SetText(HPI.WOWHEAD_ITEM .. id)
  copyBox:Show()
  copyBox.edit:SetFocus()
  copyBox.edit:HighlightText()
end

function HPI.GearSeenClick(link)
  if type(link) ~= "string" then return end
  if IsShiftKeyDown and IsShiftKeyDown() then
    local full = link:find("|H") and link or select(2, HPI.Safe((C_Item or {}).GetItemInfo or GetItemInfo, link))
    if full and ChatEdit_InsertLink then ChatEdit_InsertLink(full) end
  elseif IsControlKeyDown and IsControlKeyDown() then
    if type(HPI.OpenItemLink) == "function" then
      local ok = pcall(HPI.OpenItemLink, link)
      if ok then return end
    end
    showCopy(link)
  elseif IsAltKeyDown and IsAltKeyDown() then
    if DressUpItemLink then pcall(DressUpItemLink, link) end
  end
end

local function hitEnter(self)
  local link = self.gsLink
  if type(link) ~= "string" or not GameTooltip then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  pcall(GameTooltip.SetHyperlink, GameTooltip, link)
  local r = self.gsRow
  GameTooltip:AddLine("Shift: link  Ctrl: open  Alt: try on", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end


local build, gearPaint, gearLayout
local COLX = { 10, 76, 276, 470, 520, 580 }
local COLW = { 64, 196, 190, 46, 56, 80 }
local function place(b, p, x, y, w, h)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", p, "TOPLEFT", x, -y); b:SetSize(w, h)
end
local function tipHide() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end
local function chip(p, text, w, h, fn)
  local b = HPI.UIChip and HPI.UIChip(p, text, w, h, fn) or CreateFrame("Button", nil, p)
  b:SetSize(w, h)
  if not rawget(b, "label") then
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
  end
  b.label:SetText(text); b:SetScript("OnClick", fn)
  return b
end
local function metaText(r)
  return "First " .. dateText(r.f) .. "  Last " .. dateText(r.t) .. "  Looks " .. tostring(r.n or 0) ..
    (r.util and ("  vanity: " .. r.util) or ("  " .. tostring(r.specs or "")))
end
local function iconEnter(self)
  if not GameTooltip then return end
  local link, meta, extra, row = rawget(self, "gsLink"), rawget(self, "gsMeta"), rawget(self, "gsExtra"), rawget(self, "gsRow")
  if type(link) ~= "string" then
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(rawget(self, "gsEmpty") or "Empty slot", 0.6, 0.6, 0.6)
  else
    hitEnter(self)
    if type(meta) == "table" then GameTooltip:AddLine(metaText(meta), 0.7, 0.7, 0.7, true) end
    if type(extra) == "string" then GameTooltip:AddLine(extra, 0.25, 0.75, 0.25, true) end

  end
  GameTooltip:Show()
end
local function icon(p)
  local b = CreateFrame("Button", nil, p)
  b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetAllPoints(b)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
  b:SetScript("OnEnter", iconEnter); b:SetScript("OnLeave", tipHide)
  b:SetScript("OnClick", function(self)
    HPI.GearSeenClick(self.gsLink)
  end)
  b:RegisterForClicks("LeftButtonUp"); b:Hide()
  return b
end
local function setIcon(b, it, meta, row, extra, p, empty)
  b.gsLink, b.gsMeta, b.gsRow, b.gsExtra, b.gsSpec = linkOf(it) or false, meta, row, extra, p.gs.tab
  b.gsEmpty = empty
  local CI = C_Item or {}
  local id = type(it) == "table" and tonumber(it.id)
  local tex = id and HPI.Safe(CI.GetItemIconByID or GetItemIcon, id)
  if not tex and it then tex = select(10, HPI.Safe(CI.GetItemInfo or GetItemInfo, b.gsLink)) end
  b.icon:SetTexture(tex or empty or "Interface\\Icons\\INV_Misc_QuestionMark")
  local q = it and select(3, HPI.Safe(CI.GetItemInfo or GetItemInfo, b.gsLink))
  local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[tonumber(q) or -1]
  b.edge:SetColorTexture(qc and qc.r or 0.4, qc and qc.g or 0.4, qc and qc.b or 0.4, 1)
  b:Show()
end
local function rowAt(p, i)
  local r = { cells = {}, hits = {} }
  for j = 1, 6 do
    local fs = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT"); pcall(fs.SetWordWrap, fs, false); fs:SetHeight(ROW_H)
    r.cells[j] = fs
  end
  for _, j in ipairs({ 2, 3 }) do
    local h = CreateFrame("Button", nil, p)
    h:SetScript("OnEnter", function(self)
      if p.gs.view == "gear" then iconEnter(self) else hitEnter(self) end
    end)
    h:SetScript("OnLeave", tipHide)
    h:SetScript("OnClick", function(self) HPI.GearSeenClick(self.gsLink) end)
    h:RegisterForClicks("LeftButtonUp"); r.hits[j] = h
  end
  r.icon = r.hits[2]:CreateTexture(nil, "ARTWORK"); r.icon:SetAllPoints(r.hits[2])
  p.rows[i] = r
  return r
end
local function hideRow(r)
  for _, c in ipairs(r.cells) do c:Hide(); c:SetWordWrap(false) end
  for _, h in pairs(r.hits) do h:Hide(); h.gsLink, h.gsMeta, h.gsRow, h.gsExtra = nil, nil, nil, nil end
  r.icon:Hide(); r.entry = nil
end
local function listRow(p, r, e, y)
  r.entry = e
  if e.kind == "head" or e.kind == "line" then
    place(r.cells[1], p, 10, y, p.W - 200, e.kind == "head" and HEAD_H or ROW_H)
    r.cells[1]:SetText(e.kind == "head" and hx(GOLD, e.cells[1] or "") or (e.cells[1] or ""))
    place(r.cells[2], p, p.W - 190, y, 180, ROW_H); r.cells[2]:SetText(hx(GREY, e.cells[2] or ""))
    r.cells[1]:Show(); r.cells[2]:Show()
  else
    for j = 1, 6 do
      place(r.cells[j], p, COLX[j], y, COLW[j], ROW_H)
      r.cells[j]:SetText(e.cells[j] or ""); r.cells[j]:Show()
    end
    for j, link in pairs(e.links or {}) do
      local h = r.hits[j]
      if h then
        place(h, p, COLX[j], y, COLW[j], ROW_H)
        h.gsLink, h.gsRow, h.gsSpec = link, e.row, p.gs.tab; h:Show()
      end
    end

  end
end
function HPI.GearSeenLayout(p)
  if not (p and rawget(p, "gs")) then return end
  for _, r in ipairs(p.rows) do hideRow(r) end
  if p.gs.view == "gear" then gearLayout(p); return end
  local y, total, used = 32 - (p.gs.scroll or 0), 0, 0
  for _, e in ipairs(p.lines or {}) do
    local h = e.kind == "head" and HEAD_H or ROW_H
    if y >= 28 and y + h <= p.H - 4 then
      used = used + 1; if p.rows[used] then listRow(p, p.rows[used], e, y) end
    end
    y, total = y + h, total + h
  end
  p.gs.maxScroll = math.max(0, total + 36 - p.H)
end
local function plain(s) return tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
local function textHeight(text, w)

  return math.max(1, math.ceil(#plain(text) / math.max(1, math.floor(w / 6)))) * 13 + 4
end
local function centerText(e)
  local parts = {}
  for _, s in ipairs(e.cells or {}) do if s ~= "" then parts[#parts + 1] = s end end
  return table.concat(parts, "  ")
end
gearLayout = function(p)
  local x, w, floorY = 140, p.W - 280, p.H - 64
  local total = 0
  for _, e in ipairs(p.gs.gearLines or {}) do
    e.height = e.kind == "item" and 48 or textHeight(centerText(e), w)
    total = total + e.height
  end
  p.gs.maxScroll = math.max(0, total - (floorY - 32))
  p.gs.scroll = math.min(p.gs.scroll or 0, p.gs.maxScroll)
  local y, used = 32 - p.gs.scroll, 0
  for _, e in ipairs(p.gs.gearLines or {}) do
    local h = e.height
    if y >= 28 and y + h <= floorY then
      used = used + 1
      local r = p.rows[used]
      if r then
        r.entry = e
        if e.kind == "item" then
          local hit = r.hits[2]
          place(hit, p, x, y, 18, 18)
          hit.gsLink, hit.gsMeta, hit.gsRow, hit.gsSpec = e.links[2], e.meta, e.row, p.gs.tab
          local CI = C_Item or {}
          local tex = HPI.Safe(CI.GetItemIconByID or GetItemIcon, tonumber(tostring(hit.gsLink):match("item:(%d+)")))
          r.icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark"); r.icon:Show(); hit:Show()
          place(r.cells[1], p, x + 22, y, w - 22, 15)
          r.cells[1]:SetText(e.cells[2]); r.cells[1]:Show()
          local detail = metaText(e.meta)
          place(r.cells[2], p, x + 22, y + 16, w - 22, 30)
          r.cells[2]:SetWordWrap(true); r.cells[2]:SetText(detail); r.cells[2]:Show()

        else
          place(r.cells[1], p, x, y, w, h)
          r.cells[1]:SetWordWrap(true)
          r.cells[1]:SetText(e.kind == "head" and hx(GOLD, centerText(e)) or centerText(e)); r.cells[1]:Show()
        end
      end
    end
    y = y + h
  end
end
local function metaFor(m, it)
  if not it then return nil end
  for _, r in ipairs(m and m.all or {}) do if linkOf(r.it) == linkOf(it) then return r end end
end
gearPaint = function(p)
  local m, tab = p.gs.m, p.gs.tab
  local S = m and m.specs[tab]
  local bySlot, gain = {}, {}
  for _, r in ipairs(m and m.all or {}) do
    bySlot[r.slot] = bySlot[r.slot] or {}; table.insert(bySlot[r.slot], r)
  end
  for _, rows in pairs(bySlot) do table.sort(rows, function(a, b) return n0(a.t) > n0(b.t) end) end
  for _, u in ipairs(S and S.up or {}) do gain[u.slot] = u.gain end
  for slot, v in pairs(S and S.gains or {}) do gain[slot] = v end
  for slot, b in pairs(p.gearSlots) do
    local info = (HPI.SHEET or {}).SLOTS or {}
    local name = info[slot] and info[slot][3] or tostring(slot)
    local empty = "Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. (info[slot] and info[slot][2] or "Head")
    local rows = bySlot[slot] or {}
    local it = tab == "all" and rows[1] and rows[1].it or (S and S.wear and S.wear[slot])
    setIcon(b.main, it, metaFor(m, it), nil, tab ~= "all" and "Worn in this spec" or nil, p, empty)
    b.main.gsEmpty = name .. ": empty"
    b.best:Hide(); b.more:Hide()
    for _, small in ipairs(b.extras) do small:Hide() end
    b.label:SetText(hx(GREY, name))
    if tab == "all" then
      for i, small in ipairs(b.extras) do
        local r = rows[i + 1]
        if r then setIcon(small, r.it, r, nil, nil, p) end
      end
      if #rows > 3 then b.more.label:SetText("+" .. (#rows - 3)); b.more:Show() end
    elseif S then
      local best = S.best and S.best[slot]
      if best and (not it or tonumber(it.id) ~= tonumber(best.id) or n0(it.ench) ~= n0(best.ench)) then
        local g = gain[slot]
        local text = g and string.format("%+d", math.floor(g + 0.5)) or nil
        local extra = "Best owned" .. (text and (": " .. text .. " " .. HPI.BRAND) or "")
        setIcon(b.best, best, metaFor(m, best), nil, extra, p)
        b.label:SetText(hx(g and g < 0 and RED or GREEN, text or "best"))
      end

    end
    b.label:Show()
  end
  local lines = {}
  for _, e in ipairs(p.lines) do
    if e.kind == "head" or e.kind == "line" then lines[#lines + 1] = e
    elseif e.kind == "cols" and tab ~= "all" then
      lines[#lines + 1] = { kind = "line", cells = { e.cells[2], e.cells[3] == hx(GOLD, "Their best") and e.cells[3] or "" } }
    end
  end
  if tab == "all" then
    lines[#lines + 1] = { kind = "line", cells = { "Newest seen: large icon. Other items: small icons. +count: browse every item in that slot." } }
    if p.gs.detail then
      local sn = HPI.Rules and HPI.Rules.SLOT_NAMES or {}
      lines[#lines + 1] = { kind = "head", cells = { "All seen: " .. (sn[p.gs.detail] or tostring(p.gs.detail)) .. " (click +count again to close)" } }
      for _, r in ipairs(bySlot[p.gs.detail] or {}) do
        lines[#lines + 1] = { kind = "item", meta = r, cells = { "", itemName(r.it) }, links = { [2] = linkOf(r.it) } }
      end
    end
  else
    table.insert(lines, 1, { kind = "line", cells = { "Large: worn. Green ^: best owned +gain. Shift: link. Ctrl: open. Alt: try on." } })
  end
  p.gs.gearLines = lines
end
build = function(p)
  if type(rawget(p, "gs")) == "table" then return end
  local SH = HPI.SHEET or {}
  p.W, p.H = (SH.W and SH.LEFT_X) and (SH.W - 2 * SH.LEFT_X) or 666, SH.STATS_H or 344
  p.gs, p.rows, p.chips, p.gearSlots, p.viewChips = { scroll = 0 }, {}, {}, {}, {}
  for i = 1, math.ceil(p.H / ROW_H) + 1 do rowAt(p, i) end
  for i = 1, 4 do
    p.chips[i] = chip(p, "", 70, 18, function(self)
      if HPI.CanCompute and not HPI.CanCompute() then return end
      p.gs.tab, p.gs.scroll, p.gs.detail = self.tabKey, 0, nil
      HPI.GearSeenPaint(p, p.gs.st)
    end)
  end
  for _, view in ipairs({ "gear", "list" }) do
    local v = view
    p.viewChips[v] = chip(p, v == "gear" and "Gear" or "List", 42, 18, function()
      if HPI.CanCompute and not HPI.CanCompute() then return end
      HPI.db.settings = HPI.db.settings or {}; HPI.db.settings.collectionView = v
      p.gs.scroll = 0; HPI.GearSeenPaint(p, p.gs.st)
    end)
  end
  local function slot(slot, x, y, right)
    local b = { main = icon(p), best = icon(p), extras = { icon(p), icon(p) } }
    p.gearSlots[slot] = b
    place(b.main, p, x, y, 37, 37)
    b.label = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local sx = right and (x - 90) or (x + 41)
    place(b.label, p, sx, y, 80, 14); b.label:SetJustifyH("LEFT"); b.label:SetWordWrap(false)
    local a, c, d = right and x - 22 or x + 41, right and x - 45 or x + 64, right and x - 71 or x + 87
    place(b.best, p, a, y + 16, 18, 18)
    place(b.extras[1], p, a, y + 16, 18, 18); place(b.extras[2], p, c, y + 16, 18, 18)
    b.more = chip(p, "+", 24, 18, function()
      if HPI.CanCompute and not HPI.CanCompute() then return end
      p.gs.detail = p.gs.detail ~= slot and slot or nil; p.gs.scroll = 0
      HPI.GearSeenPaint(p, p.gs.st)
    end)
    place(b.more, p, d, y + 16, 24, 18)
  end

  local step = math.min(SH.STEP or 41, (p.H - 18 - 30 - 37) / 7)
  for i, s in ipairs(SH.LEFT or { 1, 2, 3, 15, 5, 4, 19, 9 }) do slot(s, 10, 30 + (i - 1) * step) end
  for i, s in ipairs(SH.RIGHT or { 10, 6, 7, 8, 11, 12, 13, 14 }) do slot(s, p.W - 47, 30 + (i - 1) * step, true) end
  for i, s in ipairs(SH.BOTTOM or { 16, 17, 18 }) do slot(s, math.floor((p.W - 3 * 126) / 2) + (i - 1) * 126, p.H - 56) end
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(self, d)
    if type(d) ~= "number" then return end
    local s = math.max(0, math.min(self.gs.maxScroll or 0, (self.gs.scroll or 0) - d * 3 * ROW_H))
    if s ~= self.gs.scroll then self.gs.scroll = s; HPI.GearSeenLayout(self) end
  end)
end



function HPI.GearSeenTabs(m)
  local tabs = { "all" }
  for _, sp in ipairs(type(m) == "table" and type(m.order) == "table" and m.order or {}) do tabs[#tabs + 1] = sp end
  return tabs
end
function HPI.GearSeenPaint(p, st)
  if type(p) ~= "table" or type(st) ~= "table" then return false end

  if HPI.CanCompute and not HPI.CanCompute() then return type(rawget(p, "gs")) == "table" and p.gs.painted == true end
  build(p)
  local setting = HPI.db and HPI.db.settings and HPI.db.settings.collectionView
  local view = setting == "list" and "list" or "gear"
  if p.gs.view ~= view then p.gs.scroll = 0 end
  p.gs.view, p.gs.st = view, st
  local ok, m = pcall(HPI.GearSeenModel, st.key)
  if not ok then m = nil end
  local tabs = HPI.GearSeenTabs(m)
  if p.gs.key ~= st.key then p.gs.scroll, p.gs.tab, p.gs.detail = 0, nil, nil end
  p.gs.key = st.key
  if not p.gs.tab then p.gs.tab = "all" end
  local x, width = 10, math.min(70, math.floor((p.W - 210) / #tabs) - 4)
  for i, c in ipairs(p.chips) do
    local t = tabs[i]
    if t then
      c.tabKey = t
      c.label:SetText(t == "all" and "Everything" or ((HPI.SpecWord and HPI.SpecWord(t)) or t))
      place(c, p, x, 6, width, 18); c:Show()
      if HPI.UIPicked then HPI.UIPicked(c, t == p.gs.tab) end
      x = x + width + 4
    else c:Hide() end
  end
  for i, v in ipairs({ "gear", "list" }) do
    local c = p.viewChips[v]
    place(c, p, p.W - 188 + (i - 1) * 46, 6, 42, 18); c:Show()
    if HPI.UIPicked then HPI.UIPicked(c, view == v) end
  end
  p.gs.m = m
  p.lines = HPI.GearSeenLines(m, p.gs.tab)
  if view == "gear" then gearPaint(p)
  else
    for _, b in pairs(p.gearSlots) do
      b.main:Hide(); b.best:Hide(); b.more:Hide(); b.label:Hide()
      for _, small in ipairs(b.extras) do small:Hide() end
    end
  end
  HPI.GearSeenLayout(p)
  p.gs.painted = true
  return true
end
