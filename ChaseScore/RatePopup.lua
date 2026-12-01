

local ADDON, HPI = ...
local MAX_ROWS, ROW_H, MAX_VISIBLE, MIN_VISIBLE, AGE = 40, 28, 10, 4, 7200
local LIST_TOP, FOOT_H = 136, 96
local popup, loading, retry, suspended
local legacyNudge = HPI.RateNudge

function HPI.RatingNote(text)
  text = type(text) == "string" and text or ""
  return text:gsub("[\r\n]+", " "):gsub("|", "/"):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 200)
end
local function light() return HPI.Light and HPI.Light() end
local function eventBlocked()
  return loading or HPI.Safe(InCombatLockdown) ~= false or HPI.Safe(UnitAffectingCombat, "player") == true or
    HPI.Safe(UnitIsDeadOrGhost, "player") == true or HPI.Safe(UnitOnTaxi, "player") == true
end
local function calm() return not eventBlocked() and HPI.CanCompute() end

function HPI.RatingKey(db, run)
  if type(run) ~= "table" then return nil end
  if run.groupOnly then return run.gid end
  local id = "log:" .. run.id
  local G = db and db.groups


  if G and type(G.logRate) == "table" and G.logRate[id] then return id end
  return HPI.RunsMatch(db, run) or id
end
function HPI.RatingRun(db, id)
  if type(id) ~= "string" then return nil end
  if id:sub(1, 4) == "log:" then return HPI.RunsGet(id:sub(5)) end
  return HPI.RunView(db, id)
end
local function record(db, id, create)
  local G = db and db.groups
  if not G then return nil end
  if id:sub(1, 4) == "log:" then
    if create and type(G.logRate) ~= "table" then G.logRate = {} end
    if create and not G.logRate[id] then G.logRate[id] = {} end
    return type(G.logRate) == "table" and G.logRate[id] or nil
  end
  return G.runs[id] or (G.cur and G.cur.id == id and G.cur) or nil
end
function HPI.RatingVote(db, id, key)
  local V = db and db.votes
  return V and V.list and V.list[id .. "|" .. key] or nil
end
function HPI.RatingStatus(db, id)
  local r = id and record(db, id)
  if r and r.rateState == "skipped" then return "Skipped" end
  if r and (r.mine or r.rateState == "rated") then
    return "|cffffd100* " .. (r.mine and r.mine.s and (r.mine.s .. "/5") or "Rated") .. "|r"
  end
  local run = id and HPI.RatingRun(db, id)
  for key in pairs(run and run.m or {}) do
    if HPI.RatingVote(db, id, key) then return "|cffffd100* Rated|r" end
  end
  return "to rate"
end


function HPI.RatingGroupEntry(db, id)
  if type(id) ~= "string" or id:sub(1, 6) ~= "group:" then return nil end
  local gid = id:sub(7)
  local run = HPI.RunView(db, gid)
  if not run then return nil end
  return { id = id, gid = gid, groupOnly = true, t0 = run.t0, inst = run.inst, m = run.m }
