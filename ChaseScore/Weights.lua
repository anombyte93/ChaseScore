









local ADDON, HPI = ...
HPI.WEIGHTS_VERSION = "c5b152361223"
HPI.WEIGHT_SOURCE_WORDS = { sim = "wowsims Forever", pawn = "published Forever scales", healer_rule = "healing power and Intellect" }
HPI.WEIGHTS_FALLBACK = {}
HPI.WEIGHTS = {
  DRUID = {
    ["Balance"] = { src = "pawn", w = { AGI = 0.083, STA = 0.167, INT = 1, SPI = 0.933, SPELL_POWER = 1.667, MP5 = 1.667, CRIT = 28, HIT = 16.137, SPELL_CRIT = 28, SPELL_HIT = 16.137, DEFENSE = 0.125, DODGE = 0.786, PARRY = 0.786, ARMOR = 0.008, ARCANE_DAMAGE = 1.067, NATURE_DAMAGE = 0.716 } },
    ["Feral Combat"] = { src = "pawn", w = { STR = 1, AGI = 0.769, STA = 0.231, INT = 0.077, SPI = 0.038, ATTACK_POWER = 0.308, HEALING = 0.019, MP5 = 0.231, CRIT = 3.923, HIT = 4.401, HASTE = 2.656, DEFENSE = 0.058, DODGE = 0.363, PARRY = 0.363, ARMOR = 0.015, MH_DPS = 4.615, OH_DPS = 4.615 } },
    ["Restoration"] = { src = "pawn", w = { AGI = 0.063, STA = 0.125, INT = 1, SPI = 0.938, HEALING = 1.513, MP5 = 1.75, CRIT = 6, SPELL_CRIT = 6 } },
  },
  HUNTER = {
    ["Beast Mastery"] = { src = "pawn", w = { STR = 0.05, AGI = 1, STA = 0.1, INT = 0.8, SPI = 0.7, ATTACK_POWER = 0.43, RANGED_ATTACK_POWER = 0.43, MP5 = 1.3, CRIT = 6.8, HIT = 9.379, HASTE = 4.015, DEFENSE = 0.075, DODGE = 0.472, PARRY = 0.472, ARMOR = 0.005, MH_DPS = 2, OH_DPS = 2, RANGED_DPS = 6 } },
    ["Marksmanship"] = { src = "pawn", w = { STR = 0.05, AGI = 1, STA = 0.1, INT = 0.8, SPI = 0.7, ATTACK_POWER = 0.55, RANGED_ATTACK_POWER = 0.55, MP5 = 1.3, CRIT = 5.1, HIT = 9.379, HASTE = 3.212, DEFENSE = 0.075, DODGE = 0.472, PARRY = 0.472, ARMOR = 0.005, MH_DPS = 2, OH_DPS = 2, RANGED_DPS = 6.5 } },
    ["Survival"] = { src = "pawn", w = { STR = 0.3, AGI = 1, STA = 0.3, INT = 0.8, SPI = 0.35, ATTACK_POWER = 0.55, RANGED_ATTACK_POWER = 0.55, MP5 = 2, CRIT = 5.525, HIT = 9.379, HASTE = 3.212, DEFENSE = 0.075, DODGE = 0.472, PARRY = 0.472, ARMOR = 0.005, MH_DPS = 6, OH_DPS = 6, RANGED_DPS = 6 } },
  },
  MAGE = {
    ["Arcane"] = { src = "pawn", w = { AGI = 0.083, STA = 0.167, INT = 1, SPI = 0.833, SPELL_POWER = 1.667, MP5 = 1.25, CRIT = 15, HIT = 11.6, SPELL_CRIT = 15, SPELL_HIT = 11.6, DEFENSE = 0.125, DODGE = 0.787, PARRY = 0.787, ARMOR = 0.008, ARCANE_DAMAGE = 1.583, FIRE_DAMAGE = 0.167, FROST_DAMAGE = 0.167 } },
    ["Fire"] = { src = "pawn", w = { AGI = 0.111, STA = 0.222, INT = 1, SPI = 0.944, SPELL_POWER = 2.222, MP5 = 1.667, CRIT = 16, HIT = 16.533, SPELL_CRIT = 16, SPELL_HIT = 16.533, DEFENSE = 0.167, DODGE = 1.049, PARRY = 1.049, ARMOR = 0.011, ARCANE_DAMAGE = 0.373, FIRE_DAMAGE = 2.111, FROST_DAMAGE = 0.711 } },
    ["Frost"] = { src = "pawn", w = { AGI = 0.111, STA = 0.222, INT = 1, SPI = 0.611, SPELL_POWER = 2.222, MP5 = 1.667, CRIT = 15, HIT = 21.689, SPELL_CRIT = 15, SPELL_HIT = 21.689, DEFENSE = 0.167, DODGE = 1.049, PARRY = 1.049, ARMOR = 0.011, ARCANE_DAMAGE = 0.289, FIRE_DAMAGE = 0.111, FROST_DAMAGE = 2.111 } },
  },
  PALADIN = {
    ["Holy"] = { src = "pawn", w = { AGI = 0.05, STA = 0.1, INT = 1, SPI = 0.4, HEALING = 0.54, MP5 = 0.95, CRIT = 6, SPELL_CRIT = 6 } },
    ["Protection"] = { src = "pawn", w = { STR = 0.4, AGI = 0.6, STA = 1, INT = 0.5, SPI = 0.05, ATTACK_POWER = 0.13, SPELL_POWER = 0.44, MP5 = 1, CRIT = 6.075, HIT = 7.741, SPELL_CRIT = 4.8, SPELL_HIT = 6.24, HASTE = 4.015, DEFENSE = 1.05, DODGE = 6.608, PARRY = 5.664, BLOCK = 5.52, BLOCK_VALUE = 0.15, ARMOR = 0.02, HOLY_DAMAGE = 0.44, MH_DPS = 5 } },
    ["Retribution"] = { src = "pawn", w = { STR = 1, AGI = 0.4, STA = 0.3, INT = 0.6, SPI = 0.05, ATTACK_POWER = 0.45, SPELL_POWER = 0.5, MP5 = 1, CRIT = 6.91, HIT = 9.559, SPELL_CRIT = 0.96, SPELL_HIT = 1.68, HASTE = 2.008, DEFENSE = 0.075, DODGE = 0.472, PARRY = 0.472, ARMOR = 0.005, HOLY_DAMAGE = 0.5, MH_DPS = 6, OH_DPS = 6 } },
  },
  PRIEST = {
    ["Discipline"] = { src = "pawn", w = { AGI = 0.056, STA = 0.111, INT = 1, SPI = 0.889, HEALING = 0.778, MP5 = 3, CRIT = 6.222, SPELL_CRIT = 6.222 } },
    ["Holy"] = { src = "pawn", w = { AGI = 0.05, STA = 0.1, INT = 0.9, SPI = 1, HEALING = 0.7, MP5 = 2.7, CRIT = 5.6, SPELL_CRIT = 5.6 } },
    ["Shadow Magic"] = { src = "pawn", w = { AGI = 0.071, STA = 0.143, INT = 0.714, SPI = 1, SPELL_POWER = 1.429, MP5 = 2.143, CRIT = 15, HIT = 10.286, SPELL_CRIT = 15, SPELL_HIT = 10.286, DEFENSE = 0.107, DODGE = 0.674, PARRY = 0.674, ARMOR = 0.007, SHADOW_DAMAGE = 1.429 } },
  },
  ROGUE = {
    ["Assassination"] = { src = "pawn", w = { STR = 0.9, AGI = 1, STA = 0.3, SPI = 0.05, ATTACK_POWER = 0.8, CRIT = 7.65, HIT = 9.379, HASTE = 5.621, DEFENSE = 0.075, DODGE = 0.472, PARRY = 1.133, ARMOR = 0.005, MH_DPS = 6, OH_DPS = 4 } },
    ["Combat"] = { src = "pawn", w = { STR = 0.9, AGI = 1, STA = 0.3, SPI = 0.05, ATTACK_POWER = 0.8, CRIT = 7.65, HIT = 9.379, HASTE = 5.621, DEFENSE = 0.075, DODGE = 0.472, PARRY = 1.133, ARMOR = 0.005, MH_DPS = 6, OH_DPS = 4 } },
    ["Subtlety"] = { src = "pawn", w = { STR = 0.9, AGI = 1, STA = 0.3, SPI = 0.05, ATTACK_POWER = 0.8, CRIT = 7.65, HIT = 9.379, HASTE = 5.621, DEFENSE = 0.075, DODGE = 0.472, PARRY = 1.133, ARMOR = 0.005, MH_DPS = 6, OH_DPS = 4 } },
  },
  SHAMAN = {
    ["Elemental Combat"] = { src = "pawn", w = { AGI = 0.084, STA = 0.167, INT = 1, SPI = 0.8, SPELL_POWER = 1.667, MP5 = 2.167, CRIT = 15, HIT = 9.333, SPELL_CRIT = 15, SPELL_HIT = 9.333, DEFENSE = 0.125, DODGE = 0.787, PARRY = 1.888, BLOCK = 0.115, ARMOR = 0.008, NATURE_DAMAGE = 1.667 } },
    ["Enhancement"] = { src = "pawn", w = { STR = 1, AGI = 0.3, STA = 0.3, INT = 0.6, SPI = 0.5, ATTACK_POWER = 0.42, SPELL_POWER = 0.3, MP5 = 1.2, CRIT = 10.258, HIT = 8.35, SPELL_CRIT = 2.608, SPELL_HIT = 1.784, HASTE = 4.818, DEFENSE = 0.075, DODGE = 0.472, PARRY = 0.472, ARMOR = 0.005, NATURE_DAMAGE = 0.3, MH_DPS = 6, OH_DPS = 6 } },
    ["Restoration"] = { src = "pawn", w = { AGI = 0.05, STA = 0.1, INT = 1, SPI = 0.9, HEALING = 0.9, MP5 = 1.4, CRIT = 15, SPELL_CRIT = 15 } },
  },
  WARLOCK = {
    ["Affliction"] = { src = "pawn", w = { AGI = 0.083, STA = 0.167, INT = 1, SPI = 0.667, SPELL_POWER = 1.667, MP5 = 1.667, CRIT = 15, HIT = 10.667, SPELL_CRIT = 15, SPELL_HIT = 10.667, DEFENSE = 0.125, DODGE = 0.787, PARRY = 0.787, ARMOR = 0.008, FIRE_DAMAGE = 0.583, SHADOW_DAMAGE = 1.517 } },
    ["Demonology"] = { src = "pawn", w = { AGI = 0.083, STA = 0.167, INT = 1, SPI = 0.667, SPELL_POWER = 1.667, MP5 = 1.667, CRIT = 15, HIT = 10.667, SPELL_CRIT = 15, SPELL_HIT = 10.667, DEFENSE = 0.125, DODGE = 0.787, PARRY = 0.787, ARMOR = 0.008, FIRE_DAMAGE = 1.333, SHADOW_DAMAGE = 1.333 } },
    ["Destruction"] = { src = "pawn", w = { AGI = 0.083, STA = 0.167, INT = 1, SPI = 0.667, SPELL_POWER = 1.667, MP5 = 1.667, CRIT = 15, HIT = 10.667, SPELL_CRIT = 15, SPELL_HIT = 10.667, DEFENSE = 0.125, DODGE = 0.787, PARRY = 0.787, ARMOR = 0.008, FIRE_DAMAGE = 1, SHADOW_DAMAGE = 1.333 } },
  },
  WARRIOR = {
    ["Arms"] = { src = "sim", w = { STR = 1, AGI = 0.802, ATTACK_POWER = 0.455, CRIT = 14.843, HIT = 22.881, HASTE = 6.639, EXPERTISE = 0.814, MH_DPS = 7.596 } },
    ["Fury"] = { src = "sim", w = { STR = 1, AGI = 0.794, ATTACK_POWER = 0.455, CRIT = 14.844, HIT = 13.756, HASTE = 8.318, EXPERTISE = 1.107, MH_DPS = 4.782, OH_DPS = 1.618 } },
    ["Protection"] = { src = "sim", w = { STR = 0.539, AGI = 0.574, STA = 1, ATTACK_POWER = 0.235, CRIT = 5.235, HIT = 0.348, HASTE = 1.478, EXPERTISE = 2.043, DEFENSE = 0.461, DODGE = 3.026, PARRY = 3.391, BLOCK_VALUE = 0.661, ARMOR = 0.052, MH_DPS = 1.235 } },
  },
}
