




local ADDON, HPI = ...

HPI.TOTAL_TOKENS = { "STR", "AGI", "STA", "INT", "SPI", "ATTACK_POWER", "RANGED_ATTACK_POWER", "SPELL_POWER", "HEALING",
  "MP5", "CRIT", "HIT", "SPELL_CRIT", "SPELL_HIT", "HASTE", "EXPERTISE", "DEFENSE", "DODGE", "PARRY", "BLOCK",
  "BLOCK_VALUE", "ARMOR", "ARCANE_DAMAGE", "FIRE_DAMAGE", "FROST_DAMAGE", "NATURE_DAMAGE", "SHADOW_DAMAGE", "HOLY_DAMAGE" }

HPI.TOTAL_PCT = { CRIT = 14, HIT = 10, HASTE = 10, DODGE = 12, PARRY = 15, BLOCK = 5, SPELL_CRIT = 14, SPELL_HIT = 10 }

HPI.TOTAL_MAP = {
  ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
  ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI",
  ITEM_MOD_ATTACK_POWER_SHORT = "ATTACK_POWER", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "RANGED_ATTACK_POWER",
  ITEM_MOD_SPELL_POWER_SHORT = { "SPELL_POWER", "HEALING" }, ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SPELL_POWER",
  ITEM_MOD_SPELL_HEALING_DONE_SHORT = "HEALING",
  ITEM_MOD_POWER_REGEN0_SHORT = "MP5", ITEM_MOD_MANA_REGENERATION_SHORT = "MP5",
  ITEM_MOD_CRIT_RATING_SHORT = "CRIT", ITEM_MOD_CRIT_MELEE_RATING_SHORT = "CRIT", ITEM_MOD_HIT_RATING_SHORT = "HIT",
  ITEM_MOD_HIT_MELEE_RATING_SHORT = "HIT", ITEM_MOD_CRIT_SPELL_RATING_SHORT = "SPELL_CRIT",
  ITEM_MOD_HIT_SPELL_RATING_SHORT = "SPELL_HIT",
  ITEM_MOD_HASTE_RATING_SHORT = "HASTE", ITEM_MOD_HASTE_MELEE_RATING_SHORT = "HASTE",
  ITEM_MOD_EXPERTISE_RATING_SHORT = "EXPERTISE", ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEFENSE",
  ITEM_MOD_DODGE_RATING_SHORT = "DODGE", ITEM_MOD_PARRY_RATING_SHORT = "PARRY", ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK",
  ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCK_VALUE", RESISTANCE0_NAME = "ARMOR",
  ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "DPS",



  ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT = "ARCANE_DAMAGE", ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = "FIRE_DAMAGE",
  ITEM_MOD_FROST_DAMAGE_DONE_SHORT = "FROST_DAMAGE", ITEM_MOD_NATURE_DAMAGE_DONE_SHORT = "NATURE_DAMAGE",
  ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT = "SHADOW_DAMAGE", ITEM_MOD_HOLY_DAMAGE_DONE_SHORT = "HOLY_DAMAGE",
}






HPI.TOTAL_SHOW_MAP = {
  ITEM_MOD_HEALTH_SHORT = "HEALTH", ITEM_MOD_MANA_SHORT = "MANA",
  ITEM_MOD_HEALTH_REGEN_SHORT = "HP5", ITEM_MOD_HEALTH_REGENERATION_SHORT = "HP5",
  ITEM_MOD_SPELL_PENETRATION_SHORT = "SPELL_PEN", ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "FERAL_AP",
  RESISTANCE2_NAME = "FIRE_RES", RESISTANCE3_NAME = "NATURE_RES", RESISTANCE4_NAME = "FROST_RES",
  RESISTANCE5_NAME = "SHADOW_RES", RESISTANCE6_NAME = "ARCANE_RES",
}

