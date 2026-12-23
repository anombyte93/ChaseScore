





























local ADDON, HPI = ...

local badge
local cdAnchor
local decos = {}
local evFrame
local inFight = false

local GREY, DIM, GOLD, GOLD_TEXT, SILVER, JOKE = "9d9d9d", "8a8a8a", "ffd100", "ffe9a8", "b9bcc6", "ff7ad9"
local DOT_SEP = "\194\183"

local function num(v) return type(v) == "number" and v == v end
local function hexText(hex, s) return "|cff" .. hex .. tostring(s) .. "|r" end


local NEW_DEFAULTS = { badgeIlvl = true, portraitRank = true, portraitTitles = true, portraitFormer = true,
  portraitPos = "auto", portraitHideCombat = true, portraitSelf = true }
local NEW_SPEC = { badgeIlvl = { kind = "bool" }, portraitRank = { kind = "bool" }, portraitTitles = { kind = "bool" },
  portraitFormer = { kind = "bool" }, portraitPos = { kind = "choice", values = { "auto", "above", "beside", "below" } },
  portraitHideCombat = { kind = "bool" }, portraitSelf = { kind = "bool" } }
local NEW_ORDER = { "badgeIlvl", "portraitRank", "portraitTitles", "portraitFormer", "portraitHideCombat", "portraitSelf",
  "portraitPos" }
if type(HPI.DEFAULTS) == "table" and type(HPI.DEFAULTS.settings) == "table" then
  for k, v in pairs(NEW_DEFAULTS) do if HPI.DEFAULTS.settings[k] == nil then HPI.DEFAULTS.settings[k] = v end end
end
if type(HPI.SETTING_SPEC) == "table" then
  for k, v in pairs(NEW_SPEC) do if HPI.SETTING_SPEC[k] == nil then HPI.SETTING_SPEC[k] = v end end
