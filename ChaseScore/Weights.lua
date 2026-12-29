











local ADDON, HPI = ...
HPI.WEIGHTS_VERSION = "edaa21374eae"
HPI.WEIGHT_SOURCE_WORDS = { sim = "wowsims Forever", pawn = "published Forever scales", healer_rule = "healing power and Intellect" }
HPI.WEIGHTS_FALLBACK = {}
HPI.WEIGHTS = {
  DRUID = {
    ["Balance"] = { src = "sim", w = { INT = 1, SPI = 0.1279, SPELL_POWER = 4.529, MP5 = 0.252, CRIT = 45.54, HIT = 43.59, SPELL_CRIT = 45.54, SPELL_HIT = 43.59, HASTE = 42.89, ARCANE_DAMAGE = 3.003, NATURE_DAMAGE = 1.526 } },
    ["Feral Combat"] = { src = "sim", w = { STR = 0.9315, AGI = 1, ATTACK_POWER = 0.3841, CRIT = 10.46, HIT = 7.448, HASTE = 4.418, EXPERTISE = 0.6, MH_DPS = 3.392 } },
    ["Restoration"] = { src = "sim", w = { INT = 1, SPI = 1.042, HEALING = 0.5283, MP5 = 1.277, CRIT = 5.611, SPELL_CRIT = 5.611, HASTE = 1.466 } },
    ["Bear"] = { src = "sim", w = { AGI = 0.7148, STA = 1, EXPERTISE = 0.4918, DEFENSE = 1.624, DODGE = 11.93, ARMOR = 0.1467, MH_DPS = 0.03337 } },
  },
  HUNTER = {
    ["Beast Mastery"] = { src = "sim", w = { AGI = 1, INT = 0.3664, RANGED_ATTACK_POWER = 0.3316, MP5 = 0.05391, CRIT = 13.05, HIT = 13.36, HASTE = 9.82, EXPERTISE = 0.4522, MH_DPS = 0.3957, OH_DPS = 0.1978, RANGED_DPS = 2.411 } },
    ["Marksmanship"] = { src = "sim", w = { AGI = 1, INT = 0.3716, RANGED_ATTACK_POWER = 0.3352, MP5 = 0.05856, CRIT = 12.77, HIT = 13.2, HASTE = 8.922, EXPERTISE = 0.2031, MH_DPS = 0, OH_DPS = 0, RANGED_DPS = 2.506 } },
    ["Survival"] = { src = "sim", w = { STR = 0.3914, AGI = 1, INT = 0.5558, ATTACK_POWER = 0.3558, RANGED_ATTACK_POWER = 0.1328, MP5 = 0.0376, CRIT = 16.36, HIT = 15.29, HASTE = 10.41, EXPERTISE = 0.9875, MH_DPS = 5.941, OH_DPS = 0.5022, RANGED_DPS = 0.3586 } },
  },
  MAGE = {
    ["Arcane"] = { src = "sim", w = { INT = 1, SPI = 0.3702, SPELL_POWER = 0.9997, MP5 = 0.3487, CRIT = 11.92, HIT = 15.32, SPELL_CRIT = 11.92, SPELL_HIT = 15.32, HASTE = 10.37, ARCANE_DAMAGE = 0.8918 } },
    ["Fire"] = { src = "sim", w = { INT = 1, SPI = 0.5964, SPELL_POWER = 1.452, MP5 = 1.025, CRIT = 20.15, HIT = 27.48, SPELL_CRIT = 20.15, SPELL_HIT = 27.48, HASTE = 11.37, FIRE_DAMAGE = 1.279 } },
    ["Frost"] = { src = "sim", w = { INT = 1, SPI = 0.3717, SPELL_POWER = 4.236, MP5 = 0.8357, CRIT = 41.16, HIT = 70.19, SPELL_CRIT = 41.16, SPELL_HIT = 70.19, HASTE = 57.79, FROST_DAMAGE = 4.236 } },
  },
  PALADIN = {
    ["Holy"] = { src = "sim", w = { INT = 1, SPI = 0.3429, HEALING = 0.464, MP5 = 1.468, CRIT = 10.31, SPELL_CRIT = 10.31, HASTE = 2.225 } },
    ["Protection"] = { src = "sim", w = { STR = 0.4612, AGI = 1, STA = 0.9218, ATTACK_POWER = 0.1967, SPELL_POWER = 0.6999, CRIT = 5.104, HIT = 13.34, HASTE = 4.579, EXPERTISE = 1.596, DEFENSE = 1.372, DODGE = 9.227, PARRY = 9.784, BLOCK = 5.915, BLOCK_VALUE = 0.2032, ARMOR = 0.03709, HOLY_DAMAGE = 0.6999, MH_DPS = 1.726 } },
    ["Retribution"] = { src = "sim", w = { STR = 1, AGI = 0.7062, INT = 0.4514, ATTACK_POWER = 0.4124, SPELL_POWER = 0.595, CRIT = 13.61, HIT = 24.33, HASTE = 9.919, EXPERTISE = 1.037, HOLY_DAMAGE = 0.595, MH_DPS = 6.862 } },
  },
  PRIEST = {
    ["Discipline"] = { src = "sim", w = { INT = 1, SPI = 0.6922, HEALING = 0.329, MP5 = 1.715, CRIT = 2.8, SPELL_CRIT = 2.8 } },
    ["Holy"] = { src = "sim", w = { INT = 1, SPI = 0.7845, HEALING = 0.7279, MP5 = 1.678, CRIT = 6.428, SPELL_CRIT = 6.428, HASTE = 0.5466 } },
    ["Shadow Magic"] = { src = "sim", w = { INT = 1, SPELL_POWER = 3.621, CRIT = 51.76, HIT = 29.52, SPELL_CRIT = 51.76, SPELL_HIT = 29.52, HASTE = 15.91, SHADOW_DAMAGE = 3.621 } },
  },
  ROGUE = {
    ["Assassination"] = { src = "sim", w = { STR = 0.5274, AGI = 1, ATTACK_POWER = 0.4794, CRIT = 13.94, HIT = 9.894, HASTE = 5.152, EXPERTISE = 0.9036, MH_DPS = 2.59, OH_DPS = 1.6 } },
    ["Combat"] = { src = "sim", w = { STR = 0.5741, AGI = 1, ATTACK_POWER = 0.5219, CRIT = 12.09, HIT = 10.65, HASTE = 6.757, EXPERTISE = 0.6028, MH_DPS = 9.86, OH_DPS = 1.89 } },
    ["Subtlety"] = { src = "sim", w = { STR = 0.5558, AGI = 1, ATTACK_POWER = 0.5053, CRIT = 12.23, HIT = 12.09, HASTE = 4.594, EXPERTISE = 0.7674, MH_DPS = 8.13, OH_DPS = 0.2726 } },
  },
  SHAMAN = {
    ["Elemental Combat"] = { src = "sim", w = { INT = 1, SPELL_POWER = 4.486, MP5 = 0.2533, CRIT = 50.29, HIT = 63.87, SPELL_CRIT = 50.29, SPELL_HIT = 63.87, HASTE = 60.11, NATURE_DAMAGE = 4.01 } },
    ["Enhancement"] = { src = "sim", w = { STR = 1, AGI = 0.6531, INT = 0.9543, ATTACK_POWER = 0.4545, SPELL_POWER = 0.6369, MP5 = 0.04555, CRIT = 17.88, HIT = 31.7, HASTE = 13.14, EXPERTISE = 1.484, MH_DPS = 7.221, OH_DPS = 3.61 } },
    ["Restoration"] = { src = "sim", w = { INT = 1, SPI = 0.8197, HEALING = 1.089, MP5 = 1.968, CRIT = 8.042, SPELL_CRIT = 8.042, HASTE = 9.093 } },
  },
  WARLOCK = {
    ["Affliction"] = { src = "sim", w = { INT = 1, SPELL_POWER = 4.433, MP5 = 0.2571, CRIT = 48.41, HIT = 21.51, SPELL_CRIT = 48.41, SPELL_HIT = 21.51, HASTE = 15.61, SHADOW_DAMAGE = 4.433 } },
    ["Demonology"] = { src = "sim", w = { INT = 1, SPI = 0.3429, SPELL_POWER = 2.008, MP5 = 0.9523, CRIT = 21.87, HIT = 27.21, SPELL_CRIT = 21.87, SPELL_HIT = 27.21, HASTE = 21.1, FIRE_DAMAGE = 0.1725, SHADOW_DAMAGE = 1.836 } },
    ["Destruction"] = { src = "sim", w = { INT = 1, SPI = 0.377, SPELL_POWER = 3.02, MP5 = 0.9677, CRIT = 30.7, HIT = 28.05, SPELL_CRIT = 30.7, SPELL_HIT = 28.05, HASTE = 24.69, FIRE_DAMAGE = 2.043, SHADOW_DAMAGE = 0.9769 } },
  },
  WARRIOR = {
    ["Arms"] = { src = "sim", w = { STR = 1, AGI = 0.8445, ATTACK_POWER = 0.4545, CRIT = 16.14, HIT = 22.8, HASTE = 6.846, EXPERTISE = 0.7008, MH_DPS = 7.3 } },
    ["Fury"] = { src = "sim", w = { STR = 1, AGI = 0.9106, ATTACK_POWER = 0.4545, CRIT = 17.15, HIT = 13.3, HASTE = 9.493, EXPERTISE = 0.9771, MH_DPS = 13.56, OH_DPS = 1.836 } },
    ["Protection"] = { src = "sim", w = { STR = 0.1335, AGI = 0.8407, STA = 1, HIT = 0.8388, EXPERTISE = 1.389, DEFENSE = 1.721, DODGE = 13.85, PARRY = 14.21, BLOCK_VALUE = 0.2385, ARMOR = 0.0482, MH_DPS = 0.4274 } },
  },
}
