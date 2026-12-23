






















local ADDON, HPI = ...

if not HPI.IsForever() then return end

local tags = {}
local scoreRequests = {}

local function settings() return HPI.db and HPI.db.settings or HPI.DEFAULTS.settings end

local function shown(f)
  if type(f) ~= "table" or HPI.IsSecret(f) then return false end
  local ok, v = pcall(f.IsShown, f)
  return ok and v == true
end



local function ownShown(f)
  if type(f) ~= "table" then return false end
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

local function hide(t)
  if not t then return end
  t.n, t.label = nil, nil
  t.frame:Hide()

  if t.lineFrame then t.lineFrame:Hide(); t.lineText, t.lineAt = nil, nil end
  if t.rankFrame then t.rankFrame:Hide(); t.rankN, t.rankAt = nil, nil end
end

local function outline(fs, size)
  pcall(function()
    local font, sz = fs:GetFont()
    if font then fs:SetFont(font, size or sz or 12, "OUTLINE") end
  end)
end

local function tagFor(plate)
  local t = tags[plate]
  if t then return t end
  local f = CreateFrame("Frame", nil, plate)
  f:SetSize(1, 1)
  local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  fs:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
  outline(fs, 13)
  f:Hide()
  t = { frame = f, fs = fs }


  local lf = CreateFrame("Frame", nil, plate)
  lf:SetSize(1, 1)
  local lfs = lf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lfs:SetPoint("BOTTOM", lf, "BOTTOM", 0, 0)
  outline(lfs)
  lfs:SetTextColor(1, 1, 1)
  local crown = lf:CreateTexture(nil, "OVERLAY")
  crown:SetSize(14, 14)
  crown:SetTexture(HPI.PLATE_CROWN or "Interface\\GroupFrame\\UI-Group-LeaderIcon")
  crown:SetPoint("RIGHT", lfs, "LEFT", -2, 0)
  crown:Hide()
  lf:Hide()
  local rf = CreateFrame("Frame", nil, plate)
  rf:SetSize(1, 1)
  local rt = rf:CreateTexture(nil, "OVERLAY")
  rt:SetSize(14, 14)

  local glow = rf:CreateTexture(nil, "ARTWORK")
  glow:SetSize(26, 26)
  glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  pcall(glow.SetBlendMode, glow, "ADD")
  pcall(glow.SetVertexColor, glow, 1, 0.82, 0.2, 0.9)
  glow:SetPoint("CENTER", rt, "CENTER", 0, 0)
  glow:Hide()
  rf:Hide()
  t.lineFrame, t.lineFs, t.crown, t.rankFrame, t.rankTex, t.rankGlow = lf, lfs, crown, rf, rt, glow
  tags[plate] = t
  return t
end

local function place(t, plate)
  local anchor = plateAnchor(plate)
  local y = tonumber(settings().platesY) or 8
  if t.anchor == anchor and t.y == y then return anchor, y end
  for _, fr in ipairs({ t.frame, t.lineFrame, t.rankFrame }) do
    fr:SetParent(plate)
    pcall(function() fr:SetFrameLevel((anchor:GetFrameLevel() or 1) + 10) end)
  end
  t.anchor, t.y = anchor, y
  t.lineAt, t.rankAt, t.scoreAt = nil, nil, nil
  return anchor, y
end



local function rowFor(unit)
  local id = HPI.Identity(unit)
  if not id or not HPI.db then return nil end
  local key = id.key
  local p = HPI.db.players[key]
  if not p then
    key = HPI.KeyForGUID(id.guid)
    p = key and HPI.db.players[key]
  end
  return p, id, key
end




local live = { tries = 0, answers = 0, ranked = 0, otherTries = 0, otherAnswers = 0 }
HPI.liveRankByGuid = HPI.liveRankByGuid or {}
local function probeWords()
  return string.format("answered %d of %d, ranked %d; other faction %d of %d", live.answers, live.tries, live.ranked,
    live.otherAnswers, live.otherTries)
