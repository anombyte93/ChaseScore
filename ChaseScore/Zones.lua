 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
local ADDON, HPI = ...

local Z = { ACTIVE = 900, HOUR = 3600, ONLINE_DEFAULT = 10, ONLINE_MIN = 1, ONLINE_MAX = 60, WHO_FRESH = 900,
  RS_FRESH = 900, USERS_MAX = 600, PROFS_MAX = 3000, KEEP = 30 * 86400, SUGGEST = 8, ROSTER_GAP = 30 }
HPI.Zones = Z
Z.PROF_ORDER = { "mining", "herb", "skin" }
Z.PROF_NAME = { mining = "Mining", herb = "Herbalism", skin = "Skinning" }
Z.PROF_SHORT = { mining = "Mining", herb = "Herbs", skin = "Skinning" }
 
Z.GATHER_NAMES = { ["Mining"] = "mining", ["Smelting"] = "mining", ["Find Minerals"] = "mining",
  ["Herb Gathering"] = "herb", ["Find Herbs"] = "herb", ["Skinning"] = "skin" }
Z.GATHER_IDS = { [2575] = "mining", [2576] = "mining", [3564] = "mining", [10248] = "mining", [2580] = "mining",
  [2656] = "mining", [2366] = "herb", [2368] = "herb", [3570] = "herb", [11993] = "herb", [2383] = "herb",
  [8613] = "skin", [8617] = "skin", [8618] = "skin", [10768] = "skin" }
 
Z.SKILL_NAMES = { ["Mining"] = "mining", ["Herbalism"] = "herb", ["Skinning"] = "skin" }
 
Z.live = { guild = {}, friends = {}, who = {}, rs = {}, guildAt = nil, friendsAt = nil, whoAt = nil, whoZone = nil }
Z.gather = { plain = 0, hidden = 0 }

local function num(v) return type(v) == "number" and v == v end
local function str(v) return type(v) == "string" and v ~= "" and not (HPI.IsSecret and HPI.IsSecret(v)) end

 
function Z.Norm(s)
  if not str(s) then return nil end
  return (string.lower(s):gsub("%s+", "-"))
end
local norm = Z.Norm

 
 
 
function Z.LayerKey(v)
  if HPI.LayerKey then return HPI.LayerKey(v) end
  if type(v) == "number" and v == v and v >= 1 and v < 1e7 and v == math.floor(v) then return v end
  if type(v) == "string" and #v <= 24 and v:match("^%d+%-%d+$") then return v end
  return nil
end
local layerKey = Z.LayerKey
function Z.LayerText(v)
  local k = layerKey(v)
  if k == nil then return "?" end
  return (HPI.LayerLabel and HPI.LayerLabel(k)) or tostring(k)
end
 
 
function Z.RowLayer(r)
  if type(r) ~= "table" or r.reported or r.by then return nil end
  return r.layer
end

 
 
 
function Z.DB(db)
  db = db or HPI.db
  if type(db) ~= "table" then return nil end
  local zf = db.zoneFinder
  if type(zf) ~= "table" then zf = { v = 1, answer = false }; db.zoneFinder = zf end
  if type(zf.profs) ~= "table" then zf.profs = {} end
  if type(zf.users) ~= "table" then zf.users = {} end
  return zf
end

function Z.OnlineMin(db)
  local zf = Z.DB(db)
  local v = zf and tonumber(zf.onlineMin)
  if not num(v) then return Z.ONLINE_DEFAULT end
  return math.max(Z.ONLINE_MIN, math.min(Z.ONLINE_MAX, math.floor(v + 0.5)))
end
function Z.SetOnlineMin(db, v)
  local zf = Z.DB(db)
  v = tonumber(v)
  if not zf or not num(v) then return nil end
  zf.onlineMin = math.max(Z.ONLINE_MIN, math.min(Z.ONLINE_MAX, math.floor(v + 0.5)))
  return zf.onlineMin
end

