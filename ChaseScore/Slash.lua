

local ADDON, HPI = ...

local function say(msg) if HPI.Print then HPI.Print(msg) end end
local function refresh()
  if HPI.RefreshCard then HPI.RefreshCard() end
  if HPI.UpdateBadge then HPI.UpdateBadge() end
  if HPI.PlatesRefresh then HPI.PlatesRefresh() end
end


function HPI.SetRating(key, rating)
  local p = key and HPI.db and HPI.db.players[key]
  if not p then return false end
  if rating ~= "good" and rating ~= "bad" then rating = nil end
  p.rating = rating
  if HPI.StarsDirty then HPI.StarsDirty(key) end
  refresh()
  return true
end

function HPI.SetNote(key, text)
  local p = key and HPI.db and HPI.db.players[key]
  if not p then return false end
  text = type(text) == "string" and text:gsub("^%s+", ""):gsub("%s+$", "") or ""
  p.note = text:sub(1, 200)
  refresh()
  return true
end


function HPI.SetSetting(key, value)
  local spec = HPI.SETTING_SPEC and HPI.SETTING_SPEC[key]
  if not spec then return false, "unknown setting: " .. tostring(key) end
  if spec.kind == "choice" then
    local v = type(value) == "string" and value:lower() or nil
    local okv = false
    for _, w in ipairs(spec.values) do if w == v then okv = true end end
    if not okv then
      local words = table.concat(spec.values, ", ", 1, #spec.values - 1) .. " or " .. spec.values[#spec.values]
      return false, key .. " takes " .. words
    end
    value = v
  elseif spec.kind == "bool" then
    if type(value) == "string" then
      local v = value:lower()
      if v == "on" or v == "true" or v == "1" or v == "yes" then value = true
      elseif v == "off" or v == "false" or v == "0" or v == "no" then value = false
      else return false, key .. " takes on or off" end
    end
    if type(value) ~= "boolean" then return false, key .. " takes on or off" end
  else
    value = tonumber(value)
    if not value then return false, key .. " takes a number" end
    if value < spec.min or value > spec.max then
      return false, string.format("%s must be %s to %s", key, tostring(spec.min), tostring(spec.max))
    end
  end
  HPI.db.settings[key] = value
  if key == "minGap" and HPI.ResetQueue then HPI.ResetQueue() end
  if (key == "badgeX" or key == "badgeY") and HPI.AnchorBadge then HPI.AnchorBadge() end
  if (key:sub(1, 2) == "cd" or key == "badgeX" or key == "badgeY") and HPI.CdApply then HPI.CdApply() end
  refresh()
  return true
end

function HPI.SetFlag(name, value)
  local known = false
  for _, f in ipairs(HPI.FLAG_NAMES or {}) do if f == name then known = true end end
  if not known then return false, "unknown flag: " .. tostring(name) end
  if value ~= "auto" and value ~= "on" and value ~= "off" then return false, "flag takes auto, on or off" end
  HPI.db.flags[name] = value
  if value ~= "auto" and HPI.sessionOff then HPI.sessionOff[name] = nil end
  refresh()
  return true
end


function HPI.CurrentKey()
  local id = HPI.Identity and HPI.Identity("target")
  if id then
    local _, key = HPI.Touch(id)
    if key then return key end
  end
  return HPI.cardKey
end


local recIlvlText
local HELP = {
  "/pi - the window, with your target's card (or the last player shown)",
  "/pi <name> | /pi card <name> - the card for a stored player",
  "/pi card | /pi me - your own card",
  "/pi inspect - inspect your target now",
  "/pi note <text> | /pi note - set or clear the note",
  "/pi rate good|bad|clear - your own rating",
  "/pi seen [n] - last n sightings",
  "/pi scan on|off - slow background inspect of nameplates",
  "/pi set <key> <value> - change a setting",
  "/pi flags | /pi flag <name> auto|on|off",
  "/pi probe - live-probe answers so far",
  "/pi cd [status] | on|off | friendly on|off | size N | test | clear - enemy cooldown icons",
  "/pi plates on|off - the score under player names on nameplates (/pi set platesY N moves it)",
  "/pi plates records|off - the crown and label (\"#1 Prot\") over the top players of their class and spec",
  "/pi plates top N - the top percent that gets the crown (1 to 10, default 1)",
  "/pi plates rank on|off - the PvP rank badge beside player names",
  "/pi tooltip full|short - the hover: short (default, hold Shift for the breakdown) or the old full block",
  "/pi score - what goes into your target's points (build vs Forever BiS + Warcraft Logs skill)",
  "/pi weights [spec] - the Weights tab: every stat weight, its evidence, and your own (/pi weights build: the build table)",
  "/pi me - your own item level, enchants and score, and your card",
  "/pi records [class] - the best seen per spec, or a class's stat records",
  "/pi records test | sound on|off - hear the record sound, or turn it off",
  "/pi board [players|guilds|records|vet|settings] - the window on that tab: players, guilds, record holders, vet",
  "/pi sheet <name> | /pi me sheet - a player's gear, like the character pane",
  "/pi snaps <name> - a player's weekly snapshots",
  "/pi sync | on|off | share on|off | friends [on|off] | asks on|off | answers on|off - share what you inspect with guild, group and Battle.net friends who use this addon",
  "/pi vet [name] - the Vet tab: your history with a player and what others with the addon say",
  "/pi vet on|off | offer on|off - asking others and answering them; the Vet line on lfg chat and whispers",
  "/pi stars - rate your last group",
  "/pi queue - inspect queue state",
  "/pi forget <name> | /pi wipe confirm",
}


local function snapLine(s)
  local bits = {}
  if type(s.ilvl) == "number" then bits[#bits + 1] = "item level " .. recIlvlText(s.ilvl) end
  if type(s.points) == "number" then bits[#bits + 1] = HPI.BRAND .. " " .. HPI.Thousands(HPI.CapScore(HPI.ScoreRaw(s))) end
  if type(s.x) == "number" and type(s.y) == "number" and s.y > 0 then bits[#bits + 1] = "Enchanted " .. s.x .. " of " .. s.y end
  if #bits == 0 then bits[1] = "no numbers" end
  return table.concat(bits, ", ")
end
local function signed(v, fmt)
  local s = fmt and string.format(fmt, v):gsub("%.0$", "") or HPI.Thousands(v)
  return (v > 0 and "+" or "") .. s
end
local function cmdSnaps(key)
  local p = HPI.db.players[key]
  local name = p and HPI.FullName(p) or key
  local L = HPI.SnapList(HPI.db, key)
  if not L.cur then say(name .. ": no snapshots yet (the first look at a player makes one)"); return end
  say(name .. ": " .. #L.marks .. (#L.marks == 1 and " weekly snapshot" or " weekly snapshots"))
  for _, m in ipairs(L.marks) do
    if m ~= L.cur and m.t ~= L.cur.t then say("  " .. HPI.DayText(m.t) .. ": " .. snapLine(m)) end
  end
  say("  Now: " .. snapLine(L.cur) .. " (" .. HPI.DayText(L.cur.t) .. ")")
  local w = HPI.SnapProgress(HPI.db, key, "week")
  if w then
    local bits = {}
    if w.dPoints then bits[#bits + 1] = signed(w.dPoints) .. " " .. HPI.BRAND end
    if w.dIlvl then bits[#bits + 1] = signed(w.dIlvl, "%.1f") .. " item level" end
    if w.changed and #w.changed > 0 then bits[#bits + 1] = #w.changed .. (#w.changed == 1 and " item changed" or " items changed") end
    say("  This week: " .. (#bits > 0 and table.concat(bits, ", ") or "no change"))
  else
    say("  A week after the first snapshot, the change shows here.")
  end
end


local REC_WORD = { STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit",
  ATTACK_POWER = "Attack power", SPELL_POWER = "Spell power", HEALING = "Healing", CRIT = "Crit", HIT = "Hit",
  DEFENSE = "Defense", ARMOR = "Armor", AP_TOTAL = "Total attack power" }
local REC_PCT = { CRIT = true, HIT = true }
local function recIlvl(x) return (string.format("%.1f", math.floor(x * 10 + 0.5) / 10):gsub("%.0$", "")) end
recIlvlText = recIlvl
local function classOrder()
  local out = {}
  for c in pairs(HPI.Rubric and HPI.Rubric.classes or {}) do out[#out + 1] = c end
  table.sort(out)
  return out
end

local function cmdRecords(rest)
  local r = HPI.db.records
  local arg1, arg2 = rest:match("^(%S*)%s*(.-)$")
  arg1 = (arg1 or ""):lower()
  if arg1 == "sound" then
    local ok, err = HPI.SetSetting("recordSound", arg2)
    if ok then say("Record sound " .. (HPI.db.settings.recordSound and "on" or "off"))
    else say("use /pi records sound on|off") end
    return
  end
  if arg1 == "test" then
    if HPI.db.settings.recordSound == false then say("Record sound is off: /pi records sound on"); return end
    say("Test: New Prot Warrior record: " .. HPI.BRAND .. " 1,000, was 1,000")
    if HPI.PlayRecordSound then HPI.PlayRecordSound() end
    return
  end
  if type(r) ~= "table" then say("No records yet"); return end
  local now = HPI.Now()
  if arg1 ~= "" then
    local class
    for tok, name in pairs(HPI.Rules.CLASS_NAMES) do if tok:lower() == arg1 or name:lower() == arg1 then class = tok end end
    if not class then say("use /pi records, or /pi records <class> such as warrior"); return end
    local c = r.class[class]
    local cn = HPI.Rules.CLASS_NAMES[class]
    local n = 0
    for _, tok in ipairs(HPI.RECORD_STATS or {}) do
      local e = c and c[tok]
      if type(e) == "table" and type(e.v) == "number" then
        n = n + 1
        say(cn .. " " .. REC_WORD[tok] .. ": " .. (REC_PCT[tok] and HPI.PctText(e.v) or HPI.Thousands(e.v)) ..
          (e.name and (", " .. e.name) or ""))
      end
    end
    if n == 0 then say("No " .. cn .. " records yet") end
    return
  end
  local n = 0
  for _, class in ipairs(classOrder()) do
    for _, spec in ipairs(HPI.Rubric.classes[class].tree_order or {}) do
      local e = r.spec[class .. ":" .. spec]
      if type(e) == "table" and (e.points or e.ilvl) then
        local bits = {}
        if type(e.points) == "table" then
          bits[#bits + 1] = HPI.BRAND .. " " .. HPI.Thousands(HPI.CapScore(e.points.v)) .. (e.points.name and (", " .. e.points.name) or "") ..
            (type(e.points.t) == "number" and (", " .. HPI.AgoWords(now - e.points.t)) or "")
        end
        if type(e.ilvl) == "table" then
          bits[#bits + 1] = "item level " .. recIlvl(e.ilvl.v) .. (e.ilvl.name and (", " .. e.ilvl.name) or "")
        end
        n = n + 1
        say(HPI.SpecLabel(class, spec) .. ": " .. table.concat(bits, "; "))
      end
    end
  end
  if n == 0 then say("No records yet: they start as you inspect players") end
  say("(open the Records tab: /pi board records)")
end

local function cmdSeen(n)
  n = tonumber(n) or 10
  local rows = {}
  for key, p in pairs(HPI.db.players) do
    for _, s in ipairs(p.seen or {}) do rows[#rows + 1] = { p = p, s = s } end
  end
  table.sort(rows, function(a, b) return (a.s.t or 0) > (b.s.t or 0) end)
  local now = HPI.Now()
  for i = 1, math.min(n, #rows) do
    local r = rows[i]
    say(string.format("%s ago  %s (%s %s)  %s  %s", HPI.AgeText(now - (r.s.t or now)), tostring(HPI.FullName(r.p) or r.p.name),
      HPI.ClassText(r.p.class), HPI.LevelText(r.s.level or r.p.level), tostring(r.s.zone or "?"), tostring(r.s.how)))
  end
  if #rows == 0 then say("no sightings yet") end
end

local function cmdProbe()
  for _, k in ipairs(HPI.PROBE_NAMES) do
    local v = HPI.db.probes[k]
    say(k .. ": " .. (v == nil and "not yet seen" or tostring(v)))
  end
  if HPI.FlagSetting("achievements") == "on" then
    local missing = HPI.FlagMissing("achievements")
    say("achievement comparison API: " .. (missing and ("missing " .. missing) or "names exist (nothing sent)"))
  end
  if HPI.OwnStatSets then
    for _, line in ipairs(HPI.OwnStatSets()) do say(line) end
  end
end


local function hasGear(key)
  local p = HPI.db and HPI.db.players[key]
  local items = type(p) == "table" and type(p.inspect) == "table" and p.inspect.items
  if type(items) == "table" and next(items) ~= nil then return true end
  local list = HPI.SnapList and HPI.SnapList(HPI.db, key)
  return type(list) == "table" and (type(list.cur) == "table" or (type(list.marks) == "table" and list.marks[1] ~= nil))
end


local function openOwn(quiet)
  local key = HPI.OwnKey and HPI.OwnKey()
  if not HPI.SheetOpen then if not quiet then say("The gear sheet is not loaded") end
  elseif not key then if not quiet then say("Your name is not readable yet; try again in a moment") end
  elseif not HPI.SheetOpen(key) then
    if not quiet then
      say(HPI.CanCompute and not HPI.CanCompute() and "Not while fighting." or
        "Your gear is not readable yet; try again in a moment.")
    end
  end
end
local BOARD_TABS = { players = true, guilds = true, records = true, vet = true, settings = true }



local BUILTIN = { help = true, inspect = true, note = true, rate = true, seen = true, scan = true, set = true,
  flags = true, flag = true, probe = true, cd = true, plates = true, tooltip = true, score = true, records = true,
  me = true, card = true, board = true, sheet = true, snaps = true, vet = true, stars = true, sync = true, hub = true,
  weights = true, queue = true, forget = true, wipe = true }
local ADDED, ADDED_ORDER = {}, {}
function HPI.SlashAdd(word, fn, helpLine)
  if type(word) ~= "string" or type(fn) ~= "function" then return false end
  word = word:lower()
  if not word:match("^[%w_%-]+$") or #word > 24 or BUILTIN[word] then return false end
  if not ADDED[word] then ADDED_ORDER[#ADDED_ORDER + 1] = word end
  ADDED[word] = { fn = fn, help = type(helpLine) == "string" and helpLine ~= "" and helpLine or nil }
  return true
end
function HPI.SlashAdded(word) return type(word) == "string" and ADDED[word:lower()] ~= nil end

function HPI.Slash(msg)
  if not HPI.db then return end
  msg = type(msg) == "string" and msg or ""
  local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  rest = rest or ""
  if cmd == "" then

    local key = HPI.CurrentKey()
    if HPI.WindowShow then HPI.OpenCard(key)
    elseif key then HPI.OpenCard(key) else say("no player target and no player shown yet") end
  elseif cmd == "help" and HPI.HelpShort and rest:lower() ~= "all" then HPI.HelpShort()
  elseif cmd == "help" then

    local function cs(l) return (l:gsub("/pi%f[^%w]", HPI.BRAND_SLASH)) end
    say(HPI.BRAND .. " commands: " .. HPI.BRAND_SLASH .. " (or /pi, /rs)")
    for _, l in ipairs(HELP) do say(cs(l)) end
    for _, w in ipairs(ADDED_ORDER) do if ADDED[w].help then say(cs(ADDED[w].help)) end end
  elseif cmd == "inspect" then
    local ok, why = HPI.Enqueue("target", 0)
    say(ok and "inspect queued" or ("not queued: " .. tostring(why)))
  elseif cmd == "note" then
    local key = HPI.CurrentKey()
    if not key then say("no player to note"); return end
    HPI.SetNote(key, rest)
    say(rest == "" and "note cleared" or "note saved")
  elseif cmd == "rate" then
    local key = HPI.CurrentKey()
    local r = rest:lower()
    if not key then say("no player to rate"); return end
    if r ~= "good" and r ~= "bad" and r ~= "clear" then say("use /pi rate good|bad|clear"); return end
    HPI.SetRating(key, r ~= "clear" and r or nil)
    say(r == "clear" and "rating cleared" or ("rated " .. r))
  elseif cmd == "seen" then
    cmdSeen(rest)
  elseif cmd == "scan" then
    local ok, why = HPI.SetSetting("backgroundScan", rest)
    say(ok and ("background scan " .. (HPI.db.settings.backgroundScan and "on" or "off")) or why)
  elseif cmd == "set" then
    local key, value = rest:match("^(%S+)%s+(%S+)$")
    if not key then say("use /pi set <key> <value>"); return end
    local ok, why = HPI.SetSetting(key, value)
    say(ok and (key .. " = " .. tostring(HPI.db.settings[key])) or ("refused: " .. why))
  elseif cmd == "flags" then
    for _, f in ipairs(HPI.FLAG_NAMES) do
      local why = HPI.FlagWhy(f)
      say(string.format("%s: %s, %s%s", f, HPI.FlagSetting(f), HPI.FlagLive(f) and "live" or "off",
        why and (" (" .. why .. ")") or ""))
    end
  elseif cmd == "flag" then
    local name, value = rest:match("^(%S+)%s+(%S+)$")
    local ok, why = HPI.SetFlag(name, value and value:lower())
    say(ok and (name .. " = " .. value) or ("refused: " .. tostring(why)))
  elseif cmd == "probe" then
    cmdProbe()
  elseif cmd == "cd" then
    if HPI.CdSlash then HPI.CdSlash(rest) else say("cooldowns are not loaded on this client") end
  elseif cmd == "plates" then
    local st = HPI.db.settings
    local word, arg = rest:lower():match("^(%S*)%s*(.-)$")


    local function recWords()
      local s = HPI.db.settings
      if s.plateStats == "off" then return "off" end
      return "top " .. tostring(s.platePct or 1) .. "% of each class and spec"
    end
    if rest == "" then
      say(string.format("plates: %s, platesY %s (%s under player names)", st.plates and "on" or "off",
        tostring(st.platesY), HPI.BRAND))
      say("Record holders on plates: " .. recWords() .. ". PvP rank " .. (st.plateRank ~= false and "on" or "off") .. ".")
      return
    end
    if word == "records" or word == "all" or word == "stats" then
      local v = word == "stats" and arg or word
      if v == "all" then v = "records" end
      local ok, why = HPI.SetSetting("plateStats", v)
      say(ok and ("Record holders on plates: " .. recWords() .. (word == "all" and
        (". Everyone shows " .. HPI.BRAND .. "; the crown is for the top players.") or ""))
        or ("refused: " .. tostring(why)))
      return
    end
    if word == "top" then
      local ok, why = HPI.SetSetting("platePct", (arg:gsub("%%", "")))
      say(ok and ("Record holders on plates: " .. recWords()) or ("refused: " .. tostring(why)))
      return
    end
    if word == "rank" then
      local ok, why = HPI.SetSetting("plateRank", arg)
      say(ok and ("PvP rank on plates " .. (HPI.db.settings.plateRank and "on" or "off")) or ("refused: " .. tostring(why)))
      return
    end
    local ok, why = HPI.SetSetting("plates", rest)
    say(ok and ("score on nameplates " .. (HPI.db.settings.plates and "on" or "off")) or ("refused: " .. tostring(why)))
  elseif cmd == "tooltip" then

    local v = rest:lower()
    if v == "" then
      say("tooltip: " .. HPI.db.settings.tooltipMode .. " (/pi tooltip full|short)")
    elseif v == "full" or v == "short" then
      HPI.db.settings.tooltipMode = v
      say("tooltip: " .. v .. (v == "short" and " (hold Shift for the full breakdown)" or ""))
    else
      say("use /pi tooltip full|short")
    end
  elseif cmd == "score" then
    local id = HPI.Identity and HPI.Identity("target")
    if not id then say("/pi score: target a player first"); return end
    local p = HPI.db.players[id.key]
    if not p and HPI.KeyForGUID then
      local k = HPI.KeyForGUID(id.guid)
      p = k and HPI.db.players[k]
    end

    local lines, why = nil, nil
    if p and HPI.PointsLinesFor then lines, why = HPI.PointsLinesFor(p, id.level or p.level) end
    if lines then for _, line in ipairs(lines) do say(line) end; return end
    if not p or not p.inspect then say("? no score: " .. tostring(why or "not inspected yet")); return end
    for _, line in ipairs(HPI.ScoreExplain(p, HPI.Now(), id.level or (p and p.level))) do say(line) end
  elseif cmd == "records" then
    cmdRecords(rest)
  elseif cmd == "me" and rest:lower() == "sheet" then

    openOwn(false)
  elseif cmd == "card" then

    if rest == "" then openOwn(false); return end
    local key, why = HPI.FindPlayer(rest)
    if key then HPI.OpenCard(key) else say("/pi card: " .. tostring(why)) end
  elseif cmd == "board" then

    local tab = rest:lower()
    if not HPI.BoardToggle then say("The leaderboard is not loaded")
    elseif tab == "" then HPI.BoardToggle()
    elseif BOARD_TABS[tab] then HPI.BoardToggle(tab)
    else say("use /pi board, or /pi board players|guilds|records|vet|settings") end
  elseif cmd == "sheet" then
    local key, why
    if rest == "" then key = HPI.CurrentKey() ; why = "target a player or add a name"
    else key, why = HPI.FindPlayer(rest) end
    if not key then say("/pi sheet: " .. tostring(why)); return end

    local p = HPI.db.players[key]
    local name = type(p) == "table" and HPI.FullName(p) or key
    if not HPI.SheetOpen then say("The gear sheet is not loaded")
    elseif not hasGear(key) then say("No gear stored for " .. name .. " yet.")
    elseif not HPI.SheetOpen(key) then
      say(HPI.CanCompute and not HPI.CanCompute() and "Not while fighting." or ("No gear stored for " .. name .. " yet."))
    end
  elseif cmd == "snaps" then
    local key, why
    if rest == "" then key = HPI.CurrentKey(); why = "target a player or add a name"
    elseif rest:lower() == "me" then key = HPI.OwnKey and HPI.OwnKey(); why = "your name is not readable yet"
    else key, why = HPI.FindPlayer(rest) end
    if not key then say("/pi snaps: " .. tostring(why)); return end
    cmdSnaps(key)
  elseif cmd == "vet" then
    if HPI.VetSlash then HPI.VetSlash(rest) else say("The Vet tab is not loaded") end
  elseif cmd == "stars" then
    if HPI.RateShow then HPI.RateShow(true) else say("The stars are not loaded") end
  elseif cmd == "hub" then
    if HPI.HubSlash then HPI.HubSlash(rest) end
  elseif cmd == "sync" then
    if HPI.SyncSlash then HPI.SyncSlash(rest) else say("Sharing is not loaded") end
  elseif cmd == "me" then
    local lines = HPI.OwnLines and HPI.OwnLines(false) or {}
    for _, l in ipairs(lines) do
      say("|cff" .. (l.hex or "e8e8e8") .. tostring(l.text) .. "|r" .. (l.right and ("  |cff9a9a9a" .. l.right .. "|r") or ""))
    end
    openOwn(true)
  elseif cmd == "weights" then

    if rest:lower() == "build" or not HPI.WeightsOpen then
      for _, line in ipairs(HPI.WeightsLines()) do say(line) end
    else
      local ok, why = HPI.WeightsOpen(rest)
      if not ok and why then say(why) end
    end
  elseif cmd == "queue" then
    local st = HPI.QueueStatus()
    say(string.format("queue %d, in flight: %s, gap %.1f s, last drop: %s", st.length, st.inflight or "none", st.gap,
      st.lastDrop and (HPI.AgeText(HPI.Now() - st.lastDrop.t) .. " ago at gap " .. st.lastDrop.gap) or "none"))
    if HPI.QueueLine then say(HPI.QueueLine()) end
  elseif cmd == "forget" then
    local key, why = HPI.FindPlayer(rest)
    if not key then say("not found: " .. tostring(why)); return end
    local p = HPI.db.players[key]
    local shown = p and HPI.FullName(p) or key
    if p and p.guid and HPI.byGUID then HPI.byGUID[p.guid] = nil end
    HPI.db.players[key] = nil
    if HPI.SnapDrop then HPI.SnapDrop(HPI.db, key) end
    if HPI.cardKey == key then HPI.cardKey = nil end
    say("forgot " .. shown)
    refresh()
  elseif cmd == "wipe" then
    if rest ~= "confirm" then say("type /pi wipe confirm to delete every stored player"); return end
    HPI.db.players = {}
    HPI.byGUID = {}
    HPI.cardKey = nil
    if HPI.SnapPrune then HPI.SnapPrune(HPI.db) end
    say("all players deleted")
    refresh()
  elseif ADDED[cmd] then
    local ok = pcall(ADDED[cmd].fn, rest)
    if not ok then say("That did not work this time; try again in a moment.") end
  else
    local key, why = HPI.FindPlayer(msg:match("^%s*(.-)%s*$"))
    if key then HPI.OpenCard(key) else say("unknown command or player (" .. tostring(why) .. "); /pi help") end
  end
end
