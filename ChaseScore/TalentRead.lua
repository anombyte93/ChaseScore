

local ADDON, HPI = ...

local function cfgID()
  local c = Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID
  if type(c) == "number" then return c end
  return -1
end


local function distinct(list)
  local set, out = {}, {}
  for _, v in ipairs(list) do if not set[v] then set[v] = true; out[#out + 1] = v end end
  table.sort(out)
  return out
end








local lastWhy
local function no(why) lastWhy = why; return nil end

local function readConfig(id, wantLayout)
  lastWhy = nil
  local CT = C_Traits
  if type(CT) ~= "table" then return no("api") end
  local config = HPI.Safe(CT.GetConfigInfo, id)
  local treeIDs = HPI.Field(config, "treeIDs")
  if type(treeIDs) ~= "table" then return no("config") end
  local nodes = {}
  for _, treeID in ipairs(treeIDs) do
    if HPI.IsSecret(treeID) then return no("secret tree") end
    local ids = HPI.Safe(CT.GetTreeNodes, treeID)
    if type(ids) ~= "table" then return no("tree nodes") end
    for _, nodeID in ipairs(ids) do
      if HPI.IsSecret(nodeID) then return no("secret node") end
      local info = HPI.Safe(CT.GetNodeInfo, id, nodeID)
      if type(info) ~= "table" then return no("node info") end
      local x, y = HPI.Field(info, "posX"), HPI.Field(info, "posY")
      local bought, active = HPI.Field(info, "ranksPurchased"), HPI.Field(info, "activeRank")
      if type(x) ~= "number" or type(y) ~= "number" then return no("position") end
      local mx = HPI.Field(info, "maxRanks")
      local entries = HPI.Field(info, "entryIDs")
      local entry = type(entries) == "table" and entries[1] or nil
      nodes[#nodes + 1] = { x = x, y = y, bought = type(bought) == "number" and bought or 0,
        active = type(active) == "number" and active or 0, id = nodeID,
        max = type(mx) == "number" and mx or nil, entry = type(entry) == "number" and not HPI.IsSecret(entry) and entry or nil }
    end
  end
  if #nodes == 0 then return no("no nodes") end
  local total = 0
  for _, n in ipairs(nodes) do total = total + n.bought end
  local field = "bought"
  if total == 0 then field = "active" end


  local xs = {}
  for i, n in ipairs(nodes) do xs[i] = n.x end
  xs = distinct(xs)
  if #xs < 3 then return no("xs=" .. #xs) end
  local gaps = {}
  for i = 2, #xs do gaps[#gaps + 1] = xs[i] - xs[i - 1] end
  table.sort(gaps)
  local median = gaps[math.ceil(#gaps / 2)]
  local treeOfX, tree, firstX = {}, 1, { xs[1] }
  for i, x in ipairs(xs) do
    if i > 1 and (x - xs[i - 1]) > median * 1.5 then tree = tree + 1; firstX[tree] = x end
    treeOfX[x] = tree
  end
  if tree ~= 3 then return no("trees=" .. tree .. " xs=" .. #xs) end

  local points, ys = { 0, 0, 0 }, { {}, {}, {} }
  for _, n in ipairs(nodes) do
    local t = treeOfX[n.x]
    points[t] = points[t] + n[field]
    ys[t][#ys[t] + 1] = n.y
  end
  local deepest, capstone, tierOfTree = { 0, 0, 0 }, { false, false, false }, {}
  for t = 1, 3 do
    local rows = distinct(ys[t])
    local tierOf = {}
    for i, y in ipairs(rows) do tierOf[y] = i end
    tierOfTree[t] = tierOf
    for _, n in ipairs(nodes) do
      if treeOfX[n.x] == t and n[field] > 0 then
        local tier = tierOf[n.y]
        if tier > deepest[t] then deepest[t] = tier end
        if tier == 7 then capstone[t] = true end
      end
    end
    if #rows < 7 then capstone[t] = nil end
  end




  local ranks, trees, drawn, all = {}, {}, {}, {}
  local step = median > 0 and median or 1
  local function spellOf(n)
    if not n.entry then return 0 end
    local e = HPI.Safe(CT.GetEntryInfo, id, n.entry)
    local def = e and HPI.Field(e, "definitionID")
    local d = type(def) == "number" and not HPI.IsSecret(def) and HPI.Safe(CT.GetDefinitionInfo, def) or nil
    local sp = d and HPI.Field(d, "spellID")
    if type(sp) == "number" and not HPI.IsSecret(sp) and sp > 0 then return sp end
    return 0
  end
  for _, n in ipairs(nodes) do
    if type(n.id) == "number" and (n[field] > 0 or wantLayout) then
      local t = treeOfX[n.x]
      local col = math.floor((n.x - firstX[t]) / step + 0.5) + 1
      local row = tierOfTree[t][n.y]
      local spell = spellOf(n)
      local cell = t .. ":" .. col .. ":" .. row .. ":" .. (n.max or 0) .. ":" .. spell
      if n[field] > 0 then
        ranks[n.id] = n[field]
        drawn[#drawn + 1] = { n.id, cell }
      end
      if wantLayout then all[#all + 1] = { n.id, cell .. ":" .. (n.entry or 0) } end
    end
  end
  local function join(list)
    table.sort(list, function(a, b) return a[1] < b[1] end)
    for i, d in ipairs(list) do list[i] = d[1] .. ":" .. d[2] end
    return list[1] and table.concat(list, ",") or nil
  end
  for i, t in ipairs(treeIDs) do if type(t) == "number" then trees[i] = t end end
  return { points = points, spent = points[1] + points[2] + points[3], deepest = deepest, capstone = capstone,
    t = HPI.Now(), nodes = next(ranks) and ranks or nil, cfg = { trees = trees },
    draw = join(drawn) }, wantLayout and join(all) or nil
end



local WHY_KEYS, WHY_MAX = 40, 1000000
function HPI.TalentWhyNote(class, why)
  local db = HPI.db
  if type(db) ~= "table" or type(why) ~= "string" then return end
  if type(db.probes) ~= "table" then db.probes = {} end
  local P = db.probes.talentWhy
  if type(P) ~= "table" then P = {}; db.probes.talentWhy = P end
  local k = (type(class) == "string" and class:match("^%u+$") or "?") .. " " .. why
  if P[k] == nil then
    local n = 0
    for _ in pairs(P) do n = n + 1 end
    if n >= WHY_KEYS then return end
  end
  P[k] = math.min(WHY_MAX, (tonumber(P[k]) or 0) + 1)
end


function HPI.ReadTalents(wantLayout, class)
  if not HPI.FlagLive("talents") then return nil end
  if type(C_Traits) ~= "table" or HPI.Safe(C_Traits.HasValidInspectData) ~= true then return nil end
  local t, layout = readConfig(cfgID(), wantLayout)
  if not t then pcall(HPI.TalentWhyNote, class, lastWhy) end
  return t, layout
end


function HPI.ReadOwnTalents(wantLayout)
  local CC = type(C_ClassTalents) == "table" and C_ClassTalents or nil
  local id = CC and HPI.Safe(CC.GetActiveConfigID)
  if type(id) ~= "number" then return nil end
  local t, layout = readConfig(id, wantLayout)
  if not t then
    local _, c = HPI.Safe(UnitClass, "player")
    pcall(HPI.TalentWhyNote, HPI.Plain(c, "string"), "own " .. tostring(lastWhy))
  end
  return t, layout
end


function HPI.TalentLayoutPut(db, class, layout)
  if type(db) ~= "table" or type(class) ~= "string" or type(layout) ~= "string" then return false end
  local n = 0
  for _ in layout:gmatch("[^,]+") do n = n + 1 end
  db.talentLayout = type(db.talentLayout) == "table" and db.talentLayout or {}
  local _, build = HPI.Safe(GetBuildInfo)
  db.talentLayout[class] = { draw = layout, n = n, t = HPI.Now(), b = HPI.Plain(build, "string") }
  return true
end


function HPI.TalentLayoutWanted(db, class)
  local L = type(db) == "table" and type(db.talentLayout) == "table" and db.talentLayout[class]
  if type(L) ~= "table" or type(L.draw) ~= "string" then return true end
  local _, build = HPI.Safe(GetBuildInfo)
  build = HPI.Plain(build, "string")
  return build ~= nil and L.b ~= nil and L.b ~= build
end


function HPI.TalentLayout(db, class)
  local out = {}
  local L = type(db) == "table" and type(db.talentLayout) == "table" and db.talentLayout[class]
  local s = type(L) == "table" and L.draw
  if type(s) ~= "string" then return out end
  for id, t, c, r, mx, sp, en in s:gmatch("(%d+):(%d+):(%d+):(%d+):(%d+):(%d+):(%d+)") do
    t = tonumber(t)
    if t >= 1 and t <= 3 then
      out[tonumber(id)] = { tree = t, col = tonumber(c), row = tonumber(r), max = tonumber(mx) > 0 and tonumber(mx) or nil,
        spell = tonumber(sp) > 0 and tonumber(sp) or nil, entry = tonumber(en) > 0 and tonumber(en) or nil }
    end
  end
  return out
end



function HPI.TalentDraw(tal)
  local out = {}
  local s = type(tal) == "table" and tal.draw
  if type(s) ~= "string" then return out end
  for id, t, c, r, mx, sp in s:gmatch("(%d+):(%d+):(%d+):(%d+):(%d+):(%d+)") do
    t = tonumber(t)
    if t >= 1 and t <= 3 then
      out[tonumber(id)] = { tree = t, col = tonumber(c), row = tonumber(r), max = tonumber(mx) > 0 and tonumber(mx) or nil,
        spell = tonumber(sp) > 0 and tonumber(sp) or nil }
    end
  end
  return out
end
