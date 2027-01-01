















local ADDON, HPI = ...

if not HPI.IsForever() then return end

local SH = { W = 690, H = 520, HEAD = 64, PVP_H = 24, SLOT = 37, STEP = 41, TOP = 6, LEFT_X = 12, MODEL_X = 56,
  MODEL_W = 262, RIGHT_X = 322, STATS_X = 368, STATS_W = 310, TAB_H = 24, SNAP_Y = -384, SNAP_W = 64, SNAP_GAP = 3,
  SNAP_MAX = 9, OUTFIT_W = 64, OUTFIT_MAX = 3, ROW_H = 17, HEAD_H = 20, ICON = 128, CHART_W = 290, CHART_H = 44,
  CHANGES = 3, LEVELS = 6, LEVEL_NEAR = 2 * 86400 }



HPI.SHEET = SH

SH.BASE_H = SH.H
SH.STRIP_GAP = 4
SH.LEFT = { 1, 2, 3, 15, 5, 4, 19, 9 }
SH.RIGHT = { 10, 6, 7, 8, 11, 12, 13, 14 }
SH.BOTTOM = { 16, 17, 18 }
SH.MODEL_H = 8 * SH.STEP - (SH.STEP - SH.SLOT)
SH.BOTTOM_Y = -(SH.TOP + 8 * SH.STEP) - 2
SH.BOTTOM_X = SH.MODEL_X + math.floor(SH.MODEL_W / 2) - math.floor((3 * SH.SLOT + 2 * 8) / 2)
SH.STATS_H = SH.MODEL_H + SH.STEP + 3 - SH.TAB_H



SH.INNER = { { "gear", "Gear", 40 }, { "over", "Over time", 60 }, { "talents", "Talents", 50 }, { "notes", "Notes", 44 },
  { "specs", "Collection", 70 },
  { "why", "Why", 34 } }




SH.GENERAL = { { key = "ilvl", label = "Item level" }, { key = "points", label = HPI.BRAND },
  { key = "ench", label = "Enchanted" } }
SH.SECTION = { primary = "Primary Attributes", spell = "Spell", melee = "Melee and ranged", def = "Defenses",
  res = "Resistances" }
SH.CASTER = { MAGE = true, PRIEST = true, WARLOCK = true }
SH.CASTER_SPEC = { Balance = true, Restoration = true, Elemental = true, Holy = true }
SH.WHEEL = 3

SH.SLOTS = {
  [1] = { "HeadSlot", "Head", "Head" }, [2] = { "NeckSlot", "Neck", "Neck" },
  [3] = { "ShoulderSlot", "Shoulder", "Shoulder" }, [4] = { "ShirtSlot", "Shirt", "Shirt" },
  [5] = { "ChestSlot", "Chest", "Chest" }, [6] = { "WaistSlot", "Waist", "Waist" }, [7] = { "LegsSlot", "Legs", "Legs" },
  [8] = { "FeetSlot", "Feet", "Feet" }, [9] = { "WristSlot", "Wrists", "Wrist" }, [10] = { "HandsSlot", "Hands", "Hands" },
  [11] = { "Finger0Slot", "Finger", "Finger" }, [12] = { "Finger1Slot", "Finger", "Finger" },
  [13] = { "Trinket0Slot", "Trinket", "Trinket" }, [14] = { "Trinket1Slot", "Trinket", "Trinket" },
  [15] = { "BackSlot", "Chest", "Back" }, [16] = { "MainHandSlot", "MainHand", "Main hand" },
  [17] = { "SecondaryHandSlot", "SecondaryHand", "Off hand" }, [18] = { "RangedSlot", "Ranged", "Ranged" },
  [19] = { "TabardSlot", "Tabard", "Tabard" },
}
SH.QUALITY = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000",
  [6] = "e6cc80", [7] = "00ccff" }
SH.RACE_ID = { Human = 1, Orc = 2, Dwarf = 3, NightElf = 4, Scourge = 5, Undead = 5, Tauren = 6, Gnome = 7, Troll = 8,
  Goblin = 9, BloodElf = 10, Draenei = 11 }

