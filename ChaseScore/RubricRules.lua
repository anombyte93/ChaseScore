 
 
local ADDON, HPI = ...
local R = {}
HPI.Rules = R

 
R.STAT_MAP = {
  ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
  ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI",
  ITEM_MOD_ATTACK_POWER_SHORT = "ATTACK_POWER", ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "ATTACK_POWER",
  ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "RANGED_ATTACK_POWER",
  ITEM_MOD_SPELL_POWER_SHORT = "SPELL_POWER", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SPELL_POWER",
  ITEM_MOD_SPELL_HEALING_DONE_SHORT = "HEALING",
  ITEM_MOD_HIT_RATING_SHORT = "HIT", ITEM_MOD_HIT_SPELL_RATING_SHORT = "HIT",
  ITEM_MOD_CRIT_RATING_SHORT = "CRIT", ITEM_MOD_CRIT_SPELL_RATING_SHORT = "CRIT",
  ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEFENSE",
  ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK", ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCK",
  ITEM_MOD_POWER_REGEN0_SHORT = "MP5",
}

R.STAT_NAMES = {
  STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit",
  ATTACK_POWER = "Attack Power", RANGED_ATTACK_POWER = "Ranged Attack Power", SPELL_POWER = "Spell Power",
  HEALING = "Healing", HIT = "Hit", CRIT = "Crit", DEFENSE = "Defense", BLOCK = "Block", MP5 = "Mana per 5",
  ARMOR = "Armor", WEAPON_DPS = "weapon damage", RANGED_WEAPON_DPS = "ranged weapon damage",
  ARCANE_DAMAGE = "Arcane Damage", FIRE_DAMAGE = "Fire Damage", FROST_DAMAGE = "Frost Damage",
  NATURE_DAMAGE = "Nature Damage", SHADOW_DAMAGE = "Shadow Damage",
}

 
R.READ_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
R.SLOT_NAMES = { [1] = "head", [2] = "neck", [3] = "shoulder", [5] = "chest", [6] = "waist", [7] = "legs",
  [8] = "feet", [9] = "wrist", [10] = "hands", [11] = "ring", [12] = "ring", [13] = "trinket", [14] = "trinket",
  [15] = "back", [16] = "main hand", [17] = "off hand", [18] = "ranged" }
 
R.EXPECTED_SLOTS = { head = 1, neck = 2, shoulder = 3, chest = 5, waist = 6, legs = 7, feet = 8, wrist = 9, hands = 10,
  finger1 = 11, finger2 = 12, trinket1 = 13, trinket2 = 14, back = 15, mainhand = 16, ranged_hunter = 18 }

 
R.CLASS_WEAPON, R.CLASS_ARMOR = 2, 4
R.SUB_DAGGER = 15
R.RANGED_SUBS = { [2] = true, [3] = true, [18] = true }  
R.ONE_HAND_LOCS = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true }

 
R.WEAPON_RULES = {
  WARRIOR = { Arms = { code = "TWOHAND", from = 20 }, Fury = { code = "NO_SHIELD", from = 20 },
    Protection = { code = "SHIELD", from = 30 } },
  PALADIN = { Retribution = { code = "TWOHAND", from = 20 }, Protection = { code = "SHIELD", from = 30 } },
  HUNTER = { ["Beast Mastery"] = { code = "RANGED", from = 10 }, Marksmanship = { code = "RANGED", from = 10 },
    Survival = { code = "RANGED", from = 10 } },
  ROGUE = { Assassination = { code = "DAGGERS", from = 0 }, Combat = { code = "MH_DAGGER", from = 0, info = true } },
  DRUID = { ["Feral Combat"] = { code = "NO_CASTER_WEAPON", from = 20 } },
}

 
R.ENCHANT_SLOTS = {
  mainhand = { slot = 16 }, offhand_weapon = { slot = 17, weapon = true }, shield = { slot = 17, shield = true },
  held_offhand = { slot = 17, holdable = true }, chest = { slot = 5 }, wrist = { slot = 9 }, hands = { slot = 10 },
  feet = { slot = 8 }, back = { slot = 15 }, neck = { slot = 2 }, head = { slot = 1 }, legs = { slot = 7 },
  shoulder = { slot = 3 }, boots = { slot = 8 },
}

 
R.HEAL_TREE = { PRIEST = "Holy", PALADIN = "Holy", DRUID = "Restoration", SHAMAN = "Restoration" }
R.MELEE_TREE = { PALADIN = "Retribution", SHAMAN = "Enhancement", DRUID = "Feral Combat" }
R.PROT_TREE = { WARRIOR = "Protection", PALADIN = "Protection" }

R.CLASS_NAMES = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }

 
function R.ScopeBorrowed(scope)
  if type(scope) ~= "string" then return false end
  return scope:find("borrowed", 1, true) ~= nil or scope == "class line" or scope:find("only list", 1, true) ~= nil
end

 
function R.StatTokens(stats)
  local set, out = {}, {}
  if type(stats) ~= "table" then return out end
  for k, v in pairs(stats) do
    local tok = type(k) == "string" and R.STAT_MAP[k]
    if tok and type(v) == "number" and v > 0 and not set[tok] then set[tok] = true; out[#out + 1] = tok end
  end
  table.sort(out)
  return out
end
