









local ADDON, HPI = ...

local RS = { LINES = 3, DEATHS = 6 }
HPI.RUNS = RS
local ROLE_ORDER = { t = 1, h = 2, d = 3 }
local ROLE_WORD = { t = "Tank", h = "Healer", d = "Damage" }
HPI.RUNS_ROLE = ROLE_WORD

local function num(v) return type(v) == "number" and v == v and v > -1e15 and v < 1e15 end
local function int(v) return num(v) and math.floor(v + 0.5) or 0 end
local function str(v) return type(v) == "string" and v or nil end


local cache = { list = {}, byId = {}, byKey = {} }
local function index()
  local D = HPI.RUN_DATA
  local runs = type(D) == "table" and D.runs or nil
  if cache.D == D and cache.runs == runs and cache.n == (type(runs) == "table" and #runs or 0) then return cache end
  cache = { D = D, runs = runs, n = type(runs) == "table" and #runs or 0, list = {}, byId = {}, byKey = {}, match = {} }
  if type(runs) ~= "table" then return cache end
  for _, r in ipairs(runs) do
    if type(r) == "table" and str(r.id) and num(r.t0) and type(r.m) == "table" then cache.list[#cache.list + 1] = r end
  end
  table.sort(cache.list, function(a, b)
    if a.t0 ~= b.t0 then return a.t0 > b.t0 end
    return a.id < b.id
  end)
  for _, r in ipairs(cache.list) do
    cache.byId[r.id] = r
    for key, m in pairs(r.m) do
      if type(key) == "string" and type(m) == "table" then
        local l = cache.byKey[key]
        if not l then l = {}; cache.byKey[key] = l end
        l[#l + 1] = r
      end
    end
  end
  return cache
end

function HPI.RunsList() return index().list end
function HPI.RunsGet(id) return id ~= nil and index().byId[id] or nil end
function HPI.RunsFor(key) return type(key) == "string" and index().byKey[key] or {} end
function HPI.RunsCount() return #index().list end




function HPI.RunsOutcome(run)
  if type(run) ~= "table" then return "ended" end
  local kills = type(run.kills) == "table" and run.kills or {}
  local n = 0
  for _, b in ipairs(kills) do
    if type(b) == "string" then
      n = n + 1
      if HPI.RunIsFinal and HPI.RunIsFinal(run.map, run.inst, b) then return "finished" end
    end
  end
  if n == 0 or (HPI.RunFinalKnown and HPI.RunFinalKnown(run.map, run.inst)) then return "fell apart" end
  return "ended"
end


function HPI.RunsName(db, key)
  if type(key) ~= "string" then return "?", nil end
  local p = type(db) == "table" and type(db.players) == "table" and db.players[key]
  if type(p) == "table" and HPI.FullName(p) then return HPI.FullName(p), p.class end
  local b = type(db) == "table" and type(db.groups) == "table" and type(db.groups.by) == "table" and db.groups.by[key]
  if type(b) == "table" and str(b.name) then return HPI.FullName({ name = b.name, sur = b.sur }) or b.name, b.class end
  local first, rest = key:match("^([^%-]+)%-(.+)$")
  if first then return first .. HPI.NameSep() .. rest, nil end
  return key, nil
end

local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end




local function groupGen(G)
  return tostring(type(G.order) == "table" and #G.order or 0) .. "|" .. tostring(type(G.cur) == "table" and G.cur.id or "")
end

local function matchOne(db, run)
  local G = type(db) == "table" and db.groups
  if type(G) ~= "table" or type(G.runs) ~= "table" or type(run) ~= "table" then return nil end
  local best, bestOv
  local r1 = num(run.t1) and run.t1 or run.t0
  local rinst = str(run.inst) and run.inst:lower() or nil
  local function consider(g)
    if type(g) ~= "table" or g.id == nil or not num(g.t0) then return end
    local same = (num(run.map) and run.map > 0 and num(g.map) and g.map == run.map) or
      (rinst ~= nil and str(g.inst) and g.inst:lower() == rinst)
    if not same then return end
    local g1 = num(g.t1) and g.t1 or HPI.Now()
    local ov = math.min(r1, g1) - math.max(run.t0, g.t0)
    if ov <= 0 then return end
    local shared = false
    for k in pairs(type(g.m) == "table" and g.m or {}) do
      if k ~= run.own and type(run.m) == "table" and run.m[k] then shared = true; break end
    end
    if not shared then return end
    if not bestOv or ov > bestOv then best, bestOv = g.id, ov end
  end
  for _, g in pairs(G.runs) do consider(g) end
  local cur = G.cur
  if type(cur) == "table" and cur.id then
    consider({ id = cur.id, map = cur.map, inst = cur.inst, t0 = cur.t0, t1 = cur.last, m = cur.m })
  end
  return best
end

function HPI.RunsMatch(db, run)
  if type(run) ~= "table" or not str(run.id) then return nil end
  local G = type(db) == "table" and db.groups
  if type(G) ~= "table" then return nil end
  local c = index()
  local gen = groupGen(G)
  if c.matchGen ~= gen or c.matchDb ~= db then c.match, c.matchGen, c.matchDb, c.back = {}, gen, db, nil end
  local hit = c.match[run.id]
  if hit == nil then
    hit = matchOne(db, run) or false
    c.match[run.id] = hit
  end
  return hit or nil
end


function HPI.RunsForGroup(db, gid)
  if gid == nil then return nil end
  local c = index()
  local G = type(db) == "table" and db.groups
  if type(G) ~= "table" then return nil end
  HPI.RunsMatch(db, c.list[1] or {})
  if not c.back then
    c.back = {}
    for _, r in ipairs(c.list) do
      local g = HPI.RunsMatch(db, r)
      if g and not c.back[g] then c.back[g] = r end
    end
  end
  return c.back[gid]
end



function HPI.RunsLine(run, key, db)
  local m = type(run) == "table" and type(run.m) == "table" and run.m[key]
  if type(m) ~= "table" then return "" end
  local s = HPI.DayText(run.t0) .. " " .. tostring(str(run.inst) or "?") .. ", " .. HPI.RunsOutcome(run)
  if m.r == "h" then s = s .. ", " .. HPI.Thousands(int(m.h)) .. " healing per second"
  else s = s .. ", " .. HPI.Thousands(int(m.d)) .. " damage per second" end
  s = s .. ", " .. plural(int(m.dead), "death", "deaths")
  if db and HPI.VoteGet then
    local gid = HPI.RatingKey and HPI.RatingKey(db, run) or HPI.RunsMatch(db, run)
    local v = gid and HPI.VoteGet(db, gid, key)
    if v then s = s .. ", " .. plural(v, "star", "stars") end
  end
  return s
end


function HPI.RunsStarNums(db, gid, key)
  local run = type(gid) == "string" and gid:sub(1, 4) == "log:" and HPI.RunsGet(gid:sub(5)) or HPI.RunsForGroup(db, gid)
  local m = run and run.m[key]
  if type(m) ~= "table" then return nil end
  local main = m.r == "h" and (HPI.Thousands(int(m.h)) .. " hps") or (HPI.Thousands(int(m.d)) .. " dps")
  return main .. ", " .. plural(int(m.dead), "death", "deaths")
end




function HPI.RunsPlayerLines(db, key, n)
  local out, used = {}, {}
  for _, r in ipairs(HPI.RunsFor(key)) do
    local gid = HPI.RunsMatch(db, r)
    if gid then used[gid] = true end
    out[#out + 1] = { text = HPI.RunsLine(r, key, db), id = r.id, gid = gid, t = r.t0 }
  end
  local G = type(db) == "table" and db.groups
  local b = type(G) == "table" and type(G.by) == "table" and G.by[key]
  if type(b) == "table" and type(b.runs) == "table" and type(G.runs) == "table" then
    for _, gid in ipairs(b.runs) do
      local g = G.runs[gid]
      if type(g) == "table" and not used[gid] and HPI.GroupRunLine then
        used[gid] = true
        out[#out + 1] = { text = HPI.GroupRunLine(g, key), gid = gid, t = num(g.t0) and g.t0 or 0 }
      end
    end
  end
  table.sort(out, function(a, b2)
    if a.t ~= b2.t then return a.t > b2.t end
    return tostring(a.id or a.gid) < tostring(b2.id or b2.gid)
  end)
  local cap = num(n) and n or RS.LINES
  while #out > cap do table.remove(out) end
  return out
end


local function clock(t)
  local d = (type(date) == "function" and date) or (os and os.date)
  local ok, s = pcall(d, "%H:%M", t)
  return ok and type(s) == "string" and s or "?"
end
local function mmss(s)
  s = int(s)
  return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
local OUTCOME_WORD = { finished = "Finished", ["fell apart"] = "Fell apart", ended = "Ended" }



function HPI.RunsPage(db, run, pull)
  local pg = { rows = {}, pulls = {}, deaths = {} }
  if type(run) ~= "table" then return pg end
  pg.title = tostring(str(run.inst) or "?")
  local fights = type(run.fights) == "table" and run.fights or {}
  for i, f in ipairs(fights) do
    if type(f) == "table" then
      pg.pulls[#pg.pulls + 1] = { i = i, b = tostring(str(f.b) or "?"), ok = f.ok == 1, s = int(f.s) }
    end
  end
  local sel = num(pull) and type(fights[pull]) == "table" and fights[pull] or nil
  local gid = HPI.RatingKey and HPI.RatingKey(db, run) or HPI.RunsMatch(db, run)
  if sel then
    pg.pull = pull
    pg.sub = tostring(str(sel.b) or "?") .. ", " .. (sel.ok == 1 and "killed" or "not killed") .. " in " .. mmss(sel.s) ..
      ". " .. HPI.DayText(sel.t or run.t0) .. ", " .. clock(num(sel.t) and sel.t or run.t0) .. "."
  else
    local kills = type(run.kills) == "table" and run.kills or {}
    local nk = 0
    for _, b in ipairs(kills) do if type(b) == "string" then nk = nk + 1 end end
    local minutes = math.max(1, int(((num(run.t1) and run.t1 or run.t0) - run.t0) / 60))
    local w = int(run.wipes)
    pg.sub = HPI.DayText(run.t0) .. ", " .. clock(run.t0) .. ". " .. (OUTCOME_WORD[HPI.RunsOutcome(run)] or "Ended") ..
      ". " .. plural(minutes, "minute", "minutes") .. ", " .. plural(nk, "boss", "bosses") .. ", " ..
      (w == 0 and "no wipes" or plural(w, "wipe", "wipes")) .. "."
  end
  local deaths, envs = {}, {}
  for key, m in pairs(run.m) do
    if type(key) == "string" and type(m) == "table" then
      local name, class = HPI.RunsName(db, key)
      local role = (m.r == "t" or m.r == "h") and m.r or "d"
      local row = { key = key, name = name, class = class, role = role, roleWord = ROLE_WORD[role], own = key == run.own }
      if sel then
        local e = type(sel.m) == "table" and sel.m[key] or nil
        e = type(e) == "table" and e or {}
        row.d, row.h, row.dead = int(e.d), int(e.h), e.x == 1 and 1 or 0
      else
        row.d, row.h, row.dead = int(m.d), int(m.h), int(m.dead)
        row.int, row.disp, row.env = int(m.int), int(m.disp), int(m.env)
        if row.env > 0 then envs[#envs + 1] = { name = name, v = row.env } end
        for _, d in ipairs(type(m.die) == "table" and m.die or {}) do
          if type(d) == "table" then deaths[#deaths + 1] = { t = num(d.t) and d.t or 0, name = name, sp = str(d.sp), by = str(d.by) } end
        end
      end
      if gid and HPI.VoteGet then row.stars = HPI.VoteGet(db, gid, key) end
      pg.rows[#pg.rows + 1] = row
    end
  end
  table.sort(pg.rows, function(a, b)
    if a.role ~= b.role then return ROLE_ORDER[a.role] < ROLE_ORDER[b.role] end
    local va = a.role == "h" and a.h or a.d
    local vb = b.role == "h" and b.h or b.d
    if va ~= vb then return va > vb end
    return a.name < b.name
  end)
  table.sort(deaths, function(a, b) return a.t < b.t end)
  for i = 1, math.min(#deaths, RS.DEATHS) do
    local d = deaths[i]

    local by = d.by and (type(run.m[d.by]) == "table" and (HPI.RunsName(db, d.by)) or d.by) or nil
    local what
    if d.sp and by then what = d.sp .. " from " .. by
    elseif d.sp then what = d.sp
    elseif by then what = by end
    pg.deaths[i] = d.name .. (what and (": " .. what) or " died") .. ", " .. clock(d.t)
  end
  if #deaths > RS.DEATHS then pg.deaths[#pg.deaths + 1] = "and " .. (#deaths - RS.DEATHS) .. " more" end
  if #envs > 0 then
    table.sort(envs, function(a, b) return a.v > b.v end)
    local parts = {}
    for _, e in ipairs(envs) do parts[#parts + 1] = e.name .. " " .. HPI.Thousands(e.v) end
    pg.env = "Fire, lava and falls taken: " .. table.concat(parts, ", ")
  end
  return pg
end
