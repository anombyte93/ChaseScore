









local ADDON, HPI = ...


HPI.LEVEL_BIS = { wv = "edaa21374eae",
  ["DRUID:Balance"] = { 589.5, 923.9, 1391.3, 2250.8, 2974.0 },
  ["DRUID:Bear"] = { 245.1, 358.1, 448.4, 651.7, 777.1 },
  ["DRUID:Feral Combat"] = { 205.1, 318.1, 415.9, 563.4, 723.3 },
  ["DRUID:Restoration"] = { 207.5, 328.7, 432.4, 609.7, 787.9 },
  ["HUNTER:Beast Mastery"] = { 153.1, 247.4, 344.8, 481.6, 585.3 },
  ["HUNTER:Marksmanship"] = { 146.9, 237.8, 334.8, 465.4, 574.9 },
  ["HUNTER:Survival"] = { 233.3, 359.4, 445.7, 577.7, 727.8 },
  ["MAGE:Arcane"] = { 182.2, 303.8, 402.9, 608.8, 801.5 },
  ["MAGE:Fire"] = { 234.9, 401.0, 549.5, 854.9, 1132.7 },
  ["MAGE:Frost"] = { 607.7, 1044.1, 1462.1, 2291.0, 2970.5 },
  ["PALADIN:Holy"] = { 149.4, 234.0, 368.3, 457.7, 603.4 },
  ["PALADIN:Protection"] = { 259.5, 389.9, 552.1, 785.5, 939.5 },
  ["PALADIN:Retribution"] = { 268.5, 407.1, 578.4, 867.9, 1020.0 },
  ["PRIEST:Discipline"] = { 142.0, 227.0, 298.9, 444.6, 560.7 },
  ["PRIEST:Holy"] = { 199.7, 335.1, 455.5, 683.6, 842.4 },
  ["PRIEST:Shadow Magic"] = { 528.1, 860.7, 1216.4, 1909.2, 2385.3 },
  ["ROGUE:Assassination"] = { 195.4, 299.8, 379.7, 550.4, 708.2 },
  ["ROGUE:Combat"] = { 318.4, 484.3, 623.6, 879.8, 1085.5 },
  ["ROGUE:Subtlety"] = { 264.8, 403.0, 517.8, 742.5, 914.7 },
  ["SHAMAN:Elemental Combat"] = { 582.8, 987.8, 1820.2, 2391.5, 3109.3 },
  ["SHAMAN:Enhancement"] = { 288.5, 479.5, 682.6, 962.3, 1096.8 },
  ["SHAMAN:Restoration"] = { 300.2, 513.6, 726.1, 919.3, 1114.5 },
  ["WARLOCK:Affliction"] = { 623.3, 998.7, 1834.5, 2486.3, 2776.2 },
  ["WARLOCK:Demonology"] = { 305.0, 473.7, 854.3, 1106.4, 1329.5 },
  ["WARLOCK:Destruction"] = { 413.8, 662.9, 1092.4, 1450.9, 1836.1 },
  ["WARRIOR:Arms"] = { 282.8, 481.2, 619.1, 835.8, 1084.8 },
  ["WARRIOR:Fury"] = { 241.8, 539.9, 709.6, 924.4, 1234.6 },
  ["WARRIOR:Protection"] = { 265.0, 399.4, 527.1, 750.4, 932.6 },
}


local MAX, BANDS = 60, { 60, 50, 40, 30, 20, 10 }
HPI.LEVEL_BANDS = BANDS
local function num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function round(x) return math.floor(x + 0.5) end

function HPI.LevelBand(level)
  if not num(level) or level >= MAX then return MAX end
  return math.max(10, math.floor(level / 10) * 10)
end
local WORDS = { [50] = "levels 50 to 59", [40] = "levels 40 to 49", [30] = "levels 30 to 39", [20] = "levels 20 to 29", [10] = "levels under 20" }
function HPI.BandWords(level) return WORDS[HPI.LevelBand(level)] end
function HPI.LevelWords(level) return HPI.LevelBand(level) < MAX and " for level " .. math.floor(level) or "" end


local function setOf(class, spec)
  local B = HPI.BiS
  if class == "DRUID" and spec == "Bear" then return HPI.ROLE_BEAR_WEIGHTS, B and B.lists and B.lists["druid/tank"] end
  local sp = B and B.specs and B.specs[class] and B.specs[class][spec]
  return HPI.WeightsFor(class, spec), sp and B.lists and B.lists[sp.slug]
end
local function bis60(class, spec)
  if class == "DRUID" and spec == "Bear" then return HPI.RoleBearBisRaw and HPI.RoleBearBisRaw() end
  return HPI.BisRaw(class, spec)
end

function HPI.LevelTiers(class, spec)
  local w, lists = setOf(class, spec)
  if not (w and type(lists) == "table") then return nil end
  local out = {}
  for i, l in ipairs({ 20, 30, 40, 50, 60 }) do
    if type(lists[l]) ~= "table" or type(lists[l].slots) ~= "table" then return nil end
    out[i] = HPI.KitRaw(HPI.KitFrom(class, lists[l], w, true), w)
    if not out[i] then return nil end
  end
  return out
end

