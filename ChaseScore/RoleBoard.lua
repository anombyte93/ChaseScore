

















local ADDON, HPI = ...

local floor = math.floor
local function round(x) return floor(x + 0.5) end
local function num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

HPI.ROLE_ORDER = { "tank", "dps", "heal" }
HPI.ROLE_LABEL = { tank = "Tank", dps = "DPS", heal = "Healer" }
HPI.ROLE_PLURAL = { tank = "tanks", dps = "damage dealers", heal = "healers" }

HPI.ROLE_TANK_SPECS = { WARRIOR = { Protection = true }, PALADIN = { Protection = true }, DRUID = { ["Feral Combat"] = true, Bear = true } }
HPI.ROLE_EITHER = { DRUID = { ["Feral Combat"] = true } }
HPI.ROLE_BANDS = {
  { key = "all", label = "All levels" },
  { key = "60", label = "60", lo = 60, hi = 999 },
  { key = "50", label = "50-59", lo = 50, hi = 59 },
  { key = "40", label = "40-49", lo = 40, hi = 49 },
  { key = "30", label = "30-39", lo = 30, hi = 39 },
  { key = "low", label = "Under 30", lo = 0, hi = 29 },
}
HPI.ROLE_BEAR_WORDS = "published Forever scales (Feral tank)"



HPI.ROLE_BEAR_WEIGHTS = { STR = 0.3, AGI = 0.48, STA = 1, INT = 0.1, SPI = 0.05, ATTACK_POWER = 0.1, HEALING = 0.025, MP5 = 0.3, CRIT = 3.4, HIT = 3.001, HASTE = 2.489, DEFENSE = 0.9, DODGE = 3.587, ARMOR = 0.1, NATURE_DAMAGE = 0.025, MH_DPS = 5, OH_DPS = 5 }


if HPI.WEIGHTS and HPI.WEIGHTS.DRUID and HPI.WEIGHTS.DRUID.Bear then
  HPI.ROLE_BEAR_WEIGHTS, HPI.ROLE_BEAR_WORDS = HPI.WEIGHTS.DRUID.Bear.w, HPI.WEIGHT_SOURCE_WORDS and HPI.WEIGHT_SOURCE_WORDS.sim
end

local function specsOf(class)
  local c = HPI.Rubric and HPI.Rubric.classes and class and HPI.Rubric.classes[class]
  return c and c.tree_order or {}
end


function HPI.RolesOfSpec(class, spec)
  local out = {}
  if type(spec) ~= "string" then return out end
  if HPI.IsHealerSpec and HPI.IsHealerSpec(class, spec) then out.heal = true; return out end
  local t = HPI.ROLE_TANK_SPECS[class]
  if t and t[spec] then
    out.tank = true
    local e = HPI.ROLE_EITHER[class]
    if e and e[spec] then out.dps = true end
    return out
  end
  out.dps = true
  return out
end


function HPI.RolesOfClass(class)
  local out = {}
  for _, s in ipairs(specsOf(class)) do for r in pairs(HPI.RolesOfSpec(class, s)) do out[r] = true end end
  return out
end


