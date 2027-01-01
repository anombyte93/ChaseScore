


















local ADDON, HPI = ...



HPI.KEEP_INSPECTED, HPI.KEEP_SEEN, HPI.KEEP_MIN, HPI.KEEP_MAX = 1200, 1500, 100, 20000
HPI.ITEM_DICT_V = 1
HPI.SAVE_SNAP_MARKS, HPI.SAVE_OUTFITS, HPI.SAVE_LOOK_DAYS, HPI.PACK_V = 4, 1, 30, 1
HPI.SAVE_LOOK_ITEMS = 40
HPI.SAVE_BUDGET = { stripped = 0, dropped = 0, recs = 0, slots = 0, stat = 0, expanded = 0, lost = 0 }
local B = HPI.SAVE_BUDGET


HPI.KEEP_INSPECTED_LIGHT, HPI.KEEP_SEEN_LIGHT = 1200, 1500
local function light()
  if not HPI.Light then return false end
  local ok, on = pcall(HPI.Light)
  return ok and on == true
end
function HPI.KeepInspected(db)
  db = db or HPI.db
  local v = type(db) == "table" and type(db.settings) == "table" and tonumber(db.settings.keepInspected) or nil
  if not v or v ~= v then return light() and HPI.KEEP_INSPECTED_LIGHT or HPI.KEEP_INSPECTED end
  return math.max(HPI.KEEP_MIN, math.min(HPI.KEEP_MAX, math.floor(v)))
end
function HPI.KeepSeen() return light() and HPI.KEEP_SEEN_LIGHT or HPI.KEEP_SEEN end
function HPI.PlayersKeptSet(db)
  db = db or HPI.db
  local s = type(db) == "table" and type(db.settings) == "table" and db.settings or nil
  local v = s and tonumber(s.maxPlayers) or nil
  local d = HPI.DEFAULTS and HPI.DEFAULTS.settings and tonumber(HPI.DEFAULTS.settings.maxPlayers) or nil
  if not v or v ~= v or v == d then return nil end
  return math.floor(v)
end
function HPI.PublicKeepInspected(db)
  local n, set = HPI.KeepInspected(db), HPI.PlayersKeptSet(db)
  if set and set > n then n = set end
  return n
end
function HPI.PublicKeepSeen(db, full)
  local n, set = HPI.KeepSeen(), HPI.PlayersKeptSet(db)
  if set and set - (full or 0) > n then n = set - (full or 0) end
  return n
end
function HPI.SaveTrimTell(db)
  db = db or HPI.db
  if type(db) ~= "table" or db.saveTrimTold or type(db.saveTrimNote) ~= "number" then return false end
  local n = HPI.Thousands and HPI.Thousands(db.saveTrimNote) or tostring(db.saveTrimNote)
  HPI.Print("trimmed its saved players to the " .. n .. " most recent to load faster. " ..
    (HPI.BRAND_SLASH or "/cs") .. " keep <number> changes that.")
  db.saveTrimTold, db.saveTrimNote = true, nil
  return true
end




local function packSites(db, visit)
  for _, p in pairs(type(db.players) == "table" and db.players or {}) do
    if type(p) == "table" then
      local v = p.verdict
      if type(v) == "table" and type(v.cats) == "table" then for k in pairs(v.cats) do visit("vc", v.cats, k) end end
      local c = p.pts
      if type(c) == "table" then
        if type(c.onUse) == "table" then for k in pairs(c.onUse) do visit("ou", c.onUse, k) end end
        visit("ed", c, "ed")
      end
      if type(p.inspect) == "table" then visit("pr", p.inspect, "present") end
    end
  end
  for _, g in pairs(type(db.gearSeen) == "table" and db.gearSeen or {}) do
    if type(g) == "table" and type(g.items) == "table" then
      for _, it in pairs(g.items) do if type(it) == "table" then visit("sp", it, "sp") end end
    end
  end
end

