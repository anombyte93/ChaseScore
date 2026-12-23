












local ADDON, HPI = ...

HPI.BOARD_LIST_V = 1
HPI.BOARD_LIST_GEN = 0
local EMPTY = {}
local PAT = "^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)$"
local cache = { site = false, wire = false, made = false, rows = nil, byId = nil }

local function n(s) local v = tonumber(s); if v and v == v then return v end return nil end
local function parse(src, tag, rows, seen, y)
  if type(src) ~= "table" or src.v ~= 1 or type(src.rows) ~= "table" then return end
  if y then y() end
  local guilds = type(src.guilds) == "table" and src.guilds or EMPTY
  local wvs = type(src.wvs) == "table" and src.wvs or EMPTY


  for i, line in ipairs(src.rows) do
    if y and (i % 8 == 0 or i % 200 == 0) then y() end
    if type(line) == "string" then
      local key, guid, name, sur, class, spec, sc, il, lv, gi, t, wi = line:match(PAT)
      if key and key ~= "" and class ~= "" and spec ~= "" then
        local id = key .. "|" .. spec
        if not seen[id] then
          seen[id] = true
          local g = guilds[n(gi) or 0]
          rows[#rows + 1] = { key = key, guid = guid ~= "" and guid or nil, name = name ~= "" and name or nil,
            sur = sur ~= "" and sur or nil, class = class, spec = spec, scoreRaw = n(sc), ilvl = n(il), level = n(lv),
            guild = type(g) == "string" and g ~= "" and g or nil, t = n(t), wv = wvs[n(wi) or 0], src = tag }
        end
      end
    end
  end
end


function HPI.BoardListParse(src, tag)
  local rows, seen = {}, {}
  parse(src, tag, rows, seen)
  return rows
end

local function light()
  if not HPI.Light then return false end
  local ok, on = pcall(HPI.Light)
  return ok and on == true
end

local function sources()
  local site = rawget(_G, "ChaseScoreBoard")
  site = type(site) == "table" and site or nil
  local wire = HPI.db and type(HPI.db.wireBoard) == "table" and HPI.db.wireBoard or nil
  return site, wire, wire and wire.made or nil
end
local function ready(site, wire, made)
  return cache.rows and cache.site == site and cache.wire == wire and cache.made == made and cache.db == HPI.db
end
local refreshPending = false
local function queueRefresh()
  if refreshPending or not C_Timer or type(C_Timer.After) ~= "function" then return end
  refreshPending = true
  local function refresh()
    if HPI.OFF then refreshPending = false; return end
    if HPI.CanCompute and not HPI.CanCompute() then return C_Timer.After(0.5, refresh) end
    refreshPending = false
    if HPI.BoardRefresh then HPI.BoardRefresh(true) end
  end


  C_Timer.After(HPI.STAGGER_GAP, refresh)
end
local function build(y)
  while true do
    if light() then return EMPTY end
    local site, wire, made = sources()
    if ready(site, wire, made) then return cache.rows end
    local db, rows, seen = HPI.db, {}, {}
    parse(site, "site", rows, seen, y)
    if y then y() end
    parse(wire, "wire", rows, seen, y)
    local s, w, m = sources()

    if db == HPI.db and site == s and wire == w and made == m then
      if light() then return EMPTY end
      if ready(site, wire, made) then return cache.rows end
      cache.site, cache.wire, cache.made, cache.rows, cache.byId = site, wire, made, rows, nil
      cache.db = db
      HPI.BOARD_LIST_GEN = HPI.BOARD_LIST_GEN + 1
      if db then db.boardListSeen = { n = #rows, made = site and site.made or nil, wire = made, t = time and time() or nil } end
      if y then queueRefresh() end
      return rows
    end
    if y then y() end
  end
end



function HPI.BoardList(y)
  if light() then return EMPTY end
  local site, wire, made = sources()
  if ready(site, wire, made) then return cache.rows end
  if y then return build(y) end
  if not (cache.job and not cache.job.done) then
    local h = HPI.SliceRun("BoardList", build, function(_, job)
      if cache.job == job then cache.job = nil end
    end)
    if not h.done then cache.job = h end
  end
  return cache.db == HPI.db and cache.rows or EMPTY
end


function HPI.BoardListPoints(r)
  if type(r) ~= "table" or not r.scoreRaw then return nil end
  local wv = HPI.WEIGHTS_VERSION
  if wv ~= nil and r.wv ~= nil and r.wv ~= wv then return nil end
  return r.scoreRaw
end


function HPI.BoardListId(r) return r.guid or r.key end


function HPI.BoardListIntoIndex(idx, y)
  if not idx then return 0 end
  if not y and HPI.StaggerOn and HPI.StaggerOn() then
    return 0, HPI.SliceRun("BoardList:index", function(check) return HPI.BoardListIntoIndex(idx, check) end,
      function(result, job) job.applied = result ~= nil end)
  end


  while true do
    local rows = HPI.BoardList(y)
    if #rows == 0 then return 0 end
    local site, wire, made = sources()
    local version = HPI.IndexVersion(idx)
    local out, touched, put = HPI.NewIndex(), {}, 0
    for k, b in pairs(idx.spec) do
      local c = { arr = {}, by = {} }; out.spec[k] = c
      for id, v in pairs(b.by) do c.by[id] = v; if y then y() end end
      for i, v in ipairs(b.arr) do c.arr[i] = v; if y then y() end end
    end
    for class, ids in pairs(idx.class) do
      local c = {}; out.class[class] = c
      for id, v in pairs(ids) do c[id] = v; if y then y() end end
      out.classN[class] = idx.classN[class]
    end
    for i, r in ipairs(rows) do
      if y and i % 8 == 0 then y() end
      local v, id = HPI.BoardListPoints(r), HPI.BoardListId(r)
      if v and id then
        local k = r.class .. ":" .. HPI.RankSpec(r.spec, r.level)
        local b = out.spec[k]
        local have = HPI.IndexHas(out, r.class, r.spec, id, r.key)
        v = HPI.LevelValue(v, r.class, r.spec, r.level)
        if not have then


          if type(v) == "number" and v == v then
            if not b then b = { arr = {}, by = {} }; out.spec[k] = b end
            b.by[id], b.arr[#b.arr + 1] = v, v
            touched[k] = true
          end
          HPI.IndexClassPut(out, r.class, id)
          put = put + 1
        end
      end
    end
    for k in pairs(touched) do
      HPI.SortSliced(out.spec[k].arr, function(a, b) return a > b end, y)
    end
    local s, w, m = sources()
    if version == HPI.IndexVersion(idx) and site == s and wire == w and made == m then
      idx.spec, idx.class, idx.classN = out.spec, out.class, out.classN
      HPI.IndexChanged(idx)
      return put
    end
    if y then y() end
  end
end
