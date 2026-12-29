
















local ADDON, HPI = ...

local floor = math.floor
local function round(x) return floor(x + 0.5) end
local function num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function str(v) return type(v) == "string" and v ~= "" end

HPI.WHY_CLOSE = 0.9
HPI.WHY_GAINS = 3
HPI.WHY_LINE_CHARS = 108


local PART_ORDER = { "gear_fit", "spec", "gear_level", "enchants" }
local PART_NAME = { gear_fit = "Gear fit", spec = "Spec", gear_level = "Gear level", enchants = "Enchants" }
HPI.WHY_PART_NAME = PART_NAME




function HPI.WhyParts(rec, now, curLevel, rubric)
  if type(rec) ~= "table" or not rec.inspect then return nil, "not inspected yet" end
  if not HPI.ScoreFor then return nil, "not enough data" end
  local n, label, how = HPI.ScoreFor(rec, now, curLevel, rubric)
  if not n then return nil, type(how) == "string" and how or "not enough data" end
  local v = rec.verdict
  local cats = type(v) == "table" and type(v.cats) == "table" and v.cats or {}
  local span = how.hi - how.lo
  local judged = #how.parts
  local raw, byKey = {}, {}
  for _, p in ipairs(how.parts) do byKey[p.key] = p end
  local rows = {}
  for _, k in ipairs(PART_ORDER) do
    local c = cats[k]
    local p = byKey[k]
    if p then
      local exact = judged > 0 and p.value * span / judged or 0
      local reason = type(c) == "table" and str(c.reason) and c.reason or ""

      local on, of = tostring(p.note or ""):match("^(%d+) of (%d+)")
      if k == "gear_fit" and on and not reason:find(on .. " of " .. of, 1, true) then
        reason = reason ~= "" and (reason .. " (" .. p.note .. ")") or p.note
      end
      rows[#rows + 1] = { key = k, name = PART_NAME[k], label = p.label, exact = exact, add = floor(exact), reason = reason }
      raw[#raw + 1] = rows[#rows]
    elseif type(c) == "table" and c.scored ~= false then
      local label, reason, fromGear = "not judged", str(c.reason) and c.reason or "not enough data", nil


      if k == "spec" and type(v) == "table" and str(v.spec) and v.specGuessed then
        label = (HPI.SpecWord and HPI.SpecWord(v.spec) or v.spec) .. " (from gear)"
        reason, fromGear = reason .. "; the spec is read from their gear", true
      end
      rows[#rows + 1] = { key = k, name = PART_NAME[k], label = label, add = 0, reason = reason, fromGear = fromGear }
    end
  end

  local want = n - how.lo
  local got = 0
  for _, r in ipairs(raw) do got = got + r.add end
  local order = {}
  for i, r in ipairs(raw) do order[i] = r end
  table.sort(order, function(a, b)
    local fa, fb = a.exact - a.add, b.exact - b.add
    if fa ~= fb then return fa > fb end
    return a.key < b.key
  end)
  local i = 1
  while got < want and #order > 0 do
    order[i].add = order[i].add + 1
    got = got + 1
    i = i % #order + 1
  end
  for _, r in ipairs(raw) do r.exact = nil end
  return { n = n, label = label, lo = how.lo, hi = how.hi, partial = how.partial == true, rows = rows }
end


local SLOT_WORD = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs",
  [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Finger", [12] = "Finger", [13] = "Trinket", [14] = "Trinket",
  [15] = "Back", [16] = "Main hand", [17] = "Off hand", [18] = "Ranged" }
local SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local PAIRS = { { 11, 12 }, { 13, 14 } }
local DPS_TOKEN = { [16] = "MH_DPS", [17] = "OH_DPS", [18] = "RANGED_DPS" }
HPI.WHY_SLOT_WORD = SLOT_WORD


local function kitValue(t, w, slot)
  local v = 0
  for tok, n in pairs(t or {}) do
    if num(n) then
      if tok == "DPS" then
        local k = DPS_TOKEN[slot]
        if k and num(w[k]) then v = v + n * w[k] end
      elseif num(w[tok]) then v = v + n * w[tok] end
    end
  end
  return v
end


local function enchValue(eid, w)
  local st = HPI.ENCHANT_STATS and HPI.ENCHANT_STATS[eid]
  if type(st) ~= "table" then return nil end
  local v = 0
  for k, n in pairs(st) do if num(n) and w and num(w[k]) then v = v + n * w[k] end end
  return v
end
local function fitsWeapon(key, eid, it)
  if key ~= "weapon" then return true end
  local m = (HPI.ENCHANT_WMASK or {})[eid]
  if not num(m) or m == -1 or m == 0 then return true end
  local sub = type(it) == "table" and num(it.sub) and it.sub or nil
  if not sub then return true end
  return floor(m / 2 ^ sub) % 2 == 1
end


function HPI.WhyBestEnchant(slot, it, w)
  local key = HPI.EnchantOptionKey and HPI.EnchantOptionKey(slot, it)
  if not key or type(w) ~= "table" then return nil end
  local bestId, bestV
  for _, e in ipairs((HPI.ENCHANT_OPTIONS or {})[key] or {}) do
    if fitsWeapon(key, e, it) and not (HPI.NotInGame and HPI.NotInGame("enchant", e)) then
      local v = enchValue(e, w)
      if v and v > 0 and (not bestV or v > bestV + 1e-9) then bestId, bestV = e, v end
    end
  end
  return bestId, bestV
end


function HPI.WhyEnchantName(slot, it, eid)
  if not num(eid) then return nil end
  local names = HPI.ENCHANT_NAMES or {}
  local key = HPI.EnchantOptionKey and HPI.EnchantOptionKey(slot, it)
  local n = key and names[key] and names[key][eid]
  if not n then
    for _, t in pairs(names) do if type(t) == "table" and t[eid] then n = t[eid]; break end end
  end
  if not str(n) then return nil end
  return (n:gsub("^Enchant [^%-]+ %- ", ""))
end


function HPI.WhyItemFrom(id)
  local L = HPI.BOSS_LOOT
  local bi = L and L[id]
  local b = bi and HPI.BOSS_NAMES and HPI.BOSS_NAMES[bi]
  if type(b) == "table" and str(b[1]) then
    local inst = HPI.BOSS_INSTANCES and HPI.BOSS_INSTANCES[b[2]]
    if type(inst) == "table" and str(inst[1]) then return "Drops from " .. b[1] .. " in " .. inst[1] end
    return "Drops from " .. b[1]
  end
  local p = HPI.PVP_ITEMS and HPI.PVP_ITEMS[id]
  if num(p) then return "PvP reward, rank " .. p end
  if p == true then return "PvP reward" end
  return HPI.RaidItemFrom and HPI.RaidItemFrom(id) or nil
end

local function bisRow(id) return HPI.BiS and HPI.BiS.items and HPI.BiS.items[id] end
local function nameFromLink(link)
  if type(link) ~= "string" then return nil end
  local n = link:match("|h%[(.-)%]|h")
  return str(n) and n or nil
end
local function idOf(it)
  return type(it) == "table" and (tonumber(it.id) or tonumber(tostring(it.link):match("item:(%d+)"))) or nil
end
local function twoHand(it) return type(it) == "table" and it.loc == "INVTYPE_2HWEAPON" end


local function enchCell(slot, it, detail, w)
  local d = type(detail) == "table" and detail[slot] or nil
  if type(d) ~= "table" then
    local e = type(it) == "table" and tonumber(it.ench) or 0
    if e and e > 0 then
      return { has = true, text = HPI.WhyEnchantName(slot, it, e) or "enchanted" }
    end
    return { text = "" }
  end
  if d.missing then
    local bid = HPI.WhyBestEnchant(slot, it, w)
    local bn = bid and HPI.WhyEnchantName(slot, it, bid)
    return { missing = true, text = bn and ("missing: " .. bn) or "missing" }
  end
  local worn = HPI.WhyEnchantName(slot, it, d.id) or "enchanted"
  if d.best == false and HPI.NotInGame and HPI.NotInGame("enchant", d.better) then
    return { has = true, best = true, text = worn }
  end
  if d.best == false and num(d.better) then
    local bn = HPI.WhyEnchantName(slot, it, d.better)
    return { has = true, best = false, text = worn, better = bn }
  end
  return { has = true, best = d.best == true, text = worn }
end







function HPI.WhySlots(rec, card, opts)
  opts = opts or {}
  rec = type(rec) == "table" and rec or {}
  local insp = type(rec.inspect) == "table" and rec.inspect or nil
  local items = opts.items or (insp and insp.items) or {}
  local class = (type(card) == "table" and card.class) or rec.class
  local spec = opts.spec or (type(card) == "table" and card.spec) or nil
  if not spec and HPI.SpecFor then spec = HPI.SpecFor(rec) end
  local w, words = nil, nil
  if HPI.WeightsFor then w, words = HPI.WeightsFor(class, spec) end
  local lvl = HPI.RowLevel(rec, card)
  local kit = w and HPI.BisKitFor(class, spec, lvl) or nil
  local bisRaw = kit and HPI.BisRawFor(class, spec, lvl) or nil
  local res = { rows = {}, class = class, spec = spec, words = words, bis = bisRaw }
  local label = HPI.SpecLabel and HPI.SpecLabel(class, spec) or tostring(spec)
  if not w then res.none = "No weights for " .. label .. " yet"
  elseif not kit then res.none = "No best-in-slot list for " .. label .. " yet" end
  local detail = {}
  if HPI.EnchantBest and class then
    local present = {}
    for s in pairs(items) do present[s] = true end
    local ok, _, d = pcall(HPI.EnchantBest, class, spec, (insp and insp.items == items) and insp or
      { items = items, present = present, level = rec.level })
    if ok and type(d) == "table" then detail = d end
  end
  local function points(it, slot)
    if not (w and type(it) == "table" and opts.reader and HPI.ItemStatsFor) then return nil end
    local ok, st = pcall(HPI.ItemStatsFor, it, slot, opts.reader, opts.enchCounted)
    if not ok or type(st) ~= "table" then return nil end
    local ex = HPI.EQUIP_EXPERTISE and HPI.EQUIP_EXPERTISE[idOf(it)]
    local more = type(ex) == "number" and w.EXPERTISE and not st.EXPERTISE and ex * HPI.EXPERTISE_RATING_PER_PCT * w.EXPERTISE or 0
    return HPI.StatPointsRaw(st, w) + more
  end

  local rows, against = {}, {}
  for _, slot in ipairs(SLOTS) do
    local it = items[slot]
    if type(it) == "table" or (kit and kit[slot]) then
      local r = { slot = slot, word = SLOT_WORD[slot], empty = type(it) ~= "table" }
      if not r.empty then
        local id = idOf(it)
        local name = nameFromLink(it.link) or (opts.itemName and id and opts.itemName(id)) or
          (id and bisRow(id) and bisRow(id).n) or (id and ("item " .. id)) or "?"
        r.item = { id = id, link = it.link, name = name, q = tonumber(it.q) }
        r.ilvl = num(it.ilvl) and it.ilvl or nil
        r.ench = enchCell(slot, it, detail, w)
        r.raw = points(it, slot)
      else
        r.ench = { text = "" }
      end
      rows[slot] = r
      against[slot] = kit and kit[slot] or nil
      if against[slot] and HPI.NotInGame and HPI.NotInGame("item", against[slot].id) then against[slot] = nil end
    end
  end

  for _, pr in ipairs(PAIRS) do
    local a, b = pr[1], pr[2]
    local ka, kb = kit and kit[a], kit and kit[b]
    local ia, ib = rows[a] and rows[a].item and rows[a].item.id, rows[b] and rows[b].item and rows[b].item.id
    if (ka and ib == ka.id) or (kb and ia == kb.id) then against[a], against[b] = kb, ka end
    for _, s2 in ipairs(pr) do
      if against[s2] and HPI.NotInGame and HPI.NotInGame("item", against[s2].id) then against[s2] = nil end
    end
  end

  local mh, oh = rows[16], rows[17]
  local kitPair = kit and kit[16] and kit[17]
  local wornTwo = mh and not mh.empty and twoHand(items[16])
  local joinOff = false
  if kit and kit[16] and not kit[17] and oh and not oh.empty and mh and not mh.empty then joinOff = true end
  for slot, r in pairs(rows) do
    local k = against[slot]
    r.pts = r.raw and round(r.raw) or nil
    if r.empty and not k then rows[slot] = nil
    elseif k then
      local bv = kitValue(k.totals, w, slot)
      local mine = r.raw
      if slot == 16 and wornTwo and kitPair then bv = bv + kitValue(kit[17].totals, w, 17) end
      if slot == 16 and joinOff and mine then mine = mine + (rows[17].raw or 0) end
      if r.empty then mine = 0 end
      r.bisPts = round(bv)
      local same = r.item and r.item.id == k.id
      if same then r.verdict = "BiS"
      elseif not mine then r.verdict = "?"
      elseif mine >= bv - 1e-9 then r.verdict = "BiS"
      elseif mine >= HPI.WHY_CLOSE * bv then r.verdict = "close"
      else r.verdict = "upgrade" end
      if mine and not same then r.gain = bv - mine end
      if r.verdict ~= "BiS" then
        local row = bisRow(k.id) or {}
        local g = r.gain and round(r.gain) or nil
        r.best = { id = k.id, name = str(row.n) and row.n or ("item " .. k.id), q = tonumber(row.q), link = "item:" .. k.id,
          ilvl = num(row.il) and row.il or nil, gain = g, from = HPI.WhyItemFrom(k.id) }
        if r.best.ilvl and r.ilvl then r.best.gainIlvl = round(r.best.ilvl - r.ilvl) end
        if g and bisRaw then r.best.score = round(r.gain / bisRaw * 1000) end
        if slot == 16 and wornTwo and kitPair then
          local o = bisRow(kit[17].id) or {}
          r.best.with = str(o.n) and o.n or nil
        end
      end
    elseif slot == 17 and joinOff then
      r.verdict, r.note = "", "counted with the main hand"
    else
      r.verdict = ""
    end
  end
  for _, r in pairs(rows) do res.rows[#res.rows + 1] = r end
  local RANK = { upgrade = 1, close = 2, ["?"] = 3, [""] = 4, BiS = 5 }
  table.sort(res.rows, function(a, b)
    local ga, gb = a.verdict ~= "BiS" and a.gain or nil, b.verdict ~= "BiS" and b.gain or nil
    if ga and gb and ga ~= gb then return ga > gb end
    if (ga ~= nil) ~= (gb ~= nil) then return ga ~= nil end
    local ra, rb = RANK[a.verdict] or 4, RANK[b.verdict] or 4
    if ra ~= rb then return ra < rb end
    return a.slot < b.slot
  end)
  for _, r in ipairs(res.rows) do r.raw = nil end

  local names = {}
  for _, r in ipairs(res.rows) do
    if #names >= HPI.WHY_GAINS then break end
    if r.verdict ~= "BiS" and r.gain and r.gain > 0.5 then
      if #names == 0 and r.best then names[1] = r.word .. " (" .. r.best.name .. ")" else names[#names + 1] = r.word end
    end
  end
  if #names > 0 then res.gains = "Biggest gains: " .. table.concat(names, ", ")
  elseif kit then res.gains = "Every slot is best in slot or close to it." end
  return res
end


local SRC_ORDER = { "sim", "pawn", "healer_rule" }

function HPI.WhyHowLines(class, spec)
  local th = HPI.Rubric and HPI.Rubric.thresholds or {}
  local gl = th.gear_level or {}
  local B = HPI.SCORE_BANDS or { bad = { 0, 39 }, weak = { 40, 59 }, ok = { 60, 79 }, good = { 80, 100 } }
  local function band(k) return k .. " " .. B[k][1] .. " to " .. B[k][2] end
  local out = {
    "The score (0 to 100) has four parts, each good, ok, weak or bad:",
    "  Gear fit: do the pieces carry the stats the spec uses (and the right weapon)",
    "  Spec: are the talents a real build: one main tree, no points left over",
    "  Gear level: average item level for their level" .. (num(gl.l60_good) and
      (" (at 60: good from " .. gl.l60_good .. ", ok from " .. tostring(gl.l60_ok) .. ")") or ""),
    "  Enchants: are the slots that should have one enchanted",
    "The weakest parts give the word and its band: " .. band("bad") .. ", " .. band("weak") .. ", " .. band("ok") ..
      ", " .. band("good") .. ". How good each part is places the number inside the band.",
    HPI.BRAND .. ": every stat on their gear and enchants times the spec's weight, added up. 1,000 = that spec's full " ..
      "level 60 best-in-slot kit (the Forever list), so 900 is 90% of the way there. " ..
      "Under level 60 it is the best gear for their level, and they are ranked with players near their level.",
    "Totals are gear and enchants only: no buffs, talents or base stats.",
  }
  local W = HPI.WEIGHTS or {}
  local SW = HPI.WEIGHT_SOURCE_WORDS or {}
  if class and spec then
    local row = W[class] and W[class][spec]
    local words = type(row) == "table" and SW[row.src] or nil
    local label = HPI.SpecLabel and HPI.SpecLabel(class, spec) or spec

    if HPI.WeightsSourceLine then out[#out + 1] = HPI.WeightsSourceLine(class, spec); return out end
    out[#out + 1] = "Weights for " .. label .. ": " .. (words or "none yet")
    return out
  end
  local by = {}
  for cl, specs in pairs(W) do
    if type(specs) == "table" then
      for sp, row in pairs(specs) do
        if type(row) == "table" and str(row.src) then
          by[row.src] = by[row.src] or {}
          table.insert(by[row.src], HPI.SpecLabel and HPI.SpecLabel(cl, sp) or (sp .. " " .. cl))
        end
      end
    end
  end
  out[#out + 1] = HPI.WeightsEvidenceOf and "Weights per spec (how sure, and every stat's number, source and error: the " ..
    "Weights tab):" or "Weights per spec:"
  for _, src in ipairs(SRC_ORDER) do
    local list = by[src]
    if list then
      table.sort(list)
      out[#out + 1] = "  " .. (SW[src] or src) .. ": " .. table.concat(list, ", ")
    end
  end
  return out
end


local GOLD, WHITE, GREY, GREEN, YELLOW, ORANGE, RED = "ffd100", "e8e8e8", "8a8a90", "40c040", "ffd030", "ff9a30", "ff4040"
local LABEL_HEX = { good = GREEN, ok = YELLOW, weak = ORANGE, bad = RED }
local VERDICT_HEX = { BiS = GREEN, close = YELLOW, upgrade = ORANGE, ["?"] = GREY, [""] = GREY }
local QUALITY = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000",
  [6] = "e6cc80", [7] = "00ccff" }
local BAND_WORDS = { { 950, "orange", "950 and up" }, { 850, "purple", "850 to 949" }, { 700, "blue", "700 to 849" },
  { 500, "green", "500 to 699" }, { 250, "white", "250 to 499" }, { -math.huge, "grey", "under 250" } }
local function hx(h, s) return "|cff" .. h .. tostring(s) .. "|r" end
local function cut(s, n)
  s = tostring(s or "")
  if #s <= n then return s end
  return s:sub(1, n - 3) .. "..."
end
local function bandOf(points)
  for _, b in ipairs(BAND_WORDS) do if points >= b[1] then return b[2], b[3] end end
end


local function ownRec()
  local rec = HPI.OwnRecord and HPI.OwnRecord()
  if type(rec) ~= "table" or type(rec.inspect) ~= "table" then return nil end
  local insp = {}
  for k, v in pairs(rec.inspect) do insp[k] = v end
  insp.empty = {}
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do if not (insp.present or {})[slot] then insp.empty[slot] = true end end
  local r = { class = rec.class, level = rec.level, inspect = insp }
  if HPI.Score then
    local ok, v = pcall(HPI.Score, r, HPI.Rubric, HPI.Now())
    r.verdict = ok and v or nil
  end
  return r
end

local function itemNameOf(id)
  local CI = C_Item or {}
  local get = CI.GetItemInfo or GetItemInfo
  local n = get and HPI.Safe and HPI.Safe(get, id)
  return HPI.Plain and HPI.Plain(n, "string") or (type(n) == "string" and n or nil)
end


function HPI.WhyEntries(st)
  local E = {}
  local function head(text, right) E[#E + 1] = { kind = "head", text = text, right = right } end

  local function line(text, hex, right, rhex)
    text = tostring(text or "")
    if right or #text <= HPI.WHY_LINE_CHARS then
      E[#E + 1] = { kind = "line", text = text, hex = hex or WHITE, right = right, rhex = rhex or GREY }
      return
    end
    local lead = text:match("^(%s*)") or ""
    local rest, first = text, true
    while #rest > 0 do
      local room = HPI.WHY_LINE_CHARS - (first and 0 or #lead + 2)
      local piece = rest
      if #rest > room then
        local at = room
        while at > 1 and rest:sub(at, at) ~= " " do at = at - 1 end
        if at <= 1 then at = room end
        piece = rest:sub(1, at)
      end
      rest = rest:sub(#piece + 1):gsub("^%s+", "")
      piece = piece:gsub("%s+$", "")
      E[#E + 1] = { kind = "line", text = (first and "" or (lead .. "  ")) .. piece, hex = hex or WHITE }
      first = false
    end
  end
  st = st or {}
  local rec = st.own and ownRec() or st.p
  local card = st.card
  local level = (type(rec) == "table" and type(rec.inspect) == "table" and rec.inspect.level) or st.level

  head("At a glance")
  local hl = HPI.HeadLines and HPI.HeadLines(card, rec or { class = st.class }, { rank = st.rk, n = st.of, self = true }) or {}
  local ilvlLine, enchLine = hl[1], hl[2]
  local specLabel = HPI.SpecLabel and HPI.SpecLabel(st.class, st.nums and st.nums.spec) or ""
  local guessed = st.nums and st.nums.guessed
  line(ilvlLine and ilvlLine.text or "Item level not known yet", ilvlLine and ilvlLine.hex or GREY,
    enchLine and enchLine.text or nil, enchLine and enchLine.hex or GREY)
  local pts = (type(card) == "table" and HPI.ShowCard(card, st.nums and st.nums.lv) or HPI.CapScore(st.nums and st.nums.points))
  if num(pts) then
    local word, range = bandOf(pts)
    local right = specLabel .. (guessed and " (spec guessed)" or "")
    if num(st.rk) and num(st.of) then
      right = right .. (st.of <= 1 and ", first one seen" or (", " .. HPI.Ordinal(st.rk) .. " of " .. st.of .. " seen"))
    end
    local rawScore = type(card) == "table" and HPI.ShowCardRaw(card, st.nums and st.nums.lv) or (st.nums and st.nums.points)
    if num(rawScore) and rawScore > 1000 then line("raw CS " .. HPI.Thousands(rawScore), GREY) end
    local sim = HPI.SimOf and HPI.SimOf(card)
    if sim then pts = math.floor(card.simScore + 0.5) end
    line(HPI.BRAND .. " " .. HPI.Thousands(pts) .. (sim and " by sim" or "") ..
      (sim and "" or (HPI.WeightsCardMark and HPI.WeightsCardMark(card) or "")) ..
      (HPI.SimMark and HPI.SimMark(card) or "") .. "  (" .. word .. " band, " .. range .. ")",
      HPI.RatScoreHex and HPI.RatScoreHex(pts) or WHITE, right, GREY)
    if sim then for _, l in ipairs(HPI.WhySimGlance(card, sim)) do line(l[1], l[2]) end end
  else
    line(hl[3] and hl[3].text or (HPI.BRAND .. " not known yet"), GREY, specLabel, GREY)
  end
  if type(card) == "table" and num(card.raw) and num(card.bis) and not (HPI.SimOf and HPI.SimOf(card)) then
    line("Stat points " .. HPI.Thousands(card.raw) .. " of " .. HPI.Thousands(card.bis / HPI.LevelScale(card.class, card.spec, st.nums and st.nums.lv or card.lv)) .. " for the best gear" .. HPI.LevelWords(st.nums and st.nums.lv or card.lv),
      WHITE, str(card.words) and ("Weights: " .. card.words) or nil, GREY)
  elseif type(card) == "table" and card.partial then
    line("Stat points: still reading their gear", GREY)
  end
  do
    local spec = type(card) == "table" and card.spec
    local w = spec and HPI.WeightsFor and HPI.WeightsFor(st.class, spec)
    if w and HPI.HANDS_LOSS and HPI.HANDS_LOSS[w] and type(rec) == "table" and type(rec.inspect) == "table" then
      local ok, g = pcall(HPI.BestInspect, rec, rec.key or st.key, { class = st.class, spec = spec })
      local it = ok and type(g) == "table" and g.items or {}
      local loss, bis = HPI.HandsLoss(it[16], it[17], w), HPI.BisRawFor(st.class, spec, level)
      if loss < 0 and num(bis) then line("No Mutilate without two daggers: " .. round(loss / bis * 1000) .. " points", GREY) end
    end
  end
  if HPI.LogsLine then
    local lk = st.own and HPI.OwnKey and HPI.OwnKey() or st.key
    if not lk and type(rec) == "table" and str(rec.name) and str(rec.sur) then lk = rec.name .. "-" .. rec.sur end
    local lt, ls = HPI.LogsLine(lk, level)
    if lt then line(lt, ls == "parse" and WHITE or GREY) end
  end

  local now = HPI.Now and HPI.Now() or 0
  local parts, why = HPI.WhyParts(rec, now, level)
  if parts then
    head("Why this score: " .. parts.n .. " of 100, " .. parts.label)
    line("The " .. parts.label .. " band is " .. parts.lo .. " to " .. parts.hi .. ". The weakest parts set the band; " ..
      "each part adds points inside it." .. (parts.partial and " Talents not read: gear only." or ""), GREY)
    for _, p in ipairs(parts.rows) do
      E[#E + 1] = { kind = "part", cells = { p.name, hx(LABEL_HEX[p.label] or GREY, p.label),
        (p.label == "not judged" or p.fromGear) and "" or ("+" .. p.add), cut(p.reason, 92) } }
    end
  else
    head("Why this score")
    line("No 0 to 100 score yet: " .. tostring(why or "not enough data"), GREY)
  end

  if HPI.SimOf and HPI.SimOf(card) and (not HPI.FeatureOn or HPI.FeatureOn("simWhy")) then
    HPI.WhySimGear(E, rec, card, head, line)
    head("How the score works")
    for _, l in ipairs(HPI.WhySimHow()) do line(l, "c8c8c8") end
    return E
  end

  local res = HPI.WhySlots(rec or { class = st.class }, card, { reader = HPI.ReadRawStats,
    enchCounted = HPI.EnchantCounted and HPI.EnchantCounted(), items = (not (rec and rec.inspect)) and st.items or nil,
    spec = st.nums and st.nums.spec, itemName = itemNameOf })
  head("Gear, worst first")
  if res.gains then line(res.gains, GOLD) end
  if res.none then line(res.none, GREY) end
  E[#E + 1] = { kind = "cols" }
  for _, r in ipairs(res.rows) do
    local itemText = r.empty and hx(GREY, "nothing worn") or
      hx(QUALITY[r.item.q or 1] or WHITE, "[" .. cut(r.item.name, 30) .. "]")
    local enchHex = r.ench.missing and RED or (r.ench.best == false and YELLOW) or "c8c8c8"
    E[#E + 1] = { kind = "gear", link = not r.empty and r.item.link or nil, linkName = r.item and r.item.name,
      cells = { r.word, itemText, r.ilvl and tostring(round(r.ilvl)) or "", hx(enchHex, cut(r.ench.text, 34)),
        r.pts and tostring(r.pts) or (r.empty and "0" or "..."), hx(VERDICT_HEX[r.verdict] or GREY,
        r.note or r.verdict) } }
    if r.best then
      local bits = {}
      if r.best.gain then bits[#bits + 1] = "+" .. r.best.gain .. (r.best.gain == 1 and " stat point" or " stat points") end
      if r.best.gainIlvl and r.best.gainIlvl > 0 then bits[#bits + 1] = "+" .. r.best.gainIlvl .. " ilvl" end
      E[#E + 1] = { kind = "best", link = r.best.link, linkName = r.best.name, q = r.best.q,
        cells = { hx(GREY, "  best"), hx(QUALITY[r.best.q or 1] or WHITE, "[" .. cut(r.best.name, 30) .. "]"),
          r.best.ilvl and tostring(r.best.ilvl) or "", hx(GREEN, table.concat(bits, ", ")),
          r.bisPts and tostring(r.bisPts) or "", r.best.score and r.best.score > 0 and
          hx(GREEN, "+" .. r.best.score .. " " .. HPI.BRAND) or "" } }
      local from = r.best.from
      if r.best.with then from = (from and (from .. "; ") or "") .. "with " .. r.best.with .. " in the off hand" end
      if from then E[#E + 1] = { kind = "note", text = from } end
    end
    if r.ench.better then E[#E + 1] = { kind = "note", text = "Better enchant here: " .. r.ench.better, hex = YELLOW } end
  end
  line("BiS: the best item on the spec's Forever list. Close: at least " .. round(HPI.WHY_CLOSE * 100) ..
    "% of its stat points. Upgrade: less.", GREY)
  line("Hover an item for its tooltip; Shift-click links it in chat.", GREY)

  head("How the score works")
  for _, l in ipairs(HPI.WhyHowLines(st.class, st.nums and st.nums.spec)) do line(l, "c8c8c8") end
  return E
end

function HPI.WhyText(entries)
  local out = {}
  for _, e in ipairs(entries or {}) do
    if e.kind == "head" then out[#out + 1] = "== " .. e.text .. (e.right and ("  " .. e.right) or "")
    elseif e.kind == "line" then out[#out + 1] = e.text .. (e.right and ("   " .. e.right) or "")
    elseif e.kind == "cols" then out[#out + 1] = e.labels and table.concat(e.labels, " | ") or "Slot | Item | iLvl | Enchant | Points | Verdict"
    elseif e.kind == "note" then out[#out + 1] = "      " .. e.text
    else out[#out + 1] = table.concat(e.cells or {}, " | ") end
  end
  return out
end


if not (HPI.IsForever and HPI.IsForever()) then return end

local WV = { ROW_H = 17, HEAD_H = 20, WHEEL = 3,

  GEAR = { { 8, 66, "LEFT" }, { 76, 196, "LEFT" }, { 274, 34, "RIGHT" }, { 316, 180, "LEFT" }, { 498, 44, "RIGHT" },
    { 552, 106, "LEFT" } },
  PART = { { 8, 70, "LEFT" }, { 80, 62, "LEFT" }, { 144, 30, "RIGHT" }, { 182, 476, "LEFT" } },
  COLS = { "Slot", "Item", "iLvl", "Enchant", "Points", "Verdict" } }
HPI.WHYVIEW = WV

local function solid(tex, c) tex:SetColorTexture(c[1], c[2], c[3], c[4]) return tex end
local function newFs(p, template, justify)
  local f = p:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  f:SetJustifyH(justify or "LEFT")
  pcall(f.SetWordWrap, f, false)
  return f
end

local function linkEnter(b)
  if not (GameTooltip and b.tipLink) then return end
  pcall(function()
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(b.tipLink)
    GameTooltip:Show()
  end)
end

local function linkClick(b)
  if not b.tipLink then return end
  local mod = HPI.Safe(IsModifiedClick, "CHATLINK") == true or HPI.Safe(IsShiftKeyDown) == true
  if not mod then return end
  local link = HPI.ChatLinkFor and HPI.ChatLinkFor(b.tipLink)
  if not link then
    local id = tostring(b.tipLink):match("item:(%d+)")
    if not id then return end
    link = "|cff" .. (QUALITY[b.q or 1] or "ffffff") .. "|Hitem:" .. id .. "::::::::::::::|h[" ..
      tostring(b.linkName or ("item " .. id)) .. "]|h|r"
  end
  if HPI.Safe(ChatEdit_InsertLink, link) == nil then HPI.Safe(HandleModifiedItemClick, link) end
end

local function widget(p)
  local w = { cells = {}, has = {}, used = false }
  w.band = solid(p:CreateTexture(nil, "ARTWORK"), (HPI.BOARD and HPI.BOARD.BAND) or { 0.13, 0.1, 0.045, 1 })
  w.band:SetHeight(WV.HEAD_H)
  for i = 1, 6 do w.cells[i] = newFs(p, "GameFontHighlightSmall", "LEFT") end
  w.link = CreateFrame("Button", nil, p)
  w.link:SetSize(196, WV.ROW_H)
  w.link.tipLink = false
  w.link:SetScript("OnEnter", linkEnter)
  w.link:SetScript("OnLeave", function() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end)
  w.link:SetScript("OnClick", linkClick)
  pcall(w.link.RegisterForClicks, w.link, "LeftButtonUp")
  return w
end

local function place(fs, p, x, y, width, justify)
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", p, "TOPLEFT", x, y)
  fs:SetWidth(width)
  fs:SetJustifyH(justify or "LEFT")
end

local function layout(p)
  local y = -6 + (p.scroll or 0)
  local floorY = -p.H + 4
  local total = 0
  for _, w in ipairs(p.pool) do
    if w.used then
      local e = w.entry
      local h = e.kind == "head" and WV.HEAD_H or WV.ROW_H
      local top = y - (e.kind == "head" and 4 or 0)
      local on = top <= -2 and top - h >= floorY
      for _, c in ipairs(w.cells) do c:ClearAllPoints(); c:Hide() end
      w.band:Hide(); w.link:Hide()
      if e.kind == "head" then
        w.band:ClearAllPoints(); w.band:SetPoint("TOPLEFT", p, "TOPLEFT", 4, top); w.band:SetWidth(p.W - 8)
        if on then w.band:Show() end
        place(w.cells[1], p, 10, top - 4, p.W - 160, "LEFT")
        place(w.cells[2], p, p.W - 150, top - 5, 140, "RIGHT")
        w.used1, w.used2 = 1, 2
      elseif e.kind == "line" or e.kind == "note" then
        local x = e.kind == "note" and WV.GEAR[2][1] or 10
        place(w.cells[1], p, x, top, (e.right and 420 or p.W - 20) - (x - 10), "LEFT")
        place(w.cells[2], p, p.W - 230, top, 220, "RIGHT")
      else
        local cols = e.kind == "part" and WV.PART or WV.GEAR
        for i, c in ipairs(cols) do place(w.cells[i], p, c[1], top, c[2], c[3]) end
        if (e.kind == "gear" or e.kind == "best") and e.link then
          w.link:ClearAllPoints(); w.link:SetPoint("TOPLEFT", p, "TOPLEFT", WV.GEAR[2][1], top + 1)
          if on then w.link:Show() end
        end
      end


      for i, c in ipairs(w.cells) do if on and w.has[i] then c:Show() end end
      y = top - h - (e.kind == "head" and 3 or 0)
      total = total + h + (e.kind == "head" and 7 or 0)
    end
  end
  p.maxScroll = math.max(0, total + 10 - p.H)
end

local function build(p)
  if rawget(p, "pool") then return end
  p.pool, p.scroll, p.maxScroll = {}, 0, 0
  local SH = HPI.SHEET or {}
  p.W = (SH.W and SH.LEFT_X) and (SH.W - 2 * SH.LEFT_X) or 666
  p.H = SH.STATS_H or 344
  pcall(p.EnableMouseWheel, p, true)
  p:SetScript("OnMouseWheel", function(self, delta)
    if type(delta) ~= "number" then return end
    local s = math.max(0, math.min(self.maxScroll or 0, (self.scroll or 0) - delta * WV.WHEEL * WV.ROW_H))
    if s ~= self.scroll then self.scroll = s; layout(self) end
  end)
end

local function setText(w, e)
  local texts
  if e.kind == "head" then texts = { e.text, e.right or "" }
  elseif e.kind == "line" then texts = { hx(e.hex or WHITE, e.text), e.right and hx(e.rhex or GREY, e.right) or "" }
  elseif e.kind == "note" then texts = { hx(e.hex or GREY, e.text) }
  elseif e.kind == "cols" then texts = {}
    for i, c in ipairs(e.labels or WV.COLS) do texts[i] = hx(GOLD, c) end
  else texts = e.cells or {} end
  for i, c in ipairs(w.cells) do
    local t = texts[i] or ""
    local label = (e.kind == "part" or e.kind == "gear" or e.kind == "best") and i == 1
    c:SetFontObject(e.kind == "head" and "GameFontNormal" or (label and "GameFontNormalSmall") or "GameFontHighlightSmall")
    if (e.kind == "head" and i == 1) or label then c:SetTextColor(1, 0.82, 0) else c:SetTextColor(0.91, 0.91, 0.91) end
    c:SetText(t)
    w.has[i] = type(t) == "string" and t ~= ""
  end
  w.link.tipLink = e.link or false
  w.link.linkName, w.link.q = e.linkName, e.q
end


function HPI.WhyPanelPaint(p, st)
  if type(p) ~= "table" then return false end
  build(p)
  if HPI.CanCompute and not HPI.CanCompute() and rawget(p, "painted") then return true end
  local ok, entries = pcall(HPI.WhyEntries, st)
  if not ok or type(entries) ~= "table" then
    if HPI.Probe then pcall(HPI.Probe, "whyPanel", "failed: " .. tostring(entries), true) end
    entries = { { kind = "line", text = "This card's Why is not readable yet; open it again in a moment.", hex = GREY } }
  end
  if p.key ~= st.key then p.scroll = 0 end
  p.key = st.key
  p.entries = entries
  for i, e in ipairs(entries) do
    local w = p.pool[i] or widget(p)
    p.pool[i] = w
    w.used, w.entry = true, e
    setText(w, e)
  end
  for i = #entries + 1, #p.pool do
    local w = p.pool[i]
    w.used = false
    for _, c in ipairs(w.cells) do c:Hide() end
    w.band:Hide(); w.link:Hide()
  end
  layout(p)
  p.painted = true
  return true
end


if HPI.SlashAdd then
  HPI.SlashAdd("why", function(rest)
    rest = tostring(rest or ""):match("^%s*(.-)%s*$")
    local key, why
    if rest == "" or rest:lower() == "me" then key = HPI.OwnKey and HPI.OwnKey(); why = "your name is not readable yet"
    else key, why = HPI.FindPlayer(rest) end
    if not key then HPI.Print("/pi why: " .. tostring(why)); return end
    if not (HPI.SheetOpen and HPI.SheetOpen(key, nil, true, "why")) then
      HPI.Print(HPI.CanCompute and not HPI.CanCompute() and "Not while fighting." or "No gear stored for that player yet.")
    end
  end, "/pi why [name] - the card's Why tab: the score's parts, every slot against the best item, how it works")
  HPI.SlashAdd("how", function()
    local class, spec
    local card = HPI.OwnCard and HPI.OwnCard()
    if type(card) == "table" then class, spec = card.class, card.spec end
    for _, l in ipairs(HPI.WhyHowLines()) do HPI.Print(l) end
    if class and spec then
      local lines = HPI.WhyHowLines(class, spec)
      HPI.Print(lines[#lines] .. " (you)")
    end
  end, "/pi how - how the score and " .. HPI.BRAND .. " are worked out")
end