local function trim(t, max, field)
   
   
  local n = 0
  for _ in pairs(t) do n = n + 1; if n > max then break end end
  if n <= max then return end
  local keys = {}
  for k, v in pairs(t) do keys[#keys + 1] = { k = k, t = field(v) } end
  if #keys <= max then return end
  table.sort(keys, function(a, b) return a.t > b.t end)
  for i = max + 1, #keys do t[keys[i].k] = nil end
end
local function newest(u)
  if type(u) ~= "table" then return 0 end
  local m = 0
  for _, f in ipairs({ "t", "rs", "rsz", "ls" }) do if num(u[f]) and u[f] > m then m = u[f] end end
  for _, id in ipairs(Z.PROF_ORDER) do local e = u[id]; if type(e) == "table" and num(e.t) and e.t > m then m = e.t end end
  return m
end

 
function Z.NoteProf(db, key, id, src, t, rank)
  local zf = Z.DB(db)
  if not zf or not str(key) or not Z.PROF_NAME[id] or not num(t) then return false end
  local p = zf.profs[key]
  if type(p) ~= "table" then p = {}; zf.profs[key] = p end
  local e = p[id]
   
  if type(e) == "table" and e.src == "said" and src ~= "said" and num(e.t) and t - e.t < Z.KEEP then
    e.seen = t
    return true
  end
  p[id] = { t = t, src = src == "said" and "said" or "seen", rank = num(rank) and rank or nil,
    seen = src ~= "said" and t or (type(e) == "table" and e.seen) or nil }
  trim(zf.profs, Z.PROFS_MAX, newest)
  return true
end

 
function Z.ProfsOf(db, key)
  local zf = Z.DB(db)
  local p = zf and str(key) and zf.profs[key]
  local out = {}
  if type(p) ~= "table" then return out end
  for _, id in ipairs(Z.PROF_ORDER) do
    local e = p[id]
    if type(e) == "table" and num(e.t) then out[#out + 1] = { id = id, src = e.src, t = e.t, rank = e.rank } end
  end
  return out
end

function Z.ProfText(list)
  if type(list) ~= "table" or #list == 0 then return "?" end
  local b = {}
  for _, e in ipairs(list) do b[#b + 1] = Z.PROF_SHORT[e.id] .. (e.src == "seen" and "*" or "") end
  return table.concat(b, ", ")
end

function Z.ProfLines(list, now)
  local out = {}
  if type(list) ~= "table" or #list == 0 then
    out[1] = "Professions: not known (inspect shows none; seen gathering or a " .. HPI.BRAND .. " answer fills it)"
    return out
  end
  for _, e in ipairs(list) do
    local ago = HPI.AgoWords and HPI.AgoWords((now or 0) - e.t) or ""
    if e.src == "said" then
      out[#out + 1] = Z.PROF_NAME[e.id] .. (e.rank and (" " .. e.rank) or "") .. ": they said so (their " .. HPI.BRAND .. "), " .. ago
    else
      out[#out + 1] = Z.PROF_NAME[e.id] .. ": you saw them gathering, " .. ago
    end
  end
  return out
end

 
function Z.GatherOf(spellId, spellName)
  if num(spellId) and Z.GATHER_IDS[spellId] then return Z.GATHER_IDS[spellId] end
  if str(spellName) and Z.GATHER_NAMES[spellName] then return Z.GATHER_NAMES[spellName] end
  return nil
end

 
function Z.OwnProfs()
  local out = {}
  local n = HPI.Plain and HPI.Plain(HPI.Safe(GetNumSkillLines), "number")
  if not num(n) then return out end
  for i = 1, math.min(n, 80) do
    local name, header, _, rank = HPI.Safe(GetSkillLineInfo, i)
    if str(name) and header ~= true then
      local id = Z.SKILL_NAMES[name]
      if id then out[#out + 1] = { id = id, rank = num(rank) and rank or nil } end
    end
  end
  return out
end

 
function Z.ProfCode(list)
  local b = {}
  for _, e in ipairs(type(list) == "table" and list or {}) do
    local c = (e.id == "mining" and "m") or (e.id == "herb" and "h") or (e.id == "skin" and "s") or nil
    if c then b[#b + 1] = c .. (num(e.rank) and math.floor(e.rank) or "") end
  end
  return table.concat(b, ",")
end
function Z.ProfDecode(code)
  local out = {}
  if type(code) ~= "string" or #code > 40 then return out end
  for c, r in code:gmatch("([mhs])(%d*)") do
    local id = (c == "m" and "mining") or (c == "h" and "herb") or "skin"
    local rank = tonumber(r)
    out[#out + 1] = { id = id, rank = (rank and rank <= 450) and rank or nil }
  end
  return out
end

 
 
 
function Z.NoteUser(db, sender, kind, now, version)
  local zf = Z.DB(db)
  local k = norm(sender)
  if not zf or not k or #k > 60 or (kind ~= "rs" and kind ~= "rsz" and kind ~= "ls") or not num(now) then return nil end
  local u = zf.users[k]
  if type(u) ~= "table" then u = {}; zf.users[k] = u end
  u.s = sender
  u[kind] = now
  if kind == "rsz" then u.rs = now end
  if str(version) and #version <= 16 then u.v = version end
  trim(zf.users, Z.USERS_MAX, newest)
  return u
end

 
function Z.FormsOf(key, p)
  local out = {}
  if str(key) then
    out[#out + 1] = norm(key)
    local nm = key:match("^(.+)%-[^%-]+$")
    if nm then out[#out + 1] = norm(nm) end
  end
  if type(p) == "table" and str(p.name) then
    if str(p.sur) then out[#out + 1] = norm(p.name .. "-" .. p.sur) else out[#out + 1] = norm(p.name) end
  end
  return out
end

function Z.UserOf(db, key, p)
  local zf = Z.DB(db)
  if not zf then return nil end
  for _, f in ipairs(Z.FormsOf(key, p)) do
    local u = zf.users[f]
    if type(u) == "table" then return u end
  end
  return nil
end

 
function Z.KeyIndex(db)
  local idx = {}
  for key, p in pairs(type(db) == "table" and type(db.players) == "table" and db.players or {}) do
    if type(p) == "table" then
      for i, f in ipairs(Z.FormsOf(key, p)) do if i == 1 or idx[f] == nil then idx[f] = key end end
    end
  end
  return idx
end
function Z.KeyFor(idx, name)
  local k = norm(name)
  if not k then return nil end
  if idx[k] then return idx[k] end
  local bare = k:match("^(.+)%-[^%-]+$")
  return bare and idx[bare] or nil
end

 
local function rosterRequest()
  local now = HPI.Clock()
  if Z.live.guildAsked and now - Z.live.guildAsked < Z.ROSTER_GAP then return end
  Z.live.guildAsked = now
  local f = (C_GuildInfo and C_GuildInfo.GuildRoster) or rawget(_G, "GuildRoster")
  if type(f) == "function" then pcall(f) end
end
Z.RosterRequest = rosterRequest

function Z.ReadGuild(now)
  if HPI.Safe(IsInGuild) ~= true then Z.live.guild = {}; Z.live.guildAt = nil; return 0 end
  local n = HPI.Plain(HPI.Safe(GetNumGuildMembers), "number")
  if not num(n) then return 0 end
  local out, c = {}, 0
  for i = 1, math.min(n, 1000) do
    local name, _, _, level, _, zone, _, _, online, _, class = HPI.Safe(GetGuildRosterInfo, i)
    local k = norm(name)
    if k then
      out[k] = { name = name, zone = str(zone) and zone or nil, online = online == true or online == 1,
        level = num(level) and level or nil, class = str(class) and class or nil, t = now }
      c = c + 1
    end
  end
  Z.live.guild, Z.live.guildAt = out, now
  return c
end

function Z.ReadFriends(now)
  local F = C_FriendList
  if type(F) ~= "table" or type(F.GetNumFriends) ~= "function" or type(F.GetFriendInfoByIndex) ~= "function" then return 0 end
  local n = HPI.Plain(HPI.Safe(F.GetNumFriends), "number")
  if not num(n) then return 0 end
  local out, c = {}, 0
  for i = 1, math.min(n, 200) do
    local fi = HPI.Safe(F.GetFriendInfoByIndex, i)
    local k = type(fi) == "table" and norm(fi.name)
    if k then
      out[k] = { name = fi.name, zone = str(fi.area) and fi.area or nil, online = fi.connected == true,
        level = num(fi.level) and fi.level or nil, t = now }
      c = c + 1
    end
  end
  Z.live.friends, Z.live.friendsAt = out, now
  return c
end

 
function Z.ReadWho(now)
  local F = C_FriendList
  if type(F) ~= "table" or type(F.GetNumWhoResults) ~= "function" or type(F.GetWhoInfo) ~= "function" then return 0 end
  local n = HPI.Plain(HPI.Safe(F.GetNumWhoResults), "number")
  if not num(n) then return 0 end
  local c = 0
  for i = 1, math.min(n, 60) do
    local w = HPI.Safe(F.GetWhoInfo, i)
    local k = type(w) == "table" and norm(w.fullName)
    if k then
      Z.live.who[k] = { name = w.fullName, zone = str(w.area) and w.area or nil, online = true,
        level = num(w.level) and w.level or nil, class = str(w.filename) and w.filename or nil, t = now }
      c = c + 1
    end
  end
  Z.live.whoAt = now
  return c
end

 
function Z.NoteAnswer(db, sender, zone, level, profs, now)
  local k = norm(sender)
  if not k then return nil end
  local e = { name = sender, zone = str(zone) and zone or nil, online = true, level = num(level) and level or nil, t = now,
    profs = profs }
  Z.live.rs[k] = e
  local key = Z.KeyFor(Z.KeyIndex(db), sender)
  if key then for _, pf in ipairs(type(profs) == "table" and profs or {}) do Z.NoteProf(db, key, pf.id, "said", now, pf.rank) end end
  return e, key
end

 
 
function Z.Online(forms, p, now, onlineMin, live)
  live = live or Z.live
  local function find(list)
    for _, f in ipairs(forms) do local e = list[f]; if type(e) == "table" then return e end end
    for _, f in ipairs(forms) do
      for k, e in pairs(list) do if k:match("^(.+)%-[^%-]+$") == f then return e end end
    end
    return nil
  end
  local w = find(live.who)
  if w and num(w.t) and now - w.t <= Z.WHO_FRESH then return { state = "online", src = "who", t = w.t, zone = w.zone } end
  local g = find(live.guild)
  if g and g.online then return { state = "online", src = "guild", t = g.t, zone = g.zone } end
  local f = find(live.friends)
  if f and f.online then return { state = "online", src = "friend", t = f.t, zone = f.zone } end
  local r = find(live.rs)
  if r and num(r.t) and now - r.t <= Z.RS_FRESH then return { state = "online", src = "ratscore", t = r.t, zone = r.zone } end
  if g then return { state = "offline", src = "guild", t = g.t } end
  if f then return { state = "offline", src = "friend", t = f.t } end
  local last = type(p) == "table" and num(p.last) and p.last or nil
  if last and now - last <= (onlineMin or Z.ONLINE_DEFAULT) * 60 then return { state = "recent", src = "seen", t = last } end
  return { state = "unknown", t = last }
end

function Z.OnlineText(o, now)
  if type(o) ~= "table" then return "Not known" end
  local ago = function(t) return HPI.AgoWords and num(t) and HPI.AgoWords(now - t) or "" end
  if o.state == "online" then
    if o.src == "who" then return "Online (/who " .. ago(o.t) .. ")" end
    if o.src == "guild" then return "Online (guild)" end
    if o.src == "friend" then return "Online (friend)" end
    return "Online (" .. HPI.BRAND .. " " .. ago(o.t) .. ")"
  end
  if o.state == "offline" then return "Offline (" .. (o.src == "guild" and "guild" or "friend") .. ")" end
  if o.state == "recent" then return "Seen " .. ago(o.t) end
  return "Not known"
end

 
 
function Z.ZoneSummary(db, live)
  local out = {}
  local function add(z, t, key)
    if not str(z) then return end
    local e = out[z]
    if not e then e = { zone = z, n = 0, last = 0, keys = {} }; out[z] = e end
    if key and not e.keys[key] then e.keys[key] = true; e.n = e.n + 1 end
    if num(t) and t > e.last then e.last = t end
  end
  for key, p in pairs(type(db) == "table" and type(db.players) == "table" and db.players or {}) do
    if type(p) == "table" then
      for _, r in ipairs(type(p.seen) == "table" and p.seen or {}) do
        if type(r) == "table" then add(r.zone, tonumber(r.t), key) end
      end
      local b = p.seenBy
      if type(b) == "table" then add(b.zone, tonumber(b.t), key) end
    end
  end
  local li = type(db) == "table" and type(db.layerInfo) == "table" and db.layerInfo or nil
  for _, s in pairs(li and type(li.stats) == "table" and li.stats or {}) do
    if type(s) == "table" then add(s.zone, tonumber(s.last)) end
  end
  live = live or Z.live
  for _, list in ipairs({ live.guild, live.friends, live.who, live.rs }) do
    for k, e in pairs(list or {}) do if type(e) == "table" and e.online then add(e.zone, e.t, "live:" .. k) end end
  end
  return out
end

 
 
function Z.Suggest(summary, text, max)
  local q = type(text) == "string" and text:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
  local list = {}
  for z, e in pairs(summary or {}) do
    local l = z:lower()
    local rank
    if q == "" then rank = 2
    elseif l:sub(1, #q) == q then rank = 0
    elseif l:find("%f[%w]" .. q:gsub("%p", "%%%0")) then rank = 1
    elseif l:find(q, 1, true) then rank = 2 end
    if rank then list[#list + 1] = { zone = z, n = e.n, last = e.last, rank = rank } end
  end
  table.sort(list, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.last ~= b.last then return a.last > b.last end
    return a.zone < b.zone
  end)
  local out = {}
  for i = 1, math.min(#list, max or Z.SUGGEST) do out[i] = list[i] end
  return out
end

 
function Z.LayersOf(db, z)
  local li = type(db) == "table" and type(db.layerInfo) == "table" and db.layerInfo or nil
  local out = {}
  for n, s in pairs(li and type(li.stats) == "table" and li.stats or {}) do
    if type(s) == "table" and s.zone == z and layerKey(n) then
      out[#out + 1] = { n = n, last = tonumber(s.last) or 0, count = tonumber(s.n) or 0 }
    end
  end
  table.sort(out, function(a, b) if a.last ~= b.last then return a.last > b.last end return tostring(a.n) < tostring(b.n) end)
  return out
end

 
function Z.DayStart(now)
  local P = HPI.LAYER and HPI.LAYER.PERTH or 8 * 3600
  return math.floor((now + P) / 86400) * 86400 - P
end

 
 
 
 
 
function Z.Rows(db, z, opts)
  opts = type(opts) == "table" and opts or {}
  local now = num(opts.now) and opts.now or HPI.Now()
  local live = opts.live or Z.live
  local onlineMin = opts.onlineMin or Z.OnlineMin(db)
  local own = opts.own or {}
  local idx = opts.idx or Z.KeyIndex(db)
  local scores = opts.scores or {}
  local players = type(db) == "table" and type(db.players) == "table" and db.players or {}
  local meta = { active = 0, hour = 0, today = 0, onlineHere = 0, layers = {}, unknown = { active = 0, hour = 0,
    mining = 0, herb = 0, skin = 0 }, all = { active = 0, hour = 0, mining = 0, herb = 0, skin = 0 }, total = 0 }
  if not str(z) then return {}, meta end
  local day0 = Z.DayStart(now)
   
  local byKey = {}
  local sights = HPI.SightingsAt and HPI.SightingsAt(db, z, nil, nil) or {}
  for _, s in ipairs(sights) do
    if not own[string.lower(tostring(s.key))] then
      local e = byKey[s.key]
      if not e then e = { layers = {}, newest = nil }; byKey[s.key] = e end
      if s.by == nil then
        local L = layerKey(s.layer) or "?"
        if not e.layers[L] then e.layers[L] = s end
        if not e.mine then e.mine = s end
      elseif not e.shared then e.shared = s end
    end
  end
  local rows, seenKey = {}, {}
  local function row(key, p, s, liveE)
    local shown = liveE and liveE.name
    if shown and HPI.RealRealm then  
      local nm, rl = shown:match("^(.+)%-([^%-]+)$")
      if nm and rl == HPI.RealRealm() then shown = nm end
    end
    local r = { key = key, name = (p and HPI.FullName(p)) or shown or key, class = p and p.class or
      (liveE and liveE.class), level = (p and num(p.level) and p.level) or (liveE and liveE.level) }
    if s then r.t, r.sub, r.layer, r.by, r.how = s.t, s.sub, layerKey(s.layer), s.by, s.how end
    local sc = key and scores[key]
    if type(sc) == "table" then r.score, r.about, r.ilvl = sc.points, sc.about, sc.ilvl end
    r.profs = key and Z.ProfsOf(db, key) or {}
    if liveE and type(liveE.profs) == "table" and #r.profs == 0 then
      for _, pf in ipairs(liveE.profs) do r.profs[#r.profs + 1] = { id = pf.id, src = "said", t = liveE.t, rank = pf.rank } end
    end
    local forms = key and Z.FormsOf(key, p) or { norm(liveE and liveE.name) }
    r.online = Z.Online(forms, p, now, onlineMin, live)
    r.user = key and Z.UserOf(db, key, p) or (liveE and Z.DB(db).users[norm(liveE.name)]) or nil
    if r.online.state == "online" and r.online.zone == z then r.live = true end
    return r
  end
  for key, e in pairs(byKey) do
    local p = players[key]
    local any = false
    for L, s in pairs(e.layers) do
      rows[#rows + 1] = row(key, p, s); any = true
      if L == "?" then rows[#rows].layer = nil end
    end
    if not any and e.shared then rows[#rows + 1] = row(key, p, e.shared) end
    seenKey[key] = true
  end
   
  local liveSeen = {}
  for _, list in ipairs({ live.who, live.guild, live.friends, live.rs }) do
    for k, e in pairs(list or {}) do
      if type(e) == "table" and e.online and e.zone == z and not liveSeen[k] then
        liveSeen[k] = true
        local key = Z.KeyFor(idx, e.name)
        if not (key and own[string.lower(key)]) and not own[k] then
          meta.onlineHere = meta.onlineHere + 1
          if not (key and seenKey[key]) then
            local r = row(key, key and players[key] or nil, nil, e)
            r.t, r.reported = e.t, true
            rows[#rows + 1] = r
          end
        end
      end
    end
  end
   
  local Lpick = layerKey(opts.layer)
  local counted, allSeen = {}, {}
  for _, r in ipairs(rows) do
    if not r.reported and num(r.t) then
      local key = Z.RowLayer(r)
      local slot = key ~= nil and meta.layers[key] or nil
      if key ~= nil and not slot then
        slot = { n = key, active = 0, hour = 0, mining = 0, herb = 0, skin = 0 }
        meta.layers[key] = slot
      end
      slot = slot or meta.unknown
      if now - r.t <= Z.ACTIVE then slot.active = slot.active + 1 end
      if now - r.t <= Z.HOUR then
        slot.hour = slot.hour + 1
        for _, pf in ipairs(r.profs) do slot[pf.id] = slot[pf.id] + 1 end
      end
       
      local ak = tostring(r.key)
      if now - r.t <= Z.HOUR and not allSeen[ak] then
        allSeen[ak] = true
        meta.all.hour = meta.all.hour + 1
        if now - r.t <= Z.ACTIVE then meta.all.active = meta.all.active + 1 end
        for _, pf in ipairs(r.profs) do meta.all[pf.id] = meta.all[pf.id] + 1 end
      end
      local inPick = Lpick == nil or key == Lpick
      local ck = tostring(r.key)
      if inPick and not counted[ck] then
        counted[ck] = true
        if now - r.t <= Z.ACTIVE then meta.active = meta.active + 1 end
        if now - r.t <= Z.HOUR then meta.hour = meta.hour + 1 end
        if r.t >= day0 then meta.today = meta.today + 1 end
      end
    end
  end
   
  local out = {}
  for _, r in ipairs(rows) do
    if Lpick == nil or Z.RowLayer(r) == Lpick then out[#out + 1] = r end
  end
   
  if Lpick == nil then
    local best = {}
    for _, r in ipairs(out) do
      local k = r.key or ("live:" .. tostring(r.name))
      local b = best[k]
      if not b or (r.t or 0) > (b.t or 0) or (r.live and not b.live) then best[k] = r end
    end
    out = {}
    for _, r in pairs(best) do out[#out + 1] = r end
  end
  table.sort(out, function(a, b)
    if (a.live == true) ~= (b.live == true) and math.abs((a.t or 0) - (b.t or 0)) < Z.ACTIVE then return a.live == true end
    if (a.t or 0) ~= (b.t or 0) then return (a.t or 0) > (b.t or 0) end
    return tostring(a.name) < tostring(b.name)
  end)
  meta.total = #out
  return out, meta
end

 
function Z.Scores(db, own)
  local out = {}
  if not HPI.BoardRows then return out end
  local ok, rows = pcall(HPI.BoardRows, db, { tab = "ilvl", minLevel = 0, own = own })
  if not ok or type(rows) ~= "table" then return out end
  for _, r in ipairs(rows) do out[r.key] = { points = r.points, about = r.about, ilvl = r.ilvl } end
  return out
end

 
 
 
function Z.OnCast(unit, spellId)
  if type(unit) ~= "string" or HPI.IsSecret(unit) then return end
  if not (unit == "target" or unit == "mouseover" or unit:match("^nameplate%d+$")) then return end
  if HPI.Safe(UnitIsPlayer, unit) ~= true then return end
  local id
  if spellId ~= nil and HPI.IsSecret(spellId) then Z.gather.hidden = Z.gather.hidden + 1
  elseif num(spellId) then id = Z.GatherOf(spellId) end
  if not id then
    local name = HPI.Safe(UnitCastingInfo, unit)
    if name ~= nil and HPI.IsSecret(name) then Z.gather.hidden = Z.gather.hidden + 1; return end
    id = Z.GatherOf(nil, name)
  end
  if not id then return end
  Z.gather.plain = Z.gather.plain + 1
  local guid = HPI.Safe(UnitGUID, unit)
  if guid == nil or HPI.IsSecret(guid) then return end
  local key = HPI.KeyForGUID and HPI.KeyForGUID(guid)
  if key then Z.NoteProf(HPI.db, key, id, "seen", HPI.Now()) end
end

if type(CreateFrame) == "function" and HPI.IsForever and HPI.IsForever() then
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "GUILD_ROSTER_UPDATE", "FRIENDLIST_UPDATE" }) do
    pcall(f.RegisterEvent, f, e)
  end
  HPI.PerfFrame(f, "Zones")
  f:SetScript("OnEvent", function(_, ev, a1, a2, a3)
    if not HPI.db then return end
    if ev == "UNIT_SPELLCAST_START" or ev == "UNIT_SPELLCAST_SUCCEEDED" then pcall(Z.OnCast, a1, a3)
     
    elseif ev == "GUILD_ROSTER_UPDATE" then
      Z.live.guildDirty = true
      if HPI.ZonesShown and HPI.ZonesShown() then pcall(Z.ReadGuild, HPI.Now()); Z.live.guildDirty = nil; HPI.ZonesRefresh() end
    elseif ev == "FRIENDLIST_UPDATE" then
      Z.live.friendsDirty = true
      if HPI.ZonesShown and HPI.ZonesShown() then pcall(Z.ReadFriends, HPI.Now()); Z.live.friendsDirty = nil; HPI.ZonesRefresh() end
    end
  end)
  Z.frame = f
end