HPI.STAT_ROWS = {
  { "STR", "Strength", false, "primary" }, { "AGI", "Agility", false, "primary" }, { "STA", "Stamina", false, "primary" },
  { "INT", "Intellect", false, "primary" }, { "SPI", "Spirit", false, "primary" },
  { "SPELL_POWER", "Spell power", false, "spell" }, { "HEALING", "Healing", false, "spell" },
  { "SPELL_CRIT", "Spell crit", true, "spell" }, { "SPELL_HIT", "Spell hit", true, "spell" },
  { "MP5", "Mana per 5", false, "spell" }, { "MANA", "Mana", false, "spell" },
  { "SPELL_PEN", "Spell penetration", false, "spell" },
  { "ARCANE_DAMAGE", "Arcane damage", false, "spell" }, { "FIRE_DAMAGE", "Fire damage", false, "spell" },
  { "FROST_DAMAGE", "Frost damage", false, "spell" }, { "NATURE_DAMAGE", "Nature damage", false, "spell" },
  { "SHADOW_DAMAGE", "Shadow damage", false, "spell" }, { "HOLY_DAMAGE", "Holy damage", false, "spell" },
  { "ATTACK_POWER", "Attack power", false, "melee" }, { "RANGED_ATTACK_POWER", "Ranged attack power", false, "melee" },
  { "FERAL_AP", "Feral attack power", false, "melee" },
  { "CRIT", "Crit", true, "melee" }, { "HIT", "Hit", true, "melee" }, { "HASTE", "Haste", true, "melee" },



  { "EXPERTISE", "Expertise", true, "melee" }, { "WEAPON_SKILL", "Weapon skill", false, "melee" },
  { "MH_DPS", "Main hand DPS", false, "melee", 1 }, { "OH_DPS", "Off hand DPS", false, "melee", 1 },
  { "RANGED_DPS", "Ranged DPS", false, "melee", 1 },
  { "ARMOR", "Armor", false, "def" }, { "DEFENSE", "Defense", false, "def" }, { "DODGE", "Dodge", true, "def" },
  { "PARRY", "Parry", true, "def" }, { "BLOCK", "Block", true, "def" }, { "BLOCK_VALUE", "Block value", false, "def" },
  { "HEALTH", "Health", false, "def" }, { "HP5", "Health per 5", false, "def" },
  { "FIRE_RES", "Fire resistance", false, "res" }, { "NATURE_RES", "Nature resistance", false, "res" },
  { "FROST_RES", "Frost resistance", false, "res" }, { "SHADOW_RES", "Shadow resistance", false, "res" },
  { "ARCANE_RES", "Arcane resistance", false, "res" },
}





HPI.AP_PER = {
  WARRIOR = { str = 2, agi = 0 }, PALADIN = { str = 2, agi = 0 }, HUNTER = { str = 1, agi = 1 },
  ROGUE = { str = 1, agi = 1 }, PRIEST = { str = 1, agi = 0 }, SHAMAN = { str = 2, agi = 0 },
  MAGE = { str = 1, agi = 0 }, WARLOCK = { str = 1, agi = 0 }, DRUID = { str = 2, agi = 0 },
}



function HPI.ApTotal(class, totals)
  local f = class and HPI.AP_PER[class]
  if type(f) ~= "table" or type(totals) ~= "table" then return nil end

  local ap, s, a = totals.ATTACK_POWER, totals.STR, totals.AGI
  if not (type(ap) == "number" and ap == ap) then ap = 0 end
  if not (type(s) == "number" and s == s) then s = 0 end
  if not (type(a) == "number" and a == a) then a = 0 end
  return ap + s * f.str + a * f.agi
end

local PRIMARY_CREDIT = { 1, 2, 3, 7 }



local OPT_SLOT = { [1] = "head", [3] = "shoulder", [7] = "legs" }
local BASE_SLOTS = { 5, 8, 9, 10, 15, 16 }

local function plainNum(v) return type(v) == "number" and v == v end





local function mapInto(raw, out, show)
  local dps, ok = nil, true
  local MAP, SHOW, PCT = HPI.TOTAL_MAP, HPI.TOTAL_SHOW_MAP, HPI.TOTAL_PCT
  for k, v in pairs(raw) do
    local tok = type(k) == "string" and MAP[k]
    local sh = not tok and type(k) == "string" and SHOW[k]
    if sh and plainNum(v) and v > 0 and (not show[sh] or v > show[sh]) then show[sh] = v end
    if tok then
      if not plainNum(v) then ok = false
      elseif v > 0 then
        if tok == "DPS" then dps = math.max(dps or 0, v)
        elseif type(tok) == "table" then
          for _, t in ipairs(tok) do
            local x = PCT[t] and v / PCT[t] or v

            if not out[t] or x > out[t] then out[t] = x end
          end
        else
          local x = PCT[tok] and v / PCT[tok] or v
          if not out[tok] or x > out[tok] then out[tok] = x end
        end
      end
    end
  end
  return dps, ok