local cache = {}
local function entry(class, spec)
  local c = cache[class]
  if not c then c = {}; cache[class] = c end
  local w = setOf(class, spec)
  local e = c[spec]
  if e and e.w == w and e.wv == HPI.WEIGHTS_VERSION then return e end
  e = { w = w, wv = HPI.WEIGHTS_VERSION, tiers = false }
  local mine = spec ~= "Bear" and HPI.WeightsMineFor and HPI.WeightsMineFor(class, spec)
  if w then
    local G = HPI.LEVEL_BIS
    e.tiers = not mine and G and G.wv == HPI.WEIGHTS_VERSION and G[class .. ":" .. spec] or HPI.LevelTiers(class, spec) or false
    e.top = bis60(class, spec)
  end
  c[spec] = e
  return e
end
function HPI.LevelForget() cache = {} end


function HPI.LevelScale(class, spec, level)
  if not num(level) or level >= MAX or class == nil or spec == nil then return 1 end
  level = math.floor(level)
  local e = entry(class, spec)
  if e[level] then return e[level] end
  local s, t = 1, e.tiers
  if t and num(e.top) then
    local best
    if level < 20 then best = t[1] * math.max(level, 10) / 20
    else
      local i = math.floor(level / 10) - 1
      best = t[i] + (t[i + 1] - t[i]) * (level % 10) / 10
    end
    if best > 0 then s = math.max(1, e.top / best) end
  end
  e[level] = s
  return s
end
function HPI.LevelValue(raw, class, spec, level)
  if not num(raw) then return nil end
  local s = HPI.LevelScale(class, spec, level)
  return s == 1 and raw or round(raw * s)
end

function HPI.BisRawFor(class, spec, level)
  local b = HPI.BisRaw(class, spec)
  return b and b / HPI.LevelScale(class, spec, level) or nil
end

local kits = {}
function HPI.BisKitFor(class, spec, level)
  if HPI.LevelBand(level) == MAX then return HPI.BisKit(class, spec) end
  local w, lists = setOf(class, spec)
  local l = math.max(20, HPI.LevelBand(level))
  if not (w and type(lists) == "table" and type(lists[l]) == "table") then return HPI.BisKit(class, spec) end
  local k = tostring(class) .. ":" .. tostring(spec) .. ":" .. l
  if not (kits[k] and kits[k].w == w) then kits[k] = { w = w, kit = HPI.KitFrom(class, lists[l], w, true) } end
  return kits[k].kit
end

local function levelOf(card, level) if num(level) then return level end return num(card.lv) and card.lv or nil end
function HPI.ShowCardRaw(card, level)
  if type(card) ~= "table" then return nil end
  return HPI.LevelValue(HPI.ScoreRaw(card), card.class, card.spec, levelOf(card, level))
end
function HPI.ShowCard(card, level)
  if type(card) ~= "table" then return nil end
  if HPI.LevelScale(card.class, card.spec, levelOf(card, level)) == 1 then return HPI.CapScore(card.points) end
  return HPI.CapScore(HPI.ShowCardRaw(card, level))
end


function HPI.LevelRow(r, spec)
  local l, raw = r.level, r.scoreRaw
  if not l or l >= MAX then r.band, r.rankRaw = MAX, raw; return r end
  r.band = l >= 10 and l - l % 10 or 10
  if raw then
    local c = cache[r.class]
    local e = c and c[spec or r.spec]
    local s = e and e.wv == HPI.WEIGHTS_VERSION and e[l] or HPI.LevelScale(r.class, spec or r.spec, l)
    r.rankRaw = s == 1 and raw or round(raw * s)
  else r.rankRaw = nil end
  return r
end


local names = {}
function HPI.RankSpec(spec, level)
  local b = HPI.LevelBand(level)
  if b == MAX or spec == nil then return spec end
  local n = names[spec]
  if not n then n = {}; names[spec] = n end
  if not n[b] then n[b] = spec .. "\1" .. b end
  return n[b]
end
local function keyFor(class, spec, band) return tostring(class) .. ":" .. tostring(HPI.RankSpec(spec, band)) end
function HPI.IndexHas(idx, class, spec, id, alt)
  for _, b in ipairs(BANDS) do
    local l = idx.spec[keyFor(class, spec, b)]
    if l and ((id and l.by[id]) or (alt and l.by[alt])) then return true end
  end
  return false
end

function HPI.IndexPutLevel(idx, class, spec, id, v, level)
  if not (idx and class and spec and id and num(v)) then return end
  local mine = HPI.LevelBand(level)
  for _, b in ipairs(BANDS) do
    local l = b ~= mine and idx.spec[keyFor(class, spec, b)]
    local old = l and l.by[id]
    if old then
      for i = HPI.PctCountAbove(l.arr, old) + 1, #l.arr do if l.arr[i] == old then table.remove(l.arr, i); break end end
      l.by[id] = nil
      if HPI.IndexChanged then HPI.IndexChanged(idx) end
    end
  end
  HPI.IndexPut(idx, class, HPI.RankSpec(spec, level), id, HPI.LevelValue(v, class, spec, level))
end
function HPI.RankInLevel(idx, class, spec, id, v, alt, level)
  return HPI.RankIn(idx, class, HPI.RankSpec(spec, level), id, HPI.LevelValue(v, class, spec, level), alt)
end
