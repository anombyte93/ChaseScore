






local ADDON, HPI = ...
if not HPI.IsForever() then return end

local PO = { WINDOW = 10, LIMIT = 80, STRIKES = 2, REST = 120, EVERY = 4, SCALE_MIN = 70, SCALE_MAX = 140 }
HPI.POLISH = PO
local function settings() return HPI.db and type(HPI.db.settings) == "table" and HPI.db.settings or nil end
local function say(t) if HPI.Print then HPI.Print(t) end end
local function wall() return (type(GetTime) == "function" and GetTime()) or 0 end


do
  local D, SP = HPI.DEFAULTS and HPI.DEFAULTS.settings, HPI.SETTING_SPEC
  if type(D) == "table" then
    if D.lagGuard == nil then D.lagGuard = true end
    if D.windowScale == nil then D.windowScale = 100 end
  end
  if type(SP) == "table" then
    SP.lagGuard = SP.lagGuard or { kind = "bool" }
    SP.windowScale = SP.windowScale or { kind = "num", min = PO.SCALE_MIN, max = PO.SCALE_MAX, step = 5 }
  end
  if type(HPI.SETTING_ORDER) == "table" then
    local have = {}
    for _, k in ipairs(HPI.SETTING_ORDER) do have[k] = true end
    for _, k in ipairs({ "lagGuard", "windowScale" }) do if not have[k] then HPI.SETTING_ORDER[#HPI.SETTING_ORDER + 1] = k end end
  end
  for _, g in ipairs(type(HPI.SETTINGS_GROUPS) == "table" and HPI.SETTINGS_GROUPS or {}) do
    if g.id == "perf" and type(g.items) == "table" then g.items[#g.items + 1] = { key = "lagGuard" } end
    if g.id == "setup" and type(g.items) == "table" then g.items[#g.items + 1] = { key = "windowScale" } end
  end
  local WORDS = {
    lagGuard = { "Lag guard", "Watches how much time ChaseScore itself takes.",
      "If it gets heavy, its background work rests for two minutes. Scores you look at still show.",
      "Background work never rests." },
    windowScale = { "Window size", "How big the ChaseScore window is, in percent.", nil, nil, "70 to 140. 100 is normal." },
  }
  local base = HPI.SettingHelp
  if type(base) == "function" then
    HPI.SettingHelp = function(id)
      local w = WORDS[id]
      if not w then return base(id) end
      local out = base(id)
      out = type(out) == "table" and out or { kind = (HPI.SETTING_SPEC and HPI.SETTING_SPEC[id] or {}).kind }
      out.label, out.what, out.on, out.off, out.more = w[1], w[2], w[3], w[4], w[5]
      return out
    end
  end
end



PO.HEAVY = { ["Core:seed"] = true, ["Core:rebuild"] = true, ["OxLight:intern"] = true }
local G = { restUntil = nil, strikes = 0, last = nil, lastAt = nil, told = false, rests = 0 }
PO.guard = G
function HPI.GuardResting()
  if not G.restUntil then return false end
  if wall() >= G.restUntil then G.restUntil = nil; return false end
  return true
end
local ticker = HPI.PerfTicker
if type(ticker) == "function" then
  HPI.PerfTicker = function(module, sec, fn, n)
    if n == nil and PO.HEAVY[module] and type(fn) == "function" then
      local i, inner = 0, fn
      fn = function(...)
        if HPI.GuardResting() then
          i = i + 1
          if i % PO.EVERY ~= 0 then return end
        end
        return inner(...)
      end
    end
    return ticker(module, sec, fn, n)
  end
end
local city = HPI.CityPaused
HPI.CityPaused = function(...)
  if HPI.GuardResting() then return true end
  return type(city) == "function" and city(...) or false
end
local function total()
  local t = 0
  for m, r in pairs(type(HPI.PERF) == "table" and type(HPI.PERF.rows) == "table" and HPI.PERF.rows or {}) do
    if type(m) == "string" and m:sub(1, 4) ~= "sub:" then t = t + (tonumber(r.ms) or 0) end
  end
  return t
end

function HPI.GuardLook()
  local s, now, t = settings(), wall(), total()
  local was, at = G.last, G.lastAt
  G.last, G.lastAt = t, now
  if not s or s.lagGuard == false or HPI.OFF then G.strikes = 0; return nil end
  if not was or not at or now <= at or t < was then return nil end
  local rate = (t - was) / (now - at)
  if HPI.Safe(InCombatLockdown) ~= false then G.strikes = 0; return rate end
  if rate < PO.LIMIT then G.strikes = 0; return rate end
  if HPI.GuardResting() then return rate end
  G.strikes = G.strikes + 1
  if G.strikes >= PO.STRIKES then
    G.strikes, G.restUntil, G.rests = 0, now + PO.REST, G.rests + 1
    if not G.told then
      G.told = true
      say("Lag guard: ChaseScore was working hard, so its background work is resting for 2 minutes. Scores you look at still show.")
    end
  end
  return rate
end


function HPI.PowerSet(on)
  local s = settings()
  if not s then return nil end
  if on then s.off = nil; HPI.OFF = nil else s.off = true; HPI.OFF = true end
  if HPI.MinimapPower then pcall(HPI.MinimapPower) end
  say(on and "ON. A /reload brings back anything that was half-way."
    or "OFF, and it stays off after a /reload. Middle-click the minimap button or type /cs on to bring it back.")
  return on and true or false
end
if HPI.SlashAdd then
  HPI.SlashAdd("off", function() HPI.PowerSet(false) end, "/cs off - stop everything ChaseScore runs, at once")
  HPI.SlashAdd("on", function() HPI.PowerSet(true) end, "/cs on - run again after /cs off")
end


local W = { n = 0, at = nil, gen = nil }
function HPI.ScoresWaiting()
  if not HPI.db or type(HPI.db.players) ~= "table" or not HPI.ScoreWaits then return 0 end
  local now = wall()
  if W.at and W.db == HPI.db and now - W.at < 15 and now >= W.at then return W.n end
  local n = 0
  for _, p in pairs(HPI.db.players) do if HPI.ScoreWaits(p) then n = n + 1 end end
  W.n, W.at, W.db = n, now, HPI.db
  return n
end
function HPI.ScoresWaitingText()
  local n = HPI.ScoresWaiting()
  if n < 1 then return nil end
  return n .. (n == 1 and " player gets" or " players get") .. " a new score when you look at them"
end
local empty = HPI.BoardEmptyText
if type(empty) == "function" then
  HPI.BoardEmptyText = function(tab, meta)
    if tab ~= "recent" and tab ~= "week" and tab ~= "alltime" and not (type(meta) == "table" and (tonumber(meta.total) or 0) > 0) then
      local t = HPI.ScoresWaitingText()
      if t then return "The scoring changed in this version. " .. t .. "." end
    end
    return empty(tab, meta)
  end
end


function HPI.WindowScaleApply()
  local s, f = settings(), HPI.WindowFrame and HPI.WindowFrame()
  if not s or not f then return nil end
  local v = math.max(PO.SCALE_MIN, math.min(PO.SCALE_MAX, tonumber(s.windowScale) or 100)) / 100
  if f.chaseScale == v then return v end
  f.chaseScale = v
  pcall(f.SetScale, f, v)
  return v
end
local show, set = HPI.WindowShow, HPI.SetSetting
if type(show) == "function" then
  HPI.WindowShow = function(...)
    if HPI.WindowEnsure and HPI.WindowEnsure() then HPI.WindowScaleApply() end
    if HPI.OFF then say("ChaseScore is off, so nothing here updates. Type /cs on to bring it back.") end
    return show(...)
  end
end
if type(set) == "function" then
  HPI.SetSetting = function(key, ...)
    local a, b, c = set(key, ...)
    if key == "windowScale" then HPI.WindowScaleApply() end
    return a, b, c
  end
end
function HPI.WindowReset()
  local s = settings()
  if not s then return false end
  if type(HPI.db.board) == "table" then local b = HPI.db.board; b.point, b.rel, b.x, b.y = nil, nil, nil, nil end
  if type(HPI.db.minimap) == "table" then HPI.db.minimap.minimapPos = nil end
  s.windowScale = 100
  HPI.WindowScaleApply()
  if HPI.WindowHide then HPI.WindowHide() end
  if HPI.WindowShow then HPI.WindowShow() end
  say("The window is back in the middle at its normal size.")
  return true
end
if HPI.SlashAdd then HPI.SlashAdd("reset", function() HPI.WindowReset() end, "/cs reset - the window back in the middle, normal size") end


function HPI.VersionText()
  local date = type(HPI.BiS) == "table" and type(HPI.BiS.fetched) == "string" and HPI.BiS.fetched or nil
  local v = (HPI.NewsVersion and HPI.NewsVersion()) or HPI.VERSION or "?"
  return "Version " .. tostring(v) .. (date and (". Best in slot gear as of " .. date) or "") .. "."
end
PO.HELP = {
  "/cs - open or close the window, with your target's card",
  "/cs <name> - find a player",
  "/cs me - your own card",
  "/cs lfm - looking for group",
  "/cs setup - the setup guide again",
  "/cs news - what changed in this version",
  "/cs bug - report a problem",
  "/cs off, /cs on - stop or start everything",
  "/cs reset - bring a lost window back",
}
function HPI.HelpShort()
  say((HPI.BRAND or "ChaseScore") .. ". " .. HPI.VersionText())
  for _, l in ipairs(PO.HELP) do
    local word = l:match("^/cs (%l+) %-")
    if not (word and (word == "lfm" or word == "news" or word == "bug" or word == "setup")) or not HPI.SlashAdded or HPI.SlashAdded(word) then say(l) end
  end
  say("/cs help all - every command. Keys: Game Menu, Options, Keybindings, ChaseScore.")
end
if HPI.SlashAdd then HPI.SlashAdd("version", function() say(HPI.VersionText()) end, "/cs version - the version and how new its gear data is") end

function HPI.MinimapPower(b)
  b = b or (HPI.MINIMAP and HPI.MINIMAP.button)
  if not b or not b.icon then return end
  pcall(b.icon.SetDesaturated, b.icon, HPI.OFF == true)
  pcall(b.icon.SetAlpha, b.icon, HPI.OFF and 0.6 or 1)
end
local make, click, tip = HPI.MinimapButtonMake, HPI.MinimapClick, HPI.MinimapTooltip
if type(make) == "function" then
  HPI.MinimapButtonMake = function(parent, name, preview)
    local b = make(parent, name, preview)
    if b and not preview then
      pcall(b.RegisterForClicks, b, "LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
      HPI.MinimapPower(b)
    end
    return b
  end
end
if type(click) == "function" then
  HPI.MinimapClick = function(button)
    if button == "MiddleButton" then HPI.PowerSet(HPI.OFF == true); return "power" end
    return click(button)
  end
end
if type(tip) == "function" then
  HPI.MinimapTooltip = function(tt)
    local ok = tip(tt)
    if not ok then return ok end
    pcall(tt.AddLine, tt, "Middle-click: turn ChaseScore off or on.", 1, 1, 1, true)
    if HPI.OFF then pcall(tt.AddLine, tt, "ChaseScore is OFF.", 1, 0.3, 0.3, true); return ok end
    local got, card = pcall(HPI.OwnCard or function() end)
    if got and type(card) == "table" and not card.partial and type(card.points) == "number" then
      pcall(tt.AddLine, tt, "Your ChaseScore: " .. (HPI.Thousands and HPI.Thousands(card.points) or card.points) ..
        (type(card.spec) == "string" and (" as " .. card.spec) or ""), 1, 0.82, 0, true)
    end
    pcall(tt.AddLine, tt, HPI.VersionText(), 0.6, 0.6, 0.6, true)
    return ok
  end
end


BINDING_HEADER_CHASESCORE = "ChaseScore"
BINDING_NAME_CHASESCORE_WINDOW = "Open or close ChaseScore"
BINDING_NAME_CHASESCORE_TARGET = "Your target's card"
BINDING_NAME_CHASESCORE_LFM = "Looking for group"
BINDING_NAME_CHASESCORE_POWER = "Turn ChaseScore off or on"
function ChaseScoreKey(what)
  if not HPI.db then return nil end
  if what == "window" then if HPI.BoardToggle then HPI.BoardToggle() end
  elseif what == "target" then if HPI.Slash then HPI.Slash("") end
  elseif what == "lfm" then if HPI.SlashAdded and HPI.SlashAdded("lfm") then HPI.Slash("lfm") end
  elseif what == "power" then HPI.PowerSet(HPI.OFF == true)
  else return nil end
  return what
end


if type(CreateFrame) == "function" and C_Timer and C_Timer.After then
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "PLAYER_LOGIN")
  f:SetScript("OnEvent", function()
    C_Timer.After(6, function()
      if HPI.MinimapPower then pcall(HPI.MinimapPower) end
      if HPI.OFF then say("ChaseScore is OFF. Middle-click its minimap button or type /cs on to bring it back.") end
    end)
    if C_Timer.NewTicker then C_Timer.NewTicker(PO.WINDOW, function() pcall(HPI.GuardLook) end) end
  end)
end
