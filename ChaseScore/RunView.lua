






local ADDON, HPI = ...

if not HPI.IsForever() then return end

local RV = { LEFT_W = 236, DIV_X = 248, X = 258, Y = -34, W = 510, LIST = 22, LIST_TOP = -62, LIST_H = 19, ROWS = 10,
  ROW_H = 18, TABLE_TOP = -92, LINE_H = 15, STRIP_LINES = 3, STRIP_LINE_H = 14, WHEEL = 3 }
HPI.RUNVIEW = RV

local COLS = {
  { k = "name", head = "Name", x = 6, w = 124, j = "LEFT" },
  { k = "role", head = "Role", x = 132, w = 50, j = "LEFT" },
  { k = "d", head = "Damage/s", x = 182, w = 58, j = "RIGHT" },
  { k = "h", head = "Healing/s", x = 244, w = 60, j = "RIGHT" },
  { k = "dead", head = "Deaths", x = 306, w = 46, j = "RIGHT" },
  { k = "int", head = "Interrupts", x = 356, w = 62, j = "RIGHT" },
  { k = "disp", head = "Dispels", x = 420, w = 46, j = "RIGHT" },
  { k = "stars", head = "Stars", x = 468, w = 36, j = "RIGHT" },
}


local function hover(f, title, lines, onClick, opts)
  if not HPI.Hoverable then return f end
  opts = opts or {}
  if opts.brighten == nil and type(rawget(f, "label")) == "table" then opts.brighten = f.label end
  return HPI.Hoverable(f, title, lines, onClick, opts)
end
local function textOf(fs) local t = fs and HPI.Safe(fs.GetText, fs); return type(t) == "string" and t or "" end
local HEAD_HELP = { name = "The player.", role = "Tank, healer or damage, read from what they did.",
  d = "Damage per second over the whole run or the picked pull.", h = "Healing per second over the same time.",
  dead = "How many times they died.", int = "Spells they interrupted.", disp = "Effects they dispelled.",
  stars = "The stars you gave them for this run." }

local S = { id = nil, pull = nil, filter = nil, off = 0, toff = 0 }
local page

local function num(v) return type(v) == "number" and v == v end
local function calm() return HPI.CanCompute() and HPI.Safe(UnitAffectingCombat, "player") ~= true end
local function count(v) return num(v) and HPI.Thousands(math.floor(v + 0.5)) or "" end
local OUTCOME_WORD = { finished = "Finished", ["fell apart"] = "Fell apart", ended = "Ended" }


local function getRun(id)
  return HPI.RunsGet(id) or (HPI.RatingGroupEntry and HPI.RatingGroupEntry(HPI.db, id))
