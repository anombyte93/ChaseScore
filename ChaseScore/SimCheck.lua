









local ADDON, HPI = ...
local function plainNum(v) return type(v) == "number" and v == v and v > -math.huge and v < math.huge end
local function data() local d = HPI_SIMCHECK; return type(d) == "table" and d or nil end

function HPI.SimRole(class, spec)
  local r = spec and HPI.ROLE_OF and HPI.ROLE_OF[spec]
  r = r and r[class]
  if r == "tank" or r == "heal" then return r end
  if HPI.ROLE_TANK_SPECS and HPI.ROLE_TANK_SPECS[class] and HPI.ROLE_TANK_SPECS[class][spec] then return "tank" end
  if HPI.HEALER_SPECS and HPI.HEALER_SPECS[class] and HPI.HEALER_SPECS[class][spec] then return "heal" end
  return "dps"
end

function HPI.SimStatus(class, spec, key)
  if not (class and spec) then return nil end
  if HPI.SimRole(class, spec) ~= "dps" then return "role" end
  local d = data()
  local sk = tostring(class) .. ":" .. tostring(spec)
  if not (d and type(d.bis) == "table" and type(d.bis[sk]) == "table") then return "spec" end
  local row = type(d.players) == "table" and key and d.players[key]
  if type(row) == "table" and row.spec == sk and plainNum(row.score) then return "simmed", row end
  return "top3"
end

local function thousands(n) return HPI.Thousands and HPI.Thousands(math.floor(n + 0.5)) or tostring(math.floor(n + 0.5)) end
local function when(t)
  if not plainNum(t) then return "" end
  return date and date("%d %b %H:%M", t) or tostring(t)
end
local function shortName(key) return (tostring(key):gsub("%-", " ")) end

function HPI.SimView(class, spec, key)
  local st, row = HPI.SimStatus(class, spec, key)
  if not st then return nil end
  if st ~= "simmed" then return nil end
  if st == "top3" then return nil end
  local d = data()
  local sk = row.spec
  local bis = d.bis[sk]
  local over = row.score > 1000
  local text = "Sim score " .. thousands(row.score) .. (over and " (beats the BiS kit)" or "")
  local tip = { "Simmed " .. thousands(row.dps) .. " DPS" .. (type(row.rot) == "string" and (" (" .. row.rot .. ")") or
    " on the spec's preset talents") .. (plainNum(row.own) and ("; with own talents: " .. thousands(row.own) .. " DPS") or "") }
  if plainNum(bis.dps) then
    tip[#tip + 1] = "1,000 = the BiS kit: " .. thousands(bis.dps) .. " DPS" ..
      ((type(bis.rot) == "string" and (" (" .. bis.rot .. ")")) or (bis.talents and (" (" .. bis.talents .. ")")) or "")
  end
  if plainNum(bis.subs) and bis.subs > 0 then
    tip[#tip + 1] = "BiS kit: " .. bis.subs .. (bis.subs == 1 and " slot" or " slots") .. " substituted (item not in the simulator)"
  end
  local pr = type(d.profile) == "table" and d.profile or {}
  tip[#tip + 1] = "Fight: a level " .. tostring(pr.target or "?") .. " target, " .. tostring(pr.secs or "?") ..
    " s, one target, buffs: " .. tostring(pr.buffs or "none") .. ", " .. tostring(pr.iters or "?") .. " runs"

  local spec3 = type(d.specs) == "table" and d.specs[sk]
  local order = type(spec3) == "table" and spec3.order
  if type(order) == "table" and #order > 1 and HPI.MedalsFor and HPI.db and HPI.db.players then
    local mine = {}
    for _, k in ipairs(order) do
      local p = HPI.db.players[k]
      local e
      for _, m in ipairs(p and HPI.MedalsFor(p, k) or {}) do if m.m == "points" and m.scope == "spec" then e = m end end
      mine[#mine + 1] = { k = k, rank = e and e.rank or 99 }
    end
    local agrees = true
    for i = 2, #mine do if mine[i].rank < mine[i - 1].rank then agrees = false end end
    if agrees then tip[#tip + 1] = "The sim agrees with ChaseScore's order for this spec's top 3."
    else
      local names = {}
      for i, k in ipairs(order) do names[#names + 1] = i .. ". " .. shortName(k) end
      tip[#tip + 1] = "Sim disagrees. Its order: " .. table.concat(names, ", ")
      text = text .. " - sim disagrees"
    end
  end
  tip[#tip + 1] = "Simmed " .. when(row.t)
  return { text = text, hex = over and "a335ee" or "d9d9d9", tip = tip }
end
