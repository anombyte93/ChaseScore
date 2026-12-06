













local ADDON, HPI = ...

HPI.cdTimers = {}
HPI.cdUnknown = {}
HPI.cdUnmatched = {}
HPI.cdSrc = { cast = { plain = 0, secret = 0 }, loc = { plain = 0, secret = 0 } }

if not HPI.IsForever() then return end

local SECRET_LIMIT = 5
local TICK = 0.2
local PLATE_MAX, TARGET_MAX = 4, 6
local ORDER = { cc_break = 1, interrupt = 2, stun = 3, cc = 4, defensive = 5, offensive = 6, mobility = 7, reset = 8,
  utility = 9 }
local CAST_EVENTS = { "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" }
local LOSS_EVENTS = { "LOSS_OF_CONTROL_ADDED", "LOSS_OF_CONTROL_UPDATE" }
local PROBE = { cast = "cdCastSpellId", loc = "cdLossSpellId" }
local UNKNOWN_ICON = 134400
local TEST_IDS = { 438273, 408, 853 }

local function clock() return HPI.Clock() end
local function settings() return HPI.db and HPI.db.settings or HPI.DEFAULTS.settings end
local function plateSize() return tonumber(settings().cdSize) or 16 end
local function targetSize() return math.floor(plateSize() * 1.5 + 0.5) end



local function who(unit)
  if type(unit) ~= "string" or HPI.IsSecret(unit) then return nil end
  if HPI.Safe(UnitIsPlayer, unit) ~= true then return nil end
  local guid = HPI.Plain(HPI.Safe(UnitGUID, unit), "string")
  if not guid or guid == HPI.PlayerGUID() then return nil end
  local enemy = HPI.Safe(UnitCanAttack, "player", unit)
  if enemy == nil then
    local friend = HPI.Safe(UnitIsFriend, "player", unit)
    if type(friend) == "boolean" then enemy = not friend end
  end
  enemy = enemy == true
  local _, class = HPI.Safe(UnitClass, unit)
  return guid, enemy, HPI.Plain(class, "string")
end


function HPI.CdStart(guid, id, start)
  local e = type(id) == "number" and HPI.CD_DATA[id]
  if not e or type(guid) ~= "string" then return false end
  local t = HPI.cdTimers[guid]
  if not t then t = {}; HPI.cdTimers[guid] = t end
  if e.cat == "reset" then for g in pairs(t) do t[g] = nil end end
  t[e.g] = { id = id, start = start or clock(), dur = e.cd, cat = e.cat }
  if HPI.CdWake then HPI.CdWake() end
  return true
end

local function byOrder(a, b)
  local oa, ob = ORDER[a.cat] or 99, ORDER[b.cat] or 99
  if oa ~= ob then return oa < ob end
  if a.left ~= b.left then return a.left < b.left end
  return a.g < b.g
end


