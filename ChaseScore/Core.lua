

local ADDON, HPI = ...

if not HPI.IsForever() then
  print(HPI.BRAND .. ": this client is not WoW Forever (interface 16001); the addon stays off.")
  return
end

local TICK = 0.25
local frame = CreateFrame("Frame")
HPI.frame = frame


function HPI.OwnStatSets()
  local out = {}
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do
    local link = HPI.Safe(GetInventoryItemLink, "player", slot)
    if type(link) == "string" then
      local it = HPI.ReadItem(link, slot)
      out[#out + 1] = string.format("own %s: %s", HPI.Rules.SLOT_NAMES[slot],
        it and (#it.toks > 0 and table.concat(it.toks, ",") or "no readable stats") or "not loaded")
    end
  end
  return out
end


function HPI.ReadRawStats(link)
  if type(link) ~= "string" then return nil end
  local CI = C_Item or {}
  local getInfo = CI.GetItemInfo or GetItemInfo
  local getStats = CI.GetItemStats or GetItemStats


  if HPI.Safe(getInfo, link) == nil then return HPI.StatStoreGet and HPI.StatStoreGet(link) or nil end
  local raw = HPI.Safe(getStats, link)
  if type(raw) ~= "table" then return nil end
  if HPI.StatStorePut then HPI.StatStorePut(link, raw) end
  return raw
end



function HPI.ReadCachedStats(link)
  if type(link) ~= "string" then return nil end
  local CI = C_Item or {}
  if type(CI.IsItemDataCachedByID) == "function" then
    local id = tonumber(link:match("item:(%d+)"))
    if not id or HPI.Safe(CI.IsItemDataCachedByID, id) ~= true then return HPI.StatStoreGet and HPI.StatStoreGet(link) or nil end
  end
  return HPI.ReadRawStats(link)
end


function HPI.CanCompute() return HPI.Safe(InCombatLockdown) == false end


function HPI.EnchantCounted()
  local p = HPI.db and HPI.db.statProbe
  return type(p) == "table" and p.enchIn == true
end

function HPI.CardOpts()
  return { reader = HPI.ReadRawStats, enchCounted = HPI.EnchantCounted(), canCompute = HPI.CanCompute(), now = HPI.Now() }
end

local function enchOf(link)
  local e = tonumber(link:match("item:%-?%d+:(%-?%d+)"))
  return e and e > 0 and e or nil
end




function HPI.RunEnchantProbe()
  local same, exact, other = 0, 0, 0
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do
    local link = HPI.Plain(HPI.Safe(GetInventoryItemLink, "player", slot), "string")
    local ench = link and enchOf(link)
    local e = ench and HPI.ENCHANT_STATS and HPI.ENCHANT_STATS[ench]
    if e and next(e) and HPI.SimToken(next(e)) and next(e, next(e)) == nil then e = nil end
    local blank = e and HPI.BlankEnchant(link)
    local a, b = blank and HPI.ReadRawStats(link), blank and HPI.ReadRawStats(blank)
    if a and b then
      local ma, _, oka = HPI.MapItemStats(a)
      local mb, _, okb = HPI.MapItemStats(b)
      if oka and okb then
        local isSame, isExact = true, true
        local keys = {}
        for k in pairs(ma) do keys[k] = true end
        for k in pairs(mb) do keys[k] = true end
        for k in pairs(e) do if not HPI.SimToken(k) then keys[k] = true end end
        for k in pairs(keys) do
          local d = (ma[k] or 0) - (mb[k] or 0)
          if math.abs(d) > 1e-6 then isSame = false end
          if math.abs(d - (e[k] or 0)) > 1e-6 then isExact = false end
        end
        if isSame then same = same + 1 elseif isExact then exact = exact + 1 else other = other + 1 end
      end
    end
  end
  local n = same + exact + other
  local enchIn, word
  if n > 0 and other == 0 and exact == 0 then enchIn, word = false, "not counted"
  elseif n > 0 and other == 0 and same == 0 then enchIn, word = true, "counted"
  else word = "unclear" end
  if HPI.db then HPI.db.statProbe = { enchIn = enchIn, n = n, t = HPI.Now() } end
  return word
end

local function probeWhenCalm()
  if HPI.CanCompute() then pcall(HPI.RunEnchantProbe) else HPI.probePending = true end
end


HPI.RecIdx = HPI.NewIndex()
HPI.recState = { seeded = false, seeding = false }

function HPI.PlayRecordSound()
  if type(PlaySound) ~= "function" then return false end
  if HPI.Light and HPI.Light() then return false end
  local kit = SOUNDKIT and type(SOUNDKIT.IG_QUEST_LIST_COMPLETE) == "number" and SOUNDKIT.IG_QUEST_LIST_COMPLETE or 878
  local ok = pcall(PlaySound, kit)
  return ok
end


HPI.hookErrors = {}
local function hook(name, ...)
  local fn = HPI[name]
  if type(fn) ~= "function" then return nil end
  local ok, a, b = pcall(fn, ...)
  if not ok then HPI.hookErrors[name] = tostring(a); if HPI.CaptureError then pcall(HPI.CaptureError, name, a) end; return nil end
  return a, b
end
HPI.CallHook = hook



HPI.SHARED_LINE_GAP = 60
local QUIET = setmetatable({ recordSound = false }, { __index = function(_, k) return HPI.db.settings[k] end })









HPI.MY_CHARS = {}
HPI.MINE_LIVE_AGE = 600
HPI.SYNC_RECORD_LEVEL = { off = 0, line = 1, popup = 2, sound = 3 }
local function nameForm(s)
  if type(s) ~= "string" or s == "" or HPI.IsSecret(s) then return nil end
  local f = s:lower():gsub("[%s%-]+", " "):gsub("^ ", ""):gsub(" $", "")
  return f ~= "" and f or nil
end

function HPI.MyCharName(sender)
  local s = nameForm(sender)
  if not s then return nil end
  local set = {}
  for _, n in ipairs(type(HPI.MY_CHARS) == "table" and HPI.MY_CHARS or {}) do
    local f = nameForm(n)
    if f then set[f] = n end
  end
  local forms, me = HPI.OwnKeys and HPI.OwnKeys() or {}, false
  for _, k in ipairs(forms) do if set[nameForm(k) or ""] then me = true end end
  if forms.raw and set[nameForm(forms.raw) or ""] then me = true end
  if not me or not set[s] then return nil end
  return set[s]:match("([^%s%-]+)$") or set[s]
end
local function announce(broken, card, holder)
  local st = HPI.recState
  st.seeded = HPI.db.records and HPI.db.records.seeded == true
  local set = HPI.db.settings
  local shared = holder and holder.shared
  local mine = shared and set.syncRecordsMine ~= false and type(holder.t) == "number" and
    HPI.Now() - holder.t <= HPI.MINE_LIVE_AGE and HPI.MyCharName(holder.by) or nil
  local level = HPI.SYNC_RECORD_LEVEL.sound
  if shared and not mine then level = HPI.SYNC_RECORD_LEVEL[set.syncRecords] or HPI.SYNC_RECORD_LEVEL.popup end
  if level == 0 then return nil end
  if mine then
    local h = {}
    for k, v in pairs(holder) do h[k] = v end
    h.shared, h.by = nil, nil
    holder = h
  end
  local line, sound = HPI.ShouldAnnounce(broken, card, holder, HPI.RecIdx, st, HPI.Now(), level < 3 and QUIET or set)
  if line and mine then line = line .. " (from " .. mine .. ")" end
  if line and shared and not mine then
    local now = HPI.Clock()
    if st.lastShared and now - st.lastShared < HPI.SHARED_LINE_GAP then return nil end
    st.lastShared = now
  end
  if line then
    HPI.Print(line)
    if sound and level >= 3 then HPI.PlayRecordSound() end
    if level >= 2 and set.recordPopup ~= false and HPI.Toast then pcall(HPI.Toast, line) end
  end
  return line
end












HPI.REBUILD_EVERY, HPI.REBUILD_ROWS, HPI.REBUILD_ASKS, HPI.REBUILD_TRIES = 0.25, 6, 10, 5
HPI.REBUILD_WAIT, HPI.REBUILD_GAP, HPI.REBUILD_BUDGET_MS = 4, 300, 3





HPI.REBUILD_REASK, HPI.REBUILD_ASK_MAX, HPI.GAVEUP_HOLD = 8, 3, 3 * 86400
local RB = { q = {}, head = 1, tail = 0, inQ = {}, tries = {}, due = {}, asked = {}, askN = {}, ticker = nil, lastEnd = nil,
  passRows = nil, built = 0, gaveUp = 0, asks = 0, refreshAt = nil }
HPI.rebuildState = RB


local function askItem(id)
  local CI = C_Item or {}
  if type(CI.RequestLoadItemDataByID) == "function" then HPI.Safe(CI.RequestLoadItemDataByID, id)
  else HPI.Safe(CI.GetItemInfo or GetItemInfo, id) end
end


local function askNeed(card, room)
  local n, left = 0, 0
  local now = HPI.Clock()
  for _, id in ipairs(type(card) == "table" and type(card.need) == "table" and card.need or {}) do
    local at, k = RB.asked[id], RB.askN[id] or 0
    if type(id) == "number" and k < HPI.REBUILD_ASK_MAX and (not at or (type(at) == "number" and now - at >= HPI.REBUILD_REASK)) then
      if n < room then RB.asked[id], RB.askN[id] = now, k + 1; n = n + 1; askItem(id) else left = left + 1 end
    end
  end
  RB.asks = RB.asks + n
  return n, left
end
HPI.AskCardItems = function(card) return askNeed(card, 40) end








function HPI.CardWaits(p, card, enchCounted)
  if type(p) ~= "table" or type(card) ~= "table" or card.partial ~= true then return false end
  if not HPI.CardFresh(card, p, enchCounted) then return false end
  local CI = C_Item or {}
  if type(CI.IsItemDataCachedByID) ~= "function" then return false end
  local need = card.need
  if type(need) ~= "table" then return true end
  local items = type(p.inspect) == "table" and type(p.inspect.items) == "table" and p.inspect.items or nil
  for _, id in ipairs(need) do
    if type(id) ~= "number" then return false end


    local cached = HPI.Safe(CI.IsItemDataCachedByID, id)
    if cached ~= false then return false end
    if items and HPI.StatStoreGet then
      for _, it in pairs(items) do
        if type(it) == "table" and tonumber(it.id) == id and type(it.link) == "string" and HPI.StatStoreGet(it.link) ~= nil then
          return false
        end
      end
    end
  end
  return true
end


function HPI.CardNeedsRebuild(p, enchCounted)
  if type(p) ~= "table" or type(p.inspect) ~= "table" or type(p.inspect.items) ~= "table" then return false end
  local c = p.pts
  if HPI.ScoreWaits and HPI.ScoreWaits(p) then return false end
  if type(c) ~= "table" or not HPI.CardFresh(c, p, enchCounted) then return true end
  if c.partial == true and not RB.ignoreHold and HPI.GaveUpHeld(c) then return false end
  return c.partial == true
end
function HPI.GaveUpHeld(c)
  if type(c) ~= "table" or type(c.gaveUp) ~= "number" then return false end
  if c.gaveUpB ~= (HPI.ClientBuild and HPI.ClientBuild() or "?") then return false end
  return HPI.Now() - c.gaveUp < HPI.GAVEUP_HOLD
end

local function push(key)
  if RB.inQ[key] then return end
  RB.tail = RB.tail + 1
  RB.q[RB.tail], RB.inQ[key] = key, true
end
local function pop()
  if RB.head > RB.tail then return nil end
  local key = RB.q[RB.head]
  RB.q[RB.head], RB.head = nil, RB.head + 1
  RB.inQ[key] = nil
  return key
end
function HPI.RebuildPending() return RB.tail - RB.head + 1 end

local function rebuilt(key, p, card)
  local now = HPI.Now()
  HPI.CardIntoRecords(p, card, HPI.RecIdx, HPI.db.records, now, key, { pass = RB.passRows })
  if HPI.SnapMerge and HPI.SnapOf then pcall(HPI.SnapMerge, HPI.db, key, HPI.SnapOf(p, card, key)) end
  if HPI.OutfitMerge then pcall(HPI.OutfitMerge, HPI.db, key, p, card, now) end
  if HPI.GlanceForget then HPI.GlanceForget(key) end

  local t = p.inspect and p.inspect.t
  if p.src == nil and type(t) == "number" and HPI.sessionStart and t >= HPI.sessionStart then hook("SyncOnInspect", key) end
  RB.built = RB.built + 1
  if HPI.PlatesStale then HPI.PlatesStale() end
  if key == HPI.cardKey and HPI.RefreshCard then pcall(HPI.RefreshCard) end
end

local function passEnd()
  if RB.ticker then RB.ticker:Cancel() end
  RB.ticker = nil
  RB.lastEnd = HPI.Clock()
  hook("BoardRefresh")
  if HPI.PlateCardsChanged then pcall(HPI.PlateCardsChanged) end
  if HPI.PlatesRefresh then pcall(HPI.PlatesRefresh) end
end


function HPI.RebuildStep()
  if not HPI.db or type(HPI.db.players) ~= "table" then return true end
  if not HPI.CanCompute() or (HPI.recState and HPI.recState.seeding) then return false end
  local ench = HPI.EnchantCounted()
  local clock = type(debugprofilestop) == "function" and debugprofilestop or nil
  local t0 = clock and clock()
  local now = HPI.Clock()
  local n, room, built = 0, HPI.REBUILD_ASKS, 0
  while n < HPI.REBUILD_ROWS do
    if n > 0 and t0 and clock() - t0 >= HPI.REBUILD_BUDGET_MS then break end
    local key = pop()
    if not key then break end
    n = n + 1
    local p = HPI.db.players[key]
    if RB.due[key] and now < RB.due[key] then
      push(key)
    elseif HPI.CardNeedsRebuild(p, ench) then
      local ok, card
      if HPI.CardWaits(p, p.pts, ench) then ok, card = true, p.pts
      else
        ok, card = pcall(HPI.BuildCard, p, HPI.ReadCachedStats, ench)
        if ok and type(card) == "table" then card.made = HPI.Now(); p.pts = card end
      end
      if ok and type(card) == "table" then
        if not card.partial then
          RB.tries[key], RB.due[key] = nil, nil
          built = built + 1
          pcall(rebuilt, key, p, card)
        else
          local asked, left = askNeed(card, room)
          room = room - asked
          if left > 0 then
            RB.due[key] = nil; push(key)
          else
            local t = (RB.tries[key] or 0) + 1
            RB.tries[key] = t
            if t < HPI.REBUILD_TRIES then RB.due[key] = now + HPI.REBUILD_WAIT; push(key)
            else
              RB.gaveUp = RB.gaveUp + 1; RB.due[key] = nil
              card.gaveUp, card.gaveUpB = HPI.Now(), HPI.ClientBuild and HPI.ClientBuild() or "?"
            end
          end
        end
      end
    end
  end
  if built > 0 and (not RB.refreshAt or now - RB.refreshAt >= 2) then RB.refreshAt = now; hook("BoardRefresh") end
  return RB.head > RB.tail
end

local function startTicker()
  if RB.ticker or not (C_Timer and C_Timer.NewTicker) then return end
  RB.ticker = HPI.PerfTicker("Core:rebuild", HPI.REBUILD_EVERY, function()
    if HPI.Paced(RB) then return end
    local clk = type(debugprofilestop) == "function" and debugprofilestop or nil
    local t0 = clk and clk()
    local ok, done = pcall(HPI.RebuildStep)
    if t0 then HPI.Pace(RB, clk() - t0) end
    if not ok or done then passEnd() end
  end)
end


function HPI.RebuildQueue(key)
  if type(key) ~= "string" or not HPI.db then return end
  RB.tries[key], RB.due[key] = nil, HPI.Clock() + HPI.REBUILD_WAIT
  if not RB.passRows then RB.passRows = setmetatable({}, { __mode = "k" }) end
  push(key)
  startTicker()
end



function HPI.RebuildPartials(why)
  if not HPI.db or type(HPI.db.players) ~= "table" then return 0 end
  if HPI.recState and HPI.recState.seeding then return 0 end
  if RB.ticker then return 0 end
  if why == "board" and RB.lastEnd and HPI.Clock() - RB.lastEnd < HPI.REBUILD_GAP then return 0 end
  RB.ignoreHold = why ~= "login"
  local ench = HPI.EnchantCounted()
  local list = {}
  for k, p in pairs(HPI.db.players) do
    if type(k) == "string" and HPI.CardNeedsRebuild(p, ench) then list[#list + 1] = k end
  end
  local players = HPI.db.players
  table.sort(list, function(a, b)
    local ta, tb = players[a].inspect.t or 0, players[b].inspect.t or 0
    if ta ~= tb then return ta > tb end
    return a < b
  end)
  RB.asked, RB.askN, RB.tries, RB.due = {}, {}, {}, {}
  RB.passRows = setmetatable({}, { __mode = "k" })
  for _, k in ipairs(list) do push(k) end
  if #list == 0 then RB.lastEnd = HPI.Clock(); return 0 end
  startTicker()
  return #list
end


function HPI.RebuildStatus()
  local left = RB.tail - RB.head + 1
  if not RB.ticker or left <= 0 then return nil end
  return left
end




local partialTry = {}
local function retryPartial(key, card)
  local n = (partialTry[key] or 0) + 1
  if n > 3 then partialTry[key] = nil; HPI.RebuildQueue(key); return end
  partialTry[key] = n
  pcall(askNeed, card, 40)
  HPI.After(11, function()
    if partialTry[key] == n and HPI.OnCard then pcall(HPI.OnCard, key) end
  end)
end




function HPI.OnCard(key)
  local p = HPI.db and key and HPI.db.players[key]
  if type(p) ~= "table" or type(p.inspect) ~= "table" or not HPI.CanCompute() then return nil end
  if HPI.InternRow then pcall(HPI.InternRow, p) end
  local card = HPI.CardFor(p, HPI.CardOpts())
  if not card then return nil end
  if card.partial then retryPartial(key, card); return nil end
  partialTry[key] = nil
  local shared = p.src == "sync" or p.src == "self"
  if HPI.SnapMerge and HPI.SnapOf then pcall(HPI.SnapMerge, HPI.db, key, HPI.SnapOf(p, card, key)) end
  if HPI.OutfitMerge then pcall(HPI.OutfitMerge, HPI.db, key, p, card, HPI.Now()) end
  if HPI.GearSeenNote then pcall(HPI.GearSeenNote, HPI.db, key, p, card, p.inspect.t) end
  if HPI.GlanceForget then HPI.GlanceForget(key) end
  local broken = HPI.CardIntoRecords(p, card, HPI.RecIdx, HPI.db.records, HPI.Now(), key)
  local line
  if broken then
    line = announce(broken, card, { guid = HPI.RowId(p, key), name = HPI.FullName(p), level = p.level, shared = shared or nil,
      by = p.by, t = p.inspect.t })
  end
  if not shared then hook("SyncOnInspect", key) end
  if shared and HPI.PlatesStale then HPI.PlatesStale() end
  hook("BoardRefresh")
  return line
end



function HPI.SnapItems(snap)
  local out = {}
  local gear = type(snap) == "table" and HPI.GearDecode and HPI.GearDecode(snap.gear)
  if not gear then return out end
  local CI = C_Item or {}
  local getInfo = CI.GetItemInfo or GetItemInfo
  for slot, str in pairs(gear) do
    local rec = HPI.ReadItem(str, slot)
    if rec then
      local _, full = HPI.Safe(getInfo, str)
      if type(full) == "string" and full:find("|Hitem:", 1, true) then rec.link = full end
      out[slot] = rec
    end
  end
  return out
end


local function ownSnap(card)
  if not (HPI.SnapMerge and HPI.SnapOf and HPI.OwnKey and HPI.OwnRecord and HPI.SnapsInit) then return end
  local key = HPI.OwnKey()
  if not key then return end
  local snap = HPI.SnapOf(HPI.OwnRecord(), card, key)
  if not snap then return end
  local S = HPI.SnapsInit(HPI.db)
  HPI.SnapMine(HPI.db)[key] = true
  S.own = key
  local e = S.by[key]
  local prev = type(e) == "table" and (e.cur or (type(e.marks) == "table" and e.marks[#e.marks])) or nil
  local res = HPI.SnapMerge(HPI.db, key, snap)
  if HPI.SnapKeepSet and HPI.OwnWornCard then
    local okw, worn, rec = pcall(HPI.OwnWornCard)
    if okw and worn then pcall(HPI.SnapKeepSet, HPI.db, key, worn, rec) end
  end
  if not res then return end
  if not prev or prev.gear ~= snap.gear or prev.points ~= snap.points or prev.level ~= snap.level or prev.tal ~= snap.tal then
    hook("SyncOnOwn")
  end
  hook("BoardRefresh")
  return res
end



HPI.RACE_ID = { Human = 1, Orc = 2, Dwarf = 3, NightElf = 4, Scourge = 5, Tauren = 6, Gnome = 7, Troll = 8 }
local raceAsks = {}
function HPI.GuidRace(p)
  if type(p) ~= "table" then return nil end
  if type(p.race) == "string" and (p.sex == 2 or p.sex == 3) then return p.race, p.sex end
  if type(p.guid) ~= "string" then return nil end
  local _, _, _, race, sex = HPI.Safe(GetPlayerInfoByGUID, p.guid)
  race, sex = HPI.Plain(race, "string"), HPI.Plain(sex, "number")
  local ok = race ~= nil and race:match("^%a+$") ~= nil and (sex == 2 or sex == 3)
  raceAsks[#raceAsks + 1] = ok
  if #raceAsks > 20 then table.remove(raceAsks, 1) end
  local n = 0
  for _, v in ipairs(raceAsks) do if v then n = n + 1 end end
  if HPI.Probe then HPI.Probe("guidRace", (n > 0 and "yes" or "no") .. " (" .. n .. " of the last " .. #raceAsks .. ")", true) end
  if not ok then return nil end
  p.race, p.sex = race, sex
  return race, sex
end


function HPI.CheckOwnRecord()
  if not HPI.db or not HPI.CanCompute() or not HPI.OwnCard then return nil end


  if HPI.OwnGearSettled and not HPI.OwnGearSettled() then return nil end
  local card = HPI.OwnCard(true)
  local me = HPI.PlayerGUID()
  if not card or card.partial or not me then return nil end
  if not card.guessed and card.points then
    local b = HPI.LevelBand(card.lv) == 60 and HPI.RecIdx.spec[tostring(card.class) .. ":" .. tostring(card.spec)]
    local old = b and b.by[me]
    HPI.IndexPutLevel(HPI.RecIdx, card.class, card.spec, me, math.max(old or 0, HPI.ScoreRaw(card)), card.lv)
  end
  HPI.IndexClassPut(HPI.RecIdx, card.class, me)
  local name = HPI.OwnFullName() or HPI.Plain(HPI.Safe(UnitName, "player"), "string")
  local holder = { guid = me, name = name, self = true, level = HPI.Plain(HPI.Safe(UnitLevel, "player"), "number"),
    key = HPI.OwnKey and HPI.OwnKey() or nil }
  if HPI.OwnScoredGearCode then local okg, g = pcall(HPI.OwnScoredGearCode); if okg then holder.gear = g end end
  local broken = HPI.RecordCheck(HPI.db.records, card, holder, HPI.Now())
  pcall(ownSnap, card)
  local ownKey = HPI.OwnKey and HPI.OwnKey()
  if HPI.GearSeenNote and type(ownKey) == "string" then
    local rec = HPI.OwnRecord and HPI.OwnRecord()
    pcall(HPI.GearSeenNote, HPI.db, ownKey, rec, card, rec and rec.inspect and rec.inspect.t)
  end
  return announce(broken, card, holder)
end



do
  local clk = type(debugprofilestop) == "function" and debugprofilestop or nil
  local build = HPI.BuildCard
  if clk and type(build) == "function" and HPI.PerfAdd then
    HPI.BuildCard = function(...)
      local t0 = clk()
      local a, b, c = build(...)
      HPI.PerfAdd("sub:buildCard", clk() - t0)
      return a, b, c
    end
  end
end


local seedTicker
function HPI.StartSeed()
  if not (C_Timer and C_Timer.NewTicker) or seedTicker then return end
  if HPI.recState.seeding and HPI.seedState and HPI.seedState.db == HPI.db then return end
  HPI.seedState = HPI.SeedNew(HPI.db)
  HPI.recState.seeding = true
  local pace = {}
  HPI.seedPace = pace
  seedTicker = HPI.PerfTicker("Core:seed", HPI.SEED_EVERY, function()
    if HPI.Paced(pace) then return end
    local t0 = type(debugprofilestop) == "function" and debugprofilestop() or nil
    local opts = HPI.CardOpts()
    opts.idx = HPI.RecIdx
    opts.deferBoard = true
    opts.raceFor = HPI.GuidRace
    opts.reader = HPI.ReadCachedStats
    opts.clock = type(debugprofilestop) == "function" and debugprofilestop or nil
    local ok, done = pcall(HPI.SeedStep, HPI.seedState, opts)
    if t0 then HPI.Pace(pace, debugprofilestop() - t0) end
    if not ok or done then
      if seedTicker then seedTicker:Cancel() end
      seedTicker = nil
      local state, db, idx = HPI.seedState, HPI.db, HPI.RecIdx


      local work = coroutine.create(function()
        local function y() coroutine.yield() end
        if ok then
          if HPI.BoardListIntoIndex then HPI.BoardListIntoIndex(idx, y) end


          state.done, db.records.seeded = true, true
          y()
          if HPI.RecordsRevalue and HPI.RevalueCards and
            (not HPI.RecordsPassWanted or HPI.RecordsPassWanted(db)) then
            local cards = HPI.RevalueCards(db, y)

            y(); HPI.RecordsRevalue(db, cards, HPI.Now(), y)
            y(); if HPI.RecordsFill then HPI.RecordsFill(db, cards, HPI.Now(), HPI.PlayerGUID and HPI.PlayerGUID(), y) end
          end
          db.records.seeded = true
        end
        return true
      end)
      local function current() return HPI.seedState == state and HPI.db == db and HPI.RecIdx == idx end
      local launch, arm
      arm = HPI.PerfFn("Core:seedEnd", function()
        local entered = false
        HPI.Stagger("Core:seedEnd", { function()
          if entered or not current() then return end
          entered = true
          state.endJob = HPI.SliceRun("Core:seedEnd", function(y)
            while current() do
              local good, result = coroutine.resume(work)
              if not good then error(result) end
              if coroutine.status(work) == "dead" then return result end
              if y then y() end
            end
            return false
          end, function(result, job)
            if not current() then return end
            if result == nil and (HPI.OFF or job.cancelled) then
              return C_Timer.After(0.5, launch)
            end
            HPI.recState.seeding = false
            if not result then return end


            HPI.Stagger("Core:seedEnd", {
              function() if ok then pcall(HPI.CheckOwnRecord) end end,
              function() if ok then pcall(HPI.RebuildPartials, "login") end end,
              function()
                hook("BoardRefresh")
                hook("SheetRefresh")
                if HPI.PlateCardsChanged then HPI.PlateCardsChanged() end
              end,
              function() if HPI.PlatesRefresh then pcall(HPI.PlatesRefresh) end end,
            }, true)
          end)
          return state.endJob
        end }, true)


        C_Timer.After(0.5, function()
          if not entered and current() then entered = true; launch() end
        end)
      end)
      launch = HPI.TimerErrorGuard("Core:seedEnd", function()
        if not current() then return end
        if HPI.OFF or not HPI.CanCompute() then return C_Timer.After(0.5, launch) end
        return arm()
      end)


      C_Timer.After(HPI.STAGGER_GAP, launch)
    end
  end)
end






HPI.BADGE_SOON, HPI.BADGE_GAP = 2, 10
local badgeSoon = { pending = false, last = -1e9 }
function HPI.BadgeRefreshSoon()
  if badgeSoon.pending then return true end
  if not (C_Timer and C_Timer.After) then if HPI.UpdateBadge then pcall(HPI.UpdateBadge) end return false end
  local wait = math.max(HPI.BADGE_SOON, badgeSoon.last + HPI.BADGE_GAP - HPI.Clock())
  badgeSoon.pending = true
  HPI.PerfAfter("Core:badge", wait, function()
    badgeSoon.pending, badgeSoon.last = false, HPI.Clock()
    if HPI.UpdateBadge then pcall(HPI.UpdateBadge) end
  end)
  return true
end
local function targetIsKey(key)
  if type(key) ~= "string" then return true end
  local p = HPI.db and HPI.db.players and HPI.db.players[key]
  local g = HPI.Safe(UnitGUID, "target")
  if g == nil then return false end
  return type(p) ~= "table" or p.guid == nil or p.guid == g
end








local platesSeen = { gen = nil, cards = nil, stand = nil, pct = nil, at = -1e9, stale = false }
function HPI.PlatesStale() platesSeen.stale = true end
function HPI.PlatesPassDue()
  local now = HPI.Clock()
  local stand = HPI.PlateStandingMap and HPI.PlateStandingMap() or nil
  local pct = HPI.PctState and HPI.PctState.idx or nil
  local due = platesSeen.stale or platesSeen.gen ~= HPI.RECORDS_GEN or platesSeen.cards ~= HPI.PLATE_CARDS_GEN or
    platesSeen.stand ~= stand or platesSeen.pct ~= pct or now - platesSeen.at >= (HPI.PLATE_STAND_MIN or 30) or
    now < platesSeen.at
  if due then
    platesSeen.gen, platesSeen.cards, platesSeen.stand, platesSeen.pct = HPI.RECORDS_GEN, HPI.PLATE_CARDS_GEN, stand, pct
    platesSeen.at, platesSeen.stale = now, false
  end
  return due
end


local function showInspect(key, softDone)
  if HPI.UpdateBadge then
    if targetIsKey(key) then pcall(HPI.UpdateBadge) else HPI.BadgeRefreshSoon() end
  end

  if softDone then
  elseif HPI.PlateCardsChangedSoft then HPI.PlateCardsChangedSoft() elseif HPI.PlateCardsChanged then HPI.PlateCardsChanged() end


  if HPI.PlateRefreshKey then pcall(HPI.PlateRefreshKey, key) end
  if HPI.PlatesRefreshSoon then
    if HPI.PlatesPassDue() then pcall(HPI.PlatesRefreshSoon, 2) end
  elseif HPI.PlatesRefresh then pcall(HPI.PlatesRefresh) end
  if HPI.PointsPanelRefresh then pcall(HPI.PointsPanelRefresh, key) end
  if key and key == HPI.cardKey and HPI.RefreshCard then pcall(HPI.RefreshCard) end
end

function HPI:OnInspectData(key)
  if HPI.OnCard then pcall(HPI.OnCard, key) end



  if not (HPI.StaggerOn and HPI.StaggerOn()) or (HPI.Light and HPI.Light()) then return showInspect(key) end
  local soft = false
  HPI.Stagger("Core:show", {
    function() if HPI.PctIndex then return select(2, HPI.PctIndex(nil, true, true)) end end,
    function()
      if HPI.PlateCardsChangedSoft then HPI.PlateCardsChangedSoft(); soft = true end
      local st = HPI.db and HPI.db.settings
      if not (st and HPI.PlateStanding) or st.plateStats == "off" or (HPI.CityPaused and HPI.CityPaused()) then return end
      return select(2, HPI.PlateStanding(HPI.db.players, HPI.Now(), st.platePct, HPI.CanCompute and HPI.CanCompute(), true, true))
    end,
    function() if HPI.TitlesSync then HPI.TitlesSync(HPI.db, HPI.Now()) end end,
    function() showInspect(key, soft) end,
  }, true)
end

local handlers = {}

function handlers.ADDON_LOADED(name)
  if name ~= ADDON then return end
  HPI.InitDB()
  HPI.sessionStart = HPI.Now()
  if HPI.InternPassStart then pcall(HPI.InternPassStart) end
  pcall(HPI.Prune, HPI.Now())
  frame:UnregisterEvent("ADDON_LOADED")
end

function handlers.PLAYER_LOGIN()
  if not HPI.db then HPI.InitDB(); HPI.sessionStart = HPI.Now() end
  pcall(HPI.FinishNames)
  HPI.ResetQueue()
  HPI.RebuildBNet()
  HPI.HookTooltip()
  if hooksecurefunc and type(NotifyInspect) == "function" then
    hooksecurefunc("NotifyInspect", function() HPI.NoteNotify() end)
  end
  HPI.CreateBadge()
  if HPI.ToastInit then pcall(HPI.ToastInit) end
  hook("SyncInit")
  hook("GroupsStart")
  hook("VetInit")

  hook("RunsStart")
  hook("FCStart")
  HPI.After(15, probeWhenCalm)
  HPI.After(10, HPI.StartSeed)
  if HPI.NameFinderStart then pcall(HPI.NameFinderStart) end
  HPI.InspectWake()
  for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "GROUP_ROSTER_UPDATE",
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "INSPECT_READY", "INSPECT_HONOR_UPDATE", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED", "BN_FRIEND_INFO_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_MOUNT_DISPLAY_CHANGED" }) do
    pcall(frame.RegisterEvent, frame, e)
  end
end



HPI.SIGHT_HOLD, HPI.SIGHT_BATCH = 30, 6
local sightAt, sightN, sightQ, sightPending = {}, 0, {}, false
local function recentlySeen(guid)
  local now = HPI.Clock()
  local t = sightAt[guid]
  if t and now - t < HPI.SIGHT_HOLD then return true end
  if not t then
    sightN = sightN + 1
    if sightN > 2000 then sightAt, sightN = {}, 1 end
  end
  sightAt[guid] = now
  return false
end
local function sightFlush()
  sightPending = false
  local n = 0
  while sightQ[1] and n < HPI.SIGHT_BATCH do
    local e = table.remove(sightQ, 1)
    n = n + 1
    if HPI.Safe(UnitGUID, e[1]) == e[2] then
      local ok, p = pcall(HPI.Sight, e[1], "nameplate")
      if not (ok and p) then sightAt[e[2]] = nil end
    else sightAt[e[2]] = nil end
  end
  if sightQ[1] then sightPending = true; HPI.PerfAfter("Core:sight", 0.01, sightFlush) end
end
function HPI.SightQueued() return #sightQ end
function HPI.SightForget() sightAt, sightN, sightQ = {}, 0, {} end



function HPI.InspectWake(groupNow)
  if HPI.InspectGroupSweep then HPI.InspectGroupSweep(groupNow) end
  if HPI.ticker or not HPI.db or not (C_Timer and C_Timer.NewTicker) then return end
  HPI.ticker = HPI.PerfTicker("Core:inspect", TICK, function()
    local ok, err = pcall(HPI.InspectTick)
    if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "inspect queue", err) end
    if not ok and not HPI.tickErrorShown then
      HPI.tickErrorShown = true
      HPI.Print("inspect queue error (shown once): " .. tostring(err))
    end
    local iok, idle = pcall(HPI.InspectIdle)
    if not iok and HPI.CaptureError then pcall(HPI.CaptureError, "inspect idle", idle) end
    if iok and idle and HPI.ticker then
      pcall(HPI.ticker.Cancel, HPI.ticker)
      HPI.ticker = nil
    end
  end)
end

function handlers.PLAYER_TARGET_CHANGED()
  HPI.Sight("target", "target")
  if HPI.db.settings.autoInspectTarget then HPI.Enqueue("target", 1) end
  HPI.UpdateBadge()
end


local reinspectAt = {}
local function reinspectPartial()
  if not HPI.CanCompute() then return end
  local guid = HPI.Plain(HPI.Safe(UnitGUID, "mouseover"), "string")
  local key = guid and HPI.KeyForGUID(guid)
  local p = key and HPI.db.players[key]
  if not p or type(p.inspect) ~= "table" then return end
  local card = HPI.CardFor(p, HPI.CardOpts())
  if not (card and card.partial) then return end
  local now = HPI.Clock()
  if reinspectAt[guid] and now - reinspectAt[guid] < 60 then return end
  reinspectAt[guid] = now
  HPI.Enqueue("mouseover", 0)
end

function handlers.UPDATE_MOUSEOVER_UNIT()
  HPI.Sight("mouseover", "mouseover")
  HPI.OnMouseover()
  pcall(reinspectPartial)
end

function handlers.NAME_PLATE_UNIT_ADDED(unit)
  if type(unit) ~= "string" or HPI.IsSecret(unit) then
    if HPI.FindUnitFresh then HPI.FindUnitFresh() end
    return
  end
  local g = HPI.Safe(UnitGUID, unit)
  if HPI.FindUnitFresh then HPI.FindUnitFresh(type(g) == "string" and g or nil) end
  if type(g) ~= "string" or HPI.IsSecret(g) or g:sub(1, 7) ~= "Player-" then return end
  if recentlySeen(g) then return end
  if not (C_Timer and C_Timer.After) then HPI.Sight(unit, "nameplate"); return end
  sightQ[#sightQ + 1] = { unit, g }
  if not sightPending then sightPending = true; HPI.PerfAfter("Core:sight", 0, sightFlush) end
end

function handlers.GROUP_ROSTER_UPDATE()
  if HPI.FindUnitFresh then HPI.FindUnitFresh() end
  for i = 1, 4 do if HPI.Safe(UnitExists, "party" .. i) then HPI.Sight("party" .. i, "party") end end
  for i = 1, 40 do if HPI.Safe(UnitExists, "raid" .. i) then HPI.Sight("raid" .. i, "raid") end end
  HPI.OnGroupRoster()
end

local function chat(how, ...)
  local guid = select(12, ...)
  if type(guid) == "string" and not HPI.IsSecret(guid) and not recentlySeen(guid) then HPI.SightGUID(guid, how) end
end
function handlers.CHAT_MSG_SAY(...) chat("say", ...) end
function handlers.CHAT_MSG_YELL(...) chat("yell", ...) end

function handlers.INSPECT_READY(guid) HPI.OnInspectReady(guid) end
function handlers.INSPECT_HONOR_UPDATE() HPI.OnInspectHonor() end
function handlers.PLAYER_REGEN_DISABLED() HPI.OnCombatStart() end
function handlers.PLAYER_REGEN_ENABLED()
  HPI.BNetRebuildIfDirty()
  HPI.InspectWake(true)
  if HPI.probePending then HPI.probePending = nil; pcall(HPI.RunEnchantProbe) end
end
function handlers.BN_FRIEND_INFO_CHANGED() HPI.BNetChanged() end




HPI.OWN_SETTLE = 3
local ownCheckGen = 0
function handlers.PLAYER_EQUIPMENT_CHANGED()
  HPI.ownGearChangedAt = HPI.Clock and HPI.Clock() or nil
  if HPI.recState.seeding or not (HPI.db.records and HPI.db.records.seeded) then return end
  ownCheckGen = ownCheckGen + 1
  local gen = ownCheckGen
  HPI.After(HPI.OWN_SETTLE, function() if gen == ownCheckGen then pcall(HPI.CheckOwnRecord) end end)
end

function handlers.PLAYER_MOUNT_DISPLAY_CHANGED()
  if HPI.recState.seeding or not (HPI.db.records and HPI.db.records.seeded) then return end
  ownCheckGen = ownCheckGen + 1
  local gen = ownCheckGen
  HPI.After(HPI.OWN_SETTLE, function() if gen == ownCheckGen then pcall(HPI.CheckOwnRecord) end end)
end

HPI.PerfFrame(frame, "Core")
frame:SetScript("OnEvent", function(_, event, ...)
  local h = handlers[event]
  if not h then return end
  local ok, err = pcall(h, ...)
  if not ok and HPI.CaptureError then pcall(HPI.CaptureError, event, err) end
  if not ok and not HPI.eventErrorShown then
    HPI.eventErrorShown = true
    HPI.Print(event .. " error (shown once): " .. tostring(err))
  end
end)

function handlers.PLAYER_LOGOUT()
  if HPI.db and HPI.SnapCompact then HPI.SnapCompact(HPI.db) end
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_LOGOUT")

SLASH_CHASESCORE1 = "/pi"
SLASH_CHASESCORE2 = "/cs"
SLASH_CHASESCORE3 = "/rs"
SlashCmdList.CHASESCORE = function(msg)
  local ok, err = pcall(HPI.Slash, msg)
  if not ok then
    if HPI.CaptureError then pcall(HPI.CaptureError, "command", err) end
    HPI.Print("command error: " .. tostring(err))
  end
end