local DRESS = { 1, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 18, 17, 16 }
local BASE_ENCH = { [5] = true, [8] = true, [9] = true, [10] = true, [15] = true, [16] = true }
local SIGHT = { "target", "mouseover", "focus", "party1", "party2", "party3", "party4" }
for i = 1, 40 do SIGHT[#SIGHT + 1] = "raid" .. i end

for i = 1, 40 do SIGHT[#SIGHT + 1] = "nameplate" .. i end

local B = HPI.BOARD or {}
local HEXES = B.HEX or { GOLD = "ffd100", WHITE = "e8e8e8", GREY = "8a8a90", GREEN = "40c040", RED = "ff4040" }
local GOLD, WHITE, GREY, GREEN, RED = HEXES.GOLD, HEXES.WHITE, HEXES.GREY, HEXES.GREEN, HEXES.RED
local PANEL = B.PANEL or { 0.045, 0.038, 0.03, 0.96 }
local EDGE = B.EDGE or { 0.62, 0.5, 0.22, 1 }
local BAND = B.BAND or { 0.13, 0.1, 0.045, 1 }
local LINE = B.LINE or { 0.45, 0.36, 0.16, 0.9 }

local function plainNum(v) return type(v) == "number" and v == v end
local function hex(text, h) return "|cff" .. h .. tostring(text) .. "|r" end
local function rgb(h) return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 end
local function has(obj, name)
  local ok, v = pcall(function() return obj[name] end)
  return ok and type(v) == "function"
end


local function snapLabel(t)
  if HPI.DayText then
    local ok, s = pcall(HPI.DayText, t)
    if ok and type(s) == "string" then return s end
  end
  local d = date or (os and os.date)
  if type(d) ~= "function" or not plainNum(t) then return "?" end
  local ok, s = pcall(d, "%d %b", t)
  if not ok or type(s) ~= "string" then return "?" end
  return (s:gsub("^0", ""))
end
HPI.SheetSnapLabel = snapLabel






local function plainLevel(v) return plainNum(v) and v >= 1 and v <= 100 and v == math.floor(v) and v or nil end
function HPI.SheetLevelNear(db, key, t, window)
  if not plainNum(t) then return nil end
  window = window or SH.LEVEL_NEAR
  local best, bestDt
  local function try(tt, lv)
    lv = plainLevel(lv)
    if not lv or not plainNum(tt) then return end
    local dt = math.abs(tt - t)
    if dt <= window and (not bestDt or dt < bestDt) then best, bestDt = lv, dt end
  end
  for _, s in ipairs(HPI.SnapSeries and HPI.SnapSeries(db, key) or {}) do try(s.t, s.level) end
  local p = type(db) == "table" and type(db.players) == "table" and db.players[key] or nil
  if type(p) == "table" then
    if type(p.inspect) == "table" then try(p.inspect.t, p.inspect.level) end
    for _, r in ipairs(type(p.seen) == "table" and p.seen or {}) do if type(r) == "table" then try(r.t, r.level) end end
  end
  local ol = type(db) == "table" and type(db.outfits) == "table" and db.outfits[key]
  for _, o in ipairs(type(ol) == "table" and ol or {}) do if type(o) == "table" then try(o.last, o.level) end end
  return best, bestDt
end

function HPI.SheetLevelOf(db, key, t, stored)
  local lv = plainLevel(stored)
  if lv then return lv, "stored" end
  local near, dt = HPI.SheetLevelNear(db, key, t)
  if near then return near, "near", dt end
  return nil
end
function HPI.SheetLevelTag(level) return plainLevel(level) and (" L" .. level) or " L?" end
local function dayTime(t)
  local d = date or (os and os.date)
  if type(d) ~= "function" or not plainNum(t) then return snapLabel(t) end
  local ok, s = pcall(d, "%d %b %H:%M", t)
  if not ok or type(s) ~= "string" then return snapLabel(t) end
  return (s:gsub("^0", ""))
end
HPI.SheetDayTime = dayTime

function HPI.SheetLevelTip(level, how, t, dt)
  local seen = plainNum(t) and t > 0 and (", seen " .. dayTime(t)) or ""
  if not plainLevel(level) then return "Level not recorded for this gear" .. seen end
  local s = "Level " .. level .. " in this gear" .. seen
  if how == "near" and plainNum(dt) then
    local h = math.floor(dt / 3600 + 0.5)
    s = s .. " (from a record " .. (dt < 3600 and "under an hour" or (h .. " h")) .. " apart)"
  end
  return s
end

function HPI.SheetLevelList(db, key, n)
  local series = HPI.SnapSeries and HPI.SnapSeries(db, key) or {}
  local out = {}
  for i = math.max(1, #series - (n or SH.LEVELS) + 1), #series do
    local s = series[i]
    local lv = HPI.SheetLevelOf(db, key, s.t, s.level)
    out[#out + 1] = snapLabel(s.t) .. HPI.SheetLevelTag(lv)
  end
  return out
end


local SPEC_SHORT = { Protection = "Prot", Retribution = "Ret", Restoration = "Resto", ["Beast Mastery"] = "BM",
  BeastMastery = "BM", Marksmanship = "MM", Survival = "Surv", Assassination = "Assa", Subtlety = "Sub", Combat = "Combat",
  Elemental = "Ele", Enhancement = "Enh", Affliction = "Aff", Demonology = "Demo", Destruction = "Destro",
  Discipline = "Disc", Shadow = "Shadow", Balance = "Bal", Feral = "Feral", Arcane = "Arc", Frost = "Frost", Fire = "Fire",
  Holy = "Holy", Arms = "Arms", Fury = "Fury" }
function HPI.SheetSpecShort(spec)
  if type(spec) ~= "string" or spec == "" then return "?" end
  return SPEC_SHORT[spec] or spec:sub(1, 5)
end

function HPI.SheetSnapsAll() return type(HPI.db) == "table" and HPI.db.snapsAll == true end
function HPI.SheetSetSnapsAll(on) if type(HPI.db) == "table" then HPI.db.snapsAll = on and true or nil end end




function HPI.SheetSnapButtons(list, opts)
  local marks = type(list) == "table" and type(list.marks) == "table" and list.marks or {}
  local cur = type(list) == "table" and type(list.cur) == "table" and list.cur or nil
  if type(opts) == "table" and opts.own and not opts.all and HPI.SnapBest then
    local nowSpec = cur and cur.spec or nil
    local out = { { label = "Now", index = 0, title = "Gear now" .. (nowSpec and (", " .. tostring(nowSpec)) or "") } }
    local used, specSeen = {}, {}
    if nowSpec then specSeen[nowSpec] = true end
    for i = #marks, 1, -1 do
      local m = marks[i]
      if type(m) == "table" and type(m.spec) == "string" and not m.guessed and not specSeen[m.spec] and
        not (cur and (m == cur or m.t == cur.t)) and #out < SH.SNAP_MAX then
        specSeen[m.spec] = true
        used[i] = true
        out[#out + 1] = { label = HPI.SheetSpecShort(m.spec), index = i, snap = m,
          title = "Your " .. m.spec .. " gear, " .. snapLabel(m.t) }
      end
    end
    local best = HPI.SnapBest(marks)
    for i = #marks, 1, -1 do
      local m = marks[i]
      if best[i] and not used[i] and type(m) == "table" and not (cur and (m == cur or m.t == cur.t)) and #out < SH.SNAP_MAX then
        out[#out + 1] = { label = snapLabel(m.t), index = i, snap = m,
          title = "Your " .. (m.spec and (tostring(m.spec) .. " ") or "") .. "gear, " .. snapLabel(m.t) }
      end
    end
    return out
  end
  local out = { { label = "Now", index = 0 } }
  for i = #marks, 1, -1 do
    local m = marks[i]
    if type(m) == "table" and not (cur and (m == cur or m.t == cur.t)) and #out < SH.SNAP_MAX then
      out[#out + 1] = { label = snapLabel(m.t), index = i, snap = m }
    end
  end
  return out
end


local function suffixOf(link)
  local body = type(link) == "string" and link:match("item:([%-%d:]+)")
  if not body then return "" end
  local i = 0
  for f in (body .. ":"):gmatch("([^:]*):") do
    i = i + 1
    if i == 7 then return f end
  end
  return ""
end


function HPI.SheetDiff(a, b)
  local out = {}
  for slot = 1, 19 do
    local x, y = type(a) == "table" and a[slot] or nil, type(b) == "table" and b[slot] or nil
    local same
    if not x and not y then same = true
    elseif type(x) == "table" and type(y) == "table" then
      same = x.id == y.id and (tonumber(x.ench) or 0) == (tonumber(y.ench) or 0) and suffixOf(x.link) == suffixOf(y.link)
    else same = false end
    if not same then out[slot] = true end
  end
  return out
end




local OPT_SLOT = { [1] = "head", [3] = "shoulder", [7] = "legs" }
function HPI.SheetWantsEnchant(class, slot, it, level)
  if type(it) ~= "table" then return false end
  if BASE_ENCH[slot] then return true end
  local name = OPT_SLOT[slot]
  if name then
    local O, from = HPI.ENCHANT_OPTIONS or {}, HPI.ENCHANT_SLOT_FROM or {}
    return O[name] ~= nil and O[name][1] ~= nil and plainNum(level) and level >= (from[name] or 1) or false
  end
  local R = HPI.Rules or {}
  if slot == 17 then return it.loc == "INVTYPE_SHIELD" or it.cls == R.CLASS_WEAPON end
  if slot == 18 then return class == "HUNTER" and it.cls == R.CLASS_WEAPON and (R.RANGED_SUBS or {})[it.sub] == true end
  return false
end

local function signed(v, fmt) return (v > 0 and "+" or "-") .. fmt(math.abs(v)) end




function HPI.SheetStatList(nums, base, rank, class, spec)
  nums = nums or {}
  local list = {}

  local dash = nums.reading and "..." or "-"
  local function d(a, b, fmt, min)
    if not base or not plainNum(a) or not plainNum(b) then return "" end
    local v = a - b
    if math.abs(v) < (min or 0.5) then return "" end
    return hex(signed(v, fmt), v > 0 and GREEN or RED)
  end
  local gen = {}
  gen.ilvl = { value = plainNum(nums.ilvl) and ((nums.ilvlPartial and "~" or "") .. HPI.IlvlText(nums.ilvl)) or "-",
    delta = d(base and base.ilvl, nums.ilvl, HPI.IlvlText, 0.05) }
  gen.points = { value = plainNum(nums.points) and HPI.Thousands(HPI.CapScore(nums.points)) or dash,
    delta = d(base and HPI.LevelValue(HPI.ScoreRaw(base), class, spec or nums.spec, nums.lv), HPI.LevelValue(HPI.ScoreRaw(nums), class, spec or nums.spec, nums.lv), HPI.Thousands) }

  if plainNum(nums.points) and not nums.guessed and HPI.RatScoreHexFor then
    local okh, h, pct = pcall(HPI.RatScoreHexFor, HPI.ScoreRaw(nums), class, spec or nums.spec, nums.lv)
    if okh and type(h) == "string" and pct then gen.points.vhex = h end
  end
  gen.rank = { value = "", delta = "" }
  if plainNum(nums.x) and plainNum(nums.y) and nums.y > 0 then
    local h = (nums.x == nums.y and GREEN) or (2 * nums.x < nums.y and RED) or "e0c040"
    gen.ench = { value = hex(nums.x .. " of " .. nums.y, h), delta = d(base and base.x, nums.x, tostring) }
  else gen.ench = { value = "-", delta = "" } end
  list[1] = { head = "General" }
  for _, g in ipairs(SH.GENERAL) do
    local v = gen[g.key]
    list[#list + 1] = { key = g.key, label = g.key == "rank" and (rank or "") or g.label, value = v.value, delta = v.delta,
      wide = g.wide, vhex = v.vhex }
  end
  local t, bt = type(nums.totals) == "table" and nums.totals or nil, base and type(base.totals) == "table" and base.totals
  local caster = SH.CASTER[class] or ((class == "DRUID" or class == "SHAMAN" or class == "PALADIN") and SH.CASTER_SPEC[spec])
  local order = caster and { "primary", "spell", "melee", "def", "res" } or { "primary", "melee", "spell", "def", "res" }
  local function some(v) return plainNum(v) and math.abs(v) > 0.0005 end
  for _, sec in ipairs(order) do
    local rows = {}
    if sec == "primary" or t then
      for _, r in ipairs(HPI.STAT_ROWS or {}) do
        if r[4] == sec then
          local v, bv = t and t[r[1]], bt and bt[r[1]]
          if sec == "primary" or some(v) or some(bv) then
            local fmt = r[3] and HPI.PctText or HPI.Thousands
            local value
            if not t then value = dash
            elseif plainNum(v) then value = fmt(v)
            else value = r[3] and "0%" or "0" end
            rows[#rows + 1] = { key = r[1], label = r[2], value = value,
              delta = (t and bt) and d(bv or 0, v or 0, fmt, r[3] and 0.05 or 0.5) or "" }
          end
        end
      end
    end
    if rows[1] then
      list[#list + 1] = { head = SH.SECTION[sec] }
      for _, r in ipairs(rows) do list[#list + 1] = r end
    end
  end
  return list
end


local totalsCache = {}

local function cardNums(card, lv)
  if type(card) ~= "table" then return nil end
  return { ilvl = card.ilvl, ilvlPartial = card.ilvlPartial, points = HPI.ShowCard(card, lv), lv = lv or card.lv, x = card.x, y = card.y,
    raw = card.raw, bis = card.bis, scoreRaw = card.scoreRaw or card.points,
    spec = card.spec, guessed = card.guessed, set = card.specSet,
    totals = (not card.partial) and (HPI.ShowTotals and HPI.ShowTotals(card) or card.totals) or nil }
end


local aloneCache = {}
local function snapTotals(key, class, snap, items)
  local ck = tostring(key) .. ":" .. tostring(snap.t) .. ":" .. tostring(HPI.WEIGHTS_VERSION)
  if totalsCache[ck] then return totalsCache[ck], aloneCache[ck] end
  if not HPI.CanCompute() or type(items) ~= "table" or not HPI.BuildCard then return nil end
  local present, empty = {}, {}
  for slot in pairs(items) do present[slot] = true end
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do if not present[slot] then empty[slot] = true end end
  local rec = { class = class, verdict = snap.spec and { spec = snap.spec, specGuessed = snap.guessed == true } or nil,
    inspect = { t = snap.t, level = snap.level, items = items, present = present, empty = empty } }
  local ok, card = pcall(HPI.BuildCard, rec, HPI.ReadRawStats, HPI.EnchantCounted())
  if not ok or type(card) ~= "table" or card.partial then return nil end
  local shown = HPI.ShowTotals and HPI.ShowTotals(card) or card.totals
  totalsCache[ck], aloneCache[ck] = shown, { score = HPI.ScoreRaw(card), ilvl = card.ilvl, x = card.x, y = card.y }
  return shown, aloneCache[ck]
end

local function snapNums(key, class, snap, items)
  local totals, alone = snapTotals(key, class, snap, items)
  if type(key) == "string" and HPI.SnapMine and HPI.SnapMine(HPI.db)[key] and alone and plainNum(alone.score) then
    local c = {}
    for k, v in pairs(snap) do c[k] = v end
    c.points, c.scoreRaw, c.ilvl, c.x, c.y = alone.score, alone.score, alone.ilvl or snap.ilvl, alone.x, alone.y
    snap = c
  end
  return { ilvl = snap.ilvl, points = HPI.CapScore(HPI.LevelValue(HPI.ScoreRaw(snap), class, snap.spec, snap.level)), lv = snap.level, scoreRaw = snap.scoreRaw or snap.points,
    x = snap.x, y = snap.y, spec = snap.spec, guessed = snap.guessed,
    totals = totals }
end

local function snapItems(snap)
  if type(snap) ~= "table" or not HPI.SnapItems then return {} end
  local ok, items = pcall(HPI.SnapItems, snap)
  return ok and type(items) == "table" and items or {}
end

local function snapList(key)
  if not HPI.SnapList then return { marks = {} } end
  local ok, list = pcall(HPI.SnapList, HPI.db, key)
  return ok and type(list) == "table" and list or { marks = {} }
end

local function inSight(guid)
  if type(guid) ~= "string" then return nil end
  for _, tok in ipairs(SIGHT) do
    local g = HPI.Plain(HPI.Safe(UnitGUID, tok), "string")
    if g == guid and HPI.Safe(UnitIsVisible, tok) ~= false then return tok end
  end
  return nil
end

local function rankWords(class, spec, guid, value, key, level)
  if not (HPI.RankIn and HPI.RecIdx and plainNum(value) and class and spec) then return nil end
  if not HPI.RankReady() then return nil end

  local ok, r, n = pcall(HPI.RankInLevel, HPI.RecIdx, class, spec, guid or key, value, key, level)
  if not ok or not plainNum(r) or not plainNum(n) then return nil end
  local label = HPI.SpecLabel(class, spec)
  if n <= 1 then return "First " .. label .. " seen", r, n, label end
  return HPI.Ordinal(r) .. " of " .. n .. " " .. label .. "s" .. (HPI.BandWords(level) and ", " .. HPI.BandWords(level) or ""), r, n, label
end








HPI.SHEET_READ_AT = { 0.5, 1.5, 3, 6, 12 }
local reading = { key = nil, gen = 0, n = 0, failed = {} }
local refreshing = false


function HPI.SheetInspectWhole(insp)
  if type(insp) ~= "table" or type(insp.items) ~= "table" then return false end
  local present, empty = insp.present or {}, insp.empty or {}
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do
    local it = insp.items[slot]
    if type(it) == "table" then
      if type(it.link) ~= "string" then return false end
    elseif present[slot] or not empty[slot] then return false end
  end
  return true
end
function HPI.SheetReadFailed(key) return key ~= nil and reading.failed[key] == true end

local function askItems(ids)
  local CI = C_Item or {}
  for _, id in ipairs(type(ids) == "table" and ids or {}) do
    if type(CI.RequestLoadItemDataByID) == "function" then HPI.Safe(CI.RequestLoadItemDataByID, id)
    else HPI.Safe(CI.GetItemInfo or GetItemInfo, id) end
  end
end

local tryRead
local function nextTry(key, gen)
  local at = HPI.SHEET_READ_AT
  local d = at[reading.n + 1]
  if not d then
    reading.failed[key] = true
    if HPI.SheetRefresh then HPI.SheetRefresh() end
    return
  end
  HPI.After(d - (at[reading.n] or 0), function() tryRead(key, gen) end)
end
tryRead = function(key, gen)
  if reading.gen ~= gen or reading.key ~= key then return end
  local p = HPI.db and HPI.db.players and HPI.db.players[key]
  if type(p) ~= "table" or type(p.inspect) ~= "table" then return end
  reading.n = reading.n + 1
  if HPI.CanCompute() and HPI.BuildCard then
    local ok, card = pcall(HPI.BuildCard, p, HPI.ReadRawStats, HPI.EnchantCounted())
    if ok and type(card) == "table" and not card.partial then
      card.made = HPI.Now()
      p.pts = card
      reading.key = nil
      if HPI.OnCard then pcall(HPI.OnCard, key) end
      if HPI.SheetKey and HPI.SheetKey() == key and HPI.SheetRefresh then HPI.SheetRefresh() end
      return
    end
    if ok and type(card) == "table" then askItems(card.need) end
  end
  nextTry(key, gen)
end

local function startReading(st)
  if not st.reading then return end
  if refreshing and (reading.key == st.key or reading.failed[st.key]) then return end
  reading.failed[st.key] = nil
  reading.gen, reading.key, reading.n = reading.gen + 1, st.key, 0
  askItems(st.card and st.card.need)
  nextTry(st.key, reading.gen)
end




local boardRows, boardOrder, BOARD_ROWS_MAX = {}, {}, 40
local function boardPlayer(key)
  local r = boardRows[key]
  if type(r) ~= "table" then return nil end
  return { name = r.name, class = r.class, level = r.level, guid = r.guid, guild = r.guild, boardOnly = true, board = r }
end
local function boardWhen(r)
  local okd, day = pcall(HPI.DayText, r.t)
  local when = okd and type(day) == "string" and day ~= "" and day ~= "?" and day or nil
  return (r.listSrc == "wire" and "From a guild member's board" or "From the board") .. (when and (", read " .. when) or "")
end
local function boardNums(r)
  local pts = plainNum(r.scoreRaw) and r.scoreRaw or (plainNum(r.points) and r.points or nil)
  return { points = pts and HPI.CapScore(HPI.LevelValue(pts, r.class, r.spec, r.level)) or nil, lv = r.level, scoreRaw = pts, ilvl = plainNum(r.ilvl) and r.ilvl or nil,
    spec = type(r.spec) == "string" and r.spec ~= "" and r.spec or nil, guessed = r.guessed == true or nil }
end


local function nowState(key)
  local st = { key = key, own = HPI.OwnKey ~= nil and key == HPI.OwnKey() }
  st.list = snapList(key)
  st.cur = type(st.list.cur) == "table" and st.list.cur or nil
  if st.own then
    local rec = HPI.OwnRecord and HPI.OwnRecord()
    if type(rec) ~= "table" then return nil end
    st.name, st.class, st.level = HPI.OwnFullName and HPI.OwnFullName() or rec.name, rec.class, rec.level
    st.items = type(rec.inspect) == "table" and rec.inspect.items or {}
    st.t = type(rec.inspect) == "table" and rec.inspect.t or nil
    st.card = HPI.OwnCard and HPI.OwnCard()
    st.guid = HPI.PlayerGUID()
    st.unit = "player"
    local g = HPI.Plain(HPI.Safe(GetGuildInfo, "player"), "string")
    st.guild = g ~= "" and g or nil
    local _, race = HPI.Safe(UnitRace, "player")
    st.race, st.sex = HPI.Plain(race, "string"), HPI.Plain(HPI.Safe(UnitSex, "player"), "number")
  else
    local p = HPI.db and HPI.db.players and HPI.db.players[key]
    if type(p) ~= "table" then
      p = boardPlayer(key)
      if not p then return nil end
      st.board = p.board
    else
      boardRows[key] = nil
    end
    st.p = p
    st.name, st.class, st.level, st.guid = HPI.FullName(p) or p.name, p.class, p.level, p.guid
    st.guild = type(p.guild) == "string" and p.guild ~= "" and p.guild or nil

    if not (p.race and p.sex) and HPI.GuidRace then pcall(HPI.GuidRace, p) end
    st.race, st.sex, st.src, st.by = p.race, p.sex, p.src, p.by
    if type(p.inspect) == "table" and type(p.inspect.items) == "table" then
      st.items, st.t = p.inspect.items, p.inspect.t
      st.level = st.level or p.inspect.level
      local ok, card = pcall(HPI.CardFor, p, HPI.CardOpts())
      st.card = ok and card or nil


      if type(st.card) == "table" and st.card.partial and type(st.card.need) == "table" and st.card.need[1] and
        HPI.SheetInspectWhole(p.inspect) then
        st.reading = true
      end
    elseif st.cur then
      st.items, st.t = snapItems(st.cur), st.cur.t
      st.level = st.level or st.cur.level
    else
      st.items = {}
    end
    st.unit = inSight(p.guid)
  end


  st.util = {}
  local srcRec = st.own and (HPI.OwnRecord and HPI.OwnRecord()) or st.p
  if HPI.BestInspect and type(srcRec) == "table" and type(srcRec.inspect) == "table" then
    local okb, best = pcall(HPI.BestInspect, srcRec, key, { class = st.class,
      spec = type(st.card) == "table" and st.card.spec or nil })
    if okb and type(best) == "table" and type(best.items) == "table" then
      st.items, st.util, st.bestFrom = best.items, best.util or {}, best.from or {}
    end
  end
  st.nums = cardNums(st.card, HPI.RowLevel(st.p, st.card)) or (st.cur and snapNums(key, st.class, st.cur, st.items)) or
    (st.board and boardNums(st.board)) or {}
  st.nums.reading = st.reading and not HPI.SheetReadFailed(key) or nil
  if not st.nums.spec then st.nums.spec, st.nums.guessed = HPI.SpecFor(st.p or { class = st.class }) end
  if not st.nums.guessed and plainNum(st.nums.points) then
    local v = st.p and st.card and HPI.RankValue and HPI.RankValue(st.p, st.card) or HPI.ScoreRaw(st.nums)
    st.rank, st.rk, st.of, st.rankLabel = rankWords(st.class, st.nums.spec, st.guid, v, not st.own and key or nil, st.nums.lv)
  end
  return st
end

local function changedFor(key, mark, cur, oldItems, nowItems)
  if HPI.SnapProgress then
    for _, mode in ipairs({ "week", "all" }) do
      local ok, pr = pcall(HPI.SnapProgress, HPI.db, key, mode)
      if ok and type(pr) == "table" and type(pr.from) == "table" and (pr.from == mark or pr.from.t == mark.t) and
        type(pr.changed) == "table" then
        local set = {}
        for _, s in ipairs(pr.changed) do set[s] = true end
        return set
      end
    end
  end

  if HPI.SnapDiff and type(cur) == "table" then
    local ok, d = pcall(HPI.SnapDiff, mark, cur)
    if ok and type(d) == "table" and type(d.changed) == "table" then
      local set = {}
      for _, s in ipairs(d.changed) do set[s] = true end
      return set
    end
  end
  return HPI.SheetDiff(oldItems, nowItems)
end


local sheet, model, modelOK
local view = { key = nil, pick = 0, id = 0 }

local function solid(tex, c) tex:SetColorTexture(c[1], c[2], c[3], c[4]) return tex end
local function fs(parent, template, justify)
  local f = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  f:SetJustifyH(justify or "LEFT")
  pcall(f.SetWordWrap, f, false)
  return f
end

local function edges(f, layer, size, outset, c)
  local out = {}
  for i = 1, 4 do out[i] = solid(f:CreateTexture(nil, layer), c) end
  local o = outset or 0
  out[1]:SetPoint("TOPLEFT", f, "TOPLEFT", -o, o); out[1]:SetPoint("TOPRIGHT", f, "TOPRIGHT", o, o); out[1]:SetHeight(size)
  out[2]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", -o, -o); out[2]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", o, -o)
  out[2]:SetHeight(size)
  out[3]:SetPoint("TOPLEFT", f, "TOPLEFT", -o, o); out[3]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", -o, -o); out[3]:SetWidth(size)
  out[4]:SetPoint("TOPRIGHT", f, "TOPRIGHT", o, o); out[4]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", o, -o)
  out[4]:SetWidth(size)
  return out
end
local function showAll(list, on, r, g, b)
  for _, t in ipairs(list) do
    if r then t:SetColorTexture(r, g, b, 1) end
    if on then t:Show() else t:Hide() end
  end
end

local function emptyPicture(slot)
  local info = SH.SLOTS[slot]
  local _, tex = HPI.Safe(GetInventorySlotInfo, info[1])
  if tex ~= nil and (type(tex) == "string" or type(tex) == "number") then return tex end
  return "Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. info[2]
end
local function itemIcon(it)
  local CI = C_Item or {}
  local get = CI.GetItemIconByID or GetItemIcon
  local icon = HPI.Safe(get, it.id)
  if icon ~= nil and (type(icon) == "string" or type(icon) == "number") then return icon end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function slotEnter(b)
  if not GameTooltip then return end
  pcall(function()
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    if b.tipLink then GameTooltip:SetHyperlink(b.tipLink)
    else
      GameTooltip:ClearLines()
      GameTooltip:AddLine(SH.SLOTS[b.slot][3], 0.6, 0.6, 0.62)
    end
    GameTooltip:Show()
  end)
end


local function slotClick(b)
  if not b.tipLink then return end
  local mod = HPI.Safe(IsModifiedClick, "CHATLINK") == true or HPI.Safe(IsShiftKeyDown) == true
  if not mod then return end
  local link = b.link or HPI.ChatLinkFor(b.tipLink)
  if not link then return end
  b.link = link
  if HPI.Safe(ChatEdit_InsertLink, link) == nil then HPI.Safe(HandleModifiedItemClick, link) end
end

local function makeSlot(parent, slot, x, y)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(SH.SLOT, SH.SLOT)
  b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  b.slot, b.link, b.tipLink = slot, false, false
  b.bg = solid(b:CreateTexture(nil, "BACKGROUND"), { 0, 0, 0, 0.85 })
  b.bg:SetPoint("TOPLEFT", b, "TOPLEFT", -1, 1)
  b.bg:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, -1)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints(b)
  b.border = edges(b, "OVERLAY", 2, 0, { 1, 1, 1, 1 })
  b.glow = edges(b, "OVERLAY", 2, 3, { 1, 0.82, 0, 1 })
  showAll(b.border, false)
  showAll(b.glow, false)
  b.corner = solid(b:CreateTexture(nil, "OVERLAY"), { 0.9, 0.1, 0.08, 1 })
  b.corner:SetSize(9, 9)
  b.corner:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
  b.corner:Hide()
  b:SetScript("OnEnter", slotEnter)
  b:SetScript("OnLeave", function() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end)
  b:SetScript("OnClick", slotClick)


  if HPI.Hoverable then HPI.Hoverable(b, nil, nil, nil, { hint = false }) end
  return b
end

local function snapButton(parent, i)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(SH.SNAP_W, 20)
  b:SetPoint("TOPLEFT", parent, "TOPLEFT", SH.LEFT_X + (i - 1) * (SH.SNAP_W + SH.SNAP_GAP), SH.SNAP_Y)
  b.face = solid(b:CreateTexture(nil, "BACKGROUND"), { 0.1, 0.085, 0.06, 0.95 })
  b.face:SetAllPoints(b)
  b.active = solid(b:CreateTexture(nil, "BORDER"), { 0.32, 0.25, 0.08, 0.9 })
  b.active:SetAllPoints(b)
  b.active:Hide()
  b.ring = edges(b, "ARTWORK", 1, 0, EDGE)
  b.label = fs(b, "GameFontNormalSmall", "CENTER")
  b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.index = 0
  b.tip = false
  b:SetScript("OnClick", function(self) if view.key then HPI.SheetOpen(view.key, self.index, true) end end)
  b:SetScript("OnEnter", function(self)
    if not (self.tip and GameTooltip) then return end
    pcall(function()
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:ClearLines()
      for i, l in ipairs(self.tip) do GameTooltip:AddLine(l, i == 1 and 1 or 0.85, i == 1 and 0.82 or 0.85, i == 1 and 0 or 0.85) end
      GameTooltip:Show()
    end)
  end)
  b:SetScript("OnLeave", function() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end)


  if HPI.Hoverable then
    HPI.Hoverable(b, function(self) return (self.tip and self.tip[1]) or self.hoverTitle end,
      function(self) local out = {}
        for i, l in ipairs(self.tip or {}) do if i > 1 and l ~= "" then out[#out + 1] = l end end
        return out end, nil, { hint = "Click to show it", anchor = "ANCHOR_TOP", brighten = b.label })
  end
  b:Hide()
  return b
end



local function headWidget(p)
  local w = { head = true }
  w.band = solid(p:CreateTexture(nil, "ARTWORK"), BAND)
  w.band:SetSize(SH.STATS_W - 8, SH.HEAD_H)
  w.label = fs(p, "GameFontNormal", "LEFT")
  w.label:SetTextColor(1, 0.82, 0)
  return w
end
local function rowWidget(p)
  local w = {}
  w.label = fs(p, "GameFontNormalSmall", "LEFT")
  w.value = fs(p, "GameFontHighlightSmall", "RIGHT")
  w.value:SetWidth(100)
  w.delta = fs(p, "GameFontHighlightSmall", "RIGHT")
  w.delta:SetWidth(44)

  if HPI.Hoverable then
    w.hit = CreateFrame("Frame", nil, p)
    w.hit:SetHeight(SH.ROW_H)
    HPI.Hoverable(w.hit, function(f) return f.entry and f.entry.tipTitle end,
      function(f) return f.entry and f.entry.tipLines end, nil, { hint = false })

    local function click(f)
      local k = f.entry and f.entry.key
      if k and view.key and HPI.ShowStatSources and HPI.SrcClickable and HPI.SrcClickable(k) then
        pcall(HPI.ShowStatSources, view.key, k)
      end
    end
    if w.hit.GetScript and w.hit:GetScript("OnMouseUp") then w.hit:HookScript("OnMouseUp", click)
    else w.hit:SetScript("OnMouseUp", click) end
  end
  return w
end
local function showW(w, on)
  for _, k in ipairs({ "band", "label", "value", "delta", "hit" }) do
    if w[k] then if on then w[k]:Show() else w[k]:Hide() end end
  end
end

local function layoutStats(p)
  local y = -6 + (p.scroll or 0)
  local nh, nr = 0, 0
  local floor = -SH.STATS_H + 4
  local total = 0
  p.deltaHead:Hide()
  for i, e in ipairs(p.entries) do
    local w
    if e.head then
      nh = nh + 1
      w = p.heads[nh] or headWidget(p); p.heads[nh] = w
      y = y - 2
      local on = y <= -2 and y - SH.HEAD_H >= floor
      w.band:ClearAllPoints(); w.band:SetPoint("TOPLEFT", p, "TOPLEFT", 4, y)
      w.label:ClearAllPoints(); w.label:SetPoint("TOPLEFT", p, "TOPLEFT", 10, y - 4)
      w.label:SetText(e.text)
      if i == 1 and on then
        p.deltaHead:ClearAllPoints(); p.deltaHead:SetPoint("TOPRIGHT", p, "TOPRIGHT", -10, y - 6); p.deltaHead:Show()
      end
      showW(w, on)
      e.wasHidden, e.shownNow = not e.shownNow, on
      y = y - SH.HEAD_H - 3
      total = total + SH.HEAD_H + 5
    else
      nr = nr + 1
      w = p.rows[nr] or rowWidget(p); p.rows[nr] = w
      local on = y <= -2 and y - SH.ROW_H >= floor
      w.label:SetFontObject(e.wide and "GameFontHighlightSmall" or "GameFontNormalSmall")
      w.label:ClearAllPoints(); w.label:SetPoint("TOPLEFT", p, "TOPLEFT", e.wide and 22 or 12, y)
      if e.wide then w.label:SetTextColor(0.62, 0.62, 0.65) else w.label:SetTextColor(1, 0.82, 0) end
      w.label:SetText(e.text)
      w.value:ClearAllPoints(); w.value:SetPoint("TOPRIGHT", p, "TOPRIGHT", -54, y)
      w.value:SetText(e.valueText or "")
      w.delta:ClearAllPoints(); w.delta:SetPoint("TOPRIGHT", p, "TOPRIGHT", -8, y)
      w.delta:SetText(e.deltaText or "")
      if w.hit then
        w.hit:ClearAllPoints()
        w.hit:SetPoint("TOPLEFT", p, "TOPLEFT", 4, y + 1); w.hit:SetPoint("TOPRIGHT", p, "TOPRIGHT", -4, y + 1)
        w.hit.entry = e
      end
      showW(w, on)
      e.wasHidden, e.shownNow = not e.shownNow, on
      y = y - SH.ROW_H
      total = total + SH.ROW_H
    end
    e.label, e.value, e.delta, e.hit = w.label, w.value, w.delta, w.hit
  end
  for i = nh + 1, #p.heads do showW(p.heads[i], false) end
  for i = nr + 1, #p.rows do showW(p.rows[i], false) end
  p.maxScroll = math.max(0, total + 10 - SH.STATS_H)
end

local function makeStats(parent)
  local p = CreateFrame("Frame", nil, parent)
  p:SetSize(SH.STATS_W, SH.STATS_H)
  p:SetPoint("TOPLEFT", parent, "TOPLEFT", SH.STATS_X, -SH.TOP - SH.TAB_H)
  solid(p:CreateTexture(nil, "BACKGROUND"), { 0, 0, 0, 0.45 }):SetAllPoints(p)
  showAll(edges(p, "BORDER", 1, 0, LINE), true)
  p.heads, p.rows, p.entries, p.scroll, p.maxScroll = {}, {}, {}, 0, 0
  p.deltaHead = fs(p, "GameFontDisableSmall", "RIGHT")
  p.deltaHead:SetText("")
  pcall(p.EnableMouseWheel, p, true)
  p:SetScript("OnMouseWheel", function(self, delta)
    if type(delta) ~= "number" then return end
    local s = math.max(0, math.min(self.maxScroll or 0, (self.scroll or 0) - delta * SH.WHEEL * SH.ROW_H))
    if s ~= self.scroll then self.scroll = s; layoutStats(self) end
  end)
  return p, p.entries
end


local function innerTab(name)
  view.inner = name
  if HPI.BoardDB then HPI.BoardDB().cardTab = name end
  if view.key then HPI.SheetOpen(view.key, view.pick, true) end
end

local function create(win)
  local f = CreateFrame("Frame", nil, win)
  sheet = f
  f.pi7card = true
  f:SetSize(SH.W, SH.H)
  f:SetPoint("TOPLEFT", win, "TOPLEFT", (HPI.BOARD and HPI.BOARD.W or 780), 0)
  f:EnableMouse(true)
  local bg = solid(f:CreateTexture(nil, "BACKGROUND"), PANEL)
  bg:SetAllPoints(f)
  local divider = solid(f:CreateTexture(nil, "BORDER"), EDGE)
  divider:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  divider:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
  divider:SetWidth(1)
  local band = solid(f:CreateTexture(nil, "BORDER"), BAND)
  band:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
  band:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
  band:SetHeight(SH.HEAD - 4)
  local bl = solid(f:CreateTexture(nil, "ARTWORK"), LINE)
  bl:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -SH.HEAD + 3)
  bl:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -SH.HEAD + 3)
  bl:SetHeight(1)

  f.rankMain = fs(f, "GameFontNormalLarge", "LEFT")
  f.rankMain:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -8)
  f.rankTop = fs(f, "GameFontHighlight", "LEFT")
  f.rankTop:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -28)
  f.rankMove = fs(f, "GameFontHighlight", "LEFT")
  f.rankMove:SetPoint("LEFT", f.rankTop, "RIGHT", 10, 0)
  f.rankIlvl = fs(f, "GameFontDisableSmall", "LEFT")
  f.rankIlvl:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -45)

  f.medalBox = CreateFrame("Frame", nil, f)
  f.medalBox:SetSize(64, 16)
  f.medalBox:SetPoint("LEFT", f.rankMove, "RIGHT", 8, 0)
  f.medalText = fs(f.medalBox, "GameFontHighlight", "LEFT")
  f.medalText:SetPoint("LEFT", f.medalBox, "LEFT", 0, 0)
  if HPI.Hoverable then HPI.Hoverable(f.medalBox, "Medals", function()
    local out = {}
    for _, e in ipairs(view.medals or {}) do out[#out + 1] = HPI.MedalText(e) end
    out[#out + 1] = "Places 1 to 3 among the players you've seen, with at least " .. (HPI.REC_MIN_SEEN or 5) .. " in the group."
    return out
  end, nil, { hint = false, anchor = "ANCHOR_BOTTOMRIGHT" }) end
  f.medalBox:Hide()

  f.simBox = CreateFrame("Frame", nil, f)
  f.simBox:SetSize(200, 14)
  f.simBox:SetPoint("LEFT", f.rankIlvl, "RIGHT", 12, 0)
  f.simText = fs(f.simBox, "GameFontHighlightSmall", "LEFT")
  f.simText:SetPoint("LEFT", f.simBox, "LEFT", 0, 0)
  if HPI.Hoverable then HPI.Hoverable(f.simBox, "Simulator check", function()
    return view.sim and view.sim.tip or {}
  end, nil, { hint = false, anchor = "ANCHOR_BOTTOMRIGHT" }) end
  f.simBox:Hide()

  f.title = fs(f, "GameFontNormalLarge", "CENTER")
  f.title:SetPoint("TOP", f, "TOP", 40, -6)
  f.guild = fs(f, "GameFontHighlightSmall", "CENTER")
  f.guild:SetPoint("TOP", f, "TOP", 40, -24)
  f.guild:SetTextColor(0.55, 0.85, 0.55)
  f.sub = fs(f, "GameFontHighlightSmall", "CENTER")
  f.sub:SetPoint("TOP", f, "TOP", 40, -37)
  f.spec = fs(f, "GameFontNormalSmall", "CENTER")
  f.spec:SetPoint("TOP", f, "TOP", 40, -49)
  f.when = fs(f, "GameFontDisableSmall", "RIGHT")
  f.when:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -46)

  f.stars = fs(f, "GameFontNormalSmall", "RIGHT")
  f.stars:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -32)


  f.seenBy = fs(f, "GameFontDisableSmall", "RIGHT")
  f.seenBy:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -33)

  local sh = CreateFrame("Frame", nil, f)
  sh:SetSize(240, 28)
  sh:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -31)
  if sh.EnableMouse then sh:EnableMouse(true) end
  if sh.SetPropagateMouseClicks then pcall(sh.SetPropagateMouseClicks, sh, true) end
  sh:SetScript("OnEnter", function(self)
    local tips = view.seenTips
    if not GameTooltip or type(tips) ~= "table" or #tips == 0 then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:ClearLines()
    for i, t in ipairs(tips) do
      if i == 1 then GameTooltip:AddLine(t, 1, 0.82, 0) else GameTooltip:AddLine(t, 0.8, 0.8, 0.82) end
    end
    GameTooltip:Show()
  end)
  sh:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  f.seenHover = sh

  local fold = CreateFrame("Button", nil, f)
  fold:SetSize(24, 24)
  fold:SetPoint("TOPRIGHT", f, "TOPRIGHT", -30, -3)
  fold.icon = fold:CreateTexture(nil, "ARTWORK")
  fold.icon:SetAllPoints(fold)
  fold.icon:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
  fold:SetScript("OnClick", function() HPI.SheetFold() end)
  fold:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    pcall(function() GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:ClearLines()
      GameTooltip:AddLine("Fold the card away", 1, 1, 1); GameTooltip:Show() end)
  end)
  fold:SetScript("OnLeave", function() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end)

  if HPI.Hoverable then HPI.Hoverable(fold, "Fold the card away", nil, nil, { hint = false, anchor = "ANCHOR_BOTTOM" }) end
  f.fold = fold
  f.title:SetWidth(240)


  local pv = CreateFrame("Frame", nil, f)
  pv:SetSize(SH.W - 24, SH.PVP_H - 4)
  pv:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -SH.HEAD)
  solid(pv:CreateTexture(nil, "BACKGROUND"), { 0, 0, 0, 0.35 }):SetAllPoints(pv)
  pv.season = fs(pv, "GameFontNormalSmall", "LEFT"); pv.season:SetPoint("LEFT", pv, "LEFT", 6, 0)
  pv.badge = pv:CreateTexture(nil, "ARTWORK"); pv.badge:SetSize(16, 16); pv.badge:SetPoint("LEFT", pv, "LEFT", 70, 0)
  pv.title = fs(pv, "GameFontHighlightSmall", "LEFT"); pv.title:SetPoint("LEFT", pv, "LEFT", 90, 0)

  pv.hover = CreateFrame("Frame", nil, pv); pv.hover:SetSize(180, SH.PVP_H - 4)
  pv.hover:SetPoint("LEFT", pv, "LEFT", 68, 0)
  pcall(pv.hover.EnableMouse, pv.hover, true)
  pv.hover:SetScript("OnEnter", function(self)
    local w = view.pvp
    if not GameTooltip or type(w) ~= "table" or type(w.hover) ~= "table" then return end
    pcall(function()
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:ClearLines()
      for i, l in ipairs(w.hover) do
        if i == 1 then GameTooltip:AddLine(l, 1, 1, 1) else GameTooltip:AddLine(l, 1, 0.82, 0) end
      end
      GameTooltip:Show()
    end)
  end)
  pv.hover:SetScript("OnLeave", function() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end)
  pv.barBg = solid(pv:CreateTexture(nil, "BORDER"), { 0.15, 0.12, 0.06, 1 }); pv.barBg:SetSize(150, 10)
  pv.barBg:SetPoint("LEFT", pv, "LEFT", 260, 0)
  pv.bar = solid(pv:CreateTexture(nil, "ARTWORK"), { 0.85, 0.6, 0.1, 1 }); pv.bar:SetSize(1, 10)
  pv.bar:SetPoint("LEFT", pv, "LEFT", 260, 0)
  pv.rankPts = fs(pv, "GameFontHighlightSmall", "LEFT"); pv.rankPts:SetPoint("LEFT", pv, "LEFT", 416, 0)
  pv.kills = fs(pv, "GameFontHighlightSmall", "RIGHT"); pv.kills:SetPoint("RIGHT", pv, "RIGHT", -6, 0)
  pv:Hide()
  f.pvp = pv


  local body = CreateFrame("Frame", nil, f)
  body:SetSize(SH.W, SH.H - SH.HEAD)
  body:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -SH.HEAD)
  f.body = body
  local st = CreateFrame("Frame", nil, body)
  st:SetSize(SH.MODEL_W, SH.MODEL_H)
  st:SetPoint("TOPLEFT", body, "TOPLEFT", SH.MODEL_X, -SH.TOP)
  solid(st:CreateTexture(nil, "BACKGROUND"), { 0.075, 0.062, 0.045, 1 }):SetAllPoints(st)
  local floor = solid(st:CreateTexture(nil, "BORDER"), { 0, 0, 0, 0.3 })
  floor:SetPoint("BOTTOMLEFT", st, "BOTTOMLEFT", 1, 1)
  floor:SetPoint("BOTTOMRIGHT", st, "BOTTOMRIGHT", -1, 1)
  floor:SetHeight(46)
  showAll(edges(st, "ARTWORK", 1, 0, LINE), true)
  f.stage = st
  f.classIcon = st:CreateTexture(nil, "ARTWORK")
  f.classIcon:SetSize(SH.ICON, SH.ICON)
  f.classIcon:SetPoint("CENTER", st, "CENTER", 0, 18)
  f.classLine = fs(st, "GameFontNormalLarge", "CENTER")
  f.classLine:SetPoint("TOP", f.classIcon, "BOTTOM", 0, -12)
  f.classLine:SetTextColor(1, 0.82, 0)
  f.model = false

  f.slots = {}
  for i, slot in ipairs(SH.LEFT) do f.slots[slot] = makeSlot(body, slot, SH.LEFT_X, -SH.TOP - (i - 1) * SH.STEP) end
  for i, slot in ipairs(SH.RIGHT) do f.slots[slot] = makeSlot(body, slot, SH.RIGHT_X, -SH.TOP - (i - 1) * SH.STEP) end
  for i, slot in ipairs(SH.BOTTOM) do
    f.slots[slot] = makeSlot(body, slot, SH.BOTTOM_X + (i - 1) * (SH.SLOT + 8), SH.BOTTOM_Y)
  end

  f.innerTabs = {}
  local tx = SH.STATS_X
  for _, t in ipairs(SH.INNER) do
    local c = HPI.UIChip(body, t[2], t[3], 20, function() innerTab(t[1]) end)
    c:SetPoint("TOPLEFT", body, "TOPLEFT", tx, -SH.TOP)
    c.inner = t[1]
    f.innerTabs[t[1]] = c
    tx = tx + t[3] + 3
  end
  f.stats, f.statRows = makeStats(body)
  local function panel()
    local pnl = CreateFrame("Frame", nil, body)
    pnl:SetSize(SH.STATS_W, SH.STATS_H)
    pnl:SetPoint("TOPLEFT", body, "TOPLEFT", SH.STATS_X, -SH.TOP - SH.TAB_H)
    solid(pnl:CreateTexture(nil, "BACKGROUND"), { 0, 0, 0, 0.45 }):SetAllPoints(pnl)
    showAll(edges(pnl, "BORDER", 1, 0, LINE), true)
    pnl:Hide()
    return pnl
  end
  f.over = panel()
  f.talents = panel()
  f.notes = panel()
  if HPI.NotesBuild then pcall(HPI.NotesBuild, f.notes, SH.STATS_W, SH.STATS_H) end


  f.why = panel()
  f.why:ClearAllPoints()
  f.why:SetSize(SH.W - 2 * SH.LEFT_X, SH.STATS_H)
  f.why:SetPoint("TOPLEFT", body, "TOPLEFT", SH.LEFT_X, -SH.TOP - SH.TAB_H)

  f.specs = panel()
  f.specs:ClearAllPoints()
  f.specs:SetSize(SH.W - 2 * SH.LEFT_X, SH.STATS_H)
  f.specs:SetPoint("TOPLEFT", body, "TOPLEFT", SH.LEFT_X, -SH.TOP - SH.TAB_H)


  f.snapButtons = {}
  for i = 1, SH.SNAP_MAX do f.snapButtons[i] = snapButton(body, i) end
  f.outfitButtons = {}
  for i = 1, SH.OUTFIT_MAX do
    local b = snapButton(body, 1)
    b:SetSize(SH.OUTFIT_W, 20)
    f.outfitButtons[i] = b
  end

  f.snapAll = snapButton(body, 1)
  f.snapAll:SetSize(44, 20)
  f.snapAll:ClearAllPoints()
  f.snapAll:SetPoint("TOPLEFT", body, "TOPLEFT", SH.W - SH.LEFT_X - 44, SH.SNAP_Y)
  f.snapAll:SetScript("OnClick", function()
    HPI.SheetSetSnapsAll(not HPI.SheetSnapsAll())
    if view.key then HPI.SheetOpen(view.key, 0, true) end
  end)
  f.snapAll:Hide()
  f.snapNote = fs(body, "GameFontDisableSmall", "LEFT")
  f.snapNote:SetPoint("LEFT", f.snapButtons[1], "RIGHT", 10, 0)
  f.snapNote:SetText("A snapshot is kept each week.")
  f.snapNote:Hide()


  if HPI.UIChip then
    f.armory = HPI.UIChip(body, "Armory", 56, 20, function() if HPI.ArmoryShow then HPI.ArmoryShow(view.name) end end)
    f.armory:ClearAllPoints()
    f.armory:SetPoint("TOPLEFT", body, "TOPLEFT", SH.W - SH.LEFT_X - 56, SH.SNAP_Y)
    if HPI.Hoverable then HPI.Hoverable(f.armory, "Armory", { "This player's page on Blizzard's armory, to copy." }, nil,
      { hint = false, anchor = "ANCHOR_TOP" }) end
    f.armory:Hide()
  end
  f:SetScript("OnHide", function() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end)
  f:Hide()