local function canon(v, depth)
  local t = type(v)
  if t == "string" then return string.format("%q", v) end
  if t == "number" or t == "boolean" then return t:sub(1, 1) .. tostring(v) end
  if t ~= "table" or depth > 6 then return nil end
  local ks = {}
  for k in pairs(v) do
    local tk = type(k)
    if tk ~= "string" and tk ~= "number" then return nil end
    ks[#ks + 1] = k
  end
  table.sort(ks, function(a, b)
    if type(a) ~= type(b) then return type(a) < type(b) end
    return a < b
  end)
  local o = {}
  for i, k in ipairs(ks) do
    local c = canon(v[k], depth + 1)
    if not c then return nil end
    o[i] = (type(k) == "number" and "#" or "") .. tostring(k) .. "=" .. c
  end
  return "{" .. table.concat(o, ",") .. "}"
end
local function copy(v)
  if type(v) ~= "table" then return v end
  local c = {}
  for k, x in pairs(v) do c[k] = copy(x) end
  return c
end
function HPI.SavePack(db)
  if type(db) ~= "table" then return 0 end
  local dict, idx, n = { v = HPI.PACK_V }, {}, 0
  db.packDict = dict
  packSites(db, function(kind, t, k)
    local x = t[k]
    if type(x) ~= "table" then return end
    local sig = canon(x, 0)
    if not sig then return end
    local list = dict[kind]
    if not list then list = {}; dict[kind] = list; idx[kind] = {} end
    local i = idx[kind][sig]
    if not i then i = #list + 1; list[i] = x; idx[kind][sig] = i end
    t[k] = i
    n = n + 1
  end)
  B.packed = n
  return n
end

local function unpackRepeats(db)
  local pd = db.packDict
  db.packDict = nil
  local n = 0
  packSites(db, function(kind, t, k)
    local x = t[k]
    if type(x) == "number" then
      local list = type(pd) == "table" and pd[kind]
      local r = type(list) == "table" and list[x]
      if type(r) == "table" then t[k] = copy(r); n = n + 1 else t[k] = nil; B.lost = B.lost + 1 end
    end
  end)
  B.unpacked = n
end




local GS_FIELDS = { s = true, b = true, f = true, t = true, n = true, sp = true }
local function gsLine(it)
  for k, v in pairs(it) do
    if not GS_FIELDS[k] then return nil end
    if k == "sp" then if type(v) ~= "table" then return nil end
    elseif k == "b" then if type(v) ~= "string" or v:find("[%^\n\r]") then return nil end
    elseif type(v) ~= "number" or v ~= math.floor(v) then return nil end
  end
  local sp = {}
  for spec, looks in pairs(it.sp or {}) do
    if type(spec) ~= "string" or spec:find("[%^:,]") or type(looks) ~= "number" or looks ~= math.floor(looks) then return nil end
    sp[#sp + 1] = spec .. ":" .. looks
  end
  table.sort(sp)
  local function n(v) return v == nil and "" or string.format("%d", v) end
  return n(it.s) .. "^" .. n(it.f) .. "^" .. n(it.t) .. "^" .. n(it.n) .. "^" .. (it.b or "") .. "^" .. table.concat(sp, ","),
    it.sp ~= nil
end
local function gsItem(line)
  local s, f, t, n, b, sp = line:match("^(%-?%d*)%^(%-?%d*)%^(%-?%d*)%^(%-?%d*)%^([^%^]*)%^(.*)$")
  if not s then return nil end
  local it = { s = tonumber(s), f = tonumber(f), t = tonumber(t), n = tonumber(n), b = b ~= "" and b or nil }
  if sp ~= "" then
    it.sp = {}
    for spec, looks in sp:gmatch("([^:,]+):(%-?%d+)") do it.sp[spec] = tonumber(looks) end
  end
  return it
end
HPI.GearSeenLine, HPI.GearSeenItemOf = gsLine, gsItem
function HPI.SaveGearPack(db)
  local n = 0
  for _, g in pairs(type(db) == "table" and type(db.gearSeen) == "table" and db.gearSeen or {}) do
    if type(g) == "table" and type(g.items) == "table" then
      for ik, it in pairs(g.items) do
        if type(it) == "table" then
          local line, hadSp = gsLine(it)

          if line and not (hadSp and next(it.sp) == nil) then g.items[ik] = line; n = n + 1 end
        end
      end
    end
  end
  B.gearLines = n
  return n
end
local function gearUnpack(db)
  for _, g in pairs(type(db.gearSeen) == "table" and db.gearSeen or {}) do
    if type(g) == "table" and type(g.items) == "table" then
      for ik, it in pairs(g.items) do
        if type(it) == "string" then
          local r = gsItem(it)
          if r then g.items[ik] = r else g.items[ik] = nil; B.lost = B.lost + 1 end
        end
      end
    end
  end
end


function HPI.SaveExpand(db)
  if type(db) ~= "table" then return 0 end
  pcall(gearUnpack, db)
  pcall(unpackRepeats, db)
  local d = db.itemDict
  db.itemDict = nil
  local recs = type(d) == "table" and type(d.recs) == "table" and d.recs or {}
  local n = 0
  for _, p in pairs(type(db.players) == "table" and db.players or {}) do
    local items = type(p) == "table" and type(p.inspect) == "table" and p.inspect.items
    if type(items) == "table" then
      for slot, it in pairs(items) do
        if type(it) == "number" then
          local r = recs[it]
          if type(r) == "table" then items[slot] = r; n = n + 1 else items[slot] = nil; B.lost = B.lost + 1 end
        end
      end
    end
  end
  B.expanded = n
  return n
end



function HPI.SaveCompact(db)
  if type(db) ~= "table" or type(db.players) ~= "table" then return 0 end
  local recs, idx, slots = {}, {}, 0
  db.itemDict = { v = HPI.ITEM_DICT_V, recs = recs }
  local intern = HPI.ItemIntern
  for _, p in pairs(db.players) do
    local items = type(p) == "table" and type(p.inspect) == "table" and p.inspect.items
    if type(items) == "table" then
      for slot, it in pairs(items) do
        if type(it) == "table" then
          local c = it
          if intern then local ok, r = pcall(intern, it); if ok and type(r) == "table" then c = r end end
          local i = idx[c]
          if not i then i = #recs + 1; recs[i] = c; idx[c] = i end
          items[slot] = i
          slots = slots + 1
        end
      end
    end
  end
  B.recs, B.slots = #recs, slots
  return #recs
end





local function protectedRow(p)
  if type(p.note) == "string" and p.note ~= "" then return true end
  if p.rating then return true end
  for k, v in pairs(type(p.rel) == "table" and p.rel or {}) do if v and k ~= "grouped" then return true end end
  return false
end
local function groupedOnly(p)
  return type(p.rel) == "table" and p.rel.grouped and true or false
end

local function holders(db, out)
  local seen = {}
  local function walk(t, depth)
    if type(t) ~= "table" or depth > 6 or seen[t] then return end
    seen[t] = true
    if type(t.key) == "string" and t.v ~= nil then out[t.key] = true end
    for k, v in pairs(t) do if k ~= "log" and type(v) == "table" then walk(v, depth + 1) end end
  end
  walk(db.records, 0)
end
local myGuild
local function readGuild()
  local g = HPI.Plain and HPI.Plain(HPI.Safe(GetGuildInfo, "player"), "string") or nil
  if g and g ~= "" then myGuild = g end
  return myGuild
end
local function ownKeys(db, out)
  if type(db.snaps) == "table" and type(db.snaps.own) == "string" then out[db.snaps.own] = true end
  for k in pairs(HPI.SnapMine and HPI.SnapMine(db) or {}) do out[k] = true end
  if HPI.OwnKeys then
    local ok, keys = pcall(HPI.OwnKeys)
    for _, k in ipairs(ok and type(keys) == "table" and keys or {}) do out[k] = true end
  end
  if HPI.OwnKey then local ok, k = pcall(HPI.OwnKey); if ok and type(k) == "string" then out[k] = true end end
end
local function mine(key)
  if not HPI.MyCharName then return false end
  local ok, r = pcall(HPI.MyCharName, key)
  return ok and r ~= nil
end
local function newest(a, b)
  if a.t ~= b.t then return a.t > b.t end
  return a.key < b.key
end


function HPI.SaveBudget(db)
  if type(db) ~= "table" or type(db.players) ~= "table" then return 0, 0 end
  local keep = {}
  holders(db, keep)
  ownKeys(db, keep)
  local guild = readGuild()
  local insp, seen = {}, {}
  for key, p in pairs(db.players) do
    if type(p) == "table" then
      local fixed = keep[key] or (guild ~= nil and p.guild == guild) or protectedRow(p) or mine(key)
      if not fixed then
        local it = type(p.inspect) == "table" and tonumber(p.inspect.t) or 0
        local e = { key = key, t = math.max(tonumber(p.last) or 0, it), row = groupedOnly(p) }
        if type(p.inspect) == "table" or type(p.pts) == "table" then insp[#insp + 1] = e else seen[#seen + 1] = e end
      end
    end
  end
  table.sort(insp, newest)
  local stripped, dropped = 0, 0
  local keepIns = HPI.PublicKeepInspected(db)
  for i = keepIns + 1, #insp do
    local key = insp[i].key
    local p = db.players[key]
    p.inspect, p.pts, p.verdict = nil, nil, nil
    if type(db.gearSeen) == "table" then db.gearSeen[key] = nil end
    if type(db.outfits) == "table" then db.outfits[key] = nil end
    if type(db.snaps) == "table" and type(db.snaps.by) == "table" then db.snaps.by[key] = nil end
    stripped = stripped + 1
    seen[#seen + 1] = insp[i]
  end
  table.sort(seen, newest)
  local kept, keepSeen = 0, HPI.PublicKeepSeen(db, #insp - stripped)
  for i = 1, #seen do
    if not seen[i].row then
      kept = kept + 1
      if kept > keepSeen then db.players[seen[i].key] = nil; dropped = dropped + 1 end
    end
  end
  if dropped > 0 then
    if HPI.SnapPrune then pcall(HPI.SnapPrune, db) end
    if HPI.OutfitPrune then pcall(HPI.OutfitPrune, db) end
    if HPI.GearSeenPrune then pcall(HPI.GearSeenPrune, db) end
  end
  B.stripped, B.dropped = stripped, dropped
  if (stripped > 0 or dropped > 0) and not db.saveTrimTold then db.saveTrimNote = keepIns end
  return stripped, dropped
end


function HPI.SaveTrimHistory(db, now)
  if type(db) ~= "table" then return 0 end
  now = now or (HPI.Now and HPI.Now()) or 0
  local own = {}
  ownKeys(db, own)
  local function isOwn(key) return own[key] or mine(key) end
  local n = 0
  local by = type(db.snaps) == "table" and db.snaps.by
  for key, s in pairs(type(by) == "table" and by or {}) do
    local m = type(s) == "table" and s.marks
    if type(m) == "table" and #m > HPI.SAVE_SNAP_MARKS and not isOwn(key) then
      while #m > HPI.SAVE_SNAP_MARKS do table.remove(m, 1); n = n + 1 end
    end
  end
  for key, list in pairs(type(db.outfits) == "table" and db.outfits or {}) do
    if type(list) == "table" and #list > HPI.SAVE_OUTFITS and not isOwn(key) then
      local order = {}
      for i, o in ipairs(list) do order[#order + 1] = { i = i, last = type(o) == "table" and tonumber(o.last) or 0 } end
      table.sort(order, function(a, b) if a.last ~= b.last then return a.last > b.last end return a.i < b.i end)
      local keepI = {}
      for j = 1, HPI.SAVE_OUTFITS do keepI[order[j].i] = true end
      local kept = {}
      for i, o in ipairs(list) do if keepI[i] then kept[#kept + 1] = o else n = n + 1 end end
      db.outfits[key] = kept
    end
  end
  local cut = now - HPI.SAVE_LOOK_DAYS * 86400
  for key, g in pairs(type(db.gearSeen) == "table" and db.gearSeen or {}) do
    if type(g) == "table" and type(g.items) == "table" and not isOwn(key) then
      for ik, it in pairs(g.items) do
        if type(it) == "table" and tonumber(it.t) and it.t < cut then g.items[ik] = nil; n = n + 1 end
      end
      local list = {}
      for ik, it in pairs(g.items) do list[#list + 1] = { k = ik, t = type(it) == "table" and tonumber(it.t) or 0 } end
      if #list > HPI.SAVE_LOOK_ITEMS then
        table.sort(list, function(a, b) if a.t ~= b.t then return a.t > b.t end return tostring(a.k) < tostring(b.k) end)
        for i = HPI.SAVE_LOOK_ITEMS + 1, #list do g.items[list[i].k] = nil; n = n + 1 end
      end
    end
  end
  B.history = n
  return n
end


function HPI.StatStoreTrim(db)
  local s = type(db) == "table" and db.statStore
  if type(s) ~= "table" or type(s.by) ~= "table" or not HPI.StatStoreKey then return 0 end
  local worn = {}
  for _, p in pairs(type(db.players) == "table" and db.players or {}) do
    local items = type(p) == "table" and type(p.inspect) == "table" and p.inspect.items
    if type(items) == "table" then
      for _, it in pairs(items) do
        local k = type(it) == "table" and HPI.StatStoreKey(it.link)
        if k then worn[k] = true end
      end
    end
  end
  local n, gone = 0, 0
  for k in pairs(s.by) do if worn[k] then n = n + 1 else s.by[k] = nil; gone = gone + 1 end end
  s.n = n
  B.stat = gone
  return gone
end




function HPI.SaveShrink(db)
  db = db or HPI.db
  if type(db) ~= "table" or HPI.SAVE_SHRINK_OFF then return end
  pcall(HPI.SaveBudget, db)
  pcall(HPI.SaveTrimHistory, db)
  pcall(HPI.StatStoreTrim, db)
  pcall(HPI.SaveCompact, db)
  pcall(HPI.SaveGearPack, db)
  pcall(HPI.SavePack, db)
end


local f = CreateFrame and CreateFrame("Frame") or nil
if f then
  for _, e in ipairs({ "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "PLAYER_GUILD_UPDATE" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGOUT" then
      if HPI.db then HPI.SaveShrink(HPI.db) end
    else
      pcall(readGuild)
      if event == "PLAYER_ENTERING_WORLD" then pcall(HPI.SaveTrimTell) end
    end
  end)
end

if HPI.SlashAdd then
  HPI.SlashAdd("keep", function(rest)
    local db = HPI.db
    if type(db) ~= "table" then return end
    local v = tonumber(type(rest) == "string" and rest:match("^%s*(%d+)") or nil)
    if v then
      db.settings.keepInspected = math.max(HPI.KEEP_MIN, math.min(HPI.KEEP_MAX, math.floor(v)))
      HPI.Print("keeping the " .. db.settings.keepInspected .. " most recently seen inspected players at each save " ..
        "(plus your guild, record holders and noted players)")
    elseif type(rest) == "string" and rest:match("^%s*default") then
      db.settings.keepInspected = nil
      HPI.Print("keeping the default " .. HPI.KEEP_INSPECTED .. " inspected players")
    else
      HPI.Print("keeping " .. HPI.KeepInspected(db) .. " inspected players at each save (" .. HPI.KEEP_INSPECTED ..
        " by default). /cs keep <number> to change, /cs keep default to go back")
    end
  end, "/pi keep <n>: how many recently seen inspected players stay in the saved file (default 1,200)")
end
