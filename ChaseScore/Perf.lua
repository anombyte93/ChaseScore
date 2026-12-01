












local ADDON, HPI = ...

local P = { rows = {}, since = nil }
HPI.PERF = P
local clock = type(debugprofilestop) == "function" and debugprofilestop or nil
local function wall() return (type(GetTime) == "function" and GetTime()) or 0 end

local function row(module)
  local r = P.rows[module]
  if not r then r = { ms = 0, n = 0, max = 0 }; P.rows[module] = r end
  return r
end
function HPI.PerfAdd(module, ms)
  local r = row(module)
  r.ms, r.n = r.ms + ms, r.n + 1
  if ms > r.max then r.max = ms end
end



function HPI.IsOff() return HPI.OFF == true end
function HPI.PerfFn(module, fn)
  if type(fn) ~= "function" then return fn end
  if not clock then
    return function(...) if HPI.OFF then return end return fn(...) end
  end
  local r = row(module)
  return function(...)
    if HPI.OFF then return end
    local t0 = clock()
    local a, b, c, d = fn(...)
    local ms = clock() - t0
    r.ms, r.n = r.ms + ms, r.n + 1
    if ms > r.max then r.max = ms end
    return a, b, c, d
  end
end






HPI.TICK_OVER, HPI.TICK_REST, HPI.TICK_REST_MAX = 8, 3, 2


local function timerResult(module, ok, ...)
  if not ok then
    local err = ...
    if HPI.CaptureError then pcall(HPI.CaptureError, module, err) end
    error(err, 0)
  end
  return ...
end
local function timerGuard(module, fn)
  if type(fn) ~= "function" then return fn end
  return function(...) return timerResult(module, pcall(fn, ...)) end
end
HPI.TimerErrorGuard = timerGuard
function HPI.PerfTicker(module, sec, fn, n)
  if not (C_Timer and C_Timer.NewTicker) then return nil end
  local metered = timerGuard(module, HPI.PerfFn(module, fn))
  if n ~= nil or not clock or type(fn) ~= "function" then return C_Timer.NewTicker(sec, metered, n) end
  local restUntil
  return C_Timer.NewTicker(sec, function(...)
    if HPI.OFF then return end
    if restUntil then
      local now = wall()
      if now < restUntil and now > restUntil - HPI.TICK_REST_MAX - 1 then
        local r = row(module .. ":rested"); r.n = r.n + 1
        return
      end
      restUntil = nil
    end
    local t0 = clock()
    metered(...)
    local ms = clock() - t0
    if ms > HPI.TICK_OVER then restUntil = wall() + math.min(HPI.TICK_REST_MAX, ms * HPI.TICK_REST / 1000) end
  end)
end
function HPI.PerfAfter(module, sec, fn)
  if not (C_Timer and C_Timer.After) then return nil end
  return C_Timer.After(sec, timerGuard(module, HPI.PerfFn(module, fn)))
end


function HPI.PerfFrame(frame, module)
  if type(frame) ~= "table" or rawget(frame, "perfModule") then return frame end
  local set = frame.SetScript
  if type(set) ~= "function" then return frame end
  frame.perfModule = module
  frame.SetScript = function(self, kind, fn, ...)
    if (kind == "OnEvent" or kind == "OnUpdate") and type(fn) == "function" then
      fn = HPI.PerfFn(module .. (kind == "OnUpdate" and ":update" or ""), fn)
    end
    return set(self, kind, fn, ...)
  end
  return frame
end


function HPI.PerfReset()
  for _, r in pairs(P.rows) do r.ms, r.n, r.max = 0, 0, 0 end
  P.since = wall()
end
P.since = wall()


function HPI.PerfTop(max)
  local span = math.max(1, wall() - (P.since or wall()))
  local out = {}
  for m, r in pairs(P.rows) do
    if r.n > 0 then out[#out + 1] = { module = m, ms = r.ms, n = r.n, perSec = r.ms / span, max = r.max, calls = r.n / span } end
  end
  table.sort(out, function(a, b) return a.perSec > b.perSec end)
  for i = #out, (max or 10) + 1, -1 do out[i] = nil end
  return out, span
end


function HPI.PerfGame()
  local AP = HPI.Global and HPI.Global("C_AddOnProfiler")
  local E = HPI.Global and HPI.Global("Enum.AddOnProfilerMetric")
  if type(AP) ~= "table" or type(AP.GetAddOnMetric) ~= "function" or type(E) ~= "table" then return nil end
  if type(AP.IsEnabled) == "function" and HPI.Safe(AP.IsEnabled) == false then return nil end
  local m = E.RecentAverageTime
  if m == nil then return nil end
  local plain = function(v) return HPI.Plain and HPI.Plain(v, "number") or (type(v) == "number" and v or nil) end
  local out = { mine = plain(HPI.Safe(AP.GetAddOnMetric, ADDON or "ChaseScore", m)) }
  if type(AP.GetOverallMetric) == "function" then out.addons = plain(HPI.Safe(AP.GetOverallMetric, m)) end
  if type(AP.GetApplicationMetric) == "function" then out.frame = plain(HPI.Safe(AP.GetApplicationMetric, m)) end
  if out.mine == nil then return nil end
  return out
end

function HPI.PerfLines(max)
  local top, span = HPI.PerfTop(max or 10)
  local total = 0
  for _, r in pairs(P.rows) do total = total + r.ms end
  local out = {}
  local g = HPI.PerfGame()
  if g then
    local line = string.format("Game profiler: %s %.3f ms a frame", HPI.BRAND or "ChaseScore", g.mine)
    if g.addons and g.addons > 0 then
      line = line .. string.format(", all addons %.3f ms (%s %.0f%% of addon time)", g.addons, HPI.BRAND_SHORT or "CS",
        100 * g.mine / g.addons)
    end
    if g.frame and g.frame > 0 then line = line .. string.format(", whole frame %.2f ms", g.frame) end
    out[#out + 1] = line .. "."
  end
  out[#out + 1] = string.format("%s cost over the last %d s: %.2f ms/s in all (%.1f%% of one core)", HPI.BRAND or "ChaseScore",
    span, total / span, total / span / 10)
  for i, r in ipairs(top) do
    out[#out + 1] = string.format("%d. %s  %.3f ms/s  (%d calls, %.1f/s, worst %.2f ms)", i, r.module, r.perSec, r.n,
      r.calls, r.max)
  end
  if #top == 0 then out[#out + 1] = "Nothing measured yet." end
  return out
end


P.CAPITALS = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true,
  [1947] = true, [1954] = true }
P.CAPITAL_NAMES = { ["Stormwind City"] = true, ["Orgrimmar"] = true, ["Ironforge"] = true, ["Thunder Bluff"] = true,
  ["Darnassus"] = true, ["Undercity"] = true }
local capital
function HPI.InCapital()
  if capital ~= nil then return capital end
  local yes = false
  local M = HPI.Global and HPI.Global("C_Map")
  local best = type(M) == "table" and M.GetBestMapForUnit
  local id = HPI.Plain and HPI.Plain(HPI.Safe(best, "player"), "number")
  if id and P.CAPITALS[id] then yes = true end
  if not yes then
    local z = HPI.Plain and HPI.Plain(HPI.Safe(GetRealZoneText), "string")
    if z and P.CAPITAL_NAMES[z] then yes = true end
  end
  capital = yes
  return yes
end
function HPI.CityPaused()
  local s = HPI.db and HPI.db.settings
  if not (type(s) == "table" and s.perfCity == true) then return false end
  return HPI.InCapital()
end
function HPI.PerfZoneChanged() capital = nil end