end










SH.BASE_DISPLAY = { [1] = { 49, 50 }, [2] = { 51, 52 }, [3] = { 53, 54 }, [4] = { 55, 56 }, [5] = { 57, 58 },
  [6] = { 59, 60 }, [7] = { 1563, 1564 }, [8] = { 1478, 1479 } }
local turning
local function ensureModel()
  if modelOK ~= nil then return modelOK and model or nil end
  local ok, m = pcall(CreateFrame, "DressUpModel", nil, sheet.stage)
  if not ok or type(m) ~= "table" then modelOK = false; return nil end
  model, modelOK = m, true
  sheet.model = m
  pcall(m.SetAllPoints, m, sheet.stage)
  if has(m, "SetKeepModelOnHide") then pcall(m.SetKeepModelOnHide, m, true) end
  pcall(m.EnableMouse, m, true)
  m.rot = 0
  pcall(m.SetScript, m, "OnMouseDown", function(self)
    local x = HPI.Safe(GetCursorPosition)
    if plainNum(x) then turning = x end
  end)
  pcall(m.SetScript, m, "OnMouseUp", function() turning = nil end)
  pcall(m.SetScript, m, "OnUpdate", function(self)
    if not turning then return end
    local x = HPI.Safe(GetCursorPosition)
    if not plainNum(x) then return end
    self.rot = (self.rot or 0) + (x - turning) * 0.012
    turning = x
    if has(self, "SetRotation") then pcall(self.SetRotation, self, self.rot) end
  end)
  pcall(m.Hide, m)
  return m
