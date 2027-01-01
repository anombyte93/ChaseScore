









local ADDON, HPI = ...

HPI.SNAP_GAP = 7 * 86400
HPI.SNAP_MAX = 12

HPI.SNAP_GAP_OWN = 86400
HPI.SNAP_OWN_MAX = 60


HPI.SNAP_RANK_FRESH = 3600
local SLOTS, BODY_MAX = 19, 120

local function num(v) return type(v) == "number" and v == v end
local function validSnap(s) return type(s) == "table" and num(s.t) and s.t > 0 end



local function validBody(body)
  if type(body) ~= "string" or #body == 0 or #body > BODY_MAX then return false end
  if body:find("[^%-%d:]") then return false end
  local i = 0
  for f in (body .. ":"):gmatch("([^:]*):") do
    i = i + 1
    if i == 1 then
      if not f:match("^%d+$") or (tonumber(f) or 0) <= 0 then return false end
    elseif f ~= "" and not f:match("^%-?%d+$") then
      return false
    end
  end
  return true
end

local function bodyOf(rec)
  if type(rec) ~= "table" then return nil end
  local body = type(rec.link) == "string" and rec.link:match("item:([%-%d:]+)") or nil
  if not body and num(rec.id) and rec.id > 0 and rec.id % 1 == 0 then
    body = tostring(rec.id) .. ((num(rec.ench) and rec.ench > 0) and (":" .. rec.ench) or "")
  end
  if not body then return nil end
  body = (body:gsub(":+$", ""))
  return validBody(body) and body or nil
end