end
local function listRuns()
  local logs = S.filter and HPI.RunsFor(S.filter) or HPI.RunsList()
  if not HPI.RatingGroups then return logs end
  local out = {}
  for _, run in ipairs(logs) do out[#out + 1] = run end
  for _, run in ipairs(HPI.RatingGroups(HPI.db, S.filter)) do out[#out + 1] = run end
  table.sort(out, function(a, b) if a.t0 ~= b.t0 then return a.t0 > b.t0 end; return a.id < b.id end)
  return out
end


local function findKey(text)
  text = type(text) == "string" and text:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
  if text == "" then return nil end
  local plainText = text:gsub("[%s%-]+", " ")
  local best, bestN, seen = nil, 0, {}
  for _, run in ipairs(HPI.RunsList()) do
    for key in pairs(run.m) do
      if not seen[key] then
        seen[key] = true
        local name = (HPI.RunsName(HPI.db, key)):lower():gsub("[%s%-]+", " ")
        local k = key:lower():gsub("[%s%-]+", " ")
        local first = k:match("^(%S+)")
        if name == plainText or k == plainText or first == plainText or name:sub(1, #plainText) == plainText then
          local n = #HPI.RunsFor(key)
          if n > bestN then best, bestN = key, n end
        end
      end
    end
  end
  return best
end


function HPI.RunOpen(id, pull)
  if not HPI.db then return false end
  if not calm() then HPI.Print("Not while fighting."); return false end
  S.id = id
  S.pull = num(pull) and pull or nil
  S.toff = 0
  if S.filter and id and not (getRun(id) and getRun(id).m[S.filter]) then S.filter = nil end
  HPI.WindowShow("runs")
  HPI.RunsRefresh()
  return true
end

function HPI.RunViewPage() return page end
function HPI.RunViewState() return { id = S.id, pull = S.pull, filter = S.filter, off = S.off, toff = S.toff } end


function HPI.RunsSlash(rest)
  rest = type(rest) == "string" and rest:gsub("^%s+", ""):gsub("%s+$", "") or ""
  if rest == "" then
    S.filter, S.off = nil, 0
    local first = HPI.RunsList()[1]
    return HPI.RunOpen(first and first.id or nil)
  end
  local key = findKey(rest)
  if not key then HPI.Print("No runs with " .. rest .. " in your combat log yet."); return false end
  S.filter, S.off = key, 0
  local first = HPI.RunsFor(key)[1]
  return HPI.RunOpen(first and first.id or nil)
end


local function wheel(frame, fn)
  pcall(frame.EnableMouseWheel, frame, true)
  frame:SetScript("OnMouseWheel", function(_, delta) fn(num(delta) and delta or 0) end)
end

local function build(pg)
  page = pg
  local chip, solid, fs = HPI.UIChip, HPI.UISolid, HPI.UIText
  local B = HPI.BOARD

  pg.head = fs(pg, "GameFontNormalSmall")
  pg.head:SetPoint("TOPLEFT", pg, "TOPLEFT", 14, -42)
  pg.head:SetWidth(RV.LEFT_W - 70)
  pg.clear = chip(pg, "All runs", 60, 18, function()
    S.filter, S.off = nil, 0
    HPI.RunsRefresh()
  end)
  pg.clear:SetPoint("TOPLEFT", pg, "TOPLEFT", RV.LEFT_W - 56, -38)
  hover(pg.clear, "All runs", { "Shows every run again, not only the ones with one player." }, nil,
    { hint = "Click to show them all" })
  local la = CreateFrame("Frame", nil, pg)
  la:SetPoint("TOPLEFT", pg, "TOPLEFT", 8, RV.LIST_TOP)
  la:SetSize(RV.LEFT_W - 4, RV.LIST * RV.LIST_H)
  pg.listArea = la
  wheel(la, function(delta)
    local max = math.max(0, #listRuns() - RV.LIST)
    S.off = math.max(0, math.min(max, S.off - delta * RV.WHEEL))
    HPI.RunsRefresh()
  end)
  pg.list = {}
  for i = 1, RV.LIST do
    local b = CreateFrame("Button", nil, la)
    b:SetSize(RV.LEFT_W - 8, RV.LIST_H - 1)
    b:SetPoint("TOPLEFT", la, "TOPLEFT", 2, -(i - 1) * RV.LIST_H)
    b.pick = solid(b:CreateTexture(nil, "BACKGROUND"), B.OWN)
    b.pick:SetAllPoints(b)
    b.pick:Hide()
    b.name = fs(b, "GameFontHighlightSmall")
    b.name:SetPoint("LEFT", b, "LEFT", 4, 0)
    b.name:SetWidth(150)
    b.right = fs(b, "GameFontDisableSmall", "RIGHT")
    b.right:SetPoint("RIGHT", b, "RIGHT", -4, 0)
    b.right:SetWidth(70)
    b.id = false
    b:SetScript("OnClick", function(self) if self.id then HPI.RunOpen(self.id) end end)
    hover(b, function(self) return textOf(self.name) end, function(self) return { textOf(self.right) } end, nil,
      { hint = "Click to open the run", brighten = b.name })
    b:Hide()
    pg.list[i] = b
  end
  local div = solid(pg:CreateTexture(nil, "ARTWORK"), B.LINE)
  div:SetPoint("TOPLEFT", pg, "TOPLEFT", RV.DIV_X, -36)
  div:SetSize(1, 474)

  local v = CreateFrame("Frame", nil, pg)
  v:SetPoint("TOPLEFT", pg, "TOPLEFT", RV.X, RV.Y)
  v:SetSize(RV.W, 476)
  pg.view = v
  pg.title = fs(v, "GameFontNormalLarge")
  pg.title:SetPoint("TOPLEFT", v, "TOPLEFT", 4, -6)
  pg.sub = fs(v, "GameFontHighlightSmall")
  pg.sub:SetPoint("TOPLEFT", v, "TOPLEFT", 4, -28)
  pg.sub:SetWidth(RV.W - 8)
  pg.rate = chip(v, "Rate this run", 104, 20, function()
    local run = HPI.RunsGet(S.id)
    if run and HPI.RatePopupOpen then HPI.RatePopupOpen(HPI.RatingKey(HPI.db, run)) end
  end)
  pg.rate:SetPoint("TOPRIGHT", v, "TOPRIGHT", -4, -2)
  hover(pg.rate, "Rate this run", { "Your overall stars, each player and your notes. You can change them any time." }, nil,
    { hint = "Click to rate or edit" })
  pg.sub:SetTextColor(0.8, 0.8, 0.82)
  pg.whole = chip(v, "Whole run", 76, 20, function() S.pull, S.toff = nil, 0; HPI.RunsRefresh() end)
  pg.whole:SetPoint("TOPLEFT", v, "TOPLEFT", 4, -48)
  pg.prevPull = chip(v, "Previous pull", 96, 20, function()
    if S.pull and S.pull > 1 then S.pull = S.pull - 1 else S.pull = nil end
    HPI.RunsRefresh()
  end)
  pg.prevPull:SetPoint("TOPLEFT", v, "TOPLEFT", 164, -48)
  pg.nextPull = chip(v, "Next pull", 76, 20, function()
    local run = HPI.RunsGet(S.id)
    local n = run and type(run.fights) == "table" and #run.fights or 0
    if n > 0 then S.pull = math.min(n, (S.pull or 0) + 1) end
    HPI.RunsRefresh()
  end)
  pg.nextPull:SetPoint("TOPLEFT", v, "TOPLEFT", 84, -48)
  hover(pg.whole, "Whole run", { "The numbers for the whole run." }, nil, { hint = "Click to show them" })
  hover(pg.prevPull, "Previous pull", { "The numbers for the boss pull before this one." }, nil, { hint = "Click to go back" })
  hover(pg.nextPull, "Next pull", { "The numbers for one boss pull at a time." }, nil, { hint = "Click to go on" })
  pg.pullWord = fs(v, "GameFontDisableSmall", "RIGHT")
  pg.pullWord:SetPoint("TOPRIGHT", v, "TOPRIGHT", -8, -52)
  pg.pullWord:SetWidth(200)

  pg.cols = {}
  for i, c in ipairs(COLS) do
    local h = fs(v, "GameFontNormalSmall", c.j)
    h:SetPoint("TOPLEFT", v, "TOPLEFT", c.x, RV.TABLE_TOP + 16)
    h:SetWidth(c.w)
    h:SetText(c.head)
    pg.cols[i] = h
    local hh = CreateFrame("Frame", nil, v)
    hh:SetSize(c.w, 14)
    hh:SetPoint("TOPLEFT", v, "TOPLEFT", c.x, RV.TABLE_TOP + 18)
    hover(hh, c.head, { HEAD_HELP[c.k] }, nil, { hint = false, brighten = h, anchor = "ANCHOR_BOTTOM" })
  end
  local line = solid(v:CreateTexture(nil, "ARTWORK"), B.LINE)
  line:SetPoint("TOPLEFT", v, "TOPLEFT", 0, RV.TABLE_TOP + 1)
  line:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, RV.TABLE_TOP + 1)
  line:SetHeight(1)
  local ta = CreateFrame("Frame", nil, v)
  ta:SetPoint("TOPLEFT", v, "TOPLEFT", 0, RV.TABLE_TOP)
  ta:SetSize(RV.W, RV.ROWS * RV.ROW_H)
  pg.tableArea = ta
  wheel(ta, function(delta)
    local run = HPI.RunsGet(S.id)
    local n = 0
    for _ in pairs(run and run.m or {}) do n = n + 1 end
    S.toff = math.max(0, math.min(math.max(0, n - RV.ROWS), S.toff - delta * RV.WHEEL))
    HPI.RunsRefresh()
  end)
  pg.rows = {}
  for i = 1, RV.ROWS do
    local r = CreateFrame("Button", nil, ta)
    r:SetSize(RV.W, RV.ROW_H)
    r:SetPoint("TOPLEFT", ta, "TOPLEFT", 0, -(i - 1) * RV.ROW_H)
    r.stripe = solid(r:CreateTexture(nil, "BACKGROUND"), B.STRIPE)
    r.stripe:SetAllPoints(r)
    r.pick = solid(r:CreateTexture(nil, "BORDER"), B.OWN)
    r.pick:SetAllPoints(r)
    r.pick:Hide()
    r.cell = {}
    for _, c in ipairs(COLS) do
      local t = fs(r, "GameFontHighlightSmall", c.j)
      t:SetPoint("LEFT", r, "LEFT", c.x, 0)
      t:SetWidth(c.w)
      r.cell[c.k] = t
    end
    r.rateCell = CreateFrame("Button", nil, r)
    r.rateCell:SetSize(36, RV.ROW_H)
    r.rateCell:SetPoint("LEFT", r, "LEFT", 468, 0)
    r.rateCell:SetScript("OnClick", function()
      local run = HPI.RunsGet(S.id)
      if r.key and run and HPI.RatePopupOpen then HPI.RatePopupOpen(HPI.RatingKey(HPI.db, run), r.key) end
    end)
    hover(r.rateCell, "Your rating", function(self)
      return { self.note ~= "" and self.note or "No note for this run." }
    end, nil, { hint = "Click to rate this player", brighten = r.cell.stars })
    r.key = false

    r:SetScript("OnClick", function(self) if self.key and HPI.VetOpen then HPI.VetOpen(self.key) end end)
    hover(r, function(self) return textOf(self.cell.name) end, function(self)
      local out = {}
      for _, c in ipairs(COLS) do
        local t = c.k ~= "name" and textOf(self.cell[c.k]) or ""
        if t ~= "" then out[#out + 1] = c.head .. ": " .. t end
      end
      return { table.concat(out, ", ") }
    end, nil, { hint = "Click to see what you know about them", brighten = r.cell.name })
    r:Hide()
    pg.rows[i] = r
  end
  pg.more = fs(v, "GameFontDisableSmall")
  pg.more:SetPoint("TOPLEFT", v, "TOPLEFT", 6, RV.TABLE_TOP - RV.ROWS * RV.ROW_H - 4)

  pg.deathHead = fs(v, "GameFontNormalSmall")
  pg.deathHead:SetText("Deaths")
  pg.deaths = {}
  for i = 1, (HPI.RUNS and HPI.RUNS.DEATHS or 6) + 1 do
    local t = fs(v, "GameFontHighlightSmall")
    t:SetWidth(RV.W - 20)
    pg.deaths[i] = t
  end
  pg.env = fs(v, "GameFontHighlightSmall")
  pg.env:SetWidth(RV.W - 12)
  pg.foot = fs(v, "GameFontDisableSmall")
  pg.foot:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 4, 4)
  pg.foot:SetText("Read from your combat log after the run. Stars are the ones you gave.")
  pg.empty = fs(pg, "GameFontHighlight", "CENTER")
  pg.empty:SetPoint("TOPLEFT", pg, "TOPLEFT", RV.X, -230)
  pg.empty:SetWidth(RV.W)
  pg.empty:SetTextColor(0.6, 0.6, 0.62)
  pg.listEmpty = fs(pg, "GameFontDisableSmall")
  pg.listEmpty:SetPoint("TOPLEFT", pg, "TOPLEFT", 14, RV.LIST_TOP - 4)
  pg.listEmpty:SetWidth(RV.LEFT_W - 16)
  pcall(pg.listEmpty.SetWordWrap, pg.listEmpty, true)


  local gv = CreateFrame("Frame", nil, pg)
  gv:SetPoint("TOPLEFT", pg, "TOPLEFT", RV.X, RV.Y); gv:SetSize(RV.W, 476)
  pg.groupView = gv
  gv.title = fs(gv, "GameFontNormalLarge"); gv.title:SetPoint("TOPLEFT", gv, "TOPLEFT", 4, -6); gv.title:SetWidth(390)
  gv.sub = fs(gv, "GameFontHighlightSmall"); gv.sub:SetPoint("TOPLEFT", gv, "TOPLEFT", 4, -32); gv.sub:SetWidth(500)
  gv.info = fs(gv, "GameFontDisableSmall"); gv.info:SetPoint("TOPLEFT", gv, "TOPLEFT", 4, -58)
  gv.info:SetText("Group log only. Detailed combat log not imported yet.")
  gv.id, gv.off = false, 0
  pg.groupRate = chip(gv, "Rate this run", 104, 20, function()
    if gv.id then HPI.RatePopupOpen(gv.id) end
  end)
  pg.groupRate:SetPoint("TOPRIGHT", gv, "TOPRIGHT", -4, -2)
  gv.rows = {}
  for i = 1, RV.ROWS do
    local b = CreateFrame("Button", nil, gv)
    b:SetSize(RV.W - 8, 24); b:SetPoint("TOPLEFT", gv, "TOPLEFT", 4, -84 - (i - 1) * 26)
    b.label = fs(b, "GameFontHighlightSmall"); b.label:SetPoint("LEFT", b, "LEFT", 0, 0); b.label:SetWidth(RV.W - 12)
    b.key, b.note = false, ""
    b:SetScript("OnClick", function(self) if self.key then HPI.RatePopupOpen(gv.id, self.key) end end)
    hover(b, "Your rating", function(self) return { self.note ~= "" and self.note or "No note for this run." } end,
      nil, { hint = "Click to rate this player", brighten = b.label })
    gv.rows[i] = b
  end
  gv.more = fs(gv, "GameFontDisableSmall"); gv.more:SetPoint("TOPLEFT", gv, "TOPLEFT", 4, -352)
  wheel(gv, function(delta)
    gv.off = math.max(0, gv.off - delta * RV.WHEEL); HPI.RunsRefresh()
  end)
  gv:Hide()
end

local function paintList(pg, runs)
  local max = math.max(0, #runs - RV.LIST)
  if S.off > max then S.off = max end
  for i, b in ipairs(pg.list) do
    local run = runs[S.off + i]
    if run then
      b.id = run.id
      b.name:SetText(HPI.DayText(run.t0) .. " " .. tostring(run.inst or "?"))
      local right
      local m = S.filter and run.m[S.filter]
      if type(m) == "table" then
        right = m.r == "h" and (count(m.h) .. " hps") or (count(m.d) .. " dps")
      else right = OUTCOME_WORD[HPI.RunsOutcome(run)] or "Ended" end
      if HPI.RatingStatus then
        local status = HPI.RatingStatus(HPI.db, HPI.RatingKey(HPI.db, run))
        if S.filter and not run.groupOnly then b.name:SetText(status .. " " .. HPI.DayText(run.t0) .. " " .. tostring(run.inst or "?"))
        else right = status end
      end
      b.right:SetText(right)
      HPI.UIShowIf(b.pick, run.id == S.id)
      b:Show()
    else b.id = false; b:Hide() end
  end
end


local function perfCell(fc, key, role)
  if not fc or not HPI.FCScore or type(key) ~= "string" then return "" end
  local ok, sc = pcall(HPI.FCScore, HPI.db, key, role)
  if not ok or type(sc) ~= "table" then return "" end
  for _, r in ipairs(sc.wings or {}) do
    if r.w == fc.w then return HPI.FCColoured(r.pct) .. " " .. HPI.FCColoured(r.ipct) end
  end
  return ""
end

local function paintRun(pg, run)
  local P = HPI.RunsPage(HPI.db, run, S.pull)
  pg.title:SetText(P.title or "")
  local fc = HPI.FCForRun and HPI.FCForRun(HPI.db, run.id) or nil
  pg.sub:SetText((P.sub or "") .. (fc and ("  |cff9fd0ffFull clear: " .. (HPI.FCWingName(fc.w) or fc.w) .. "|r") or ""))
  HPI.UIPicked(pg.whole, S.pull == nil)
  local n = #P.pulls
  HPI.UIShowIf(pg.prevPull, n > 0 and S.pull ~= nil)
  HPI.UIShowIf(pg.nextPull, n > 0 and (S.pull or 0) < n)
  pg.pullWord:SetText(S.pull and ("Pull " .. S.pull .. " of " .. n) or (n > 0 and (n == 1 and "1 boss pull" or (n .. " boss pulls")) or ""))
  local rows = P.rows
  local maxT = math.max(0, #rows - RV.ROWS)
  if S.toff > maxT then S.toff = maxT end
  for i, r in ipairs(pg.rows) do
    local e = rows[S.toff + i]
    if e then
      r.key = (not e.own) and e.key or false
      local c = r.cell
      c.name:SetText(HPI.BoardColorName(HPI.FitText(e.name, 20), e.class))
      c.role:SetText(e.roleWord or "")
      c.d:SetText(count(e.d))
      c.h:SetText(count(e.h))
      c.dead:SetText(count(e.dead))
      c.int:SetText(count(e.int))
      c.disp:SetText(count(e.disp))
      c.stars:SetText(num(e.stars) and tostring(e.stars) or "")
      local vote = HPI.RatingVote and HPI.RatingVote(HPI.db, HPI.RatingKey(HPI.db, run), e.key)
      r.rateCell.note = vote and vote.n or ""
      HPI.UIShowIf(r.rateCell, not e.own)
      HPI.UIShowIf(r.pick, e.own)
      HPI.UIShowIf(r.stripe, (S.toff + i) % 2 == 0)
      r:Show()
    else r.key = false; r:Hide() end
  end
  local below = #rows - S.toff - RV.ROWS
  pg.more:SetText(below > 0 and ("and " .. below .. " more (scroll)") or "")

  local v = pg.view
  local y = RV.TABLE_TOP - math.min(#rows, RV.ROWS) * RV.ROW_H - (below > 0 and 26 or 14)
  pg.deathHead:ClearAllPoints()
  pg.deathHead:SetPoint("TOPLEFT", v, "TOPLEFT", 4, y)
  HPI.UIShowIf(pg.deathHead, S.pull == nil)
  local used = 0
  for i, t in ipairs(pg.deaths) do
    local text = S.pull == nil and (P.deaths[i] or (i == 1 and "No one died." or "")) or ""
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", v, "TOPLEFT", 10, y - 18 - (i - 1) * RV.LINE_H)
    t:SetText(text)
    if text ~= "" then used = i end
  end
  pg.env:ClearAllPoints()
  pg.env:SetPoint("TOPLEFT", v, "TOPLEFT", 4, y - 18 - used * RV.LINE_H - 8)
  pg.env:SetText(S.pull == nil and P.env or "")
end

local function paintGroup(pg, entry)
  local gv, gid = pg.groupView, entry.gid
  if gv.id ~= gid then gv.off = 0 end
  gv.id = gid
  local rows, run = HPI.RateRows(HPI.db, gid)
  gv.title:SetText(tostring(entry.inst or "?"))
  gv.sub:SetText(HPI.RateSubText(run) .. " " .. HPI.RatingStatus(HPI.db, gid))
  gv.off = math.min(gv.off, math.max(0, #rows - RV.ROWS))
  for i, b in ipairs(gv.rows) do
    local row = rows[gv.off + i]
    b.key = row and row.key or false
    if row then
      local vote = HPI.RatingVote(HPI.db, gid, row.key)
      b.note = vote and vote.n or ""
      b.label:SetText(HPI.BoardColorName(HPI.FitText(row.name, 24), row.class) .. "  " ..
        (row.roleWord or "") .. "  " .. (row.nums or "") .. (vote and vote.s and ("  " .. vote.s .. "/5 stars") or "  to rate"))
      b:Show()
    else b:Hide() end
  end
  gv.more:SetText(#rows > RV.ROWS and "Scroll for more members, or open Rate this run." or "Click a member to rate them and add a note.")
  pg.view:Hide(); pg.empty:Hide(); gv:Show()
end

local function paint(pg)
  if not pg or not pg.view then return end
  local runs = listRuns()
  local all = HPI.RunsCount()
  if S.filter then
    pg.head:SetText("Runs with " .. (HPI.RunsName(HPI.db, S.filter)))
  else
    local hasGroup = false
    for _, r in ipairs(runs) do if r.groupOnly then hasGroup = true; break end end
    pg.head:SetText(hasGroup and "Runs and group log" or "Runs from your combat log")
  end
  HPI.UIShowIf(pg.clear, S.filter ~= nil)
  paintList(pg, runs)
  HPI.UIShowIf(pg.listEmpty, #runs == 0)
  pg.listEmpty:SetText("Your runs show here.")
  local run = S.id and getRun(S.id) or nil
  if not run and runs[1] then run = runs[1]; S.id = run.id; S.pull = nil; paintList(pg, runs) end
  pg.groupView:Hide()
  if run and run.groupOnly then paintGroup(pg, run); return end
  if not run then
    pg.view:Hide()
    pg.empty:SetText(all == 0 and "No runs yet. They show here after a dungeon, read from your combat log." or
      "Pick a run on the left.")
    pg.empty:Show()
    return
  end
  pg.empty:Hide()
  pg.view:Show()
  paintRun(pg, run)
end

function HPI.RunsRefresh()
  if page and HPI.WindowShown() and HPI.WindowCurrentTab() == "runs" then paint(page) end
end

HPI.WindowAddTab("runs", build, function(pg) paint(pg) end, { label = "Runs", order = 38 })



function HPI.RunsCardStrip(parent, key, p)
  if type(parent) ~= "table" or type(key) ~= "string" or not HPI.db then return 0 end
  local lines = HPI.RunsPlayerLines(HPI.db, key, RV.STRIP_LINES)
  local st = rawget(parent, "pi7runs")
  if not st then
    st = { lines = {} }
    parent.pi7runs = st
    st.head = HPI.UIText(parent, "GameFontNormalSmall")
    st.head:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    st.head:SetText("Runs")
    for i = 1, RV.STRIP_LINES do
      local b = CreateFrame("Button", nil, parent)
      b:SetSize(300, RV.STRIP_LINE_H)
      b:SetPoint("TOPLEFT", parent, "TOPLEFT", 6, -14 - (i - 1) * RV.STRIP_LINE_H)
      b.label = HPI.UIText(b, "GameFontHighlightSmall")
      b.label:SetPoint("LEFT", b, "LEFT", 0, 0)
      b.label:SetWidth(300)
      b.id = false
      b:SetScript("OnClick", function(self) if self.id then HPI.RunOpen(self.id) end end)
      hover(b, "A run together", function(self) return { textOf(self.label) } end, nil, { hint = function(self)
        return rawget(self, "id") and "Click to open the run, pull by pull" or nil
      end })
      st.lines[i] = b
    end
  end
  for i, b in ipairs(st.lines) do
    local l = lines[i]
    if l then
      b.id = l.id or false
      b.label:SetText(l.text)
      b.label:SetTextColor(l.id and 1 or 0.75, l.id and 1 or 0.75, l.id and 1 or 0.77)
      b:Show()
    else b.id = false; b:Hide() end
  end
  if #lines == 0 then st.head:Hide(); return 0 end
  st.head:Show()
  return 14 + #lines * RV.STRIP_LINE_H + 2
end


function HPI.RunsStart()
  if HPI.SlashAdd then
    HPI.SlashAdd("runs", function(rest) HPI.RunsSlash(rest) end,
      "/pi runs [name] - your runs from your combat log, every member side by side")
  end
  if HPI.CardAddStrip then HPI.CardAddStrip("runs", 20, HPI.RunsCardStrip) end
end