end
function HPI.MapItemStats(raw)
  local out, show = {}, {}
  if type(raw) ~= "table" then return out, nil, false, show end
  local okIter, dps, ok = pcall(mapInto, raw, out, show)
  if not okIter then return {}, nil, false, {} end
  return out, dps, ok, show
end


function HPI.BlankEnchant(link)
  if type(link) ~= "string" then return nil end
  local out, n = link:gsub("item:(%-?%d+):%-?%d*", "item:%1:", 1)
  if n == 0 then return nil end
  return out
end





function HPI.ItemStatsFor(item, slot, reader, enchCounted, ctx)
  if type(item) ~= "table" or type(item.link) ~= "string" then return nil, "no link" end
  local okr, raw = pcall(reader, item.link)
  if not okr or raw == nil then return nil, "not cached" end
  local stats, dps, ok, show = HPI.MapItemStats(raw)
  if not ok then return nil, "not plain" end
  if not enchCounted then
    local e = HPI.ENCHANT_STATS and plainNum(item.ench) and HPI.ENCHANT_STATS[item.ench]
    for t, v in pairs(e or {}) do stats[t] = (stats[t] or 0) + v end
  end
  local sim = HPI.SIM_ITEM and HPI.SIM_ITEM[tonumber(item.id) or tonumber(item.link:match("item:(%d+)")) or -1]
  if sim then stats[sim] = 1 end
  if dps then
    if slot == 16 then stats.MH_DPS = dps
    elseif slot == 17 and item.cls == HPI.Rules.CLASS_WEAPON then stats.OH_DPS = dps
    elseif slot == 18 then stats.RANGED_DPS = dps end
  end
  local onUse
  if HPI.TrinketOnUse then
    local okT, res = pcall(HPI.TrinketOnUse, item, slot, ctx)
    if okT and type(res) == "table" and type(res.stats) == "table" then
      onUse = res
      for t, v in pairs(res.stats) do if plainNum(v) then stats[t] = (stats[t] or 0) + v end end
    end
  end
  return stats, show, onUse
end




