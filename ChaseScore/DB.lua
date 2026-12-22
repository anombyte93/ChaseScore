
local ADDON, HPI = ...

HPI.SCHEMA = 3
HPI.DEFAULTS = {
  settings = {
    tooltip = true, badge = true, badgeX = 0, badgeY = 0,
    autoInspectTarget = true, autoInspectMouseover = true, autoInspectGroup = true,
    backgroundScan = true, scanInRestArea = true,
    minGap = 2.0, freshFor = 1800, seenGap = 600, maxPlayers = 5000, pvpCeiling = false,
    cdOn = true, cdFriendly = false, cdSize = 16,
    plates = true, platesY = 8,
    recordSound = true,


    recordLowLevel = false,
    tooltipMode = "short",
    sync = true, syncShare = true,
    ratePopup = true,
    hubServe = false, hubUse = true, hubTrusted = {}, hubDailyQuota = 300,
    recordPopup = true,

    syncFriends = true, vetAsk = true, vetAnswer = true, vetOffer = true,



    plateStats = "records", plateRank = true,


    platePct = 1,

    syncRecords = "popup", syncRecordsMine = true,
    region = "us",
  },
  board = {},
  flags = { talents = "auto", honor = "auto", recentAllies = "auto", achievements = "off" },
}

HPI.SETTING_SPEC = {
  tooltip = { kind = "bool" }, badge = { kind = "bool" },
  badgeX = { kind = "num", min = -2000, max = 2000, step = 5 }, badgeY = { kind = "num", min = -2000, max = 2000, step = 5 },
  autoInspectTarget = { kind = "bool" }, autoInspectMouseover = { kind = "bool" }, autoInspectGroup = { kind = "bool" },
  backgroundScan = { kind = "bool" }, scanInRestArea = { kind = "bool" },
  minGap = { kind = "num", min = 1.5, max = 10, step = 0.5 },
  freshFor = { kind = "num", min = 60, max = 86400, step = 300 },
  seenGap = { kind = "num", min = 60, max = 86400, step = 60 },
  maxPlayers = { kind = "num", min = 100, max = 50000, step = 500 },
  pvpCeiling = { kind = "bool" },
  cdOn = { kind = "bool" }, cdFriendly = { kind = "bool" }, cdSize = { kind = "num", min = 10, max = 40, step = 2 },
  plates = { kind = "bool" }, platesY = { kind = "num", min = -40, max = 80, step = 2 },
  recordSound = { kind = "bool" }, recordLowLevel = { kind = "bool" },
  ratePopup = { kind = "bool" }, recordPopup = { kind = "bool" }, sync = { kind = "bool" }, syncShare = { kind = "bool" },
  syncFriends = { kind = "bool" }, vetAsk = { kind = "bool" }, vetAnswer = { kind = "bool" }, vetOffer = { kind = "bool" },

  plateRank = { kind = "bool" }, plateStats = { kind = "choice", values = { "records", "all", "off" } },
  platePct = { kind = "num", min = 1, max = 10, step = 1 },
  syncRecords = { kind = "choice", values = { "off", "line", "popup", "sound" } }, syncRecordsMine = { kind = "bool" },

  region = { kind = "choice", values = { "us", "eu", "kr", "tw" } },
}
HPI.SETTING_ORDER = { "tooltip", "badge", "autoInspectTarget", "autoInspectMouseover", "autoInspectGroup",
  "backgroundScan", "scanInRestArea", "pvpCeiling", "cdOn", "cdFriendly", "plates", "plateRank", "recordSound", "recordLowLevel", "recordPopup", "ratePopup", "sync", "syncShare", "syncFriends", "vetAsk", "vetAnswer", "vetOffer", "minGap", "freshFor", "seenGap",
  "maxPlayers", "badgeX", "badgeY", "cdSize", "platesY", "plateStats", "platePct", "syncRecords", "syncRecordsMine", "region" }
HPI.FLAG_NAMES = { "talents", "honor", "recentAllies", "achievements" }
HPI.PROBE_NAMES = { "talentsOnInspect", "honorWithoutTab", "enemyInspect", "levelSecretOnPlate", "recentAlliesBeforeTab",
  "dropAtGap", "cdCastSpellId", "cdLossSpellId",

  "guidRace", "modelUnit", "modelCustomRace", "modelDisplayInfo", "modelOwnDressed", "sheetModelStep",

  "honorShape", "guildShape",


  "bnSend", "bnHear", "meterApi", "meterSessions", "meterSources", "meterSecret", "meterDeath", "encounterEnd",
  "groupRuns", "vetMenu", "linkClick", "chatSenderForm",


  "cardStrip",

  "plateRankLive" }