end
local function liveRank(unit, id)
  local fn = UnitPVPRank
  if type(fn) ~= "function" then
    if HPI.Probe then HPI.Probe("plateRankLive", "no UnitPVPRank") end
    return nil
  end
  local mine = HPI.Plain(HPI.Safe(UnitFactionGroup, "player"), "string")
  local other = mine and id.faction and id.faction ~= mine
  live.tries = live.tries + 1
  if other then live.otherTries = live.otherTries + 1 end
  local v = HPI.Plain(HPI.Safe(fn, unit), "number")
  if v then
    live.answers = live.answers + 1
    if other then live.otherAnswers = live.otherAnswers + 1 end
    if v >= 5 then live.ranked = live.ranked + 1 end
  end
  if HPI.Probe and (live.tries <= 50 or live.tries % 25 == 0) then HPI.Probe("plateRankLive", probeWords(), true) end
  return v
end
function HPI.PlateRankUnit(unit, id, p)
  local raw = liveRank(unit, id)
  local rank, src = HPI.PlateRankOf(raw, p)
  if src == "live" and id.guid then HPI.liveRankByGuid[id.guid] = { rank = rank, t = HPI.Now() } end
  return rank, src
end



local function barRegion(anchor, plate)
  local bar
  if anchor == HPI.Field(plate, "TPFrame") then
    local vis = HPI.Field(anchor, "visual")
    bar = type(vis) == "table" and HPI.Field(vis, "healthbar") or nil
  elseif anchor == HPI.Field(plate, "UnitFrame") then
    bar = HPI.Field(anchor, "healthBar")
  end
  if type(bar) == "table" and shown(bar) then return bar end
  return nil
end


local function nameRegion(anchor, plate)
  if anchor == HPI.Field(plate, "TPFrame") then
    local vis = HPI.Field(anchor, "visual")
    local nt = type(vis) == "table" and HPI.Field(vis, "NameText")
    if type(nt) == "table" then return nt end
  elseif anchor == HPI.Field(plate, "UnitFrame") then
    local nt = HPI.Field(anchor, "name")
    if type(nt) == "table" then return nt end
  end
  return nil
end
local function width(region)
  if type(region) ~= "table" then return nil end
  local w = HPI.Plain(HPI.Safe(region.GetStringWidth, region), "number")
  if w and w > 0 then return w end
  return nil
end


local RANK_GAP, RING_REACH = 4, 6
local function placeRank(t, plate, anchor, ring)
  local nr = nameRegion(anchor, plate)
  local to, at, x
  local gap = RANK_GAP + (ring and RING_REACH or 0)
  if nr then
    local la, lx = HPI.PlateNameEdges(nr, t.rankFrame)
    if la then
      to, at, x = nr, la, lx - gap
    else
      to, at, x = nr, "LEFT", -gap
    end
  else
    to, at, x = anchor, "LEFT", -gap
  end
  x = math.floor(x * 4 + 0.5) / 4


  if t.rankAt and rawequal(t.rankTo, to) and t.rankPt == at and t.rankX == x then return end
  t.rankTex:ClearAllPoints()
  t.rankTex:SetPoint("RIGHT", to, at, x, 0)
  t.rankAt, t.rankTo, t.rankPt, t.rankX = true, to, at, x
end













local SCORE_GAP = 4
local function effScale(region)
  if type(region) ~= "table" then return nil end
  local s = HPI.Plain(HPI.Safe(region.GetEffectiveScale, region), "number")
  if s and s > 0 then return s end
  return nil
end



function HPI.PlateNameEdges(nr, ours)
  local w = width(nr)
  if not w then return nil end
  local box = HPI.Plain(HPI.Safe(nr.GetWidth, nr), "number")
  if box and box > 0 and w > box then w = box end
  local ns, os = effScale(nr), effScale(ours)
  if ns and os then w = w * ns / os end
  local j = HPI.Plain(HPI.Safe(nr.GetJustifyH, nr), "string")
  if j == "LEFT" then return "LEFT", 0, "LEFT", w end
  if j == "RIGHT" then return "RIGHT", -w, "RIGHT", 0 end
  return "CENTER", -w / 2, "CENTER", w / 2