function HPI.RoleClasses(role)
  local out = {}
  for _, c in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    if HPI.RolesOfClass(c)[role] then out[#out + 1] = c end
  end
  return out
end



local bearKit, bearBis
function HPI.RoleBearKit()
  if HPI.SIM_SPECS and HPI.SIM_SPECS["DRUID:Bear"] then return HPI.BisKit("DRUID", "Bear") or {} end
  if not bearKit then
    local L = HPI.BiS and HPI.BiS.lists and HPI.BiS.lists["druid/tank"]
    bearKit = L and L[60] and HPI.KitFrom and HPI.KitFrom("DRUID", L[60], HPI.ROLE_BEAR_WEIGHTS) or {}
  end
  return bearKit
end
function HPI.RoleBearBisRaw()
  bearBis = bearBis or HPI.KitRaw(HPI.RoleBearKit(), HPI.ROLE_BEAR_WEIGHTS)
  return bearBis
end


local function scoreWith(totals, w, bis, ss, sx)
  if type(totals) ~= "table" or type(w) ~= "table" or not num(bis) or bis <= 0 or not HPI.StatPointsRaw then return nil end
  local raw = HPI.StatPointsRaw(totals, w) + HPI.StatPointsRaw(ss, w)

  local ex = type(sx) == "table" and not totals.EXPERTISE and num(sx.EXPERTISE) and sx.EXPERTISE or 0
  raw = raw + ex * (HPI.EXPERTISE_RATING_PER_PCT or 0) * (w.EXPERTISE or 0)
  return num(raw) and round(raw / bis * 1000) or nil
end



local function usableTotals(card)
  if type(card) ~= "table" or type(card.totals) ~= "table" then return nil end
  if not card.partial then return card.totals, false end
  local need = type(card.need) == "table" and #card.need or nil
  if need and need <= (HPI.BOARD_ABOUT_MISSING or 3) then return card.totals, true end
  return nil
end


local memo = setmetatable({}, { __mode = "k" })
local function cached(card, what, w, fn)
  local m = memo[card]
  if not m then m = {}; memo[card] = m end
  local e = m[what]
  if e and e.w == w then return e.v, e.s end
  local v, s = fn()
  m[what] = { w = w, v = v, s = s }
  return v, s
end


function HPI.RoleTankScore(class, card)
  local totals, about = usableTotals(card)
  if not totals then return nil end
  if class == "DRUID" then
    local v = cached(card, "bear", HPI.ROLE_BEAR_WEIGHTS, function()
      return scoreWith(totals, HPI.ROLE_BEAR_WEIGHTS, HPI.RoleBearBisRaw(), card.ss, card.sx)
    end)
    return v, "Feral Combat", about
  end
  local t = HPI.ROLE_TANK_SPECS[class]
  local spec = t and next(t)
  if not spec then return nil end
  local w = HPI.WeightsFor and HPI.WeightsFor(class, spec)
  local v = cached(card, "tank", w, function() return scoreWith(totals, w, HPI.BisRaw and HPI.BisRaw(class, spec), card.ss, card.sx) end)
  return v, spec, about
end


function HPI.RoleDpsScore(class, card)
  local totals, about = usableTotals(card)
  if not totals then return nil end
  local best, bestSpec
  for _, spec in ipairs(specsOf(class)) do
    if HPI.RolesOfSpec(class, spec).dps then
      local w = HPI.WeightsFor and HPI.WeightsFor(class, spec)
      local v = cached(card, "dps:" .. spec, w, function()
        return scoreWith(totals, w, HPI.BisRaw and HPI.BisRaw(class, spec), card.ss, card.sx)
      end)
      if num(v) and (not best or v > best) then best, bestSpec = v, spec end
    end
  end
  return best, bestSpec, about
end


function HPI.RoleSpecState(rec, card)
  if type(card) == "table" and card.guessed == false and card.spec then return "known" end
  local v = type(rec) == "table" and rec.verdict
  if type(v) == "table" and type(v.spec) == "string" and v.spec ~= "" then
    return v.specGuessed == true and "guessed" or "known"
  end
  return "unknown"
end


local function bandOf(key)
  for _, b in ipairs(HPI.ROLE_BANDS) do if b.key == key then return b end end
  return HPI.ROLE_BANDS[1]
end

local function seenInto(r, rec)
  if not HPI.LastSeen or type(rec) ~= "table" then return end
  local ls = HPI.LastSeen(rec)
  if ls then r.zone, r.sub, r.seenT, r.seenBy, r.seenAny, r.layer = ls.zone, ls.sub, ls.t, ls.by, true, ls.layer end
end



local function tankDps(db, role, opts, out, meta)
  if not HPI.BoardRows then return end
  local own = type(opts.own) == "table" and opts.own or nil
  local base, bm = HPI.BoardRows(db, { tab = "points", own = own, minLevel = opts.minLevel, search = opts.search })
  meta.lowHidden = type(bm) == "table" and bm.lowHidden or 0
  local players = type(db.players) == "table" and db.players or {}
  for _, b in ipairs(base or {}) do
    local rec = b.self and own and own.rec or players[b.key]
    local card = b.self and own and own.card or (type(rec) == "table" and rec.pts or nil)
    local state = (b.guessed == false and b.spec) and "known" or HPI.RoleSpecState(rec, card)
    local r
    if state ~= "unknown" then
      local roles = HPI.RolesOfSpec(b.class, b.spec)
      if roles[role] then
        r = b
        r.score, r.points = b.points, nil
        r.guessed = state == "guessed" or nil
        local e = HPI.ROLE_EITHER[b.class]
        if e and e[b.spec] then
          r.either = true
          if role == "tank" then
            local v, _, about = HPI.RoleTankScore(b.class, card)
            r.score, r.scoreRaw, r.about = v, v, about or nil
          end
        end
      end
    elseif opts.showUnknown ~= false and HPI.RolesOfClass(b.class)[role] then
      r = b
      r.points = nil
      local v, spec, about
      if role == "tank" then v, spec, about = HPI.RoleTankScore(b.class, card)
      else v, spec, about = HPI.RoleDpsScore(b.class, card) end
      r.score, r.scoreRaw, r.spec, r.about, r.unknown, r.guessed = v, v, spec, about or nil, true, true
      if not v then r.score = nil end
    end
    if r then out[#out + 1] = r end
  end
end



local function healers(db, opts, out, meta)
  if not HPI.HealerRows then return end
  local own = type(opts.own) == "table" and opts.own or nil
  local hrows = HPI.HealerRows(db, { minLevel = opts.minLevel, own = own, search = opts.search })
  local players = type(db.players) == "table" and db.players or {}
  local have = {}
  for _, h in ipairs(hrows or {}) do
    local rec = h.self and own and own.rec or players[h.key]
    local card = h.self and own and own.card or (type(rec) == "table" and rec.pts or nil)
    local state = HPI.RoleSpecState(rec, card)
    if not (state == "unknown" and opts.showUnknown == false) then
      local r = {}
      for k, v in pairs(h) do r[k] = v end
      r.score, r.number = h.number, nil
      r.guessed = (state ~= "known") or nil
      r.unknown = state == "unknown" or nil
      seenInto(r, rec)
      out[#out + 1] = r
    end
    have[h.key] = true
  end
  if opts.showUnknown == false then return end
  local minLevel = opts.minLevel
  if minLevel == nil then minLevel = HPI.BOARD_MIN_LEVEL or 10 end
  if not num(minLevel) then minLevel = 0 end
  local search = type(opts.search) == "string" and opts.search:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
  local sep = HPI.NameSep and HPI.NameSep() or " "
  local ownKey = own and type(own.key) == "string" and own.key:lower() or nil
  local function consider(key, rec, card, isSelf)
    if have[key] or type(rec) ~= "table" or type(card) ~= "table" then return end
    local class = card.class or rec.class
    if not (HPI.IsHealerClass and HPI.IsHealerClass(class)) then return end
    if HPI.RoleSpecState(rec, card) ~= "unknown" then return end
    local s = HPI.HealerFor and HPI.HealerFor(rec, card)
    if not s then return end
    local insp = type(rec.inspect) == "table" and rec.inspect or nil
    local level = num(rec.level) and rec.level or (insp and num(insp.level) and insp.level) or nil
    if not isSelf and minLevel > 0 and num(level) and level < minLevel then return end
    local name = (HPI.FullName and HPI.FullName(rec, sep)) or rec.name or key
    local guild = type(rec.guild) == "string" and rec.guild ~= "" and rec.guild or nil
    if search ~= "" and not (type(name) == "string" and name:lower():find(search, 1, true)) and
      not (guild and guild:lower():find(search, 1, true)) then return end
    local healSpec
    for _, sp in ipairs(specsOf(class)) do if HPI.IsHealerSpec(class, sp) then healSpec = sp; break end end
    local score, about, raw = HPI.HealerScore(card, class, healSpec)
    local r = { key = key, name = name, class = class, spec = healSpec, guessed = true, unknown = true, level = level,
      ilvl = num(card.ilvl) and card.ilvl or nil, hp = s.hp, mana = s.mana, mp5 = s.mp5, score = score, scoreRaw = raw,
      about = about or nil, baseAbout = s.baseAbout or nil, self = isSelf or nil, guild = guild,
      t = num(card.t) and card.t or 0 }
    seenInto(r, rec)
    out[#out + 1] = r
  end
  for key, p in pairs(players) do
    if type(p) == "table" and not (ownKey and type(key) == "string" and key:lower() == ownKey) then
      consider(key, p, p.pts, false)
    end
  end
  if own and own.key then consider(own.key, type(own.rec) == "table" and own.rec or {}, own.card, true) end
end

function HPI.RoleRows(db, role, opts)
  opts = type(opts) == "table" and opts or {}
  local rows, meta = {}, { total = 0, shown = 0, guessed = 0, unknown = 0, classes = {}, lowHidden = 0 }
  if type(db) ~= "table" or not HPI.ROLE_LABEL[role] then return rows, meta end
  local all = {}
  if role == "heal" then healers(db, opts, all, meta) else tankDps(db, role, opts, all, meta) end
  meta.total = #all
  local band = bandOf(opts.band)
  local function cmp(a, b)
    if a.band ~= b.band then return a.band > b.band end
    local sa, sb = a.rankRaw, b.rankRaw
    if sa ~= sb then
      if sa == nil then return false end
      if sb == nil then return true end
      return sa > sb
    end
    if (a.t or 0) ~= (b.t or 0) then return (a.t or 0) > (b.t or 0) end
    local an, bn = a.name or "", b.name or ""
    if an ~= bn then return an < bn end
    return tostring(a.key) < tostring(b.key)
  end
  for _, r in ipairs(all) do
    local raw = r.scoreRaw or r.score
    r.scoreRaw = raw
    HPI.LevelRow(r, role == "tank" and r.class == "DRUID" and "Bear" or nil)
    r.score = HPI.CapScore(r.rankRaw)
    if r.self then meta.ownRow = r end
    local inBand = not band.lo or (num(r.level) and r.level >= band.lo and r.level <= band.hi)
    if inBand then
      if r.class then meta.classes[r.class] = (meta.classes[r.class] or 0) + 1 end
      if not opts.class or r.class == opts.class then rows[#rows + 1] = r end
    end
  end
  table.sort(rows, cmp)



  local n, at = 0, nil
  for _, r in ipairs(rows) do
    if r.band ~= at then n, at = 0, r.band end
    if r.unknown then r.rank = nil; meta.unknown = meta.unknown + 1
    else
      n = n + 1
      r.rank = n
      if r.guessed then meta.guessed = meta.guessed + 1 end
    end
    if r.self then meta.ownRank = r.rank end
  end
  meta.shown = #rows
  return rows, meta
end


function HPI.RoleBoardOf(class, spec)
  local r = HPI.RolesOfSpec(class, spec)
  if r.heal then return "heal" elseif r.tank then return "tank" elseif r.dps then return "dps" end
  return nil
end