local function fill(dst, src)
  for k, v in pairs(src) do
    if type(v) == "table" then
      if type(dst[k]) ~= "table" then dst[k] = {} end
      fill(dst[k], v)
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
end


function HPI.InitDB()
  local db = ChaseScoreDB
  if type(db) ~= "table" then db = {} end
  fill(db, HPI.DEFAULTS)
  if type(db.flagState) ~= "table" then db.flagState = {} end
  for _, f in ipairs(HPI.FLAG_NAMES) do
    if type(db.flagState[f]) ~= "table" then db.flagState[f] = {} end
    db.flagState[f].misses = 0
  end
  if type(db.probes) ~= "table" then db.probes = {} end
  if type(db.players) ~= "table" then db.players = {} end
  if HPI.SaveExpand then HPI.SaveExpand(db) end
  if type(db.errors) ~= "table" then db.errors = {} end
  while #db.errors > 10 do table.remove(db.errors, 1) end
  if type(db.feedback) ~= "table" then db.feedback = {} end
  while #db.feedback > 20 do table.remove(db.feedback, 1) end
  if type(db.schema) ~= "number" or db.schema < HPI.SCHEMA then db.schema = HPI.SCHEMA end

  if type(db.migrated) ~= "table" then db.migrated = {} end
  if not db.migrated.bgScan then
    db.settings.backgroundScan, db.settings.scanInRestArea = true, true
    db.migrated.bgScan = true
  end
  if type(db.outfits) ~= "table" then db.outfits = {} end
  if HPI.SnapsInit then HPI.SnapsInit(db) end

  if db.settings.tooltipMode ~= "short" and db.settings.tooltipMode ~= "full" then db.settings.tooltipMode = "short" end
  if HPI.WeightsMineInit then HPI.WeightsMineInit(db) end
  if HPI.RecordsInit then HPI.RecordsInit(db, HPI.WEIGHTS_VERSION) end


  if HPI.RecordsSeedInto then HPI.RecordsSeedInto(db.records, HPI.Now and HPI.Now() or nil) end
  if HPI.GroupsInit then HPI.GroupsInit(db) end
  if HPI.VotesInit then HPI.VotesInit(db) end
  ChaseScoreDB = db
  HPI.db = db
  HPI.byGUID = {}
  for key, p in pairs(db.players) do
    if type(p) ~= "table" then db.players[key] = nil
    else
      if type(p.seen) ~= "table" then p.seen = {} end
      if type(p.rel) ~= "table" then p.rel = {} end
      if type(p.guid) == "string" then HPI.byGUID[p.guid] = key end
    end
  end

  if not db.migrated.names then
    local real = HPI.RealRealm()
    if real then HPI.MigrateNames(db, real); db.migrated.names = true else HPI.namesPending = true end
  end
  return db
end




function HPI.MigrateNames(db, real)
  if type(db) ~= "table" or type(db.players) ~= "table" then return 0 end
  local n, byG = 0, {}
  for key, p in pairs(db.players) do
    if type(p) == "table" then
      if p.sur == nil and type(p.realm) == "string" and p.realm ~= "" and p.realm ~= real then
        p.sur, p.realm = p.realm, real
        n = n + 1
      end
      if type(p.guid) == "string" then byG[p.guid] = key end
    end
  end
  local function fix(R)
    if type(R) ~= "table" or type(R.guid) ~= "string" then return end
    local p = db.players[R.guid] or (byG[R.guid] and db.players[byG[R.guid]])
    local full = type(p) == "table" and HPI.FullName(p)
    if full then R.name = full end
  end
  local r = db.records
  if type(r) == "table" then
    for _, e in pairs(type(r.spec) == "table" and r.spec or {}) do
      if type(e) == "table" then fix(e.points); fix(e.ilvl) end
    end
    for _, c in pairs(type(r.class) == "table" and r.class or {}) do
      if type(c) == "table" then for _, R in pairs(c) do fix(R) end end
    end
  end
  return n
end