end
local function placeScore(t, plate, anchor, y)
  local nr = nameRegion(anchor, plate)
  local to, at, x, py, pt
  local beside
  if nr then
    local _, _, endAt, ex = HPI.PlateNameEdges(nr, t.frame)
    if endAt then
      to, at, pt = nr, endAt, "LEFT"
      x = math.floor((ex + SCORE_GAP) * 4 + 0.5) / 4
      py = y - 8
      beside = true
    else
      to, at, x, pt, py = nr, "TOP", 0, "BOTTOM", (y - 8) + 1
    end
  else
    to, at, x, pt, py = anchor, "TOP", 0, "BOTTOM", y
  end
  t.scoreBeside = beside

  if t.scoreAt and rawequal(t.scoreTo, to) and t.scorePtTo == at and t.scoreX == x and t.scorePt == pt and t.scoreY == py then
    return nr
  end
  t.frame:ClearAllPoints()
  t.frame:SetPoint(pt, to, at, x, py)
  t.fs:ClearAllPoints()
  t.fs:SetPoint(pt, t.frame, pt, 0, 0)
  t.scoreAt, t.scoreTo, t.scorePtTo, t.scoreX, t.scorePt, t.scoreY = true, to, at, x, pt, py
  return nr
end






HPI.PLATE_PCT_COLORS = { { 100, "e5cc80" }, { 99, "e268a8" }, { 95, "ff8000" }, { 75, "a335ee" }, { 50, "0070ff" },
  { 25, "1eff00" }, { -math.huge, "666666" } }
local function hex6(v)
  if type(v) ~= "string" or HPI.IsSecret(v) then return nil end
  v = v:gsub("^#", ""):gsub("^|c", "")
  if #v == 8 then v = v:sub(3) end
  if #v == 6 and v:find("^%x+$") then return v:lower() end
  return nil
end
function HPI.PlatePctHex(pct)
  if type(pct) ~= "number" or pct ~= pct then return nil end
  local fn = rawget(HPI, "PercentileColor")
  if type(fn) == "function" then
    local ok, v = pcall(fn, pct)
    v = ok and hex6(v) or nil
    if v then return v end
  end
  for _, b in ipairs(HPI.PLATE_PCT_COLORS) do if pct >= b[1] then return b[2] end end
  return "666666"
end
local function scoreHex(id, bandHex, card)
  local hf = rawget(HPI, "RatScoreHexFor")
  if type(hf) == "function" and type(card) == "table" then
    local ok, v = pcall(hf, HPI.ScoreRaw(card), card.class, card.spec, HPI.RowLevel(p, card))
    v = ok and hex6(v) or nil
    if v then return v end
  end
  local fn = rawget(HPI, "SpecPercentile")
  if type(fn) ~= "function" or not (id and id.guid) then return bandHex end
  local ok, pct = pcall(fn, id.guid)
  pct = ok and HPI.Plain(pct, "number") or nil
  return pct and HPI.PlatePctHex(pct) or bandHex
end