function HPI.GearTotals(insp, reader, enchCounted, ctx)
  local res = { t = {}, partial = false, missing = 0, extra = {} }
  if type(insp) ~= "table" or type(insp.items) ~= "table" then res.partial = true; return res end
  local present, empty = insp.present or {}, insp.empty or {}
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do
    local it = insp.items[slot]
    if type(it) == "table" then
      local st, sh, onUse = HPI.ItemStatsFor(it, slot, reader, enchCounted, ctx)
      if st then
        for t, v in pairs(st) do res.t[t] = (res.t[t] or 0) + v end
        for t, v in pairs(type(sh) == "table" and sh or {}) do res.extra[t] = (res.extra[t] or 0) + v end
        if onUse then res.onUse = res.onUse or {}; res.onUse[slot] = onUse end
      else
        res.partial, res.missing = true, res.missing + 1


        local id = tonumber(it.id) or tonumber(tostring(it.link):match("item:(%d+)"))
        if id then res.need = res.need or {}; res.need[#res.need + 1] = id end
      end
    elseif present[slot] then
      res.partial, res.missing = true, res.missing + 1
    elseif not empty[slot] then
      res.partial = true
    end
  end
  return res
end

local function twoHander(it) return type(it) == "table" and it.loc == "INVTYPE_2HWEAPON" end



function HPI.AvgItemLevel(insp)
  if type(insp) ~= "table" or type(insp.items) ~= "table" then return nil, true end
  local sum, n, partial = 0, 0, false
  local present = insp.present or {}
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do
    local it = insp.items[slot]
    if type(it) == "table" and plainNum(it.ilvl) and it.ilvl > 0 then
      sum, n = sum + it.ilvl, n + 1
      if slot == 16 and twoHander(it) and not insp.items[17] and not present[17] then sum, n = sum + it.ilvl, n + 1 end
    elseif type(it) == "table" or present[slot] then
      partial = true
    end
  end
  if n == 0 then return nil, true end
  return sum / n, partial
end

local function worn(insp, slot) return type(insp.items[slot]) == "table" or (insp.present or {})[slot] == true end
local function enchanted(insp, slot)
  local it = insp.items[slot]
  return type(it) == "table" and plainNum(it.ench) and it.ench > 0
end


function HPI.EnchantSlots(class, insp)
  local x, y = 0, 0
  if type(insp) ~= "table" or type(insp.items) ~= "table" then return 0, 0 end
  local function count(slot)
    y = y + 1
    if enchanted(insp, slot) then x = x + 1 end
  end
  for _, slot in ipairs(BASE_SLOTS) do if worn(insp, slot) then count(slot) end end
  local oh = insp.items[17]
  if type(oh) == "table" and (oh.loc == "INVTYPE_SHIELD" or oh.cls == HPI.Rules.CLASS_WEAPON) then count(17) end
  local r = insp.items[18]
  if class == "HUNTER" and type(r) == "table" and r.cls == HPI.Rules.CLASS_WEAPON and HPI.Rules.RANGED_SUBS[r.sub] then
    count(18)
  end
  local level = plainNum(insp.level) and insp.level or nil
  local O, from = HPI.ENCHANT_OPTIONS or {}, HPI.ENCHANT_SLOT_FROM or {}
  local counted = {}
  for _, slot in ipairs(PRIMARY_CREDIT) do
    local name = OPT_SLOT[slot]
    local cost = name and O[name] and O[name][1] and worn(insp, slot) and level and level >= (from[name] or 1)
    if cost then count(slot); counted[slot] = true
    elseif enchanted(insp, slot) then x, y = x + 1, y + 1; counted[slot] = true end
  end
  return x, y, counted
end





local SLOT_OPT = { [1] = "head", [3] = "shoulder", [7] = "legs", [5] = "chest", [8] = "feet", [9] = "wrist",
  [10] = "hands", [15] = "back", [16] = "weapon", [18] = "weapon" }
function HPI.EnchantOptionKey(slot, it)
  if slot == 17 then
    if type(it) == "table" and it.loc == "INVTYPE_SHIELD" then return "shield" end
    if type(it) == "table" and it.cls == (HPI.Rules and HPI.Rules.CLASS_WEAPON) then return "weapon" end
    return nil
  end
  return SLOT_OPT[slot]
end
local function fits(key, eid, it)
  if key ~= "weapon" then return true end
  local m = (HPI.ENCHANT_WMASK or {})[eid]
  if not plainNum(m) or m == -1 or m == 0 then return true end
  local sub = type(it) == "table" and plainNum(it.sub) and it.sub or nil
  if not sub then return true end
  return math.floor(m / 2 ^ sub) % 2 == 1
end
local function enchValue(eid, w)
  local st = HPI.ENCHANT_STATS and HPI.ENCHANT_STATS[eid]
  if type(st) ~= "table" then return nil end
  local v = 0
  for k, n in pairs(st) do if plainNum(n) and plainNum(w[k]) then v = v + n * w[k] end end
  return v
end


function HPI.EnchantBest(class, spec, insp)
  if type(insp) ~= "table" or type(insp.items) ~= "table" then return nil, {} end
  local _, _, counted = HPI.EnchantSlots(class, insp)
  local base = {}
  for _, s in ipairs(BASE_SLOTS) do if worn(insp, s) then base[s] = true end end
  local oh, r = insp.items[17], insp.items[18]
  if type(oh) == "table" and (oh.loc == "INVTYPE_SHIELD" or oh.cls == HPI.Rules.CLASS_WEAPON) then base[17] = true end
  if class == "HUNTER" and type(r) == "table" and r.cls == HPI.Rules.CLASS_WEAPON and HPI.Rules.RANGED_SUBS[r.sub] then
    base[18] = true
  end
  for s in pairs(counted or {}) do base[s] = true end
  local w = HPI.WeightsFor and HPI.WeightsFor(class, spec) or nil
  local nb = w and 0 or nil
  local out = {}
  for slot in pairs(base) do
    local it = insp.items[slot]
    if not enchanted(insp, slot) then out[slot] = { missing = true }
    else
      local d = { id = it.ench }
      local key = HPI.EnchantOptionKey(slot, it)
      local mine = w and enchValue(it.ench, w) or nil
      if w and key and mine then
        local bestId, bestV = nil, -1
        for _, e in ipairs((HPI.ENCHANT_OPTIONS or {})[key] or {}) do
          if fits(key, e, it) and not (HPI.NotInGame and HPI.NotInGame("enchant", e)) then
            local v = enchValue(e, w)
            if v and v > bestV + 1e-9 then bestId, bestV = e, v end
          end
        end
        if mine >= bestV - 1e-9 then d.best = true; nb = nb + 1
        else d.best = false; d.better = bestId end
      end
      out[slot] = d
    end
  end
  return nb, out
end
