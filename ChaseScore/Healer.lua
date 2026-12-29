



















local ADDON, HPI = ...

HPI.HEALER_CLASSES = { PRIEST = true, DRUID = true, SHAMAN = true, PALADIN = true }
HPI.HEALER_SPECS = { PRIEST = { Discipline = true, Holy = true }, DRUID = { Restoration = true },
  SHAMAN = { Restoration = true }, PALADIN = { Holy = true } }
HPI.HEAL_BASE_MANA_60 = { PALADIN = 1512, PRIEST = 1376, SHAMAN = 1520, DRUID = 1244, MAGE = 1213, WARLOCK = 1373,
  HUNTER = 1720 }
HPI.HEAL_MANA_PER_INT = 15
HPI.HEAL_PER_MANA = 12
HPI.HEAL_PER_MP5 = 2
HPI.HEAL_TOKENS = { "HEALING", "MP5", "INT", "SPI", "MANA" }

local floor = math.floor
local function round(x) return floor(x + 0.5) end
local function num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function n0(t, k) local v = type(t) == "table" and t[k] or nil; return num(v) and v or 0 end

function HPI.IsHealerClass(class) return HPI.HEALER_CLASSES[class] == true end
function HPI.IsHealerSpec(class, spec)
  local s = class and HPI.HEALER_SPECS[class]
  return s ~= nil and spec ~= nil and s[spec] == true
end


function HPI.HealerNumber(hp, mana, mp5)
  return round((num(hp) and hp or 0) + (num(mana) and mana or 0) / HPI.HEAL_PER_MANA +
    (num(mp5) and mp5 or 0) * HPI.HEAL_PER_MP5)
end
HPI.HEALER_FORMULA = "Healer number = healing power + mana / " .. HPI.HEAL_PER_MANA .. " + mp5 x " .. HPI.HEAL_PER_MP5



