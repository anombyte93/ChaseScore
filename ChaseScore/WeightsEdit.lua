











local ADDON, HPI = ...

local E = HPI.WEIGHTS_EVIDENCE
HPI.WEIGHTS_SOURCE_VERSION = HPI.WEIGHTS_VERSION
HPI.WEIGHT_TOKENS = (E and E.tokens) or { "STR", "AGI", "STA", "INT", "SPI", "ATTACK_POWER", "RANGED_ATTACK_POWER",
  "SPELL_POWER", "HEALING", "MP5", "CRIT", "HIT", "SPELL_CRIT", "SPELL_HIT", "HASTE", "EXPERTISE", "DEFENSE", "DODGE",
  "PARRY", "BLOCK", "BLOCK_VALUE", "ARMOR", "ARCANE_DAMAGE", "FIRE_DAMAGE", "FROST_DAMAGE", "NATURE_DAMAGE",
  "SHADOW_DAMAGE", "HOLY_DAMAGE", "MH_DPS", "OH_DPS", "RANGED_DPS" }
HPI.WEIGHT_NAMES = { STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit",
  ATTACK_POWER = "Attack power", RANGED_ATTACK_POWER = "Ranged attack power", SPELL_POWER = "Spell power",
  HEALING = "Healing", MP5 = "Mana per 5", CRIT = "Crit %", HIT = "Hit %", SPELL_CRIT = "Spell crit %",
  SPELL_HIT = "Spell hit %", HASTE = "Haste %", EXPERTISE = "Expertise", DEFENSE = "Defense", DODGE = "Dodge %",
  PARRY = "Parry %", BLOCK = "Block %", BLOCK_VALUE = "Block value", ARMOR = "Armor", ARCANE_DAMAGE = "Arcane damage",
  FIRE_DAMAGE = "Fire damage", FROST_DAMAGE = "Frost damage", NATURE_DAMAGE = "Nature damage",
  SHADOW_DAMAGE = "Shadow damage", HOLY_DAMAGE = "Holy damage", MH_DPS = "Main-hand DPS", OH_DPS = "Off-hand DPS",
  RANGED_DPS = "Ranged DPS" }
HPI.WEIGHTS_MINE_WORDS = "your weights"
HPI.WEIGHTS_MAX = 1000
local IS_TOKEN = {}
for _, t in ipairs(HPI.WEIGHT_TOKENS) do IS_TOKEN[t] = true end

local function num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function round(x) return math.floor(x + 0.5) end
local function keyOf(class, spec) return tostring(class) .. ":" .. tostring(spec) end
HPI.WeightsKey = keyOf


function HPI.WeightsMineDB(db)
  db = db or HPI.db
  if type(db) ~= "table" then return nil end
  local m = db.weightsMine
  if type(m) ~= "table" or m.v ~= 1 then m = { v = 1, use = true, share = false }; db.weightsMine = m end
  if type(m.specs) ~= "table" then m.specs = {} end
  if type(m.applied) ~= "table" then m.applied = {} end
  if type(m.stash) ~= "table" then m.stash = {} end
  if m.use == nil then m.use = true end
  m.share = m.share == true
  return m
end


function HPI.WeightsClean(w)
  if type(w) ~= "table" then return nil end
  local out, n = {}, 0
  for k, v in pairs(w) do
    if IS_TOKEN[k] and num(v) and v > 0 then
      out[k] = math.min(v, HPI.WEIGHTS_MAX)
      n = n + 1
    end
  end
  return n > 0 and out or nil
end

local function mine(class, spec)
  local db = HPI.db
  local m = type(db) == "table" and db.weightsMine
  if type(m) ~= "table" or not m.use or type(m.specs) ~= "table" then return nil end
  local e = m.specs[keyOf(class, spec)]
  if type(e) ~= "table" or type(e.w) ~= "table" then return nil end
  return e
end


function HPI.WeightsMineFor(class, spec)
  if not (class and spec) then return nil end
  local e = mine(class, spec)
  if not e then return nil end
  return e.w, HPI.WEIGHTS_MINE_WORDS