function HPI.GearCode(insp)
  local items = type(insp) == "table" and insp.items
  if type(items) ~= "table" then return nil end
  local parts = {}
  for slot = 1, SLOTS do
    local b = bodyOf(items[slot])
    if b then parts[#parts + 1] = slot .. "=" .. b end
  end
  if #parts == 0 then return nil end
  return table.concat(parts, ";")
end


function HPI.GearDecode(code)
  if type(code) ~= "string" or code == "" or #code > SLOTS * (BODY_MAX + 4) then return nil end
  local out, n = {}, 0
  for part in (code .. ";"):gmatch("([^;]*);") do
    n = n + 1
    if n > SLOTS then return nil end
    local s, body = part:match("^([1-9]%d?)=(.+)$")
    local slot = tonumber(s)
    if not slot or slot > SLOTS or out[slot] or not validBody(body) then return nil end
    out[slot] = "item:" .. body
  end
  return out
end


local function itemKey(s)
  if type(s) ~= "string" then return nil end
  local f = { "", "", "", "", "", "", "" }
  local i = 0
  for x in (s:gsub("^item:", "") .. ":"):gmatch("([^:]*):") do
    if i >= 7 then break end
    i = i + 1
    f[i] = (x == "0") and "" or x
  end
  return table.concat(f, ":")
end



local function rankNow(rec, card, key, t)
  local now = HPI.Now and HPI.Now() or nil
  if not (num(now) and now - t <= HPI.SNAP_RANK_FRESH and now - t >= -HPI.SNAP_RANK_FRESH) then return nil end
  if not (type(HPI.seedState) == "table" and HPI.seedState.done) then return nil end
  if card.guessed or not card.spec or not card.class then return nil end
  local rk, of, rki
  if HPI.RankIn and HPI.RecIdx and num(card.points) then
    local v = HPI.RankValue and HPI.RankValue(rec, card) or HPI.ScoreRaw(card)
    local id = HPI.RowId and HPI.RowId(rec, key) or rec.guid or key
    local ok, r, n = pcall(HPI.RankInLevel, HPI.RecIdx, card.class, card.spec, id, v, key, HPI.RowLevel(rec, card))
    if ok and num(r) and num(n) then rk, of = r, n end
  end
  if HPI.IlvlRankIn and num(card.ilvl) then
    local ok, r = pcall(HPI.IlvlRankIn, HPI.db, card.class, card.spec, card.ilvl, key, rec.guid)
    if ok and num(r) then rki = r end
  end
  return rk, of, rki
end


local function nodesText(tal)
  local nodes = type(tal) == "table" and tal.nodes
  if type(nodes) ~= "table" then return nil end
  local ids = {}
  for id, r in pairs(nodes) do if num(id) and num(r) and r > 0 then ids[#ids + 1] = id end end
  if #ids == 0 then return nil end
  table.sort(ids)
  local out = {}
  for i, id in ipairs(ids) do out[i] = id .. ":" .. nodes[id] end
  return table.concat(out, ",")
end



function HPI.SnapOf(rec, card, key)
  if HPI.RankEligible and not HPI.RankEligible(rec) then return nil end
  if type(rec) ~= "table" or type(rec.inspect) ~= "table" or type(card) ~= "table" or card.partial then return nil end
  local insp = rec.inspect
  if not num(insp.t) or insp.t <= 0 then return nil end
  local gear = HPI.GearCode(insp)
  if not gear then return nil end
  local tal
  local tp = type(insp.talents) == "table" and insp.talents.points
  if type(tp) == "table" and num(tp[1]) and num(tp[2]) and num(tp[3]) then tal = tp[1] .. "/" .. tp[2] .. "/" .. tp[3] end
  local level = num(insp.level) and insp.level or (num(rec.level) and rec.level or nil)
  local snap = { t = insp.t, level = level, spec = card.spec, guessed = card.guessed == true,
    ilvl = num(card.ilvl) and card.ilvl or nil, points = HPI.ScoreRaw(card), scoreRaw = HPI.ScoreRaw(card), x = card.x, y = card.y,
    gear = gear, tal = tal, src = (rec.src == "sync" or rec.src == "self") and rec.src or nil, wv = card.wv }
  if type(rec.guild) == "string" and rec.guild ~= "" then snap.guild = rec.guild end
  snap.rk, snap.of, snap.rki = rankNow(rec, card, key, insp.t)
  snap.nodes = nodesText(insp.talents)
  return snap
end

function HPI.SnapsInit(db)
  if type(db) ~= "table" then return nil end
  local s = db.snaps
  if type(s) ~= "table" then s = { v = 1, by = {} }; db.snaps = s end
  if s.v == nil then s.v = 1 end
  if type(s.by) ~= "table" then s.by = {} end
  return s
end

function HPI.SnapMine(db)
  local S = type(db) == "table" and type(db.snaps) == "table" and db.snaps or nil
  if not S then return {} end
  if type(S.mine) ~= "table" then
    S.mine = {}
    for _, f in ipairs({ "ownSpec", "ownSpecSets", "ownSpecHint" }) do
      for k in pairs(type(db[f]) == "table" and db[f] or {}) do if type(k) == "string" then S.mine[k] = true end end
    end
  end
  if type(S.own) == "string" then S.mine[S.own] = true end
  return S.mine
end

local function entryOf(db, key, make)
  local S = make and HPI.SnapsInit(db) or (type(db) == "table" and type(db.snaps) == "table" and db.snaps)
  if not S or type(S.by) ~= "table" or type(key) ~= "string" then return nil end
  local e = S.by[key]
  if type(e) ~= "table" then
    if not make then return nil end
    e = { marks = {} }
    S.by[key] = e
  end

  if type(e.marks) ~= "table" then e.marks = {} end
  local clean, sorted = {}, true
  for _, m in ipairs(e.marks) do
    if validSnap(m) then
      if clean[#clean] and clean[#clean].t >= m.t then sorted = false end
      clean[#clean + 1] = m
    end
  end
  if #clean ~= #e.marks or not sorted then
    if not sorted then table.sort(clean, function(a, b) return a.t < b.t end) end
    e.marks = clean
  end
  if not validSnap(e.cur) then e.cur = e.marks[#e.marks] end
  return e
end

local function same(a, b)
  return HPI.ScoreRaw(a) == HPI.ScoreRaw(b) and a.ilvl == b.ilvl and a.gear == b.gear and a.spec == b.spec and a.wv == b.wv and
    a.x == b.x and a.y == b.y and a.level == b.level and a.tal == b.tal and a.guessed == b.guessed and a.guild == b.guild
end

local function cap(marks, max)
  max = max or HPI.SNAP_MAX
  while #marks > max and #marks > 1 do table.remove(marks, 2) end
end






function HPI.SnapBest(marks)
  local best, out = {}, {}
  if type(marks) ~= "table" then return out end
  for i, m in ipairs(marks) do
    if type(m) == "table" then
      local sp = tostring(m.spec or "?") .. (m.guessed and "~" or "")
      local pts, il = tonumber(m.points), tonumber(m.ilvl)
      local b = best[sp]
      if not b then
        out[i] = true
        best[sp] = { pts = pts, il = il }
      else
        if (pts and (not b.pts or pts > b.pts)) or (il and (not b.il or il > b.il)) then out[i] = true end
        if pts and (not b.pts or pts > b.pts) then b.pts = pts end
        if il and (not b.il or il > b.il) then b.il = il end
      end
    end
  end
  return out
end


local function capOwn(marks, max)
  while #marks > max and #marks > 1 do
    local b, drop = HPI.SnapBest(marks), nil
    for i = 2, #marks - 1 do if not b[i] then drop = i; break end end
    table.remove(marks, drop or 2)
  end
end
local function capFor(own, marks, max) if own then capOwn(marks, max) else cap(marks, max) end end


local function nodesOnce(marks, i, snap)
  if not snap.nodes then return end
  for j = i - 1, 1, -1 do
    local m = marks[j]
    if m and m.nodes then
      if m.nodes == snap.nodes then snap.nodes = nil end
      return
    end
  end
end



local mergeOne
local function keepSpec(e, snap) end
function HPI.SnapMerge(db, key, snap)
  local res = mergeOne(db, key, snap)
  if res then
    local e = entryOf(db, key, false)
    if e then keepSpec(e, snap) end
  end
  return res
end
mergeOne = function(db, key, snap)
  if type(key) ~= "string" or key == "" or not validSnap(snap) then return nil end
  local e = entryOf(db, key, true)
  if not e then return nil end
  local own = HPI.SnapMine(db)[key] == true
  local marks, cur = e.marks, e.cur
  local gap = own and HPI.SNAP_GAP_OWN or HPI.SNAP_GAP
  local max = own and HPI.SNAP_OWN_MAX or HPI.SNAP_MAX
  if not cur then
    marks[1] = snap
    e.cur = snap
    return "mark"
  end
  if snap.t > cur.t then
    e.cur = snap
    local last = marks[#marks]
    if not last or snap.t - last.t >= gap then
      nodesOnce(marks, #marks + 1, snap)
      marks[#marks + 1] = snap
      capFor(own, marks, max)
      return "mark"
    end
    return "cur"
  end
  if snap.t == cur.t then


    snap.rk, snap.of, snap.rki = cur.rk, cur.of, cur.rki
    if snap.guild == nil then snap.guild = cur.guild end
    if same(snap, cur) or (cur.src == nil and snap.src ~= nil) then return nil end
    for i = #marks, 1, -1 do
      if marks[i].t == cur.t then marks[i] = snap; break end
    end
    e.cur = snap
    return "cur"
  end

  local i = 1
  while marks[i] and marks[i].t < snap.t do i = i + 1 end
  local lower, upper = marks[i - 1], marks[i] or cur
  if upper and upper.t == snap.t then return nil end
  if lower and snap.t - lower.t < gap then return nil end
  if upper and upper.t - snap.t < gap then return nil end
  table.insert(marks, i, snap)
  capFor(own, marks, max)
  return "old"
end







local SPEC_FIELDS = { "t", "level", "ilvl", "points", "scoreRaw", "x", "y", "wv", "rk", "of", "guild" }
local function specCopy(snap)
  local c = {}
  for _, f in ipairs(SPEC_FIELDS) do c[f] = snap[f] end
  return c
end
keepSpec = function(e, snap)
  if type(e) ~= "table" or not validSnap(snap) or type(snap.spec) ~= "string" or snap.spec == "" or snap.guessed then return end
  if type(e.specs) ~= "table" then e.specs = {} end
  local old = e.specs[snap.spec]
  if type(old) ~= "table" or not num(old.t) or snap.t >= old.t then e.specs[snap.spec] = specCopy(snap) end
end
HPI.SnapKeepSpec = keepSpec


function HPI.SnapKeepSet(db, key, card, rec)
  if type(card) ~= "table" or card.partial or card.guessed or type(card.spec) ~= "string" then return false end
  local insp = type(rec) == "table" and rec.inspect
  local gear, raw = HPI.GearCode(insp), HPI.ScoreRaw(card)
  if not gear or not num(raw) or not num(insp.t) then return false end
  local e = entryOf(db, key, false)
  if not e then return false end
  if type(e.sets) ~= "table" then e.sets = {} end
  local old = e.sets[card.spec]
  if type(old) == "table" and old.wv ~= card.wv then
    local items, present, empty = HPI.SnapItems(old), {}, {}
    for _, slot in ipairs(HPI.Rules.READ_SLOTS) do if items[slot] then present[slot] = true else empty[slot] = true end end
    local ok, c = pcall(HPI.BuildCard, { class = card.class, level = old.level, verdict = { spec = card.spec, specGuessed = false },
      inspect = { t = old.t, level = old.level, items = items, present = present, empty = empty } }, HPI.ReadRawStats, HPI.EnchantCounted())
    if not ok or type(c) ~= "table" or c.partial or not num(HPI.ScoreRaw(c)) then return false end
    old.points, old.scoreRaw, old.wv = c.points, HPI.ScoreRaw(c), card.wv
  end
  if type(old) == "table" and num(old.scoreRaw) and old.scoreRaw >= raw then return false end
  e.sets[card.spec] = { t = insp.t, level = rec.level, spec = card.spec, ilvl = card.ilvl, points = card.points,
    scoreRaw = raw, wv = card.wv, gear = gear }
  return true
end


function HPI.SnapSpecs(e)
  if type(e) ~= "table" then return nil end
  if type(e.specs) ~= "table" then
    e.specs = {}
    for _, m in ipairs(type(e.marks) == "table" and e.marks or {}) do keepSpec(e, m) end
    keepSpec(e, e.cur)
  end
  return e.specs
end




function HPI.SnapCompact(db)
  local S = type(db) == "table" and db.snaps
  if type(S) ~= "table" or type(S.by) ~= "table" then return 0 end
  local n = 0
  for _, e in pairs(S.by) do
    if type(e) == "table" and type(e.cur) == "table" and type(e.marks) == "table" then
      local last = e.marks[#e.marks]
      if last == e.cur or (type(last) == "table" and last.t == e.cur.t and same(last, e.cur)) then e.cur = nil; n = n + 1 end
    end
  end
  return n
end


function HPI.SnapList(db, key)
  local e = entryOf(db, key, false)
  if not e then return { marks = {} } end
  return e
end

local function round1(x) return math.floor(x * 10 + 0.5) / 10 end

local function changedSlots(a, b)
  local da, dbb = HPI.GearDecode(a) or {}, HPI.GearDecode(b) or {}
  local out = {}
  for slot = 1, SLOTS do
    if itemKey(da[slot]) ~= itemKey(dbb[slot]) then out[#out + 1] = slot end
  end
  return out
end

function HPI.SnapDiff(from, to, noChanged)
  if not validSnap(from) or not validSnap(to) then return nil end
  local out = { from = from, to = to, days = math.floor((to.t - from.t) / 86400 + 1e-9) }
  if num(from.ilvl) and num(to.ilvl) then out.dIlvl = round1(to.ilvl - from.ilvl) end
  if from.spec and from.spec == to.spec and num(HPI.ScoreRaw(from)) and num(HPI.ScoreRaw(to)) and from.wv == to.wv then
    out.dPoints = HPI.ScoreRaw(to) - HPI.ScoreRaw(from)
  end
  if num(from.x) and num(to.x) then out.dX = to.x - from.x end
  if not noChanged then out.changed = changedSlots(from.gear, to.gear) end
  return out
end



function HPI.SnapProgress(db, key, mode, noChanged)
  local e = entryOf(db, key, false)
  local to = e and e.cur
  if not validSnap(to) then return nil end
  local from
  if mode == "all" then
    from = e.marks[1]
    if not from or from == to or from.t >= to.t then return nil end
  else
    for i = #e.marks, 1, -1 do
      local m = e.marks[i]
      if to.t - m.t >= HPI.SNAP_GAP then from = m; break end
    end
    if not from then return nil end
  end
  return HPI.SnapDiff(from, to, noChanged)
end

function HPI.SnapDrop(db, key)
  local S = type(db) == "table" and type(db.snaps) == "table" and db.snaps
  if S and type(S.by) == "table" and key ~= nil then S.by[key] = nil end
end


function HPI.SnapPrune(db, ownKey)
  local S = type(db) == "table" and type(db.snaps) == "table" and db.snaps
  if not S or type(S.by) ~= "table" then return 0 end
  ownKey = ownKey or S.own
  if not ownKey and type(HPI.OwnKey) == "function" then
    local ok, k = pcall(HPI.OwnKey)
    if ok then ownKey = k end
  end
  local players = type(db.players) == "table" and db.players or {}
  local n, mine = 0, HPI.SnapMine(db)
  for key in pairs(S.by) do
    if key ~= ownKey and not mine[key] and players[key] == nil then S.by[key] = nil; n = n + 1 end
  end
  return n
end
