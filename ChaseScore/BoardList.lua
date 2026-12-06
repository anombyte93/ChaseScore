












local ADDON, HPI = ...

HPI.BOARD_LIST_V = 1
HPI.BOARD_LIST_GEN = 0
local EMPTY = {}
local PAT = "^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)$"
local cache = { site = false, wire = false, made = false, rows = nil, byId = nil }

local function n(s) local v = tonumber(s); if v and v == v then return v end return nil end
local function parse(src, tag, rows, seen)
  if type(src) ~= "table" or src.v ~= 1 or type(src.rows) ~= "table" then return end
  local guilds = type(src.guilds) == "table" and src.guilds or EMPTY
  local wvs = type(src.wvs) == "table" and src.wvs or EMPTY
  for _, line in ipairs(src.rows) do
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


function HPI.BoardList()
  if light() then return EMPTY end
  local site = rawget(_G, "ChaseScoreBoard")
  site = type(site) == "table" and site or nil
  local wire = HPI.db and type(HPI.db.wireBoard) == "table" and HPI.db.wireBoard or nil
  local made = wire and wire.made or nil
  if cache.rows and cache.site == site and cache.wire == wire and cache.made == made then return cache.rows end
  local rows, seen = {}, {}
  parse(site, "site", rows, seen)
  parse(wire, "wire", rows, seen)
  cache.site, cache.wire, cache.made, cache.rows, cache.byId = site, wire, made, rows, nil
  HPI.BOARD_LIST_GEN = HPI.BOARD_LIST_GEN + 1

  if HPI.db then HPI.db.boardListSeen = { n = #rows, made = site and site.made or nil, wire = made, t = time and time() or nil } end
  return rows
end


function HPI.BoardListPoints(r)
  if type(r) ~= "table" or not r.scoreRaw then return nil end
  local wv = HPI.WEIGHTS_VERSION
  if wv ~= nil and r.wv ~= nil and r.wv ~= wv then return nil end
  return r.scoreRaw
end


function HPI.BoardListId(r) return r.guid or r.key end


function HPI.BoardListIntoIndex(idx)
  if not idx then return 0 end
  local put = 0
  for _, r in ipairs(HPI.BoardList()) do
    local v = HPI.BoardListPoints(r)
    local id = HPI.BoardListId(r)
    if v and id then
      local b = idx.spec and idx.spec[r.class .. ":" .. r.spec]
      local have = (b and b.by[id]) or (b and r.key and b.by[r.key])
      if not have then HPI.IndexPut(idx, r.class, r.spec, id, v); HPI.IndexClassPut(idx, r.class, id); put = put + 1 end
    end
  end
  return put
end