end
function HPI.RatingGroups(db, filter)
  local G, out, used = db and db.groups, {}, {}
  if not G then return out end
  for _, run in ipairs(HPI.RunsList()) do
    local gid = HPI.RunsMatch(db, run)
    if gid then used[gid] = true end
  end
  local function add(gid)
    if used[gid] then return end
    local e = HPI.RatingGroupEntry(db, "group:" .. gid)
    if e and (not filter or e.m[filter]) then out[#out + 1] = e; used[gid] = true end
  end
  for _, gid in ipairs(G.order or {}) do add(gid) end
  if G.cur and G.cur.id and G.cur.offered then add(G.cur.id) end
  return out
end
local function rowsFor(id)
  if id:sub(1, 4) ~= "log:" then
    local rows, run = HPI.RateRows(HPI.db, id)
    while #rows > MAX_ROWS do table.remove(rows) end
    return rows, run
  end
  local run, out = HPI.RatingRun(HPI.db, id), {}
  for key, m in pairs(run and run.m or {}) do
    if key ~= run.own and key ~= HPI.GroupSelfKey() then
      local name, class = HPI.RunsName(HPI.db, key)
      out[#out + 1] = { key = key, name = name, class = class, roleWord = HPI.RATE_ROLE[m.r] or "",
        nums = HPI.RunsStarNums(HPI.db, id, key) or "no fights read" }
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  while #out > MAX_ROWS do table.remove(out) end
  return out, run
end
local function refresh()
  if HPI.RunsRefresh then HPI.RunsRefresh() end
  if HPI.VetRefresh then HPI.VetRefresh() end
end
local function tell()
  local r = HPI.RatePending()
  if not r or r.told then return end
  r.told = true
  local run = HPI.RunView(HPI.db, r.id)
  HPI.Print("Rate your group from " .. tostring(run and run.inst or "your run") ..
    ": |cffffd100|Haddon:ChaseScore:rate|h[Rate]|h|r")
end
function HPI.RatePopupFrame() return popup end
function HPI.RatePopupLater()
  suspended = nil
  if popup then popup:Hide() end
  tell()
  refresh()
end
local function finish(id, state)
  local r = record(HPI.db, id, true)
  if r then r.rateState = state end
  local G = HPI.db.groups
  if G.rate and G.rate.id == id then G.rate.finished = true; G.rate.wait = nil; HPI.vetRateMode = false end
  suspended = nil
  popup:Hide()
  refresh()
end
function HPI.RatePopupSkip()
  if not popup or not popup:IsShown() or light() or not calm() then return false end
  finish(popup.id, "skipped")
  return true
end
local function appendNote(key, row, run, text, previous)
  if text == "" or text == previous then return end
  local players = HPI.db.players
  local p = players[key]
  if not p then
    local first, sur = key:match("^([^%-]+)%-(.+)$")
    p = { name = first or key, sur = sur, class = rawget(row, "class"), seen = {}, rel = {} }
    players[key] = p
  end
  local old = type(p.note) == "string" and p.note or ""
  local line = HPI.DayText(run.t1 or run.t0) .. " " .. tostring(run.inst or "Run") .. ": " .. text

  p.note = (old .. (old ~= "" and "\n" or "") .. line):sub(1, 200)
end
function HPI.RatePopupSave()
  if not popup or not popup:IsShown() or light() or not calm() then return false end
  local f, db = popup, HPI.db
  local run = HPI.RatingRun(db, f.id)
  local r = run and record(db, f.id, true)
  if not r then return false end
  local now = HPI.Now()
  for _, row in ipairs(f.rows) do
    if row.key then
      local n = HPI.RatingNote(row.note:GetText())
      local old = HPI.RatingVote(db, f.id, row.key)
      local ok = HPI.VoteSet(db, f.id, row.key, row.value or nil, now, n)
      if not ok then return false end
      if f.also:GetChecked() then appendNote(row.key, row, run, n, old and old.n) end
    end
  end
  r.mine = { s = f.value or nil, n = HPI.RatingNote(f.note:GetText()), t = now }
  finish(f.id, "rated")
  return true
end
local function stars(parent, owner, x, y)
  local out = {}
  local function paint()
    for n, b in ipairs(out) do
      local on = owner.value and n <= owner.value
      b.icon:SetAlpha(on and 1 or 0.3)
      b.icon:SetVertexColor(on and 1 or 0.55, on and 0.82 or 0.55, on and 0.2 or 0.58)
    end
  end
  for n = 1, 5 do
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(22, 22); b:SetPoint("TOPLEFT", parent, "TOPLEFT", x + (n - 1) * 24, y)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(b); b.icon:SetTexture(HPI.STAR_TEX)
    b.n = n
    b:SetScript("OnClick", function(self)
      if calm() and not light() then owner.value = self.n; paint() end
    end)
    out[n] = b
  end
  owner.paintStars = paint
  return out
end
local function edit(parent, x, y, w)
  local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  e:SetSize(w, 22); e:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  e:SetAutoFocus(false); e:SetMaxLetters(200)
  e:SetScript("OnEscapePressed", function() HPI.RatePopupLater() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  return e
end

local function scrollTo(f, offset)
  local limit = math.max(0, f.count * ROW_H - f.viewHeight)
  f.offset = math.max(0, math.min(limit, offset))
  f.scroll:SetVerticalScroll(f.offset)
  if f.offset > 0 then f.scrollUp:Enable() else f.scrollUp:Disable() end
  if f.offset < limit then f.scrollDown:Enable() else f.scrollDown:Disable() end
end
local POPUP_W = 900
local function layout(f)

  local uw = tonumber(UIParent:GetWidth()) or POPUP_W
  local s = math.min(1, math.max(0.5, uw * 0.98 / POPUP_W))
  f:SetScale(s)
  local available = math.max(1, math.floor((UIParent:GetHeight() * 0.85 / s - LIST_TOP - FOOT_H) / ROW_H))
  local visible = math.min(MAX_VISIBLE, available, math.max(MIN_VISIBLE, f.count))
  f.viewHeight = visible * ROW_H
  f:SetHeight(LIST_TOP + f.viewHeight + FOOT_H)
  f.scroll:SetHeight(f.viewHeight)
  f.content:SetHeight(math.max(ROW_H, f.count * ROW_H))
  local overflow = f.count * ROW_H > f.viewHeight
  f.scrollUp:SetShown(overflow); f.scrollDown:SetShown(overflow)
  local count = f.count .. (f.count == 1 and " player" or " players")
  f.header:SetText("Rate " .. count .. (overflow and " (scroll for more)" or ""))
  f.hint:SetText(count .. ". Notes optional. " .. (overflow and "Use Up/Down or mouse wheel for more. " or "") .. "Escape = Later.")
end
local function build()
  if popup then return popup end
  local f = CreateFrame("Frame", "HPIRatePopup", UIParent)
  popup = f
  f:Hide(); f:SetSize(900, LIST_TOP + MIN_VISIBLE * ROW_H + FOOT_H); f:SetPoint("TOP", UIParent, "TOP", 0, -60)
  f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) if calm() then self:StartMoving() end end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  local bg = HPI.UISolid(f:CreateTexture(nil, "BACKGROUND"), { 0.07, 0.06, 0.04, 0.98 }); bg:SetAllPoints(f)
  local function text(p, word, x, y, width)
    local t = HPI.UIText(p, "GameFontHighlightSmall"); t:SetPoint("TOPLEFT", p, "TOPLEFT", x, y)
    t:SetText(word); if width then t:SetWidth(width); t:SetHeight(14); t:SetWordWrap(false) end; return t
  end
  f.title = text(f, "How did the group go?", 16, -14)
  f.sub = text(f, "", 16, -36, 868)
  text(f, "Whole group", 16, -68)
  f.stars = stars(f, f, 116, -60)
  text(f, "Note (optional)", 250, -68)
  f.note = edit(f, 352, -60, 526)
  f.header = text(f, "", 16, -96, 868)
  text(f, "Name", 18, -118); text(f, "Role", 148, -118); text(f, "In this run", 206, -118)
  text(f, "Stars (1-5)", 406, -118); text(f, "Note (optional)", 544, -118)
  f.scroll = CreateFrame("ScrollFrame", nil, f)
  f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -LIST_TOP); f.scroll:SetSize(876, MIN_VISIBLE * ROW_H)
  f.content = CreateFrame("Frame", nil, f.scroll); f.content:SetSize(850, MAX_ROWS * ROW_H)
  f.scroll:SetScrollChild(f.content); f.scroll:EnableMouseWheel(true)
  f.offset, f.count, f.pausing = 0, 0, false
  f.scroll:SetScript("OnMouseWheel", function(_, delta) scrollTo(f, f.offset - delta * ROW_H) end)

  f.scrollUp = HPI.UIChip(f, "Up", 24, 24, function() scrollTo(f, f.offset - ROW_H) end)
  f.scrollUp:SetPoint("TOPRIGHT", f.scroll, "TOPRIGHT", 0, 0)
  f.scrollDown = HPI.UIChip(f, "Dn", 24, 24, function() scrollTo(f, f.offset + ROW_H) end)
  f.scrollDown:SetPoint("BOTTOMRIGHT", f.scroll, "BOTTOMRIGHT", 0, 0)
  f.rows = {}
  for i = 1, MAX_ROWS do
    local row = CreateFrame("Frame", nil, f.content)
    row:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -(i - 1) * ROW_H); row:SetSize(850, ROW_H)
    row.name = text(row, "", 6, -7, 126); row.role = text(row, "", 136, -7, 54)
    row.nums = text(row, "", 194, -7, 192); row.stars = stars(row, row, 394, -2)
    row.note = edit(row, 532, -2, 300)
    row:Hide(); f.rows[i] = row
  end
  f.also = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
  f.also:SetSize(24, 24); f.also:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 64); f.also:SetChecked(true)
  f.alsoLabel = text(f, "Also add to their player notes", 40, 0)
  f.alsoLabel:ClearAllPoints(); f.alsoLabel:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 40, 71)
  f.hint = text(f, "", 16, 0, 868)
  f.hint:ClearAllPoints(); f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 42)
  f.done = HPI.UIChip(f, "Done", 66, 24, HPI.RatePopupSave); f.done:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 10)
  f.later = HPI.UIChip(f, "Later", 66, 24, HPI.RatePopupLater); f.later:SetPoint("RIGHT", f.done, "LEFT", -8, 0)
  f.skip = HPI.UIChip(f, "Skip", 66, 24, HPI.RatePopupSkip); f.skip:SetPoint("RIGHT", f.later, "LEFT", -8, 0)
  f:SetScript("OnHide", function(self)
    for _, row in ipairs(self.rows) do row.note:ClearFocus() end
    self.note:ClearFocus()
    if not self.pausing then suspended = nil; tell() end
  end)
  UISpecialFrames[#UISpecialFrames + 1] = "HPIRatePopup"
  return f
end
function HPI.RatePopupOpen(id, focusKey, automatic)
  if light() or not calm() then return false end
  local run = HPI.RatingRun(HPI.db, id)
  if not run then return false end
  local f = build()

  if automatic and f:IsShown() and f.id ~= id then return false end
  if f:IsShown() and f.id == id then
    if focusKey then
      f.focusKey = focusKey
      for i, row in ipairs(f.rows) do
        row.note:ClearFocus()
        if row.key == focusKey then
          scrollTo(f, (i - 1) * ROW_H); row.note:SetFocus()
        end
      end
    end
    return true
  end
  f.id, f.focusKey, f.automatic = id, focusKey, automatic == true
  local rec = record(HPI.db, id)
  f.value = rec and rec.mine and rec.mine.s or false
  f.note:SetText(rec and rec.mine and rec.mine.n or ""); f.paintStars()
  f.sub:SetText(HPI.RateSubText(run))
  local rows = rowsFor(id)
  f.count, f.offset = #rows, 0
  layout(f)
  for i, row in ipairs(f.rows) do
    local e = rows[i]
    row.key = e and e.key or false
    if e then
      local v = HPI.RatingVote(HPI.db, id, e.key)
      row.value = v and v.s or false
      row.class = e.class
      row.name:SetText(HPI.BoardColorName(e.name, e.class)); row.role:SetText(e.roleWord or "")
      row.nums:SetText(e.nums or ""); row.note:SetText(v and v.n or ""); row.paintStars(); row:Show()
      if focusKey == e.key then f.offset = (i - 1) * ROW_H end
    else row:Hide() end
  end
  scrollTo(f, f.offset)
  f:Show()
  for _, row in ipairs(f.rows) do if row.key and row.key == focusKey then row.note:SetFocus() end end
  return true
end
local function fresh(r)
  local run = r and HPI.RunView(HPI.db, r.id)
  local offer = HPI.db and HPI.db.groups and HPI.db.groups.rate
  local ended = run and (run.t1 or (offer and offer.id == r.id and offer.t) or r.t)
  return ended and HPI.Now() - ended <= AGE
end
local function schedule(noRetry)

  if noRetry or retry or eventBlocked() then return end
  retry = true
  HPI.After(5, function() retry = nil; HPI.RateNudge(true) end)
end
function HPI.RateNudge(noRetry)
  if not HPI.db then return end
  if suspended then
    if light() or (popup.automatic and not fresh(suspended)) then suspended = nil; return end
    if not calm() then schedule(noRetry); return end
    suspended = nil; popup:Show(); return
  end
  local r = HPI.RatePending()
  if not r then return end
  if not calm() then if fresh(r) then r.wait = true; schedule(noRetry) end; return end
  legacyNudge()
  if light() or HPI.db.settings.ratePopup == false or not fresh(r) then return end
  local rec = record(HPI.db, r.id)
  if not rec or rec.ratePrompted or rec.rateState then return end
  if HPI.RatePopupOpen(r.id, nil, true) then rec.ratePrompted = true end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED",
  "PLAYER_LEAVING_WORLD", "PLAYER_ENTERING_WORLD", "PLAYER_CONTROL_GAINED", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_DEAD" }) do
  events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event)
  if event == "LOADING_SCREEN_ENABLED" or event == "PLAYER_LEAVING_WORLD" then loading = true
  elseif event == "LOADING_SCREEN_DISABLED" or event == "PLAYER_ENTERING_WORLD" then loading = false end
  local pause = event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_DEAD" or loading
  if pause and popup and popup:IsShown() then
    suspended = { id = popup.id, t = HPI.Now() }
    popup.pausing = true; popup:Hide(); popup.pausing = false
  elseif not pause then HPI.RateNudge() end
end)