function HPI.CdList(guid, now)
  now = now or clock()
  local out = {}
  local t = guid and HPI.cdTimers[guid]
  if not t then return out end
  for g, e in pairs(t) do
    local left = e.start + e.dur - now
    if left > 0 then
      out[#out + 1] = { id = e.id, g = g, start = e.start, dur = e.dur, left = left, cat = e.cat }
    else
      t[g] = nil
    end
  end
  if next(t) == nil then HPI.cdTimers[guid] = nil end
  table.sort(out, byOrder)
  return out
end


local function targetList(guid, class, now)
  local out = HPI.CdList(guid, now)
  local have = {}
  for _, e in ipairs(out) do have[e.g] = true end
  for g, e in pairs(HPI.cdUnknown) do
    local left = e.start + e.dur - now
    if left <= 0 then
      HPI.cdUnknown[g] = nil
    elseif not have[g] and (e.c == nil or e.c == class) then
      out[#out + 1] = { id = e.id, g = g, start = e.start, dur = e.dur, left = left, cat = e.cat, unknown = true }
    end
  end
  table.sort(out, byOrder)
  return out
end


local function iconFor(id)
  local tex = C_Spell and HPI.Safe(C_Spell.GetSpellTexture, id)
  if tex == nil then tex = HPI.Safe(GetSpellTexture, id) end
  return tex or UNKNOWN_ICON
end

local function countdown(left)
  if left >= 60 then return string.format("%dm", math.ceil(left / 60)) end
  return string.format("%d", math.ceil(left))
end

local function newRow(parent, max)
  local row = { icons = {}, n = 0, max = max }
  row.frame = CreateFrame("Frame", nil, parent)
  row.frame:SetSize(1, 1)
  row.frame:Hide()
  for i = 1, max do
    local f = CreateFrame("Frame", nil, row.frame)
    local tex = f:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(f)
    pcall(tex.SetTexCoord, tex, 0.07, 0.93, 0.07, 0.93)
    local cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    cd:SetAllPoints(f)
    pcall(cd.SetHideCountdownNumbers, cd, true)
    pcall(cd.SetDrawEdge, cd, false)
    local top = CreateFrame("Frame", nil, f)
    top:SetAllPoints(f)
    pcall(function() top:SetFrameLevel((cd:GetFrameLevel() or 1) + 2) end)
    local txt = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    txt:SetPoint("CENTER", f, "CENTER", 0, 0)
    local q = top:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    q:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 2)
    q:SetText("?")
    q:Hide()
    f:Hide()
    row.icons[i] = { f = f, tex = tex, cd = cd, txt = txt, q = q }
  end
  return row
end

local function fill(row, list, size)
  local n = math.min(#list, row.max)
  for i = 1, row.max do
    local ic, e = row.icons[i], list[i]
    if i <= n then
      if ic.size ~= size then ic.f:SetSize(size, size); ic.size = size end
      ic.f:ClearAllPoints()
      ic.f:SetPoint("LEFT", row.frame, "LEFT", (i - 1) * (size + 2), 0)
      if ic.id ~= e.id or ic.start ~= e.start then
        ic.tex:SetTexture(iconFor(e.id))
        pcall(ic.cd.SetCooldown, ic.cd, e.start, e.dur)
        ic.id, ic.start = e.id, e.start
      end
      ic.txt:SetText(countdown(e.left))
      ic.q:SetShown(e.unknown == true)
      ic.f:Show()
    else
      ic.f:Hide()
      ic.id, ic.start = nil, nil
    end
  end
  row.n = n
  row.frame:SetSize(math.max(1, n * (size + 2)), size)
  row.frame:SetShown(n > 0)
end

local function hideRow(row)
  if not row then return end
  row.n = 0
  row.frame:Hide()
end

local targetRow
local plateRows = {}

local function anchorTargetRow()
  if not targetRow then return end
  local st = settings()
  targetRow.frame:ClearAllPoints()

  local b = HPI.BadgeFrame and HPI.BadgeFrame()
  if b and st.badge ~= false then
    targetRow.frame:SetPoint("LEFT", b, "RIGHT", 6, 0)
  elseif TargetFrame then
    targetRow.frame:SetPoint("LEFT", TargetFrame, "TOPRIGHT", (st.badgeX or 0) + 26, (st.badgeY or 0) - 10)
  else
    targetRow.frame:SetPoint("TOP", UIParent, "TOP", (st.badgeX or 0) + 26, -120 + (st.badgeY or 0))
  end
end

local function shown(f)
  if type(f) ~= "table" or HPI.IsSecret(f) then return false end
  local ok, v = pcall(f.IsShown, f)
  return ok and v == true
end



local function plateAnchor(plate)
  local tp = HPI.Field(plate, "TPFrame")
  if shown(tp) then return tp end
  local uf = HPI.Field(plate, "UnitFrame")
  if shown(uf) then
    local ok, parent = pcall(uf.GetParent, uf)
    if ok and rawequal(parent, plate) then return uf end
  end
  return plate
end

local function plateFor(unit)
  local plate = C_NamePlate and HPI.Safe(C_NamePlate.GetNamePlateForUnit, unit)
  if type(plate) ~= "table" then return nil end
  local ok, forbidden = pcall(plate.IsForbidden, plate)
  if ok and forbidden == true then return nil end
  return plate
end

local function renderPlates(now)
  local used = {}
  if next(HPI.cdTimers) ~= nil then
    local size = plateSize()
    for i = 1, 40 do
      local unit = "nameplate" .. i
      if HPI.Safe(UnitExists, unit) == true then
        local guid = who(unit)
        local list = guid and HPI.cdTimers[guid] and HPI.CdList(guid, now)
        if list and #list > 0 then
          local plate = plateFor(unit)
          if plate and not used[plate] then
            local row = plateRows[plate]
            if not row then row = newRow(plate, PLATE_MAX); plateRows[plate] = row end
            local anchor = plateAnchor(plate)
            if row.anchor ~= anchor then
              row.frame:SetParent(plate)
              row.frame:ClearAllPoints()
              row.frame:SetPoint("TOP", anchor, "BOTTOM", 0, -2)
              pcall(function() row.frame:SetFrameLevel((anchor:GetFrameLevel() or 1) + 10) end)
              row.anchor = anchor
            end
            fill(row, list, size)
            used[plate] = true
          end
        end
      end
    end
  end
  for plate, row in pairs(plateRows) do if not used[plate] then hideRow(row) end end
end

local function renderTarget(now)
  if not targetRow then return end
  local guid, _, class = who("target")
  if not guid then hideRow(targetRow); return end
  fill(targetRow, targetList(guid, class, now), targetSize())
end

function HPI.CdRender()
  if not HPI.db then return end
  if not settings().cdOn then
    hideRow(targetRow)
    for _, row in pairs(plateRows) do hideRow(row) end
    return
  end
  local now = clock()
  renderTarget(now)
  renderPlates(now)
end

function HPI.CdTargetRow() return targetRow end
HPI.CdAnchorTarget = anchorTargetRow
function HPI.CdPlateRow(plate) return plateRows[plate] end


local castFrames = {}
local lossFrame

local function unregisterCasts()
  for _, f in ipairs(castFrames) do f:UnregisterAllEvents() end
end

local function registerCasts()
  local units = { "target", "focus" }
  for i = 1, 40 do units[#units + 1] = "nameplate" .. i end
  for i = 1, #units, 2 do
    local k = (i + 1) / 2
    local f = castFrames[k]
    if not f then
      f = CreateFrame("Frame")
      if type(f.RegisterUnitEvent) ~= "function" then
        HPI.cdSrc.cast.off = "API missing: RegisterUnitEvent"
        return
      end
      HPI.PerfFrame(f, "Cooldowns")
      f:SetScript("OnEvent", function(_, event, ...)
        local ok, err = pcall(HPI.CdOnCast, event, ...)
        if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "cooldown cast", err) end
        if not ok and not HPI.cdErrorShown then
          HPI.cdErrorShown = true
          HPI.Print("cooldown cast error (shown once): " .. tostring(err))
        end
      end)
      castFrames[k] = f
    end
    for _, ev in ipairs(CAST_EVENTS) do pcall(f.RegisterUnitEvent, f, ev, units[i], units[i + 1]) end
  end
end

local function setLossEvents(on)
  if not lossFrame then return end
  for _, ev in ipairs(LOSS_EVENTS) do
    if on then pcall(lossFrame.RegisterEvent, lossFrame, ev) else pcall(lossFrame.UnregisterEvent, lossFrame, ev) end
  end
end

local function plainRead(src)
  local s = HPI.cdSrc[src]
  s.plain = s.plain + 1
  HPI.Probe(PROBE[src], "plain", true)
end

local function secretRead(src)
  local s = HPI.cdSrc[src]
  if s.off then return end
  s.secret = s.secret + 1
  HPI.Probe(PROBE[src], "secret")
  if s.plain > 0 or s.secret < SECRET_LIMIT then return end
  s.off = string.format("the game hides the spell id (%d hidden, 0 readable this session)", s.secret)
  local other = src == "cast" and "loc" or "cast"
  local what = src == "cast" and "the spell id in enemy cast events" or "the spell id of crowd control on you"
  local tail
  if HPI.cdSrc[other].off then
    tail = "nothing is left that can time enemy cooldowns by itself, so the rows stay empty (/pi cd test shows the layout)."
  else
    tail = (other == "cast" and "cast tracking" or "loss-of-control tracking") .. " still runs."
  end
  if src == "cast" then unregisterCasts() else setLossEvents(false) end
  HPI.Print(string.format("cooldowns: the game hides %s (%d hidden, none readable), so that source is off until next "
    .. "login; %s", what, s.secret, tail))
end


function HPI.CdOnCast(event, unit, castGUID, spellID)
  if not HPI.db or not settings().cdOn or HPI.cdSrc.cast.off then return end

  if not settings().cdFriendly and type(unit) == "string" and not HPI.IsSecret(unit) and
    HPI.Safe(UnitCanAttack, "player", unit) == false then return end
  local guid, enemy = who(unit)
  if not guid then return end
  if not enemy and not settings().cdFriendly then return end
  if HPI.IsSecret(spellID) then secretRead("cast"); return end
  if type(spellID) ~= "number" then return end
  plainRead("cast")
  if event == "UNIT_SPELLCAST_START" then return end
  if HPI.CdStart(guid, spellID, clock()) then HPI.CdRender() end
end


local nameIndex
local function byName(name)
  if not nameIndex then
    nameIndex = {}
    for id, e in pairs(HPI.CD_DATA) do
      if e.loc and (nameIndex[e.n] == nil or id == e.g) then nameIndex[e.n] = e.g end
    end
  end
  return nameIndex[name]
end


local function candidates(class)
  local list, seen = {}, {}
  local targetGUID
  local function add(unit)
    local guid, enemy, cls = who(unit)
    if not guid or not enemy then return end
    if unit == "target" then targetGUID = guid end
    if seen[guid] or (class ~= nil and cls ~= class) then return end
    seen[guid] = true
    list[#list + 1] = guid
  end
  add("target")
  for i = 1, 40 do
    local u = "nameplate" .. i
    if HPI.Safe(UnitExists, u) == true then add(u) end
  end
  return list, targetGUID, seen
end

local function attribute(id, start)
  local e = HPI.CD_DATA[id]
  local class = (e.c ~= "RACIAL" and e.c ~= "ITEM") and e.c or nil
  local list, targetGUID, seen = candidates(class)
  if #list == 1 then return HPI.CdStart(list[1], id, start) end
  if targetGUID and seen[targetGUID] then return HPI.CdStart(targetGUID, id, start) end
  HPI.cdUnknown[e.g] = { id = id, start = start, dur = e.cd, cat = e.cat, c = class }
  if HPI.CdWake then HPI.CdWake() end
  return true
end

local activeLoss = {}
local function field(d, k)
  local ok, v = pcall(function() return d[k] end)
  if not ok then return nil, true end
  return v, HPI.IsSecret(v)
end

function HPI.CdOnLoss(added)
  if not HPI.db or not settings().cdOn or HPI.cdSrc.loc.off then return end
  local L = C_LossOfControl
  if type(L) ~= "table" then return end
  local okC, count = pcall(L.GetActiveLossOfControlDataCount)
  if not okC then return end
  if HPI.IsSecret(count) then
    if added then secretRead("loc") end
    return
  end
  if type(count) ~= "number" then return end
  local seenKeys, hidden = {}, false
  for i = 1, math.min(count, 20) do
    local ok, d = pcall(L.GetActiveLossOfControlData, i)
    if ok and HPI.IsSecret(d) then
      hidden = true
    elseif ok and type(d) == "table" then
      local id, idSecret = field(d, "spellID")
      if idSecret then
        hidden = true
      elseif type(id) == "number" then
        local st, stSecret = field(d, "startTime")
        local start = (not stSecret and type(st) == "number" and math.abs(st - clock()) < 30) and st or nil
        local key = id .. ":" .. (start and string.format("%.2f", start) or "?")
        seenKeys[key] = true
        if not activeLoss[key] then
          activeLoss[key] = true
          plainRead("loc")
          local use = HPI.CD_DATA[id] and id
          if not use then
            local name = C_Spell and HPI.Plain(HPI.Safe(C_Spell.GetSpellName, id), "string")
            use = name and byName(name)
          end
          if use then
            attribute(use, start or clock())
          else
            HPI.cdUnmatched[id] = (HPI.cdUnmatched[id] or 0) + 1
          end
        end
      end
    end
  end

  if hidden and added then secretRead("loc") end
  if not hidden then
    for key in pairs(activeLoss) do if not seenKeys[key] then activeLoss[key] = nil end end
  end
  HPI.CdRender()
end


function HPI.CdApply()
  if not HPI.db then return end
  local on = settings().cdOn == true
  if on and not HPI.cdSrc.cast.off then registerCasts() else unregisterCasts() end
  setLossEvents(on and not HPI.cdSrc.loc.off)
  if not targetRow then targetRow = newRow(UIParent, TARGET_MAX) end
  anchorTargetRow()
  HPI.CdRender()

  if HPI.PortraitFollowAlpha then pcall(HPI.PortraitFollowAlpha, "target") end
end

local function say(msg) HPI.Print(msg) end

local function status()
  local st = settings()
  local players = 0
  for _ in pairs(HPI.cdTimers) do players = players + 1 end
  say(string.format("cooldowns: %s, friendly %s, icons %d px on plates and %d px by the target; timing %d player(s)",
    st.cdOn and "on" or "off", st.cdFriendly and "on" or "off", plateSize(), targetSize(), players))
  for _, src in ipairs({ "cast", "loc" }) do
    local s = HPI.cdSrc[src]
    say(string.format("  %s: %s; readable %d, hidden %d", src == "cast" and "cast events" or "loss of control on you",
      s.off and ("off (" .. s.off .. ")") or (st.cdOn and "live" or "off"), s.plain, s.secret))
  end
  local ids = {}
  for id, n in pairs(HPI.cdUnmatched) do ids[#ids + 1] = id .. " x" .. n end
  if #ids > 0 then
    table.sort(ids)
    say("  loss-of-control ids not in the table: " .. table.concat(ids, ", "))
  end
end

function HPI.CdSlash(rest)
  rest = type(rest) == "string" and rest:lower() or ""
  local a, b = rest:match("^%s*(%S*)%s*(.-)%s*$")
  a, b = a or "", b or ""
  if a == "" or a == "status" then
    status()
  elseif a == "on" or a == "off" then
    HPI.SetSetting("cdOn", a)
    say("cooldowns " .. a)
  elseif a == "friendly" then
    local ok, why = HPI.SetSetting("cdFriendly", b)
    say(ok and ("cooldowns for friendly players " .. (settings().cdFriendly and "on" or "off")) or ("refused: " .. why))
  elseif a == "size" then
    local ok, why = HPI.SetSetting("cdSize", b)
    say(ok and string.format("cooldown icons %d px on plates, %d px by the target", plateSize(), targetSize())
      or ("refused: " .. why))
  elseif a == "test" then
    local guid = who("target")
    if not guid then say("cooldowns test: target a player first"); return end
    local now = clock()
    for _, id in ipairs(TEST_IDS) do HPI.CdStart(guid, id, now) end
    HPI.CdRender()
    say("cooldowns test: made-up trinket, Kidney Shot and Hammer of Justice timers on your target (not real casts); "
      .. "/pi cd clear removes them")
  elseif a == "clear" then
    HPI.cdTimers, HPI.cdUnknown = {}, {}
    HPI.CdRender()
    say("cooldowns cleared")
  else
    say("use /pi cd [status] | on | off | friendly on|off | size N | test | clear")
  end
end


local plateRenderQueue



local function requestPlateRender()
  if plateRenderQueue then plateRenderQueue.dirty = true return end
  if not (C_Timer and C_Timer.After) then HPI.CdRender() return end
  local q = { dirty = false }
  plateRenderQueue = q
  HPI.CdRender()
  local function flush()
    if plateRenderQueue ~= q then return end
    if not q.dirty then plateRenderQueue = nil return end
    q.dirty = false
    HPI.CdRender()
    if not pcall(HPI.PerfAfter, "Cooldowns", 0.1, flush) then plateRenderQueue = nil end
  end
  if not pcall(HPI.PerfAfter, "Cooldowns", 0.1, flush) then plateRenderQueue = nil end
end

local handlers = {}
function handlers.PLAYER_LOGIN()
  if not HPI.db and HPI.InitDB then HPI.InitDB(); HPI.sessionStart = HPI.Now() end
  local L = C_LossOfControl
  if type(L) ~= "table" or type(L.GetActiveLossOfControlDataCount) ~= "function"
    or type(L.GetActiveLossOfControlData) ~= "function" then
    HPI.cdSrc.loc.off = "API missing: C_LossOfControl"
  end
  for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
    pcall(lossFrame.RegisterEvent, lossFrame, e)
  end
  HPI.CdApply()
  HPI.CdWake()
end


function HPI.CdPrune(now)
  now = now or clock()
  for guid, t in pairs(HPI.cdTimers) do
    for g, e in pairs(t) do if e.start + e.dur <= now then t[g] = nil end end
    if next(t) == nil then HPI.cdTimers[guid] = nil end
  end
  for g, e in pairs(HPI.cdUnknown) do if e.start + e.dur <= now then HPI.cdUnknown[g] = nil end end
  return next(HPI.cdTimers) == nil and next(HPI.cdUnknown) == nil
end



function HPI.CdWake()
  if HPI.cdTicker or not (C_Timer and C_Timer.NewTicker) then return end
  HPI.cdTicker = HPI.PerfTicker("Cooldowns", TICK, function()
    local ok, err = pcall(HPI.CdRender)
    if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "cooldown", err) end
    if not ok and not HPI.cdErrorShown then
      HPI.cdErrorShown = true
      HPI.Print("cooldown display error (shown once): " .. tostring(err))
    end
    local pok, empty = pcall(HPI.CdPrune)
    if not pok and HPI.CaptureError then pcall(HPI.CaptureError, "cooldown prune", empty) end
    if pok and empty and HPI.cdTicker then
      local rok, rerr = pcall(HPI.CdRender)
      if not rok and HPI.CaptureError then pcall(HPI.CaptureError, "cooldown display", rerr) end
      pcall(HPI.cdTicker.Cancel, HPI.cdTicker)
      HPI.cdTicker = nil
    end
  end)
end
function handlers.LOSS_OF_CONTROL_ADDED() HPI.CdOnLoss(true) end
function handlers.LOSS_OF_CONTROL_UPDATE() HPI.CdOnLoss(false) end
function handlers.PLAYER_TARGET_CHANGED() HPI.CdRender() end
function handlers.NAME_PLATE_UNIT_ADDED()
  if next(HPI.cdTimers) == nil and next(HPI.cdUnknown) == nil then return end
  requestPlateRender()
end
function handlers.NAME_PLATE_UNIT_REMOVED(unit)
  if type(unit) ~= "string" or HPI.IsSecret(unit) then return end
  local plate = plateFor(unit)
  if plate then hideRow(plateRows[plate]) end
end

lossFrame = CreateFrame("Frame")
HPI.PerfFrame(lossFrame, "Cooldowns")
lossFrame:SetScript("OnEvent", function(_, event, ...)
  local h = handlers[event]
  if not h then return end
  local ok, err = pcall(h, ...)
  if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "cooldown " .. event, err) end
  if not ok and not HPI.cdErrorShown then
    HPI.cdErrorShown = true
    HPI.Print("cooldown " .. event .. " error (shown once): " .. tostring(err))
  end
end)
lossFrame:RegisterEvent("PLAYER_LOGIN")
