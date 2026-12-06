
local ADDON, HPI = ...
local timerGuard = HPI.TimerErrorGuard or function(_, fn) return fn end
local M = { screening = {}, results = {}, activities = {}, open = false, status = "" }
HPI.LFM = M
local sessionStart = HPI.Now()
local ticker
local UNAVAILABLE = "the game's list isn't available here"

local WAITING = "No listings yet: they show here when the group finder lists groups."
M.WAITING = WAITING
local DEFAULT_REASON = "Sorry, this run needs %s. Thanks for applying!"
local API = { "Search", "GetAvailableActivities", "GetActivityInfoTable", "GetLfgCategoryInfo", "HasActiveEntryInfo",
  "GetActiveEntryInfo", "GetSearchResults", "GetSearchResultInfo", "GetSearchResultMemberInfo" }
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
    onlySeen = false, autoKick = true, screenAll = false, reasonText = DEFAULT_REASON }
  for k, v in pairs(defaults) do if s[k] == nil then s[k] = v end end
  for _, k in ipairs({ "roles", "classes", "kickedAt" }) do if type(s[k]) ~= "table" then s[k] = {} end end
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
local function findPlayer(name)
  local key = M.NameKey(name)
  if not key then return nil end
  local players = HPI.db and HPI.db.players or {}

  for k, p in pairs(players) do
    if type(k) == "string" and k:lower() == key and type(p) == "table" then return p, k end
  end
