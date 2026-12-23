
local ADDON, HPI = ...
local timerGuard = HPI.TimerErrorGuard or function(_, fn) return fn end
local M = { screening = {}, party = {}, results = {}, activities = {}, open = false, status = "" }
HPI.LFM = M
local sessionStart = HPI.Now()
local ticker
local UNAVAILABLE = "the game's list isn't available here"

local WAITING = "No listings yet: they show here when the group finder lists groups."
M.WAITING = WAITING
local DEFAULT_REASON = "Sorry, this run needs %s. Thanks for applying!"
local API = { "Search", "GetAvailableActivities", "GetActivityInfoTable", "GetLfgCategoryInfo", "HasActiveEntryInfo",
  "GetActiveEntryInfo", "GetSearchResults", "GetSearchResultInfo", "GetSearchResultMemberInfo",
  "GetSearchResultPlayerInfo" }
local function num(v)
  return type(v) == "number" and not (HPI.IsSecret and HPI.IsSecret(v)) and v == v and math.abs(v) < math.huge
end
local function plain(v, kind)
  return type(v) == kind and not (HPI.IsSecret and HPI.IsSecret(v)) and v or nil
end
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e = pcall(fn, ...)
  if ok then return a, b, c, d, e end
end
function M.Settings()
  local db = HPI.db
  if not db then return {} end
  db.settings = db.settings or {}
  local s = db.settings.lfm
  if type(s) ~= "table" then s = {}; db.settings.lfm = s end
  local defaults = { minScore = 0, minIlvl = 0, minLevel = 58, minEnchantPct = 100, requireEnchants = false,
    onlySeen = false, autoKick = true, screenAll = false, reasonText = DEFAULT_REASON,
    autoRoles = true }
  for k, v in pairs(defaults) do if s[k] == nil then s[k] = v end end
  for _, k in ipairs({ "roles", "classes", "kickedAt" }) do if type(s[k]) ~= "table" then s[k] = {} end end



  if s.csarmory1 == nil then
    s.csarmory1 = true
    s.autoRoles, s.roles = true, {}
  end
  return s
end
local function probe()
  if not HPI.db then return {} end
  HPI.db.probes = HPI.db.probes or {}
  if type(HPI.db.probes.lfm) ~= "table" then HPI.db.probes.lfm = {} end
  local p = HPI.db.probes.lfm
  p.functions, p.shapes = p.functions or {}, p.shapes or {}
  for _, name in ipairs(API) do p.functions[name] = type(C_LFGList) == "table" and type(C_LFGList[name]) == "function" end
  return p
end
local function shape(...)
  local out = {}
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    local t = type(v)
    out[i] = (HPI.IsSecret and HPI.IsSecret(v) and "x") or
      ({ number = "n", string = "s", boolean = "b", table = "t", ["nil"] = "u", ["function"] = "f" })[t] or "x"
  end
  return select("#", ...) .. ":" .. table.concat(out)
end
local function pack(...) return { n = select("#", ...), ... } end
local function lfg(name, ...)
  local fn = type(C_LFGList) == "table" and C_LFGList[name]
  if type(fn) ~= "function" then return nil end
  HPI.LfgSelf = (HPI.LfgSelf or 0) + 1
  local r = pack(pcall(fn, ...))
  HPI.LfgSelf = HPI.LfgSelf - 1
  if not r[1] then return nil end
  probe().shapes[name] = shape(unpack(r, 2, r.n))
  return unpack(r, 2, r.n)
end
function M.NameKey(name)
  name = plain(name, "string")
  if not name or name == "" then return nil end
  local first, second = name:match("^([^%- ]+)[%- ](.+)$")
  local key = HPI.NameParts(first or name, second)
  return type(key) == "string" and key:lower() or nil
end





M.INDEX_EVERY = 30
local index = { map = nil, players = nil, at = -1e9, builds = 0 }
M.indexState = index
function M.RawKey(name)
  name = plain(name, "string")
  if not name or name == "" then return nil end
  local first, second = name:match("^([^%- ]+)[%- ](.+)$")
  local key = HPI.NameParts(first or name, second)
  return type(key) == "string" and key or nil
end
local function buildIndex(players)
  local map = {}
  for k, p in pairs(players) do if type(k) == "string" and type(p) == "table" then map[k:lower()] = k end end
  index.map, index.players, index.at, index.builds = map, players, HPI.Now(), index.builds + 1
end
local function findPlayer(name)
  local raw = M.RawKey(name)
  if not raw then return nil end
  local players = HPI.db and HPI.db.players
  if type(players) ~= "table" then return nil end
  local p = players[raw]
  if type(p) == "table" then return p, raw end
  local key = raw:lower()
  if index.players ~= players or (not index.map[key] and HPI.Now() - index.at >= M.INDEX_EVERY) then buildIndex(players) end
  local k = index.map[key]
  p = k and players[k]
  if type(p) == "table" then return p, k end
end
M.FindPlayer = findPlayer


M.CARD_KEEP = 60
local cards = {}
M.cardCache = cards
local function cardOf(p, key)
  if type(p) ~= "table" or type(HPI.CardFor) ~= "function" then return nil end
  local it = type(p.inspect) == "table" and p.inspect.t or nil
  local c = key and cards[key]
  local now = HPI.Now()
  if c and c.p == p and c.it == it and now - c.at < M.CARD_KEEP and not (c.card and c.card.partial) then return c.card end
  local card = call(HPI.CardFor, p, call(HPI.CardOpts) or {})
  if type(card) ~= "table" then card = nil end
  if key then cards[key] = { p = p, it = it, at = now, card = card } end
  return card
end
M.CardOf = cardOf





local function scoreOf(card)
  if type(card) ~= "table" then return nil, false end
  if type(HPI.SimOf) == "function" then
    local ok, row = pcall(HPI.SimOf, card)
    if ok and row and num(card.points) then return card.points, true end
  end
  return HPI.ScoreRaw(card), false
end
M.ScoreOf = scoreOf







M.BOARD_CHUNK = 2500
local board = { map = nil, src = nil, wire = nil, wireMade = nil, pos = 0, building = false, builds = 0 }
M.boardIndex = board
local function boardSources()
  local site = rawget(_G, "ChaseScoreBoard")
  site = type(site) == "table" and site.v == 1 and type(site.rows) == "table" and site or nil
  local wire = HPI.db and type(HPI.db.wireBoard) == "table" and HPI.db.wireBoard or nil
  wire = wire and wire.v == 1 and type(wire.rows) == "table" and wire or nil
  return site, wire
end


