





































local ADDON, HPI = ...

if not HPI.IsForever() then return end

local SU = { DELAY = 6, RESUME = 1, VERSION = 1 }
HPI.SETUP = SU


SU.NEW = { roleTank = false, roleHealer = false, roleDamage = false, layerTrack = true, zoneFinder = true }
if type(HPI.DEFAULTS) == "table" and type(HPI.DEFAULTS.settings) == "table" then
  for k, v in pairs(SU.NEW) do
    if HPI.DEFAULTS.settings[k] == nil then HPI.DEFAULTS.settings[k] = v end
    if type(HPI.SETTING_SPEC) == "table" and HPI.SETTING_SPEC[k] == nil then HPI.SETTING_SPEC[k] = { kind = "bool" } end
  end
end

local function db() return HPI.db end
local function settings() return HPI.db and HPI.db.settings or {} end
local function num(v) return type(v) == "number" and v == v end
local function inFight()
  return HPI.Safe(InCombatLockdown) == true or HPI.Safe(UnitAffectingCombat, "player") == true
end
SU.InFight = inFight

local listeners = {}
function HPI.SetupListen(fn) if type(fn) == "function" then listeners[#listeners + 1] = fn end end
local function told(key, value) for _, fn in ipairs(listeners) do pcall(fn, key, value) end end

function HPI.SetupWants(key) return settings()[key] ~= false end


SU.ROLES = { "tank", "healer", "damage" }
SU.ROLE_KEY = { tank = "roleTank", healer = "roleHealer", damage = "roleDamage" }
SU.ROLE_WORD = { tank = "Tank", healer = "Healer", damage = "Damage" }
SU.ROLE_HEAD = { tank = "For tanks", healer = "For healers", damage = "For damage" }

SU.CLASS_ROLES = { WARRIOR = { "tank", "damage" }, PALADIN = { "tank", "healer", "damage" },
  DRUID = { "tank", "healer", "damage" }, PRIEST = { "healer", "damage" }, SHAMAN = { "healer", "damage" },
  ROGUE = { "damage" }, HUNTER = { "damage" }, MAGE = { "damage" }, WARLOCK = { "damage" } }

SU.FIRST = {
  healer = { "HEAL_POWER", "HEALING", "MANA_POOL", "MANA", "MP5", "SPELL_CRIT", "INT", "SPI" },
  tank = { "ARMOR", "STA", "HEALTH", "DEFENSE", "DODGE", "PARRY", "BLOCK", "BLOCK_VALUE" },
  damage = { "AP_TOTAL", "ATTACK_POWER", "SPELL_POWER", "CRIT", "SPELL_CRIT", "HIT", "SPELL_HIT", "HASTE" },
}
SU.FIRST_WORDS = { healer = "Healing power and Mana", tank = "Armor, Stamina and Defense",
  damage = "Attack power or Spell power, Crit and Hit" }


function HPI.SetupRoleOf(class, spec)
  if type(spec) ~= "string" or spec == "" then return nil end
  local r = HPI.ROLE_OF and HPI.ROLE_OF[spec] and HPI.ROLE_OF[spec][class]
  if r == "tank" then return "tank" elseif r == "heal" then return "healer" end
  return "damage"
end

local function ownSpec()
  local ok, card = pcall(function() return HPI.OwnCard and HPI.OwnCard() end)
  if ok and type(card) == "table" then return card.class, card.spec, card end
  return nil
end
SU.OwnSpec = ownSpec


function HPI.SetupRoles()
  local s = settings()
  local out = {}
  for _, r in ipairs(SU.ROLES) do out[r] = s[SU.ROLE_KEY[r]] == true end
  local class, spec = ownSpec()
  local mine = HPI.SetupRoleOf(class, spec)
  if mine and out[mine] then out.main = mine
  else for _, r in ipairs(SU.ROLES) do if out[r] then out.main = r; break end end end
  return out
end


function HPI.SetupCardRole(class, spec)
  local roles = HPI.SetupRoles()
  if not roles.main then return nil end
  local r = HPI.SetupRoleOf(class, spec)
  if r and roles[r] then return r end
  return roles.main
end



function HPI.SetupOrderStats(list, class, spec, role)
  if type(list) ~= "table" then return list end
  if role == nil then role = HPI.SetupCardRole(class, spec) end
  if role == false or not SU.FIRST[role] then return list end
  if not role then return list end
  local want = {}
  for i, k in ipairs(SU.FIRST[role]) do want[k] = i end
  local moved, rest = {}, {}
  for _, r in ipairs(list) do
    if not r.head and r.key and want[r.key] then moved[#moved + 1] = r else rest[#rest + 1] = r end
  end
  if #moved == 0 then return list end
  table.sort(moved, function(a, b) return want[a.key] < want[b.key] end)

  local out, i = {}, 1
  out[1] = rest[1]
  i = 2
  while rest[i] and not rest[i].head do out[#out + 1] = rest[i]; i = i + 1 end
  out[#out + 1] = { head = SU.ROLE_HEAD[role] }
  for _, r in ipairs(moved) do out[#out + 1] = r end

  while rest[i] do
    local r = rest[i]
    if r.head then
      local nxt = rest[i + 1]
      if nxt and not nxt.head then out[#out + 1] = r end
    else out[#out + 1] = r end
    i = i + 1
  end
  return out
end


if type(HPI.SheetStatList) == "function" then
  local orig = HPI.SheetStatList
  SU.StatListOrig = orig
  HPI.SheetStatList = function(nums, base, rank, class, spec, ...)
    local list = orig(nums, base, rank, class, spec, ...)
    local ok, out = pcall(HPI.SetupOrderStats, list, class, spec)
    if ok and type(out) == "table" then return out end
    return list
  end
end



local function hasTab(name)
  local ok, tabs = pcall(function() return HPI.WindowTabs and HPI.WindowTabs() end)
  for _, t in ipairs(ok and type(tabs) == "table" and tabs or {}) do if t.name == name then return true end end
  return false
end
function HPI.SetupBoardView(role)
  local v = { main = "players", tab = "points" }
  if role == "healer" then
    local want = "healers"
    if type(HPI.HealerBoardTab) == "function" then
      local ok, t = pcall(HPI.HealerBoardTab)
      if ok and type(t) == "string" and t ~= "" then want = t end
    end
    if hasTab(want) then v.main = want end
  end
  return v
end
local function applyBoardView()
  local roles = HPI.SetupRoles()
  if not roles.main or not HPI.db then return end
  if type(HPI.db.board) ~= "table" then HPI.db.board = {} end
  local v = HPI.SetupBoardView(roles.main)
  HPI.db.board.main, HPI.db.board.tab = v.main, v.tab
end


local function setBool(key, v)
  if HPI.SetSetting and HPI.SETTING_SPEC and HPI.SETTING_SPEC[key] then return HPI.SetSetting(key, v and true or false) end
  settings()[key] = v and true or false
  return true
end
local function setSync(v)
  setBool("sync", v)
  local W, Y = HPI.SyncWireState, HPI.Sync
  if type(W) ~= "table" or not W.st then return end
  if not v then
    if type(Y) == "table" and type(Y.Clear) == "function" then pcall(Y.Clear, W.st) end
  elseif not W.helloAt then W.helloAt = HPI.Clock() + 5 end
end
local function setLowLevels(v)
  local board = HPI.BoardFrame and HPI.BoardFrame()
  local d = HPI.BoardDB and HPI.BoardDB() or (HPI.db and HPI.db.board)
  if type(d) ~= "table" then return end
  if (d.lowLevels == true) == (v == true) then return end

  local chip = board and rawget(board, "lowChip")
  if type(chip) == "table" and chip.GetScript and type(chip:GetScript("OnClick")) == "function" then
    pcall(chip:GetScript("OnClick"), chip, "LeftButton")
  end
  d.lowLevels = v == true
end

local function ownPoints()
  local _, _, card = ownSpec()
  if card and num(card.points) then
    local score = HPI.ShowCard(card)
    return HPI.Thousands(score), score
  end
  return nil
end
SU.OwnPoints = ownPoints
local function chex(t, h) return "|cff" .. h .. tostring(t) .. "|r" end


local function ownClass()
  local _, c = HPI.Safe(UnitClass, "player")
  c = HPI.Plain(c, "string")
  if c then return c end
  local class = ownSpec()
  return class
end
SU.OwnClass = ownClass
function HPI.SetupOwnSummary()
  local class, spec, card = ownSpec()
  class = class or ownClass()
  local out = { class = class, spec = spec }
  out.name = HPI.Plain(HPI.Safe(UnitName, "player"), "string")
  out.level = HPI.Plain(HPI.Safe(UnitLevel, "player"), "number") or (card and card.level)
  out.classHex = HPI.ClassHex and HPI.ClassHex(class) or "ffffff"
  out.label = spec and HPI.SpecLabel and HPI.SpecLabel(class, spec) or
    (class and HPI.Rules and HPI.Rules.CLASS_NAMES and HPI.Rules.CLASS_NAMES[class]) or nil
  if card and num(card.points) then
    out.points = HPI.ShowCard(card)
    out.pointsText = HPI.Thousands(out.points)
    out.pointsHex = (HPI.RatScoreHexFor and HPI.RatScoreHexFor(HPI.ScoreRaw(card), card.class, card.spec, card.lv)) or
      (HPI.RatScoreHex and HPI.RatScoreHex(card.points)) or "ffffff"
  end
  if card and num(card.ilvl) then out.ilvl = card.ilvl end
  return out
end
local function lowCount()
  local n, low = 0, 0
  local min = HPI.BOARD_MIN_LEVEL or 10
  for _, p in pairs(HPI.db and HPI.db.players or {}) do
    if type(p) == "table" then
      n = n + 1
      if num(p.level) and p.level < min then low = low + 1 end
    end
  end
  return low, n
end


SU.OPTIONS = {
  roleTank = { label = "Tank", line = "You tank: Armor, Stamina and Defense first on cards." },
  roleHealer = { label = "Healer", line = "You heal: Healing power and Mana first on cards." },
  roleDamage = { label = "Damage", line = "You deal damage: Attack power or Spell power, Crit and Hit first." },
  plates = { label = "On nameplates", line = "The score over other players' names in the world.",
    get = function() return settings().plates == true end, set = function(v) setBool("plates", v) end,
    preview = function()
      local p = ownPoints()
      return p and ("A player as geared as you shows " .. p .. " over their name.") or
        "A player's score shows small over their name."
    end },
  tooltip = { label = "On tooltips", line = "The score and their gear when you hover a player.",
    get = function() return settings().tooltip == true end, set = function(v) setBool("tooltip", v) end,
    preview = function()
      local p = ownPoints()
      return p and ("Your own tooltip would read " .. HPI.BRAND .. " " .. p .. ".") or
        ("Hover a player: " .. HPI.BRAND .. ", item level and spec.")
    end },

  weightsUse = { label = "Use my weights", line = "Scores use the weights you saved in the Weights tab (where you saved any).",
    get = function() local m = HPI.WeightsMineDB and HPI.WeightsMineDB(); return m ~= nil and m.use ~= false end,
    set = function(v) if HPI.WeightsUseMine then HPI.WeightsUseMine(v == true) end end },
  weightsShare = { label = "Share my weights", line = "The Weights tab shows a code you can paste to a friend.",
    get = function() local m = HPI.WeightsMineDB and HPI.WeightsMineDB(); return m ~= nil and m.share == true end,
    set = function(v) if HPI.WeightsShareOn then HPI.WeightsShareOn(v == true) end end },

  zonesAnswer = { label = "Answer layer asks", line = "A " .. HPI.BRAND .. " user's ask to join your layer shows; " ..
    "you pick yes or no.",
    get = function() local LA = HPI.LayerAsk; return not (LA and LA.AnswersOn) or LA.AnswersOn() == true end,
    set = function(v) if HPI.LayerAsk and HPI.LayerAsk.SetAnswers then HPI.LayerAsk.SetAnswers(v == true) end end },
  minimapButton = { label = "Minimap button", line = "The " .. HPI.BRAND .. " logo on the minimap's edge. " ..
    "Left-click: the board; right-click: all settings.",
    get = function() return settings().minimapButton ~= false end, set = function(v) setBool("minimapButton", v) end },
  recordSound = { label = "Sound for new records", line = "A short sound when someone sets a new class record.",
    get = function() return settings().recordSound == true end, set = function(v) setBool("recordSound", v) end },
  sync = { label = "Share with " .. HPI.BRAND .. " users", line =
    "Send and receive cards with guild, group and friends who run " .. HPI.BRAND .. ".",
    get = function() return settings().sync ~= false end, set = function(v) setSync(v) end,
    preview = function()
      local ok, s = pcall(function() return HPI.SyncStatus and HPI.SyncStatus() end)
      local n = ok and type(s) == "table" and num(s.peers) and s.peers or nil
      if not n then return nil end
      return n .. (n == 1 and " player" or " players") .. " with " .. HPI.BRAND .. " heard this session."
    end },
  syncShare = { label = "Also share players you inspect", line = "Off: you send only your own character's card.",
    get = function() return settings().syncShare ~= false end, set = function(v) setBool("syncShare", v) end },
  lowLevels = { label = "Show players under level 10", line = "Bank and mail alts stay out of the board unless this is on.",
    get = function()
      local d = HPI.BoardDB and HPI.BoardDB() or (HPI.db and HPI.db.board) or {}
      return d.lowLevels == true
    end, set = function(v) setLowLevels(v) end,
    preview = function()
      local low, n = lowCount()
      if n == 0 then return "No players stored yet." end
      return low .. " of your " .. n .. " stored players are under level " .. (HPI.BOARD_MIN_LEVEL or 10) .. "."
    end },
  layerTrack = { label = "Layer tracking", line = "Notes the layer you saw each player on, and when they play.",
    get = function() return settings().layerTrack ~= false end, set = function(v) setBool("layerTrack", v) end,
    preview = function()
      local f = SU.layerOrig and SU.layerOrig.LayerNow or HPI.LayerNow
      if type(f) ~= "function" then return nil end
      local ok, n = pcall(f)
      if ok and num(n) then return "You are on layer " .. n .. " now (your own count)." end
      return nil
    end },
  zoneFinder = { label = "Zone finder", line = "Shows where players you know were last seen, by zone.",
    get = function() return settings().zoneFinder ~= false end, set = function(v) setBool("zoneFinder", v) end },
}


function HPI.SetupClassRoles(class)
  return SU.CLASS_ROLES[class or ownClass() or ""] or SU.ROLES
end
local function rolesSaved()
  local st = HPI.SetupState and HPI.SetupState()
  if st and st.rolesSaved then return true end
  local s = settings()
  for _, r in ipairs(SU.ROLES) do if s[SU.ROLE_KEY[r]] == true then return true end end
  return false
end
local function makeDraft()
  if rolesSaved() then SU.draft = nil; return end
  local class, spec = ownSpec()
  class = class or ownClass()
  local list = HPI.SetupClassRoles(class)
  local want = #list == 1 and list[1] or HPI.SetupRoleOf(class, spec)
  local d = {}
  for _, r in ipairs(list) do d[r] = (r == want) end
  SU.draft = d
end
SU.MakeDraft = makeDraft
local function roleOn(r)
  if SU.draft then return SU.draft[r] == true end
  return settings()[SU.ROLE_KEY[r]] == true
end

local function saveRoles(flip)
  local list = HPI.SetupClassRoles()
  local vals = {}
  for _, r in ipairs(SU.ROLES) do vals[r] = roleOn(r) end
  if flip then vals[flip] = not vals[flip] end
  SU.draft = nil
  SU.savingRoles = true
  for _, r in ipairs(list) do setBool(SU.ROLE_KEY[r], vals[r]) end
  SU.savingRoles = false
  local st = HPI.SetupState and HPI.SetupState()
  if st then st.rolesSaved = true end
  applyBoardView()
end
SU.SaveRoles = saveRoles
for _, r in ipairs(SU.ROLES) do
  local o = SU.OPTIONS[SU.ROLE_KEY[r]]
  o.get = function() return roleOn(r) end
  o.set = function(v) if roleOn(r) ~= (v == true) then saveRoles(r) end end
end

function HPI.SetupShownRoles()
  local out = {}
  for _, r in ipairs(SU.ROLES) do out[r] = roleOn(r) end
  local class, spec = ownSpec()
  local mine = HPI.SetupRoleOf(class, spec)
  if mine and out[mine] then out.main = mine
  else for _, r in ipairs(SU.ROLES) do if out[r] then out.main = r; break end end end
  return out
end

function HPI.SetupOption(id) return SU.OPTIONS[id] end

function HPI.SetupToggle(id)
  local o = SU.OPTIONS[id]
  if not (o and o.get and o.set) or not HPI.db then return nil end
  local v = not o.get()
  local ok, err = pcall(o.set, v)
  if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "setup", err) end
  if not ok and not SU.errorShown then SU.errorShown = true; HPI.Print("setup error (shown once): " .. tostring(err)) end
  told(id, o.get())
  return o.get()
end


local B = HPI.BRAND
SU.PAGES = {
  { id = "welcome", title = "Welcome to " .. B, lines = {
    B .. " scores each player's gear for their spec, out of 1,000.",
    "It shows on nameplates and tooltips, ranks everyone you see and keeps class records.",
    "A few quick choices. Change any of them later in Settings." } },
  { id = "card", title = "Your card", lines = {
    "This is your " .. B .. " card. Click it to open the real one; the setup moves beside it." }, box = "card" },
  { id = "role", title = "Your role", lines = { "Pick the roles you play. Your cards show their numbers first." },
    options = { "roleTank", "roleHealer", "roleDamage" }, preview = "order", point = "roles",
    extra = { label = "Open the Roles tab", hint = "The Roles tab ranks players as tanks, healers and damage; it opens on your role." } },
  { id = "show", title = "Where your score shows", lines = { "Turn either off if it gets in your way." },
    options = { "plates", "tooltip" }, preview = "show", point = "score" },
  { id = "records", title = "Class records", lines = {
    B .. " keeps the best score and stats seen for each class and spec. A new best can play a sound." },
    options = { "recordSound" }, extra = { label = "Play it", hint = "Plays the record sound once" }, preview = "record",
    point = "rank" },
  { id = "share", title = "Sharing", lines = {
    "Players who run " .. B .. " can share cards, so you see players you never inspected." },
    options = { "sync", "syncShare" }, point = "seenBy" },
  { id = "list", title = "The board", lines = { "The board ranks the player list and everyone you have seen by " .. B .. "." },
    options = { "lowLevels" }, preview = "board", point = "board" },
  { id = "layers", title = "Layers and zones", lines = { "Where and on which layer players were seen." },
    options = { "layerTrack", "zoneFinder" }, point = "seen" },
  { id = "minimap", title = "Minimap button", lines = {
    "The " .. B .. " logo sits on your minimap's edge. Drag it to move it." },
    options = { "minimapButton" }, preview = "minimap", point = "minimap" },
  { id = "advanced", title = "All settings", lines = {
    "Every " .. B .. " setting, in groups. Hover one to see what it does; a click saves it." }, all = true },
  { id = "done", title = "You are set", lines = { "Everything is a click away. Each button opens it and points at it." },
    actions = { "why", "how", "board", "tour", "again" } },
}
SU.INDEX = {}
for i, p in ipairs(SU.PAGES) do SU.INDEX[p.id] = i end



SU.HELP = {
  roleTank = { "I tank", "Your cards show Armor, Stamina and Defense first.", "Tank numbers lead on cards.", "Cards keep their usual order." },
  roleHealer = { "I heal", "Your cards show Healing power and Mana first; the board opens on Healers.",
    "Healer numbers lead on cards.", "Cards keep their usual order." },
  roleDamage = { "I deal damage", "Your cards show Attack power or Spell power, Crit and Hit first.",
    "Damage numbers lead on cards.", "Cards keep their usual order." },
  layerTrack = { "Track layers", "Notes which layer you saw each player on.", "The layer shows by last seen.",
    "No layer is kept or shown." },
  zoneFinder = { "Zone finder", "Shows where players you know were last seen, by zone.", "Last seen zones show.",
    "No zone list." },
  minimapButton = { "Minimap button", "The " .. HPI.BRAND .. " logo on the minimap's edge; drag it to move it.",
    "Left-click opens the board, right-click all settings.", "No minimap button." },
}
SU.HELP_IDS = { "roleTank", "roleHealer", "roleDamage", "layerTrack", "zoneFinder", "minimapButton" }
local helpOrig = HPI.SettingHelp
SU.SettingHelpOrig = helpOrig
HPI.SettingHelp = function(id)
  local h = SU.HELP[id]
  if not h then return helpOrig and helpOrig(id) or nil end
  local d = HPI.DEFAULTS and HPI.DEFAULTS.settings and HPI.DEFAULTS.settings[id]
  return { label = h[1], what = h[2], on = h[3], off = h[4], kind = "bool", default = d and "on" or "off" }
end
if type(HPI.SETTINGS_GROUPS) == "table" then
  local have = false
  for _, g in ipairs(HPI.SETTINGS_GROUPS) do if g.id == "setup" then have = true end end
  if not have then
    local items = {}
    for _, id in ipairs(SU.HELP_IDS) do items[#items + 1] = { key = id } end
    HPI.SETTINGS_GROUPS[#HPI.SETTINGS_GROUPS + 1] = { id = "setup", head = "Role, layers and minimap", col = 2,
      items = items }
  end
end
if type(HPI.SETTING_ORDER) == "table" then
  local inOrder = {}
  for _, k in ipairs(HPI.SETTING_ORDER) do inOrder[k] = true end
  for _, id in ipairs(SU.HELP_IDS) do
    if not inOrder[id] and HPI.SETTING_SPEC and HPI.SETTING_SPEC[id] then HPI.SETTING_ORDER[#HPI.SETTING_ORDER + 1] = id end
  end
end

local setOrig = HPI.SetSetting
SU.SetSettingOrig = setOrig
if type(setOrig) == "function" then
  HPI.SetSetting = function(key, ...)
    local a, b = setOrig(key, ...)
    if a and (key == "roleTank" or key == "roleHealer" or key == "roleDamage") and not SU.savingRoles then
      SU.draft = nil
      local st = HPI.SetupState and HPI.SetupState()
      if st then st.rolesSaved = true end
      pcall(applyBoardView)
    end
    return a, b
  end
end


function HPI.SetupPageOptions(i)
  local p = SU.PAGES[i]
  if not p then return {} end
  if p.id ~= "role" then return p.options or {} end
  local out = {}
  for _, r in ipairs(HPI.SetupClassRoles()) do out[#out + 1] = SU.ROLE_KEY[r] end
  return out
end


function HPI.SetupPageLines(i)
  local p = SU.PAGES[i]
  if not p then return {} end
  local out = {}
  for _, l in ipairs(p.lines or {}) do out[#out + 1] = l end
  if p.id == "welcome" then

    local me = HPI.SetupOwnSummary()
    if me.pointsText then
      out[#out + 1] = "Your " .. B .. " now: " .. chex(me.pointsText, me.pointsHex) ..
        (me.label and (" as " .. chex(me.label, me.classHex)) or "") .. "."
    end
    if SU.existing then out[#out + 1] = "Your current settings are already picked; change only what you want." end
  elseif p.id == "role" then
    local class, spec = ownSpec()
    local mine = HPI.SetupRoleOf(class, spec)
    local list = HPI.SetupClassRoles()
    if #list == 1 then
      local cn = HPI.Rules and HPI.Rules.CLASS_NAMES and HPI.Rules.CLASS_NAMES[ownClass() or ""] or "Your class"
      out[#out + 1] = cn .. "s only deal damage, so Damage is picked."
    elseif mine then
      local label = HPI.SpecLabel and HPI.SpecLabel(class, spec) or spec
      out[#out + 1] = "Your spec now: " .. chex(label, HPI.ClassHex and HPI.ClassHex(class) or "ffffff") .. " (" ..
        SU.ROLE_WORD[mine]:lower() .. ")."
    end
    local roles = HPI.SetupShownRoles()
    if roles.main then
      local v = HPI.SetupBoardView(roles.main)
      out[#out + 1] = "Cards show " .. SU.FIRST_WORDS[roles.main] .. " first; " ..
        (v.main == "healers" and "the board opens on Healers." or ("the board opens ranked by " .. B .. "."))
    else
      out[#out + 1] = "None picked: cards and the board stay as they are."
    end
  end
  return out
end


function HPI.SetupState()
  local d = db()
  if not d then return nil end
  if type(d.setup) ~= "table" then d.setup = {} end
  return d.setup
end
function HPI.SetupDue()
  local st = HPI.SetupState()
  return st ~= nil and st.done ~= true
end
local function markDone(how)
  local st = HPI.SetupState()
  if not st then return end
  if st.done and how == "closed" then return end
  st.done, st.how, st.v, st.t = true, how, SU.VERSION, HPI.Now()
end
SU.MarkDone = markDone

SU.page = 1





SU.AUTO = { first = true, resume = true }

function HPI.SetupOpen(why, i)
  if not HPI.db then return false end
  i = num(i) and SU.PAGES[i] and i or 1
  local auto = SU.AUTO[why] == true
  if auto and inFight() then
    SU.waitPage = i
    return false
  end
  SU.waitPage = nil
  SU.page = i
  if why ~= "resume" then SU.why = why end
  if not auto then SU.tour, SU.moved = nil, nil end
  if SU.PAGES[i].id == "role" then makeDraft() end
  if type(HPI.SetupViewShow) ~= "function" then return false end
  return HPI.SetupViewShow(i) == true
end
function HPI.SetupShown() return type(HPI.SetupViewShown) == "function" and HPI.SetupViewShown() == true end
function HPI.SetupPage() local p = SU.PAGES[SU.page]; return SU.page, p and p.id end
function HPI.SetupFrame() return type(HPI.SetupViewFrame) == "function" and HPI.SetupViewFrame() or nil end


function HPI.SetupGo(i)
  if not SU.PAGES[i] then return false end
  if SU.page ~= i then SU.tour = nil end
  SU.page = i
  if SU.PAGES[i].id == "role" then makeDraft() end
  if type(HPI.SetupViewShow) == "function" then HPI.SetupViewShow(i) end
  return true
end
function HPI.SetupNext()
  local p = SU.PAGES[SU.page]
  if p and p.id == "role" and SU.draft then saveRoles() end
  if SU.page >= #SU.PAGES then return HPI.SetupEnd("finished") end
  return HPI.SetupGo(SU.page + 1)
end
function HPI.SetupBack() if SU.page > 1 then return HPI.SetupGo(SU.page - 1) end return false end

function HPI.SetupEnd(how)
  markDone(how)
  SU.closing = true
  if type(HPI.SetupViewHide) == "function" then pcall(HPI.SetupViewHide) end
  SU.closing = false
  SU.waitPage = nil
  local again = "Run setup again is in the Settings tab."
  if how == "finished" then HPI.Print("Setup saved. " .. again)
  elseif how == "skipped" then HPI.Print("Setup skipped; nothing else changed. " .. again)
  else HPI.Print("Setup closed. " .. again) end
  return true
end

function HPI.SetupOnHide()
  if SU.closing or SU.fightHide then return end
  HPI.SetupEnd("closed")
end


function HPI.SetupOpenCard()
  local key = HPI.OwnKey and HPI.OwnKey()
  if not key then return false, "Your name is not readable yet; try again in a moment." end
  if inFight() then return false, "Not while fighting." end
  local ok, r = pcall(function() return HPI.SheetOpen and HPI.SheetOpen(key) end)
  if not (ok and r) then return false, "Your gear is not readable yet; try again in a moment." end
  SU.cardOpened = true
  local p = SU.PAGES[SU.page]
  if p and p.id == "card" then HPI.SetupNext() elseif type(HPI.SetupViewShow) == "function" then HPI.SetupViewShow(SU.page) end
  return true
end



function HPI.SetupTour(why)
  if not HPI.db then return false, "Not loaded yet." end
  local key = HPI.OwnKey and HPI.OwnKey()
  if not key then return false, "Your name is not readable yet; try again in a moment." end
  if inFight() then return false, "Not while fighting." end
  local ok, r = pcall(function() return HPI.SheetOpen and HPI.SheetOpen(key) end)
  if not (ok and r) then return false, "Your gear is not readable yet; try again in a moment." end
  SU.cardOpened = true
  local first = 1
  for i, p in ipairs(SU.PAGES) do if p.point then first = i; break end end
  return HPI.SetupOpen(why or "tour", first) == true
end


function HPI.SetupExtra()
  local p = SU.PAGES[SU.page]
  if not p then return end
  if p.id == "records" and HPI.PlayRecordSound then pcall(HPI.PlayRecordSound) end
  if p.id == "role" then return HPI.SetupOpenRoles() end
end

SU.ROLE_BOARD = { tank = "tank", healer = "heal", damage = "dps" }
function HPI.SetupOpenRoles()
  if not HPI.RoleBoardOpen then return false, "The Roles tab is not loaded." end
  local main = HPI.SetupShownRoles().main
  local pick = main and SU.ROLE_BOARD[main] or nil
  local ok = pcall(HPI.RoleBoardOpen, pick)
  if not ok then return false, "The Roles tab did not open." end
  if type(HPI.SetupViewShow) == "function" then HPI.SetupViewShow(SU.page) end
  return true
end



local function ownKeyOr()
  local key = HPI.OwnKey and HPI.OwnKey()
  if not key then return nil, "Your name is not readable yet; try again in a moment." end
  return key
end
SU.ACTIONS = {
  why = { label = "See what makes up your score", line = "Your card's Why tab: each part of your score, slot by slot.",
    point = "why", run = function()
      local key, why = ownKeyOr()
      if not key then return false, why end
      local ok, r = pcall(HPI.SheetOpen, key, nil, true, "why")
      if ok and r then return true end
      return false, "Your gear is not readable yet; try again in a moment."
    end },
  how = { label = "How " .. B .. " works", line = "The Info tab: how the score is worked out, in a few lines.",
    point = "infoHow", run = function()
      if not HPI.InfoOpen then return false, "Info is not loaded." end
      local ok = pcall(HPI.InfoOpen, "score")
      return ok
    end },
  board = { label = "Open the board", line = "Everyone you have seen, ranked by " .. B .. ". Hover anything for what it does.",
    point = "window", run = function()
      if not HPI.WindowShow then return false, "The board is not loaded." end
      local ok, r = pcall(HPI.WindowShow)
      return ok and r ~= nil
    end },
  again = { label = "Run setup again later", line = "The Settings tab has a Run setup again button. This shows you where.",
    point = "setupBtn", run = function()
      if not HPI.WindowShow then return false, "The board is not loaded." end
      local ok, r = pcall(HPI.WindowShow, "settings")
      return ok and r ~= nil
    end },

  tour = { label = "Show me around again", line = "Opens your card and steps through it again, the gold pointer on each part.",
    point = nil, run = function() return HPI.SetupTour("tour") end },
}

function HPI.SetupOpenWeights()
  if not HPI.WeightsOpen then return false, "The Weights tab is not loaded." end
  local ok, r, why = pcall(HPI.WeightsOpen)
  if ok and r then SU.tour = "weights"; return true end
  return false, ok and why or "The Weights tab did not open."
end

function HPI.SetupOpenZones()
  if not HPI.ZonesOpen then return false, "The Zones tab is not loaded." end
  local ok, err = pcall(HPI.ZonesOpen)
  if ok then SU.tour = "zones"; return true end
  return false, "The Zones tab did not open."
end


function HPI.SetupExtras()
  local out = {}
  if HPI.WeightsUseMine and HPI.WeightsMineDB then
    out[#out + 1] = { head = "Weights", opts = { "weightsUse", "weightsShare" }, openLabel = "Open the Weights tab",
      openLine = "Every stat's weight, its evidence, and your own numbers.", open = HPI.SetupOpenWeights }
  end
  local Z = HPI.Zones
  if HPI.LayerAsk and HPI.LayerAsk.AnswersOn and Z and Z.OnlineMin then
    out[#out + 1] = { head = "Zones", opts = { "zonesAnswer" }, openLabel = "Open the Zones tab",
      openLine = "Where players you know were last seen, zone by zone, and layer asks.", open = HPI.SetupOpenZones,
      num = { label = "Seen within", line = "A player seen this many minutes ago counts as online in the Zones tab.",
        text = function() return "Seen within " .. Z.OnlineMin(HPI.db) .. " min" end,
        step = function(d) Z.SetOnlineMin(HPI.db, Z.OnlineMin(HPI.db) + d) end } }
  end
  return out
end

function HPI.SetupAction(id)
  local a = SU.ACTIONS[id]
  if not a then return false, "unknown" end
  if inFight() then return false, "Not while fighting." end
  local ok, why = a.run()
  if ok then SU.tour = a.point else SU.tour = nil end
  if type(HPI.SetupViewShow) == "function" and HPI.SetupShown() then HPI.SetupViewShow(SU.page) end
  return ok == true, why
end


local function shownFrame(f) return type(f) == "table" and f.IsShown and f:IsShown() and f or nil end
local function tabPage(name)
  for _, t in ipairs(HPI.WindowTabs and HPI.WindowTabs() or {}) do if t.name == name then return t.page end end
  return nil
end
function HPI.SetupHighlightTarget(point)
  if not point then return nil end
  local sheet = HPI.SheetShown and HPI.SheetShown() and HPI.SheetFrame and HPI.SheetFrame() or nil
  local winf = HPI.WindowShown and HPI.WindowShown() and HPI.WindowFrame and HPI.WindowFrame() or nil
  local function sh(k) return sheet and shownFrame(rawget(sheet, k)) end
  if point == "stats" then return sh("stats") end
  if point == "roles" then
    if winf then
      local kids = { pcall(winf.GetChildren, winf) }
      for i = 2, #kids do
        local c = kids[i]
        if type(c) == "table" and rawget(c, "mainTab") == "healers" and shownFrame(c) then return c end
      end
      local pg = shownFrame(tabPage("healers"))
      if pg then return pg end
    end
    return sh("stats")
  end
  if point == "score" then
    local st = sh("stats")
    for _, w in ipairs(st and type(rawget(st, "rows")) == "table" and st.rows or {}) do
      local hit = type(w) == "table" and rawget(w, "hit")
      local e = hit and rawget(hit, "entry")
      if type(e) == "table" and e.key == "points" and shownFrame(hit) then return hit end
    end
    return sh("rankMain") or sh("sub")
  end
  if point == "rank" then return sh("rankMain") end
  if point == "seenBy" then return sh("seenBy") end
  if point == "seen" then return sh("when") or sh("seenBy") end
  if point == "why" then
    local tabs = sheet and rawget(sheet, "innerTabs")
    return type(tabs) == "table" and shownFrame(tabs.why) or nil
  end
  if point == "board" then return winf and (shownFrame(rawget(winf, "lowChip")) or winf) or nil end
  if point == "window" then return winf end
  if point == "zones" or point == "weights" then
    local want = point
    for _, t in ipairs(HPI.WindowTabs and HPI.WindowTabs() or {}) do
      if t.name == want then return winf and t.page and shownFrame(t.page) or winf end
    end
    return winf
  end
  if point == "minimap" then return shownFrame(HPI.MinimapButton and HPI.MinimapButton()) end
  if point == "setupBtn" then
    local pg = winf and tabPage("settings")
    return pg and shownFrame(rawget(pg, "setupBtn")) or nil
  end
  if point == "infoHow" then
    local pg = winf and tabPage("info")
    if not (pg and type(rawget(pg, "topics")) == "table") then return winf end
    for i, t in ipairs(HPI.INFO_TOPICS or {}) do
      if t.id == "score" and pg.topics[i] then return pg.topics[i] end
    end
    return winf
  end
  return nil
end

function HPI.SetupHighlight()
  local p = SU.PAGES[SU.page]
  if not p then return nil end
  if (p.id == "done" or p.all) and SU.tour then return HPI.SetupHighlightTarget(SU.tour), SU.tour end
  if p.id == "done" then return SU.tour and HPI.SetupHighlightTarget(SU.tour) or nil, SU.tour end
  return HPI.SetupHighlightTarget(p.point), p.point
end





function HPI.SetupPreviewPlate()
  local me = HPI.SetupOwnSummary()
  local out = { name = me.name or "You", class = me.class, classHex = me.classHex, on = settings().plates == true }
  local g = HPI.Plain(HPI.Safe(GetGuildInfo, "player"), "string")
  out.guild = g and ("<" .. g .. ">") or nil
  local key = HPI.OwnKey and HPI.OwnKey()
  local row = key and HPI.db and HPI.db.players and HPI.db.players[key]
  local rs = row and HPI.PlateRatScore and HPI.PlateRatScore(row)
  if rs then out.score, out.hex = rs.text, rs.hex
  elseif me.pointsText then out.score, out.hex = me.pointsText, me.pointsHex end
  return out
end


function HPI.SetupPreviewTip()
  local me = HPI.SetupOwnSummary()
  local out = { on = settings().tooltip == true, lines = {} }
  out.head = { { text = me.name or "You", hex = me.classHex } }
  local g = HPI.Plain(HPI.Safe(GetGuildInfo, "player"), "string")
  if g then out.head[#out.head + 1] = { text = "<" .. g .. ">", hex = "40ff40" } end
  local cn = HPI.Rules and HPI.Rules.CLASS_NAMES and HPI.Rules.CLASS_NAMES[me.class or ""] or ""
  out.head[#out.head + 1] = { text = "Level " .. tostring(me.level or "??") .. " " .. cn, hex = "ffffff" }
  if HPI.OwnLines then
    local ok, lines = pcall(HPI.OwnLines, false)
    if ok and type(lines) == "table" then
      for _, l in ipairs(lines) do
        if type(l) == "table" and l.text then out.lines[#out.lines + 1] = l
        elseif type(l) == "string" then out.lines[#out.lines + 1] = { text = l } end
      end
    end
  end
  return out
end

function HPI.SetupPreviewRecord()
  local _, _, card = ownSpec()
  local line
  if card and num(card.points) and HPI.RecordLine then
    local ok, s = pcall(HPI.RecordLine, { { kind = "points", new = card.points } }, card, { self = true })
    if ok then line = s end
  end
  line = line or ("New Prot Warrior record by you: " .. B .. " 1,000")
  return { line = "|cff40c0ff" .. B .. "|r " .. line, sound = settings().recordSound == true }
end

function HPI.SetupPreviewBoard(n)
  n = n or 5
  local d = HPI.BoardDB and HPI.BoardDB() or (HPI.db and HPI.db.board) or {}
  local low = d.lowLevels == true
  local out = { low = low, rows = {} }
  if not (HPI.BoardRows and HPI.db) then return out end
  local own
  local key = HPI.OwnKey and HPI.OwnKey()
  if key then own = { key = key, card = HPI.OwnCard and HPI.OwnCard() or nil } end
  local ok, rows, meta = pcall(HPI.BoardRows, HPI.db, { tab = "points", minLevel = low and 0 or nil, own = own })
  if not ok or type(rows) ~= "table" then return out end
  out.hidden = type(meta) == "table" and meta.lowHidden or 0
  for i = 1, math.min(n, #rows) do
    local r = rows[i]
    out.rows[i] = { name = r.name or r.key, class = r.class, level = r.level, points = r.points,
      low = num(r.level) and r.level < (HPI.BOARD_MIN_LEVEL or 10) or false }
  end
  return out
end

function HPI.SetupPreviewOrder(n)
  n = n or 4
  local roles = HPI.SetupShownRoles()
  local class, spec = ownSpec()
  local out = { role = roles.main, labels = {} }
  out.head = roles.main and SU.ROLE_HEAD[roles.main] or "General"
  local card = HPI.OwnCard and HPI.OwnCard() or nil
  local list
  if SU.StatListOrig and type(card) == "table" then
    local ok, l = pcall(SU.StatListOrig, card, nil, nil, class, spec)
    if ok and type(l) == "table" then list = HPI.SetupOrderStats(l, class, spec, roles.main or false) end
  end
  if type(list) == "table" then
    local on = not roles.main
    for k, e in ipairs(list) do
      if e.head then
        if on and k > 1 then break end
        on = roles.main and e.head == out.head or (not roles.main and k == 1)
      elseif on and e.label and e.label ~= "" then
        out.labels[#out.labels + 1] = e.label
        if #out.labels >= n then break end
      end
    end
  end
  if not out.labels[1] and roles.main then
    local names = {}
    for _, r in ipairs(HPI.STAT_ROWS or {}) do names[r[1]] = r[2] end
    for _, tok in ipairs(SU.FIRST[roles.main] or {}) do
      if names[tok] then out.labels[#out.labels + 1] = names[tok] end
      if #out.labels >= n then break end
    end
  end
  return out
end


local buildOrig = HPI.SettingsBuild
SU.SettingsBuildOrig = buildOrig
if type(buildOrig) == "function" then
  HPI.SettingsBuild = function(page, ...)
    local r = buildOrig(page, ...)
    pcall(function()
      if rawget(page, "setupBtn") then return end
      local b = HPI.UIChip(page, "Run setup again", 128, 22, nil)
      b:SetPoint("TOPRIGHT", page, "TOPRIGHT", -28, -36)
      page.setupBtn = b
      local go = function() HPI.SetupOpen("settings", 1) end
      if HPI.Hoverable then
        HPI.Hoverable(b, "Run setup again", { "The first-run setup, page by page: role, where your score shows, " ..
          "sounds, sharing, the board, layers, the minimap button and every setting." }, go, { hint = "Click to open it" })
      else b:SetScript("OnClick", go) end
    end)
    return r
  end
end


function HPI.SetupOptionsPanel()
  if SU.panel then return SU.panel end
  if not (UIParent and CreateFrame) then return nil end
  local f = CreateFrame("Frame", nil, UIParent)
  f.name = B

  local function fill()
    if rawget(f, "allBtn") then return end
    local logo = f:CreateTexture(nil, "ARTWORK")
    logo:SetSize(48, 48)
    logo:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -16)
    pcall(logo.SetTexture, logo, HPI.LogoPath and HPI.LogoPath() or nil)
    f.logo = logo
    local t = HPI.UIText(f, "GameFontNormalLarge", "LEFT")
    t:SetPoint("LEFT", logo, "RIGHT", 10, 6)
    t:SetText("|cffffd100" .. B .. "|r")
    local l = HPI.UIText(f, "GameFontHighlight", "LEFT")
    l:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -12)
    l:SetText("Every " .. B .. " setting is in its own window.")
    local function close()
      if _G.SettingsPanel and _G.HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
      if _G.InterfaceOptionsFrame and _G.HideUIPanel then pcall(HideUIPanel, InterfaceOptionsFrame) end
    end
    f.allBtn = HPI.UIChip(f, "Open all settings", 150, 24, function() close(); if HPI.WindowShow then HPI.WindowShow("settings") end end)
    f.allBtn:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -12)
    f.setupBtn = HPI.UIChip(f, "Run setup again", 150, 24, function() close(); HPI.SetupOpen("options", 1) end)
    f.setupBtn:SetPoint("LEFT", f.allBtn, "RIGHT", 8, 0)
  end
  SU.PanelFill = fill
  f:SetScript("OnShow", function() pcall(fill) end)
  pcall(f.Hide, f)
  local S = _G.Settings
  local ok = false
  if type(S) == "table" and type(S.RegisterCanvasLayoutCategory) == "function" and type(S.RegisterAddOnCategory) == "function" then
    ok = pcall(function()
      local cat = S.RegisterCanvasLayoutCategory(f, B)
      S.RegisterAddOnCategory(cat)
      SU.category = cat
    end)
    if ok then SU.panelVia = "Settings" end
  end
  if not ok and type(_G.InterfaceOptions_AddCategory) == "function" then
    ok = pcall(InterfaceOptions_AddCategory, f)
    if ok then SU.panelVia = "InterfaceOptions" end
  end
  SU.panel = f
  return f
end


local function wrapLayers()
  if SU.layerWrapped then return end
  SU.layerWrapped = true
  SU.layerOrig = {}
  for _, name in ipairs({ "LayerFor", "LayerNow", "LayerEvent" }) do
    local f = HPI[name]
    if type(f) == "function" then
      SU.layerOrig[name] = f
      HPI[name] = function(...)
        if settings().layerTrack == false then return nil end
        return f(...)
      end
    end
  end
end


local ev = type(CreateFrame) == "function" and CreateFrame("Frame") or nil
SU.eventFrame = ev
if ev then
  for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do pcall(ev.RegisterEvent, ev, e) end
  HPI.PerfFrame(ev, "Setup")
  ev:SetScript("OnEvent", function(_, e)
    local ok, err = pcall(function()
      if e == "PLAYER_LOGIN" then
        wrapLayers()
        pcall(HPI.SetupOptionsPanel)
        if not HPI.db then return end
        local st = HPI.SetupState()
        SU.existing = st.done ~= true and type(HPI.db.players) == "table" and next(HPI.db.players) ~= nil
        if not st.done then HPI.After(SU.DELAY, function() if HPI.SetupDue() then HPI.SetupOpen("first") end end) end
      elseif e == "PLAYER_REGEN_DISABLED" then
        if HPI.SetupShown() then
          SU.waitPage = SU.page
          SU.fightHide = true
          if type(HPI.SetupViewHide) == "function" then pcall(HPI.SetupViewHide) end
          SU.fightHide = false
        end
      elseif e == "PLAYER_REGEN_ENABLED" then
        if SU.waitPage then
          local i = SU.waitPage
          HPI.After(SU.RESUME, function()
            if SU.waitPage == i and not HPI.SetupShown() then HPI.SetupOpen("resume", i) end
          end)
        end
      end
    end)
    if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "setup", err) end
    if not ok and not SU.errorShown then SU.errorShown = true; HPI.Print("setup error (shown once): " .. tostring(err)) end
  end)
end


if HPI.SlashAdd then
  HPI.SlashAdd("setup", function() HPI.SetupOpen("slash", 1) end,
    "/pi setup - the first-run setup again: role, plates, tooltips, sounds, sharing, layers")

  HPI.SlashAdd("tour", function()
    local ok, why = HPI.SetupTour("slash")
    if not ok and why then HPI.Print(why) end
  end, "/pi tour - your card, with the setup's gold pointer on each part again")
end