end
function HPI.WeightsMineOn(class, spec) return mine(class, spec) ~= nil end

function HPI.WeightsMineAny()
  local m = type(HPI.db) == "table" and HPI.db.weightsMine
  if type(m) ~= "table" or not m.use or type(m.specs) ~= "table" then return false end
  for _, e in pairs(m.specs) do if type(e) == "table" and type(e.w) == "table" then return true end end
  return false
end

function HPI.WeightsMark(class, spec)
  if class and spec then return HPI.WeightsMineOn(class, spec) and " (your weights)" or "" end
  return HPI.WeightsMineAny() and " (your weights)" or ""
end

function HPI.WeightsCardMark(card)
  return (type(card) == "table" and card.words == HPI.WEIGHTS_MINE_WORDS) and " (your weights)" or ""
end


function HPI.WeightsSource(class, spec)
  local c = HPI.WEIGHTS and class and HPI.WEIGHTS[class]
  local row = c and spec and c[spec]
  if type(row) ~= "table" or type(row.w) ~= "table" then return nil end
  return row.w, row.src
end


local function hashOf(s)
  local h1, h2 = 5381, 52711
  for i = 1, #s do
    local b = s:byte(i)
    h1 = (h1 * 33 + b) % 4294967296
    h2 = (h2 * 31 + b * 7) % 4294967296
  end
  return string.format("%08x%08x", h1, h2)