function HPI.PlateScoreUnit(unit)
  if type(unit) ~= "string" or HPI.IsSecret(unit) then return nil end
  if HPI.Light and HPI.Light() then return nil end
  local plate = plateFor(unit)
  if not plate then return nil end
  local t = tags[plate]
  if not HPI.db then hide(t); return plate end
  local st = settings()
  local p, id, key = rowFor(unit)
  if not id then hide(t); return plate end
  local text, hex
  if p and st.plates and HPI.PlateRatScore then
    local rs = HPI.PlateRatScore(p)
    if rs then text, hex = rs.text, scoreHex(id, rs.hex, p.pts) end
  end

  local mode = st.plateStats or "records"
  local city = HPI.CityPaused and HPI.CityPaused()
  local line = p and not city and mode ~= "off" and HPI.PlateRecord and
    HPI.PlateRecord(p, key, HPI.db.players, HPI.Now(), st.platePct, HPI.CanCompute and HPI.CanCompute()) or nil
  local rank
  if not city and st.plateRank ~= false and HPI.PlateRankOf then rank = HPI.PlateRankUnit(unit, id, p) end
  if not (text or line or rank) then hide(t); return plate end
  t = tagFor(plate)
  t.unit = unit
  local anchor, y = place(t, plate)
  local nr = placeScore(t, plate, anchor, y)
  if text then
    if t.n ~= text or t.label ~= hex then
      t.fs:SetText(text)
      t.fs:SetTextColor(HPI.RGB(hex))
      t.n, t.label = text, hex
    end
    t.frame:Show()
  else
    t.n, t.label = nil, nil
    t.frame:Hide()
  end
  if line then

    local stacked = text and nr and not t.scoreBeside
    local at = stacked and "score" or (nr and "name" or (text and "score" or "plate"))
    if t.lineAt ~= at then
      t.lineFrame:ClearAllPoints()
      if nr and not stacked then t.lineFrame:SetPoint("BOTTOM", nr, "TOP", 0, 6)
      elseif text then t.lineFrame:SetPoint("BOTTOM", t.fs, "TOP", 0, 1)
      else t.lineFrame:SetPoint("BOTTOM", anchor, "TOP", 0, y) end
      t.lineAt = at
    end
    if t.lineText ~= line.text then t.lineFs:SetText(line.text); t.lineText = line.text end

    if line.crown then
      if t.crownKind ~= line.crownKind then
        local silver = line.crownKind == "silver"
        pcall(t.crown.SetDesaturated, t.crown, silver)
        if silver then pcall(t.crown.SetVertexColor, t.crown, 0.85, 0.87, 0.92) else pcall(t.crown.SetVertexColor, t.crown, 1, 1, 1) end
        t.crownKind = line.crownKind
      end
      t.crown:Show()
    else t.crown:Hide() end
    t.lineFrame:Show()
  else
    t.lineFrame:Hide()
    t.lineText, t.lineAt = nil, nil
  end
  if rank then
    placeRank(t, plate, anchor, HPI.PvpImpressive and HPI.PvpImpressive(rank))
    if t.rankN ~= rank then
      t.rankTex:SetTexture(HPI.RankBadgePath(rank)); t.rankN = rank
      if HPI.PvpImpressive and HPI.PvpImpressive(rank) then t.rankGlow:Show() else t.rankGlow:Hide() end
    end
    t.rankFrame:Show()
  else
    t.rankFrame:Hide()
    t.rankN = nil
  end
  HPI.PlateWatchStart()
  return plate
end



local function remeasurePlate(plate, t, unit)
  if not (t and t.anchor) then return end
  unit = unit or t.unit

  if plateAnchor(plate) ~= t.anchor then
    if unit and plateFor(unit) == plate then HPI.PlateScoreUnit(unit) end
    return
  end
  local beside = t.scoreBeside
  if ownShown(t.frame) then placeScore(t, plate, t.anchor, t.y) end
  if ownShown(t.rankFrame) and t.rankN then placeRank(t, plate, t.anchor, HPI.PvpImpressive and HPI.PvpImpressive(t.rankN)) end
  if t.scoreBeside ~= beside and ownShown(t.lineFrame) and unit then HPI.PlateScoreUnit(unit) end
end
local function remeasure(unit)
  local plate = plateFor(unit)
  local t = plate and tags[plate]
  if t then remeasurePlate(plate, t, unit) end
end







local WATCH_EVERY, WATCH_ROUND, WATCH_CHECK = 0.15, 4, 5
HPI.PLATE_WATCH = { every = WATCH_EVERY, round = WATCH_ROUND, check = WATCH_CHECK }
local watcher
local cursor, ticks = nil, 0
local function watchOne(plate, t)
  if not (t and t.anchor and (ownShown(t.frame) or ownShown(t.rankFrame))) then return false end
  local ok, err = pcall(remeasurePlate, plate, t)
  if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "score plates", err) end
  if not ok and not HPI.platesErrorShown then
    HPI.platesErrorShown = true
    HPI.Print("score plates watch error (shown once): " .. tostring(err))
  end
  return true
