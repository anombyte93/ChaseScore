






local ADDON, HPI = ...

do
  local D = HPI.DEFAULTS and HPI.DEFAULTS.settings
  if type(D) == "table" and D.perfCity == nil then D.perfCity = false end
  if type(HPI.SETTING_SPEC) == "table" and not HPI.SETTING_SPEC.perfCity then HPI.SETTING_SPEC.perfCity = { kind = "bool" } end
  local have = false
  for _, k in ipairs(type(HPI.SETTING_ORDER) == "table" and HPI.SETTING_ORDER or {}) do if k == "perfCity" then have = true end end
  if type(HPI.SETTING_ORDER) == "table" and not have then HPI.SETTING_ORDER[#HPI.SETTING_ORDER + 1] = "perfCity" end
end

local HELP = { perfCity = { "Performance mode in cities", "In Orgrimmar, Stormwind and the other capitals, the background " ..
  "inspect and the nameplate rank badges and record lines pause, so crowded cities stay smooth. The score under names " ..
  "stays, and inspecting your target or a player you hover still works. Off by default: turn it on only if a " ..
  "crowded city still stutters.", "Paused in capital cities.", "Everything runs in cities too (the default)." } }
local helpOrig = HPI.SettingHelp
if type(helpOrig) == "function" then
  HPI.SettingHelp = function(id)
    local h = HELP[id]
    if not h then return helpOrig(id) end
    return { label = h[1], what = h[2], on = h[3], off = h[4], kind = "bool", default = "off" }
  end
end
if type(HPI.SETTINGS_GROUPS) == "table" then
  local have = false
  for _, g in ipairs(HPI.SETTINGS_GROUPS) do if g.id == "perf" then have = true end end
  if not have then
    HPI.SETTINGS_GROUPS[#HPI.SETTINGS_GROUPS + 1] = { id = "perf", head = "Performance", col = 2, items = { { key = "perfCity" } } }
  end
end


local setOrig = HPI.SetSetting
if type(setOrig) == "function" then
  HPI.SetSetting = function(k, ...)
    local r = { setOrig(k, ...) }
    if HPI.InspectWake then pcall(HPI.InspectWake) end
    if HPI.CdWake then pcall(HPI.CdWake) end
    if k == "perfCity" then
      if HPI.PerfZoneChanged then HPI.PerfZoneChanged() end
      if HPI.PlatesRefreshSoon then pcall(HPI.PlatesRefreshSoon) end
    end
    return unpack(r)
  end
end







local function applySaved()
  local s = HPI.db and HPI.db.settings
  HPI.OFF = (type(s) == "table" and s.off == true) or nil
end
HPI.OffApplySaved = applySaved
if type(CreateFrame) == "function" then
  local of = CreateFrame("Frame")
  pcall(of.RegisterEvent, of, "PLAYER_LOGIN")
  of:SetScript("OnEvent", function() pcall(applySaved) end)
end
if HPI.SlashAdd then
  HPI.SlashAdd("off", function()
    if HPI.db and type(HPI.db.settings) == "table" then HPI.db.settings.off = true end
    HPI.OFF = true
    HPI.Print("OFF: everything ChaseScore runs is stopped now (scores, plates and tooltips stop updating). /cs on turns it back on.")
  end, "/cs off - stop everything ChaseScore runs, at once (stays off after /reload)")
  HPI.SlashAdd("on", function()
    if HPI.db and type(HPI.db.settings) == "table" then HPI.db.settings.off = nil end
    HPI.OFF = nil
    HPI.Print("ON: ChaseScore runs again. A /reload brings back anything that was half-way when it went off.")
  end, "/cs on - run again after /cs off")
end

if HPI.SlashAdd then
  HPI.SlashAdd("perf", function(rest)
    rest = type(rest) == "string" and rest:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
    if rest == "reset" then HPI.PerfReset(); HPI.Print("Cost meter reset: wait a minute, then /cs perf."); return end
    for _, l in ipairs(HPI.PerfLines(10)) do HPI.Print(l) end
    local city = HPI.InCapital and HPI.InCapital()
    HPI.Print("Capital city: " .. (city and "yes" or "no") .. "; performance mode in cities " ..
      ((HPI.db and HPI.db.settings and HPI.db.settings.perfCity == true) and "on" or "off") ..
      ((city and HPI.CityPaused and HPI.CityPaused()) and " (background inspect and plate ranks paused here)" or "") .. ".")
  end, "/cs perf [reset] - what this addon costs: the top 10 parts by milliseconds per second")
end



if type(CreateFrame) == "function" and HPI.IsForever and HPI.IsForever() then
  local zf = CreateFrame("Frame")
  for _, e in ipairs({ "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED" }) do pcall(zf.RegisterEvent, zf, e) end
  HPI.PerfFrame(zf, "Perf")
  zf:SetScript("OnEvent", function()
    if HPI.PerfZoneChanged then HPI.PerfZoneChanged() end
    if HPI.InspectWake then pcall(HPI.InspectWake) end
  end)
end







HPI.PERF_LOG_EVERY, HPI.PERF_LOG_MAX, HPI.PERF_LOG_TOP = 60, 180, 12
do
  local last, lastAt = {}, nil
  local function wallNow() return (type(GetTime) == "function" and GetTime()) or 0 end
  local function plates()
    local n = 0
    for i = 1, 40 do if HPI.Safe(UnitExists, "nameplate" .. i) == true then n = n + 1 end end
    return n
  end
  function HPI.PerfLogTick()
    local db = HPI.db
    if type(db) ~= "table" or type(HPI.PERF) ~= "table" then return end
    local now = wallNow()
    local span = lastAt and (now - lastAt) or (now - (HPI.PERF.since or now))
    lastAt = now
    local top, total = {}, 0
    for m, r in pairs(HPI.PERF.rows) do
      local p = last[m]
      if not p then p = { ms = 0, n = 0 }; last[m] = p end

      if r.ms < p.ms or r.n < p.n then p.ms, p.n = 0, 0 end
      local dms, dn = r.ms - p.ms, r.n - p.n
      p.ms, p.n = r.ms, r.n
      if dn > 0 then
        total = total + dms
        top[#top + 1] = { m, math.floor(dms * 10 + 0.5) / 10, dn, math.floor((r.max or 0) * 100 + 0.5) / 100 }
      end
    end
    table.sort(top, function(a, b) return a[2] > b[2] end)
    for i = #top, HPI.PERF_LOG_TOP + 1, -1 do top[i] = nil end
    local log = db.perfLog
    if type(log) ~= "table" or type(log.rows) ~= "table" then log = { v = 1, rows = {} }; db.perfLog = log end
    local rows = log.rows
    rows[#rows + 1] = { t = (type(time) == "function" and time()) or 0, span = math.floor(span * 10 + 0.5) / 10,
      ms = math.floor(total * 10 + 0.5) / 10, top = top, city = (HPI.InCapital and HPI.InCapital()) and true or false,
      light = (HPI.Light and HPI.Light()) and true or false, plates = plates() }
    while #rows > HPI.PERF_LOG_MAX do table.remove(rows, 1) end
  end
  local function logTick()
    local ok, err = pcall(HPI.PerfLogTick)
    if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "performance log", err) end
  end
  if type(CreateFrame) == "function" then
    local lf = CreateFrame("Frame")
    pcall(lf.RegisterEvent, lf, "PLAYER_LOGOUT")
    lf:SetScript("OnEvent", logTick)
  end
  if C_Timer and C_Timer.NewTicker then
    HPI.perfLogTicker = C_Timer.NewTicker(HPI.PERF_LOG_EVERY, logTick)
  end
end