function HPI.HealerSetBonus(items)
  local out = { sets = {} }
  local of, S = HPI.HEAL_SET_OF, HPI.HEAL_SETS
  if type(items) ~= "table" or type(of) ~= "table" or type(S) ~= "table" then return out end
  local seen, count = {}, {}
  for _, slot in ipairs(HPI.Rules and HPI.Rules.READ_SLOTS or {}) do
    local it = items[slot]
    local id = type(it) == "table" and (tonumber(it.id) or tonumber(tostring(it.link or ""):match("item:(%d+)"))) or nil
    local sid = id and of[id]
    if sid and not seen[id] then seen[id] = true; count[sid] = (count[sid] or 0) + 1 end
  end
  local ids = {}
  for sid in pairs(count) do ids[#ids + 1] = sid end
  table.sort(ids)
  for _, sid in ipairs(ids) do
    for _, b in ipairs(S[sid] or {}) do
      if num(b.n) and count[sid] >= b.n then
        for _, k in ipairs(HPI.HEAL_TOKENS) do if num(b[k]) then out[k] = (out[k] or 0) + b[k] end end
        out.sets[#out.sets + 1] = { id = sid, worn = count[sid], n = b.n }
      end
    end
  end
  return out
end


function HPI.HealerBaseMana(class, level)
  local b = HPI.HEAL_BASE_MANA_60[class]
  if not num(b) then return nil end
  if not num(level) or level >= 60 then return b, not num(level) end
  if level < 1 then return nil end
  return round(b * level / 60), true
end





function HPI.HealerStats(class, level, totals, extra, items, partial)
  if not HPI.IsHealerClass(class) or type(totals) ~= "table" then return nil end
  local set = HPI.HealerSetBonus(items)
  local s = {}
  s.set = set
  s.hp = n0(totals, "HEALING") + n0(set, "HEALING")
  s.int = n0(totals, "INT") + n0(set, "INT")
  s.spi = n0(totals, "SPI") + n0(set, "SPI")
  s.mp5 = n0(totals, "MP5") + n0(set, "MP5")
  s.flat = n0(extra, "MANA") + n0(set, "MANA")
  s.base, s.baseAbout = HPI.HealerBaseMana(class, level)
  s.intMana = s.int * HPI.HEAL_MANA_PER_INT
  s.mana = round((s.base or 0) + s.intMana + s.flat)
  s.hp, s.mp5 = round(s.hp), round(s.mp5 * 10) / 10
  s.number = HPI.HealerNumber(s.hp, s.mana, s.mp5)
  s.partial = partial == true
  return s
end


local memo = setmetatable({}, { __mode = "k" })
function HPI.HealerFor(rec, card)
  if type(card) ~= "table" or type(card.totals) ~= "table" then return nil end
  local insp = type(rec) == "table" and type(rec.inspect) == "table" and rec.inspect or nil
  local class = card.class or (type(rec) == "table" and rec.class) or nil
  if not HPI.IsHealerClass(class) then return nil end
  local level = (insp and num(insp.level) and insp.level) or (type(rec) == "table" and num(rec.level) and rec.level) or nil
  local m = memo[card]
  if m and m.insp == insp and m.level == level and m.sv == HPI.HEAL_SET_VERSION then return m.s end
  local s = HPI.HealerStats(class, level, card.totals, card.extra, insp and insp.items, card.partial)
  memo[card] = { insp = insp, level = level, sv = HPI.HEAL_SET_VERSION, s = s }
  return s
end


function HPI.HealerLine(s)
  if type(s) ~= "table" then return nil end
  local th = HPI.Thousands or function(x) return tostring(round(x)) end
  local mp5 = s.mp5 == floor(s.mp5) and tostring(s.mp5) or string.format("%.1f", s.mp5)
  return (s.partial and "~" or "") .. "Healing power " .. th(s.hp) .. ", Mana " .. (s.baseAbout and "~" or "") ..
    th(s.mana) .. " (gear), mp5 " .. mp5
end


HPI.HEALER_CS_HOW = "CS 1,000 = the best gear for their spec and level."

HPI.HEALER_HOW_LINE = "CS uses each spec's stat weights; healing power, mana and mp5 are gear-only details (never buffs)."




do
  local rows = HPI.STAT_ROWS
  if type(rows) == "table" then
    local at = #rows + 1
    for i, r in ipairs(rows) do if r[4] == "spell" then at = i; break end end
    table.insert(rows, at, { "MANA_POOL", "Mana (gear)", false, "spell" })
    table.insert(rows, at, { "HEAL_POWER", "Healing power", false, "spell" })
  end
end


local inspOf = setmetatable({}, { __mode = "k" })
HPI.HealerCardInsp = inspOf
local baseBuild, baseCardFor, baseShow = HPI.BuildCard, HPI.CardFor, HPI.ShowTotals
if type(baseBuild) == "function" then
  HPI.BuildCard = function(rec, ...)
    local card = baseBuild(rec, ...)
    if type(card) == "table" and type(rec) == "table" then inspOf[card] = rec end
    return card
  end
end
if type(baseCardFor) == "function" then
  HPI.CardFor = function(rec, ...)
    local card, why = baseCardFor(rec, ...)
    if type(card) == "table" and type(rec) == "table" then inspOf[card] = rec end
    return card, why
  end
end
if type(baseShow) == "function" then
  HPI.ShowTotals = function(card)
    local t = baseShow(card)
    if type(t) ~= "table" or type(card) ~= "table" or not HPI.IsHealerClass(card.class) then return t end
    local s = HPI.HealerFor(inspOf[card] or { class = card.class }, card)
    if not s then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    out.HEAL_POWER, out.MANA_POOL = s.hp, s.mana
    return out
  end
end



function HPI.HealerScore(card, class, spec)
  if type(card) ~= "table" or type(card.totals) ~= "table" then return nil end
  local about = card.partial == true
  if about and (type(card.need) ~= "table" or #card.need > (HPI.BOARD_ABOUT_MISSING or 3)) then return nil, true end
  spec = spec or card.spec
  if not HPI.IsHealerSpec(class, spec) then return nil, about end
  if not about and spec == card.spec and num(card.points) then
    local raw = HPI.ScoreRaw(card)
    return HPI.CapScore(raw), false, raw
  end
  local w = HPI.WeightsFor and HPI.WeightsFor(class, spec)
  if not w or not HPI.ScoreOf then return nil, about end
  local score, raw = HPI.ScoreOf(class, spec, HPI.StatPointsRaw(card.totals, w) + HPI.StatPointsRaw(card.ss, w))
  return score, about, raw
end






function HPI.HealerRows(db, opts)
  opts = type(opts) == "table" and opts or {}
  local rows, meta = {}, { total = 0, shown = 0, guessed = 0 }
  if type(db) ~= "table" then return rows, meta end
  local minLevel = opts.minLevel
  if minLevel == nil then minLevel = HPI.BOARD_MIN_LEVEL or 10 end
  if not num(minLevel) then minLevel = 0 end
  local search = type(opts.search) == "string" and opts.search:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
  local sep = HPI.NameSep and HPI.NameSep() or " "
  local own = type(opts.own) == "table" and opts.own or nil
  local ownKey = own and type(own.key) == "string" and own.key:lower() or nil
  local function consider(key, rec, card, isSelf)
    if type(card) ~= "table" or type(card.totals) ~= "table" then return end
    local class = card.class or rec.class
    if not HPI.IsHealerClass(class) then return end
    local spec, guessed = card.spec, card.guessed == true
    if not spec then spec, guessed = HPI.SpecFor(rec) end
    if not HPI.IsHealerSpec(class, spec) then return end
    local s = HPI.HealerFor(rec, card)
    if not s then return end
    local insp = type(rec.inspect) == "table" and rec.inspect or nil
    local level = num(rec.level) and rec.level or (insp and num(insp.level) and insp.level) or nil
    meta.total = meta.total + 1
    if not isSelf and minLevel > 0 and num(level) and level < minLevel then return end
    if opts.topLevelOnly and not (num(level) and level >= (HPI.MAX_LEVEL or 60)) then return end
    local name = (HPI.FullName and HPI.FullName(rec, sep)) or rec.name or key
    local guild = type(rec.guild) == "string" and rec.guild ~= "" and rec.guild or nil
    if search ~= "" and not (type(name) == "string" and name:lower():find(search, 1, true)) and
      not (guild and guild:lower():find(search, 1, true)) then return end
    if guessed then meta.guessed = meta.guessed + 1 end
    local score, about, raw = HPI.HealerScore(card, class, spec)
    rows[#rows + 1] = { key = key, name = name, class = class, spec = spec, guessed = guessed, level = level,
      ilvl = num(card.ilvl) and card.ilvl or nil, hp = s.hp, mana = s.mana, mp5 = s.mp5, number = score, scoreRaw = raw,
      about = about or nil, baseAbout = s.baseAbout or nil, self = isSelf or nil, guild = guild,
      t = num(card.t) and card.t or 0 }
    local r = HPI.LevelRow(rows[#rows])
    r.number = HPI.CapScore(r.rankRaw)
  end
  for key, p in pairs(type(db.players) == "table" and db.players or {}) do
    if type(p) == "table" and not (ownKey and type(key) == "string" and key:lower() == ownKey) then
      consider(key, p, p.pts, false)
    end
  end
  if own and own.key then
    local rec = type(own.rec) == "table" and own.rec or {}
    consider(own.key, rec, own.card, true)
  end
  table.sort(rows, function(a, b)
    if a.band ~= b.band then return a.band > b.band end
    if a.rankRaw ~= b.rankRaw then
      if a.rankRaw == nil then return false end
      if b.rankRaw == nil then return true end
      return a.rankRaw > b.rankRaw
    end
    if a.t ~= b.t then return a.t > b.t end
    local an, bn = a.name or "", b.name or ""
    if an ~= bn then return an < bn end
    return a.key < b.key
  end)
  local band, first = nil, 0
  meta.bands = {}
  for i, r in ipairs(rows) do
    if r.band ~= band then band, first = r.band, i - 1 end
    r.rank = i - first
    meta.bands[band] = r.rank
    if r.self then meta.ownRank = r.rank end
  end
  meta.shown = #rows
  return rows, meta
end