end
local function watchTick()
  ticks = ticks + 1

  local p1 = plateFor("target")
  if p1 then watchOne(p1, tags[p1]) end
  local p2 = plateFor("mouseover")
  if p2 and p2 ~= p1 then watchOne(p2, tags[p2]) end
  local n = 0
  local wrapped = false
  for _ = 1, 8 do
    if n >= WATCH_ROUND then break end
    local ok, k = pcall(next, tags, cursor)
    if not ok then k = nil end
    cursor = k
    if k == nil then
      if wrapped then break end
      wrapped = true
    elseif k ~= p1 and k ~= p2 and watchOne(k, tags[k]) then n = n + 1 end
  end
  if ticks % WATCH_CHECK == 0 then
    local any = false
    for _, t in pairs(tags) do if t.anchor and (ownShown(t.frame) or ownShown(t.rankFrame)) then any = true; break end end
    if not any and watcher then
      HPI.PlateWatchStop()
    end
  end
end
HPI.PlateWatchTick = watchTick






local watchGen = 0
local function cancelTicker(tk)
  if tk == nil then return end
  local ok, f = pcall(function() return tk.Cancel end)
  if ok and type(f) == "function" then pcall(f, tk) end
end
function HPI.PlateWatchStop()
  watchGen = watchGen + 1
  local tk = watcher
  watcher = nil
  if tk ~= true then cancelTicker(tk) end
end
function HPI.PlateWatchStart()
  if watcher or not (C_Timer and C_Timer.NewTicker) then return end
  if HPI.Light and HPI.Light() then return end
  ticks = 0
  watchGen = watchGen + 1
  local gen = watchGen
  local function tick(self)
    if gen ~= watchGen then cancelTicker(self); return end
    return watchTick()
  end
  watcher = true
  local ok, tk = pcall(HPI.PerfTicker, "ScorePlates:watch", WATCH_EVERY, tick)
  if ok and tk ~= nil then watcher = tk else watcher = nil end
end
function HPI.PlateWatching() return watcher ~= nil end





HPI.PLATE_FRAME_MAX = 4
local frameAt, frameN = nil, 0
local function frameRoom()
  local t = HPI.Safe(GetTime)
  if t ~= frameAt then frameAt, frameN = t, 0 end
  if frameN >= HPI.PLATE_FRAME_MAX then return false end
  frameN = frameN + 1
  return true
end
HPI.PlateFrameRoom = frameRoom
local function requestPlateScore(unit)
  if type(unit) ~= "string" or HPI.IsSecret(unit) then return end
  local q = scoreRequests[unit]
  if q then q.dirty = true return end
  if not (C_Timer and C_Timer.After) then HPI.PlateScoreUnit(unit) return end
  q = { dirty = false }
  scoreRequests[unit] = q
  if frameRoom() then HPI.PlateScoreUnit(unit) else q.dirty = true end
  local function flush()
    if scoreRequests[unit] ~= q then return end
    if not q.dirty then scoreRequests[unit] = nil; pcall(remeasure, unit) return end
    if not frameRoom() then
      if not pcall(HPI.PerfAfter, "ScorePlates", 0.01, flush) then scoreRequests[unit] = nil end
      return
    end
    q.dirty = false
    HPI.PlateScoreUnit(unit)
    if not pcall(HPI.PerfAfter, "ScorePlates", 0.1, flush) then scoreRequests[unit] = nil end
  end
  if not pcall(HPI.PerfAfter, "ScorePlates", 0.1, flush) then scoreRequests[unit] = nil end
end


function HPI.PlatesRefresh()
  if HPI.Light and HPI.Light() then return end
  local used = {}
  for i = 1, 40 do
    local unit = "nameplate" .. i
    if HPI.Safe(UnitExists, unit) == true then
      local plate = HPI.PlateScoreUnit(unit)
      if plate then used[plate] = true end
    end
  end
  for plate, t in pairs(tags) do if not used[plate] then hide(t) end end
end

function HPI.PlateScoreTag(plate) return tags[plate] end


