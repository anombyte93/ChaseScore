













local ADDON, HPI = ...

if not HPI.IsForever() then return end

local N = { DELAY = 8, RETRY = 3, ITEMS_MAX = 5 }
HPI.NEWS_RULES = N

local ICON = "Interface\\Icons\\"
local function lfm() return type(HPI.LFM) == "table" and HPI.LFM or {} end
local function openLfm() if lfm().Open then lfm().Open() end end

HPI.NEWS = {
  { n = 6, title = "1,000 now comes from the simulator", date = "29 December 2026", items = {
    { icon = ICON .. "INV_Crown_01", title = "A better 1,000, so most scores drop",
      line = "We simulated thousands of sets for each spec. 1,000 is now the best one a player can really wear.",
      has = function() return type(HPI.SIM_SPECS) == "table" end },
    { icon = ICON .. "INV_Jewelry_Talisman_07", title = "Procs, trinkets and set bonuses count",
      line = "What an item does by itself is now in its points, and so are the new raid tier set bonuses.",
      has = function() return type(HPI.SIM_SPECS) == "table" end },
    { icon = ICON .. "Ability_Marksmanship", title = "Hit counts until you stop missing",
      line = "Once your abilities never miss a raid boss, more hit adds nothing, or about half with two weapons.",
      has = function() return type(HPI.HitOver) == "function" end },
    { icon = ICON .. "Ability_Racial_BearForm", title = "Bears have their own score",
      line = "A druid in tank gear is scored and ranked as a bear, no longer against cats.",
      has = function() return HPI.WEIGHTS and HPI.WEIGHTS.DRUID and HPI.WEIGHTS.DRUID.Bear ~= nil end },
    { icon = ICON .. "Ability_Warrior_Challange", title = "Expertise counts for every melee spec",
      line = "It only counted for warriors. Now rogues, cats, shamans, paladins and hunters in melee get it too.",
      has = function() return type(HPI.SIM_SPECS) == "table" end },
  } },
  { n = 5, title = "The full player list", date = "23 December 2026", items = {
    { icon = ICON .. "INV_Misc_GroupLooking", title = "Over 35,000 scores from the start",
      line = "The board, ranks and colours now count the whole list, not only the players you have met.",
      has = function() return type(ChaseScoreBoard) == "table" end },
    { icon = ICON .. "INV_Misc_Note_02", title = "A newer list with each update",
      line = "The list comes with ChaseScore. When you have read a player's gear yourself, your score is the one shown." },
  } },
  { n = 4, title = "Fair scores while levelling", date = "23 December 2026", items = {
    { icon = ICON .. "INV_Misc_Book_11", title = "1,000 is the best gear for your level",
      line = "Under level 60 your score is out of the best gear you could have at your level, not raid gear.",
      has = function() return type(HPI.LevelValue) == "function" end },
    { icon = ICON .. "INV_Misc_GroupNeedMore", title = "Ranked with players near your level",
      line = "Levels 20 to 29, 30 to 39, 40 to 49 and 50 to 59 each have their own places and colours.",
      has = function() return type(HPI.LevelBand) == "function" end },
    { icon = ICON .. "INV_Crown_01", title = "Level 60 has not changed",
      line = "At 60, 1,000 is still the best raid gear for your spec. Your score starts again from there." },
  } },
  { n = 3, title = "Smoother and tidier", date = "23 December 2026", items = {
    { icon = ICON .. "Ability_Rogue_Sprint", title = "No lag after a scoring update",
      line = "A new scoring version no longer makes your game score everyone you have met all over again.",
      has = function() return type(HPI.ScoreWaits) == "function" end },
    { icon = ICON .. "INV_Misc_PocketWatch_01", title = "Lag guard",
      line = "If ChaseScore ever gets heavy, its background work rests by itself for two minutes.",
      has = function() return type(HPI.GuardLook) == "function" end },
    { icon = HPI.LogoPath and HPI.LogoPath(1, true) or ICON .. "INV_Misc_Spyglass_03", title = "A new icon",
      line = "The rat is gone. Middle-click the minimap button to turn ChaseScore off or on.",
      has = function() return type(HPI.PowerSet) == "function" end },
    { icon = ICON .. "INV_Misc_Key_03", title = "Your own keys",
      line = "Set keys for the window, your target's card and looking for group: Options, Keybindings, ChaseScore.",
      has = function() return type(ChaseScoreKey) == "function" end },
    { icon = ICON .. "INV_Misc_Spyglass_03", title = "Window size, and a way back",
      line = "Pick the window's size in Settings. If it is ever lost off the screen, type /cs reset.",
      has = function() return type(HPI.WindowReset) == "function" end },
  } },
  { n = 2, title = "1,000 is best in slot again", date = "23 December 2026", items = {
    { icon = ICON .. "INV_Crown_01", title = "Lower score, same good gear",
      line = "1,000 now means the best raid gear for your spec, so nearly every score drops.",
      label = "Why my score", go = function() if HPI.InfoOpen then HPI.InfoOpen("score") end end },
    { icon = ICON .. "INV_Sword_39", title = "Raid drops and tier sets count",
      line = "Hyjal Summit, The Barrow Deeps, Onyxia and the raid tier sets are all part of the 1,000 set." },
    { icon = ICON .. "Spell_Holy_MagicalSentry", title = "Crit and hit count for damage casters",
      line = "Crit and hit on gear added nothing to a caster's score before. Now they do." },
    { icon = ICON .. "Spell_Holy_FlashHeal", title = "Crit counts for healers",
      line = "Crit on gear now adds to a healer's score. Hit and Expertise still do not." },
    { icon = ICON .. "Ability_Warrior_Challange", title = "Expertise counts for warriors",
      line = "Gear that makes a warrior's attacks harder to dodge or parry now adds to their score." },
  } },
  { n = 1, title = "Find your group faster", date = "23 December 2026", items = {
    { icon = ICON .. "INV_Misc_Map_01", title = "Pick the dungeons you want",
      line = "Looking for group has a Dungeon button. Tick one or more and only those players and groups are listed.",
      has = function() return lfm().DungeonFilterOn and lfm().DungeonFilterOn() end, label = "Show me", go = openLfm },
    { icon = ICON .. "INV_Letter_15", title = "See who you already whispered",
      line = "Players you have whispered are marked with the time, so nobody gets the same message twice.",
      has = function() return lfm().WhisperedOn and lfm().WhisperedOn() end, label = "Show me", go = openLfm },
    { icon = ICON .. "INV_Misc_Note_01", title = "Ten saved ads",
      line = "Write an ad for each group or item once, then send it to the players you tick.",
      has = function() return (tonumber(lfm().ADS_MAX) or 0) >= 10 end, label = "Show me", go = openLfm },
    { icon = ICON .. "INV_Misc_Book_09", title = "Warcraft Logs on the hover",
      line = "A level 60's best and median parse shows with their ChaseScore once it has been looked up.",
      has = function()
        local d = _G and _G.ChaseScoreWCL
        return HPI.LogsLine and type(d) == "table" and type(d.players) == "table" and next(d.players) ~= nil
      end },
    { icon = ICON .. "INV_Misc_Bag_10", title = "Export your gear",
      line = "Copy your gear, bags, bank and talents into wowsims to find your next upgrade.",
      has = function() return type(HPI.ExportShow) == "function" end, label = "Export",
      go = function() HPI.ExportShow("char") end },
  } },
}