end



local HAND = { [16] = "MAINHANDSLOT", [17] = "SECONDARYHANDSLOT" }
local function dress(m, items)
  if has(m, "Undress") then m:Undress() end
  for _, slot in ipairs(DRESS) do
    local it = items and items[slot]
    if type(it) == "table" and type(it.link) == "string" then
      if HAND[slot] then m:TryOn(it.link, HAND[slot]) else m:TryOn(it.link) end
    end
  end
end

local function modelEmpty(m)
  if not has(m, "GetModelFileID") then return false end
  local ok, id = pcall(m.GetModelFileID, m)
  if not ok then return true end
  return not ((type(id) == "number" and id > 0) or (type(id) == "string" and id ~= "" and id ~= "0"))
end
local probed = {}
local function probe(kind, v)
  if probed[kind] then return end
  probed[kind] = true
  if HPI.Probe then HPI.Probe(kind, v, true) end
end
local function step(kind, m, need, fn)
  for _, n in ipairs(need) do if not has(m, n) then probe(kind, "missing"); return false end end
  if not pcall(fn) then probe(kind, "error"); return false end
  if modelEmpty(m) then probe(kind, "empty"); return false end
  probe(kind, "ok")
  return true
end




local MODEL_API = { "SetUnit", "SetCustomRace", "SetDisplayInfo", "SetCreature", "TryOn", "Undress", "Dress",
  "SetItemTransmogInfo", "SetModelByUnit", "SetPlayerModelFromGlues", "GetModelFileID", "RefreshUnit" }