function HPI.PlateUnitForGUID(guid)
  if type(guid) ~= "string" or HPI.IsSecret(guid) then return nil end
  for i = 1, 40 do
    local u = "nameplate" .. i
    local g = HPI.Safe(UnitGUID, u)
    if g == guid then return u end
  end
  return nil
end
function HPI.PlateRefreshGUID(guid)
  local u = HPI.PlateUnitForGUID(guid)
  if u then return HPI.PlateScoreUnit(u) end
  return nil
end
function HPI.PlateRefreshKey(key)
  local p = type(key) == "string" and HPI.db and HPI.db.players and HPI.db.players[key]
  local guid = type(p) == "table" and p.guid
  if type(guid) == "string" then return HPI.PlateRefreshGUID(guid) end
  return nil
end

HPI.PLATE_BATCH = 8
local soon = { pending = false }
local function batch(i, used)
  for j = i, math.min(40, i + HPI.PLATE_BATCH - 1) do
    local unit = "nameplate" .. j
    if HPI.Safe(UnitExists, unit) == true then
      local ok, plate = pcall(HPI.PlateScoreUnit, unit)
      if ok and plate then used[plate] = true end
    end
  end
  if i + HPI.PLATE_BATCH <= 40 then
    HPI.PerfAfter("ScorePlates:batch", 0.01, function() batch(i + HPI.PLATE_BATCH, used) end)
  else
    for plate, t in pairs(tags) do if not used[plate] then hide(t) end end
  end
end
function HPI.PlatesRefreshSoon(delay)
  if soon.pending then return end
  if HPI.Light and HPI.Light() then return end
  if not (C_Timer and C_Timer.After) then return HPI.PlatesRefresh() end
  soon.pending = true
  HPI.PerfAfter("ScorePlates:batch", delay or 0.3, function() soon.pending = false; batch(1, {}) end)
end


local handlers = {}
function handlers.PLAYER_LOGIN(frame)
  if HPI.Light and HPI.Light() then return end
  for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "INSPECT_READY",
    "UNIT_NAME_UPDATE" }) do
    pcall(frame.RegisterEvent, frame, e)
  end
  HPI.PlatesRefresh()
end
function handlers.NAME_PLATE_UNIT_ADDED(_, unit) requestPlateScore(unit) end
function handlers.NAME_PLATE_UNIT_REMOVED(_, unit)
  if type(unit) ~= "string" or HPI.IsSecret(unit) then return end
  scoreRequests[unit] = nil
  local plate = plateFor(unit)
  if plate then hide(tags[plate]) end
end
local lastTarget
function handlers.PLAYER_TARGET_CHANGED()

  local g = HPI.Plain(HPI.Safe(UnitGUID, "target"), "string")
  if lastTarget and lastTarget ~= g then HPI.PlateRefreshGUID(lastTarget) end
  if g then HPI.PlateRefreshGUID(g) end
  lastTarget = g



  if not HPI.PlatesPassDue or HPI.PlatesPassDue() then HPI.PlatesRefreshSoon(0.5) end
end


function handlers.UNIT_NAME_UPDATE(_, unit)
  if type(unit) ~= "string" or HPI.IsSecret(unit) or not unit:find("^nameplate%d+$") then return end
  pcall(remeasure, unit)
  if C_Timer and C_Timer.After then pcall(HPI.PerfAfter, "ScorePlates", 0.05, function() pcall(remeasure, unit) end) end
end


function handlers.INSPECT_READY(_, guid)
  if type(guid) == "string" and not HPI.IsSecret(guid) then HPI.PlateRefreshGUID(guid) end
end

local frame = CreateFrame("Frame")
HPI.PerfFrame(frame, "ScorePlates")
frame:SetScript("OnEvent", function(self, event, ...)
  local h = handlers[event]
  if not h then return end
  local ok, err = pcall(h, self, ...)
  if not ok and HPI.CaptureError then pcall(HPI.CaptureError, "score plates", err) end
  if not ok and not HPI.platesErrorShown then
    HPI.platesErrorShown = true
    HPI.Print("score plates " .. event .. " error (shown once): " .. tostring(err))
  end
end)
frame:RegisterEvent("PLAYER_LOGIN")
