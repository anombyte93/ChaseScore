 
 
 
 
 
local _, HPI = ...
HPI = HPI or {}

local NAMES = { HUNTER = "Hunter", SHAMAN = "Shaman", ROGUE = "Rogue", DRUID = "Druid", MAGE = "Mage",
	WARLOCK = "Warlock", PRIEST = "Priest", PALADIN = "Paladin", WARRIOR = "Warrior" }

local function isSecret(v)
	local f = issecretvalue
	if type(f) ~= "function" then return false end
	local ok, r = pcall(f, v)
	if not ok then return true end
	return r == true
end
local function read(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok or isSecret(a) or isSecret(b) then return nil end
	return a, b
end

local index = { data = nil, byFirst = {} }
local function data()
	local d = rawget(_G, "ChaseScoreEnemyLog")
	if type(d) ~= "table" or type(d.players) ~= "table" then return nil end
	if index.data ~= d then
		index.data, index.byFirst = d, {}
		for key in pairs(d.players) do
			local first = type(key) == "string" and key:match("^([^%-]+)") or nil
			if first then index.byFirst[first] = (index.byFirst[first] == nil) and key or false end
		end
	end
	return d
end

function HPI.EnemyLogRow(key)
	local d = data()
	return d and type(key) == "string" and d.players[key] or nil
end
local function rowForUnit(unit)
	local d = data()
	if not d or type(unit) ~= "string" then return nil end
	if read(UnitIsPlayer, unit) ~= true then return nil end
	if read(UnitCanAttack, "player", unit) ~= true then return nil end
	local name, realm = read(UnitName, unit)
	if type(name) ~= "string" or name == "" then return nil end
	if type(realm) == "string" and realm ~= "" then return d.players[name .. "-" .. realm] end
	local key = index.byFirst[name]
	return key and d.players[key] or nil
end
 
function HPI.EnemyLogRowForUnit(unit)
	local ok, row = pcall(rowForUnit, unit)
	return ok and type(row) == "table" and row or nil
end

local function ago(t)
	local now = (type(time) == "function" and time()) or 0
	local s = now - (tonumber(t) or now)
	if s < 3600 then return math.max(1, math.floor(s / 60)) .. "m ago" end
	if s < 86400 then return math.floor(s / 3600) .. "h ago" end
	return math.floor(s / 86400) .. "d ago"
end

function HPI.EnemyLogLine(row)
	if type(row) ~= "table" then return nil end
	local who = {}
	if NAMES[row.class] then who[#who + 1] = NAMES[row.class] end
	if type(row.level) == "number" then who[#who + 1] = tostring(row.level) end
	local s = "From the combat log: " .. (#who > 0 and table.concat(who, " ") or "enemy")
	if type(row.zone) == "string" then s = s .. ", last seen " .. row.zone end
	if row.last then s = s .. " " .. ago(row.last) end
	local k = {}
	if (tonumber(row.killedYou) or 0) > 0 then k[#k + 1] = "killed you " .. row.killedYou .. "x" end
	if (tonumber(row.youKilled) or 0) > 0 then k[#k + 1] = "you killed them " .. row.youKilled .. "x" end
	if #k > 0 then s = s .. " - " .. table.concat(k, ", ") end
	return s
end

local base = HPI.AddUnitLines
function HPI.AddUnitLines(tooltip, unit, maxReasons, ...)
	local added = false
	if type(base) == "function" then
		local ok, r = pcall(base, tooltip, unit, maxReasons, ...)
		added = ok and r == true
	end
	 
	if HPI.InfoTipIsShort and HPI.InfoTipIsShort(tooltip) then return added end
	local ok, row = pcall(rowForUnit, unit)
	local line = ok and HPI.EnemyLogLine(row) or nil
	if line and type(tooltip) == "table" and type(tooltip.AddLine) == "function" then
		pcall(tooltip.AddLine, tooltip, line, 0.85, 0.55, 0.55, true)
		added = true
	end
	return added
end

return HPI
