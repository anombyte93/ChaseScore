



local ADDON, HPI = ...

HPI.CARD_V = 5


HPI.CARD_V = 6


HPI.EXPERTISE_RATING_PER_PCT = 10





HPI.CARD_V = 8



HPI.BEST_PICK_V = 2
HPI.WEAPON_SKILL_STEPS = { WARRIOR = {
  Fury = { mh = { 5.59, 2.76, 1.47 }, oh = { 3.91, 1.90, 0.19 } },
  Arms = { mh = { 5.34, 2.97, 0.54 } },
  Protection = { mh = { 1.10, 0.68, 0.68 } },
} }
HPI.WEAPON_SKILL_SOURCE = "wowsims Forever Pre-BiS, boss, per-step (points 1-5, 6-10, 11-15; none past +15)"

local SKILL_KIND = { [0] = "axes", [1] = "two-handed axes", [4] = "maces", [5] = "two-handed maces", [6] = "polearms",
  [7] = "swords", [8] = "two-handed swords", [13] = "fist weapons", [15] = "daggers" }





local PARTIAL_RETRY = 10



local SHORT = { Protection = "Prot", ["Shadow Magic"] = "Shadow", ["Feral Combat"] = "Feral",
  ["Elemental Combat"] = "Elemental" }


function HPI.SpecFor(rec)
  if type(rec) ~= "table" then return nil, true end
  local v = rec.verdict
  if type(v) == "table" and type(v.spec) == "string" and v.spec ~= "" then
    if rec.bear and v.spec == "Feral Combat" and rec.class == "DRUID" then return "Bear", v.specGuessed == true end
    return v.spec, v.specGuessed == true
  end
  local row = HPI.Rubric and HPI.Rubric.classes and rec.class and HPI.Rubric.classes[rec.class]
  local first = row and row.tree_order and row.tree_order[1]
  return first, true
end


function HPI.SpecLabel(class, spec)
  local cn = (HPI.Rules and HPI.Rules.CLASS_NAMES and HPI.Rules.CLASS_NAMES[class]) or tostring(class or "")
  if not spec then return cn end
  return (SHORT[spec] or spec) .. " " .. cn
end


function HPI.WeightsFor(class, spec)

  if HPI.WeightsMineFor then
    local mw, mwords = HPI.WeightsMineFor(class, spec)
    if mw then return mw, mwords end
  end
  local c = HPI.WEIGHTS and class and HPI.WEIGHTS[class]
  local row = c and spec and c[spec]
  if type(row) ~= "table" or type(row.w) ~= "table" then return nil, nil end
  return row.w, HPI.WEIGHT_SOURCE_WORDS and HPI.WEIGHT_SOURCE_WORDS[row.src]
end

local function round(x) return math.floor(x + 0.5) end

local NOTHING = {}


function HPI.HitOver(t, w)
  local cap = w and HPI.HIT_CAP and HPI.HIT_CAP[w]
  local h = cap and type(t) == "table" and t.HIT
  return type(h) == "number" and h > cap and (h - cap) * (1 - (HPI.HIT_PAST and HPI.HIT_PAST[w] or 0)) or 0
end

function HPI.SimToken(tok) return type(tok) == "string" and tok:byte(1) == 35 end


function HPI.HandsLoss(m, o, w)
  local L = w and HPI.HANDS_LOSS and HPI.HANDS_LOSS[w]
  if not L then return 0 end
  local K = HPI.SIM_ONEHAND or NOTHING
  local a = type(m) == "table" and K[tonumber(m.id) or -1]
  if a == 0 then return L.mh end
  if a == 1 and type(o) == "table" and K[tonumber(o.id) or -1] == 0 then return L.oh end
  return 0
end

function HPI.HandsValue(m, o, a, b, w) return (a or 0) + (b or 0) + HPI.HandsLoss(m, o, w) end

function HPI.StatPointsRaw(t, w)

  local sum = 0
  w = w or NOTHING
  for k, v in pairs(t or NOTHING) do
    local wt = w[k]
    if wt and type(v) == "number" and v == v then sum = sum + v * wt end
  end
  if HPI.HIT_CAP and HPI.HIT_CAP[w] then sum = sum - HPI.HitOver(t, w) * (w.HIT or 0) end
  return sum
end

function HPI.StatPointsOf(t, w) return round(HPI.StatPointsRaw(t, w)) end