function M.BoardIndexStep(sync)
  local site, wire = boardSources()
  local made = wire and wire.made
  if board.map and board.src == site and board.wire == wire and board.wireMade == made and not board.building then return true end
  if not board.building or board.src ~= site or board.wire ~= wire or board.wireMade ~= made then
    board.next, board.src, board.wire, board.wireMade, board.pos, board.building = {}, site, wire, made, 0, true
    board.list = {}
    if site then board.list[#board.list + 1] = site end
    if wire then board.list[#board.list + 1] = wire end
    board.li = 1
  end
  local budget = sync and math.huge or M.BOARD_CHUNK
  while budget > 0 and board.li <= #board.list do
    local rows = board.list[board.li].rows
    local i = board.pos + 1
    local stop = math.min(#rows, board.pos + budget)
    while i <= stop do
      local line = rows[i]
      local k = type(line) == "string" and line:match("^([^\t]+)\t") or nil
      if k then
        k = k:lower()
        local have = board.next[k]
        if not have then board.next[k] = { board.list[board.li], i }
        else have[#have + 1] = board.list[board.li]; have[#have + 1] = i end
      end
      i = i + 1
    end
    budget = budget - (stop - board.pos)
    board.pos = stop
    if board.pos >= #rows then board.li, board.pos = board.li + 1, 0 end
  end
  if board.li > #board.list then
    board.map, board.building, board.builds = board.next, false, board.builds + 1
    return true
  end
  return false
end
local PAT = "^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)$"
local function boardRow(src, i)
  local line = src.rows[i]
  if type(line) ~= "string" then return nil end
  local key, guid, name, sur, class, spec, sc, il, lv, gi, t, wi = line:match(PAT)
  if not key then return nil end
  local guilds = type(src.guilds) == "table" and src.guilds or {}
  local wvs = type(src.wvs) == "table" and src.wvs or {}
  local function n(s) local v = tonumber(s); if v and v == v then return v end end
  return { key = key, guid = guid ~= "" and guid or nil, name = name ~= "" and name or nil, sur = sur ~= "" and sur or nil,
    class = class ~= "" and class or nil, spec = spec ~= "" and spec or nil, scoreRaw = n(sc), ilvl = n(il), level = n(lv),
    guild = guilds[n(gi) or 0], t = n(t), wv = wvs[n(wi) or 0], src = src == board.src and "site" or "wire" }
end

function M.BoardFor(key)
  if type(key) ~= "string" or not board.map then return nil end
  local hit = board.map[key:lower()]
  if not hit then return nil end
  local best
  for j = 1, #hit - 1, 2 do
    local r = boardRow(hit[j], hit[j + 1])
    if r and r.scoreRaw and (not best or r.scoreRaw > best.scoreRaw) then best = r end
  end
  return best
end



local snapIdx = { by = nil, map = nil, at = -1e9 }
M.snapIndex = snapIdx
local function snapFor(key)
  local s = HPI.db and HPI.db.snaps
  local by = type(s) == "table" and type(s.by) == "table" and s.by or nil
  local e = key and by and by[key] or nil
  if type(e) ~= "table" and by and type(key) == "string" then
    local low = key:lower()
    if snapIdx.by ~= by or (not (snapIdx.map and snapIdx.map[low]) and HPI.Now() - snapIdx.at >= M.INDEX_EVERY) then
      local map = {}
      for k, v in pairs(by) do if type(k) == "string" and type(v) == "table" then map[k:lower()] = k end end
      snapIdx.by, snapIdx.map, snapIdx.at = by, map, HPI.Now()
    end
    local k = snapIdx.map[low]
    e = k and by[k] or nil
  end
  if type(e) ~= "table" then return nil end
  local specs = type(HPI.SnapSpecs) == "function" and call(HPI.SnapSpecs, e) or e.specs
  local best
  for spec, st in pairs(type(specs) == "table" and specs or {}) do
    if type(st) == "table" and num(st.t) and (num(st.scoreRaw) or num(st.points)) and (not best or st.t > best.t) then
      best = { spec = type(spec) == "string" and spec or st.spec, st = st, t = st.t }
    end
  end
  return best
end
M.SnapFor = snapFor


local function armoryInfo(name)
  if type(HPI.ArmoryCard) ~= "function" then return nil end
  local ok, ac, state, arow = pcall(HPI.ArmoryCard, name)
  if ok and state == "have" and type(ac) == "table" and not ac.partial and scoreOf(ac) then
    local raw, sim = scoreOf(ac)
    return { raw = raw, score = HPI.CapScore(HPI.LevelValue(raw, ac.class, ac.spec, type(arow) == "table" and arow.lv or ac.lv)), sim = sim or nil, ilvl = num(ac.ilvl) and ac.ilvl or nil,
      spec = plain(ac.spec, "string") or (type(arow) == "table" and plain(arow.sp, "string")) or nil,
      class = type(arow) == "table" and plain(arow.c, "string") or nil,
      level = type(arow) == "table" and num(arow.lv) and arow.lv or nil, src = "armory",
      t = type(arow) == "table" and (num(arow.u) and arow.u or num(arow.f) and arow.f) or nil, x = ac.x, y = ac.y }
  end
end
M.ArmoryInfo = armoryInfo


function M.Info(name, p, key, card)
  local found = M.InfoStored(name, p, key, card)
  if found and found.src == "inspect" and not found.partial then return found end
  local arm = armoryInfo(name)
  if arm and (not found or found.partial or (arm.t or 0) > (found.t or 0)) then return arm end
  return found
end
function M.InfoStored(name, p, key, card)
  if card and not card.partial and scoreOf(card) then
    local raw, sim = scoreOf(card)
    return { raw = raw, score = HPI.CapScore(HPI.LevelValue(raw, card.class, card.spec, p and p.level or card.lv)), sim = sim or nil, ilvl = num(card.ilvl) and card.ilvl or nil,
      spec = plain(card.spec, "string"), class = p and p.class, level = p and p.level,

      src = (type(p) == "table" and HPI.ARMORY_BY ~= nil and p.by == HPI.ARMORY_BY) and "armory" or "inspect",
      t = type(p) == "table" and type(p.inspect) == "table" and p.inspect.t or nil, partial = card.ilvlPartial or nil,
      x = card.x, y = card.y }
  end
  local sn = snapFor(key)
  if sn then
    local raw = HPI.ScoreRaw(sn.st)
    return { raw = raw, score = HPI.CapScore(HPI.LevelValue(raw, p and p.class, sn.spec, num(sn.st.level) and sn.st.level or (p and p.level))), ilvl = num(sn.st.ilvl) and sn.st.ilvl or nil, spec = sn.spec,
      class = p and p.class, level = num(sn.st.level) and sn.st.level or (p and p.level), src = "saved", t = sn.t,
      x = sn.st.x, y = sn.st.y }
  end
  local b = M.BoardFor(key or M.RawKey(name))
  if b and b.scoreRaw then
    return { raw = b.scoreRaw, score = HPI.CapScore(HPI.LevelValue(b.scoreRaw, b.class, b.spec, b.level)), ilvl = b.ilvl, spec = b.spec, class = b.class,
      level = b.level, src = "board", t = b.t, guild = b.guild, board = b }
  end
  if card and scoreOf(card) then
    local raw, sim = scoreOf(card)
    return { raw = raw, score = HPI.CapScore(HPI.LevelValue(raw, card.class, card.spec, p and p.level or card.lv)), sim = sim or nil, ilvl = num(card.ilvl) and card.ilvl or nil,
      spec = plain(card.spec, "string"), class = p and p.class, level = p and p.level, src = "inspect", partial = true,
      t = type(p) == "table" and type(p.inspect) == "table" and p.inspect.t or nil }
  end
  return nil
end
function M.Player(name, detail)
  detail = detail or {}
  local p, key = findPlayer(name)
  local card = p and cardOf(p, key) or nil
  local role = plain(detail.role, "string")
  role = role and role:lower()
  if role == "damager" then role = "dps" end
  if role == "none" then role = nil end

  local armory
  if not card and type(HPI.ArmoryCard) == "function" then
    local ok, ac, state, arow = pcall(HPI.ArmoryCard, name)
    if ok then armory = { card = type(ac) == "table" and ac or nil, state = state, row = arow } end
  end
  local info = M.Info(name, p, key or M.RawKey(name), card)
  local roleText = not role and plain(detail.roles, "string") or nil
  local class = plain(detail.class, "string") or (p and p.class) or (info and plain(info.class, "string")) or nil


  local roleFrom
  if not role and not roleText and info and type(info.spec) == "string" and type(HPI.RolesOfSpec) == "function" then
    local ok, set = pcall(HPI.RolesOfSpec, class, info.spec)
    local one, n = nil, 0
    for k, v in pairs(ok and type(set) == "table" and set or {}) do
      if v == true then n = n + 1; one = M.NormRole(k) end
    end
    if n == 1 and one then role, roleFrom = one, "gear" end
  end
  return { name = name, key = key, rawKey = key or M.RawKey(name), player = p, seen = p ~= nil, card = card, role = role,
    armory = armory, info = info, roleText = roleText, roleFrom = roleFrom,
    class = class,
    level = num(detail.level) and detail.level or (p and p.level), shared = p and p.src ~= nil,
    lastSeen = p and (p.last or p.lastSeen or (p.inspect and p.inspect.t)) }
end

function M.Evaluate(row, settings)
  local s, reasons, unknown = settings or M.Settings(), {}, false
  local function minimum(limit, value, text)
    if num(limit) and limit > 0 then
      if not num(value) then unknown = true
      elseif value < limit then reasons[#reasons + 1] = text .. tostring(limit) .. "+" end
    end
  end
  local c = row.card or {}

  local info = (not row.card or c.partial) and type(row.info) == "table" and not row.info.partial and row.info or nil
  if info then c = { scoreRaw = info.score, ilvl = info.ilvl, x = info.x, y = info.y, partial = false } end
  minimum(s.minLevel, row.level, "level ")
  minimum(s.minScore, not c.partial and (info and info.score or HPI.LevelValue(scoreOf(c), c.class, c.spec, row.level or c.lv)) or nil, "ChaseScore ")
  minimum(s.minIlvl, not c.ilvlPartial and c.ilvl or nil, "item level ")
  if s.requireEnchants then
    if not num(c.x) or not num(c.y) or c.y <= 0 or c.partial then unknown = true
    elseif c.x * 100 / c.y < (num(s.minEnchantPct) and s.minEnchantPct or 100) then
      reasons[#reasons + 1] = "enchanted gear (" .. tostring(s.minEnchantPct) .. "%+)"
    end
  end

  if s.autoRoles ~= true and next(s.roles or {}) then
    if not row.role then unknown = true elseif not s.roles[row.role] then reasons[#reasons + 1] = "a wanted role" end
  end
  if next(s.classes or {}) then
    if not row.class then unknown = true elseif not s.classes[row.class] then reasons[#reasons + 1] = "an allowed class" end
  end
  if s.onlySeen and not row.seen then reasons[#reasons + 1] = "a previously seen player" end
  if #reasons > 0 then return "fail", reasons end
  if unknown or not row.seen or c.partial then return "unknown", reasons end
  return "pass", reasons
end
function M.LoadActivities()
  M.activities = {}
  local ids = lfg("GetAvailableActivities")
  if type(ids) == "table" then
    for _, id in ipairs(ids) do
      if num(id) then
        local info = lfg("GetActivityInfoTable", id)
        if type(info) == "table" and num(info.categoryID) then
          M.activities[#M.activities+1] = { id = id, category = info.categoryID,
            name = plain(info.fullName, "string") or plain(info.shortName, "string") or tostring(id) }
        end
      end
    end
  end
  local active = lfg("HasActiveEntryInfo") == true and lfg("GetActiveEntryInfo") or nil
  local id = type(active) == "table" and type(active.activityIDs) == "table" and active.activityIDs[1] or
    (type(active) == "table" and active.activityID)
  local s = M.Settings()
  if num(id) then s.activityID = id end
  local found
  for _, a in ipairs(M.activities) do if a.id == s.activityID then found = true end end
  if not found and M.activities[1] then s.activityID = M.activities[1].id end
end




local LISTED = { "tank", "healer", "dps" }
local function listed(t)
  if type(t) ~= "table" then return nil end
  local on = {}
  for _, k in ipairs(LISTED) do if t[k] == true then on[#on + 1] = k end end
  if #on == 1 then return on[1] end
  return nil, #on > 1 and table.concat(on, "+") or nil
end





local function memberProbe(solo, assigned, one, several)
  local probes = HPI.db and HPI.db.probes
  if type(probes) ~= "table" then return end
  local r = type(probes.lfmMemberRoles) == "table" and probes.lfmMemberRoles or {}
  probes.lfmMemberRoles = r
  local function bump(k) r[k] = (tonumber(r[k]) or 0) + 1 end
  local who = solo and "solo" or "group"
  local tick = one or several or "none"
  bump(who .. " assigned " .. (assigned or "NONE"):upper())
  bump(who .. " ticked " .. tick)
  if assigned and tick ~= "none" and M.NormRole(assigned) ~= tick then bump(who .. " differ") end
end
local function member(id, i, solo)
  local p = lfg("GetSearchResultPlayerInfo", id, i)
  if type(p) == "table" then
    local assigned = plain(p.assignedRole, "string")
    if assigned and (assigned == "" or assigned:upper() == "NONE") then assigned = nil end
    local one, several = listed(p.lfgRoles)
    local role, roles
    if solo and (one or several) then role, roles = one, several
    elseif assigned then role = assigned
    else role, roles = one, several end
    pcall(memberProbe, solo, assigned, one, several)
    return { name = plain(p.name, "string"), role = role, roles = roles, leader = p.isLeader == true or nil,
      class = plain(p.classFilename, "string"), level = num(p.level) and p.level or nil }
  end
  local a, b, c, d, e = lfg("GetSearchResultMemberInfo", id, i)
  if type(a) == "table" then
    return { name = plain(a.name, "string"), role = plain(a.role, "string"),
      class = plain(a.classFilename, "string") or plain(a.class, "string"), level = num(a.level) and a.level or nil }
  end

  return { role = plain(a, "string"), class = plain(b, "string"), level = num(e) and e or nil }
end


M.ACT_RETRY = 30
local actNames, actTried = {}, {}
local function activityName(id)
  if not num(id) then return nil end
  if actNames[id] then return actNames[id] end
  local now = HPI.Now()
  if actTried[id] and now - actTried[id] < M.ACT_RETRY then return nil end
  actTried[id] = now
  local t = lfg("GetActivityInfoTable", id)
  local name = type(t) == "table" and (plain(t.fullName, "string") or plain(t.shortName, "string")) or nil
  if name and name ~= "" then actNames[id] = name; return name end
  return nil
end
local function activitiesOf(info)
  local out, seen = {}, {}
  local ids = type(info.activityIDs) == "table" and info.activityIDs or { info.activityID }
  for i = 1, math.min(#ids, 12) do
    local name = activityName(ids[i])
    if name and not seen[name] then seen[name] = true; out[#out + 1] = name end
  end
  return out
end
function M.ReadResults()
  if not M.open then return end
  local a, b = lfg("GetSearchResults")
  local ids = type(a) == "table" and a or (type(b) == "table" and b)
  if not ids then M.results, M.status = {}, UNAVAILABLE; return false end
  local rows, groups, delisted = {}, {}, 0
  for _, id in ipairs(ids) do
    if num(id) then
      local info = lfg("GetSearchResultInfo", id)




      if type(info) == "table" and info.isDelisted == true then
        delisted = delisted + 1
      elseif type(info) == "table" and plain(info.leaderName, "string") then
        local n = num(info.numMembers) and math.max(1, math.min(40, math.floor(info.numMembers))) or 1
        local r = { id = id, name = info.leaderName, count = n, comment = plain(info.comment, "string") or "", members = {} }
        local okAct, acts = pcall(activitiesOf, info)
        r.activities = okAct and acts or {}
        for i = 1, n do
          local m = member(id, i, n == 1)
          if n == 1 or m.leader then m.name = m.name or r.name end
          r.members[i] = m
        end




        if n > 1 then groups[#groups+1] = r else rows[#rows+1] = r end
      end
    end
  end
  M.results, M.groups, M.groupsHidden, M.readAt = rows, groups, #groups, HPI.Now()
  M.groupRowsCache = nil
  M.delisted = delisted
  if delisted > 0 then local pr = probe(); pr.delisted = math.max(tonumber(pr.delisted) or 0, delisted) end
  M.rowsCache = nil

  if not M.refreshPending and not (M.statusHold and HPI.Now() < M.statusHold) then
    M.status = #rows > 0 and (#rows .. " players looking for a group.") or WAITING
  end


  local probes = HPI.db and HPI.db.probes
  if type(probes) == "table" then
    local r = type(probes.lfmRead) == "table" and probes.lfmRead or {}
    probes.lfmRead = r
    r.reads, r.rows, r.t = (r.reads or 0) + 1, #rows, HPI.Now()
    r.max = math.max(r.max or 0, #rows)
  end
  return true
end



M.ROWS_KEEP = 1.5
function M.Dirty() M.rowsCache = nil end




M.KNOWN_KEEP = 60
M.knownCache = {}
function M.KnowOn() return not HPI.FeatureOn or HPI.FeatureOn("lfmKnow") end
function M.Known(r)
  if type(r) ~= "table" or not M.KnowOn() then return nil end
  local key = r.key or r.rawKey
  if type(key) ~= "string" then return nil end
  local now = HPI.Now()
  local c = M.knownCache[key]
  if c and now - c.t < M.KNOWN_KEEP then return c.k or nil end
  local k, any = {}, false
  if type(HPI.Stars) == "function" then
    local ok, s = pcall(HPI.Stars, HPI.db, key, now)
    if ok and type(s) == "table" and num(s.avg) then k.stars = s; any = true end
  end
  local G = HPI.db and HPI.db.groups
  local by = type(G) == "table" and type(G.by) == "table" and G.by[key]
  if type(by) == "table" and num(by.n) and by.n > 0 then
    k.runs, k.last, k.place = by.n, num(by.last) and by.last or nil, plain(by.place, "string")
    any = true
  end
  if type(HPI.InteractSummaryFor) == "function" and type(HPI.InteractShortLine) == "function" then
    local ok, s = pcall(HPI.InteractSummaryFor, key, now)
    local ok2, line = pcall(HPI.InteractShortLine, ok and s or nil, now)
    if ok2 and type(line) == "table" and type(line.text) == "string" and line.text ~= "" then k.dealings = line.text; any = true end
  end
  M.knownCache[key] = { t = now, k = any and k or false }
  return any and k or nil
end



M.SORT_KEYS = { score = true, ilvl = true, ench = true, stars = true, name = false, spec = false }
function M.SortGet()
  local s = M.Settings().sort
  if type(s) ~= "table" or M.SORT_KEYS[s.key] == nil then return "score", true end
  return s.key, s.desc ~= false
end
function M.SortSet(key)
  if M.SORT_KEYS[key] == nil then return false end
  local cur, desc = M.SortGet()
  if cur == key then desc = not desc else desc = M.SORT_KEYS[key] end
  M.Settings().sort = { key = key, desc = desc }
  M.Dirty()
  return true
end
function M.SortValue(r, key)
  local i = type(r.info) == "table" and r.info or nil
  if key == "score" then return i and num(i.score) and i.score or nil
  elseif key == "ilvl" then return i and num(i.ilvl) and i.ilvl or nil
  elseif key == "ench" then return i and num(i.x) and num(i.y) and i.y > 0 and i.x / i.y or nil
  elseif key == "stars" then local k = M.Known(r); return k and k.stars and k.stars.avg or nil
  elseif key == "name" then return tostring(r.name or ""):lower()
  elseif key == "spec" then
    local s = (i and i.spec) or (type(r.card) == "table" and r.card.spec) or nil
    return type(s) == "string" and s ~= "" and s:lower() or nil
  end
  return nil
end
function M.Rows()
  local now = HPI.Now()
  if M.rowsCache and M.rowsAt and now - M.rowsAt < M.ROWS_KEEP and M.rowsFrom == M.results then return M.rowsCache end
  local rows = {}
  for _, result in ipairs(M.results) do
    local detail
    for _, m in ipairs(result.members) do
      if m.name and M.NameKey(m.name) == M.NameKey(result.name) then detail = m; break end
    end
    if not detail then for _, m in ipairs(result.members) do if m.leader then detail = m; break end end end
    local row = M.Player(result.name, detail)
    row.id, row.count, row.comment, row.members = result.id, result.count, result.comment, result.members
    row.activities = result.activities
    row.verdict, row.reasons = M.Evaluate(row)
    row.score = row.info and row.info.score or nil
    rows[#rows+1] = row
  end
  table.sort(rows, function(a, b)
    local la, lb = HPI.LevelBand(a.level), HPI.LevelBand(b.level)
    if la ~= lb then return la > lb end
    local x, y = a.score or -1, b.score or -1
    if x ~= y then return x > y end
    return tostring(a.name) < tostring(b.name)
  end)
  for i, r in ipairs(rows) do r.rank = r.score and i or nil; r.order = i end

  local key, desc = M.SortGet()
  if key ~= "score" or not desc then
    local val = {}
    for _, r in ipairs(rows) do val[r] = M.SortValue(r, key) end
    table.sort(rows, function(a, b)
      local x, y = val[a], val[b]
      if (x == nil) ~= (y == nil) then return y == nil end
      if x ~= nil and x ~= y then if desc then return x > y else return x < y end end
      return a.order < b.order
    end)
  end
  M.rowsCache, M.rowsAt, M.rowsFrom = rows, now, M.results
  return rows
end






M.find = ""
M.FIND_MAX = 40
function M.FindOn() return not HPI.FeatureOn or HPI.FeatureOn("lfmFind") end
function M.FindWords(text)
  local out = {}
  if type(text) ~= "string" then return out end
  for w in text:lower():gmatch("%S+") do out[#out + 1] = w end
  return out
end
function M.FindMatch(r, words)
  if type(words) ~= "table" or #words == 0 then return true end
  if type(r) ~= "table" then return false end
  local parts = { type(r.name) == "string" and r.name or "", type(r.comment) == "string" and r.comment or "" }
  if type(r.activities) == "table" then
    for _, a in ipairs(r.activities) do if type(a) == "string" then parts[#parts + 1] = a end end
  end
  local hay = table.concat(parts, " "):lower()
  for _, w in ipairs(words) do if not hay:find(w, 1, true) then return false end end
  return true
end

function M.FindNow() return M.FindOn() and M.FindWords(M.find) or {} end

function M.SetFind(text)
  text = type(text) == "string" and text or ""
  text = (text:gsub("^%s+", "")):gsub("%s+$", "")
  if #text > M.FIND_MAX then text = text:sub(1, M.FIND_MAX) end
  if text == M.find then return false end
  M.find = text
  M.rowsCache, M.groupRowsCache = nil, nil
  return true
end





M.DUNGEON_MAX = 40
function M.DungeonFilterOn() return not HPI.FeatureOn or HPI.FeatureOn("lfmDungeon") end
local function dungeonSet()
  local s = M.Settings()
  if type(s.dungeons) ~= "table" then s.dungeons = {} end
  return s.dungeons
end

function M.DungeonPicked()
  if not M.DungeonFilterOn() then return nil end
  local set = dungeonSet()
  for k, v in pairs(set) do if type(k) == "string" and v == true then return set end end
  return nil
end
function M.DungeonMatch(r, set)
  if type(set) ~= "table" then return true end
  local acts = type(r) == "table" and r.activities or nil
  if type(acts) ~= "table" or #acts == 0 then return true end
  for _, a in ipairs(acts) do if set[a] == true then return true end end
  return false
end

function M.DungeonToggle(name)
  if type(name) ~= "string" or name == "" or not M.DungeonFilterOn() then return false end
  local set = dungeonSet()
  if set[name] then set[name] = nil
  else
    local n = 0
    for _ in pairs(set) do n = n + 1 end
    if n >= M.DUNGEON_MAX then return false end
    set[name] = true
  end
  M.Dirty()
  return true
end
function M.DungeonClear()
  M.Settings().dungeons = {}
  M.Dirty()
end



function M.DungeonChoices()
  local out = {}
  if not M.DungeonFilterOn() then return out end
  local count, set, words = {}, dungeonSet(), M.FindNow()
  local function add(list)
    for _, r in ipairs(type(list) == "table" and list or {}) do
      if type(r) == "table" and type(r.activities) == "table" and M.FindMatch(r, words) then
        local seen = {}
        for _, a in ipairs(r.activities) do
          if type(a) == "string" and a ~= "" and not seen[a] then seen[a] = true; count[a] = (count[a] or 0) + 1 end
        end
      end
    end
  end
  add(M.results)
  if #words > 0 then add(M.groups) end
  for k, v in pairs(set) do if type(k) == "string" and v == true and not count[k] then count[k] = 0 end end
  for name, n in pairs(count) do out[#out + 1] = { name = name, n = n, on = set[name] == true } end
  table.sort(out, function(a, b)
    if a.n ~= b.n then return a.n > b.n end
    return a.name < b.name
  end)
  return out
end

function M.GroupRoleCounts(members)
  local c, known = { tank = 0, healer = 0, dps = 0 }, 0
  for _, m in ipairs(type(members) == "table" and members or {}) do
    local role = M.NormRole(m.role)
    if role and c[role] then c[role] = c[role] + 1; known = known + 1 end
  end
  return c, known
end


function M.GroupRows(words, ownId)
  local now = HPI.Now()
  if M.groupRowsCache and M.groupRowsFrom == M.groups and M.groupRowsFind == M.find and M.groupRowsAt and
    now - M.groupRowsAt < M.ROWS_KEEP then return M.groupRowsCache end
  local out = {}
  for _, g in ipairs(M.groups or {}) do
    if not (ownId and g.id == ownId) and M.FindMatch(g, words) then
      local detail
      for _, m in ipairs(g.members) do if m.leader then detail = m; break end end
      local row = M.Player(g.name, detail)
      row.id, row.count, row.comment, row.members, row.activities = g.id, g.count, g.comment, g.members, g.activities
      row.group = true
      row.score = row.info and row.info.score or nil
      out[#out + 1] = row
    end
  end
  table.sort(out, function(a, b)
    if a.count ~= b.count then return a.count > b.count end
    return tostring(a.name) < tostring(b.name)
  end)
  M.groupRowsCache, M.groupRowsAt, M.groupRowsFrom, M.groupRowsFind = out, now, M.groups, M.find
  return out
end






M.NEED = { tank = 1, healer = 1, dps = 3 }
local ROLE_ORDER = { "tank", "healer", "dps" }
function M.NormRole(v)
  v = plain(v, "string")
  if not v then return nil end
  v = v:lower()
  if v == "damager" or v == "damage" then return "dps" end
  if v == "heal" or v == "healer" then return "healer" end
  if v == "tank" or v == "dps" then return v end
  return nil
end
local function rolesProbe(field)
  local probes = HPI.db and HPI.db.probes
  if type(probes) ~= "table" then return end
  local r = type(probes.lfmRoles) == "table" and probes.lfmRoles or {}
  probes.lfmRoles = r
  r[field] = (tonumber(r[field]) or 0) + 1
end
local function oneRole(t)
  local found
  for _, k in ipairs(ROLE_ORDER) do
    local v = t[k == "healer" and "healer" or k]
    if k == "healer" and v == nil then v = t.heal end
    if k == "dps" and v == nil then v = t.damager or t.damage end
    if v == true then if found then return nil, true end; found = k end
  end
  return found, false
end

local function ownRole()
  local t = type(C_LFGList) == "table" and call(C_LFGList.GetRoles) or nil
  if type(t) == "table" then
    local r = oneRole(t)
    if r then return r, "your listed role", nil, "listed" end
  end
  local _, tank, heal, dps = call(GetLFGRoles)
  if type(tank) == "boolean" then
    local r = oneRole({ tank = tank, healer = heal == true, dps = dps == true })
    if r then return r, "your listed role", nil, "listed" end
  end
  local st = call(HPI.OwnSpecState)
  local spec = type(st) == "table" and plain(st.spec, "string") or nil
  if spec then
    local set = call(HPI.RolesOfSpec, st.class, spec)
    if type(set) == "table" then
      local r, many = oneRole(set)
      if r then return r, "your spec, " .. spec, nil, "spec" end
      if many then
        local o = {}
        for _, k in ipairs(ROLE_ORDER) do if set[k] or (k == "healer" and set.heal) then o[#o + 1] = k end end
        return nil, nil, "your spec plays " .. table.concat(o, " or "), nil
      end
    end
  end
  return nil, nil, nil, nil
end
local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end
local function joinRoles(list)
  local words = {}
  for _, k in ipairs(list) do words[#words + 1] = k == "tank" and "tanks" or k == "healer" and "healers" or "dps" end
  if #words <= 1 then return words[1] or "" end
  return table.concat(words, ", ", 1, #words - 1) .. " and " .. words[#words]
end

local function ownListing(tokens)
  if lfg("HasActiveEntryInfo") ~= true then return nil end
  local leaderKey
  for _, tok in ipairs(tokens) do
    if call(UnitIsGroupLeader, tok) == true or (#tokens == 1) then
      local n, r = call(UnitName, tok)
      n = plain(n, "string")
      if n then leaderKey = M.NameKey(n .. ((plain(r, "string") or "") ~= "" and ("-" .. r) or "")) end
      break
    end
  end
  if not leaderKey then return nil end
  for _, res in ipairs(M.results) do if M.NameKey(res.name) == leaderKey then return res end end
  for _, res in ipairs(M.groups or {}) do if M.NameKey(res.name) == leaderKey then return res end end
end
function M.GroupRoles()
  local s = M.Settings()
  local g = { tank = 0, healer = 0, dps = 0, unknown = 0, need = {}, mode = "all" }
  if s.autoRoles ~= true then
    g.mode, g.manual = "manual", true
    local picked = {}
    for _, k in ipairs(ROLE_ORDER) do if type(s.roles) == "table" and s.roles[k] then picked[#picked + 1] = k; g.need[k] = 1 end end
    g.line = #picked > 0 and ("Roles picked by you: " .. table.concat(picked, ", ") .. ".") or
      "Roles picked by you: none, so every role shows."
    if #picked == 0 then g.mode = "all" end
    return g
  end
  if call(IsInRaid) == true then g.line = "In a raid: showing every role."; return g end
  local n = call(GetNumSubgroupMembers)
  n = num(n) and math.max(0, math.min(4, math.floor(n))) or 0
  local tokens = { "player" }
  for i = 1, n do tokens[#tokens + 1] = "party" .. i end
  g.size = #tokens
  local listing = ownListing(tokens)
  g.ownListingId = listing and listing.id or nil
  local counted = false
  if listing and #listing.members == #tokens then
    local c, ok = { tank = 0, healer = 0, dps = 0 }, true
    for _, m in ipairs(listing.members) do
      local r = M.NormRole(m.role)
      if r then c[r] = c[r] + 1 else ok = false end
    end
    if ok then g.tank, g.healer, g.dps, g.from, counted = c.tank, c.healer, c.dps, "listing", true; rolesProbe("listing") end
  end
  local selfWords, ambiguous
  if not counted then
    g.from = "units"
    for _, tok in ipairs(tokens) do
      local r = M.NormRole(call(UnitGroupRolesAssigned, tok))
      if r then rolesProbe("assigned")
      elseif tok == "player" then
        local how, src
        r, how, ambiguous, src = ownRole()
        if r then selfWords = how; rolesProbe(src) end
      end
      if r then g[r] = g[r] + 1 else g.unknown = g.unknown + 1; rolesProbe("unknown") end
    end
  end
  local counts = plural(g.tank, "tank", "tanks") .. ", " .. plural(g.healer, "healer", "healers") .. ", " .. g.dps .. " dps"
  if #tokens == 1 then
    local mine
    for _, k in ipairs(ROLE_ORDER) do if g[k] == 1 then mine = k end end
    if not mine then
      g.line = "Just you: your role can't be read" .. (ambiguous and (" (" .. ambiguous .. ")") or "") .. ". Showing every role."
      return g
    end
    selfWords = selfWords or (g.from == "listing" and "your listing" or "your group role")
    g.mode = "need"
    local list = {}
    for _, k in ipairs(ROLE_ORDER) do local need = math.max(0, M.NEED[k] - g[k]); if need > 0 then g.need[k] = need; list[#list + 1] = k end end
    g.line = "Just you: " .. mine .. " (" .. selfWords .. "). Showing " .. joinRoles(list) .. "."
    return g
  end
  if g.unknown > 0 then
    g.line = "Your group: " .. counts .. "; " .. plural(g.unknown, "member's role", "members' roles") ..
      " can't be read. Showing every role."
    return g
  end
  local list = {}
  for _, k in ipairs(ROLE_ORDER) do local need = math.max(0, M.NEED[k] - g[k]); if need > 0 then g.need[k] = need; list[#list + 1] = k end end
  if #list == 0 then g.line = "Your group has every role (" .. counts .. "). Showing every role."; return g end
  g.mode = "need"
  g.line = "Your group: " .. counts .. ". Showing " .. joinRoles(list) .. "."
  return g
end






local function rolesOf(r)
  local out = {}
  for _, m in ipairs(r.members or {}) do
    local role = M.NormRole(m.role)
    if role then out[role] = true end
    if type(m.roles) == "string" then for k in m.roles:gmatch("[^+]+") do local x = M.NormRole(k); if x then out[x] = true end end end
  end
  if r.role then out[r.role] = true end
  if type(r.roleText) == "string" then for k in r.roleText:gmatch("[^+]+") do local x = M.NormRole(k); if x then out[x] = true end end end
  return out
end
M.RolesOf = rolesOf
function M.VisibleRows()
  local rows = M.Rows()
  local okRoles, g = pcall(M.GroupRoles)
  if not okRoles or type(g) ~= "table" then
    g = { mode = "all", need = {}, line = "Your group's roles could not be read. Showing every role." }
  end



  local out, why = {}, { role = 0, filter = 0, by = {}, order = {}, picked = {}, pickedOrder = {}, pickedShown = 0,
    noClass = 0, total = #rows, find = 0, dungeon = 0 }
  local fwords = M.FindNow()
  local dset = M.DungeonPicked()
  local finding = #fwords > 0
  local classes = M.Settings().classes
  local anyClass = type(classes) == "table" and next(classes) ~= nil
  local function count(t, order, words)
    if t[words] == nil then t[words] = 0; order[#order + 1] = words end
    t[words] = t[words] + 1
  end
  for _, r in ipairs(rows) do
    local keep, by = true, nil
    if g.ownListingId and r.id == g.ownListingId then keep = nil
    elseif finding and not M.FindMatch(r, fwords) then keep = nil; why.find = why.find + 1
    elseif dset and not M.DungeonMatch(r, dset) then keep, by = false, "dungeon"
    elseif g.mode == "need" or g.mode == "manual" then
      local offered, known, any = rolesOf(r), false, false
      for role in pairs(offered) do known = true; if g.need[role] then any = true end end
      if known and not any then keep, by = false, "role" end
    end
    if keep and r.verdict == "fail" then

      local other = false
      for _, why in ipairs(r.reasons or {}) do if why ~= "a wanted role" then other = true end end
      if other then keep, by = false, "filter" end
    end
    local mine = anyClass and r.class ~= nil and classes[r.class] == true
    if keep then
      out[#out + 1] = r
      if mine then why.pickedShown = why.pickedShown + 1 end
      if anyClass and not r.class then why.noClass = why.noClass + 1 end
    elseif keep == false then
      why[by] = why[by] + 1
      local words = M.HideReason(r, by, anyClass and classes or nil)
      if mine then count(why.picked, why.pickedOrder, words) else count(why.by, why.order, words) end
    end
  end

  local okAsk, asking = pcall(M.AskingRows, rows)
  asking = okAsk and asking or {}
  if #asking > 0 then
    local is, rest = {}, {}
    for _, r in ipairs(asking) do is[r] = true end
    for _, r in ipairs(out) do if not is[r] then rest[#rest + 1] = r end end
    why.asking = #asking
    why.askingRows = asking
    out = rest
  end

  if finding then
    local groups = M.GroupRows(fwords, g.ownListingId)
    if dset then
      local cut = {}
      for _, r in ipairs(groups) do if M.DungeonMatch(r, dset) then cut[#cut + 1] = r end end
      groups = cut
    end
    local all = {}
    for _, r in ipairs(groups) do all[#all + 1] = r end
    for _, r in ipairs(out) do all[#all + 1] = r end
    why.findText, why.findGroups, why.findPlayers = M.find, #groups, #out
    why.findOther = why.find + math.max(0, (tonumber(M.groupsHidden) or 0) - #groups)
    out = all
  end
  if why.askingRows then
    local all = {}
    for _, r in ipairs(why.askingRows) do all[#all + 1] = r end
    for _, r in ipairs(out) do all[#all + 1] = r end
    out, why.askingRows = all, nil
  end
  return out, why.role + why.filter + why.dungeon, g, why
end


local ROLE_WORD = { tank = "tank", healer = "healer", dps = "dps" }
function M.HideReason(r, by, classes)
  if by == "dungeon" then return "listed for other dungeons" end
  if classes and r.class and not classes[r.class] then return "other classes" end
  if by == "role" then
    local offered, list = rolesOf(r), {}
    for _, k in ipairs({ "tank", "healer", "dps" }) do if offered[k] then list[#list + 1] = ROLE_WORD[k] end end
    if #list == 0 then return "not a role you need" end
    return "listed as " .. table.concat(list, " and ") .. " only"
  end
  local found = {}
  for _, why in ipairs(r.reasons or {}) do
    local n = why:match("^level (%d+)%+$")
    if n then found.level = "under level " .. n end
    n = why:match("^ChaseScore ([%d%.]+)%+$")
    if n then found.score = "ChaseScore under " .. n end
    n = why:match("^item level ([%d%.]+)%+$")
    if n then found.ilvl = "item level under " .. n end
    if why:find("^enchanted gear") then found.ench = "too few enchants" end
    if why == "a previously seen player" then found.seen = "never seen by you" end
    if why == "an allowed class" then found.class = "other classes" end
    if why == "a wanted role" then found.role = "not a role you picked" end
  end
  return found.class or found.level or found.score or found.ilvl or found.ench or found.seen or found.role or
    "below your filters"
end



function M.HiddenLine(why, groups)
  if type(why) ~= "table" or type(why.by) ~= "table" then return "" end
  local s, parts = M.Settings(), {}
  local picked = {}
  for _, c in ipairs(M.CLASS_ORDER) do if type(s.classes) == "table" and s.classes[c] then picked[#picked + 1] = c end end
  local function list(t, order)
    local n, bits = 0, {}
    for _, w in ipairs(order) do
      n = n + t[w]
      if w == "other classes" then
        bits[#bits + 1] = t[w] .. (t[w] == 1 and " player of another class" or " players of other classes")
      else bits[#bits + 1] = t[w] .. " " .. w end
    end
    return n, table.concat(bits, ", ")
  end
  local pn, pwords = list(why.picked or {}, why.pickedOrder or {})
  local on, owords = list(why.by, why.order or {})
  if #picked > 0 then
    local one = #picked == 1 and M.ClassWord(picked[1]) or nil
    if pn > 0 then
      parts[#parts + 1] = pn .. " " .. (one and (one .. (pn == 1 and "" or "s")) or
        (pn == 1 and "player of your classes" or "players of your classes")) .. " hidden: " .. pwords .. "."
    elseif (why.pickedShown or 0) > 0 then
      local n = why.pickedShown
      parts[#parts + 1] = (n == 1 and "The 1 listed " or ("All " .. n .. " listed ")) ..
        (one and (one .. (n == 1 and "" or "s")) or (n == 1 and "player of your classes" or "players of your classes")) ..
        (n == 1 and " is shown." or " are shown.")
    else
      parts[#parts + 1] = "No " .. (one and (one .. "s") or "players of your classes") .. " in the game's list right now."
    end
    if on > 0 then parts[#parts + 1] = "Also hidden: " .. owords .. "." end
    if (why.noClass or 0) > 0 then
      parts[#parts + 1] = why.noClass .. " shown with no class from the game."
    end
  elseif on > 0 then
    parts[#parts + 1] = "Hidden: " .. owords .. "."
  end
  groups = tonumber(groups) or 0
  if why.findText then
    local line = 'Search "' .. why.findText .. '": ' .. plural(why.findGroups or 0, "group", "groups") .. " and " ..
      plural(why.findPlayers or 0, "player", "players") .. " match."
    local other = why.findOther or 0
    if other > 0 then line = line .. " " .. other .. (other == 1 and " other listing does not." or " other listings do not.") end
    table.insert(parts, 1, line)
  elseif groups > 0 then
    parts[#parts + 1] = groups .. (groups == 1 and " group looking for more is not shown." or " groups looking for more are not shown.")
  end
  local gone = tonumber(M.delisted) or 0
  if gone > 0 then
    parts[#parts + 1] = gone .. (gone == 1 and " player has left the game's list since the search." or
      " players have left the game's list since the search.")
  end
  return table.concat(parts, " ")
end


M.CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local function classWord(c) return c:sub(1, 1) .. c:sub(2):lower() end
M.ClassWord = classWord
function M.ActiveFilters(g)
  local s, out = M.Settings(), {}
  g = g or select(2, pcall(M.GroupRoles))
  if type(g) == "table" and (g.mode == "need" or g.mode == "manual") then
    local list = {}
    for _, k in ipairs(ROLE_ORDER) do if g.need and g.need[k] then list[#list + 1] = k end end
    if #list > 0 then out[#out + 1] = "roles: " .. table.concat(list, ", ") .. (g.mode == "need" and " (what your group lacks)" or "") end
  end
  local cl = {}
  for _, c in ipairs(M.CLASS_ORDER) do if type(s.classes) == "table" and s.classes[c] then cl[#cl + 1] = classWord(c) end end
  if #cl > 0 then out[#out + 1] = "classes: " .. table.concat(cl, ", ") end
  if num(s.minScore) and s.minScore > 0 then out[#out + 1] = "ChaseScore " .. s.minScore .. "+" end
  if num(s.minIlvl) and s.minIlvl > 0 then out[#out + 1] = "item level " .. s.minIlvl .. "+" end
  if num(s.minLevel) and s.minLevel > 0 then out[#out + 1] = "level " .. s.minLevel .. "+" end
  if s.requireEnchants then out[#out + 1] = "enchanted gear " .. tostring(s.minEnchantPct) .. "%+" end
  if s.onlySeen then out[#out + 1] = "seen before" end
  local dset = M.DungeonPicked()
  if dset then
    local dl = {}
    for k, v in pairs(dset) do if type(k) == "string" and v == true then dl[#dl + 1] = k end end
    table.sort(dl)
    out[#out + 1] = "dungeons: " .. table.concat(dl, ", ")
  end
  return out
end

function M.ShowEveryone()
  local s = M.Settings()
  s.autoRoles, s.roles, s.classes = false, {}, {}
  s.minScore, s.minIlvl, s.minLevel, s.requireEnchants, s.onlySeen = 0, 0, 0, false, false
  s.dungeons = {}
  M.Dirty()
end
local function paint() if HPI.LFMView and HPI.LFMView.Paint then HPI.LFMView.Paint() end end
local function canComputeNow()
  return call(HPI.CanCompute) == true and call(InCombatLockdown) == false and call(UnitAffectingCombat, "player") == false
end








M.REFRESH_WAIT = 10

function M.ParseArgs(shape)
  if type(shape) ~= "string" or shape == "" then return nil end
  local out, n = {}, 0
  for tok in shape:gmatch("%S+") do
    n = n + 1
    local num = tok:match("^n(%-?[%d%.]+)$")
    if num and tonumber(num) then out[n] = tonumber(num)
    elseif tok == "btrue" then out[n] = true
    elseif tok == "bfalse" then out[n] = false
    elseif tok == "u" then out[n] = nil
    else
      local body = tok:match("^t{(.*)}$")
      if not body then return nil end
      local list = {}
      for part in body:gmatch("[^,]+") do
        local v = tonumber(part)
        if not v or part:find("+", 1, true) then return nil end
        list[#list + 1] = v
      end
      out[n] = list
    end
  end
  if n == 0 then return nil end
  out.n = n
  return out
end
local function refreshProbe(field)
  local probes = HPI.db and HPI.db.probes
  if type(probes) ~= "table" then return nil end
  local r = type(probes.lfmRefresh) == "table" and probes.lfmRefresh or {}
  probes.lfmRefresh = r
  if field then r[field] = (tonumber(r[field]) or 0) + 1 end
  r.t = HPI.Now()
  return r
end

function M.SearchToRepeat()
  if M.blizArgs then return M.blizArgs, "Session" end
  local b = HPI.db and HPI.db.probes and HPI.db.probes.lfmBliz
  local saved = type(b) == "table" and M.ParseArgs(b.args) or nil
  if saved then return saved, "Saved" end
  local active = lfg("HasActiveEntryInfo") == true and lfg("GetActiveEntryInfo") or nil
  local id = type(active) == "table" and (type(active.activityIDs) == "table" and active.activityIDs[1] or active.activityID)
  if num(id) then
    local info = lfg("GetActivityInfoTable", id)
    local cat = type(info) == "table" and num(info.categoryID) and info.categoryID or nil
    if cat then return { n = 7, cat, 0, 0, nil, false, nil, { id } }, "Listing" end
  end
  return nil, nil
end
M.STATUS_HOLD = 30
local function settle(text, field)
  local pend = M.refreshPending
  M.refreshPending = nil
  M.statusHold = HPI.Now() + M.STATUS_HOLD
  if pend and pend.timer and pend.timer.Cancel then pcall(pend.timer.Cancel, pend.timer) end
  M.status = text
  if field then refreshProbe(field) end
end
M.NO_SEARCH = "No search to repeat yet: search once in the game's Group Finder, then Refresh repeats that search."
function M.Search()
  local args, via = M.SearchToRepeat()
  refreshProbe("via" .. (via or "None"))
  if not args then M.status, M.statusHold = M.NO_SEARCH, HPI.Now() + M.STATUS_HOLD; return false end
  local pend = { at = HPI.Now() }
  M.refreshPending = pend
  M.status = "Searching the game's Group Finder (the same search as its window)..."
  local ok, accepted = M.OwnSearch(unpack(args, 1, args.n))
  if M.refreshPending ~= pend then return ok end
  if not ok then settle("The game refused the search (an error). Showing the last list it gave.", "refused"); return false end
  if accepted == false then settle("The game refused the search. Showing the last list it gave.", "refused"); return false end
  if C_Timer and type(C_Timer.NewTimer) == "function" then
    pend.timer = C_Timer.NewTimer(M.REFRESH_WAIT, timerGuard("LFM refresh wait", function()
      if M.refreshPending ~= pend then return end
      settle("No answer from the game in " .. M.REFRESH_WAIT .. " s. Showing the last list it gave; try Refresh again.", "noAnswer")
      paint()
    end))
  end
  return true
end
function M.RefreshBlocked()
  if not M.refreshPending then return end
  settle("The game blocked ChaseScore's search. Use the Group Finder's own Refresh; this list follows it.", "blocked")
  paint()
end
function M.RefreshAnswered(failed)
  if not M.refreshPending then return end
  if failed then settle("The game says the search failed. Showing the last list it gave.", "failed")
  else
    local n = #M.results
    settle(n .. (n == 1 and " player" or " players") .. " looking for a group (searched just now).", "answered")
  end
end
local function restartReads()

  if type(HPI.InspectRetryGroup) == "function" then call(HPI.InspectRetryGroup) end
  if not canComputeNow() then return end
  for _, e in pairs(M.screening) do
    if e.token and e.state ~= "kicked" and e.state ~= "left" and e.state ~= "passed" then
      e.lastQueue = HPI.Now(); call(HPI.Enqueue, e.token, 0)
    end
  end
end
function M.Refresh(how)
  if not M.open then return false end
  probe()
  local click = how == "click"
  if click then refreshProbe("clicks"); restartReads() end
  local api = C_LFGList
  if type(api) ~= "table" or type(api.GetSearchResults) ~= "function" or type(api.GetSearchResultInfo) ~= "function" then
    M.results, M.status = {}, UNAVAILABLE; paint(); return false
  end
  if M.probing then M.status = "Probing the game's list..."; paint(); return true end
  local ok = M.ReadResults()
  if click then M.Search() end
  paint()
  return ok == true
end
local function partyAPI(name, ...)
  local fn = type(C_PartyInfo) == "table" and C_PartyInfo[name]
  if type(fn) ~= "function" then fn = _G[name] end
  if type(fn) ~= "function" then return false end
  local ok, result = pcall(fn, ...)
  return ok and result ~= false
end




local function screenKey(name)
  local k = M.NameKey(name)
  if k then return k end
  name = plain(name, "string")
  if name and name ~= "" then return "~" .. name:lower() end
end
M.ScreenKey = screenKey
local function newScreen(name, ours, key)
  key = key or screenKey(name)
  if not key then return end
  local e = { name = name, key = key, invitedAt = HPI.Now(), state = "invited", invitedByUs = ours == true }
  M.screening[key] = e
  return e
end
function M.Invite(name)
  if not screenKey(name) then return false end
  local ok = partyAPI("InviteUnit", name)
  probe().inviteErrored = not ok
  if ok then newScreen(name, true) end
  paint()
  return ok
end




M.WARN_STARS = 2
local function dayWords(t)
  local d = rawget(_G, "date") or (type(os) == "table" and os.date) or nil
  local ok, w = pcall(d or tostring, "%d %b", t)
  w = ok and type(w) == "string" and w or "earlier"
  return (w:gsub("^0", ""))
end
M.DayWords = dayWords
function M.WarnOn() return not HPI.FeatureOn or HPI.FeatureOn("lfmWarn") end
function M.InviteWarn(name)
  if not M.WarnOn() then return nil end
  local parts = {}
  local _, key = findPlayer(name)
  key = key or M.RawKey(name)
  if type(key) == "string" and type(HPI.Stars) == "function" then
    local ok, s = pcall(HPI.Stars, HPI.db, key, HPI.Now())
    if ok and type(s) == "table" and num(s.avg) and s.avg <= M.WARN_STARS then
      local n = num(s.runs) and s.runs or 0
      parts[#parts + 1] = string.format("You rated them %.1f stars over %d %s.", s.avg, n, n == 1 and "run" or "runs")
    end
  end
  local kicked = M.Settings().kickedAt
  local t = kicked[screenKey(name) or ""] or (type(key) == "string" and kicked[key]) or nil
  if num(t) then parts[#parts + 1] = "You removed them from a group on " .. dayWords(t) .. "." end
  if #parts == 0 then return nil end
  return table.concat(parts, " ")
end
function M.InviteAsk(name)
  local w = M.InviteWarn(name)
  if not w then M.inviteAsk = nil; return M.Invite(name) end
  M.inviteAsk = { name = name, text = w }
  paint()
  return false, "warn"
end
function M.InviteConfirm()
  local a = M.inviteAsk
  M.inviteAsk = nil
  if a then return M.Invite(a.name) end
  paint()
  return false
end
function M.InviteCancel() M.inviteAsk = nil; paint() end







M.ADS_MAX, M.AD_CHARS, M.AD_AGAIN, M.AD_SENT_KEEP, M.AD_LOG = 10, 240, 86400, 300, 30
function M.AdsOn() return not HPI.FeatureOn or HPI.FeatureOn("lfmAds") end
local function adStore()
  local s = M.Settings()
  if type(s.ads) ~= "table" then s.ads = {} end
  if type(s.adSent) ~= "table" then s.adSent = {} end
  if type(s.adLog) ~= "table" then s.adLog = {} end
  return s
end
local function trim(v) return type(v) == "string" and ((v:gsub("^%s+", "")):gsub("%s+$", "")) or "" end
function M.AdPicked()
  local s = adStore()
  local i = tonumber(s.adPick)
  if not (i and type(s.ads[i]) == "table") then
    i = nil
    for j = 1, M.ADS_MAX do if type(s.ads[j]) == "table" then i = j; break end end
    s.adPick = i
  end
  return i and s.ads[i] or nil, i
end
function M.AdPick(i)
  local s = adStore()
  if type(s.ads[i]) ~= "table" then return false end
  s.adPick = i; paint()
  return true
end
function M.AdSet(i, name, text)
  if type(i) ~= "number" or i < 1 or i > M.ADS_MAX or i % 1 ~= 0 then return false end
  local s = adStore()
  name, text = trim(name), trim(text)
  if #text > M.AD_CHARS then text = text:sub(1, M.AD_CHARS) end
  if text == "" then s.ads[i] = nil
  else s.ads[i] = { name = name ~= "" and name:sub(1, 24) or ("Ad " .. i), text = text } end
  M.AdPicked()
  paint()
  return true
end
local function adKey(name) return screenKey(name) end
function M.AdSentTo(name)
  local k = adKey(name)
  local r = k and adStore().adSent[k] or nil
  return type(r) == "table" and r or nil
end
local function adRecord(name, ad, now)
  local s = adStore()
  s.adSent[adKey(name)] = { t = now, ad = ad.name }
  s.adLog[#s.adLog + 1] = { t = now, name = name, ad = ad.name }
  while #s.adLog > M.AD_LOG do table.remove(s.adLog, 1) end
  local n = 0
  for _ in pairs(s.adSent) do n = n + 1 end
  while n > M.AD_SENT_KEEP do
    local oldK, oldT
    for k, r in pairs(s.adSent) do if not oldT or (r.t or 0) < oldT then oldK, oldT = k, r.t or 0 end end
    s.adSent[oldK] = nil; n = n - 1
  end
end






M.WHISPER_KEEP, M.WHISPER_SHOW = 300, 86400
function M.WhisperedOn() return not HPI.FeatureOn or HPI.FeatureOn("lfmWhispered") end
function M.WhisperedTo(name)
  if not M.WhisperedOn() then return nil end
  local k = type(name) == "string" and screenKey(name) or nil
  local store = M.Settings().whispered
  local r = k and type(store) == "table" and store[k] or nil
  return type(r) == "table" and num(r.t) and r or nil
end
function M.NoteWhispered(name)
  if not M.WhisperedOn() then return false end
  name = plain(name, "string")
  local k = name and screenKey(name)
  if not k then return false end
  local s = M.Settings()
  if type(s.whispered) ~= "table" then s.whispered = {} end
  s.whispered[k] = { t = HPI.Now() }
  local n = 0
  for _ in pairs(s.whispered) do n = n + 1 end
  while n > M.WHISPER_KEEP do
    local oldK, oldT
    for key, r in pairs(s.whispered) do
      local t = type(r) == "table" and num(r.t) and r.t or 0

      if key ~= k and (not oldT or t < oldT) then oldK, oldT = key, t end
    end
    if not oldK then break end
    s.whispered[oldK] = nil; n = n - 1
  end
  paint()
  return true
end
HPI.OnOwnWhisper = function(name)
  local a, b = M.NoteWhispered(name), nil
  if M.WhisperReplied then b = M.WhisperReplied(name) end
  return a or b
end

function M.AdSend(name, again)
  if not M.AdsOn() then return false, "Ads are switched off." end
  if type(name) ~= "string" or not adKey(name) then return false, "No player." end
  local ad = M.AdPicked()
  if not ad then return false, "Write an ad first (the Ads button)." end
  local now = HPI.Now()
  local was = M.AdSentTo(name)
  if was and not again and num(was.t) and now - was.t < M.AD_AGAIN then
    M.adAsk = { name = name, text = 'You sent them "' .. tostring(was.ad) .. '" at ' .. M.ClockText(was.t) .. "." }
    paint()
    return false, "ask"
  end
  local sent, result = false, nil
  if type(SendChatMessage) == "function" then sent, result = pcall(SendChatMessage, ad.text, "WHISPER", nil, name) end
  if not sent or result == false then return false, "The whisper was refused." end
  adRecord(name, ad, now)
  M.AdUntick(name)
  paint()
  return true
end
function M.AdConfirm()
  local a = M.adAsk
  M.adAsk = nil
  if a then return M.AdSend(a.name, true) end
  paint()
  return false
end
function M.AdCancel() M.adAsk = nil; paint() end

M.adQueue = {}
function M.AdTicked(name)
  local k = adKey(name)
  for _, q in ipairs(M.adQueue) do if q.key == k then return true end end
  return false
end
function M.AdUntick(name)
  local k = adKey(name)
  for i, q in ipairs(M.adQueue) do if q.key == k then table.remove(M.adQueue, i); return true end end
  return false
end
function M.AdTick(name)
  if type(name) ~= "string" or not adKey(name) then return false end
  if not M.AdUntick(name) then M.adQueue[#M.adQueue + 1] = { key = adKey(name), name = name } end
  paint()
  return true
end
function M.AdTickCount() return #M.adQueue end

function M.AdNext()
  local q = M.adQueue[1]
  if not q then return false, "Nobody is ticked." end
  local ok, why = M.AdSend(q.name)
  if not ok and why ~= "ask" then return false, why end
  if why == "ask" then M.AdUntick(q.name) end
  return ok, q.name
end


function M.OwnListingWords()
  local ok, g = pcall(M.GroupRoles)
  if not ok or type(g) ~= "table" or not g.ownListingId then return nil end
  local mine
  for _, r in ipairs(M.results or {}) do if r.id == g.ownListingId then mine = r end end
  for _, r in ipairs(M.groups or {}) do if r.id == g.ownListingId then mine = r end end
  if not mine then return nil end
  local note = type(mine.comment) == "string" and mine.comment ~= "" and ('"' .. mine.comment .. '"') or "no description"
  return "Your listing in the game's list: " .. note .. ", " .. tostring(mine.count or 1) ..
    ((mine.count or 1) == 1 and " player. " or " players. ") .. (type(g.line) == "string" and g.line or "")
end


M.ASK_KEEP, M.ASK_MAX = 600, 5
M.asking = {}
function M.AskingOn() return not HPI.FeatureOn or HPI.FeatureOn("lfmAsking") end
local function askingPrune(now)
  local n = 0
  for k, a in pairs(M.asking) do
    if now - a.t > M.ASK_KEEP then M.asking[k] = nil else n = n + 1 end
  end
  while n > M.ASK_MAX do
    local oldK, oldT
    for k, a in pairs(M.asking) do if not oldT or a.t < oldT then oldK, oldT = k, a.t end end
    M.asking[oldK] = nil; n = n - 1
  end
  return n
end
function M.OnWhisper(sender)
  if not M.open or not M.AskingOn() then return false end
  sender = plain(sender, "string")
  local key = sender and screenKey(sender)
  if not key then return false end
  local shownName = sender:gsub("%-", " ")
  local old = M.asking[key]
  M.asking[key] = { name = old and old.name or shownName, t = HPI.Now(), n = (old and old.n or 0) + 1 }
  askingPrune(HPI.Now())
  M.Dirty(); paint()
  return true
end

function M.AskingRows(rows)
  local now = HPI.Now()
  if not M.AskingOn() or askingPrune(now) == 0 then return {} end
  local byKey = {}
  for _, r in ipairs(rows or {}) do local k = screenKey(r.name); if k then byKey[k] = r end end
  local out = {}
  for key, a in pairs(M.asking) do
    local r = byKey[key]
    if not r then r = M.Player(a.name); r.score = r.info and r.info.score or nil end
    r.asking = a.t
    out[#out + 1] = r
  end
  table.sort(out, function(x, y) if x.asking ~= y.asking then return x.asking > y.asking end return tostring(x.name) < tostring(y.name) end)
  return out
end








M.WHIS_KEEP, M.WHIS_MAX = 2 * 3600, 30
local function whisperStore(make)
  local c = rawget(_G, "ChaseScoreCharDB")
  if type(c) ~= "table" then
    if not make then return nil end
    c = {}
    ChaseScoreCharDB = c
  end
  local w = c.lfmWhispers
  if type(w) ~= "table" then
    if not make then return nil end
    w = {}
    c.lfmWhispers = w
  end
  return w
end
function M.WhispersOn() return not HPI.FeatureOn or HPI.FeatureOn("lfmWhispers") end

local function whisperShown(sender) return (sender:gsub("%-", " ")) end
local function whisperIsOwn(name)
  if type(HPI.InteractIsMine) == "function" and HPI.InteractIsMine(name) then return true end
  local own = type(HPI.OwnKeys) == "function" and HPI.OwnKeys() or {}
  local k = M.NameKey(name)
  for _, form in ipairs(own) do if k and M.NameKey(form) == k then return true end end
  if own.raw and k and M.NameKey(own.raw) == k then return true end

  local first = name:match("^([^%- ]+)")
  if first and type(HPI.MY_CHARS) == "table" then
    for _, n in ipairs(HPI.MY_CHARS) do
      if type(n) == "string" and n:lower() == first:lower() then return true end
    end
  end
  return false
end
local function whisperPrune(store, now)
  local n = 0
  for k, w in pairs(store) do
    if type(w) ~= "table" or not num(w.t) or now - w.t > M.WHIS_KEEP then store[k] = nil else n = n + 1 end
  end
  while n > M.WHIS_MAX do
    local oldK, oldT
    for k, w in pairs(store) do if not oldT or w.t < oldT then oldK, oldT = k, w.t end end
    if not oldK then break end
    store[oldK] = nil; n = n - 1
  end
  return n
end


function M.WhisperHeard(sender, flag)
  if not M.WhispersOn() then return false end
  sender = plain(sender, "string")
  local key = sender and screenKey(sender)
  if not key then return false end
  if type(flag) == "string" and flag:upper():find("GM", 1, true) then return false end
  if whisperIsOwn(sender) then return false end
  local store = whisperStore(true)
  if not store then return false end
  local now = HPI.Now()
  local w = store[key]
  store[key] = { name = w and w.name or whisperShown(sender), sender = sender, t = now,
    n = (w and num(w.n) and w.n or 0) + 1, r = w and num(w.r) and w.r or nil }
  whisperPrune(store, now)

  M.OnWhisper(sender)
  M.Dirty(); paint()
  if HPI.WhisperPanel and HPI.WhisperPanel.Paint then HPI.WhisperPanel.Paint() end
  return true
end

function M.WhisperReplied(name)
  name = plain(name, "string")
  local key = name and screenKey(name)
  local store = key and whisperStore(false)
  local w = store and store[key]
  if not w then return false end
  w.r = HPI.Now()
  M.Dirty(); paint()
  if HPI.WhisperPanel and HPI.WhisperPanel.Paint then HPI.WhisperPanel.Paint() end
  return true
end

function M.WhisperList()
  if not M.WhispersOn() then return {} end
  local store = whisperStore(false)
  if not store then return {} end
  local now = HPI.Now()
  local out = {}
  for key, w in pairs(store) do
    if type(w) == "table" and num(w.t) and now - w.t <= M.WHIS_KEEP then
      out[#out + 1] = { key = key, name = w.name, sender = w.sender or w.name, shown = w.name, t = w.t,
        n = num(w.n) and w.n or 1, r = num(w.r) and w.r or nil,
        state = (num(w.r) and w.r >= w.t) and "replied" or "pending" }
    end
  end
  table.sort(out, function(x, y) if x.t ~= y.t then return x.t > y.t end return x.key < y.key end)
  while #out > M.WHIS_MAX do out[#out] = nil end
  return out
end

function M.WhisperDismiss(name)
  name = plain(name, "string")
  local key = name and screenKey(name)
  if not key then return false end
  local store = whisperStore(false)
  local had = store and store[key] ~= nil or false
  if store then store[key] = nil end
  M.asking[key] = nil
  M.Dirty(); paint()
  if HPI.WhisperPanel and HPI.WhisperPanel.Paint then HPI.WhisperPanel.Paint() end
  return had
end

function M.WhispersClearReplied()
  local store = whisperStore(false)
  if not store then return 0 end
  local n = 0
  for key, w in pairs(store) do
    if type(w) == "table" and num(w.r) and num(w.t) and w.r >= w.t then store[key] = nil; n = n + 1 end
  end
  M.Dirty(); paint()
  if HPI.WhisperPanel and HPI.WhisperPanel.Paint then HPI.WhisperPanel.Paint() end
  return n
end
local function roster()
  local out, complete = {}, true
  local raid = call(IsInRaid)
  if type(raid) ~= "boolean" then return out, false end
  local n
  if raid then n = call(GetNumGroupMembers) else n = call(GetNumSubgroupMembers) end
  if not num(n) then return out, false end
  for i = 1, math.min(raid and 40 or 4, n) do
    local tok = (raid and "raid" or "party") .. i
    local name, second = call(UnitName, tok)
    local key = plain(name, "string") and HPI.NameParts(name, plain(second, "string"))
    if not key and plain(name, "string") and name ~= "" then key = "~" .. name end
    local guid = plain(call(UnitGUID, tok), "string")
    local own = plain(call(UnitGUID, "player"), "string")
    if not key or not guid then complete = false end
    if key and guid and guid ~= own then
      local sur = type(second) == "string" and second ~= "" and second or nil
      out[key:lower()] = { token = tok, guid = guid, name = name .. (sur and ("-" .. sur) or ""),
        shown = name .. (sur and ((type(HPI.NameSep) == "function" and call(HPI.NameSep) or " ") .. sur) or "") }
    end
  end
  return out, complete
end
local function canCompute()
  return call(HPI.CanCompute) == true and call(InCombatLockdown) == false and call(UnitAffectingCombat, "player") == false
end
local function fullRead(row)
  local p, c = row.player, row.card
  local ins = p and p.inspect
  if type(ins) ~= "table" or type(ins.items) ~= "table" or next(ins.items) == nil or not num(ins.t) then return false end
  if not c or c.partial ~= false or c.ilvlPartial or c.t ~= ins.t then return false end


  local slots = HPI.Rules and HPI.Rules.READ_SLOTS
  if type(slots) ~= "table" or not slots[1] then return false end
  for _, slot in ipairs(slots) do
    if type(ins.items[slot]) ~= "table" and not (type(ins.empty) == "table" and ins.empty[slot] == true) then return false end
    if (ins.present or {})[slot] and type(ins.items[slot]) ~= "table" then return false end
  end
  if row.shared then return HPI.Now() >= ins.t and HPI.Now() - ins.t < 3600 end
  return ins.t >= sessionStart and ins.t <= HPI.Now()
end


local function detailFor(e)
  if not e.token then return { role = e.lastRole, class = e.lastClass, level = e.lastLevel } end
  local _, class = call(UnitClass, e.token)
  local role, level = call(UnitGroupRolesAssigned, e.token), call(UnitLevel, e.token)
  if plain(class, "string") then e.lastClass = class end
  if num(level) and level > 0 then e.lastLevel = level end
  if plain(role, "string") then e.lastRole = role end
  return { role = role, class = class, level = level }
end

function M.CanRemove(e, members)
  if not e or e.keep then return false, "kept" end

  if type(HPI.InteractIsMine) ~= "function" then return false, "own-character check unavailable" end
  local okMine, mine = pcall(HPI.InteractIsMine, e.name)
  if not okMine or mine then return false, "own character" end
  if not e.invitedByUs and not M.Settings().screenAll then return false, "not invited here" end
  if call(UnitIsGroupLeader, "player") ~= true then return false, "not the group leader" end
  if not canCompute() then return false, "after combat" end
  local memberNow = (members or roster())[e.key or screenKey(e.name)]
  if not memberNow or memberNow.guid ~= e.guid then return false, "no longer in this group" end
  e.token = memberNow.token
  local row = M.Player(e.name, detailFor(e))
  if row.player and row.player.guid and row.player.guid ~= e.guid then return false, "stored identity differs from group member" end
  if not fullRead(row) then return false, "waiting for a full read" end
  local rel = call(HPI.ReadRelations, e.token, e.guid)
  local saved = row.player and row.player.rel or {}
  if saved.guild or saved.friend or saved.bnet or type(rel) == "table" and (rel.guild or rel.friend or rel.bnet) then
    return false, "guild member or friend"
  end
  if type(rel) ~= "table" or rel.guild ~= false or rel.friend ~= false then return false, "friend/guild status unknown" end
  local kicked = M.Settings().kickedAt[e.key or screenKey(e.name)]
  if num(kicked) and HPI.Now() - kicked < 600 then return false, "already removed within 10 minutes" end
  local verdict, reasons = M.Evaluate(row)
  if verdict ~= "fail" then return false, verdict == "pass" and "passes filters" or "waiting for filter data" end
  return true, table.concat(reasons, ", ")
end
function M.Reason(reason)
  local template = M.Settings().reasonText
  if type(template) ~= "string" or template == "" then template = DEFAULT_REASON end

  return (template:gsub("%%s", function() return reason end):gsub("[\r\n]", " "):gsub("|", "")):sub(1, 240)
end
local function cancelRemovalTimer(e)
  if e.removalTimer then e.removalTimer:Cancel(); e.removalTimer = nil end
end
local function clearRemoval(e)
  cancelRemovalTimer(e)
  e.removingGUID, e.removeBy = nil, nil
end
local function watchRemoval(e)
  if M.open and e.removingGUID and not e.removalTimer and C_Timer and type(C_Timer.NewTimer) == "function" then
    e.removalTimer = C_Timer.NewTimer(math.max(0, e.removeBy - HPI.Now()), timerGuard("LFM removal", function()
      e.removalTimer = nil
      if M.open and e.removingGUID then M.Tick() end
    end))
  end
end
function M.Kick(name, hardware)
  local e = M.screening[screenKey(name)]
  if not e or not M.open or not M.Settings().autoKick or e.removingGUID or e.state == "kicked" or e.state == "left" then return false end
  if not hardware and (not e.deadline or HPI.Now() < e.deadline) then return false end
  local ok, reason = M.CanRemove(e)
  if not ok then e.deadline, e.manualKick, e.waiting = nil, nil, reason; paint(); return false end
  if not e.whispered then
    local sent, result = false, nil
    if type(SendChatMessage) == "function" then sent, result = pcall(SendChatMessage, M.Reason(reason), "WHISPER", nil, e.name) end
    if not sent or result == false then e.deadline, e.manualKick, e.waiting = nil, true, "reason whisper refused; click Kick to retry"; paint(); return false end
    e.whispered = true
  end

  e.deadline, e.manualKick = nil, nil
  e.state, e.waiting = "removing", "waiting for roster confirmation"
  e.removingGUID, e.removeBy = e.guid, HPI.Now() + 5
  ok = partyAPI("UninviteUnit", e.name)
  probe().uninviteErrored = not ok
  if not ok then
    clearRemoval(e)
    e.state, e.manualKick, e.waiting = "failed", true, "removal refused; click Kick"
  else watchRemoval(e) end
  paint()
  return ok
end
function M.Keep(name)
  local e = M.screening[screenKey(name)]
  if e then e.keep, e.deadline, e.manualKick, e.waiting = true, nil, nil, "Kept by you" end
  paint()
end
function M.Track(members)
  local complete = true
  if not members then members, complete = roster() end



  for key, e in pairs(M.screening) do
    if e.state == "left" and members[key] and not e.removingGUID then M.screening[key] = nil end
  end
  if M.Settings().screenAll then
    for key, u in pairs(members) do if not M.screening[key] then newScreen(u.name, false, key) end end
  end
  for key, e in pairs(M.screening) do
    local u = members[key]
    if u and u.shown then e.shown = u.shown end
    if e.removingGUID then

      local present
      for _, memberNow in pairs(members) do if memberNow.guid == e.removingGUID then present = memberNow; break end end
      if not present and complete then
        clearRemoval(e)
        e.state, e.token, e.deadline, e.manualKick, e.waiting = "kicked", nil, nil, nil, nil
        M.Settings().kickedAt[key] = HPI.Now()
      elseif M.open and HPI.Now() >= e.removeBy then
        clearRemoval(e)
        e.state, e.manualKick, e.waiting = "failed", true, "removal not confirmed; click Kick"
      else watchRemoval(e) end
    elseif e.state == "kicked" then

      e.endedAt = e.endedAt or HPI.Now()
      if HPI.Now() - e.endedAt > M.SCREEN_KEEP then M.screening[key] = nil end
    elseif not u then
      if not complete then e.deadline, e.waiting = nil, "waiting for roster data"
      elseif e.token then e.state, e.token, e.deadline, e.manualKick = "left", nil, nil, nil end
      if e.state == "left" then
        e.endedAt = e.endedAt or HPI.Now()
        if HPI.Now() - e.endedAt > M.SCREEN_KEEP then M.screening[key] = nil end
      end
    elseif e.guid and e.guid ~= u.guid then
      e.state, e.token, e.deadline, e.manualKick, e.waiting = "left", nil, nil, nil, "group identity changed"
    elseif e.state ~= "kicked" and e.state ~= "left" then
      e.token, e.guid = u.token, e.guid or u.guid
      if e.state == "invited" then
        e.state, e.joinedAt = "joined", HPI.Now()

        if canCompute() then e.lastQueue = HPI.Now(); call(HPI.Enqueue, e.token, 0) end
      end
      if not e.keep then
        local row = M.Player(e.name, detailFor(e))
        if canCompute() and fullRead(row) then
          e.shared = row.shared
          local verdict, reasons = M.Evaluate(row)
          e.reason = table.concat(reasons, ", ")
          if verdict == "pass" then e.state, e.deadline, e.manualKick, e.waiting = "passed", nil, nil, nil
          elseif verdict == "fail" then
            e.state = "failed"
            local ok, why = M.CanRemove(e, members)
            if M.open and M.Settings().autoKick and ok then
              e.waiting = nil
              if not e.deadline and not e.manualKick then
                e.deadline = HPI.Now() + 10
                if HPI.Toast then pcall(HPI.Toast, "Removing " .. e.name .. ": " .. e.reason .. " in 10s. Open /cs lfm to Keep.") end
              end
              if e.deadline and HPI.Now() >= e.deadline then M.Kick(e.name, false) end
            else e.deadline, e.manualKick, e.waiting = nil, nil, why or "automatic removal off" end
          else e.state, e.waiting, e.deadline, e.manualKick = "reading", "waiting for filter data", nil, nil end
        else
          e.state, e.deadline, e.manualKick = "reading", nil, nil

          local words = e.guid and call(HPI.GroupInspectWords, e.guid)
          e.waiting = not canCompute() and "waiting: after combat" or
            (type(words) == "string" and ("inspect: " .. words) or "waiting for a full read")
          if canCompute() and (not e.lastQueue or HPI.Now() - e.lastQueue >= 2) then
            e.lastQueue = HPI.Now()
            call(HPI.Enqueue, e.token, 0)
          end
        end
      end
    end
  end
  M.TrackParty(members, complete)
end






function M.TrackParty(members, complete)
  local now = HPI.Now()
  for key, u in pairs(members) do
    if not M.screening[key] then
      local e = M.party[key]
      if not e or (e.guid and e.guid ~= u.guid) then
        e = { name = u.name, key = key, member = true, invitedAt = now, state = "joined" }
        M.party[key] = e
      end
      e.token, e.guid, e.endedAt, e.shown = u.token, u.guid, nil, u.shown or e.shown
      local row = M.Player(e.name, detailFor(e))
      local c = row.card
      if c and c.partial == false and not c.ilvlPartial then
        local verdict, reasons = M.Evaluate(row)
        e.state, e.verdict, e.reason, e.waiting = "read", verdict, table.concat(reasons, ", "), nil
      else
        e.state, e.verdict, e.reason = "reading", nil, nil
        local words = e.guid and call(HPI.GroupInspectWords, e.guid)
        e.waiting = not canCompute() and "waiting: after combat" or
          (type(words) == "string" and ("inspect: " .. words) or "waiting for a full read")
        if M.open and canCompute() and (not e.lastQueue or now - e.lastQueue >= 2) then
          e.lastQueue = now
          call(HPI.Enqueue, e.token, 0)
        end
      end
    end
  end
  for key, e in pairs(M.party) do
    if M.screening[key] then M.party[key] = nil
    elseif not members[key] and complete ~= false then
      if e.state ~= "left" then e.state, e.token, e.endedAt, e.waiting = "left", nil, now, nil end
      if now - (e.endedAt or now) > M.SCREEN_KEEP then M.party[key] = nil end
    end
  end
end




M.AUTO_DEFAULT = 30
function M.AutoRefreshEvery()
  local v = tonumber(M.Settings().autoRefresh)
  if v == nil then return M.AUTO_DEFAULT end
  if v ~= v or v <= 0 then return 0 end
  return math.max(10, math.min(600, math.floor(v)))
end


M.FINDER_EACH, M.FINDER_LOOK = 5, 10
M.finderAt = 0
function M.QueueFinder(rows)
  if type(HPI.Enqueue) ~= "function" or type(HPI.FindUnit) ~= "function" or not canComputeNow() then return 0 end
  rows = rows or {}
  local n, looked, total = 0, 0, #rows

  for step = 1, total do
    if n >= M.FINDER_EACH or looked >= M.FINDER_LOOK then break end
    local i = (M.finderAt + step - 1) % total + 1
    local r = rows[i]
    local p = r.player
    local guid = type(p) == "table" and plain(p.guid, "string") or nil
    local it = type(p) == "table" and type(p.inspect) == "table" and p.inspect.t or nil
    if guid and not (it and it >= sessionStart) then
      looked = looked + 1
      local tok = call(HPI.FindUnit, guid)
      if tok then
        local ok = call(HPI.Enqueue, tok, HPI.PRIO_FINDER or 5)
        if ok then n = n + 1 end
      end
    end
  end
  M.finderAt = total > 0 and (M.finderAt + M.FINDER_LOOK) % total or 0
  return n
end


M.SCREEN_KEEP = 120
local WAIT_WORDS = {
  { "after combat", "after combat" },
  { "no answer", "no answer from the game: they are too far away (walk within 28 yards)" },
  { "refused", "the game refused the inspect (another faction, or too far)" },
  { "reading your inspect", "reading your inspect now" },
  { "inspecting now", "being inspected now" },
  { "waiting for inspect", "in the inspect queue (one player at a time, about 1.5 s each)" },
  { "waiting for a full read", "in the inspect queue (one player at a time, about 1.5 s each)" },
  { "filter data", "read; their score is being worked out" },
  { "roster", "waiting for the game's group list" },
}
function M.ScreenSummary()
  local waiting, counts, order, passed, failed = 0, {}, {}, 0, 0
  for _, e in ipairs(M.ScreenList()) do
    if e.state == "reading" or e.state == "joined" then
      waiting = waiting + 1
      local w, said = tostring(e.waiting or ""), nil

      local code, words = M.ReadWhy(e)
      if code and words then said = words:gsub(", next try in %d+ s$", "") end
      if not said then for _, pair in ipairs(WAIT_WORDS) do if w:find(pair[1], 1, true) then said = pair[2]; break end end end
      said = said or "in the inspect queue (one player at a time, about 1.5 s each)"
      if not counts[said] then counts[said] = 0; order[#order + 1] = said end
      counts[said] = counts[said] + 1
    elseif e.state == "passed" or (e.state == "read" and e.verdict == "pass") then passed = passed + 1
    elseif e.state == "failed" or e.state == "removing" or (e.state == "read" and e.verdict == "fail") then failed = failed + 1 end
  end
  table.sort(order, function(a, b) if counts[a] ~= counts[b] then return counts[a] > counts[b] end return a < b end)
  local parts = {}
  for _, k in ipairs(order) do parts[#parts + 1] = counts[k] .. " " .. k end
  local line
  if waiting == 0 then line = "Nobody waiting to be read."
  else line = waiting .. (waiting == 1 and " player" or " players") .. " waiting: " .. table.concat(parts, "; ") .. "." end
  if passed + failed > 0 then line = line .. " " .. passed .. " passed, " .. failed .. " failed your filters." end
  return line, { waiting = waiting, passed = passed, failed = failed, why = counts }
end





function M.ScreenList()
  local out = {}
  for _, e in pairs(M.screening) do out[#out + 1] = e end
  for key, e in pairs(M.party) do if not M.screening[key] then out[#out + 1] = e end end
  local function gone(e) return e.state == "left" or e.state == "kicked" end
  table.sort(out, function(a, b)
    if (a.deadline ~= nil) ~= (b.deadline ~= nil) then return a.deadline ~= nil end
    if gone(a) ~= gone(b) then return gone(b) end
    if a.invitedAt ~= b.invitedAt then return (a.invitedAt or 0) > (b.invitedAt or 0) end
    return tostring(a.name) < tostring(b.name)
  end)
  return out
end

local WHY = {
  now = "being read now", manual = "being read now (your own inspect)",
  combat = "you are in combat: reads wait until it ends",
  window = "the game's Inspect window is open: close it to carry on",
  dead = "you are dead: reads wait", taxi = "you are on a flight: reads wait",
  gone = "not in sight", offline = "offline",
  faction = "other faction: the game will not read them",
  far = "out of range: too far away for the game to read",
  refused = "the game refused the read", noanswer = "no answer from the game",
  queued = "next in line to be read",
}
M.WHY = WHY
function M.ReadWhy(e)
  if type(e) ~= "table" then return nil end
  if e.state == "left" then return "left", "left the group" end
  if e.state == "kicked" then return "kicked", "removed from the group" end
  if type(e.guid) ~= "string" or type(HPI.GroupInspectWhy) ~= "function" then return nil end
  local ok, code, n = pcall(HPI.GroupInspectWhy, e.guid, e.token)
  local words = ok and type(code) == "string" and WHY[code] or nil
  if not words then return nil end
  if num(n) and n > 0 and (code == "refused" or code == "noanswer" or code == "far") then
    words = words .. ", next try in " .. n .. " s"
  end
  return code, words
end

local NOT_REMOVED = {
  ["not invited here"] = "not invited from this window",
  ["not the group leader"] = "you are not the group leader",
  ["after combat"] = "you are in combat",
  ["automatic removal off"] = "auto remove is off",
  ["friend/guild status unknown"] = "can't tell yet if they are a friend or guild member",
  ["own character"] = "your own character",
  ["own-character check unavailable"] = "can't check that they are not your own character",
  ["already removed within 10 minutes"] = "already removed in the last 10 minutes",
  ["stored identity differs from group member"] = "the name now belongs to another player",
  ["no longer in this group"] = "no longer in your group",
  ["waiting for a full read"] = "not fully read yet",
  ["waiting for filter data"] = "their score is being worked out",
}

function M.ScreenWords(e)
  local reason = type(e.reason) == "string" and e.reason ~= "" and e.reason or nil
  if e.deadline then
    return "removing in " .. math.max(0, math.ceil(e.deadline - HPI.Now())) .. " s", reason and ("needs " .. reason) or nil, "bad"
  end
  if e.state == "left" then return "left the group", nil, "gone" end
  if e.state == "kicked" then return "removed from the group", reason and ("needed " .. reason) or nil, "gone" end
  if e.state == "invited" then return "invited: not in your group yet", nil, "wait" end
  if e.state == "removing" then return "removing: waiting for the game to confirm", reason and ("needs " .. reason) or nil, "bad" end
  if e.state == "passed" or (e.state == "read" and e.verdict == "pass") then
    return e.keep and "kept by you" or "passes your filters", nil, "good"
  end
  if e.state == "failed" or (e.state == "read" and e.verdict == "fail") then
    local why = e.member and "not invited from this window" or
      (type(e.waiting) == "string" and (NOT_REMOVED[e.waiting] or e.waiting) or nil)
    if e.keep then return "kept by you", "below your filters: needs " .. (reason or "more than they have"), "good" end
    return "below your filters: needs " .. (reason or "more than they have"), why and ("not removed: " .. why) or nil, "bad"
  end
  if e.state == "read" or e.waiting == "waiting for filter data" then
    return e.keep and "kept by you" or "read", "some of your filters can't be judged for them yet", "wait"
  end

  local code, words = M.ReadWhy(e)
  if not words and type(e.waiting) == "string" then
    words = NOT_REMOVED[e.waiting] or e.waiting:gsub("^inspect: ", ""):gsub("^waiting: after combat$", WHY.combat)
  end
  return e.keep and "kept by you, not read yet" or "not read yet", words, "wait"
end

function M.ScreenRow(e)
  local row = M.Player(e.name, detailFor(e))
  row.entry, row.shown = e, e.shown or e.name
  row.stateText, row.reasonText, row.tone = M.ScreenWords(e)
  return row
end








function M.ArmoryState(name)
  if type(HPI.ArmoryCard) ~= "function" then return nil end
  local ok, ac, state, arow = pcall(HPI.ArmoryCard, name)
  if not ok then return nil end
  if state == "have" then return (type(ac) == "table" and not ac.partial) and "have" or "loading" end
  if state == "miss" and type(arow) == "table" and num(arow.e) then return "broken", arow.e end
  if state == "miss" or state == "noslug" then return state end


  local live = HPI.ArmoryLive
  if type(live) == "table" and type(live.State) == "function" then
    local okl, st, t = pcall(live.State, name)
    if okl and st == "asked" then return "live", t end
    if okl and (st == "fetching" or st == "noanswer" or st == "later" or st == "slow") then return st, t end
    if okl and st == "asking" then return "asking" end
  end
  local slug = type(HPI.ArmorySlug) == "function" and call(HPI.ArmorySlug, name) or nil
  local want = nil
  if slug and type(M.armoryAsked) == "table" and num(M.armoryAsked[slug]) then return "asked", M.armoryAskedAt end
  if slug and type(want) == "table" and num(want[slug]) then
    if type(M.armoryAsked) ~= "table" then return "listed", want[slug] end
    return "next", want[slug]
  end
  return "none"
end

function M.NoteAsked()
  if M.armoryAsked then return end
  local w, copy = nil, {}
  if type(w) == "table" then for k, t in pairs(w) do if type(k) == "string" and num(t) then copy[k] = t end end end
  M.armoryAsked, M.armoryAskedAt = copy, HPI.Now()
end

function M.ClockText(t)
  if not num(t) or type(date) ~= "function" then return "just now" end
  local ok, s = pcall(date, "%H:%M", t)
  return ok and type(s) == "string" and s ~= "" and s or "just now"
end



function M.OnArmoryRow(slugs)
  M.rowsCache = nil
  if M.open then paint() end
  slugs = type(slugs) == "table" and slugs or {}
  local V = HPI.LFMView
  if V and type(V.OnArmoryAnswer) == "function" then pcall(V.OnArmoryAnswer, slugs) end
  local shown = type(HPI.SheetShownName) == "function" and select(2, pcall(HPI.SheetShownName)) or nil
  local slug = type(shown) == "string" and type(HPI.ArmorySlug) == "function" and call(HPI.ArmorySlug, shown) or nil
  if slug and type(HPI.SheetRefresh) == "function" then
    for _, s in ipairs(slugs) do if s == slug then pcall(HPI.SheetRefresh); break end end
  end
end



function M.ArmoryPending(name)
  local live = HPI.ArmoryLive
  if type(live) ~= "table" or type(live.State) ~= "function" then return nil end
  local ok, st, t = pcall(live.State, name)
  if not ok then return nil end
  if st == "asked" then return "armoury: asked " .. M.ClockText(t) end
  if st == "fetching" then return "armoury: fetching" end
  if st == "noanswer" then return "armoury did not answer, " .. M.ClockText(t) end
  if st == "slow" then return "armoury: asked " .. M.ClockText(t) .. ", not back yet" end
  if st == "later" then return live.LATER_WORDS end
  return nil
end
local function agoShort(t)
  if not num(t) then return nil end
  local sec = math.max(0, HPI.Now() - t)
  if sec < 3600 then return math.max(1, math.floor(sec / 60)) .. " min ago" end
  if sec < 2 * 86400 then return math.floor(sec / 3600) .. " h ago" end
  return math.floor(sec / 86400) .. " days ago"
end
function M.Unknown(row)
  local short, long
  if M.warming or board.building then
    short, long = "loading...", "Loading the saved scores (a moment after the window opens)."
  else
    local p = row.player
    local code = type(p) == "table" and type(p.guid) == "string" and type(HPI.GroupInspectWhy) == "function" and
      select(2, pcall(HPI.GroupInspectWhy, p.guid)) or nil
    if code == "now" or code == "manual" then short, long = "being read now", "Being read now: they are near you."
    elseif code == "queued" then short, long = "next in line", "Next in line to be read: they are near you."
    elseif row.card and row.card.partial then short, long = "part read", "Only part of their gear was read."
    elseif row.seen then short, long = "gear not read", "Seen before, but their gear was never read."
    else short, long = "not read yet", "Not read yet: never inspected by you, and nobody has shared their card." end
  end
  local state, t = M.ArmoryState(row.name)
  local arm, armLong
  local live = HPI.ArmoryLive
  local function counted(field) if type(live) == "table" and type(live.Probe) == "function" then live.Probe(field) end end
  if state == "loading" then arm, armLong = "armoury gear loading", "The armoury has their gear; the game is still loading the items."
  elseif state == "miss" then arm, armLong = "not on the armoury", "The armoury does not list this player."
  elseif state == "broken" then
    arm, armLong = "armoury can't show them", "The armoury's page for this player is not working (error " .. tostring(t) .. ")."
  elseif state == "live" then
    local at = M.ClockText(t)
    arm = "armoury: asked " .. at
    armLong = "Armoury: asked at " .. at .. ". The answer shows here when it comes, no reload."
    counted("rowsAsked")
  elseif state == "slow" then
    local at = M.ClockText(t)
    arm = "armoury: asked " .. at .. ", not back yet"
    armLong = "Armoury: asked at " .. at .. ". Answers are coming in; this one shows here when it arrives, no reload."
  elseif state == "later" then
    arm, armLong = live.LATER_WORDS, "The armoury was asked; its answer shows after your next /reload."
    counted("rowsLater")
  elseif state == "fetching" then
    arm, armLong = "armoury: fetching", "Armoury: fetching their gear now (asked at " .. M.ClockText(t) .. ")."
  elseif state == "noanswer" then
    local at = M.ClockText(t)
    arm, armLong = "armoury did not answer, " .. at, "The armoury did not answer (asked at " .. at .. "). Click to ask again."
  elseif state == "asking" then
    arm, armLong = "armoury: asking now", "Armoury: being asked now."
  elseif state == "asked" then
    arm = "armoury: asked at last reload"
    armLong = "Armoury: asked at your last reload" .. (agoShort(t) and (" (" .. agoShort(t) .. ")") or "") ..
      ". An answer shows after your next reload."
  elseif state == "next" then
    arm, armLong = "armoury: asks at next reload", "Armoury: gets asked at your next reload or logout."
  elseif state == "listed" then
    arm, armLong = "armoury: on the ask list", "Armoury: on the ask list (it goes out when you reload or log out)."
  end
  return short, arm, long .. (armLong and (" " .. armLong) or "")
end
function M.Tick()
  if not M.open then return end
  local every = M.AutoRefreshEvery()
  if every > 0 and (not M.readAt or HPI.Now() - M.readAt >= every) then
    M.ReadResults(); M.lastAuto = HPI.Now()
  end
  M.Track()
  local ok, rows = pcall(M.VisibleRows)
  if ok then pcall(M.QueueFinder, rows) end

  local live = HPI.ArmoryLive
  if type(live) == "table" and type(live.OfferRows) == "function" then
    local oka, all = pcall(M.Rows)
    pcall(live.OfferRows, ok and rows or nil, oka and all or nil, M.screening)
  end
  paint()
  local V = HPI.LFMView
  if V and type(V.armoryClick) == "table" and V.armoryClick.loading and type(V.OnArmoryAnswer) == "function" then
    pcall(V.OnArmoryAnswer, { V.armoryClick.slug })
  end
end


function M.OnInspected(key, guid)
  if key then cards[key] = nil end
  M.rowsCache = nil
  if not M.open then return end
  for _, e in pairs(M.screening) do if guid and e.guid == guid then e.lastQueue = nil end end
  M.Track(); paint()
end


M.UPDATE_WAIT = 0.5
function M.SoonRead()
  if M.readSoon then return end
  if not (C_Timer and type(C_Timer.After) == "function") then M.ReadResults(); paint(); return end
  M.readSoon = true
  C_Timer.After(M.UPDATE_WAIT, timerGuard("LFM update", function()
    M.readSoon = false
    if M.open then M.ReadResults(); paint() end
  end))
end
function M.Open()
  if not HPI.db then return end
  M.open = true
  probe()
  if not M.activitiesAt or HPI.Now() - M.activitiesAt > 300 then M.LoadActivities(); M.activitiesAt = HPI.Now() end
  if HPI.LFMView then HPI.LFMView.Show() end
  M.Track(); M.Refresh()
  if not ticker and C_Timer and type(C_Timer.NewTicker) == "function" then
    ticker = C_Timer.NewTicker(2, timerGuard("LFM ticker", M.Tick))
  end
  M.BoardWarm()
end


function M.BoardWarm()
  if board.map and not board.building and M.BoardIndexStep() then return false end
  if M.warming or not (C_Timer and type(C_Timer.After) == "function") then return false end
  M.warming = true
  local function step()
    local ok, done = pcall(M.BoardIndexStep)
    if not ok or done then
      M.warming = false
      M.rowsCache = nil
      if M.open then paint() end
    else C_Timer.After(0, timerGuard("LFM board index", step)) end
  end
  C_Timer.After(0, timerGuard("LFM board index", step))
  return true
end
function M.Close()
  M.open = false
  M.inviteAsk = nil
  M.adAsk = nil
  if M.refreshPending and M.refreshPending.timer and M.refreshPending.timer.Cancel then pcall(M.refreshPending.timer.Cancel, M.refreshPending.timer) end
  M.refreshPending, M.statusHold = nil, nil
  if ticker then ticker:Cancel(); ticker = nil end
  for _, e in pairs(M.screening) do
    e.deadline, e.manualKick = nil, nil
    cancelRemovalTimer(e)
  end
  if HPI.LFMView and HPI.LFMView.frame then HPI.LFMView.frame:Hide() end

  if HPI.WhisperPanel and HPI.WhisperPanel.Hide then HPI.WhisperPanel.Hide() end
end



















M.PROBE_WAIT = 15
M.CALL_WINDOW = 5
M.CALL_RING = 64
M.CALL_KEEP = 16
M.PROBE_EVENTS = { "LFG_LIST_SEARCH_RESULTS_RECEIVED", "LFG_LIST_SEARCH_FAILED", "LFG_LIST_SEARCH_RESULT_UPDATED",
  "LFG_LIST_AVAILABILITY_UPDATE", "LFG_LIST_ACTIVE_ENTRY_UPDATE" }
local function argShape(...)
  local out = {}
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    local t = type(v)
    if HPI.IsSecret and HPI.IsSecret(v) then out[i] = "x"
    elseif t == "number" then out[i] = "n" .. tostring(v)
    elseif t == "boolean" then out[i] = "b" .. tostring(v)
    elseif t == "nil" then out[i] = "u"
    elseif t == "string" then out[i] = "s" .. #v
    elseif t == "table" then
      local ids, nk = {}, 0
      for _ in pairs(v) do nk = nk + 1 end
      for j = 1, math.min(#v, 6) do ids[#ids + 1] = type(v[j]) == "number" and tostring(v[j]) or type(v[j]) end
      out[i] = "t{" .. table.concat(ids, ",") .. (nk > #ids and (",+" .. (nk - #ids)) or "") .. "}"
    else out[i] = t end
  end
  return table.concat(out, " ")
end
M.ArgShape = argShape

local function side(name)
  local probes = HPI.db and HPI.db.probes
  if type(probes) ~= "table" then return nil end
  if type(probes[name]) ~= "table" then probes[name] = {} end
  return probes[name]
end


local KIND = { number = "n", string = "s", boolean = "b", table = "t", ["nil"] = "u", ["function"] = "f" }
local function kinds(...)
  local n = select("#", ...)
  if n == 0 then return "" end
  local out = {}
  for i = 1, n do
    local v = select(i, ...)
    out[i] = (HPI.IsSecret and HPI.IsSecret(v)) and "x" or KIND[type(v)] or "x"
  end
  return table.concat(out, " ")
end
local ring, ringN = {}, 0
local function clock() return type(GetTime) == "function" and GetTime() or HPI.Now() end
local function noteCall(name, ...)
  if (HPI.LfgSelf or 0) > 0 or M.ownSearch then return end
  ringN = ringN + 1
  local i = (ringN - 1) % M.CALL_RING + 1
  local r = ring[i]
  if not r then r = {}; ring[i] = r end
  r.seq, r.t, r.name, r.kinds = ringN, clock(), name, kinds(...)
end

function M.RecentCalls(now)
  now = now or clock()
  local list = {}
  for _, r in ipairs(ring) do if r.seq and now - r.t <= M.CALL_WINDOW + 1e-9 then list[#list + 1] = r end end
  table.sort(list, function(a, b) return a.seq < b.seq end)
  local out, last, count = {}, nil, 0
  local function flush() if last then out[#out + 1] = last .. (count > 1 and (" x" .. count) or "") end end
  for _, r in ipairs(list) do
    local s = r.name .. "(" .. r.kinds .. ")"
    if s == last then count = count + 1 else flush(); last, count = s, 1 end
  end
  flush()
  if #out > M.CALL_KEEP then
    local keep = { "+" .. (#out - M.CALL_KEEP + 1) .. " earlier" }
    for i = #out - M.CALL_KEEP + 2, #out do keep[#keep + 1] = out[i] end
    out = keep
  end
  return #out > 0 and table.concat(out, ", ") or "none"
end
function M.CaptureCalls()
  local c = side("lfmCalls")
  if not c then return end
  local s = M.RecentCalls()
  c.n, c.t, c.last = (c.n or 0) + 1, HPI.Now(), s
  if c.first == nil then c.first = s end
end
local evf = CreateFrame and CreateFrame("Frame")
if evf then
  for _, e in ipairs(M.PROBE_EVENTS) do pcall(evf.RegisterEvent, evf, e) end
  evf:SetScript("OnEvent", function(_, e)
    local ev = side("lfmEvents")
    if not ev then return end
    local r = ev[e]
    if type(r) ~= "table" then r = { n = 0 }; ev[e] = r end
    r.n, r.t = (r.n or 0) + 1, HPI.Now()
    if e == "LFG_LIST_SEARCH_RESULTS_RECEIVED" then M.CaptureCalls() end
  end)
  M.probeEvents = evf
end

M.ownSearch = false
local hooked = false
function M.HookSearch()
  if hooked or type(C_LFGList) ~= "table" or type(C_LFGList.Search) ~= "function" or type(hooksecurefunc) ~= "function" then
    return hooked
  end
  hooked = pcall(hooksecurefunc, C_LFGList, "Search", function(...)
    if M.ownSearch then return end
    pcall(noteCall, "Search", ...)
    if not HPI.db then return end
    local ok, s = pcall(argShape, ...)
    local b = side("lfmBliz")
    if b then b.t, b.args, b.n = HPI.Now(), ok and s or "?", (b.n or 0) + 1 end
    local kept = pack(...)
    for i = 1, kept.n do
      local v = kept[i]
      if type(v) == "string" or (HPI.IsSecret and HPI.IsSecret(v)) then kept = nil; break end
    end
    M.blizArgs = kept
  end)
  return hooked
end
M.HookSearch()



local function wanted(k) return type(k) == "string" and (k:find("Search", 1, true) or k:find("Refresh", 1, true)) ~= nil end




M.SCRIPT_FRAMES = { "LFGBrowseFrame" }
local scriptHooked = {}
local function scriptFired(label)
  noteCall(label)
  local rec = side("lfmScripts")
  if rec then
    rec.counts = type(rec.counts) == "table" and rec.counts or {}
    rec.counts[label] = (rec.counts[label] or 0) + 1
    rec.t = HPI.Now()
  end
end
local function hookScript(obj, script, label)
  if scriptHooked[label] or type(obj) ~= "table" or type(obj.HookScript) ~= "function" then return end
  if pcall(obj.HookScript, obj, script, function() pcall(scriptFired, label) end) then scriptHooked[label] = true end
end
local function isButton(v)
  if type(v) ~= "table" or type(v.HookScript) ~= "function" then return false end
  if type(v.GetObjectType) ~= "function" then return true end
  local ok, kind = pcall(v.GetObjectType, v)
  return ok and kind == "Button"
end
function M.HookScripts()
  for _, fname in ipairs(M.SCRIPT_FRAMES) do
    local f = _G[fname]
    if type(f) == "table" then
      hookScript(f, "OnShow", fname .. ":OnShow")
      hookScript(f, "OnHide", fname .. ":OnHide")
      for k, v in pairs(f) do
        if wanted(k) and v ~= f and isButton(v) then hookScript(v, "OnClick", fname .. "." .. k .. ":OnClick") end
      end
    end
  end
end
local pf = CreateFrame and CreateFrame("Frame")
if pf then
  pcall(pf.RegisterEvent, pf, "ADDON_LOADED")
  pcall(pf.RegisterEvent, pf, "PLAYER_LOGIN")
  pf:SetScript("OnEvent", function(_, e, name)
    if e == "PLAYER_LOGIN" then
      local probes = HPI.db and HPI.db.probes
      if type(probes) == "table" then probes.lfmPanels = nil end
      pcall(M.HookScripts)
      pcall(M.NoteAsked)
    elseif type(name) == "string" and (name:find("LFG", 1, true) or name:find("GroupFinder", 1, true) or
        name:find("LookingFor", 1, true)) then pcall(M.HookScripts) end
  end)
end
pcall(M.HookScripts)
function M.OwnSearch(...)
  local api = C_LFGList
  if type(api) ~= "table" or type(api.Search) ~= "function" then return false, nil end
  M.ownSearch = true
  local ok, accepted = pcall(api.Search, ...)
  M.ownSearch = false
  return ok, accepted
end

local function resultCount()
  local a, b = lfg("GetSearchResults")
  local ids = type(a) == "table" and a or (type(b) == "table" and b) or nil
  return ids and #ids or 0
end
local function evCounts()
  local out = {}
  for e, r in pairs(side("lfmEvents") or {}) do out[e] = type(r) == "table" and r.n or 0 end
  return out
end
local function levelRange(info)
  if type(info) ~= "table" then return nil, nil, "" end
  local lo = num(info.minLevel) and info.minLevel or (num(info.minLevelSuggestion) and info.minLevelSuggestion) or nil
  local hi = num(info.maxLevel) and info.maxLevel or (num(info.maxLevelSuggestion) and info.maxLevelSuggestion) or nil
  local keys = {}
  for k, v in pairs(info) do
    if type(k) == "string" and k:lower():find("level") and (type(v) == "number" or type(v) == "boolean") then
      keys[#keys + 1] = k .. "=" .. tostring(v)
    end
  end
  table.sort(keys)
  return lo, hi, table.concat(keys, " ")
end

function M.PickActivity(level)
  local first, best
  for _, a in ipairs(M.activities) do
    local lo, hi, keys = levelRange(lfg("GetActivityInfoTable", a.id))
    a.lo, a.hi, a.levelKeys = lo, hi, keys
    first = first or a
    if not best and num(level) and lo and level >= lo and (not hi or hi <= 0 or level <= hi) then best = a end
  end
  return best or first, best ~= nil
end
local FORMS = {
  { name = "blizzard", use = function() return M.blizArgs ~= nil end,
    args = function() return unpack(M.blizArgs, 1, M.blizArgs.n) end },


  { name = "lang", args = function(cat, id, lang, adv) return cat, 0, 0, lang, false, adv, { id } end },
  { name = "langAll", args = function(cat, id, lang, adv) return cat, 0, 0, lang, false, adv end },
}
M.FORMS_V = 4

local function gameValue(names, count)
  for _, n in ipairs(names) do
    if type(C_LFGList) == "table" and type(C_LFGList[n]) == "function" then
      local v = lfg(n)
      local d = n .. ":" .. (KIND[type(v)] or "x")
      if count and type(v) == "table" then local c = 0; for _ in pairs(v) do c = c + 1 end; d = d .. ":" .. c end
      return v, d
    end
  end
  return nil, "none"
end

local function errClass(msg)
  local s = type(msg) == "string" and msg or ""
  if s:find("[Uu]sage") or s:find("bad argument", 1, true) then return "badArgument" end
  if s:find("protected", 1, true) or s:find("forbidden", 1, true) or s:find("blocked", 1, true) or
    s:find("Interface action failed", 1, true) then return "protected" end
  return "other"
end
function M.Probe()
  if not HPI.db then return false end
  if M.probing then
    if HPI.Print then HPI.Print("Looking for more probe: still running.") end
    return false
  end
  local p = probe()
  if p.formsV ~= M.FORMS_V then p.forms, p.formNext, p.formsV = {}, nil, M.FORMS_V end
  if type(p.forms) ~= "table" then p.forms = {} end
  local list = {}
  for _, f in ipairs(FORMS) do if not f.use or f.use() then list[#list + 1] = f end end
  local idx = 1
  for i, f in ipairs(list) do if f.name == p.formNext then idx = i end end
  local f = list[idx]
  p.formNext = list[idx % #list + 1].name
  p.probeAt, p.probeState, p.probeResults, p.probeBlocked, p.probeForm = HPI.Now(), "started", nil, nil, f.name
  p.searchErrored, p.searchResultsReceived = nil, false
  M.probing = true
  M.Open()
  local function finish(state)
    if not M.probing then return end
    M.probing = false
    p.probeState = state
    M.searchPending = false
    M.Close()
    if HPI.Print then
      HPI.Print("Looking for more probe: " .. state .. " (" .. (p.probeResults or 0) .. " listings; form " .. f.name ..
        ", next " .. tostring(p.formNext) .. ").")
    end
  end
  if type(C_LFGList) ~= "table" or type(C_LFGList.Search) ~= "function" then finish("unavailable"); return false end
  local level = HPI.Safe and HPI.Plain(HPI.Safe(UnitLevel, "player"), "number") or nil
  local act, suits = M.PickActivity(level)
  p.level = level
  if not act then finish("unavailable"); return false end
  p.act = { id = act.id, category = act.category, lo = act.lo, hi = act.hi, suits = suits, keys = act.levelKeys }
  local before = evCounts()

  local lang, adv
  lang, p.lang = gameValue({ "GetLanguageSearchFilter", "GetDefaultLanguageSearchFilter" }, true)
  adv, p.adv = gameValue({ "GetAdvancedFilter" }, false)
  local ok, accepted = M.OwnSearch(f.args(act.category, act.id, lang, adv))
  local acc = not ok and "error" or (accepted == nil and "nil") or (type(accepted) == "boolean" and tostring(accepted)) or type(accepted)
  local row = { form = f.name, ok = ok, accepted = acc, err = not ok and errClass(accepted) or nil, sync = resultCount(),
    t = p.probeAt }
  local at = #p.forms + 1
  for i, r in ipairs(p.forms) do if type(r) == "table" and r.form == f.name then at = i end end
  p.forms[at] = row
  M.searchPending = true
  local function after()
    if not M.probing then return end
    row.after = resultCount()
    row.blocked = p.probeBlocked == true or nil
    local fired, now = {}, evCounts()
    for e, n in pairs(now) do
      local d = n - (before[e] or 0)
      if d > 0 then fired[#fired + 1] = e:gsub("^LFG_LIST_", "") .. ":" .. d end
    end
    table.sort(fired)
    row.events = table.concat(fired, ",")
    local event = (now.LFG_LIST_SEARCH_RESULTS_RECEIVED or 0) > (before.LFG_LIST_SEARCH_RESULTS_RECEIVED or 0)
    local took = ok and accepted ~= false and not row.blocked
    row.refused = not took or nil
    local state, best = nil, 0
    if row.blocked then state = "blocked"
    elseif not took then state = "searchErrored"
    else
      best = math.max(row.sync or 0, row.after or 0, #M.results)
      p.searchResultsReceived = event
      state = (best > 0 or event) and "done" or "timeout"
    end
    if not took then p.searchErrored = true end
    row.state = state
    p.probeResults = best
    finish(state)
  end
  if C_Timer and type(C_Timer.After) == "function" then C_Timer.After(M.PROBE_WAIT, timerGuard("LFM probe", after))
  else after() end
  return true
end
function M.ProbeBlocked() if M.probing then probe().probeBlocked = true end end

function M.Event(event)
  if not HPI.db then return end
  if event == "GROUP_ROSTER_UPDATE" then M.Track(); if M.open then paint() end
  elseif M.open and event == "LFG_LIST_SEARCH_RESULT_UPDATED" then M.SoonRead()
  elseif M.open and event == "LFG_LIST_SEARCH_RESULTS_RECEIVED" then
    probe().searchResultsReceived, M.searchPending = true, false
    M.ReadResults()
    M.RefreshAnswered(false)
    paint()
  elseif M.open and event == "LFG_LIST_SEARCH_FAILED" then M.RefreshAnswered(true); paint()
  elseif M.open and event == "LFG_LIST_ACTIVE_ENTRY_UPDATE" then M.LoadActivities(); paint() end
end
