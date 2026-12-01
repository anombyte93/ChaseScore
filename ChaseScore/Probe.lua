 
 
 
 
local ADDON, HPI = ...

 
HPI.NAME_FINDER_DELAY, HPI.NAME_FINDER_SLICE, HPI.NAME_FINDER_MAX = 20, 2000, 4000
 
 
HPI.NAME_FINDER_PATTERNS = { "Inspect", "Honor", "PvP", "PVP", "Rank", "Season", "Layer", "GuildInfo", "Trait",
  "LFG", "LFGList", "GroupFinder", "Applicant", "SearchResult", "LookingFor", "PartyInfo" }
local FRAME_PATTERNS = { "LFG", "GroupFinder" }

local function matches(name, pats)
  for _, p in ipairs(pats) do if name:find(p, 1, true) then return true end end
  return false
end

 
function HPI.NameFinderNew(G, build)
  return { G = G, key = nil, names = {}, seen = {}, n = 0, steps = 0, done = false, partial = false, build = build }
end

local function keep(st, name)
  if st.seen[name] or #st.names >= HPI.NAME_FINDER_MAX then return end
  st.seen[name] = true
  st.names[#st.names + 1] = name
end

 
 
function HPI.NameFinderStep(st, slice)
  if st.done then return true end
  slice = slice or HPI.NAME_FINDER_SLICE
  st.steps = st.steps + 1
  local G, k, v = st.G, st.key, nil
  for _ = 1, slice do
    local ok
    ok, k, v = pcall(next, G, k)
    if not ok then st.partial, st.done = true, true; return true end  
    if k == nil then st.done = true; return true end
    st.n = st.n + 1
    if type(k) == "string" then
      local tv = type(v)
      if tv == "function" and matches(k, HPI.NAME_FINDER_PATTERNS) then keep(st, k)
      elseif tv == "table" and k:sub(1, 2) == "C_" then
        local all = matches(k, HPI.NAME_FINDER_PATTERNS)
        local okw = pcall(function()
          for mk, mv in pairs(v) do
            if type(mk) == "string" and type(mv) == "function" and (all or matches(mk, HPI.NAME_FINDER_PATTERNS)) then
              keep(st, k .. "." .. mk)
            end
          end
        end)
        if not okw then st.partial = true end
      elseif tv == "table" and k:sub(-5) == "Frame" and matches(k, FRAME_PATTERNS) then keep(st, k)
      end
    end
  end
  st.key = k
  return false
end

 
function HPI.NameFinderResult(st, now)
  table.sort(st.names)
  return { t = now, build = st.build, n = st.n, steps = st.steps, partial = st.partial, count = #st.names, names = st.names }
end

local finder
function HPI.NameFinderStart()
  if HPI.nameFinderStarted then return false end
  HPI.nameFinderStarted = true  
  HPI.After(HPI.NAME_FINDER_DELAY, function()
    local okb, _, build = pcall(GetBuildInfo)
    finder = HPI.NameFinderNew(_G, okb and type(build) == "string" and build or nil)
    local function step()
      if not finder then return end
      if HPI.CanCompute and not HPI.CanCompute() then HPI.After(1, step); return end  
      local ok, done = pcall(HPI.NameFinderStep, finder)
      if not ok then finder.partial, done = true, true end
      if done then
        if HPI.db and type(HPI.db.probes) == "table" then HPI.db.probes.apiNames = HPI.NameFinderResult(finder, HPI.Now()) end
        finder = nil
      else
        HPI.After(0, step)
      end
    end
    step()
  end)
  return true
end

 
 
 
 
 
HPI.LAYER_STALE = 600
local layerAt, layerVal = nil, nil
function HPI.CurrentLayer(force)
  local now = HPI.Now()
  if not force and layerAt and now - layerAt < 5 then return layerVal end
  layerAt, layerVal = now, nil
  local ok, res = pcall(function()
    local db = _G.LayerSwapDB
    local layers = type(db) == "table" and db.layers
    if type(layers) ~= "table" then return nil end
    local best
    for id, l in pairs(layers) do
      if type(l) == "table" and type(l.last) == "number" and (not best or l.last > best.last) then best = l; best._id = id end
    end
    if not best or now - best.last > HPI.LAYER_STALE then return nil end
    local id = tostring(best.id or best._id)
    best._id = nil
    return { id = id:match("^(%d+)%-") or id, t = now }
  end)
  if ok then layerVal = res end
  return layerVal
end

 
 
 
 
function HPI.SpyRow(key)
  if type(key) ~= "string" then return nil end
  local ok, res = pcall(function()
    local db = _G.SpyPerCharDB
    if type(db) ~= "table" then return nil end
    local pd = type(db.PlayerData) == "table" and db.PlayerData[key]
    local kos = type(db.KOSData) == "table" and db.KOSData[key] ~= nil
    if type(pd) ~= "table" and not kos then return nil end
    pd = type(pd) == "table" and pd or {}
    local w, l = tonumber(pd.wins), tonumber(pd.loses)
    return { kos = (kos or pd.kos == true) or nil, wins = w and w > 0 and w or nil, loses = l and l > 0 and l or nil }
  end)
  return ok and res or nil
end