end
function M.Player(name, detail)
  detail = detail or {}
  local p, key = findPlayer(name)
  local card
  if p and type(HPI.CardFor) == "function" then card = call(HPI.CardFor, p, call(HPI.CardOpts) or {}) end
  if type(card) ~= "table" then card = nil end
  local role = plain(detail.role, "string")
  role = role and role:lower()
  if role == "damager" then role = "dps" end
  if role == "none" then role = nil end
  return { name = name, key = key, player = p, seen = p ~= nil, card = card, role = role,
    class = plain(detail.class, "string") or (p and p.class),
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
  minimum(s.minLevel, row.level, "level ")
  minimum(s.minScore, not c.partial and HPI.ScoreRaw(c) or nil, "ChaseScore ")
  minimum(s.minIlvl, not c.ilvlPartial and c.ilvl or nil, "item level ")
  if s.requireEnchants then
    if not num(c.x) or not num(c.y) or c.y <= 0 or c.partial then unknown = true
    elseif c.x * 100 / c.y < (num(s.minEnchantPct) and s.minEnchantPct or 100) then
      reasons[#reasons + 1] = "enchanted gear (" .. tostring(s.minEnchantPct) .. "%+)"
    end
  end
  if next(s.roles or {}) then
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
local function member(id, i)
  local a, b, c, d, e = lfg("GetSearchResultMemberInfo", id, i)
  if type(a) == "table" then
    return { name = plain(a.name, "string"), role = plain(a.role, "string"),
      class = plain(a.classFilename, "string") or plain(a.class, "string"), level = num(a.level) and a.level or nil }
  end

  return { role = plain(a, "string"), class = plain(b, "string"), level = num(e) and e or nil }
end
function M.ReadResults()
  if not M.open then return end
  local a, b = lfg("GetSearchResults")
  local ids = type(a) == "table" and a or (type(b) == "table" and b)
  if not ids then M.results, M.status = {}, UNAVAILABLE; return false end
  local rows = {}
  for _, id in ipairs(ids) do
    if num(id) then
      local info = lfg("GetSearchResultInfo", id)
      if type(info) == "table" and plain(info.leaderName, "string") then
        local n = num(info.numMembers) and math.max(1, math.min(40, math.floor(info.numMembers))) or 1
        local r = { id = id, name = info.leaderName, count = n, comment = plain(info.comment, "string") or "", members = {} }
        for i = 1, n do
          local m = member(id, i)
          if n == 1 then m.name = m.name or r.name end
          r.members[i] = m
        end
        rows[#rows+1] = r
      end
    end
  end
  M.results, M.status = rows, #rows > 0 and (#rows .. " listings. Invite only players you want to screen.") or WAITING


  local probes = HPI.db and HPI.db.probes
  if type(probes) == "table" then
    local r = type(probes.lfmRead) == "table" and probes.lfmRead or {}
    probes.lfmRead = r
    r.reads, r.rows, r.t = (r.reads or 0) + 1, #rows, HPI.Now()
    r.max = math.max(r.max or 0, #rows)
  end
  return true
end
function M.Rows()
  local rows = {}
  for _, result in ipairs(M.results) do
    local detail
    for _, m in ipairs(result.members) do
      if m.name and M.NameKey(m.name) == M.NameKey(result.name) then detail = m; break end
    end
    local row = M.Player(result.name, detail)
    row.id, row.count, row.comment, row.members = result.id, result.count, result.comment, result.members
    row.verdict, row.reasons = M.Evaluate(row)
    rows[#rows+1] = row
  end
  local function rank(r) return r.verdict == "fail" and 3 or (r.seen and r.verdict == "pass" and 1 or 2) end
  table.sort(rows, function(a,b) if rank(a) ~= rank(b) then return rank(a) < rank(b) end; return a.name < b.name end)
  return rows
end
local function paint() if HPI.LFMView and HPI.LFMView.Paint then HPI.LFMView.Paint() end end



function M.Refresh()
  if not M.open then return false end
  probe()
  local api = C_LFGList
  if type(api) ~= "table" or type(api.GetSearchResults) ~= "function" or type(api.GetSearchResultInfo) ~= "function" then
    M.results, M.status = {}, UNAVAILABLE; paint(); return false
  end
  if M.probing then M.status = "Probing the game's list..."; paint(); return true end
  local ok = M.ReadResults()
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
local function newScreen(name, ours)
  local key = M.NameKey(name)
  if not key then return end
  local e = { name = name, invitedAt = HPI.Now(), state = "invited", invitedByUs = ours == true }
  M.screening[key] = e
  return e
end
function M.Invite(name)
  if not M.NameKey(name) then return false end
  local ok = partyAPI("InviteUnit", name)
  probe().inviteErrored = not ok
  if ok then newScreen(name, true) end
  paint()
  return ok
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
    local guid = plain(call(UnitGUID, tok), "string")
    local own = plain(call(UnitGUID, "player"), "string")
    if not key or not guid then complete = false end
    if key and guid and guid ~= own then out[key:lower()] = { token = tok, guid = guid,
      name = name .. (type(second) == "string" and second ~= "" and ("-" .. second) or "") } end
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
  local _, class = call(UnitClass, e.token)
  return { role = call(UnitGroupRolesAssigned, e.token), class = class, level = call(UnitLevel, e.token) }
end

function M.CanRemove(e, members)
  if not e or e.keep then return false, "kept" end

  if type(HPI.InteractIsMine) ~= "function" then return false, "own-character check unavailable" end
  local okMine, mine = pcall(HPI.InteractIsMine, e.name)
  if not okMine or mine then return false, "own character" end
  if not e.invitedByUs and not M.Settings().screenAll then return false, "not invited here" end
  if call(UnitIsGroupLeader, "player") ~= true then return false, "not the group leader" end
  if not canCompute() then return false, "after combat" end
  local memberNow = (members or roster())[M.NameKey(e.name)]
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
  local kicked = M.Settings().kickedAt[M.NameKey(e.name)]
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
  local e = M.screening[M.NameKey(name)]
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
  local e = M.screening[M.NameKey(name)]
  if e then e.keep, e.deadline, e.manualKick, e.waiting = true, nil, nil, "Kept by you" end
  paint()
end
function M.Track(members)
  local complete = true
  if not members then members, complete = roster() end
  if M.Settings().screenAll then
    for key, u in pairs(members) do if not M.screening[key] then newScreen(u.name, false) end end
  end
  for key, e in pairs(M.screening) do
    local u = members[key]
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

    elseif not u then
      if not complete then e.deadline, e.waiting = nil, "waiting for roster data"
      elseif e.token then e.state, e.token, e.deadline, e.manualKick = "left", nil, nil, nil end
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
          local near = nil
          if HPI.Safe(InCombatLockdown) == false then near = call(CheckInteractDistance, e.token, 1) end
          e.waiting = not canCompute() and "waiting: after combat" or
            (near == false and "waiting: too far to read" or "waiting for a full read")
          if canCompute() and (not e.lastQueue or HPI.Now() - e.lastQueue >= 2) then
            e.lastQueue = HPI.Now()
            call(HPI.Enqueue, e.token, 0)
          end
        end
      end
    end
  end
end
function M.Tick() if M.open then M.Track(); paint() end end
function M.Open()
  if not HPI.db then return end
  M.open = true
  probe(); M.LoadActivities()
  if HPI.LFMView then HPI.LFMView.Show() end
  M.Track(); M.Refresh()
  if not ticker and C_Timer and type(C_Timer.NewTicker) == "function" then
    ticker = C_Timer.NewTicker(2, timerGuard("LFM ticker", M.Tick))
  end
end
function M.Close()
  M.open = false
  if ticker then ticker:Cancel(); ticker = nil end
  for _, e in pairs(M.screening) do
    e.deadline, e.manualKick = nil, nil
    cancelRemovalTimer(e)
  end
  if HPI.LFMView and HPI.LFMView.frame then HPI.LFMView.frame:Hide() end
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
  elseif M.open and (event == "LFG_LIST_SEARCH_RESULTS_RECEIVED" or event == "LFG_LIST_SEARCH_RESULT_UPDATED") then
    if event == "LFG_LIST_SEARCH_RESULTS_RECEIVED" then probe().searchResultsReceived, M.searchPending = true, false end
    M.ReadResults(); paint()
  elseif M.open and event == "LFG_LIST_ACTIVE_ENTRY_UPDATE" then M.LoadActivities(); paint() end
end