HPI.BIS_ARMOR = {
  [940] = 74, [2317] = 78, [2564] = 91, [3075] = 70, [8300] = 135, [8313] = 1890, [9484] = 63, [9640] = 318, [9652] = 122, [10019] = 41,
  [10039] = 45, [10042] = 59, [10136] = 34, [10141] = 71, [10144] = 44, [10145] = 86, [10147] = 67, [10151] = 163, [10152] = 140, [10154] = 184,
  [10158] = 1946, [10246] = 83, [10247] = 56, [10249] = 39, [10250] = 66, [10251] = 51, [10253] = 61, [10259] = 89, [10261] = 130, [10263] = 120,
  [10264] = 165, [10270] = 231, [10784] = 311, [10835] = 1930, [11623] = 37, [11626] = 38, [11632] = 410, [11685] = 118, [11686] = 89, [11703] = 324,
  [11726] = 369, [11731] = 233, [11735] = 132, [11746] = 477, [11782] = 61, [11787] = 417, [11822] = 58, [11823] = 147, [11874] = 109, [11915] = 1691,
  [11925] = 132, [11927] = 522, [11930] = 43, [11962] = 34, [12083] = 42, [12462] = 86, [12546] = 34, [12553] = 115, [12554] = 52, [12555] = 397,
  [12557] = 463, [12587] = 143, [12602] = 2153, [12603] = 172, [12604] = 69, [12618] = 657, [12619] = 575, [12620] = 526, [12626] = 37, [12633] = 509,
  [12634] = 199, [12637] = 392, [12639] = 441, [12640] = 565, [12895] = 706, [12903] = 349, [12927] = 129, [12935] = 575, [12936] = 287, [12945] = 349,
  [12963] = 154, [12965] = 78, [12967] = 45, [12968] = 45, [13007] = 41, [13072] = 392, [13083] = 2121, [13116] = 129, [13120] = 69, [13142] = 369,
  [13168] = 627, [13170] = 75, [13184] = 107, [13185] = 65, [13205] = 2089, [13208] = 75, [13210] = 116, [13211] = 155, [13216] = 64, [13244] = 221,
  [13252] = 95, [13253] = 53, [13258] = 107, [13259] = 438, [13282] = 58, [13314] = 96, [13340] = 45, [13346] = 89, [13358] = 132, [13359] = 301,
  [13369] = 61, [13375] = 2057, [13376] = 42, [13384] = 341, [13386] = 43, [13389] = 76, [13390] = 70, [13395] = 105, [13397] = 43, [13400] = 270,
  [13403] = 47, [13404] = 132, [13409] = 35, [13502] = 369, [13870] = 43, [13871] = 63, [13944] = 174, [13951] = 283, [13954] = 118, [13957] = 107,
  [13958] = 37, [13959] = 353, [13961] = 127, [13963] = 221, [13967] = 247, [13969] = 157, [13986] = 73, [14002] = 2153, [14045] = 63, [14106] = 79,
  [14107] = 62, [14111] = 61, [14112] = 60, [14136] = 81, [14138] = 85, [14139] = 65, [14140] = 71, [14144] = 66, [14146] = 60, [14152] = 96,
  [14153] = 96, [14154] = 96, [14340] = 88, [14503] = 131, [14522] = 320, [14525] = 404, [14528] = 2121, [14536] = 360, [14538] = 66, [14545] = 152,
  [14552] = 472, [14553] = 105, [14554] = 617, [14612] = 315, [14614] = 202, [14615] = 225, [14616] = 247, [14620] = 358, [14621] = 438, [14622] = 398,
  [14623] = 557, [14624] = 637, [14636] = 97, [14637] = 172, [14638] = 150, [14640] = 107, [15051] = 266, [15062] = 148, [15063] = 103, [15065] = 142,
  [15066] = 165, [15067] = 117, [15092] = 63, [15413] = 657, [15421] = 45, [15435] = 110, [15786] = 152, [15802] = 55, [15999] = 57, [16675] = 240,
  [16678] = 315, [16682] = 58, [16684] = 52, [16688] = 89, [16689] = 64, [16690] = 89, [16692] = 52, [16693] = 71, [16694] = 76, [16695] = 64,
  [16696] = 46, [16697] = 35, [16699] = 76, [16706] = 176, [16708] = 127, [16710] = 71, [16711] = 115, [16714] = 71, [16717] = 105, [16718] = 127,
  [16720] = 141, [16721] = 176, [16723] = 341, [16727] = 526, [16728] = 557, [16729] = 470, [16730] = 657, [16731] = 526, [16733] = 470, [16734] = 424,
  [16735] = 261, [16736] = 341, [16998] = 2121, [17007] = 209, [17714] = 141, [17718] = 1835, [17721] = 66, [17740] = 122, [17755] = 40, [17775] = 61,
  [18102] = 61, [18306] = 47, [18307] = 52, [18309] = 105, [18312] = 617, [18322] = 114, [18327] = 47, [18337] = 33, [18346] = 68, [18349] = 204,
  [18350] = 39, [18367] = 221, [18368] = 106, [18373] = 174, [18375] = 76, [18384] = 485, [18385] = 88, [18386] = 76, [18389] = 44, [18391] = 98,
  [18393] = 202, [18405] = 54, [18407] = 55, [18408] = 55, [18409] = 55, [18421] = 301, [18450] = 77, [18458] = 141, [18459] = 249, [18475] = 44,
  [18485] = 2089, [18486] = 87, [18493] = 470, [18495] = 45, [18496] = 43, [18497] = 37, [18503] = 647, [18504] = 98, [18506] = 120, [18507] = 60,
  [18508] = 160, [18509] = 48, [18510] = 48, [18511] = 48, [18521] = 452, [18524] = 324, [18525] = 77, [18527] = 231, [18530] = 365, [18533] = 287,
  [18681] = 65, [18686] = 274, [18689] = 44, [18690] = 566, [18692] = 424, [18720] = 67, [18721] = 202, [18722] = 404, [18727] = 68, [18735] = 60,
  [18736] = 152, [18741] = 279, [18742] = 266, [18743] = 42, [18754] = 283, [18756] = 2121, [19044] = 93, [19047] = 46, [19049] = 107, [19050] = 65,
  [19058] = 129, [19059] = 65, [19121] = 37, [19984] = 122, [20134] = 324, [20480] = 228, [20481] = 160, [20521] = 445, [21318] = 47, [21319] = 94,
  [21994] = 380, [21995] = 470, [21996] = 296, [21997] = 684, [21998] = 393, [21999] = 556, [22001] = 507, [22002] = 102, [22003] = 127, [22004] = 79,
  [22005] = 150, [22006] = 108, [22008] = 136, [22009] = 185, [22010] = 214, [22011] = 167, [22013] = 314, [22060] = 387, [22061] = 266, [22062] = 52,
  [22064] = 64, [22065] = 75, [22069] = 93, [22078] = 52, [22079] = 40, [22080] = 75, [22081] = 54, [22083] = 93, [22084] = 64, [22086] = 380,
  [22087] = 470, [22088] = 296, [22089] = 684, [22090] = 393, [22091] = 556, [22093] = 507, [22096] = 266, [22097] = 314, [22098] = 214, [22099] = 223,
  [22101] = 286, [22102] = 387, [22112] = 136, [22204] = 74, [22205] = 261, [22223] = 469, [22232] = 202, [22234] = 57, [22241] = 122, [22242] = 187,
  [22245] = 55, [22247] = 61, [22256] = 51, [22267] = 73, [22269] = 45, [22270] = 397, [22274] = 151, [22275] = 112, [22385] = 598, [22405] = 65,
  [22409] = 176, [22410] = 231, [22411] = 534, [22412] = 67, [23084] = 56, [226831] = 127, [250552] = 361, [250553] = 361, [250562] = 376, [250563] = 376,
  [250572] = 324, [250573] = 324, [250582] = 231, [250583] = 231, [250595] = 647, [250596] = 575, [250597] = 534, [250598] = 608, [250599] = 565, [250600] = 608,
  [250601] = 695, [252468] = 104, [252469] = 104, [252474] = 89, [252476] = 89, [252483] = 187, [252484] = 187, [252486] = 164, [252540] = 64, [252561] = 152,
  [252568] = 213, [252572] = 131, [252578] = 214, [252590] = 184, [252603] = 344, [252605] = 319, [252606] = 344, [254051] = 51, [254061] = 31, [254063] = 31,
  [254065] = 31, [254067] = 31, [254069] = 31, [254083] = 42, [254085] = 42, [254087] = 42, [254089] = 42, [254095] = 49, [254109] = 54, [254111] = 54,
  [254113] = 54, [254115] = 54, [254123] = 32, [260184] = 324, [260185] = 225, [260196] = 81, [260211] = 100, [260212] = 65, [272186] = 56, [272394] = 52,
  [272395] = 104, [272396] = 104, [272397] = 217, [272399] = 217, [272401] = 104, [272403] = 385, [272404] = 385, [272405] = 385, [272410] = 217, [272413] = 46,
  [274757] = 167, [275390] = 33, [275606] = 57, [275618] = 236, [275668] = 38, [275737] = 270, [275741] = 202, [276204] = 1580, [276334] = 1748, [277205] = 26,
  [279253] = 160, [279256] = 182, [279257] = 260, [279262] = 2468, [279263] = 507, [279264] = 461, [279265] = 646, [279266] = 100, [279269] = 50, [281637] = 1994,
}