if type(HPI.DEFAULTS) == "table" and type(HPI.DEFAULTS.settings) == "table" and HPI.DEFAULTS.settings.newsPopup == nil then
  HPI.DEFAULTS.settings.newsPopup = true
end
if type(HPI.SETTING_SPEC) == "table" and HPI.SETTING_SPEC.newsPopup == nil then HPI.SETTING_SPEC.newsPopup = { kind = "bool" } end

function HPI.NewsEntries()
  local out = {}
  for _, e in ipairs(HPI.NEWS) do
    local items = {}
    for _, it in ipairs(e.items) do
      local ok, has = true, true
      if it.has then ok, has = pcall(it.has) end
      if ok and has and #items < N.ITEMS_MAX then items[#items + 1] = it end
    end
    if #items > 0 then out[#out + 1] = { n = e.n, title = e.title, date = e.date, items = items } end
  end
  return out
end

local function state()
  local d = HPI.db
  if type(d) ~= "table" then return nil end
  if type(d.news) ~= "table" then d.news = {} end
  if type(d.news.seen) ~= "number" then d.news.seen = 0 end
  return d.news
end
local function markSeen()
  local st = state()
  for _, e in ipairs(HPI.NEWS) do if st and e.n > st.seen then st.seen = e.n end end
end

function HPI.NewsUnread()
  local st, c = state(), 0
  if not st then return 0 end
  for _, e in ipairs(HPI.NewsEntries()) do if e.n > st.seen then c = c + 1 end end
  return c