local apiProbed
local function probeModelApi(m)
  if apiProbed or not m or not HPI.Probe then return end
  apiProbed = true
  local out = {}
  for _, n in ipairs(MODEL_API) do out[#out + 1] = has(m, n) and n or ("no " .. n) end
  local ok, scene = pcall(CreateFrame, "ModelScene", nil, sheet and sheet.stage)
  if ok and type(scene) == "table" then
    out[#out + 1] = has(scene, "CreateActor") and "ModelScene:CreateActor" or "ModelScene, no CreateActor"
    pcall(scene.Hide, scene)
  else out[#out + 1] = "no ModelScene" end
  HPI.Probe("modelApi", table.concat(out, ", "), true)
end

local function showModel(st, items, older)
  local m = ensureModel()
  probeModelApi(m)
  local me = {}
  do
    local _, race = HPI.Safe(UnitRace, "player")
    me.race, me.sex = HPI.Plain(race, "string"), HPI.Plain(HPI.Safe(UnitSex, "player"), "number")
  end
  local raceId = type(st.race) == "string" and HPI.RACE_ID and HPI.RACE_ID[st.race] or nil
  local sexOK = st.sex == 2 or st.sex == 3
  local ended, dressed = "icon", false
  if m then
    pcall(m.Show, m)
    if st.unit and step("modelUnit", m, { "SetUnit" }, function()
      m:SetUnit(st.unit)
      if older then dress(m, items) end
    end) then ended, dressed = "unit", older
    elseif raceId and sexOK and step("modelCustomRace", m, { "SetCustomRace", "TryOn" }, function()
      if has(m, "SetUnit") then m:SetUnit("player") end
      m:SetCustomRace(raceId, st.sex - 2)
      dress(m, items)
    end) then ended, dressed = "customRace", true




    elseif raceId and sexOK and me.race == st.race and me.sex == st.sex and
      step("modelOwnDressed", m, { "SetUnit", "TryOn" }, function()
        m:SetUnit("player")
        dress(m, items)
      end) then ended, dressed = "ownDressed", true
    end
  end
  if HPI.Probe then HPI.Probe("sheetModelStep", ended, true) end
  local shown = ended ~= "icon"
  if shown and dressed then
    local id = view.id
    local function again()
      if view.id == id and m:IsShown() then pcall(dress, m, items) end
    end
    pcall(m.SetScript, m, "OnModelLoaded", again)
    HPI.After(0.3, again)
  elseif shown then
    pcall(m.SetScript, m, "OnModelLoaded", nil)
  end
  if shown then
    sheet.classIcon:Hide(); sheet.classLine:Hide()
  else
    if m then pcall(m.Hide, m) end
    if not HPI.ClassIcon(sheet.classIcon, st.class) then
      sheet.classIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
      pcall(sheet.classIcon.SetTexCoord, sheet.classIcon, 0, 1, 0, 1)
    end
    sheet.classIcon:Show()
    sheet.classLine:SetText(HPI.SpecLabel(st.class, st.nums.spec))
    sheet.classLine:Show()
  end
  return ended, shown
end


local function paintSlots(class, items, changed, level)
  for slot, b in pairs(sheet.slots) do
    local it = items and items[slot]
    if type(it) == "table" then


      b.link = type(it.link) == "string" and HPI.ChatLinkFor(it.link) or false
      b.tipLink = b.link or (type(it.link) == "string" and (HPI.ItemString(it.link) or it.link)) or false
      b.icon:SetTexture(itemIcon(it))
      pcall(b.icon.SetTexCoord, b.icon, 0.07, 0.93, 0.07, 0.93)
      local q = SH.QUALITY[tonumber(it.q) or -1] or "5a5a5a"
      local r, g, bl = rgb(q)
      showAll(b.border, true, r, g, bl)
      if HPI.SheetWantsEnchant(class, slot, it, level) and not ((tonumber(it.ench) or 0) > 0) then b.corner:Show()
      else b.corner:Hide() end
    else
      b.link, b.tipLink = false, false
      b.icon:SetTexture(emptyPicture(slot))
      pcall(b.icon.SetTexCoord, b.icon, 0, 1, 0, 1)
      showAll(b.border, false)
      b.corner:Hide()
    end
    b.icon:Show()
    showAll(b.glow, changed and changed[slot] == true)
  end
end


function HPI.SheetRowTip(key, label, nums, class, spec)
  nums = nums or {}
  local L = HPI.SpecLabel(class, spec)
  if key == "points" then
    local lines = { HPI.LevelBand(nums.lv) < 60 and ("Out of 1,000: the best gear at level " .. nums.lv .. " for " .. L .. ".") or ("Out of 1,000: a full level-60 best-in-slot kit for " .. L .. ".") }
    if plainNum(nums.raw) and plainNum(nums.bis) then
      lines[#lines + 1] = "Raw points " .. HPI.Thousands(nums.raw) .. ", the kit's " .. HPI.Thousands(nums.bis / HPI.LevelScale(class, spec, nums.lv)) .. "."
    end
    local rawScore = HPI.LevelValue(nums.scoreRaw or nums.points, class, spec, nums.lv)
    if plainNum(rawScore) and rawScore > 1000 then lines[#lines + 1] = "raw CS " .. HPI.Thousands(rawScore) end
    if nums.reading then lines[#lines + 1] = "Their gear is still loading." end
    return HPI.BRAND, lines
  elseif key == "ilvl" then return label, { "The average item level of what they wear." }
  elseif key == "ench" then return label, { "Worn items with an enchant, out of those that can take one." }
  end
  local t = type(nums.totals) == "table" and nums.totals or nil
  local v = t and t[key]
  local w = HPI.WeightsFor and HPI.WeightsFor(class, spec)
  local bis = HPI.BisRawFor(class, spec, nums.lv)
  local lines = {}
  if plainNum(v) then lines[1] = "From their gear and enchants." end
  if w and bis and plainNum(w[key]) and w[key] > 0 then
    if plainNum(v) and v > 0 then
      lines[#lines + 1] = "Adds about " .. HPI.Thousands(v * w[key] / bis * 1000) .. " to " .. HPI.BRAND .. " as " .. L .. "."
    else lines[#lines + 1] = "Counts toward " .. HPI.BRAND .. " as " .. L .. "." end
  elseif w then lines[#lines + 1] = "Not counted in " .. HPI.BRAND .. " for " .. L .. "." end
  return label, lines
end

local function paintStats(nums, base, rank, class, spec)
  local p = sheet.stats
  local list = HPI.SheetStatList(nums, base, rank, class, spec)

  if HPI.SheetUtilRows then
    local okU, rows = pcall(HPI.SheetUtilRows, view.pin21Util)
    if okU and type(rows) == "table" then for _, r in ipairs(rows) do list[#list + 1] = r end end
  end
  local entries = {}
  for i, r in ipairs(list) do
    entries[i] = { key = r.key or false, head = r.head and true or false, text = r.head or r.label,
      valueText = r.vhex and r.value and hex(r.value, r.vhex) or r.value,
      deltaText = r.delta, wide = r.wide, shownNow = true }
    if not r.head and r.key then
      local ok, title, lines = pcall(HPI.SheetRowTip, r.key, r.label, nums, class, spec)
      if ok then entries[i].tipTitle, entries[i].tipLines = title, lines end

      if HPI.SrcClickable and HPI.SrcClickable(r.key) then
        entries[i].tipTitle = entries[i].tipTitle or r.label
        local tl = {}
        for _, l in ipairs(type(entries[i].tipLines) == "table" and entries[i].tipLines or {}) do tl[#tl + 1] = l end
        tl[#tl + 1] = "|cff9d9d9dClick: where it comes from|r"
        entries[i].tipLines = tl
      end
    end
    if r.util then entries[i].tipTitle, entries[i].tipLines = r.label, { r.util } end
  end
  p.entries = entries
  sheet.statRows = entries
  if view.statsKey ~= view.key then p.scroll = 0 end
  view.statsKey = view.key
  layoutStats(p)
  if (p.scroll or 0) > p.maxScroll then p.scroll = p.maxScroll; layoutStats(p) end
end


local function paintBadge(st)
  local f = sheet
  local b
  if plainNum(st.rk) and plainNum(st.of) then
    local rki
    if HPI.IlvlRankIn and plainNum(st.nums.ilvl) and not st.nums.guessed then
      local ok, r = pcall(HPI.IlvlRankIn, HPI.db, st.class, st.nums.spec, st.nums.ilvl, st.key, st.guid)
      if ok then rki = r end
    end
    local move = HPI.HistRankMove and HPI.HistRankMove(HPI.db, st.key, st.rk) or nil
    b = HPI.RankBadge and HPI.RankBadge(st.rk, st.of, st.rankLabel or HPI.SpecLabel(st.class, st.nums.spec), rki, move)
  end
  view.badge = b or false

  view.medals = HPI.MedalsFor and HPI.MedalsFor(st.p or (HPI.OwnRecord and st.own and HPI.OwnRecord()) or nil, st.key) or {}

  local simSpec = (type(st.p) == "table" and type(st.p.pts) == "table" and st.p.pts.spec) or (st.nums and st.nums.spec)
  view.sim = HPI.SimView and HPI.SimView(st.class, simSpec, st.key) or nil
  if f.simBox then
    if view.sim then f.simText:SetText("|cff" .. view.sim.hex .. view.sim.text .. "|r"); f.simBox:Show()
    else f.simText:SetText(""); f.simBox:Hide() end
  end
  if f.medalBox then
    if view.medals[1] then f.medalText:SetText(HPI.MedalIcons(view.medals, 3, 16)); f.medalBox:Show()
    else f.medalText:SetText(""); f.medalBox:Hide() end
  end
  if b then
    f.rankMain:SetText(hex(b.main, GOLD))
    f.rankTop:SetText(hex(b.top, WHITE))
    f.rankMove:SetText(b.move and hex(b.move, b.up and GREEN or RED) or "")
    f.rankIlvl:SetText(b.ilvl or "")
  else
    local counting = not HPI.RankReady() and not st.nums.guessed and plainNum(st.nums.points)
    f.rankMain:SetText(hex(counting and "Counting players..." or "Not ranked yet", GREY))
    local why = counting and "Your place shows when everyone is counted" or "Needs a full look at the gear"
    if counting and not st.own then why = "Their place shows when everyone is counted" end
    if st.reading then
      why = HPI.SheetReadFailed(st.key) and "Some items have not loaded yet" or "Reading their gear"
    elseif st.nums.guessed then why = "Spec not known yet" end
    f.rankTop:SetText(hex(why, GREY))
    f.rankMove:SetText("")
    f.rankIlvl:SetText("")
  end
end





function HPI.SheetPvpWords(h, faction, gear)
  local nowN = type(gear) == "table" and type(gear.now) == "table" and #gear.now or 0
  if type(h) ~= "table" then h = {} end
  if not (plainNum(h.season) or plainNum(h.points) or plainNum(h.todayHK) or nowN > 0) then return nil end
  local w = {}
  w.season = plainNum(h.season) and ("Season " .. h.season) or ""

  local n = HPI.PvpRank and HPI.PvpRank(h.rank)
  if n then
    local title
    if HPI.RankTitle then title = HPI.RankTitle(n, faction) end
    if not title then title = HPI.Plain(HPI.Safe(GetPVPRankInfo, n + 4, faction), "string") end
    w.title = "Rank " .. n .. ((title and title ~= "") and (" - " .. title) or "")
    w.badge = string.format("Interface\\PvPRankBadges\\PvPRank%02d", n)

    w.impressive = HPI.PvpImpressive and HPI.PvpImpressive(n) or false
    w.hover = { ((title and title ~= "") and title or ("Rank " .. n)) .. ", rank " .. n .. " of 14" }
    if w.impressive then w.hover[2] = "One of the top PvP ranks" end
  else w.title = "No rank"; w.impressive = false; w.hover = { "No PvP rank" } end
  if plainNum(h.points) and plainNum(h.pointsMax) and h.pointsMax > 0 then
    w.points = h.points .. " / " .. h.pointsMax
    w.fill = math.max(0, math.min(1, h.points / h.pointsMax))
  end
  local k = {}
  if plainNum(h.lifetimeHK) then k[#k + 1] = "Kills " .. (HPI.Thousands and HPI.Thousands(h.lifetimeHK) or h.lifetimeHK) end
  if plainNum(h.todayHK) then k[#k + 1] = "today " .. h.todayHK end
  w.kills = table.concat(k, ", ")
  if nowN > 0 then
    w.gear = "PvP gear: " .. nowN .. " worn"
    if not w.points then w.points = w.gear
    else w.kills = w.kills ~= "" and (w.kills .. ". " .. w.gear) or w.gear end
  end
  return w
end

local function paintPvp(st)
  local p = st.p
  local h = type(p) == "table" and type(p.inspect) == "table" and p.inspect.honor or nil
  local gear
  if HPI.PvpGear and st.key then
    local ok, g = pcall(HPI.PvpGear, HPI.db, st.key)
    if ok then gear = g end
  end
  local w = HPI.SheetPvpWords(h, type(p) == "table" and p.guildFaction or nil, gear)
  local pv = sheet.pvp
  view.pvp = w or false
  if not w then pv:Hide(); return 0 end
  pv.season:SetText(w.season)
  if w.badge then pv.badge:SetTexture(w.badge); pv.badge:Show() else pv.badge:Hide() end
  pv.title:SetText(w.title)
  if w.fill then
    pv.rankPts:SetText(w.points); pv.bar:SetWidth(math.max(1, math.floor(150 * w.fill + 0.5)))
    pv.bar:Show(); pv.barBg:Show()
  else pv.rankPts:SetText(w.points or ""); pv.bar:Hide(); pv.barBg:Hide() end
  pv.kills:SetText(w.kills)
  pv:Show()
  return SH.PVP_H
end


local function overWidgets(pnl)
  if rawget(pnl, "built") then return pnl end
  pnl.built = true
  local function head(y, text)
    local t = fs(pnl, "GameFontNormal", "LEFT"); t:SetPoint("TOPLEFT", pnl, "TOPLEFT", 10, y); t:SetText(text)
    t:SetTextColor(1, 0.82, 0)
    return t
  end
  pnl.pHead = head(-5, HPI.BRAND)
  pnl.pNote = fs(pnl, "GameFontDisableSmall", "RIGHT"); pnl.pNote:SetPoint("TOPRIGHT", pnl, "TOPRIGHT", -10, -7)
  pnl.pChart = CreateFrame("Frame", nil, pnl); pnl.pChart:SetSize(SH.CHART_W, SH.CHART_H)
  pnl.pChart:SetPoint("TOPLEFT", pnl, "TOPLEFT", 10, -20)
  pnl.iHead = head(-83, "Item level")
  pnl.iChart = CreateFrame("Frame", nil, pnl); pnl.iChart:SetSize(SH.CHART_W, SH.CHART_H)
  pnl.iChart:SetPoint("TOPLEFT", pnl, "TOPLEFT", 10, -98)
  pnl.one = fs(pnl, "GameFontHighlightSmall", "CENTER"); pnl.one:SetPoint("TOPLEFT", pnl, "TOPLEFT", 10, -60)
  pnl.one:SetWidth(SH.CHART_W); pnl.one:SetTextColor(0.7, 0.7, 0.72)
  pnl.rHead = head(-160, "Rank")
  pnl.rText = pnl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  pnl.rText:SetJustifyH("LEFT"); pnl.rText:SetJustifyV("TOP")
  pnl.rText:SetPoint("TOPLEFT", pnl, "TOPLEFT", 10, -176); pnl.rText:SetWidth(140)

  pnl.lHead = fs(pnl, "GameFontNormal", "LEFT"); pnl.lHead:SetPoint("TOPLEFT", pnl, "TOPLEFT", 160, -160)
  pnl.lHead:SetText("Level"); pnl.lHead:SetTextColor(1, 0.82, 0)
  pnl.lCols = {}
  for c = 1, 2 do
    local l = pnl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l:SetJustifyH("LEFT"); l:SetJustifyV("TOP"); l:SetPoint("TOPLEFT", pnl, "TOPLEFT", 160 + (c - 1) * 72, -176)
    l:SetWidth(70)
    pnl.lCols[c] = l
  end
  pnl.cHead = head(-212, "Changes")
  pnl.cLines = {}
  for i = 1, SH.CHANGES do
    local l = pnl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l:SetJustifyH("LEFT"); l:SetJustifyV("TOP"); l:SetPoint("TOPLEFT", pnl, "TOPLEFT", 10, -228 - (i - 1) * 26)
    l:SetWidth(SH.CHART_W); l:SetHeight(26)
    pnl.cLines[i] = l
  end
  pnl.sum = fs(pnl, "GameFontDisableSmall", "LEFT"); pnl.sum:SetPoint("BOTTOMLEFT", pnl, "BOTTOMLEFT", 10, 6)
  pnl.sum:SetWidth(SH.CHART_W)

  pnl.talNote = fs(pnl, "GameFontHighlightSmall", "RIGHT"); pnl.talNote:SetPoint("TOPRIGHT", pnl, "TOPRIGHT", -10, -214)
  pnl.talNote:SetTextColor(0.78, 0.78, 0.8)
  return pnl
end




function HPI.SheetSeenTips(p, ls, now)
  local out = {}
  if type(ls) ~= "table" then return out end
  out[#out + 1] = HPI.LastSeenAtText(ls.zone, ls.sub, ls.t, now, ls.layer)
  out[#out + 1] = HPI.LastSeenByText(ls.by)
  if ls.by == nil and ls.layer and HPI.LayerNow then
    local n = HPI.LayerNow()
    if n and n == ls.layer then out[#out + 1] = "On your layer now" end
  elseif ls.by ~= nil and ls.layer then out[#out + 1] = "Layer as the sharer read it (two players on one layer can read different names)" end
  if HPI.SeenTrend and type(p) == "table" then
    local a, b = HPI.SeenTrendLines(HPI.SeenTrend(p, HPI.db))
    out[#out + 1] = a
    out[#out + 1] = b
    local hist = HPI.SeenHistoryLines and HPI.SeenHistoryLines(p, now, 6) or {}
    if #hist > 0 then
      out[#out + 1] = "Your last sightings:"
      for _, l in ipairs(hist) do out[#out + 1] = "  " .. l end
    end
  end
  return out
end




function HPI.SheetTalentNote(list)
  local marks = type(list) == "table" and type(list.marks) == "table" and list.marks or {}
  local seq = {}
  for _, m in ipairs(marks) do if type(m) == "table" and type(m.tal) == "string" then seq[#seq + 1] = m end end
  local cur = type(list) == "table" and type(list.cur) == "table" and type(list.cur.tal) == "string" and list.cur or nil
  if cur and seq[#seq] ~= cur and not (seq[#seq] and seq[#seq].t == cur.t) then seq[#seq + 1] = cur end
  local now = seq[#seq]
  if not now then return "" end
  for i = #seq - 1, 1, -1 do
    if seq[i].tal ~= now.tal then
      return "Talents " .. now.tal .. ", was " .. seq[i].tal .. " on " .. snapLabel(seq[i].t)
    end
  end
  return ""
end

local function paintOver(st)
  local pnl = overWidgets(sheet.over)
  local h = HPI.SnapHistory and HPI.SnapHistory(HPI.db, st.key) or { points = {}, ilvl = {}, rank = {}, changes = {} }
  view.history = h
  local fmtI = function(v) return HPI.IlvlText(v) end
  local fmtP = function(v) return HPI.Thousands(v) end
  local okP = HPI.ChartDraw and HPI.ChartDraw(pnl.pChart, h.points, SH.CHART_W, SH.CHART_H, { fmt = fmtP })
  local okI = HPI.ChartDraw and HPI.ChartDraw(pnl.iChart, h.ilvl, SH.CHART_W, SH.CHART_H, { fmt = fmtI })
  local few = not okP and not okI
  if few then
    pnl.one:SetText((h.n or 0) <= 1 and "One look so far. The line starts at the next one." or
      "Not enough numbers yet for a line.")
    pnl.one:Show()
  else pnl.one:Hide() end
  pnl.pNote:SetText(HPI.HistBreakText and HPI.HistBreakText(h) and "the line restarts at a spec change" or "")
  pnl.rText:SetText(HPI.HistRankSteps and HPI.HistRankSteps(h.rank, st.rk) or "No rank stored yet.")

  local lv = HPI.SheetLevelList(HPI.db, st.key, SH.LEVELS)
  if #lv == 0 then lv = { "No snapshot yet" } end
  local col1, col2 = {}, {}
  for i, x in ipairs(lv) do if i <= 3 then col1[#col1 + 1] = x else col2[#col2 + 1] = x end end
  pnl.lCols[1]:SetText(table.concat(col1, "\n"))
  pnl.lCols[2]:SetText(table.concat(col2, "\n"))
  for i, l in ipairs(pnl.cLines) do
    local c = h.changes[i]
    l:SetText(c and HPI.HistChangeLine(c) or (i == 1 and "No change seen yet." or ""))
  end
  pnl.sum:SetText(HPI.HistSummary and HPI.HistSummary(h, st.own) or "")
  pnl.talNote:SetText(HPI.SheetTalentNote(st.list))
end

local function paintInner(st)
  local inner = view.inner or "gear"
  for name, c in pairs(sheet.innerTabs) do HPI.UIPicked(c, name == inner) end
  if inner == "gear" then sheet.stats:Show() else sheet.stats:Hide() end
  for _, name in ipairs({ "over", "talents", "notes", "why", "specs" }) do
    if name == inner then sheet[name]:Show() else sheet[name]:Hide() end
  end

  local why = inner == "why" or inner == "specs"
  if why then sheet.stage:Hide() else sheet.stage:Show() end
  for _, b in pairs(sheet.slots) do if why then b:Hide() else b:Show() end end
  local plan = rawget(sheet, "planBtn") -- it sits beside the weapon slots, so it goes with them (it was drawn over the Why list)
  if plan then HPI.UIShowIf(plan, not why) end
  if inner == "over" then paintOver(st)
  elseif inner == "talents" then
    if HPI.TalentPanelPaint then pcall(HPI.TalentPanelPaint, sheet.talents, st) end
  elseif inner == "notes" then
    if HPI.NotesPaint then pcall(HPI.NotesPaint, sheet.notes, st.key, st) end
  elseif inner == "specs" then
    if HPI.GearSeenPaint then pcall(HPI.GearSeenPaint, sheet.specs, st) end
  elseif why then
    if HPI.WhyPanelPaint then pcall(HPI.WhyPanelPaint, sheet.why, st) end
  end
end



local function outfitsOf(key, nowGear)
  if type(HPI.Outfits) ~= "function" then return {} end
  local ok, list = pcall(HPI.Outfits, HPI.db, key)
  if not ok or type(list) ~= "table" then return {} end
  local out = {}
  for i, o in ipairs(list) do
    if type(o) == "table" and type(o.gear) == "string" and o.gear ~= nowGear and #out < SH.OUTFIT_MAX then
      local word = type(o.kind) == "string" and o.kind or "Gear"
      local lv, how, dt = HPI.SheetLevelOf(HPI.db, key, o.last, o.level)
      out[#out + 1] = { label = word .. (plainNum(o.ilvl) and (" " .. math.floor(o.ilvl + 0.5)) or "") ..
        HPI.SheetLevelTag(lv), index = "o" .. i, levelTip = HPI.SheetLevelTip(lv, how, o.last, dt),
        snap = { t = plainNum(o.last) and o.last or 0, gear = o.gear, ilvl = o.ilvl, points = o.points, spec = o.spec },
        outfit = o }
    end
  end
  return out
end






local STRIPS = {}
function HPI.CardAddStrip(name, order, fn)
  if type(name) ~= "string" or name == "" or type(fn) ~= "function" then return false end
  order = plainNum(order) and order or 100
  for i = #STRIPS, 1, -1 do if STRIPS[i].name == name then table.remove(STRIPS, i) end end
  STRIPS[#STRIPS + 1] = { name = name, order = order, fn = fn }
  table.sort(STRIPS, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.name < b.name
  end)
  return true
end

local function paintStrips(st, drop)
  sheet.strips = rawget(sheet, "strips") or {}
  local y = SH.SNAP_Y - 20 - SH.STRIP_GAP
  local p = st.p
  if type(p) ~= "table" and HPI.db and type(HPI.db.players) == "table" then p = HPI.db.players[st.key] end
  local seen = {}
  for _, s in ipairs(STRIPS) do
    seen[s.name] = true
    local fr = sheet.strips[s.name]
    if not fr then
      fr = CreateFrame("Frame", nil, sheet.body)
      fr:SetSize(SH.W - 24, 20)
      sheet.strips[s.name] = fr
    end
    fr:ClearAllPoints()
    fr:SetPoint("TOPLEFT", sheet.body, "TOPLEFT", 12, y)
    fr:Show()
    local ok, h = pcall(s.fn, fr, st.key, p)
    if ok and plainNum(h) and h > 0 then
      h = math.floor(h + 0.5)
      fr:SetHeight(h)
      y = y - h - SH.STRIP_GAP
    else
      fr:Hide()
      if not ok and HPI.Probe then pcall(HPI.Probe, "cardStrip", s.name .. " failed", true) end
    end
  end
  for name, fr in pairs(sheet.strips) do if not seen[name] then fr:Hide() end end
  local need = SH.HEAD + (drop or 0) - y + 4
  SH.H = math.max(SH.BASE_H, need)
  sheet:SetHeight(SH.H)
  if HPI.WindowLayout then pcall(HPI.WindowLayout) end
end

local function render(st, pickIndex)
  view.id = view.id + 1
  local buttons = HPI.SheetSnapButtons(st.list, st.own and { own = true, all = HPI.SheetSnapsAll() } or nil)
  local outfits = outfitsOf(st.key, type(st.cur) == "table" and st.cur.gear or nil)
  local maxSnaps = SH.SNAP_MAX - (#outfits > 0 and SH.OUTFIT_MAX or 0)
  while #buttons > maxSnaps do table.remove(buttons) end
  local pick = buttons[1]
  for _, b in ipairs(buttons) do if b.index == pickIndex then pick = b end end
  for _, b in ipairs(outfits) do if b.index == pickIndex then pick = b end end
  view.pick = pick.index
  local items, nums, base, changed
  if pick.index == 0 then
    items, nums = st.items, st.nums
  else
    items = snapItems(pick.snap)
    nums = snapNums(st.key, st.class, pick.snap, items)
    base = st.nums
    if not pick.outfit then changed = changedFor(st.key, pick.snap, st.cur, items, st.items)
    else changed = HPI.SheetDiff(items, st.items) end
  end
  local spec = nums.spec or st.nums.spec

  sheet.title:SetText(HPI.BoardColorName and HPI.BoardColorName(st.name or "?", st.class) or tostring(st.name))
  local gh = st.guild and HPI.GuildHex and HPI.GuildHex(st.guild)
  local gm = gh and HPI.GuildMark and HPI.GuildMark(st.guild) or ""
  sheet.guild:SetText(st.guild and (gh and (hex("<" .. st.guild .. ">", gh) .. (gm ~= "" and hex(" " .. gm, "8a8a8a") or "")) or
    ("<" .. st.guild .. ">")) or "")
  local lvl = plainNum(st.level) and ("Level " .. st.level .. " ") or ""
  sheet.sub:SetText(lvl .. HPI.ClassText(st.class))
  sheet.spec:SetText(spec and (spec .. ((nums.set and " (set by you)") or (nums.guessed and ", guessed") or "")) or "")
  local now = HPI.Now()
  local when = ""
  if pick.outfit then when = (pick.outfit.kind or "Gear") .. " outfit"
  elseif pick.index ~= 0 then when = "Gear on " .. pick.label
  elseif st.src == "sync" and st.by then when = "Shared by " .. tostring(HPI.SenderName and HPI.SenderName(st.by) or st.by)
  elseif st.src == "self" then when = "From their own addon"
  elseif st.board then when = boardWhen(st.board)
  elseif not st.own and plainNum(st.t) then when = "Seen " .. HPI.AgoWords(now - st.t) end
  view.shownNums = nums










  local seenBy = ""
  view.seenTips = false
  if not st.own and pick.index == 0 and not pick.outfit and HPI.LastSeen and HPI.LastSeenAtText then
    local p = HPI.db and type(HPI.db.players) == "table" and HPI.db.players[st.key] or nil
    local ls = HPI.LastSeen(p)
    if ls and (ls.zone or st.src == "sync") then
      local line = HPI.LastSeenAtText(ls.zone, ls.sub, ls.t, now, ls.layer)
      if #line > 44 then line = HPI.LastSeenAtText(ls.zone, nil, ls.t, now, ls.layer) end

      local byLayer
      if #line > 44 then line, byLayer = HPI.LastSeenAtText(ls.zone, nil, ls.t, now), ls.layer end
      when = line
      seenBy = HPI.LastSeenByText(ls.by) ..
        (byLayer and HPI.LayerLabel and HPI.LayerLabel(byLayer) and (", layer " .. HPI.LayerLabel(byLayer)) or "")
      if HPI.SheetSeenTips then
        local okT, tips = pcall(HPI.SheetSeenTips, p, ls, now)
        view.seenTips = okT and tips or false
      end
    end
  end
  if sheet.seenBy then
    sheet.seenBy:SetText(seenBy)
    if sheet.stars then
      sheet.stars:ClearAllPoints()
      if seenBy ~= "" then sheet.stars:SetPoint("RIGHT", sheet.seenBy, "LEFT", -10, 0)
      else sheet.stars:SetPoint("TOPRIGHT", sheet, "TOPRIGHT", -12, -32) end
    end
  end

  sheet.when:SetText(when)
  if sheet.stars then
    local stars = HPI.CardStarsText and HPI.CardStarsText(st.key, st.own) or ""
    sheet.stars:SetText(stars ~= "" and ("|cffffd100" .. stars .. "|r") or "")
    if st.own and HPI.VetAskMine then pcall(HPI.VetAskMine) end
  end
  paintBadge(st)
  local drop = paintPvp(st)
  sheet.body:ClearAllPoints()
  sheet.body:SetPoint("TOPLEFT", sheet, "TOPLEFT", 0, -SH.HEAD - drop)
  sheet.stats.deltaHead:SetText(pick.index ~= 0 and "change to now" or "")
  paintSlots(st.class, items, changed, type(st.p) == "table" and type(st.p.inspect) == "table" and st.p.inspect.level or
    (type(st.p) == "table" and st.p.level) or nil)

  view.pin21Items, view.pin21Util = items, (pick.index == 0 and st.util) or {}
  view.pin21Own = st.own and true or false
  paintStats(nums, base, nil, st.class, spec)

  for i, b in ipairs(sheet.snapButtons) do
    local d = buttons[i]
    if d then
      b.index = d.index

      local t, stored
      if d.index == 0 then
        t = st.t
        stored = type(st.p) == "table" and type(st.p.inspect) == "table" and st.p.inspect.level or st.level
      else t, stored = d.snap and d.snap.t, d.snap and d.snap.level end
      local lv, how, dt = HPI.SheetLevelOf(HPI.db, st.key, t, stored)
      b.label:SetText(d.label .. HPI.SheetLevelTag(lv))
      b.hoverTitle = d.title or (d.index == 0 and "Gear now" or ("Gear on " .. tostring(d.label)))
      b.tip = { b.hoverTitle, HPI.SheetLevelTip(lv, how, t, dt) }
      local on = d.index == pick.index
      if on then b.active:Show() else b.active:Hide() end
      b.label:SetTextColor(on and 1 or 0.85, on and 0.82 or 0.85, on and 0 or 0.85)
      b:Show()
    else b:Hide() end
  end
  local ox = SH.LEFT_X + #buttons * (SH.SNAP_W + SH.SNAP_GAP) + 8
  for i, b in ipairs(sheet.outfitButtons) do
    local d = outfits[i]
    if d then
      b.index = d.index
      b.label:SetText(d.label)
      local o = d.outfit
      b.tip = { (o.kind or "Gear") .. " outfit",
        (plainNum(o.ilvl) and ("Item level " .. HPI.IlvlText(o.ilvl)) or "") ..
        (plainNum(o.seen) and (", seen " .. o.seen .. (o.seen == 1 and " time" or " times")) or "") ..
        (plainNum(o.last) and (", last " .. snapLabel(o.last)) or ""), d.levelTip }
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", sheet.body, "TOPLEFT", ox + (i - 1) * (SH.OUTFIT_W + SH.SNAP_GAP), SH.SNAP_Y)
      local on = d.index == pick.index
      if on then b.active:Show() else b.active:Hide() end
      b.label:SetTextColor(on and 1 or 0.55, on and 0.82 or 0.75, on and 0 or 1)
      b:Show()
    else b:Hide() end
  end
  if sheet.snapAll then
    if st.own then
      local all = HPI.SheetSnapsAll()
      sheet.snapAll.index = nil
      sheet.snapAll.label:SetText(all and "Best" or "All")
      sheet.snapAll.tip = all and { "Best only", "Show Now, your newest gear in each other spec, and the days your gear was a new best in its spec." }
        or { "All days", "Show every day's snapshot (one is kept each day you play)." }
      sheet.snapAll:Show()
    else sheet.snapAll:Hide() end
  end
  view.name = st.name
  if sheet.armory then
    if not st.own and HPI.ArmoryURL and HPI.ArmoryURL(st.name) then sheet.armory:Show() else sheet.armory:Hide() end
  end
  if #buttons <= 1 and #outfits == 0 then
    sheet.snapNote:SetText(st.own and (HPI.SheetSnapsAll() and "A snapshot is kept each day you play." or
      "Your best gear in each spec shows here.") or "A snapshot is kept each week.")
    sheet.snapNote:Show()
  else sheet.snapNote:Hide() end
  paintStrips(st, drop)
  paintInner(st)
  if view.inner ~= "why" and view.inner ~= "specs" then showModel(st, items, pick.index ~= 0) end
end





function HPI.SheetOpen(key, snapIndex, keepPlace, inner, passing)
  if not HPI.db or type(key) ~= "string" then return false end
  if not refreshing and HPI.HubAsk then HPI.HubAsk(key, true) end
  local st = nowState(key)
  if not st then return false end
  local win = HPI.WindowEnsure and HPI.WindowEnsure()
  if not win then return false end
  if not sheet then
    create(win)
    view.inner = HPI.BoardDB and HPI.BoardDB().cardTab or nil
  end
  if inner then
    view.inner = inner
    if not passing and HPI.BoardDB then HPI.BoardDB().cardTab = inner end
  end
  if view.inner ~= "gear" and view.inner ~= "over" and view.inner ~= "talents" and view.inner ~= "notes" and
    view.inner ~= "why" and view.inner ~= "specs" then
    view.inner = "gear"
  end
  view.key = key
  HPI.cardKey = key
  sheet:Show()
  if HPI.WindowShown and HPI.WindowShown() then HPI.WindowLayout() else HPI.WindowShow() end
  local pick = snapIndex
  if type(pick) ~= "string" then pick = tonumber(pick) or 0 end
  startReading(st)
  st.nums.reading = st.reading and not HPI.SheetReadFailed(key) or nil
  render(st, pick)
  return true
end



function HPI.SheetOpenBoardRow(row, inner)
  if type(row) ~= "table" or type(row.key) ~= "string" or row.key == "" then return false end
  local key = row.key
  local stored = HPI.db and type(HPI.db.players) == "table" and type(HPI.db.players[key]) == "table"
  if not stored and not (HPI.OwnKey and key == HPI.OwnKey()) then
    for i = #boardOrder, 1, -1 do if boardOrder[i] == key then table.remove(boardOrder, i) end end
    boardOrder[#boardOrder + 1] = key
    while #boardOrder > BOARD_ROWS_MAX do boardRows[table.remove(boardOrder, 1)] = nil end
    boardRows[key] = { key = key, name = row.name, class = row.class, spec = row.spec, guessed = row.guessed,
      level = row.level, ilvl = row.ilvl, points = row.points, scoreRaw = row.scoreRaw, guild = row.guild,
      guid = row.guid, t = row.t, listSrc = row.listSrc }
  end
  return HPI.SheetOpen(key, nil, true, inner)
end



function HPI.SheetShownName() return sheet and sheet.IsShown and sheet:IsShown() and view.name or nil end
function HPI.SheetFold()
  if sheet then sheet:Hide() end
  if HPI.WindowLayout then HPI.WindowLayout() end
end


function HPI.SheetRefresh()
  if sheet and sheet:IsShown() and view.key then
    refreshing = true
    local ok, r = pcall(HPI.SheetOpen, view.key, view.pick, true)
    refreshing = false
    return ok and r or false
  end
  return false
end

function HPI.SheetFrame() return sheet end
function HPI.SheetShown() return sheet ~= nil and sheet:IsShown() and HPI.WindowShown ~= nil and HPI.WindowShown() end
function HPI.SheetPaneShown() return sheet ~= nil and sheet:IsShown() end
function HPI.SheetKey() return sheet ~= nil and sheet:IsShown() and view.key or nil end
function HPI.SheetView() return view end
