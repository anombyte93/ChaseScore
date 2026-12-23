







local ADDON, HPI = ...

local DAY = 86400
local function num(v) return type(v) == "number" and v == v end
local function round1(x) return math.floor(x * 10 + 0.5) / 10 end
local function dayText(t)
  if HPI.DayText then
    local ok, s = pcall(HPI.DayText, t)
    if ok and type(s) == "string" then return s end
  end
  return "?"
end
local function thousands(v) return HPI.Thousands and HPI.Thousands(v) or tostring(math.floor(v + 0.5)) end
local function ilvlText(x) return (string.format("%.1f", round1(x)):gsub("%.0$", "")) end
local function signed(v, fmt) return (v > 0 and "+" or "-") .. fmt(math.abs(v)) end


function HPI.SnapSeries(db, key)
  local list = HPI.SnapList and HPI.SnapList(db, key) or { marks = {} }
  local out = {}
  for _, m in ipairs(type(list.marks) == "table" and list.marks or {}) do
    if type(m) == "table" and num(m.t) then out[#out + 1] = m end
  end
  local cur = list.cur
  if type(cur) == "table" and num(cur.t) and (not out[#out] or cur.t > out[#out].t) then out[#out + 1] = cur end
  return out
end

function HPI.SnapHistory(db, key)
  local h = { points = {}, ilvl = {}, rank = {}, changes = {}, breaks = {} }
  local snaps = HPI.SnapSeries(db, key)
  h.n = #snaps
  local lastP
  local who = type(db) == "table" and type(db.players) == "table" and db.players[key]
  if type(who) ~= "table" and HPI.OwnKey and key == HPI.OwnKey() and HPI.OwnRecord then who = HPI.OwnRecord() end
  local class = type(who) == "table" and who.class or nil
  for _, s in ipairs(snaps) do
    if num(s.points) then
      local gap = lastP ~= nil and (lastP.spec ~= s.spec or lastP.wv ~= s.wv)
      local raw = HPI.LevelValue(HPI.ScoreRaw(s), class, s.spec, s.level)
      h.points[#h.points + 1] = { s.t, HPI.CapScore(raw), gap = gap or nil, spec = s.spec, raw = raw }
      if gap and lastP.spec ~= s.spec then h.breaks[#h.breaks + 1] = { t = s.t, from = lastP.spec, to = s.spec } end
      lastP = s
    end
    if num(s.ilvl) then h.ilvl[#h.ilvl + 1] = { s.t, s.ilvl } end
    if num(s.rk) then h.rank[#h.rank + 1] = { s.t, s.rk, s.of } end
  end
  for i = #snaps, 2, -1 do
    local a, b = snaps[i - 1], snaps[i]
    local d = HPI.SnapDiff and HPI.SnapDiff(a, b) or {}
    local c = { t = b.t, slots = d.changed or {} }
    if num(d.dPoints) and math.abs(d.dPoints) >= 1 then c.dPoints = d.dPoints end
    if num(d.dIlvl) and math.abs(d.dIlvl) >= 0.05 then c.dIlvl = d.dIlvl end
    if num(a.x) and num(b.x) and a.x ~= b.x then c.dX, c.fromX, c.toX = b.x - a.x, a.x, b.x end
    if type(a.guild) == "string" and type(b.guild) == "string" and a.guild ~= b.guild then
      c.guildFrom, c.guildTo = a.guild, b.guild
    end
    if a.spec and b.spec and a.spec ~= b.spec then c.specFrom, c.specTo = a.spec, b.spec end
    if c.slots[1] or c.dPoints or c.dIlvl or c.dX or c.guildTo or c.specTo then h.changes[#h.changes + 1] = c end
  end
  local p = type(db) == "table" and type(db.players) == "table" and db.players[key] or nil
  local first = snaps[1] and snaps[1].t
  local last = snaps[#snaps] and snaps[#snaps].t
  if type(p) == "table" then
    if num(p.first) and (not first or p.first < first) then first = p.first end
    if num(p.last) and (not last or p.last > last) then last = p.last end
  end
  h.first = first
  h.seen = (type(p) == "table" and num(p.count) and p.count > 0) and p.count or #snaps
  h.days = (first and last) and math.floor((last - first) / DAY + 1e-9) or 0
  return h
end


local SLOT_WORD = { [1] = "head", [2] = "neck", [3] = "shoulder", [4] = "shirt", [5] = "chest", [6] = "waist",
  [7] = "legs", [8] = "feet", [9] = "wrist", [10] = "hands", [11] = "ring 1", [12] = "ring 2", [13] = "trinket 1",
  [14] = "trinket 2", [15] = "back", [16] = "main hand", [17] = "off hand", [18] = "ranged", [19] = "tabard" }
HPI.HIST_SLOT_WORD = SLOT_WORD


function HPI.HistChangeLine(c)
  if type(c) ~= "table" then return nil end
  local words = {}
  for _, s in ipairs(c.slots or {}) do words[#words + 1] = SLOT_WORD[s] or tostring(s) end
  local nums = {}
  if c.dPoints then nums[#nums + 1] = signed(c.dPoints, thousands) .. " " .. HPI.BRAND end
  if c.dIlvl then nums[#nums + 1] = signed(c.dIlvl, ilvlText) .. " item level" end
  if c.fromX and c.toX then nums[#nums + 1] = "enchanted " .. c.fromX .. " to " .. c.toX end
  if c.specTo then nums[#nums + 1] = "now " .. tostring(c.specTo) end
  if c.guildTo then nums[#nums + 1] = "left " .. c.guildFrom .. ", joined " .. c.guildTo end
  local s = dayText(c.t) .. ":"
  if words[1] then s = s .. " " .. table.concat(words, ", ") .. "." end
  if nums[1] then s = s .. " " .. table.concat(nums, ", ") end
  return s
end


function HPI.HistBreakText(h)
  local b = type(h) == "table" and h.breaks and h.breaks[#h.breaks]
  if not b then return nil end
  return "Spec changed on " .. dayText(b.t) .. ": the line starts again."
end


function HPI.HistRankSteps(rank, nowRk, max)
  local steps = {}
  for _, r in ipairs(rank or {}) do
    if num(r[2]) and (not steps[#steps] or steps[#steps][2] ~= r[2]) then steps[#steps + 1] = r end
  end
  if num(nowRk) and steps[#steps] and steps[#steps][2] == nowRk then steps[#steps] = nil end
  max = max or 3
  local out = {}
  for i = math.max(1, #steps - max + 1), #steps do out[#out + 1] = "#" .. steps[i][2] .. " on " .. dayText(steps[i][1]) end
  if num(nowRk) then out[#out + 1] = "#" .. nowRk .. " now" end
  if not out[1] then return nil end
  return table.concat(out, ", ")
end


function HPI.HistSummary(h, own)
  if type(h) ~= "table" or not num(h.first) then return nil end
  local days = h.days == 1 and "1 day" or (h.days .. " days")
  if own then
    return "Since " .. dayText(h.first) .. ": " .. (h.n == 1 and "1 day" or (h.n .. " days")) .. " marked, tracked " ..
      days .. "."
  end
  return "First seen " .. dayText(h.first) .. ". Seen " .. (h.seen == 1 and "once" or (h.seen .. " times")) ..
    ". Tracked " .. days .. "."
end



function HPI.HistRankMove(db, key, nowRk)
  if not num(nowRk) then return nil end
  local snaps = HPI.SnapSeries(db, key)
  local newest = snaps[#snaps]
  if not newest then return nil end
  for i = #snaps, 1, -1 do
    local s = snaps[i]
    if newest.t - s.t >= (HPI.SNAP_GAP or 7 * DAY) and num(s.rk) then return s.rk - nowRk end
  end
  return nil
end


function HPI.RankBadge(rk, of, label, rki, move)
  if not (num(rk) and num(of) and of >= 1) then return nil end
  label = label or ""
  local b = { main = "#" .. rk .. " of " .. of .. " " .. label .. (of > 1 and "s" or "") }
  if of == 1 then b.top = "The only one seen so far"
  else b.top = "Top " .. math.max(1, math.floor(rk / of * 100 + 0.5)) .. "%" end
  if num(rki) then b.ilvl = "#" .. rki .. " by item level" end
  if num(move) and move ~= 0 then
    b.move, b.up = (move > 0 and "up " or "down ") .. math.abs(move), move > 0
  end
  return b
end





function HPI.ChartPoints(series, w, h, pad)
  if type(series) ~= "table" or #series < 2 then return nil end
  pad = pad or 0
  local t0, t1, v0, v1 = math.huge, -math.huge, math.huge, -math.huge
  for _, p in ipairs(series) do
    t0, t1 = math.min(t0, p[1]), math.max(t1, p[1])
    v0, v1 = math.min(v0, p[2]), math.max(v1, p[2])
  end
  local out = {}
  for i, p in ipairs(series) do
    local x
    if t1 > t0 then x = pad + (p[1] - t0) / (t1 - t0) * (w - 2 * pad) else x = pad + (i - 1) / (#series - 1) * (w - 2 * pad) end
    local y
    if v1 > v0 then y = pad + (p[2] - v0) / (v1 - v0) * (h - 2 * pad) else y = h / 2 end
    out[i] = { x = x, y = y, gap = p.gap, t = p[1], v = p[2] }
  end
  return out, v0, v1
end





local ilvlCache = { db = nil, at = -1e9, spec = {}, kOf = {}, vOf = {}, keyOfGuid = {} }
HPI.ILVL_RANK_EVERY = 5
local function clock() return HPI.Clock and HPI.Clock() or 0 end
local function wipe(t) for k in pairs(t) do t[k] = nil end return t end
local function buildIlvl(db)

  local spec, kOf, vOf, keyOfGuid = wipe(ilvlCache.spec), wipe(ilvlCache.kOf), wipe(ilvlCache.vOf), wipe(ilvlCache.keyOfGuid)
  local by = type(db) == "table" and type(db.snaps) == "table" and type(db.snaps.by) == "table" and db.snaps.by or {}
  local players = type(db) == "table" and type(db.players) == "table" and db.players or {}
  local ownKey = type(db) == "table" and type(db.snaps) == "table" and db.snaps.own or nil
  local ownClass
  if ownKey and HPI.OwnRecord then
    local ok, r = pcall(HPI.OwnRecord)
    if ok and type(r) == "table" then ownClass = r.class end
  end
  for key, e in pairs(by) do
    local cur = type(e) == "table" and (e.cur or (type(e.marks) == "table" and e.marks[#e.marks])) or nil
    local p = players[key]
    local class = (type(p) == "table" and p.class) or (key == ownKey and ownClass) or nil
    if type(cur) == "table" and num(cur.ilvl) and cur.spec and class and not cur.guessed and
      (not HPI.RankEligible or HPI.RankEligible(p)) then
      local k = class .. ":" .. cur.spec
      local a = spec[k]
      if not a then a = {}; spec[k] = a end
      a[#a + 1] = cur.ilvl
      kOf[key], vOf[key] = k, cur.ilvl
      local g = type(p) == "table" and p.guid or nil
      if g ~= nil and keyOfGuid[g] == nil then keyOfGuid[g] = key end
    end
  end
  ilvlCache.db, ilvlCache.at, ilvlCache.spec, ilvlCache.kOf, ilvlCache.vOf, ilvlCache.keyOfGuid = db, clock(), spec, kOf, vOf,
    keyOfGuid
end
HPI.IlvlRankState = ilvlCache


function HPI.IlvlRankIn(db, class, spec, ilvl, key, guid)
  if HPI.RankEligible and not HPI.RankEligible(db and db.players and db.players[key]) then return nil end
  if not (num(ilvl) and class and spec) then return nil end
  if ilvlCache.db ~= db or clock() - ilvlCache.at >= HPI.ILVL_RANK_EVERY then buildIlvl(db) end
  local k = class .. ":" .. spec
  local selfKey = key and ilvlCache.kOf[key] and key or nil
  if not selfKey and guid then selfKey = ilvlCache.keyOfGuid[guid] end
  local above = 0
  for _, v in ipairs(ilvlCache.spec[k] or {}) do if v > ilvl + 1e-9 then above = above + 1 end end
  if selfKey and ilvlCache.kOf[selfKey] == k and ilvlCache.vOf[selfKey] > ilvl + 1e-9 then above = above - 1 end
  return 1 + above
end