function HPI.FinishNames()
  local db = HPI.db
  if not db then return end
  if not db.migrated.names then
    HPI.MigrateNames(db, HPI.RealRealm())
    db.migrated.names = true
  end
  HPI.namesPending = nil
  local me, full = HPI.PlayerGUID(), HPI.OwnFullName()
  local r = db.records
  if not (me and full and type(r) == "table") then return end
  local function fix(R) if type(R) == "table" and R.guid == me then R.name = full end end
  for _, e in pairs(type(r.spec) == "table" and r.spec or {}) do if type(e) == "table" then fix(e.points); fix(e.ilvl) end end
  for _, c in pairs(type(r.class) == "table" and r.class or {}) do
    if type(c) == "table" then for _, R in pairs(c) do fix(R) end end
  end
end

function HPI.GetPlayer(key) return HPI.db and key and HPI.db.players[key] end
function HPI.KeyForGUID(guid) return HPI.byGUID and guid and HPI.byGUID[guid] end


function HPI.Touch(id)
  if not HPI.db or type(id) ~= "table" or not id.key or not id.guid then return nil end
  if id.guid == HPI.PlayerGUID() then return nil end
  local now = HPI.Now()
  local p = HPI.db.players[id.key]
  if not p then
    p = { name = id.name, sur = id.sur, realm = id.realm, first = now, last = now, count = 0, seen = {}, rel = {}, note = "" }
    HPI.db.players[id.key] = p
  end
  if id.sur then p.sur = id.sur end
  if id.realm then p.realm = id.realm end
  p.guid = id.guid
  HPI.byGUID[id.guid] = id.key
  if id.class then p.class = id.class end
  if type(id.level) == "number" and id.level > 0 then p.level = id.level end
  if id.faction then p.faction = id.faction end
  if id.guild then p.guild, p.guildRank = id.guild, id.guildRank end
  if id.race then p.race = id.race end
  if id.sex then p.sex = id.sex end

  if HPI.CurrentLayer then
    local L = HPI.CurrentLayer()
    if L then
      if type(p.layer) ~= "table" then p.layer = {} end
      p.layer.id, p.layer.t = L.id, now
    end
  end
  return p, id.key
end

local function protected(p)
  if type(p.note) == "string" and p.note ~= "" then return true end
  if p.rating then return true end
  for _, v in pairs(p.rel or {}) do if v then return true end end
  return false
end



function HPI.Prune(now)
  local db = HPI.db
  if not db then return 0 end
  now = now or HPI.Now()
  local dropped = 0
  local rows = {}
  for key, p in pairs(db.players) do
    if p.inspect and (now - (p.inspect.t or 0)) > 30 * 86400 then p.inspect = nil; p.pts = nil end
    if p.verdict and (now - (p.verdict.t or 0)) > 30 * 86400 then p.verdict = nil end
    if not protected(p) and (now - (p.last or 0)) > 90 * 86400 then
      db.players[key] = nil; dropped = dropped + 1
    else
      rows[#rows + 1] = { key = key, last = p.last or 0, keep = protected(p) }
    end
  end
  local max = tonumber(db.settings.maxPlayers) or 5000
  if #rows > max then
    table.sort(rows, function(a, b) return a.last < b.last end)
    local over = #rows - max
    for _, r in ipairs(rows) do
      if over <= 0 then break end
      if not r.keep then db.players[r.key] = nil; dropped = dropped + 1; over = over - 1 end
    end
  end
  if dropped > 0 then
    HPI.byGUID = {}
    for key, p in pairs(db.players) do if p.guid then HPI.byGUID[p.guid] = key end end
  end
  if HPI.SnapPrune then pcall(HPI.SnapPrune, db) end
  if HPI.OutfitPrune then pcall(HPI.OutfitPrune, db) end
  return dropped
end



function HPI.FindPlayer(text)
  if not HPI.db or type(text) ~= "string" or text == "" then return nil, "no name" end
  local want = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
  if want == "" then return nil, "no name" end
  local full, first = {}, {}
  for key, p in pairs(HPI.db.players) do
    if key:lower() == want then return key end
    if type(p) == "table" then
      local f = HPI.FullName(p)
      local spaced = HPI.FullName(p, " ")
      if (f and f:lower() == want) or (spaced and spaced:lower() == want) then full[#full + 1] = key
      elseif type(p.name) == "string" and p.name:lower() == want then first[#first + 1] = key end
    end
  end
  if #full == 1 then return full[1] end
  if #full > 1 then return nil, "more than one player named " .. text .. ": add -Realm" end
  if #first == 1 then return first[1] end
  if #first > 1 then return nil, "more than one player named " .. text .. ": add the surname" end
  return nil, "not stored"
end
