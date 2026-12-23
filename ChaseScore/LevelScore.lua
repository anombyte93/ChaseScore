









local ADDON, HPI = ...


HPI.LEVEL_BIS = { wv = "c5b152361223",
  ["DRUID:Balance"] = { 275.7, 422.4, 602.7, 929.5, 1258.4 },
  ["DRUID:Bear"] = { 302.6, 447.5, 559.5, 754.8, 861.0 },
  ["DRUID:Feral Combat"] = { 233.0, 341.4, 455.7, 587.1, 721.2 },
  ["DRUID:Restoration"] = { 340.9, 574.9, 760.0, 1118.1, 1441.0 },
  ["HUNTER:Beast Mastery"] = { 267.5, 419.0, 538.8, 670.8, 896.6 },
  ["HUNTER:Marksmanship"] = { 277.1, 438.5, 560.7, 697.8, 931.3 },
  ["HUNTER:Survival"] = { 344.5, 541.7, 703.8, 866.2, 1145.4 },
  ["MAGE:Arcane"] = { 284.8, 438.1, 609.8, 859.4, 1123.0 },
  ["MAGE:Fire"] = { 356.8, 565.4, 784.4, 1152.3, 1513.5 },
  ["MAGE:Frost"] = { 347.8, 557.1, 768.4, 1109.8, 1416.0 },
  ["PALADIN:Holy"] = { 163.9, 256.1, 411.3, 479.0, 663.7 },
  ["PALADIN:Protection"] = { 270.6, 402.5, 550.9, 727.8, 841.7 },
  ["PALADIN:Retribution"] = { 259.2, 391.3, 513.9, 699.5, 884.2 },
  ["PRIEST:Discipline"] = { 217.8, 369.1, 495.9, 730.9, 940.0 },
  ["PRIEST:Holy"] = { 200.6, 344.9, 460.6, 674.6, 872.4 },
  ["PRIEST:Shadow Magic"] = { 243.1, 397.7, 540.8, 749.5, 975.6 },
  ["ROGUE:Assassination"] = { 320.1, 501.3, 671.9, 830.9, 1015.0 },
  ["ROGUE:Combat"] = { 323.0, 504.5, 668.1, 840.2, 1080.7 },
  ["ROGUE:Subtlety"] = { 323.0, 504.5, 668.1, 840.2, 1080.7 },
  ["SHAMAN:Elemental Combat"] = { 275.0, 450.5, 746.2, 914.1, 1179.7 },
  ["SHAMAN:Enhancement"] = { 258.1, 420.1, 529.1, 665.6, 874.8 },
  ["SHAMAN:Restoration"] = { 235.0, 421.3, 610.4, 758.8, 962.7 },
  ["WARLOCK:Affliction"] = { 275.4, 428.8, 727.1, 880.3, 1082.3 },
  ["WARLOCK:Demonology"] = { 268.8, 426.6, 702.2, 859.2, 1067.7 },
  ["WARLOCK:Destruction"] = { 268.8, 423.6, 702.2, 859.2, 1067.7 },
  ["WARRIOR:Arms"] = { 286.2, 486.6, 624.9, 818.0, 1062.1 },
  ["WARRIOR:Fury"] = { 230.3, 385.3, 485.2, 630.7, 825.2 },
  ["WARRIOR:Protection"] = { 252.7, 397.5, 516.3, 714.6, 926.3 },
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
