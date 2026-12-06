





local ADDON, HPI = ...

local W = 300
local ENCHANTABLE = { [2] = true, [5] = true, [8] = true, [9] = true, [10] = true, [15] = true, [16] = true, [17] = true }
local CAT_NAMES = { { "gear_fit", "gear fit" }, { "gear_level", "gear level" }, { "enchants", "enchants" }, { "spec", "spec" } }

local function hexText(hex, text) return "|cff" .. hex .. text .. "|r" end
local function fontString(parent, template, width)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  fs:SetJustifyH("LEFT")
  fs:SetJustifyV("TOP")
  if width then fs:SetWidth(width) end
  return fs
end
local function button(parent, text, w, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w or 60, 20)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end


function HPI.CardText(p, now)
  if not p then return "No player stored." end
  local out = {}
  local function add(s) out[#out + 1] = s end
  local v = p.verdict
  local head = HPI.ClassText(p.class) .. " " .. HPI.LevelText(p.level)
  if p.guild then head = head .. "  <" .. p.guild .. ">" end
  add(head)
  local badges = HPI.Badges(p, { now = now, sessionStart = HPI.sessionStart, allyLive = HPI.FlagLive("recentAllies") })
  if #badges > 0 then add(table.concat(badges, " ")) end
  if p.rating == "good" or p.rating == "bad" then add(hexText(HPI.LabelHex(p.rating), "You rated: " .. p.rating)) end
  local text, hex = HPI.FormatVerdictLine(p, now, p.level, HPI.IsQueued(p.guid), 3)
  add(hexText(hex, text))
  if v and v.cats then
    add(" ")
    for _, c in ipairs(CAT_NAMES) do
      local cat = v.cats[c[1]]
      if cat then
        if cat.scored == false then add(c[2] .. ": not scored")
        elseif cat.label then add(c[2] .. ": " .. hexText(HPI.LabelHex(cat.label), cat.label) .. " - " .. tostring(cat.reason))
        else add(c[2] .. ": " .. hexText(HPI.LabelHex("unknown"), "unknown") .. " - " .. tostring(cat.reason)) end
      end
    end
    for _, line in ipairs(v.info or {}) do add("info: " .. line) end
    for _, line in ipairs(v.flags or {}) do add(line) end
    local spec = HPI.SpecLine(v)
    if spec then add("spec: " .. spec) end
  end
  local insp = p.inspect
  if insp then
    add(" ")
    for _, slot in ipairs(HPI.Rules.READ_SLOTS) do
      local it = insp.items and insp.items[slot]
      local name = HPI.Rules.SLOT_NAMES[slot]
      if it then
        local s = name .. ": " .. (it.link or ("item " .. it.id)) .. "  " .. (it.ilvl and tostring(it.ilvl) or "?")
        if ENCHANTABLE[slot] and (it.ench or 0) == 0 then s = s .. "  no enchant" end
        add(s)
      elseif insp.empty and insp.empty[slot] then add(name .. ": empty")
      elseif insp.present and insp.present[slot] then add(name .. ": not loaded") end
    end
    add(string.format("inspected %s ago at level %s", HPI.AgeText(now - (insp.t or now)), HPI.LevelText(insp.level)))
  end
  if p.seen and #p.seen > 0 then
    add(" ")
    add("last seen:")
    for i = 1, math.min(5, #p.seen) do
      local s = p.seen[i]
      add(string.format("  %s ago  %s%s  (%s)", HPI.AgeText(now - (s.t or now)), tostring(s.zone or "?"),
        s.sub and (" / " .. s.sub) or "", tostring(s.how)))
    end
  end
  if type(p.note) == "string" and p.note ~= "" then add(" "); add("note: " .. p.note) end

  local rk = HPI.ReviewKeyOf and HPI.ReviewKeyOf(p)
  local R = rk and HPI.ReviewGet and HPI.ReviewGet(HPI.db, rk)
  if R then add(" "); add("|cffffd100Your review: " .. HPI.ReviewText(R) .. "|r") end
  return table.concat(out, "\n")
end












HPI.SETTINGS_GROUPS = {
  { id = "inspect", head = "Inspecting", col = 1, items = { { key = "autoInspectTarget" }, { key = "autoInspectMouseover" },
    { key = "autoInspectGroup" }, { key = "backgroundScan" }, { key = "scanInRestArea" }, { flag = "talents" },
    { flag = "honor" }, { key = "minGap" }, { key = "freshFor" }, { key = "seenGap" }, { key = "maxPlayers" } } },
  { id = "hover", head = "Hover box", col = 1, items = { { key = "tooltip" }, { key = "tooltipMode" }, { flag = "recentAllies" },
    { key = "pvpCeiling" } } },
  { id = "records", head = "Records and sounds", col = 1, items = { { key = "recordSound" }, { key = "recordPopup" },
    { key = "syncRecords" }, { key = "syncRecordsMine" } } },

  { id = "sources", head = "Where it comes from", col = 1, items = { { key = "bestGear" }, { key = "srcOverlay" },
    { key = "srcSets" }, { key = "srcPopout" }, { key = "srcTipSets" }, { key = "region" } } },
  { id = "runs", head = "Runs", col = 1, items = { { key = "ratePopup" } } },
  { id = "plates", head = "Nameplates", col = 2, items = { { key = "plates" }, { key = "platesY" }, { key = "plateStats" },
    { key = "platePct" }, { key = "plateRank" } } },

  { id = "target", head = "Portrait and cooldowns", col = 2, items = { { key = "badge" }, { key = "badgeIlvl" },
    { key = "portraitRank" }, { key = "portraitTitles" }, { key = "portraitFormer" }, { key = "portraitPos" },
    { key = "portraitHideCombat" }, { key = "portraitSelf" }, { key = "badgeX" }, { key = "badgeY" }, { key = "cdOn" },
    { key = "cdFriendly" }, { key = "cdSize" } } },
  { id = "sync", head = "Sharing and sync", col = 2, items = { { key = "sync" }, { key = "syncShare" }, { key = "syncFriends" } } },
  { id = "vet", head = "Vet", col = 2, items = { { key = "vetAsk" }, { key = "vetAnswer" } } },
  { id = "finder", head = "Group finder", col = 2, items = { { key = "vetOffer" } } },
}


local HELP = {
  autoInspectTarget = { "Inspect players I target", "When you target a player, their gear is read and kept.",
    "Their score, item level and enchants fill in a moment after you target them.",
    "Targets are not read." },
  autoInspectMouseover = { "Inspect players I mouse over", "When your mouse rests on a player, their gear is read.",
    "The hover box fills in for players you only point at.", "Only players you target or group with are read." },
  autoInspectGroup = { "Inspect my party and raid", "Party and raid members are read when they join, and now and then after.",
    "Your group's scores stay up to date.", "Group members are read only when you target them." },
  backgroundScan = { "Inspect players around me", "Slowly reads players whose nameplates are on screen, one at a time.",
    "The Players table fills up as you play.", "Only players you target, hover or group with are read." },
  scanInRestArea = { "Keep inspecting in cities and inns", "Lets the reading around you go on while you rest in a city or inn.",
    "Cities fill the table fastest.", "Reading around you pauses while you rest." },
  minGap = { "Time between inspects", "The shortest wait between two gear reads.", nil, nil,
    "Higher is gentler on the game. Lower fills the table faster." },
  freshFor = { "Inspect the same player again after", "A player read less than this long ago is not read again.", nil, nil,
    "Shorter keeps gear newer. Longer reads more new players." },
  seenGap = { "Count a sighting again after", "Seeing the same player again within this time is not kept as a new sighting.",
    nil, nil, "This is the 'last seen' list on a player's card." },
  maxPlayers = { "Players kept", "The most players kept. The ones seen longest ago go first.", nil, nil,
    "Players you rated or wrote a note on are always kept." },
  tooltip = { "Add " .. HPI.BRAND .. " to the hover box", "Adds lines under the game's box when you hover a player.",
    "Item level, " .. HPI.BRAND .. " and \"Enchanted X of Y, N best\". Hold Shift for more.",
    "The game's hover box shows alone." },
  tooltipMode = { "Hover box size", "How much the hover box shows.", nil, nil,
    "Short: three plain lines, hold Shift for everything. Full: everything, all the time." },
  pvpCeiling = { "Note players at this week's PvP rank limit",
    "Adds a note when a player's PvP rank is as high as this week allows.",
    "\"At the rank ceiling\" shows on their verdict.", "No rank limit note." },
  recordSound = { "Sound when a record falls", "Plays a short sound when someone beats a record.",
    "You hear it as the record falls.", "Records fall silently." },
  ratePopup = { "Rate the group after a run", "Opens one rating window after a run, once you are out of combat, alive and off taxis.",
    "Whole-group stars, each player and optional notes. Never opens in combat.", "Only the chat reminder and the Runs tab." },
  recordPopup = { "Pop-up when a record falls", "Shows the new record under your loot pop-ups.",
    "\"<name> set a new Prot Warrior record\" pops up for a few seconds.", "Only the chat line, no pop-up." },

  bestGear = { "Score their best gear seen", "Scores each player on the best item seen in each slot, not just their last look.",
    "Swapped-in riding, fishing and shirt or tabard items never count; they show under Vanity & utility on the card.",
    "Only the gear from their last look counts (utility items are still left out)." },
  srcOverlay = { "Numbers on the gear", "Clicking a stat or a record badge puts that stat's number on each piece of gear.",
    "A coloured +N on each slot and a small enchant icon with the enchant's share.", "No numbers on the gear; the list only." },
  srcSets = { "Set borders", "Pieces of one set get one coloured border; hovering one lights the whole set.",
    "Set pieces are bordered and light up together, with a Set: +N chip in the list.", "No set borders." },
  srcPopout = { "Where it comes from list", "A list next to the gear: slot, item, base, suffix, enchant, set share and total.",
    "The list opens with the numbers and says if the total matches the record.", "Only the numbers on the gear." },
  srcTipSets = { "Their set on item hover", "Hovering another player's set piece shows their set, not yours.",
    "\"(4/6)\", the pieces they wear in yellow and the bonuses they have in green.",
    "The game's own lines (counted from your gear)." },
  plates = { HPI.BRAND .. " on nameplates", "Puts a player's " .. HPI.BRAND .. " under their name on their nameplate.",
    "The colour is its band, like item quality: grey, white, green, blue, purple, orange at 950 and up.",
    "No number on nameplates." },
  platesY = { HPI.BRAND .. " height on nameplates", "Moves the number up or down on the nameplate.", nil, nil,
    "8 is just under the name and its bar." },
  plateStats = { "Record holders on nameplates", "A crown and a short label over the name of a top player, such as " ..
    "\"#1 Prot\" or \"Top 1% iLvl\".", nil, nil,
    "Top players: the best of their class and spec seen for " .. HPI.BRAND .. ", item level, spell power, crit or " ..
    "attack power. Gold crown: first. Silver crown: in the top percent below." },
  platePct = { "Top percent for the crown", "How far down their class and spec a player may be and still get the crown.",
    nil, nil, "1% by default. With fewer than 100 of a spec seen, 1% means the first only. 5 of a spec must be seen." },
  plateRank = { "PvP rank badge on nameplates", "A small rank badge left of the player's name.",
    "A gold ring means rank 10 or higher.", "No rank badge." },
  badge = { HPI.BRAND .. " by my target's portrait", "A small box beside your target's portrait with their " ..
    HPI.BRAND .. ", the same number the hover box shows.", "\"" .. HPI.BRAND_SHORT .. " 1,284\" in the colour of where they stand in their " ..
    "class and spec: gold first, then orange, purple, blue, green, grey. \"" .. HPI.BRAND_SHORT .. " ?\" until they are read. Hover it for " ..
    "the full box, click it for their card.", "No number by the target frame." },
  badgeX = { "Badge left and right", "Moves the number by the portrait, and the cooldown row with it, left or right.", nil, nil,
    "0 is right beside the target frame." },
  badgeY = { "Badge up and down", "Moves the number by the portrait, and the cooldown row with it, up or down.", nil, nil,
    "0 is level with the top of the target frame." },

  badgeIlvl = { "Item level by the portrait", "Adds their average item level after the " .. HPI.BRAND .. ".",
    "\"" .. HPI.BRAND_SHORT .. " 1,284 \194\183 ilvl 58.4\", the item level coloured the same way.", "Only the " .. HPI.BRAND .. " number." },
  portraitRank = { "Rank over the portrait", "Their place among everyone of their class and spec you have seen, over " ..
    "their portrait.", "\"#3 Prot Warrior of 41\". The first gets a crown and a gold glow.", "No rank over the portrait." },
  portraitTitles = { "Records over the portrait", "The records they hold now, in gold, over their portrait.",
    "\"Record: Top Prot Warrior\", \"Record: Most Stamina, Warrior\". A record counts once 5 of that class or spec " ..
    "are seen.", "No records over the portrait." },
  portraitFormer = { "Records they held before", "Also lists the records they held and lost, in silver, with when.",
    "\"Former record: Most Stamina, Warrior (lost 3 d ago)\".", "Only the records they hold now." },
  portraitPos = { "Where the rank and records go", "Where the crest with their rank and records sits.", nil, nil,
    "Auto: over the portrait when there is room, else beside the frame under the number. Over: always over the " ..
    "portrait. Beside: right of the target frame. Under: below the portrait." },
  portraitHideCombat = { "Hide the crest in a fight", "Hides the rank and records while you fight, so they never get in " ..
    "the way.", "The number by the portrait stays; the crest comes back after the fight.", "The crest stays up in fights." },
  portraitSelf = { "On my own portrait too", "Shows your own " .. HPI.BRAND .. ", item level, rank and records by your " ..
    "own portrait.", "Your crest sits by your character's frame.", "Only your target's." },
  cdOn = { "Enemy cooldown icons", "Shows the big cooldowns enemy players have used.",
    "Icons on their nameplate and beside your target, counting down.", "No cooldown icons." },
  cdFriendly = { "Cooldown icons on friendly players", "Also shows the cooldowns of players on your side.",
    "Your party's and other friendly players' cooldowns show too.", "Enemies only." },
  cdSize = { "Cooldown icon size", "How big the cooldown icons are on nameplates.", nil, nil, "Bigger is easier to read." },
  sync = { "Share with other " .. HPI.BRAND .. " users", "Swaps the players you read with guild and group members who use " ..
    HPI.BRAND .. ".", "Your table fills with players others have seen. Shared rows have a small blue dot.",
    "Nothing is sent or taken in." },
  syncShare = { "Send what I read", "Sends the players you read to others who use " .. HPI.BRAND .. ".",
    "Others see the players you read.", "You still take in what others send." },
  syncFriends = { "Share with Battle.net friends", "Also swaps with Battle.net friends who use " .. HPI.BRAND ..
    ", on either faction.", "Friends' players come in too, the other faction included.", "Guild and group only." },
  vetAsk = { "Ask others about a player", "When you open a Vet card, others online who use " .. HPI.BRAND ..
    " are asked what they know.", "\"3 players know them. 2 up, 1 down.\" shows on the Vet card.",
    "Only your own history shows." },
  vetAnswer = { "Answer when others ask", "Tells others what you know about a player they are vetting.",
    "They see times grouped, your thumb and item level. Your notes are never sent.", "You do not answer." },
  vetOffer = { "Offer a Vet line on lfg posts", "When someone near you posts lfg or lfm, or whispers you, one chat line " ..
    "offers to vet them.", "\"Vet <name>: click\" shows in your chat, at most one a minute.", "No Vet line in chat." },
  ["flag:talents"] = { "Read talents", "Reads a player's talents along with their gear.", nil, nil,
    "Auto: on while the game gives them. On: always try. Off: never. Talents fill the card's Talents tab." },
  ["flag:honor"] = { "Read PvP rank", "Reads a player's PvP rank and kills along with their gear.", nil, nil,
    "Auto: on while the game gives them. On: always try. Off: never. The rank fills the card and the badges." },
  ["flag:recentAllies"] = { "Mark players I grouped with lately", "Uses the game's recent allies list to mark them.",
    nil, nil, "Auto: on while the game gives it. On: always try. Off: never." },
}

HELP.region = { "Region", "The Blizzard region you play in. The Armory link on other players' cards uses it.", nil, nil,
  "US (the default) covers the Americas and Oceania. EU, KR and TW are the others." }

HELP.syncRecords = { "Records from others' sync", "What you get when a record falls in a player another " .. HPI.BRAND ..
  " user's addon sent you.", nil, nil, "Off: nothing. Line: a chat line. + Pop-up: the chat line and a pop-up. + Sound: " ..
  "the chat line, a pop-up and the sound. At most one a minute. The sound and pop-up switches above still turn those off." }
HELP.syncRecordsMine = { "Records my other characters find",
  "A record one of your own characters finds, sent to this one, counts as if you found it here.",
  "The chat line, the pop-up and the sound for synced records.", "They follow Records from others' sync.",
  "Your characters: " .. table.concat(HPI.MY_CHARS or {}, ", ") .. "." }
local WORDS = {
  syncRecords = { { "off", "Off" }, { "line", "Line" }, { "popup", "+ Pop-up" }, { "sound", "+ Sound" } },
  region = { { "us", "US" }, { "eu", "EU" }, { "kr", "KR" }, { "tw", "TW" } },
  plateStats = { { "records", "Top players" }, { "off", "Off" } },
  tooltipMode = { { "short", "Short" }, { "full", "Full" } },
  portraitPos = { { "auto", "Auto" }, { "above", "Over" }, { "beside", "Beside" }, { "below", "Under" } },
  flag = { { "auto", "Auto" }, { "on", "On" }, { "off", "Off" } },
  boardShare = { { "auto", "Auto" }, { "on", "On" }, { "off", "Off" } },
}


local function numText(key, v)
  v = tonumber(v)
  if not v then return "-" end
  if key == "minGap" then return (string.format("%.1f", v):gsub("%.0$", "")) .. " s" end
  if key == "freshFor" or key == "seenGap" then
    if v < 3600 then return math.floor(v / 60 + 0.5) .. " min" end
    return (string.format("%.1f", v / 3600):gsub("%.0$", "")) .. " h"
  end
  if key == "maxPlayers" then return HPI.Thousands and HPI.Thousands(v) or tostring(v) end
  if key == "platePct" then return tostring(math.floor(v + 0.5)) .. "%" end
  return tostring(math.floor(v + 0.5))
end
local function wordOf(list, v)
  for _, w in ipairs(list or {}) do if w[1] == v then return w[2] end end
  return tostring(v)
end
local function kindOf(it)
  if it.flag then return "flag" end
  if it.key == "tooltipMode" then return "choice" end
  local spec = HPI.SETTING_SPEC[it.key]
  return spec and spec.kind or "bool"
end


function HPI.SettingHelp(id)
  local h = HELP[id]
  if not h then return nil end
  local out = { label = h[1], what = h[2], on = h[3], off = h[4], more = h[5] }
  local flag = id:match("^flag:(.+)$")
  if flag then
    out.kind = "flag"
    out.default = wordOf(WORDS.flag, HPI.DEFAULTS.flags[flag] or "auto")
  else
    out.kind = kindOf({ key = id })
    local d = HPI.DEFAULTS.settings[id]
    if out.kind == "bool" then out.default = d and "on" or "off"
    elseif out.kind == "choice" then out.default = wordOf(WORDS[id], d)
    else out.default = numText(id, d) end
  end
  return out
end
local function helpLines(id)
  local h = HPI.SettingHelp(id)
  if not h then return {} end
  local l = { h.what }
  if h.on then l[#l + 1] = { "On: " .. h.on, 0.55, 0.85, 0.55 } end
  if h.off then l[#l + 1] = { "Off: " .. h.off, 0.7, 0.7, 0.7 } end
  if h.more then l[#l + 1] = h.more end
  l[#l + 1] = { "Default: " .. h.default, 0.6, 0.6, 0.62 }
  return l
end

local SV = { TOP = -64, VIEW_H = 444, COL_X = { 12, 396 }, COL_W = 366, ROW_H = 22, HEAD_H = 28, GAP = 10, WHEEL = 44 }
HPI.SETTINGSVIEW = SV
local ON_TRACK, OFF_TRACK = { 0.62, 0.47, 0.1, 1 }, { 0.17, 0.15, 0.12, 1 }
local ON_KNOB, OFF_KNOB = { 1, 0.86, 0.32, 1 }, { 0.55, 0.55, 0.56, 1 }

local function settingsPage(page)
  local solid, chip, picked = HPI.UISolid, HPI.UIChip, HPI.UIPicked
  local function text(parent, tmpl, justify)
    local f = HPI.UIText(parent, tmpl, justify)
    page.texts[#page.texts + 1] = f
    return f
  end
  local function refreshAll() if HPI.SettingsRefresh then HPI.SettingsRefresh(page) end end
  local function setValue(it, v)
    if it.flag then HPI.SetFlag(it.flag, v)
    elseif it.key == "tooltipMode" then
      if v == "short" or v == "full" then HPI.db.settings.tooltipMode = v end
    else HPI.SetSetting(it.key, v) end
    refreshAll()
  end
  local function current(it)
    if it.flag then return HPI.FlagSetting(it.flag) end
    return HPI.db.settings[it.key]
  end

  local function boolRow(it, id, label)
    local row = CreateFrame("Button", nil, page)
    row:SetSize(SV.COL_W, SV.ROW_H - 2)
    row.label = text(row, "GameFontHighlightSmall", "LEFT")
    row.label:SetPoint("LEFT", row, "LEFT", 6, 0)
    row.label:SetText(label)
    row.track = solid(row:CreateTexture(nil, "ARTWORK"), OFF_TRACK)
    row.track:SetSize(30, 12)
    row.track:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.knob = solid(row:CreateTexture(nil, "OVERLAY"), OFF_KNOB)
    row.knob:SetSize(12, 12)
    row.state = text(row, "GameFontNormalSmall", "RIGHT")
    row.state:SetPoint("RIGHT", row.track, "LEFT", -6, 0)
    row.refresh = function()
      local on = current(it) == true
      row.on = on
      local c, k = on and ON_TRACK or OFF_TRACK, on and ON_KNOB or OFF_KNOB
      row.track:SetColorTexture(c[1], c[2], c[3], c[4])
      row.knob:SetColorTexture(k[1], k[2], k[3], k[4])
      row.knob:ClearAllPoints()
      row.knob:SetPoint(on and "RIGHT" or "LEFT", row.track, on and "RIGHT" or "LEFT", on and 1 or -1, 0)
      row.state:SetText(on and "|cffffd100On|r" or "|cff8a8a90Off|r")
    end
    HPI.Hoverable(row, label, function() return helpLines(id) end, function() setValue(it, not (current(it) == true)) end,
      { hint = function() return row.on and "Click to turn it off" or "Click to turn it on" end, brighten = row.label })
    return row
  end

  local function choiceRow(it, id, label, words)
    local row = CreateFrame("Frame", nil, page)
    row:SetSize(SV.COL_W, SV.ROW_H - 2)
    row.label = text(row, "GameFontHighlightSmall", "LEFT")
    row.label:SetPoint("LEFT", row, "LEFT", 6, 0)
    row.label:SetText(label)
    row.chips = {}
    local x = -8
    for i = #words, 1, -1 do
      local w = words[i]
      local c = chip(row, w[2], 14 + 6 * #w[2], 18, function() setValue(it, w[1]) end)
      c:SetPoint("RIGHT", row, "RIGHT", x, 0)
      x = x - (14 + 6 * #w[2]) - 2
      c.value = w[1]
      if c.label then page.texts[#page.texts + 1] = c.label end
      HPI.Hoverable(c, label .. ": " .. w[2], function() return helpLines(id) end, nil,
        { hint = "Click to choose " .. w[2], anchor = "ANCHOR_RIGHT", glow = false })
      table.insert(row.chips, 1, c)
    end
    row.refresh = function()
      local cur = current(it)
      if it.key == "plateStats" and cur == "all" then cur = "records" end
      for _, c in ipairs(row.chips) do c.picked = c.value == cur; picked(c, c.picked) end
    end
    HPI.Hoverable(row, label, function() return helpLines(id) end, nil, { brighten = row.label })
    return row
  end

  local function numRow(it, id, label)
    local spec = HPI.SETTING_SPEC[it.key]
    local row = CreateFrame("Frame", nil, page)
    row:SetSize(SV.COL_W, SV.ROW_H - 2)
    row.label = text(row, "GameFontHighlightSmall", "LEFT")
    row.label:SetPoint("LEFT", row, "LEFT", 6, 0)
    row.label:SetText(label)
    local function snap(v)
      v = tonumber(v) or spec.min
      v = spec.min + math.floor((v - spec.min) / spec.step + 0.5) * spec.step
      return math.max(spec.min, math.min(spec.max, v))
    end
    local function put(v)
      v = snap(v)
      if v ~= HPI.db.settings[it.key] then setValue(it, v) end
    end
    row.plus = chip(row, "+", 16, 16, function() put((HPI.db.settings[it.key] or spec.min) + spec.step) end)
    row.plus:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    local sl = CreateFrame("Slider", nil, row)
    sl:SetSize(96, 12)
    sl:SetPoint("RIGHT", row.plus, "LEFT", -6, 0)
    pcall(sl.SetOrientation, sl, "HORIZONTAL")
    pcall(sl.SetMinMaxValues, sl, spec.min, spec.max)
    pcall(sl.SetValueStep, sl, spec.step)
    pcall(sl.SetObeyStepOnDrag, sl, true)
    sl.track = solid(sl:CreateTexture(nil, "BACKGROUND"), OFF_TRACK)
    sl.track:SetPoint("LEFT", sl, "LEFT", 0, 0)
    sl.track:SetSize(96, 4)
    sl.fill = solid(sl:CreateTexture(nil, "ARTWORK"), ON_TRACK)
    sl.fill:SetPoint("LEFT", sl, "LEFT", 0, 0)
    sl.fill:SetSize(1, 4)
    sl.thumb = solid(sl:CreateTexture(nil, "OVERLAY"), ON_KNOB)
    sl.thumb:SetSize(8, 12)
    pcall(sl.SetThumbTexture, sl, sl.thumb)
    sl:SetScript("OnValueChanged", function(self, v)
      if self.painting or type(v) ~= "number" or v ~= v then return end
      put(v)
    end)
    row.slider = sl
    row.minus = chip(row, "-", 16, 16, function() put((HPI.db.settings[it.key] or spec.min) - spec.step) end)
    row.minus:SetPoint("RIGHT", sl, "LEFT", -6, 0)
    row.value = text(row, "GameFontNormalSmall", "RIGHT")
    row.value:SetWidth(56)
    row.value:SetPoint("RIGHT", row.minus, "LEFT", -6, 0)
    HPI.Hoverable(row.minus, label .. ": less", nil, nil, { hint = "Click to lower it by one step", glow = false })
    HPI.Hoverable(row.plus, label .. ": more", nil, nil, { hint = "Click to raise it by one step", glow = false })
    HPI.Hoverable(sl, label, function() return helpLines(id) end, nil, { hint = "Drag to change it", glow = false })
    row.refresh = function()
      local v = tonumber(HPI.db.settings[it.key]) or spec.min
      row.value:SetText(numText(it.key, v))
      local frac = (spec.max > spec.min) and (v - spec.min) / (spec.max - spec.min) or 0
      frac = math.max(0, math.min(1, frac))
      sl.frac = frac
      sl.fill:SetSize(math.max(1, math.floor(96 * frac + 0.5)), 4)
      sl.painting = true
      pcall(sl.SetValue, sl, v)
      sl.painting = false
    end
    HPI.Hoverable(row, label, function() return helpLines(id) end, nil, { brighten = row.label })
    return row
  end

  local function groupHead(g)
    local f = CreateFrame("Frame", nil, page)
    f:SetSize(SV.COL_W, SV.HEAD_H - 4)
    f.id, f.head = g.id, g.head
    f.title = text(f, "GameFontNormal", "LEFT")
    f.title:SetPoint("LEFT", f, "LEFT", 2, 1)
    f.title:SetText(g.head)
    f.line = solid(f:CreateTexture(nil, "ARTWORK"), HPI.BOARD.LINE)
    f.line:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    f.line:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    f.line:SetHeight(1)
    f.resetBtn = chip(f, "Reset", 46, 16, nil)
    f.resetBtn:SetPoint("RIGHT", f, "RIGHT", -2, 1)
    f.noBtn = chip(f, "No", 34, 16, nil)
    f.noBtn:SetPoint("RIGHT", f, "RIGHT", -2, 1)
    f.yesBtn = chip(f, "Yes", 34, 16, nil)
    f.yesBtn:SetPoint("RIGHT", f.noBtn, "LEFT", -4, 1)
    f.ask = text(f, "GameFontHighlightSmall", "RIGHT")
    f.ask:SetPoint("RIGHT", f.yesBtn, "LEFT", -6, 0)
    local function asking(on)
      HPI.UIShowIf(f.resetBtn, not on)
      HPI.UIShowIf(f.yesBtn, on); HPI.UIShowIf(f.noBtn, on)
      f.ask:SetText(on and ("Reset " .. g.head .. " to defaults?") or "")
    end
    f.asking = asking
    HPI.Hoverable(f.resetBtn, "Reset " .. g.head, { "Puts every setting in this group back to its default." },
      function() asking(true) end, { hint = "Click, then Yes to confirm" })
    HPI.Hoverable(f.noBtn, "Keep my settings", nil, function() asking(false) end, { hint = "Click to keep them as they are" })
    HPI.Hoverable(f.yesBtn, "Reset " .. g.head, { "Every setting in this group goes back to its default." }, function()
      for _, it in ipairs(g.items) do
        if it.flag then HPI.SetFlag(it.flag, HPI.DEFAULTS.flags[it.flag] or "auto")
        elseif it.key == "tooltipMode" then HPI.db.settings.tooltipMode = HPI.DEFAULTS.settings.tooltipMode or "short"
        else HPI.SetSetting(it.key, HPI.DEFAULTS.settings[it.key]) end
      end
      asking(false)
      refreshAll()
    end, { hint = "Click to reset now" })
    asking(false)
    return f
  end


  local colY = { 0, 0 }
  for _, g in ipairs(HPI.SETTINGS_GROUPS) do
    local c = g.col or 1
    local h = groupHead(g)
    page.groups[#page.groups + 1] = h
    page.items[#page.items + 1] = { f = h, x = SV.COL_X[c], y = colY[c], h = SV.HEAD_H - 4 }
    colY[c] = colY[c] + SV.HEAD_H
    for _, it in ipairs(g.items) do
      local id = it.flag and ("flag:" .. it.flag) or it.key
      local help = HPI.SettingHelp(id) or { label = id }
      local kind = kindOf(it)
      local row
      if kind == "bool" then row = boolRow(it, id, help.label)
      elseif kind == "choice" then row = choiceRow(it, id, help.label, WORDS[it.key])
      elseif kind == "flag" then row = choiceRow(it, id, help.label, WORDS.flag)
      else row = numRow(it, id, help.label) end
      row.key, row.kind, row.flag = it.flag or it.key, kind, it.flag and true or false
      if kind == "flag" then row.kind = "choice" end
      page.controls[#page.controls + 1] = row
      page.items[#page.items + 1] = { f = row, x = SV.COL_X[c], y = colY[c], h = SV.ROW_H - 2 }
      colY[c] = colY[c] + SV.ROW_H
    end
    colY[c] = colY[c] + SV.GAP
  end
  page.scrollMax = math.max(0, math.max(colY[1], colY[2]) - SV.GAP - SV.VIEW_H)
  page.scrollOff = 0
end


local function settingsLayout(page)
  local off = page.scrollOff or 0
  for _, e in ipairs(page.items) do
    local top = e.y - off
    e.f:ClearAllPoints()
    e.f:SetPoint("TOPLEFT", page, "TOPLEFT", e.x, SV.TOP - top)
    HPI.UIShowIf(e.f, top >= 0 and top + e.h <= SV.VIEW_H)
  end
  local bar = page.scrollBar
  if bar then
    bar.painting = true
    pcall(bar.SetMinMaxValues, bar, 0, page.scrollMax)
    pcall(bar.SetValue, bar, off)
    bar.painting = false
    bar.frac = page.scrollMax > 0 and off / page.scrollMax or 0
    if bar.thumb then
      local th = math.max(24, math.floor(SV.VIEW_H * SV.VIEW_H / (SV.VIEW_H + page.scrollMax)))
      bar.thumb:SetSize(8, th)
    end
    HPI.UIShowIf(bar, page.scrollMax > 0)
  end
end
local function settingsScroll(page, off)
  off = math.max(0, math.min(page.scrollMax or 0, math.floor((tonumber(off) or 0) + 0.5)))
  if off == page.scrollOff then return end
  page.scrollOff = off
  settingsLayout(page)
end

function HPI.SettingsBuild(page)
  page.controls, page.groups, page.items, page.texts = {}, {}, {}, {}
  local head = HPI.UIText(page, "GameFontNormalLarge", "LEFT")
  head:SetPoint("TOPLEFT", page, "TOPLEFT", 12, -38)
  head:SetText("|cffffd100Settings|r")
  page.texts[#page.texts + 1] = head
  page.hint = HPI.UIText(page, "GameFontDisableSmall", "LEFT")
  page.hint:SetPoint("TOPLEFT", page, "TOPLEFT", 100, -42)
  page.hint:SetText("Hover any setting to see what it does. Changes save at once.")
  page.texts[#page.texts + 1] = page.hint
  settingsPage(page)
  local sb = CreateFrame("Slider", nil, page)
  sb:SetSize(8, SV.VIEW_H)
  sb:SetPoint("TOPLEFT", page, "TOPLEFT", HPI.BOARD.W - 16, SV.TOP)
  pcall(sb.SetOrientation, sb, "VERTICAL")
  pcall(sb.SetValueStep, sb, 1)
  sb.track = HPI.UISolid(sb:CreateTexture(nil, "BACKGROUND"), { 0, 0, 0, 0.5 })
  sb.track:SetAllPoints(sb)
  sb.thumb = HPI.UISolid(sb:CreateTexture(nil, "OVERLAY"), { HPI.BOARD.EDGE[1], HPI.BOARD.EDGE[2], HPI.BOARD.EDGE[3], 0.9 })
  sb.thumb:SetSize(8, 40)
  pcall(sb.SetThumbTexture, sb, sb.thumb)
  sb:SetScript("OnValueChanged", function(self, v)
    if self.painting or type(v) ~= "number" or v ~= v then return end
    settingsScroll(page, v)
  end)
  if HPI.Hoverable then HPI.Hoverable(sb, "Scroll", { "Drag it, or turn the mouse wheel over the list, to see more settings." }, nil, { glow = false }) end
  page.scrollBar = sb
  page.wheel = function(delta) settingsScroll(page, (page.scrollOff or 0) - (tonumber(delta) or 0) * SV.WHEEL) end
  settingsLayout(page)
end

function HPI.SettingsRefresh(page)
  for _, c in ipairs(page.controls or {}) do c.refresh() end
  if page.items then settingsLayout(page) end
end



function HPI.NotesBuild(P, w, h)
  w = w or W
  local good = button(P, "good", 50, function() HPI.SetRating(HPI.cardKey, "good") end)
  good:SetPoint("TOPLEFT", P, "TOPLEFT", 8, -8)
  local bad = button(P, "bad", 50, function() HPI.SetRating(HPI.cardKey, "bad") end)
  bad:SetPoint("LEFT", good, "RIGHT", 4, 0)
  local clear = button(P, "clear", 50, function() HPI.SetRating(HPI.cardKey, nil) end)
  clear:SetPoint("LEFT", bad, "RIGHT", 4, 0)
  P.rateButtons = { good, bad, clear }
  local noteLabel = fontString(P, "GameFontNormalSmall")
  noteLabel:SetPoint("TOPLEFT", P, "TOPLEFT", 10, -36)
  noteLabel:SetText("Note (Enter keeps it):")
  local note = CreateFrame("EditBox", nil, P, "InputBoxTemplate")
  note:SetSize(w - 28, 20)
  note:SetAutoFocus(false)
  note:SetMaxLetters(200)
  note:SetPoint("TOPLEFT", P, "TOPLEFT", 14, -50)
  note:SetScript("OnEnterPressed", function(self)
    HPI.SetNote(HPI.cardKey, self:GetText() or "")
    self:ClearFocus()
  end)
  note:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  P.note = note
  local scroll = CreateFrame("ScrollFrame", nil, P, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", P, "TOPLEFT", 8, -78)
  scroll:SetPoint("BOTTOMRIGHT", P, "BOTTOMRIGHT", -26, 6)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(w - 40, 1200)
  scroll:SetScrollChild(child)
  P.body = fontString(child, "GameFontHighlightSmall", w - 44)
  P.body:SetPoint("TOPLEFT", child, "TOPLEFT", 0, 0)
end

function HPI.NotesPaint(P, key, st)
  if not P.body then return end
  local p = key and HPI.db and HPI.db.players[key]
  if st and st.own and not p then
    P.body:SetText("Your own card. Notes and ratings are for other players.")
    for _, b in ipairs(P.rateButtons or {}) do b:Hide() end
    P.note:Hide()
    return
  end
  for _, b in ipairs(P.rateButtons or {}) do b:Show() end
  P.note:Show()
  P.body:SetText(HPI.CardText(p, HPI.Now()))
  if not P.note:HasFocus() then P.note:SetText(p and p.note or "") end
end



function HPI.CardTab(which)
  if not HPI.db or not HPI.WindowShow then return end
  HPI.cardTab = which
  if which == "settings" then HPI.WindowShow("settings")
  elseif HPI.cardKey and HPI.SheetOpen and HPI.SheetOpen(HPI.cardKey, nil, true, "notes") then return
  else HPI.WindowShow() end
end


function HPI.RefreshCard()
  if not (HPI.WindowShown and HPI.WindowShown()) then return end
  if HPI.SheetKey and HPI.SheetKey() and HPI.SheetRefresh then pcall(HPI.SheetRefresh) end
  if HPI.WindowCurrentTab and HPI.WindowCurrentTab() == "settings" and HPI.WindowTab then HPI.WindowTab("settings") end
end


function HPI.CardFrame()
  local s = HPI.SheetFrame and HPI.SheetFrame()
  if s and s:IsShown() then return s end
  return HPI.WindowFrame and HPI.WindowFrame()
end



function HPI.OpenCard(key)
  if not HPI.db or not HPI.WindowShow then return end
  HPI.cardKey = key or HPI.cardKey
  local k = HPI.cardKey
  if k and HPI.HubAsk then HPI.HubAsk(k, true) end
  if k and HPI.SheetOpen then
    local p = HPI.db.players[k]
    local gear = type(p) == "table" and type(p.inspect) == "table" and type(p.inspect.items) == "table" and
      next(p.inspect.items) ~= nil
    if not gear and HPI.SnapList then
      local l = HPI.SnapList(HPI.db, k)
      gear = type(l) == "table" and (type(l.cur) == "table" or (type(l.marks) == "table" and l.marks[1] ~= nil))
    end
    if HPI.SheetOpen(k, nil, true, (not gear) and "notes" or nil, true) then return end
  end
  HPI.WindowShow()
end

function HPI.CardShown() return HPI.WindowShown ~= nil and HPI.WindowShown() end