end
local function canon(w)
  local parts = {}
  for _, t in ipairs(HPI.WEIGHT_TOKENS) do
    if num(w[t]) then parts[#parts + 1] = t .. "=" .. string.format("%.6g", w[t]) end
  end
  return table.concat(parts, ",")
end

local function specHash(m, key)
  local e = m and m.use and m.specs[key]
  if type(e) == "table" and type(e.w) == "table" then return "m:" .. hashOf(canon(e.w)):sub(1, 12) end
  return "src:" .. tostring(HPI.WEIGHTS_SOURCE_VERSION)
end
HPI.WeightsSpecHash = function(class, spec) return specHash(HPI.WeightsMineDB(), keyOf(class, spec)) end


local function versionOf(m)
  local keys = {}
  if m and m.use then
    for k, e in pairs(m.specs) do if type(e) == "table" and type(e.w) == "table" then keys[#keys + 1] = k end end
  end
  if not keys[1] then return HPI.WEIGHTS_SOURCE_VERSION, {} end
  table.sort(keys)
  local parts, applied = { tostring(HPI.WEIGHTS_SOURCE_VERSION) }, {}
  for _, k in ipairs(keys) do
    applied[k] = specHash(m, k)
    parts[#parts + 1] = k .. "=" .. applied[k]
  end
  return "m" .. hashOf(table.concat(parts, "|")):sub(1, 11), applied
end
HPI.WeightsVersionOf = versionOf


function HPI.WeightsMineInit(db)
  local m = HPI.WeightsMineDB(db)
  if not m then return nil end
  for k, e in pairs(m.specs) do
    local w = type(e) == "table" and HPI.WeightsClean(e.w)
    HPI.LevelForget()
    if w then e.w = w else m.specs[k] = nil end
  end
  local v, applied = versionOf(m)
  HPI.WEIGHTS_VERSION = v
  m.applied = applied
  return v
end


local STASH_KEEP = 4
local function trim(t)
  local keys = {}
  for k, e in pairs(t) do keys[#keys + 1] = { k = k, t = type(e) == "table" and e.at or 0 } end
  if #keys <= STASH_KEEP then return end
  table.sort(keys, function(a, b) return a.t > b.t end)
  for i = STASH_KEEP + 1, #keys do
    if not tostring(keys[i].k):find("^src:") then t[keys[i].k] = nil end
  end
end


local function rescore(card)
  local w, words = HPI.WeightsFor(card.class, card.spec)
  card.words = words
  card.points, card.raw, card.bis, card.scoreRaw = nil, nil, nil, nil
  if w and not card.partial and type(card.totals) == "table" then
    local sum = HPI.StatPointsRaw(card.totals, w) + HPI.StatPointsRaw(card.ss, w)
    local b = HPI.BisRaw and HPI.BisRaw(card.class, card.spec)
    card.raw, card.bis = round(sum), b and round(b) or nil
    card.scoreRaw = b and round(sum / b * 1000) or nil
    card.points = HPI.CapScore(card.scoreRaw)
  end
end
local function rescoreEnchants(card, insp)
  if not (HPI.EnchantBest and type(insp) == "table") then return end
  local ok, nb, d = pcall(HPI.EnchantBest, card.class, card.spec, insp)
  if not ok then return end
  local ed = {}
  for slot, e in pairs(d or {}) do
    if e.missing then ed[slot] = { m = true }
    elseif e.best == nil then ed[slot] = { i = e.id, u = true }
    else ed[slot] = { i = e.id, b = e.best and 0 or e.better } end
  end
  card.eb, card.ed = nb, ed
end

HPI.weightsSwitches = 0

function HPI.WeightsApply(db, opts)
  db = db or HPI.db
  opts = opts or {}
  local m = HPI.WeightsMineDB(db)
  if not m then return false end
  local old = HPI.WEIGHTS_VERSION
  local oldApplied = m.applied or {}
  local new, applied = versionOf(m)
  if new == old then m.applied = applied; return false end
  local srcHash = "src:" .. tostring(HPI.WEIGHTS_SOURCE_VERSION)
  local changed, n = {}, 0
  for k, h in pairs(oldApplied) do if applied[k] ~= h then changed[k] = { from = h, to = applied[k] or srcHash }; n = n + 1 end end
  for k, h in pairs(applied) do
    if not changed[k] and oldApplied[k] ~= h then changed[k] = { from = oldApplied[k] or srcHash, to = h }; n = n + 1 end
  end
  local now = opts.now or (HPI.Now and HPI.Now()) or 0
  HPI.WEIGHTS_VERSION = new
  m.applied = applied

  local r = db.records
  if type(r) == "table" and type(r.spec) == "table" then
    for k, c in pairs(changed) do
      local st = m.stash[k] or {}
      m.stash[k] = st
      local e = r.spec[k]
      local keep, park = {}, {}
      for _, x in ipairs(type(r.log) == "table" and r.log or {}) do
        if type(x) == "table" and x.kind == "points" and keyOf(x.class, x.spec) == k then park[#park + 1] = x
        else keep[#keep + 1] = x end
      end
      if type(r.log) == "table" then r.log = keep end
      st[c.from] = { points = type(e) == "table" and e.points or nil, log = park, at = now }
      if type(e) == "table" then e.points = nil end
      local back = st[c.to]
      if type(back) == "table" then
        if back.points then
          r.spec[k] = type(r.spec[k]) == "table" and r.spec[k] or {}
          r.spec[k].points = back.points
        end
        if type(r.log) == "table" then
          for _, x in ipairs(back.log or {}) do r.log[#r.log + 1] = x end
          table.sort(r.log, function(a, b) return (tonumber(a.t) or 0) < (tonumber(b.t) or 0) end)
        end
        st[c.to] = nil
      end
      trim(st)
    end
    r.wv = new
    r.seeded = false
  end

  for _, p in pairs(type(db.players) == "table" and db.players or {}) do
    if type(p) == "table" then
      local c = p.pts
      if type(c) == "table" and c.wv == old then
        if changed[keyOf(c.class, c.spec)] then rescore(c); rescoreEnchants(c, p.inspect) end
        c.wv = new
      end
      if type(p.best) == "table" then
        for spec, b in pairs(p.best) do
          if type(b) == "table" and b.wv == old then
            local c2 = changed[keyOf(p.class, spec)]
            if c2 then
              b.alt = type(b.alt) == "table" and b.alt or {}
              b.alt[c2.from] = { points = b.points, t = b.t, at = now }
              local a = b.alt[c2.to]
              b.points, b.t = a and a.points or nil, a and a.t or nil
              b.alt[c2.to] = nil
              trim(b.alt)
              if next(b.alt) == nil then b.alt = nil end
            end
            b.wv = new
          end
        end
      end
    end
  end
  HPI.weightsSwitches = HPI.weightsSwitches + 1
  if HPI.RecordsChanged then HPI.RecordsChanged() end
  if HPI.PlateCardsChanged then HPI.PlateCardsChanged() end

  local idx = HPI.RecIdx
  if type(idx) == "table" then idx.spec, idx.class, idx.classN = {}, {}, {} end
  if HPI.OwnCard then pcall(HPI.OwnCard, true) end
  if not opts.noSeed then HPI.WeightsReseed() end
  if HPI.WeightsChanged then pcall(HPI.WeightsChanged) end
  return true, n
end


function HPI.WeightsReseed()
  if not HPI.StartSeed then return false end
  if HPI.recState and HPI.recState.seeding then
    if HPI.After then HPI.After(2, HPI.WeightsReseed, "WeightsEdit:reseed") end
    return false
  end
  pcall(HPI.StartSeed)
  return true
end



function HPI.WeightsSave(class, spec, w, now)
  if not (class and spec and HPI.WeightsSource(class, spec)) then return nil, "no weights for that spec" end
  local m = HPI.WeightsMineDB()
  if not m then return nil, "not loaded yet" end
  local clean = HPI.WeightsClean(w)
  if not clean then return nil, "every weight is 0: give at least one stat a weight" end
  m.specs[keyOf(class, spec)] = { w = clean, t = now or (HPI.Now and HPI.Now()) or 0,
    from = HPI.WEIGHTS_SOURCE_VERSION }
  m.use = true
  HPI.WeightsApply(HPI.db, { now = now })
  return true
end
function HPI.WeightsReset(class, spec)
  local m = HPI.WeightsMineDB()
  if not m then return false end
  local k = keyOf(class, spec)
  if not m.specs[k] then return false end
  m.specs[k] = nil
  HPI.WeightsApply(HPI.db)
  return true
end
function HPI.WeightsUseMine(on)
  local m = HPI.WeightsMineDB()
  if not m then return false end
  m.use = on == true
  HPI.WeightsApply(HPI.db)
  return true
end
function HPI.WeightsShareOn(on)
  local m = HPI.WeightsMineDB()
  if not m then return false end
  m.share = on == true
  return true
end
function HPI.WeightsSaved(class, spec)
  local m = HPI.WeightsMineDB()
  local e = m and m.specs[keyOf(class, spec)]
  return type(e) == "table" and e or nil
end


function HPI.WeightsCode(class, spec)
  local m = HPI.WeightsMineDB()
  if not (m and m.share) then return nil, "Share my weights is off" end
  local e = m.specs[keyOf(class, spec)]
  if type(e) ~= "table" then return nil, "no saved weights for this spec" end
  return "RSW1 " .. class .. " " .. spec:gsub(" ", "_") .. " " .. canon(e.w)
end

function HPI.WeightsDecode(code)
  if type(code) ~= "string" then return nil, "not a weights code" end
  local class, spec, body = code:match("^%s*RSW1%s+([A-Z]+)%s+(%S+)%s+(%S+)%s*$")
  if not class then return nil, "not a weights code" end
  spec = spec:gsub("_", " ")
  if not HPI.WeightsSource(class, spec) then return nil, "no such spec" end
  local w = {}
  for t, v in body:gmatch("([A-Z_]+)=([%d%.eE%+%-]+)") do w[t] = tonumber(v) end
  w = HPI.WeightsClean(w)
  if not w then return nil, "no weights in the code" end
  return class, spec, w
end


local function trimNum(v, places)
  local s = string.format("%." .. (places or 3) .. "f", v):gsub("0+$", ""):gsub("%.$", "")
  if s == "-0" then s = "0" end
  return s
end
HPI.WeightsNum = trimNum
local function signed(v, places)
  local s = trimNum(v, places)
  return (v > 0 and s ~= "0" and "+" or "") .. s
end
local function commas(n) return HPI.Thousands and HPI.Thousands(n) or tostring(n) end



local fits = setmetatable({}, { __mode = "k" })
function HPI.WeightsEvidenceOf(class, spec)
  local s = E and E.specs and E.specs[class]
  local ev = s and s[spec]
  local c = HPI.WEIGHTS and HPI.WEIGHTS[class]
  local row = c and c[spec]
  if not (ev and type(row) == "table" and type(row.w) == "table") then return nil end
  local f = fits[row]
  if f == nil or f.w ~= row.w then
    local ok = ev.src == row.src
    for tok, v in pairs(row.w) do
      local e = ev.stats and ev.stats[tok]
      if not HPI.SimToken(tok) and not (e and e.n == v) then ok = false end
    end
    f = { w = row.w, ok = ok }
    fits[row] = f
  end
  return f.ok and ev or nil
end

function HPI.WeightsEvidenceCurrent()
  return E ~= nil and E.weights_version == HPI.WEIGHTS_SOURCE_VERSION
end

local UNIT = { point = "", rating = " per rating point", pct = " per 1%" }
local function sureOf(ev, e)
  if not e then return "no evidence" end
  if e.say == "zero" then
    return ev.kind == "scale" and "Pawn gives 0" or (ev.kind == "preset" and "preset gives 0" or "sim: no gain")
  elseif e.say == "negative" then return ev.kind == "scale" and "Pawn gives less than 0, used as 0" or
      "sim: less than 0, used as 0"
  elseif e.say == "not simmed" then return "not simmed"
  elseif e.say == "ignored" then return "Pawn ignores it" end
  if ev.kind == "run" then
    if num(e.nse) then
      return "sim, " .. commas(ev.iters or 0) .. " runs, +-" .. trimNum(e.nse, e.nse < 0.01 and 4 or 2) ..
        (e.two == false and ", lowered only" or "")
    end
    return "sim, no error recorded"
  elseif ev.kind == "preset" then return "wowsims preset, no error given"
  elseif ev.kind == "scale" then return "published scale, no error given" end
  return "no evidence"
end

local function checkOf(e)
  local c = e and e.chk
  if type(c) ~= "table" then return nil end
  local function one(word, p, places)
    if type(p) ~= "table" or not num(p[1]) then return nil end
    return word .. " " .. signed(p[1], places) .. " +-" .. trimNum(p[2] or 0, places + 1)
  end
  local bits = {}
  for _, b in ipairs({ one("threat", c.tps, 3), one("dmg taken", c.dtps, 3), one("TMI", c.tmi, 4) }) do bits[#bits + 1] = b end
  return "sim per point: " .. table.concat(bits, ", ")
end


function HPI.WeightsEvidenceHead(class, spec)
  local ev = HPI.WeightsEvidenceOf(class, spec)
  local _, src = HPI.WeightsSource(class, spec)
  local out = { lines = {} }
  if not ev then
    out.source = src and ((HPI.WEIGHT_SOURCE_WORDS or {})[src] or src) or "none"
    out.sure = "no evidence for these weights"
    out.lines[1] = "No evidence was made for the weights this spec has now."
    return out
  end
  out.source, out.sure, out.kind = ev.source, ev.sure, ev.kind
  local L = out.lines
  if ev.kind == "run" or ev.kind == "preset" then
    L[#L + 1] = "Gear: " .. tostring(ev.gear) .. ". Fight: " .. tostring(ev.fight) .. "."
    L[#L + 1] = (ev.kind == "run" and "Simmed " or "Checked ") .. tostring(ev.date) .. " on a local machine: " ..
      commas(ev.iters or 0) .. " runs a stat, seed " .. tostring(ev.seed) .. ", wowsimcli rev " .. tostring(ev.rev) ..
      (ev.talents and (", talents " .. ev.talents) or "") .. "."
  elseif ev.where then
    L[#L + 1] = "From " .. ev.where .. "."
  end
  L[#L + 1] = tostring(ev.method or "")
  local dropped = {}
  for k, v in pairs(ev.dropped or {}) do dropped[#dropped + 1] = type(v) == "string" and v or (k .. " " .. trimNum(v)) end
  table.sort(dropped)
  if dropped[1] then L[#L + 1] = "In the source but not used (" .. HPI.BRAND .. " has no such stat): " .. table.concat(dropped, ", ") .. "." end
  if not HPI.WeightsEvidenceCurrent() then L[#L + 1] = "Warning: this evidence was made for older weights." end
  return out
end



function HPI.WeightsEvidenceRows(class, spec)
  local src = HPI.WeightsSource(class, spec) or {}
  local saved = HPI.WeightsSaved(class, spec)
  local on = HPI.WeightsMineOn(class, spec)
  local ev = HPI.WeightsEvidenceOf(class, spec) or { stats = {} }
  local rows = {}
  for i, t in ipairs(HPI.WEIGHT_TOKENS) do
    local e = ev.stats and ev.stats[t]
    local r = { tok = t, name = HPI.WEIGHT_NAMES[t] or t, n = src[t], mine = saved and saved.w[t] or nil,
      has = e ~= nil, sure = sureOf(ev, e), check = checkOf(e), order = i }
    if saved and not r.mine then r.mine = 0 end
    r.active = on and (r.mine or 0) or (r.n or 0)
    if e and num(e.raw) then
      r.raw = e.raw
      r.rawText = trimNum(e.raw, 5) .. (UNIT[e.u] or "")
    end
    if e and e.note then r.sure = r.sure .. " (" .. e.note .. ")" end
    rows[#rows + 1] = r
  end
  local function rank(r) if (r.n or 0) > 0 then return 0 elseif r.has then return 1 else return 2 end end
  table.sort(rows, function(a, b)
    local ra, rb = rank(a), rank(b)
    if ra ~= rb then return ra < rb end
    return a.order < b.order
  end)
  return rows
end


function HPI.WeightsSourceLine(class, spec)
  local label = HPI.SpecLabel and HPI.SpecLabel(class, spec) or tostring(spec)
  local head = HPI.WeightsEvidenceHead(class, spec)
  local saved = HPI.WeightsSaved(class, spec)
  if HPI.WeightsMineOn(class, spec) then
    local when = saved and num(saved.t) and saved.t > 0 and HPI.AgeText and HPI.Now and
      (", saved " .. HPI.AgeText(HPI.Now() - saved.t) .. " ago") or ""
    return "Weights for " .. label .. ": your weights" .. when .. " (source: " .. tostring(head.source) .. ", " ..
      tostring(head.sure) .. ")"
  end
  if not HPI.WeightsSource(class, spec) then return "Weights for " .. label .. ": none yet" end
  return "Weights for " .. label .. ": " .. tostring(head.source) .. " (" .. tostring(head.sure) .. ")"
end


function HPI.WeightsTableLines(class, spec)
  local out = { HPI.WeightsSourceLine(class, spec) }
  for _, l in ipairs(HPI.WeightsEvidenceHead(class, spec).lines) do out[#out + 1] = "  " .. l end
  for _, r in ipairs(HPI.WeightsEvidenceRows(class, spec)) do
    out[#out + 1] = string.format("  %-20s %8s  %-26s %s%s", r.name, r.n and trimNum(r.n) or "0",
      r.rawText or "-", r.sure, r.check and ("; " .. r.check) or "")
  end
  return out
end


function HPI.WeightsFindSpec(text)
  text = tostring(text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then return nil end
  local best
  for class, specs in pairs(HPI.WEIGHTS or {}) do
    for spec in pairs(specs) do
      local label = (HPI.SpecLabel and HPI.SpecLabel(class, spec) or spec):lower()
      local full = (spec .. " " .. class):lower()
      if text == label or text == full or text == spec:lower() .. " " .. class:lower() then return class, spec end
      if not best and (label:find(text, 1, true) or full:find(text, 1, true)) then best = { class, spec } end
    end
  end
  if best then return best[1], best[2] end
  return nil
end