end

function HPI.NewsPopupOn() return not (HPI.db and type(HPI.db.settings) == "table" and HPI.db.settings.newsPopup == false) end
function HPI.NewsPopupSet(on)
  if HPI.db and type(HPI.db.settings) == "table" then HPI.db.settings.newsPopup = on == true end
end

function HPI.NewsVersion()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
  local v = get and HPI.Plain(HPI.Safe(get, ADDON, "Version"), "string")
  return v and v ~= "" and v or nil
end

function HPI.NewsOpen(why, i)
  local es = HPI.NewsEntries()
  if not es[1] or type(HPI.NewsViewShow) ~= "function" then return false end
  if not HPI.CanCompute() then
    if why ~= "auto" and HPI.Print then HPI.Print("What's new opens after combat.") end
    N.want = true
    return false
  end
  N.want = nil
  local shown = HPI.NewsViewShow(es, es[i or 1] and i or 1) == true
  if shown then markSeen() end
  return shown
end


function HPI.NewsTry()
  if not (HPI.db and HPI.NewsPopupOn()) or (HPI.Light and HPI.Light()) then return "no" end
  if not N.want and HPI.NewsUnread() == 0 then return "no" end
  if not HPI.CanCompute() or HPI.Safe(IsInInstance) == true or (HPI.SetupShown and HPI.SetupShown())
    or (HPI.SetupDue and HPI.SetupDue()) then
    return "wait"
  end
  return HPI.NewsOpen("auto") and "shown" or "no"
end

local function soon(sec) HPI.After(sec, function() HPI.NewsTry() end, "News:try") end

for _, name in ipairs({ "SetupEnd", "SetupOnHide" }) do
  local was = HPI[name]
  if type(was) == "function" then
    HPI[name] = function(...)
      local a, b = was(...)
      soon(N.RETRY)
      return a, b
    end
  end
end

local ev = type(CreateFrame) == "function" and CreateFrame("Frame") or nil
N.eventFrame = ev
if ev then
  for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do pcall(ev.RegisterEvent, ev, e) end
  if HPI.PerfFrame then HPI.PerfFrame(ev, "News") end
  ev:SetScript("OnEvent", function(_, e)
    local ok, err = pcall(function()
      if not HPI.db then return end
      if e == "PLAYER_LOGIN" then

        local fresh = HPI.SetupDue and HPI.SetupDue() and (type(HPI.db.players) ~= "table" or next(HPI.db.players) == nil)
        if fresh then markSeen() end
      elseif e == "PLAYER_REGEN_DISABLED" then
        if HPI.NewsViewShown and HPI.NewsViewShown() then
          HPI.NewsViewHide()
          N.want = true
        end
      else
        soon(e == "PLAYER_REGEN_ENABLED" and N.RETRY or N.DELAY)
      end
    end)
    if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "news", err) end
  end)
end

if HPI.SlashAdd then
  HPI.SlashAdd("news", function() HPI.NewsOpen("slash") end, "/cs news - what's new in ChaseScore")
end