local BIS_LEVEL = 60
local ONE = { head = 1, neck = 2, shoulder = 3, chest = 5, waist = 6, legs = 7, feet = 8, wrist = 9, hands = 10, back = 15 }
local PAIR = { finger = { 11, 12 }, trinket = { 13, 14 } }


local function bisItem(ref, id)
  local B = HPI.BiS
  local row = B and B.items and B.items[id]
  local st = ref and ref.sx and ref.sx[id] or (row and row.st)
  if type(st) ~= "table" then return nil end
  local t = {}
  for tok, v in pairs(st) do
    if type(v) == "number" and tok ~= "WEAPON_DMG" then
      t[tok] = (HPI.TOTAL_PCT and HPI.TOTAL_PCT[tok]) and v / HPI.TOTAL_PCT[tok] or v
    end
  end
  local armor = HPI.BIS_ARMOR[id]
  if armor then t.ARMOR = (t.ARMOR or 0) + armor end
  if row and type(row.dps) == "number" then t.DPS = row.dps end

  local ex = HPI.EQUIP_EXPERTISE and HPI.EQUIP_EXPERTISE[id]
  if type(ex) == "number" and not t.EXPERTISE then t.EXPERTISE = ex * HPI.EXPERTISE_RATING_PER_PCT end


  local sim = HPI.SIM_ITEM and HPI.SIM_ITEM[id]
  if sim then t[sim] = 1
  else for tok, v in pairs(HPI.KIT_USE and HPI.KIT_USE[id] or {}) do t[tok] = (t[tok] or 0) + v end end

  if t.SPELL_POWER and not t.HEALING then t.HEALING = t.SPELL_POWER end
  return t