end
if type(HPI.SETTING_ORDER) == "table" then
  local have = {}
  for _, k in ipairs(HPI.SETTING_ORDER) do have[k] = true end
  for _, k in ipairs(NEW_ORDER) do if not have[k] then HPI.SETTING_ORDER[#HPI.SETTING_ORDER + 1] = k end end
end
local function settings() return HPI.db and HPI.db.settings or HPI.DEFAULTS.settings end
local function on(st, k) return st[k] ~= false end



HPI.PORTRAIT_WORDS = {
  badge = { HPI.BRAND .. " by the portrait", "A small outlined " .. HPI.BRAND .. " at the lower edge of your target's " ..
    "portrait, no box.", "Its colour is where they stand in their class and spec: gold first, then orange, purple, " ..
    "blue, green, grey. \"?\" until they are read. Hover it for more, click it for their card.",
    "No number by the portrait." },
  badgeIlvl = { "Item level when I hover the number", "Hovering the number also shows their average item level.",
    "\"Item level 59.6\" under the " .. HPI.BRAND .. ".", "The hover leaves item level out." },
  portraitRank = { "Rank art round the portrait", "Dresses the portrait by their place in their class and spec.",
    "First: a white platinum dragon. Top 1%: a pink dragon. Top 5%: orange. Then a thin ring in their colour: purple, blue, " ..
      "green. The bottom quarter: nothing.",
    "The portrait stays as the game draws it." },
  portraitTitles = { "Record badges", "Small round badges over the portrait, one per record they hold.",
    "Hover a badge: the record, its value and how it compares with the average of that class. Odd records get funny " ..
    "badges, like Big Brain Rogue.", "No badges." },
  portraitFormer = { "Badges for records they held before", "Also shows records they held and lost, greyed.",
    "A grey badge; its hover says when they lost it.", "Only the records they hold now." },
  portraitPos = { "Where the badges sit", "Where the record badges go round the portrait.", nil, nil,
    "Auto: over the portrait (under it on your own frame when your buff row is above it). Over: always over. " ..
    "Beside: in a row right of the target frame. Under: in a row under the portrait." },
  portraitHideCombat = { "Hide the badges in a fight", "Hides the record badges while you fight.",
    "The rank art and the number stay; the badges come back after the fight.", "The badges stay up in fights." },
  portraitSelf = { "On my own portrait too", "Shows your own rank art, " .. HPI.BRAND .. " and record badges on your " ..
    "own portrait.", "Your frame is dressed the same way.", "Only your target's." },
}
local function installWords()
  if HPI.portraitWordsOn or type(HPI.SettingHelp) ~= "function" then return end
  HPI.portraitWordsOn = true
  local orig = HPI.SettingHelp
  HPI.SettingHelp = function(id)
    local out = orig(id)
    local w = HPI.PORTRAIT_WORDS[id]
    if not w then return out end
    out = type(out) == "table" and out or { kind = (NEW_SPEC[id] or { kind = "bool" }).kind }
    out.label, out.what, out.on, out.off, out.more = w[1], w[2], w[3], w[4], w[5]
    return out
  end
end
HPI.PortraitWordsInstall = installWords






HPI.PORTRAIT_FIRST_HEX = "e5cc80"
HPI.PORTRAIT_PCT_BANDS = { { 99, "e268a8", "pink" }, { 95, "ff8000", "orange" }, { 75, "a335ee", "purple" },
  { 50, "0070ff", "blue" }, { 25, "1eff00", "green" }, { -math.huge, GREY } }

function HPI.PortraitPercentile(rank, n, guid)
  if guid and type(HPI.SpecPercentile) == "function" then

    local ok, p, info = pcall(HPI.SpecPercentile, guid)
    if ok and num(p) then return math.max(0, math.min(100, p)) end
    if ok and type(info) == "table" and info.few then return nil end
  end
  if not (num(rank) and num(n)) or n < (HPI.REC_MIN_SEEN or 5) then return nil end
  if n <= 1 then return 100 end
  local p = 100 * (n - rank) / (n - 1)
  if p < 0 then p = 0 elseif p > 100 then p = 100 end
  return p
end

local function bandOf(p)
  for _, b in ipairs(HPI.PORTRAIT_PCT_BANDS) do if p >= b[1] then return b end end
  return HPI.PORTRAIT_PCT_BANDS[#HPI.PORTRAIT_PCT_BANDS]
end
function HPI.PortraitPctHex(rank, n, points, guid)
  local p = HPI.PortraitPercentile(rank, n, guid)
  if not p then
    if num(points) and HPI.RatScoreHex then return HPI.RatScoreHex(points) end
    return nil
  end
  if rank == 1 and num(n) and n >= (HPI.REC_MIN_SEEN or 5) then return HPI.PORTRAIT_FIRST_HEX end
  if type(HPI.PercentileColor) == "function" then
    local ok, hex = pcall(HPI.PercentileColor, p)
    if ok and type(hex) == "string" then
      hex = hex:gsub("^#", ""):lower()
      if hex:match("^%x%x%x%x%x%x$") then return hex end
    end
  end
  return bandOf(p)[2]
end




HPI.PORTRAIT_DRAGON_TIERS = { gold = true, pink = true, orange = true }
function HPI.PortraitRingTier(rank, n, guid)
  if not (num(rank) and num(n)) or n < (HPI.REC_MIN_SEEN or 5) then return nil end
  if rank == 1 then return "gold" end
  local p = HPI.PortraitPercentile(rank, n, guid)
  if not p then return nil end
  return bandOf(p)[3]
end




HPI.PORTRAIT_TIER_TINT = { gold = { 0.95, 0.97, 1 }, pink = { 0.95, 0.5, 0.75 }, orange = { 1, 0.6, 0.2 } }
HPI.PORTRAIT_TIER_HEX = { gold = "e8ecf2", pink = "e268a8", orange = "ff8000", purple = "a335ee", blue = "0070ff",
  green = "1eff00" }


HPI.PORTRAIT_DRAGON = "Interface\\AddOns\\ChaseScore\\Media\\PIN20Dragon"
HPI.PORTRAIT_RING = "Interface\\AddOns\\ChaseScore\\Media\\PIN20Ring"


local ilv = { gen = -1, players = nil, t = nil, by = nil }


local function sortDesc(a)
  table.sort(a)
  local i, j = 1, #a
  while i < j do a[i], a[j] = a[j], a[i]; i, j = i + 1, j - 1 end
end
HPI.SortNumbersDesc = sortDesc
local function countAbove(arr, v)
  local lo, hi = 1, #arr + 1
  while lo < hi do
    local mid = math.floor((lo + hi) / 2)
    if arr[mid] > v + 1e-9 then lo = mid + 1 else hi = mid end
  end
  return lo - 1
end
function HPI.PortraitIlvlRank(class, spec, ilvl, canCompute, now)
  if not (class and spec and num(ilvl)) then return nil end
  local players = HPI.db and HPI.db.players
  if type(players) ~= "table" then return nil end
  local stale = ilv.by == nil or ilv.players ~= players or ilv.gen ~= (HPI.PLATE_CARDS_GEN or 0) or
    (num(now) and num(ilv.t) and now - ilv.t > 60)
  if stale and canCompute ~= false then
    local by = {}
    for _, p in pairs(players) do
      local c = type(p) == "table" and p.pts or nil
      if type(c) == "table" and not c.partial and not c.guessed and c.spec and c.class and num(c.ilvl) and
        not c.ilvlPartial then
        local k = c.class .. ":" .. c.spec
        local a = by[k]
        if not a then a = {}; by[k] = a end
        a[#a + 1] = c.ilvl
      end
    end
    for _, a in pairs(by) do sortDesc(a) end
    ilv.by, ilv.players, ilv.gen, ilv.t = by, players, HPI.PLATE_CARDS_GEN or 0, now
  end
  local arr = ilv.by and ilv.by[class .. ":" .. spec]
  if not arr then return nil end
  local above = countAbove(arr, ilvl)
  local inIt = arr[above + 1] ~= nil and math.abs(arr[above + 1] - ilvl) < 1e-9
  return above + 1, #arr + (inIt and 0 or 1)
end


local function titleId(kind, class, x) return kind .. ":" .. tostring(class) .. ":" .. tostring(x) end
HPI.TitleId = titleId
local function splitId(id) return tostring(id):match("^(%a+):([^:]+):(.+)$") end

local function classWord(class) return HPI.SpecLabel and HPI.SpecLabel(class, nil) or tostring(class) end
local function specWord(class, spec) return HPI.SpecLabel and HPI.SpecLabel(class, spec) or tostring(spec) end
local function statWord(tok) return (HPI.RECORD_WORD and HPI.RECORD_WORD[tok]) or tok end


function HPI.TitleWords(id)
  local kind, class, x = splitId(id)
  if not kind then return nil end
  if kind == "points" then return "Top " .. specWord(class, x) end
  if kind == "ilvl" then return "Best item level, " .. specWord(class, x) end
  if kind == "stat" then return "Most " .. statWord(x) .. ", " .. classWord(class) end
  return nil
end

function HPI.TitlesDB(db)
  if type(db) ~= "table" then return nil end
  local t = db.titles
  if type(t) ~= "table" or t.v ~= 1 then t = { v = 1, seeded = false, cur = {}, by = {} }; db.titles = t end
  if type(t.cur) ~= "table" then t.cur = {} end
  if type(t.by) ~= "table" then t.by = {} end
  return t
end

local function eachRecord(records, fn)
  local keys = {}
  for k in pairs(type(records.spec) == "table" and records.spec or {}) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do
    local e = records.spec[k]
    local class, spec = tostring(k):match("^([^:]+):(.+)$")
    if type(e) == "table" and class then
      fn(titleId("points", class, spec), e.points)
      fn(titleId("ilvl", class, spec), e.ilvl)
    end
  end
  local classes = {}
  for c in pairs(type(records.class) == "table" and records.class or {}) do classes[#classes + 1] = c end
  table.sort(classes)
  for _, class in ipairs(classes) do
    local c = records.class[class]
    if type(c) == "table" then
      for _, tok in ipairs(HPI.RECORD_STATS or {}) do fn(titleId("stat", class, tok), c[tok]) end
    end
  end
end

local syncedGen, syncedDb
function HPI.TitlesSync(db, now, force)
  if type(db) ~= "table" or type(db.records) ~= "table" then return nil end
  local T = HPI.TitlesDB(db)
  if not force and T.seeded and syncedDb == db and syncedGen == HPI.RECORDS_GEN then return T end
  local records = db.records
  local players = type(db.players) == "table" and db.players or {}
  local ownGuid = HPI.PlayerGUID and HPI.PlayerGUID() or nil
  local ownKey = HPI.OwnKey and HPI.OwnKey() or nil
  local byGuid
  local function keyOf(R)
    if type(R.key) == "string" and R.key ~= "" then return R.key end
    local g = R.guid
    if type(g) ~= "string" or g == "" then return nil end
    if ownGuid and g == ownGuid and ownKey then return ownKey end
    if players[g] then return g end
    if not byGuid then
      byGuid = {}
      for k, p in pairs(players) do if type(p) == "table" and type(p.guid) == "string" then byGuid[p.guid] = k end end
    end
    return byGuid[g] or g
  end
  local function entry(key, id)
    local b = T.by[key]
    if not b then b = {}; T.by[key] = b end
    local e = b[id]
    if not e then e = {}; b[id] = e end
    return e
  end
  if not T.seeded then
    local open = {}
    for _, E in ipairs(type(records.log) == "table" and records.log or {}) do
      local x = type(E) == "table" and (E.kind == "stat" and E.stat or E.spec) or nil
      if x and E.class and (E.kind == "points" or E.kind == "ilvl" or E.kind == "stat") then
        local id = titleId(E.kind, E.class, x)
        local at = num(E.t) and E.t or now
        for _, prev in ipairs({ E.prevKey, open[id] }) do
          if type(prev) == "string" and prev ~= E.key then
            local e = entry(prev, id)
            if not e.l or (num(at) and at > e.l) then e.l = at end
            if num(E.old) and prev == E.prevKey and (not num(e.v) or E.old > e.v) then e.v = E.old end
          end
        end
        if type(E.key) == "string" and E.key ~= "" then
          local e = entry(E.key, id)
          if not e.s then e.s = at end
          e.l = nil
          if num(E.new) and (not num(e.v) or E.new > e.v) then e.v = E.new end
          open[id] = E.key
        end
      end
    end
    local names
    eachRecord(records, function(id, R)
      local pv = type(R) == "table" and R.prev
      if type(pv) ~= "table" or type(pv.name) ~= "string" or pv.name == "" then return end
      if not names then
        names = {}
        for k, p in pairs(players) do
          local n = type(p) == "table" and (HPI.FullName and HPI.FullName(p) or p.name)
          if type(n) == "string" then names[n] = names[n] == nil and k or false end
        end
      end
      local k = names[pv.name]
      if type(k) == "string" and k ~= keyOf(R) then
        local b = T.by[k]
        if not (b and b[id]) then
          local e = entry(k, id)
          e.s, e.l, e.v = pv.t, R.t or now, pv.v
        end
      end
    end)
  end
  local seen = {}
  eachRecord(records, function(id, R)
    if type(R) ~= "table" or not num(R.v) then return end
    local key = keyOf(R)
    if not key then return end
    seen[id] = true
    local old = T.cur[id]
    if old and old ~= key then
      local e = entry(old, id)
      if not e.l then e.l = num(R.t) and R.t or now end
    end
    local e = entry(key, id)
    if e.l or not e.s then e.s = num(R.t) and R.t or now end
    e.l = nil
    e.v = R.v
    T.cur[id] = key
  end)
  for id, key in pairs(T.cur) do
    if not seen[id] then
      local e = entry(key, id)
      if not e.l then e.l = now end
      T.cur[id] = nil
    end
  end
  T.seeded = true
  syncedGen, syncedDb = HPI.RECORDS_GEN, db
  return T
end

local KIND_ORDER = { points = 1, ilvl = 2, stat = 3 }
local function currentTitles(records, key, guid)
  local out = {}
  if HPI.RankIdEligible and (not HPI.RankIdEligible(key) or not HPI.RankIdEligible(guid)) then return out end
  if type(records) ~= "table" then return out end
  local MIN = HPI.REC_MIN_SEEN or 5
  local idx = HPI.RecIdx
  local function mine(R)
    return type(R) == "table" and num(R.v) and ((key ~= nil and R.key == key) or (guid ~= nil and R.guid == guid))
  end
  eachRecord(records, function(id, R)
    if not mine(R) then return end
    local kind, cl, x = splitId(id)
    local enough
    if kind == "stat" then enough = (HPI.ClassCount and HPI.ClassCount(idx, cl) or 0) >= MIN
    else enough = (HPI.SpecCount and HPI.SpecCount(idx, cl, x) or 0) >= MIN end
    if enough then out[#out + 1] = { id = id, kind = kind, words = HPI.TitleWords(id), v = R.v, s = R.t, lv = R.level } end
  end)
  table.sort(out, function(a, b)
    if a.kind ~= b.kind then return KIND_ORDER[a.kind] < KIND_ORDER[b.kind] end
    return a.id < b.id
  end)
  return out
end

local function formerTitles(T, key, held)
  local out = {}
  local b = T and key and T.by[key]
  if type(b) ~= "table" then return out end
  for id, e in pairs(b) do
    if type(e) == "table" and num(e.l) and not held[id] then
      local w = HPI.TitleWords(id)
      if w then out[#out + 1] = { id = id, words = w, l = e.l, s = e.s, v = e.v, former = true } end
    end
  end
  table.sort(out, function(a, c) if a.l ~= c.l then return a.l > c.l end return a.id < c.id end)
  return out
end



local ICON = "Interface\\Icons\\"
HPI.BADGE_STAT_ICON = {
  STR = "INV_Gauntlets_04", AGI = "Ability_Rogue_Sprint", INT = "Spell_Holy_MagicalSentry", STA = "Spell_Holy_WordFortitude",
  SPI = "Spell_Holy_PrayerOfSpirit", ARMOR = "INV_Shield_06", ATTACK_POWER = "Ability_Warrior_BattleShout",
  AP_TOTAL = "Spell_Nature_BloodLust", SPELL_POWER = "Spell_Fire_FireBall02", HEALING = "Spell_Holy_FlashHeal",
  CRIT = "Ability_CriticalStrike", HIT = "Ability_Marksmanship", DEFENSE = "Ability_Defend",
}
HPI.BADGE_ILVL_ICON = "INV_Chest_Chain_10"
HPI.BADGE_CROWN = "Interface\\GroupFrame\\UI-Group-LeaderIcon"

HPI.BADGE_JOKES = {
  INT = { classes = { WARRIOR = true, ROGUE = true }, title = "Big Brain %s", icon = "Spell_Shadow_MindTwisting",
    line = "Has more Intellect than any %s seen. Nobody knows why." },
  SPI = { classes = { WARRIOR = true, ROGUE = true }, title = "Zen %s", icon = "INV_Misc_Flower_02",
    line = "The most Spirit on any %s. At peace, mid-fight." },
  ARMOR = { classes = { MAGE = true, PRIEST = true, WARLOCK = true }, title = "Tin Can %s", icon = "INV_Helmet_08",
    line = "The most Armor any %s has worn. Clanks when casting." },
  STR = { classes = { MAGE = true, PRIEST = true, WARLOCK = true }, title = "Swole %s", icon = "INV_Misc_Food_15",
    line = "The strongest %s seen. Never skips leg day." },
  AGI = { classes = { MAGE = true, PRIEST = true, WARLOCK = true }, title = "Parkour %s", icon = "INV_Misc_Foot_Centaur",
    line = "The most Agility on any %s. Dodges the robe." },
  ATTACK_POWER = { classes = { MAGE = true, PRIEST = true, WARLOCK = true }, title = "Bar Brawler %s", icon = "INV_Drink_13",
    line = "The most attack power on any %s. Staff to the face." },
  AP_TOTAL = { classes = { MAGE = true, PRIEST = true, WARLOCK = true }, title = "Bar Brawler %s", icon = "INV_Drink_13",
    line = "The most attack power on any %s. Staff to the face." },
  SPELL_POWER = { classes = { WARRIOR = true, ROGUE = true }, title = "Wizard %s", icon = "INV_Misc_Orb_05",
    line = "The most spell power on any %s. Casts nothing." },
  HEALING = { classes = { WARRIOR = true, ROGUE = true, HUNTER = true, MAGE = true, WARLOCK = true }, title = "Band-Aid %s",
    icon = "INV_Fabric_Linen_01", line = "The most healing power on any %s. Heals no one." },
  DEFENSE = { classes = { MAGE = true, PRIEST = true, WARLOCK = true, ROGUE = true, HUNTER = true }, title = "Turtle %s",
    icon = "INV_Misc_MonsterScales_13", line = "The most Defense on any %s. Hard shell, soft middle." },
}


function HPI.BadgeFor(t)
  if type(t) ~= "table" then return nil end
  local kind, class, x = splitId(t.id)
  if not kind then return nil end
  local b = { id = t.id, kind = kind, class = class, x = x, former = t.former == true, words = t.words or HPI.TitleWords(t.id),
    v = t.v, s = t.s, l = t.l, lv = t.lv }
  if kind == "points" then
    b.icon = "Interface\\Icons\\ClassIcon_" .. tostring(class):sub(1, 1) .. tostring(class):sub(2):lower()
    b.crown = true
  elseif kind == "ilvl" then
    b.icon = ICON .. HPI.BADGE_ILVL_ICON
  else
    local j = HPI.BADGE_JOKES[x]
    if j and j.classes[class] then
      b.joke = string.format(j.title, classWord(class))
      b.jokeLine = string.format(j.line, classWord(class))
      b.icon = ICON .. j.icon
    else
      b.icon = ICON .. (HPI.BADGE_STAT_ICON[x] or "INV_Misc_QuestionMark")
    end
  end
  return b
end









local function texEsc(path, size, grey)
  size = tonumber(size) or 0
  local crop = path:find("^Interface\\Icons\\") and ":0:0:64:64:5:59:5:59" or ""
  if grey then crop = (crop ~= "" and crop or ":0:0:32:32:0:32:0:32") .. ":150:150:150" end
  return "|T" .. path .. ":" .. size .. ":" .. size .. crop .. "|t"
end
function HPI.BadgeIcon(what, size)
  if what == "crown" then return texEsc(HPI.BADGE_CROWN, size) end
  local b = what
  if type(what) == "string" then b = HPI.BadgeFor({ id = what })
  elseif type(what) == "table" and what.icon == nil and what.id then b = HPI.BadgeFor(what) end
  if type(b) ~= "table" or type(b.icon) ~= "string" then return "" end
  return texEsc(b.icon, size, b.former)
end


function HPI.RecordLineIcons(broken, card)
  if type(broken) ~= "table" or not broken[1] or type(card) ~= "table" or not card.class then return "" end
  local out, jokes, n = { HPI.BadgeIcon("crown") }, {}, 0
  for _, r in ipairs(broken) do
    local id
    if r.kind == "stat" and r.token then id = titleId("stat", card.class, r.token)
    elseif (r.kind == "points" or r.kind == "ilvl") and card.spec then id = titleId(r.kind, card.class, card.spec) end
    local b = id and HPI.BadgeFor({ id = id })
    if b and n < 3 then
      n = n + 1
      out[#out + 1] = HPI.BadgeIcon(b)
      if b.joke then jokes[#jokes + 1] = b.joke end
    end
  end
  local s = table.concat(out, "") .. " "
  if jokes[1] then s = s .. "|cff" .. JOKE .. table.concat(jokes, ", ") .. "!|r " end
  return s
end



if type(HPI.RecordLine) == "function" and not HPI.recordLineIcons then
  HPI.recordLineIcons = true
  local recordLine = HPI.RecordLine
  HPI.RecordLine = function(broken, card, holder)
    local s = recordLine(broken, card, holder)
    if type(s) ~= "string" then return s end
    local st = settings()
    if st.portraitTitles == false then return s end
    local ok, icons = pcall(HPI.RecordLineIcons, broken, card)
    return (ok and type(icons) == "string" and icons or "") .. s
  end
end




local cmpCache = { gen = -1, players = nil, by = {} }

local function statOf(card, tok)
  if HPI.RecordStatValue then return HPI.RecordStatValue(card, tok) end
  if tok == "AP_TOTAL" then return HPI.ApTotal and HPI.ApTotal(card.class, card.totals) or nil end
  return type(card.totals) == "table" and card.totals[tok] or nil
end



function HPI.LevelBracket(level)
  if not num(level) or level < 1 then return nil end
  local max = HPI.MAX_LEVEL or 60
  if level >= max then return max, math.huge, "level " .. max end
  local lo = math.floor(level / 5) * 5
  local hi = math.min(lo + 4, max - 1)
  if lo < 1 then lo = 1 end
  return lo, hi, "level " .. lo .. "-" .. hi
end
local function rowLevel(p, c)
  local l = p.level
  if not num(l) and type(p.inspect) == "table" then l = p.inspect.level end
  if not num(l) then l = c.level end
  return num(l) and l or nil
end
local function valuesFor(kind, class, x, lo, hi)
  local players = HPI.db and HPI.db.players
  if type(players) ~= "table" then return {} end
  if cmpCache.players ~= players or cmpCache.gen ~= (HPI.PLATE_CARDS_GEN or 0) then
    cmpCache.players, cmpCache.gen, cmpCache.by = players, HPI.PLATE_CARDS_GEN or 0, {}
  end
  local k = kind .. ":" .. tostring(class) .. ":" .. tostring(x) .. ":" .. tostring(lo)
  local vals = cmpCache.by[k]
  if vals then return vals end
  vals = {}
  for _, p in pairs(players) do
    local c = type(p) == "table" and p.pts or nil
    local lv = lo and type(c) == "table" and rowLevel(p, c) or nil
    if type(c) == "table" and not c.partial and c.class == class and (not lo or (lv and lv >= lo and lv <= hi)) then
      local v
      if kind == "stat" then v = statOf(c, x)
      elseif not c.guessed and c.spec == x then
        if kind == "points" then v = HPI.RankValue and HPI.RankValue(p, c) or HPI.ScoreRaw(c)
        elseif not c.ilvlPartial then v = c.ilvl end
      end
      if num(v) and v > 0 then vals[#vals + 1] = v end
    end
  end
  sortDesc(vals)
  cmpCache.by[k] = vals
  return vals
end


function HPI.RecordCompare(kind, class, x, value, level)
  if not num(value) then return nil end
  local lo, hi, words = HPI.LevelBracket(level)
  local vals = valuesFor(kind, class, x, lo, hi)
  local n = #vals
  local out = { n = n, bracket = words }
  if n < (HPI.REC_MIN_SEEN or 5) then out.few = true; return out end
  local sum = 0
  for i = 1, n do sum = sum + vals[i] end
  out.avg = sum / n
  out.median = (n % 2 == 1) and vals[(n + 1) / 2] or (vals[n / 2] + vals[n / 2 + 1]) / 2
  out.place = countAbove(vals, value) + 1
  for i = 1, n do if vals[i] < value - 1e-9 then out.next = vals[i]; break end end
  if out.avg > 0 then out.pct = (value / out.avg - 1) * 100 end
  return out
end

local PCT_STAT = { CRIT = true, HIT = true }
local function valueText(kind, x, v)
  if not num(v) then return "?" end
  if kind == "points" then v = HPI.CapScore(v) end
  if kind == "ilvl" then return HPI.IlvlText and HPI.IlvlText(v) or string.format("%.1f", v) end
  if kind == "stat" and PCT_STAT[x] then return HPI.PctText and HPI.PctText(v) or (tostring(v) .. "%") end
  return HPI.Thousands and HPI.Thousands(v) or tostring(v)
end
local function dateText(t)
  if not num(t) or type(date) ~= "function" then return nil end
  local ok, d, m = pcall(function() return date("%d", t), date("%b", t) end)
  if not ok or not d then return nil end
  return tostring(tonumber(d) or d) .. " " .. tostring(m)
end
local function signedPct(p)
  if not num(p) then return "" end
  local r = math.floor(math.abs(p) + 0.5)
  return (p >= 0 and "+" or "-") .. r .. "%"
end
HPI.PortraitOrdinal = function(n) return HPI.Ordinal and HPI.Ordinal(n) or tostring(n) end


local function inBracket(c, whose) return (c and c.bracket) and (c.bracket .. " " .. whose) or whose end
HPI.CompareWho = inBracket


function HPI.BadgeLines(b, now)
  if type(b) ~= "table" then return {} end
  now = now or (HPI.Now and HPI.Now()) or 0
  local L = {}
  local function add(text, hex) L[#L + 1] = { text = text, hex = hex or "ffffff" } end
  local whose = b.kind == "stat" and classWord(b.class) or specWord(b.class, b.x)
  if b.joke then add(b.joke, JOKE) end
  add(HPI.BadgeIcon(b) .. " " .. (b.former and "Former record: " or "Record: ") .. (b.words or "?"), b.former and SILVER or GOLD)
  local when
  if b.former then
    local ago = HPI.RecordAgoText and num(b.l) and HPI.RecordAgoText(now - b.l) or nil
    when = ago and ("lost " .. ago) or nil
  else
    local d = dateText(b.s)
    when = d and ("held since " .. d) or nil
  end
  local valWord = b.kind == "points" and (HPI.BRAND .. " ") or (b.kind == "ilvl" and "item level " or "")
  add(valWord .. valueText(b.kind, b.x, b.v) .. (when and (", " .. when) or ""), "ffffff")
  local c = HPI.RecordCompare(b.kind, b.class, b.x, b.v, b.lv)
  whose = inBracket(c, whose)
  if c and c.few then
    add("Few " .. whose .. "s seen yet (" .. c.n .. "), no average", DIM)
  elseif c and c.avg then
    add("Average " .. whose .. " " .. valueText(b.kind, b.x, c.avg) .. ", median " .. valueText(b.kind, b.x, c.median) ..
      " (" .. signedPct(c.pct) .. ")", "d9d9d9")
    add(HPI.PortraitOrdinal(c.place) .. " of " .. c.n .. " seen" .. (c.next and ("; next best " ..
      valueText(b.kind, b.x, c.next)) or ""), "d9d9d9")
  end
  if b.jokeLine then add(b.jokeLine, JOKE) end
  return L
end



function HPI.PortraitModel(p, key, guid, opts)
  opts = opts or {}
  local now = opts.now or (HPI.Now and HPI.Now()) or 0
  local canCompute = opts.canCompute
  if canCompute == nil then canCompute = HPI.CanCompute and HPI.CanCompute() or true end
  local m = { known = false, current = {}, former = {}, badges = {} }

  m.level = type(p) == "table" and num(p.level) and p.level or nil
  if not m.level and opts.self then m.level = HPI.Plain and HPI.Plain(HPI.Safe(UnitLevel, "player"), "number") or nil end
  local card = opts.card
  if not card and type(p) == "table" and HPI.CardFor and HPI.CardOpts then
    local ok, c = pcall(HPI.CardFor, p, HPI.CardOpts())
    card = ok and c or nil
  end
  if type(card) == "table" and num(card.points) and not card.partial then
    m.known, m.rs, m.card = true, HPI.ShowCard(card, m.level), card
    m.class, m.spec = card.class, card.spec
    if not card.guessed and HPI.RankForCard then
      local ok, r, n = pcall(HPI.RankForCard, card, guid, (not opts.self) and p or nil, key)
      if ok and num(r) and num(n) then m.rank, m.n = r, n end
    end
    m.rsHex = HPI.PortraitPctHex(m.rank, m.n, HPI.ShowCardRaw(card, m.level), guid) or "ffffff"
    if num(card.ilvl) then
      m.ilvl = card.ilvl
      m.ilvlText = (card.ilvlPartial and "~" or "") .. (HPI.IlvlText and HPI.IlvlText(card.ilvl) or tostring(card.ilvl))
      local ir, iN
      if not card.guessed and not card.ilvlPartial then ir, iN = HPI.PortraitIlvlRank(card.class, card.spec, card.ilvl, canCompute, now) end
      m.ilvlHex = HPI.PortraitPctHex(ir, iN, nil) or "ffffff"
    end
    m.tier = HPI.PortraitRingTier(m.rank, m.n, guid)
    if m.rank and m.n and m.n >= 2 then
      m.first = m.rank == 1 and m.n >= (HPI.REC_MIN_SEEN or 5)
      m.rankText = "#" .. m.rank .. " " .. specWord(card.class, card.spec) .. " of " .. m.n
      m.rankHex = m.first and HPI.PORTRAIT_FIRST_HEX or (HPI.PortraitPctHex(m.rank, m.n, nil, guid) or "ffffff")
    end
  end
  m.numText = m.known and HPI.Thousands(m.rs) or "?"
  m.numHex = m.known and m.rsHex or GREY
  local records = HPI.db and HPI.db.records
  if type(records) == "table" then
    m.current = currentTitles(records, key, guid)
    local T = HPI.db and HPI.TitlesSync(HPI.db, now)
    local held = {}
    for _, c in ipairs(m.current) do held[c.id] = true end
    if T then for id, k in pairs(T.cur) do if k == key then held[id] = true end end end
    m.former = formerTitles(T, key, held)
  end
  for _, t in ipairs(m.current) do if t.lv == nil then t.lv = m.level end end
  for _, t in ipairs(m.former) do if t.lv == nil then t.lv = m.level end end
  for _, t in ipairs(m.current) do m.badges[#m.badges + 1] = HPI.BadgeFor(t) end
  m.nCurrent = #m.badges
  for _, t in ipairs(m.former) do m.badges[#m.badges + 1] = HPI.BadgeFor(t) end
  return m
end


function HPI.PortraitNumberLines(m, st)
  st = st or settings()
  local L = {}
  if not m.known then
    L[1] = { text = HPI.BRAND .. " not known yet", hex = GREY }
    L[2] = { text = "Their gear has not been read.", hex = DIM }
    return L
  end
  L[#L + 1] = { text = HPI.BRAND .. " " .. HPI.Thousands(m.rs), hex = m.rsHex }
  if on(st, "badgeIlvl") and m.ilvlText then L[#L + 1] = { text = "Item level " .. m.ilvlText, hex = "ffffff" } end
  if m.rankText then L[#L + 1] = { text = m.rankText, hex = m.rankHex or "ffffff" } end
  local r = HPI.PortraitRankCompareRow(m)
  if r then L[#L + 1] = { text = r.text, hex = r.hex } end
  return L
end






function HPI.RecordCompareRow(t)
  local b = HPI.BadgeFor(t)
  if not b or not num(b.v) then return nil end
  local v = valueText(b.kind, b.x, b.v)
  local c = HPI.RecordCompare(b.kind, b.class, b.x, b.v, b.lv)
  local whose = inBracket(c, b.kind == "stat" and classWord(b.class) or specWord(b.class, b.x))
  if not c or c.few then
    return { text = "   " .. v .. " " .. DOT_SEP .. " few " .. whose .. "s seen yet (" .. ((c and c.n) or 0) .. ")", hex = DIM }
  end
  return { text = "   " .. v .. " " .. DOT_SEP .. " average " .. (c.bracket and (c.bracket .. " ") or "") .. valueText(b.kind, b.x, c.avg) .. " " .. DOT_SEP ..
    " median " .. valueText(b.kind, b.x, c.median) .. " (" .. signedPct(c.pct) .. ")", hex = "d9d9d9",
    right = HPI.PortraitOrdinal(c.place) .. " of " .. c.n .. (c.next and (", next " .. valueText(b.kind, b.x, c.next)) or ""),
    rhex = DIM }
end

function HPI.PortraitRankCompareRow(m)
  if type(m) ~= "table" or not m.known or not m.card or m.card.guessed then return nil end
  local c = HPI.RecordCompare("points", m.class, m.spec, HPI.ScoreRaw(m.card), m.level)
  if not c then return nil end
  local who = inBracket(c, specWord(m.class, m.spec))
  if c.few then return { text = "Few " .. who .. "s seen yet (" .. c.n .. ")", hex = DIM } end
  return { text = "Average " .. who .. " " .. HPI.Thousands(HPI.CapScore(HPI.LevelValue(c.avg, m.class, m.spec, m.level))) .. ", median " ..
    HPI.Thousands(HPI.CapScore(HPI.LevelValue(c.median, m.class, m.spec, m.level))) .. " (" .. signedPct(c.pct) .. ")", hex = "d9d9d9" }
end








HPI.BADGE_SIZE, HPI.BADGE_MAX = 22, 3
HPI.BADGE_ARC = { 122, 90, 58 }
HPI.PORTRAIT_DRAGON_SCALE = 64 / 44
function HPI.PortraitLayout(mode, nBadges, r, mirror, nudgeX, nudgeY, dragon)
  r = r or 32
  local s = HPI.BADGE_SIZE
  local out = { badges = {} }
  local sx = mirror and -1 or 1
  out.number = { x = sx * -8 + (nudgeX or 0), y = -r + 7 + (nudgeY or 0) }
  local shown = math.min(nBadges or 0, HPI.BADGE_MAX)
  local more = (nBadges or 0) > HPI.BADGE_MAX
  if mode == "beside" or mode == "below" then
    local x0 = (mode == "beside") and (sx * (r * HPI.PORTRAIT_DRAGON_SCALE + s / 2 + 2)) or (sx * (-(s + 2)))
    local y0 = (mode == "beside") and (r - s / 2) or (-r - 14 - s / 2)
    for i = 1, shown + (more and 1 or 0) do
      local e = { x = x0 + sx * (i - 1) * (s + 2), y = y0, s = s }
      if i > shown then out.more = e else out.badges[i] = e end
    end
    return out
  end
  local rr = dragon and (r * HPI.PORTRAIT_DRAGON_SCALE + s / 2 - 2) or (r + s / 2 + 5)
  for i = 1, shown do
    local d = math.rad(HPI.BADGE_ARC[i])
    out.badges[i] = { x = sx * rr * math.cos(d), y = rr * math.sin(d), s = s }
  end
  if more then local d = math.rad(26); out.more = { x = sx * rr * math.cos(d), y = rr * math.sin(d), s = s } end
  return out
end



function HPI.GetBadge(guidOrKey)
  local db = HPI.db
  local key = guidOrKey
  if db and type(guidOrKey) == "string" and not db.players[guidOrKey] then key = HPI.KeyForGUID(guidOrKey) end
  local p = db and key and db.players[key]
  local v = p and p.verdict
  local label, partial = "unknown", false
  if v and p.inspect then
    label = v.label or "unknown"
    partial = v.partial == true
    local days = (HPI.Now() - (v.t or 0)) / 86400
    local lvlDiff = (type(p.level) == "number" and type(v.level) == "number") and math.abs(p.level - v.level) or 0
    if days > 30 or lvlDiff >= 3 then label, partial = "unknown", false end
    if label == "unknown" and v.partial and v.partialLabel and days <= 30 and lvlDiff < 3 then partial = true end
  end
  local r, g, b = HPI.RGB(HPI.LabelHex(label))
  local score = nil
  if HPI.PointsFor and p then
    local res = HPI.PointsFor(p, HPI.Now(), p.level)
    if res then score = math.floor(res.total + 0.5) end
  end
  local rs = p and HPI.RatScoreOf and HPI.RatScoreOf(p) or nil
  return label, partial, HPI.LETTERS[label] or "?", r, g, b, p and p.rating or nil, score, rs
end


local function tbl(v) return type(v) == "table" and v or nil end
local function field(o, k) local ok, v = pcall(function() return o[k] end); return ok and tbl(v) or nil end


local function portraitOf(frame, globalName)
  if not tbl(frame) then return nil end
  return field(frame, "portrait") or tbl(_G and _G[globalName]) or frame
end


local function borderOf(frame, which)
  if not tbl(frame) then return nil end
  local tf = field(frame, "textureFrame")
  local cands = { field(frame, "borderTexture"), tbl(_G and _G[which == "target" and "TargetFrameTextureFrameTexture" or "PlayerFrameTexture"]),
    tf and field(tf, "texture") }
  for _, c in ipairs(cands) do
    if c then
      local ok, layer = pcall(c.GetDrawLayer, c)
      if ok and type(layer) == "string" then return c end
    end
  end
  return nil
end
local function portraitRadius(portrait)
  local ok, w = pcall(portrait.GetWidth, portrait)
  if ok and num(w) and w >= 24 and w <= 200 then return w / 2 end
  return 32
end










local function hoverLines(self)
  if type(self.lines) ~= "table" and type(self.linesFrom) == "table" then
    local src = self.linesFrom
    self.linesFrom = nil
    local ok, lines = pcall(src[1], src[2], src[3])
    self.lines = ok and type(lines) == "table" and lines or nil
  end
  return type(self.lines) == "table" and self.lines or nil
end
HPI.PortraitHoverLines = hoverLines

local function makeBadgeButton(parent)
  local s = HPI.BADGE_SIZE
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(s, s)
  pcall(b.SetFrameStrata, b, "MEDIUM")
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  b.bg:SetSize(s * 0.64, s * 0.64)
  b.bg:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(s * 0.6, s * 0.6)
  b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
  pcall(b.icon.SetMask, b.icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  b.ring = b:CreateTexture(nil, "OVERLAY")
  b.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  b.ring:SetSize(s * 1.7, s * 1.7)
  b.ring:SetPoint("TOPLEFT", b, "TOPLEFT", -s * 0.08, s * 0.08)
  b.crown = b:CreateTexture(nil, "OVERLAY")
  b.crown:SetTexture(HPI.BADGE_CROWN)
  b.crown:SetSize(s * 0.55, s * 0.55)
  b.crown:SetPoint("BOTTOM", b, "TOP", 0, -s * 0.25)
  b.crown:Hide()
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.label:Hide()
  b:SetScript("OnEnter", function(self)
    if not hoverLines(self) or not GameTooltip then return end
    pcall(GameTooltip.SetOwner, GameTooltip, self, "ANCHOR_RIGHT")
    pcall(GameTooltip.ClearLines, GameTooltip)
    for _, l in ipairs(self.lines) do
      local r, g, bb = HPI.RGB(l.hex or "ffffff")
      GameTooltip:AddLine(l.text, r, g, bb, true)
    end
    local dd = type(self.data) == "table" and self.data or nil
    if dd and dd.kind == "stat" and type(HPI.ShowStatSources) == "function" then
      GameTooltip:AddLine("Click: where it comes from", 0.55, 0.55, 0.55)
    elseif dd then
      GameTooltip:AddLine(self.isSelf == true and "Click for your card" or "Click for their card", 0.55, 0.55, 0.55)
    end
    pcall(GameTooltip.Show, GameTooltip)
  end)
  b:SetScript("OnLeave", function() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end)


  pcall(b.RegisterForClicks, b, "LeftButtonUp")
  b:SetScript("OnClick", function(self) HPI.BadgeClick(self) end)
  b:Hide()
  return b
end


function HPI.BadgeClick(b)
  local d = type(b) == "table" and type(b.data) == "table" and b.data or nil
  if not d then return nil end
  if d.kind == "stat" and type(HPI.ShowStatSources) == "function" and type(b.guid) == "string" then
    pcall(HPI.ShowStatSources, b.guid, d.x)
    return "sources"
  end
  if b.isSelf == true then if HPI.Slash then pcall(HPI.Slash, "me") end return "me" end
  if type(b.key) == "string" and HPI.OpenCard then pcall(HPI.OpenCard, b.key); return "card" end
  return nil
end

local function paintBadge(b, d)
  b.data = d
  b.icon:SetTexture(d.icon)
  pcall(b.icon.SetDesaturated, b.icon, d.former and true or false)
  b.icon:SetAlpha(d.former and 0.6 or 1)
  if d.joke then pcall(b.ring.SetVertexColor, b.ring, 1, 0.48, 0.85)
  elseif d.former then pcall(b.ring.SetVertexColor, b.ring, 0.55, 0.55, 0.6)
  else pcall(b.ring.SetVertexColor, b.ring, 1, 0.86, 0.45) end
  b.ringHex = d.joke and "ff7ad9" or (d.former and "8c8c99" or "ffdb73")
  if d.crown and not d.former then b.crown:Show() else b.crown:Hide() end
  b.icon:Show()
  b.label:Hide()
  b.lines, b.linesFrom = nil, { HPI.BadgeLines, d }
end

local function deco(which)
  local d = decos[which]
  if d then return d end
  d = { badges = {} }
  decos[which] = d
  return d
end

local function hideBadges(d)
  for _, b in ipairs(d.badges) do b:Hide() end
  if d.more then d.more:Hide() end
end
local function hideArt(d)
  if d.dragon then d.dragon:Hide() end
  if d.rim then d.rim:Hide() end
  d.tier = nil
end



local function paintArt(which, d, frame, portrait, m, st)
  if not (on(st, "portraitRank") and m.tier) then hideArt(d); return end
  local r = portraitRadius(portrait)
  if not d.rim then
    local border = borderOf(frame, which)
    local host, layer, sub = nil, "ARTWORK", 1
    if border then
      local okP, par = pcall(border.GetParent, border)
      host = okP and tbl(par) or nil
      local okL, l, sl = pcall(border.GetDrawLayer, border)
      if okL and type(l) == "string" then layer = l; sub = num(sl) and math.min(6, sl + 1) or 1 end
    end
    if not host then
      host = CreateFrame("Frame", nil, frame)
      host:SetAllPoints(frame)
      local okl, lv = pcall(frame.GetFrameLevel, frame)
      if okl and num(lv) then pcall(host.SetFrameLevel, host, lv + 2) end
    end
    d.dragon = host:CreateTexture(nil, layer, nil, sub)
    d.dragon:SetTexture(HPI.PORTRAIT_DRAGON)
    d.rim = host:CreateTexture(nil, layer, nil, math.min(7, sub + 1))
    d.rim:SetTexture(HPI.PORTRAIT_RING)
    pcall(d.rim.SetBlendMode, d.rim, "ADD")
  end
  local tier = m.tier
  if HPI.PORTRAIT_DRAGON_TIERS[tier] then
    local size = r * 2 * HPI.PORTRAIT_DRAGON_SCALE
    d.dragon:ClearAllPoints()
    d.dragon:SetSize(size, size)
    d.dragon:SetPoint("CENTER", portrait, "CENTER", 0, 0)
    d.mirror = which == "player"
    if d.mirror then d.dragon:SetTexCoord(1, 0, 0, 1) else d.dragon:SetTexCoord(0, 1, 0, 1) end
    local tint = HPI.PORTRAIT_TIER_TINT[tier]
    pcall(d.dragon.SetDesaturated, d.dragon, true)
    pcall(d.dragon.SetVertexColor, d.dragon, tint[1], tint[2], tint[3], 1)
    d.dragon:Show()
  else
    d.dragon:Hide()
  end
  local hex = HPI.PORTRAIT_TIER_HEX[tier] or m.rsHex
  local rr, rg, rb = HPI.RGB(hex or "ffffff")
  local size = (r + 3) * 2 * 64 / 58
  d.rim:ClearAllPoints()
  d.rim:SetSize(size, size)
  d.rim:SetPoint("CENTER", portrait, "CENTER", 0, 0)
  pcall(d.rim.SetVertexColor, d.rim, rr, rg, rb, 0.9)
  d.rim:Show()
  d.tier, d.rimHex = tier, hex
end

local function fightHides(st) return on(st, "portraitHideCombat") and (inFight or (HPI.CanCompute and HPI.CanCompute() == false)) end


local function paintBadges(which, d, frame, portrait, m, st)
  if not on(st, "portraitTitles") or fightHides(st) then hideBadges(d); return end
  local list = {}
  for i, b in ipairs(m.badges) do
    if not b.former or on(st, "portraitFormer") then list[#list + 1] = b end
  end
  if not list[1] then hideBadges(d); return end
  local mode = st.portraitPos or "auto"
  if mode == "auto" or mode == "above" then
    local hud = false
    mode = (mode == "auto" and hud) and "below" or "above"
  end
  if which == "player" and mode == "beside" then mode = "below" end
  local r = portraitRadius(portrait)
  local lay = HPI.PortraitLayout(mode, #list, r, which == "player", nil, nil, d.tier ~= nil and HPI.PORTRAIT_DRAGON_TIERS[d.tier] == true)
  d.mode = mode
  for i, pos in ipairs(lay.badges) do
    local b = d.badges[i]
    if not b then b = makeBadgeButton(UIParent); d.badges[i] = b end
    paintBadge(b, list[i])
    b.guid, b.key, b.isSelf = d.guid, d.key, d.isSelf
    b:ClearAllPoints()
    b:SetPoint("CENTER", portrait, "CENTER", pos.x, pos.y)
    local okl, lv = pcall(frame.GetFrameLevel, frame)
    if okl and num(lv) then pcall(b.SetFrameLevel, b, lv + 6) end
    b:Show()
  end
  for i = #lay.badges + 1, #d.badges do d.badges[i]:Hide() end
  if lay.more then
    if not d.more then d.more = makeBadgeButton(UIParent) end
    local mb, rest = d.more, #list - #lay.badges
    mb.icon:Hide(); mb.crown:Hide()
    pcall(mb.ring.SetVertexColor, mb.ring, 0.8, 0.8, 0.85)
    mb.label:SetText("+" .. rest)
    mb.label:Show()
    mb.linesFrom = nil
    mb.lines = {}
    for i = #lay.badges + 1, #list do
      local bd = list[i]
      mb.lines[#mb.lines + 1] = { text = (bd.joke and (bd.joke .. ": ") or "") .. (bd.former and "Former record: " or "Record: ") ..
        (bd.words or "?"), hex = bd.joke and JOKE or (bd.former and SILVER or GOLD) }
    end
    mb:ClearAllPoints()
    mb:SetPoint("CENTER", portrait, "CENTER", lay.more.x, lay.more.y)
    mb:Show()
  elseif d.more then
    d.more:Hide()
  end
end


local function makeNumber(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(30, 14)
  pcall(b.SetFrameStrata, b, "MEDIUM")
  b.letter = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.letter:SetPoint("CENTER", b, "CENTER", 0, 0)
  local ok, font, size = pcall(b.letter.GetFont, b.letter)
  pcall(b.letter.SetFont, b.letter, (ok and type(font) == "string") and font or "Fonts\\FRIZQT__.TTF", 11, "OUTLINE")
  b.outline = true
  b:SetScript("OnEnter", function(self)


    if self.isSelf ~= true and HPI.ShowInfo then pcall(HPI.ShowInfo, self, "target", 3, "badge"); return end
    if not hoverLines(self) or not GameTooltip then return end
    pcall(GameTooltip.SetOwner, GameTooltip, self, "ANCHOR_RIGHT")
    pcall(GameTooltip.ClearLines, GameTooltip)
    for _, l in ipairs(self.lines) do
      local r, g, bb = HPI.RGB(l.hex or "ffffff")
      GameTooltip:AddLine(l.text, r, g, bb, true)
    end
    pcall(GameTooltip.Show, GameTooltip)
  end)
  b:SetScript("OnLeave", function()
    if HPI.HideInfo then pcall(HPI.HideInfo) end
    if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end
  end)
  b:RegisterForClicks("LeftButtonUp")
  b:SetScript("OnClick", function(self)
    if self.isSelf == true and HPI.Slash then pcall(HPI.Slash, "me") return end
    if self.key and HPI.OpenCard then HPI.OpenCard(self.key) end
  end)
  b:Hide()
  return b
end

local function paintNumber(nb, which, frame, portrait, m, st)
  if not on(st, "badge") then nb:Hide(); return end
  nb.letter:SetText(m.numText)
  local r, g, b = HPI.RGB(m.numHex or GREY)
  nb.letter:SetTextColor(r, g, b)
  nb.lines, nb.linesFrom = nil, { HPI.PortraitNumberLines, m, st }
  local lay = HPI.PortraitLayout("above", 0, portraitRadius(portrait), which == "player", st.badgeX or 0, st.badgeY or 0)
  nb:ClearAllPoints()
  nb:SetPoint("CENTER", portrait, "CENTER", lay.number.x, lay.number.y)
  local okl, lv = pcall(frame.GetFrameLevel, frame)
  if okl and num(lv) then pcall(nb.SetFrameLevel, nb, lv + 6) end
  nb:Show()
end

local function hideAll(which)
  local d = decos[which]
  if d then hideBadges(d); hideArt(d); if d.number then d.number:Hide() end end
  if which == "target" and badge then badge:Hide() end
end

function HPI.PortraitDeco(which) return decos[which] end

function HPI.AnchorBadge()
  if not cdAnchor then return end
  local st = settings()
  cdAnchor:ClearAllPoints()
  if TargetFrame then
    cdAnchor:SetPoint("TOPLEFT", TargetFrame, "TOPRIGHT", st.badgeX or 0, st.badgeY or 0)
  else
    cdAnchor:SetPoint("TOP", UIParent, "TOP", st.badgeX or 0, -120 + (st.badgeY or 0))
  end
end


function HPI.BadgeFrame() return cdAnchor end
function HPI.PortraitNumber() return badge end

function HPI.PortraitCombat(fight)
  inFight = fight and true or false
  local st = settings()
  if inFight then
    if on(st, "portraitHideCombat") then
      for _, d in pairs(decos) do hideBadges(d) end
    end
  elseif HPI.UpdateBadge then
    pcall(HPI.UpdateBadge)
  end
end

function HPI.CreateBadge()
  if badge then return badge end
  installWords()
  cdAnchor = CreateFrame("Frame", nil, UIParent)
  cdAnchor:SetSize(20, 20)
  badge = makeNumber(UIParent)
  HPI.AnchorBadge()
  if HPI.PortraitFadeHooks then pcall(HPI.PortraitFadeHooks) end
  evFrame = CreateFrame("Frame")
  HPI.PerfFrame(evFrame, "TargetBadge")
  evFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then HPI.PortraitCombat(true)
    elseif event == "PLAYER_REGEN_ENABLED" then HPI.PortraitCombat(false)
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
      if HPI.After then HPI.After(2.5, function() pcall(HPI.UpdateSelfCrest) end) end
    elseif event == "GET_ITEM_INFO_RECEIVED" then pcall(HPI.SelfCrestItemLoaded)
    else pcall(HPI.UpdateSelfCrest) end
  end)
  for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD",
    "GET_ITEM_INFO_RECEIVED" }) do
    pcall(evFrame.RegisterEvent, evFrame, e)
  end
  if HPI.CdAnchorTarget then pcall(HPI.CdAnchorTarget) end
  return badge
end

local function ownModel()
  local card = HPI.OwnCard and HPI.OwnCard() or nil
  local key = HPI.OwnKey and HPI.OwnKey() or nil
  return HPI.PortraitModel(nil, key, HPI.PlayerGUID and HPI.PlayerGUID() or nil, { card = card, self = true })
end





local fadeHooked, fadeLast = {}, {}
local function fadeHost(which)
  local f = rawget(_G, which == "player" and "PlayerFrame" or "TargetFrame")
  return type(f) == "table" and f or nil
end
local function hostAlpha(which)
  local f = fadeHost(which)
  if not f or type(f.GetAlpha) ~= "function" then return 1 end
  local ok, a = pcall(f.GetAlpha, f)
  a = ok and HPI.Plain(a, "number") or nil
  if not a then return 1 end
  return math.max(0, math.min(1, a))
end
function HPI.PortraitFollowAlpha(which, fromHook)
  local a = hostAlpha(which)

  if fromHook and fadeLast[which] == a then return a end
  fadeLast[which] = a
  local d = decos[which]
  local set = function(p) if type(p) == "table" and p.SetAlpha then pcall(p.SetAlpha, p, a) end end
  if d then
    for _, b in ipairs(d.badges) do set(b) end
    set(d.more); set(d.number)
  end
  if which == "target" then
    set(badge)
    local row = HPI.CdTargetRow and HPI.CdTargetRow() or nil
    set(type(row) == "table" and row.frame or nil)
  end
  return a
end
local function hookFade(which)
  if fadeHooked[which] then return end
  local f = fadeHost(which)
  if not f or type(f.SetAlpha) ~= "function" or type(hooksecurefunc) ~= "function" then return end
  if pcall(hooksecurefunc, f, "SetAlpha", function() pcall(HPI.PortraitFollowAlpha, which, true) end) then
    fadeHooked[which] = true
  end
end


function HPI.PortraitFadeHooks()
  hookFade("player"); hookFade("target")
  pcall(HPI.PortraitFollowAlpha, "player"); pcall(HPI.PortraitFollowAlpha, "target")
end

local function dress(which, frame, portraitName, m, nb, guid, key, isSelf)
  local st = settings()
  local portrait = portraitOf(frame, portraitName)
  local d = deco(which)
  d.model, d.guid, d.key, d.isSelf = m, guid, key, isSelf == true
  paintArt(which, d, frame, portrait, m, st)
  paintBadges(which, d, frame, portrait, m, st)
  if nb then paintNumber(nb, which, frame, portrait, m, st) end
  hookFade(which)
  pcall(HPI.PortraitFollowAlpha, which)
end

HPI.SELF_RETRY_EVERY, HPI.SELF_RETRY_MAX = 3, 40
local selfRetry = { n = 0, pending = false, known = false }
local function selfUnknown()
  local d = decos.player
  return not (d and type(d.model) == "table" and d.model.known)
end
function HPI.SelfCrestRetry(soon)
  if selfRetry.pending or selfRetry.n >= HPI.SELF_RETRY_MAX or not HPI.After then return false end
  selfRetry.pending = true
  HPI.After(soon and 1 or HPI.SELF_RETRY_EVERY, function()
    selfRetry.pending = false
    selfRetry.n = selfRetry.n + 1
    if not selfUnknown() then return end
    if HPI.OwnCard then pcall(HPI.OwnCard, true) end
    pcall(HPI.UpdateSelfCrest)
  end)
  return true
end
function HPI.SelfCrestItemLoaded()
  if selfRetry.known or not selfUnknown() then return end
  HPI.SelfCrestRetry(true)
end

function HPI.UpdateSelfCrest()
  if not HPI.db or not badge then return end
  local st = settings()
  local pf = _G and _G.PlayerFrame
  if not on(st, "portraitSelf") or not tbl(pf) then hideAll("player"); return end
  local ok, m = pcall(ownModel)
  if not ok then hideAll("player"); HPI.SelfCrestRetry(); return end
  local d = deco("player")
  if not d.number then d.number = makeNumber(UIParent); d.number.isSelf = true end
  dress("player", pf, "PlayerPortrait", m, d.number, HPI.PlayerGUID and HPI.PlayerGUID() or nil,
    HPI.OwnKey and HPI.OwnKey() or nil, true)
  if type(m) == "table" and m.known then
    if not selfRetry.known then
      selfRetry.known = true
      local rs, r = HPI.recState, HPI.db.records
      if selfRetry.n > 0 and HPI.CheckOwnRecord and type(rs) == "table" and not rs.seeding and type(r) == "table" and r.seeded then
        pcall(HPI.CheckOwnRecord)
        local ok2, m2 = pcall(ownModel)
        if ok2 and type(m2) == "table" then
          dress("player", pf, "PlayerPortrait", m2, d.number, HPI.PlayerGUID and HPI.PlayerGUID() or nil,
            HPI.OwnKey and HPI.OwnKey() or nil, true)
        end
      end
    end
  else
    selfRetry.known = false
    HPI.SelfCrestRetry()
  end
end

function HPI.UpdateBadge()
  if not badge or not HPI.db then return end
  if HPI.Light and HPI.Light() then return end
  pcall(HPI.UpdateSelfCrest)
  local guid = HPI.Plain(HPI.Safe(UnitGUID, "target"), "string")
  local isSelf = guid ~= nil and HPI.Safe(UnitIsPlayer, "target") == true and guid == HPI.PlayerGUID()
  local id = (not isSelf) and HPI.Identity("target") or nil
  if not id and not isSelf then badge.key, badge.isSelf = nil, false; hideAll("target"); return end
  local m
  if isSelf then
    badge.key, badge.isSelf = HPI.OwnKey and HPI.OwnKey() or nil, true
    m = ownModel()
  else
    badge.key, badge.isSelf = id.key, false
    m = HPI.PortraitModel(HPI.db.players[id.key], id.key, id.guid, {})
  end
  dress("target", TargetFrame, "TargetFramePortrait", m, badge, isSelf and guid or id.guid, badge.key, isSelf)
end