end


local DPS_TOKEN = { [16] = "MH_DPS", [17] = "OH_DPS", [18] = "RANGED_DPS" }
local function value(t, w, slot)
  local v = 0
  for tok, n in pairs(t or {}) do
    if tok == "DPS" then
      local k = DPS_TOKEN[slot]
      if k and w[k] then v = v + n * w[k] end
    elseif w[tok] then v = v + n * w[tok] end
  end
  return v
end

local function listOf(class, spec)
  local B = HPI.BiS
  local sp = B and B.specs and B.specs[class] and B.specs[class][spec]
  local byLevel = sp and B.lists and B.lists[sp.slug]
  return byLevel and byLevel[BIS_LEVEL]
end



local function bestOf(ref, w, slot, skip, extra)
  if type(ref) ~= "table" then return nil end
  local bid, bt, bv
  local ids = ref.ids or ref.best or {}
  for i = 1, #ids + #(extra or {}) do
    local id = ids[i] or extra[i - #ids]
    if id ~= skip and not (HPI.NotInGame and HPI.NotInGame("item", id)) then
      local t = bisItem(ref, id)
      if t then
        local v = value(t, w, slot)
        if not bv or v > bv then bid, bt, bv = id, t, v end
      end
    end
  end
  return bid, bt, bv
end



local kitCache = {}
function HPI.BisKit(class, spec)
  local w = HPI.WeightsFor(class, spec)
  local ck = tostring(class) .. ":" .. tostring(spec) .. ":" .. tostring(HPI.WEIGHTS_VERSION)
  if w and kitCache[ck] then return kitCache[ck] end

  local sim = w and HPI.SIM_SPECS and HPI.SIM_SPECS[tostring(class) .. ":" .. tostring(spec)]
  if sim and sim.kit and not (HPI.WeightsMineFor and HPI.WeightsMineFor(class, spec)) then
    kitCache[ck] = HPI.SimKit(sim.kit)
    return kitCache[ck]
  end
  local list = listOf(class, spec)
  if not (w and type(list) == "table" and type(list.slots) == "table") then return nil end
  local kit = HPI.KitFrom(class, list, w)
  kitCache[ck] = kit
  return kit
end


function HPI.SimKit(rows)
  local kit = {}
  for slot, r in pairs(rows) do
    local t = {}
    for tok, n in pairs(r.st or {}) do t[tok] = n end
    local sim = HPI.SIM_ITEM[r.id]
    if sim then t[sim] = 1 end
    local k = { id = r.id, totals = t }
    local e = r.e and HPI.ENCHANT_STATS and HPI.ENCHANT_STATS[r.e]
    if e then
      for tok, n in pairs(e) do t[tok] = (t[tok] or 0) + n end
      k.ench = { ids = { r.e }, st = e }
    end
    kit[slot] = k
  end
  return kit
end


function HPI.KitFrom(class, list, w, noRaid)
  local S, kit = list.slots, {}

  local extraOf = {}
  local bestPick = bestOf
  local function bestOf(ref, _, slot, skip, name)
    if type(ref) ~= "table" then return nil end
    if extraOf[name] == nil then extraOf[name] = not noRaid and HPI.RaidIdsFor and HPI.RaidIdsFor(class, name) or {} end
    return bestPick(ref, w, slot, skip, extraOf[name])
  end
  for name, slot in pairs(ONE) do
    local id, t = bestOf(S[name], w, slot, nil, name)
    if id then kit[slot] = { id = id, totals = t } end
  end
  for name, two in pairs(PAIR) do
    local id1, t1 = bestOf(S[name], w, two[1], nil, name)
    if id1 then
      kit[two[1]] = { id = id1, totals = t1 }
      local id2, t2 = bestOf(S[name], w, two[2], id1, name)
      if id2 then kit[two[2]] = { id = id2, totals = t2 } end
    end
  end

  local rid, rt, rv = bestOf(S.ranged, w, 18, nil, "ranged")
  local lid, lt, lv = bestOf(S.relic, w, 18, nil, "relic")
  if lid and (not rv or lv > rv) then rid, rt = lid, lt end
  if rid then kit[18] = { id = rid, totals = rt } end

  local tid, tt, tv = bestOf(S["two-hand"], w, 16, nil, "two-hand")
  local mid, mt, mv = bestOf(S["main-hand"], w, 16, nil, "main-hand")
  local oid, ot, ov
  for _, name in ipairs({ "off-hand", "shield", "held" }) do
    local i, t, v = bestOf(S[name], w, 17, nil, name)
    if i and (not ov or v > ov) then oid, ot, ov = i, t, v end
  end

  if mid and mid == oid and HPI.UNIQUE_WEAPONS and HPI.UNIQUE_WEAPONS[mid] then
    local m2, mt2, mv2 = bestOf(S["main-hand"], w, 16, mid, "main-hand")
    local o2, ot2, ov2
    for _, name in ipairs({ "off-hand", "shield", "held" }) do
      local i, t, v = bestOf(S[name], w, 17, oid, name)
      if i and (not ov2 or v > ov2) then o2, ot2, ov2 = i, t, v end
    end
    if m2 and (not o2 or mv2 + ov >= mv + ov2) then mid, mt, mv = m2, mt2, mv2
    else oid, ot, ov = o2, ot2, ov2 end
  end
  local pair = mid and ((mv or 0) + (ov or 0)) or nil
  if tid and (not pair or tv >= pair) then kit[16] = { id = tid, totals = tt }
  elseif mid then
    kit[16] = { id = mid, totals = mt }
    if oid then kit[17] = { id = oid, totals = ot } end
  end

  local bestE = {}
  for _, e in ipairs(type(list.ench) == "table" and list.ench or {}) do
    local off = false
    for _, eid in ipairs(type(e) == "table" and e.ids or {}) do off = off or (HPI.NotInGame and HPI.NotInGame("enchant", eid)) end
    if type(e) == "table" and type(e.st) == "table" and not off then
      local v = value(e.st, w, 0)
      for _, s in ipairs(e.slots or {}) do
        if not bestE[s] or v > bestE[s].v then bestE[s] = { v = v, st = e.st, ids = e.ids } end
      end
    end
  end
  for slot, e in pairs(bestE) do
    local k = kit[slot]
    if k and e.v > 0 then
      local t = {}
      for tok, n in pairs(k.totals) do t[tok] = n end
      for tok, n in pairs(e.st) do if type(n) == "number" and tok ~= "WEAPON_DMG" then t[tok] = (t[tok] or 0) + n end end
      k.totals = t
      k.ench = { ids = e.ids, st = e.st }
    end
  end
  return kit
end


function HPI.SetPoints(items, w, stats)
  local out = {}
  local ok, sets = pcall(HPI.SetsWorn or function() return {} end, items)
  for _, set in ipairs(ok and type(sets) == "table" and sets or {}) do
    local st = {}
    for tok, v in pairs(type(set.st) == "table" and set.st or {}) do st[tok] = v end
    if HPI.SIM_SET and HPI.SIM_SET[set.id] then
      for _, b in ipairs(set.active or {}) do st["#S" .. set.id .. "_" .. tostring(b.k)] = 1 end
    end
    if stats then for tok, v in pairs(st) do if type(v) == "number" then stats[tok] = (stats[tok] or 0) + v end end end
    local v = HPI.StatPointsRaw(st, w)
    if v ~= 0 then out[set.id] = v end
  end
  return out
end
function HPI.KitRaw(kit, w)
  local sum = 0

  local hit, items = 0, {}
  for slot, k in pairs(kit or {}) do
    sum = sum + value(k.totals, w, slot)
    hit, items[slot] = hit + (k.totals and k.totals.HIT or 0), k
  end
  sum = sum - HPI.HitOver({ HIT = hit }, w) * (w and w.HIT or 0)
  for _, v in pairs(HPI.SetPoints(items, w)) do sum = sum + v end
  sum = sum + HPI.HandsLoss(items[16], items[17], w)
  return sum > 0 and sum or nil
end


function HPI.BisRaw(class, spec)
  local kit = HPI.BisKit(class, spec)
  local w = HPI.WeightsFor(class, spec)
  if not (kit and w) then return nil end
  return HPI.KitRaw(kit, w)
end



function HPI.ScoreOf(class, spec, raw)
  if type(raw) ~= "number" then return nil end
  local bis = HPI.BisRaw(class, spec)
  if not bis then return nil end
  local score = round(raw / bis * 1000)
  return HPI.CapScore(score), score
end


function HPI.Thousands(n)
  local s = tostring(round(tonumber(n) or 0))
  local neg = s:sub(1, 1) == "-"
  if neg then s = s:sub(2) end
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  if out:sub(1, 1) == "," then out = out:sub(2) end
  return (neg and "-" or "") .. out
end


function HPI.PctText(x)
  local v = round((tonumber(x) or 0) * 10) / 10
  local s = string.format("%.1f", v):gsub("%.0$", "")
  return s .. "%"
end








local NONE = {}
local function onceReader(reader)
  if type(reader) ~= "function" then return reader end
  local got = {}
  return function(link, ...)
    if type(link) ~= "string" or select("#", ...) > 0 then return reader(link, ...) end
    local v = got[link]
    if v == nil then
      v = reader(link)
      got[link] = v == nil and NONE or v
    elseif v == NONE then v = nil end
    return v
  end
end
HPI.OnceReader = onceReader


function HPI.WeaponSkillValue(n, steps)
  if type(n) ~= "number" or n <= 0 or type(steps) ~= "table" then return 0 end
  local v = 0
  for p = 1, math.min(math.floor(n), 15) do v = v + (steps[math.floor((p - 1) / 5) + 1] or 0) end
  return v
end





function HPI.ScoreExtras(items, class, spec, w, reader, enchCounted)
  local out = { total = 0, sets = {}, slots = {} }
  if type(items) ~= "table" or type(w) ~= "table" then return out end
  local function addSlot(slot, v) if v ~= 0 then out.slots[slot] = (out.slots[slot] or 0) + v; out.total = out.total + v end end
  local function addSet(id, v) if v ~= 0 then out.sets[id] = (out.sets[id] or 0) + v; out.total = out.total + v end end

  local kinds = {}
  local function kindAdd(kind, n, slot, setId)
    if type(kind) ~= "string" or type(n) ~= "number" or n <= 0 then return end
    local k = kind:lower()
    local e = kinds[k]
    if not e then e = { n = 0, slots = {}, sets = {} }; kinds[k] = e end
    e.n = e.n + n
    if slot then e.slots[slot] = (e.slots[slot] or 0) + n end
    if setId then e.sets[setId] = (e.sets[setId] or 0) + n end
  end

  for id, v in pairs(HPI.SetPoints(items, w)) do addSet(id, v) end
  out.hands = HPI.HandsLoss(items[16], items[17], w)
  local K = HPI.SIM_ONEHAND or NOTHING
  if out.hands ~= 0 then addSlot(K[tonumber(items[16].id) or -1] == 0 and 16 or 17, out.hands) end
  local okS, sets = pcall(HPI.SetsWorn or function() return {} end, items)
  for _, set in ipairs(okS and type(sets) == "table" and sets or {}) do
    for _, b in ipairs(set.active or {}) do
      local ws = type(b.st) == "table" and b.st.WEAPON_SKILL
      local kind = type(b.t) == "string" and b.t:match("Increased ([%a%- ]-) %+%d+")
      if ws and kind then kindAdd(kind, ws, nil, set.id) end
    end
  end
  for slot, it in pairs(items) do
    if type(it) == "table" then
      local id = tonumber(it.id) or -1

      local pct = HPI.EQUIP_EXPERTISE and HPI.EQUIP_EXPERTISE[id]
      if type(pct) == "number" and pct > 0 and w.EXPERTISE then
        local okI, st = pcall(HPI.ItemStatsFor, it, slot, reader, enchCounted)
        if not (okI and type(st) == "table" and type(st.EXPERTISE) == "number" and st.EXPERTISE > 0) then
          addSlot(slot, pct * HPI.EXPERTISE_RATING_PER_PCT * w.EXPERTISE)
        end
      end
      for _, k in ipairs((HPI.EQUIP_SKILL or {})[id] or {}) do kindAdd(k[1], k[2], slot, nil) end
    end
  end

  local st = HPI.WEAPON_SKILL_STEPS and HPI.WEAPON_SKILL_STEPS[class] and HPI.WEAPON_SKILL_STEPS[class][spec]
  if type(st) == "table" and next(kinds) then
    local CW = HPI.Rules and HPI.Rules.CLASS_WEAPON or 2
    for slot, steps in pairs({ [16] = st.mh, [17] = st.oh }) do
      local it = items[slot]
      local kind = type(it) == "table" and it.cls == CW and SKILL_KIND[it.sub or -1]
      local e = kind and kinds[kind]
      if e and type(steps) == "table" then
        local v = HPI.WeaponSkillValue(e.n, steps)
        if v ~= 0 then
          for s, n in pairs(e.slots) do addSlot(s, v * n / e.n) end
          for sid, n in pairs(e.sets) do addSet(sid, v * n / e.n) end
        end
      end
    end
  end
  return out
end




HPI.BEAR_DEFENSE = 15
local function bearOrCat(rec, reader, enchCounted)
  rec.bear = nil
  local insp = rec.inspect
  if rec.class ~= "DRUID" or type(insp) ~= "table" or HPI.SpecFor(rec) ~= "Feral Combat" or (tonumber(rec.level) or 60) < 60 or
    not HPI.WeightsFor("DRUID", "Bear") then return end
  local function scoreAs(spec)
    local best = insp
    if HPI.BestInspect then
      local ok, b = pcall(HPI.BestInspect, rec, rec.key, { reader = reader, enchCounted = enchCounted, class = "DRUID", spec = spec })
      if ok and type(b) == "table" then best = b end
    end
    local tot = HPI.GearTotals(best, reader, enchCounted, { class = "DRUID", spec = spec })
    local w, bis = HPI.WeightsFor("DRUID", spec), HPI.BisRaw("DRUID", spec)
    if tot.partial or not (w and bis) then return nil, tot end
    return (HPI.StatPointsRaw(tot.t, w) + HPI.ScoreExtras(best.items, "DRUID", spec, w, reader, enchCounted).total) / bis, tot
  end
  local b, tot = scoreAs("Bear")
  if not b or (tot.t.DEFENSE or 0) < HPI.BEAR_DEFENSE then return end
  local c = scoreAs("Feral Combat")
  if c and b > c then rec.bear = true end
end

function HPI.BuildCard(rec, reader, enchCounted)
  reader = onceReader(reader)
  if type(rec) == "table" and rec.class == "DRUID" then pcall(bearOrCat, rec, reader, enchCounted) end
  local insp = rec and rec.inspect
  local class = rec and rec.class
  local spec, guessed = HPI.SpecFor(rec)

  local util
  if HPI.BestInspect and type(insp) == "table" then
    local ok, best = pcall(HPI.BestInspect, rec, rec.key, { reader = reader, enchCounted = enchCounted, class = class,
      spec = spec })
    if ok and type(best) == "table" then insp, util = best, best.util end
  end
  local tot = HPI.GearTotals(insp, reader, enchCounted, { class = class, spec = spec })
  local ilvl, ilvlPartial = HPI.AvgItemLevel(insp)
  local x, y = HPI.EnchantSlots(class, insp)
  local w, words = HPI.WeightsFor(class, spec)


  local eb, ed
  if HPI.EnchantBest then
    local nb, d = HPI.EnchantBest(class, spec, insp)
    eb, ed = nb, {}
    for slot, e in pairs(d or {}) do
      if e.missing then ed[slot] = { m = true }
      elseif e.best == nil then ed[slot] = { i = e.id, u = true }
      else ed[slot] = { i = e.id, b = e.best and 0 or e.better } end
    end
  end


  local points, raw, bis, scoreRaw
  if not tot.partial and w then


    local ex = HPI.ScoreExtras(type(insp) == "table" and insp.items, class, spec, w, reader, enchCounted)
    local sum = HPI.StatPointsRaw(tot.t, w) + ex.total
    local b = HPI.BisRaw(class, spec)
    raw, bis = round(sum), b and round(b) or nil
    points, scoreRaw = HPI.ScoreOf(class, spec, sum)
  end
  local ss
  if type(insp) == "table" and type(insp.items) == "table" and w then
    ss = {}
    HPI.SetPoints(insp.items, w, ss)
    if not next(ss) then ss = nil end
  end
  return { v = HPI.CARD_V, wv = HPI.WEIGHTS_VERSION, ev = HPI.ENCHANT_DATA_VERSION, ec = enchCounted == true,
    bp = HPI.BEST_PICK_V,
    t = type(insp) == "table" and insp.t or nil, class = class, spec = spec, guessed = guessed, words = words, lv = rec and rec.level or nil,
    specBy = type(rec) == "table" and type(rec.verdict) == "table" and rec.verdict.specBy == true or nil,
    ss = ss, points = points, scoreRaw = scoreRaw, raw = raw, bis = bis, partial = tot.partial, ilvl = ilvl, ilvlPartial = ilvlPartial, x = x, y = y,
    eb = eb, ed = ed, totals = tot.t, need = tot.need, onUse = tot.onUse,
    extra = next(tot.extra or {}) ~= nil and tot.extra or nil,
    sx = HPI.CardStatExtras and HPI.CardStatExtras(insp, enchCounted) or nil,
    sxv = HPI.CARD_SXV,
    util = util and util[1] and util or nil, best = type(insp) == "table" and insp.bestN or nil }
end





HPI.CARD_SXV = 1
function HPI.CardFillExtras(rec, card)
  if type(card) ~= "table" or card.sxv == HPI.CARD_SXV or card.partial then return false end
  local insp = type(rec) == "table" and rec.inspect
  if type(insp) ~= "table" or type(insp.items) ~= "table" or not HPI.CardStatExtras then return false end
  local ok, sx = pcall(HPI.CardStatExtras, insp, card.ec == true)
  if not ok then return false end
  card.sx, card.sxv = sx or nil, HPI.CARD_SXV
  return true
end


function HPI.ShowTotals(card)
  if type(card) ~= "table" or type(card.totals) ~= "table" then return nil end
  if type(card.extra) ~= "table" and type(card.sx) ~= "table" then return card.totals end
  local out = {}
  for k, v in pairs(card.totals) do out[k] = v end
  for k, v in pairs(type(card.extra) == "table" and card.extra or {}) do out[k] = (out[k] or 0) + v end

  for k, v in pairs(type(card.sx) == "table" and card.sx or {}) do
    if type(v) == "number" then out[k] = (out[k] or 0) + v end
  end
  return out
end

function HPI.CardFresh(card, rec, enchCounted)
  if type(card) ~= "table" or type(rec) ~= "table" or type(rec.inspect) ~= "table" then return false end
  return card.v == HPI.CARD_V and card.wv == HPI.WEIGHTS_VERSION and card.ev == HPI.ENCHANT_DATA_VERSION and
    card.ec == (enchCounted == true) and card.t == rec.inspect.t
end



function HPI.CardFor(rec, opts)
  opts = opts or {}
  if type(rec) ~= "table" or type(rec.inspect) ~= "table" or type(rec.inspect.items) ~= "table" then
    return nil, "not inspected"
  end
  local card = rec.pts
  local fresh = HPI.CardFresh(card, rec, opts.enchCounted)

  if fresh and card.partial and HPI.GaveUpHeld and HPI.GaveUpHeld(card) then return card end
  if fresh and card.partial and opts.now and card.made and opts.now - card.made >= PARTIAL_RETRY then fresh = false end
  if fresh then return card end
  if not opts.canCompute then
    if type(card) == "table" and card.v == HPI.CARD_V then return card end
    return nil, "after the fight"
  end
  card = HPI.BuildCard(rec, opts.reader, opts.enchCounted)
  card.made = opts.now
  rec.pts = card
  return card
end



function HPI.SpecWord(spec)
  if type(spec) ~= "string" then return nil end
  return SHORT[spec] or spec
end
