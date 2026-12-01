 
 
 
 
 
 
 
 
local ADDON, HPI = ...

if not HPI.IsForever() then return end

local VV = { LEFT_W = 236, DIV_X = 248, X = 258, Y = -34, W = 510, RECENT = 18, RECENT_TOP = -86, RECENT_H = 19,
  HIST = 9, HIST_TOP = -70, LINE_H = 15, RUNS = 3, RUNS_TOP = -224, CHIPS_Y = -284, HEARD_HEAD = -356,
  HEARD_TOP = -374, ANSWERS = 5, ANSWER_H = 14, ANSWER_CHARS = 104, ASK_GAP = 60, MINE_GAP = 600,
   
  THUMB = 26, REVIEW_Y = -318, REVIEW_STAR = 18, REVIEW_STARS_X = 84, REVIEW_BOX_X = 194, REVIEW_BOX_W = 206,
  REVIEW_NOTE_Y = -340 }
HPI.VETVIEW = VV

 
 
 
 
HPI.THUMB_TEX = "Interface\\AddOns\\ChaseScore\\Media\\VetThumb"
HPI.THUMB_ATLASES = { { "thumbsup", "thumbsdown" }, { "common-icon-thumbsup", "common-icon-thumbsdown" },
  { "UI-ThumbsUp", "UI-ThumbsDown" }, { "groupfinder-icon-thumbsup", "groupfinder-icon-thumbsdown" } }
function HPI.ThumbArt()
  local CT = type(C_Texture) == "table" and C_Texture or nil
  local get = CT and type(CT.GetAtlasInfo) == "function" and CT.GetAtlasInfo or nil
  if get then
    for _, pair in ipairs(HPI.THUMB_ATLASES) do
      local ok, info = pcall(get, pair[1])
      if ok and type(info) == "table" then
        local okd, down = pcall(get, pair[2])
        if HPI.Probe then HPI.Probe("thumbAtlas", pair[1], true) end
        return { atlas = true, up = pair[1], down = (okd and type(down) == "table") and pair[2] or nil }
      end
    end
  end
  if HPI.Probe then HPI.Probe("thumbAtlas", "none", true) end
  return { atlas = false, up = HPI.THUMB_TEX, down = nil }
end
 
function HPI.ThumbPaint(tex, art, dir)
  local name = art.up
  if dir == "down" then name = art.down end
  if art.atlas then pcall(tex.SetAtlas, tex, name or art.up) else tex:SetTexture(name or art.up) end
  if dir == "down" and not name then tex:SetTexCoord(1, 0, 1, 0) else tex:SetTexCoord(0, 1, 0, 1) end
end
 
function HPI.ThumbPicked(b, on)
  if HPI.UIPicked then HPI.UIPicked(b, on) end
  local t = b.icon
  pcall(t.SetDesaturated, t, not on)
  if on then
    if b.dir == "up" then t:SetVertexColor(0.72, 1, 0.62) else t:SetVertexColor(1, 0.55, 0.48) end
    t:SetAlpha(1)
  else t:SetVertexColor(1, 1, 1); t:SetAlpha(0.7) end
  b.on = on and true or false
end

 
local function hover(f, title, lines, onClick, opts)
  if not HPI.Hoverable then return f end
  opts = opts or {}
  if opts.brighten == nil and type(rawget(f, "label")) == "table" then opts.brighten = f.label end
  return HPI.Hoverable(f, title, lines, onClick, opts)
end

local S = { key = nil, res = {}, asked = {}, filter = "", offerAt = nil, forms = { dash = 0, space = 0, bare = 0 } }
local page

local function num(v) return type(v) == "number" and v == v end
local function calm() return HPI.CanCompute() and HPI.Safe(UnitAffectingCombat, "player") ~= true end
local function hex(t, h) return "|cff" .. h .. tostring(t) .. "|r" end
local function nameOf(key)
  local db = HPI.db
  local p = db and db.players[key]
  if type(p) == "table" and HPI.FullName(p) then return HPI.FullName(p), p.class end
  local b = db and db.groups and db.groups.by[key]
  if type(b) == "table" and b.name then return HPI.FullName({ name = b.name, sur = b.sur }) or b.name, b.class end
  local first, rest = tostring(key):match("^([^%-]+)%-(.+)$")
  return first or tostring(key), nil
end

 
function HPI.VetAsk(key, force)
  if type(key) ~= "string" then return end
  local res = S.res[key]
  local now = HPI.Clock()
  if res and not force and num(S.asked[key]) and now - S.asked[key] < VV.ASK_GAP and not res.dead then return end
  res = { list = {}, line = "Asking others with the addon..." }
  S.res[key] = res
  if HPI.db.settings.vetAsk == false then res.line = "Asking others is off (Settings, Vet)."; res.dead = true; return end
  if type(HPI.NetAsk) ~= "function" then res.line = "Sync is building."; res.dead = true; return end
  S.asked[key] = now
  local function onAnswer(a, from)
    if S.res[key] ~= res or type(a) ~= "table" then return end
    res.list[#res.list + 1] = { a = a, from = type(from) == "string" and from or "someone" }
    res.line = HPI.VetHeardSummary(res.list)
    if HPI.VetRefresh then HPI.VetRefresh() end
  end
  local function onDone()
    if S.res[key] ~= res then return end
    res.done = true
    res.line = HPI.VetHeardSummary(res.list)
    if HPI.VetRefresh then HPI.VetRefresh() end
  end
  local ok, a, why = pcall(HPI.NetAsk, key, onAnswer, onDone)
  if not ok then res.line = "Can't ask now."; res.dead = true; return end
  if a == false then
    why = type(why) == "string" and why or "Can't ask now."
    res.line = why
     
    if not why:find("^In a fight") then res.dead = true; S.asked[key] = nil end
  end
end

 
function HPI.VetAskMine()
  if not HPI.db or type(HPI.NetAsk) ~= "function" or HPI.db.settings.vetAsk == false then return false end
  local me = HPI.GroupSelfKey()
  if not me then return false end
  local now = HPI.Clock()
  if num(S.mineAt) and now - S.mineAt < VV.MINE_GAP then return false end
  S.mineAt = now
  local sum, n = 0, 0
  local function onAnswer(a)
    if type(a) ~= "table" or not num(a.stars) or a.stars < 1 or a.stars > 5 then return end
    sum, n = sum + a.stars, n + 1
    HPI.VotesInit(HPI.db)
    HPI.db.votes.mine = { avg = sum / n, n = n, t = HPI.Now() }
  end
  local ok = pcall(HPI.NetAsk, me, onAnswer, function() end)
  return ok
end

 
function HPI.VetOpen(key)
  if not HPI.db then return false end
  if not calm() then HPI.Print("Not while fighting."); return false end
  S.key = type(key) == "string" and key ~= "" and key or nil
  HPI.vetRateMode = false
  HPI.WindowShow("vet")
  if S.key then HPI.VetAsk(S.key) end
  HPI.VetRefresh()
  return true
end

 
function HPI.VetState()
  local db = HPI.db
  local st = { key = S.key, rate = HPI.vetRateMode == true, recent = {}, answers = {} }
  if not db then return st end
  for _, r in ipairs(HPI.GroupRecent(db, VV.RECENT)) do
    st.recent[#st.recent + 1] = HPI.FullName({ name = r.name or r.key, sur = r.sur }) or r.key
  end
  if not S.key then st.empty = "Pick a player on the left, or type a name."; return st end
  st.history = HPI.VetHistory(db, S.key, HPI.Now())
  local res = S.res[S.key]
  if res then
    st.heard = res.line
    for _, e in ipairs(res.list) do st.answers[#st.answers + 1] = HPI.VetAnswerLine(e.a, e.from, HPI.Now()) end
  end
  return st
end

 
local function recentRows()
  local list = HPI.GroupRecent(HPI.db, 200)
  local f = S.filter:lower()
  local out = {}
  for _, r in ipairs(list) do
    local name = HPI.FullName({ name = r.name or r.key, sur = r.sur }) or r.key
    if f == "" or name:lower():find(f, 1, true) then
      r.full = name
      out[#out + 1] = r
      if #out >= VV.RECENT then break end
    end
  end
  return out
end

local function build(pg)
  page = pg
  local chip, solid, fs, picked = HPI.UIChip, HPI.UISolid, HPI.UIText, HPI.UIPicked
  local B = HPI.BOARD
   
  local search = CreateFrame("EditBox", nil, pg, "InputBoxTemplate")
  search:SetSize(206, 20)
  search:SetPoint("TOPLEFT", pg, "TOPLEFT", 18, -40)
  search:SetAutoFocus(false)
  search:SetMaxLetters(40)
  search.hint = fs(search, "GameFontDisableSmall")
  search.hint:SetPoint("LEFT", search, "LEFT", 2, 0)
  search.hint:SetText("Find a player")
  search:SetScript("OnTextChanged", function(self)
    local t = self:GetText()
    S.filter = type(t) == "string" and t or ""
    if S.filter == "" then self.hint:Show() else self.hint:Hide() end
    HPI.VetRefresh()
  end)
  search:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    local key = HPI.VetKeyFromText(S.filter)
    if key then HPI.VetOpen(key) else
      local rows = recentRows()
      if rows[1] then HPI.VetOpen(rows[1].key) end
    end
  end)
  search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  pg.search = search
  hover(search, "Find a player", { "Type a name, then press Enter to see what you know about them." }, nil,
    { hint = "Click to type" })
  pg.recentHead = fs(pg, "GameFontNormalSmall")
  pg.recentHead:SetPoint("TOPLEFT", pg, "TOPLEFT", 14, -68)
  pg.recentHead:SetText("Grouped with lately")
  pg.recent = {}
  for i = 1, VV.RECENT do
    local b = CreateFrame("Button", nil, pg)
    b:SetSize(VV.LEFT_W - 8, VV.RECENT_H - 1)
    b:SetPoint("TOPLEFT", pg, "TOPLEFT", 10, VV.RECENT_TOP - (i - 1) * VV.RECENT_H)
    b.pick = solid(b:CreateTexture(nil, "BACKGROUND"), B.OWN)
    b.pick:SetAllPoints(b)
    b.pick:Hide()
    b.name = fs(b, "GameFontHighlightSmall")
    b.name:SetPoint("LEFT", b, "LEFT", 4, 0)
    b.name:SetWidth(150)
    b.when = fs(b, "GameFontDisableSmall", "RIGHT")
    b.when:SetPoint("RIGHT", b, "RIGHT", -4, 0)
    b.when:SetWidth(70)
    b.key = false
    b:SetScript("OnClick", function(self) if self.key then HPI.VetOpen(self.key) end end)
    hover(b, function(self)
      local k = rawget(self, "key")
      if not k then return nil end
      local n, c = nameOf(k)
      return HPI.BoardColorName(n, c)
    end, function(self)
      local w = HPI.Safe and HPI.Safe(self.when.GetText, self.when)
      return { (type(w) == "string" and w ~= "") and ("Grouped with you " .. (w == "now" and "now" or w)) or
        "Grouped with you lately" }
    end, nil, { hint = "Click to see your history with them", brighten = b.name })
    b:Hide()
    pg.recent[i] = b
  end
  pg.recentEmpty = fs(pg, "GameFontDisableSmall")
  pg.recentEmpty:SetPoint("TOPLEFT", pg, "TOPLEFT", 14, VV.RECENT_TOP - 4)
  pg.recentEmpty:SetWidth(VV.LEFT_W - 16)
  pcall(pg.recentEmpty.SetWordWrap, pg.recentEmpty, true)
  pg.recentEmpty:SetText("Players you group with show here.")
  pg.rateChip = chip(pg, "Rate your last group", 160, 22, function() HPI.RateShow(true) end)
  pg.rateChip:SetPoint("TOPLEFT", pg, "TOPLEFT", 14, -486)
  hover(pg.rateChip, "Rate your last group", { "Give each player of your last run 1 to 5 stars." }, nil,
    { hint = "Click to rate them" })
  local div = solid(pg:CreateTexture(nil, "ARTWORK"), B.LINE)
  div:SetPoint("TOPLEFT", pg, "TOPLEFT", VV.DIV_X, -36)
  div:SetSize(1, 474)
   
  local v = CreateFrame("Frame", nil, pg)
  v:SetPoint("TOPLEFT", pg, "TOPLEFT", VV.X, VV.Y)
  v:SetSize(VV.W, 476)
  pg.view = v
  v.name = fs(v, "GameFontNormalLarge")
  v.name:SetPoint("TOPLEFT", v, "TOPLEFT", 4, -6)
  v.sub = fs(v, "GameFontHighlightSmall")
  v.sub:SetPoint("TOPLEFT", v, "TOPLEFT", 4, -28)
  v.sub:SetTextColor(0.8, 0.8, 0.82)
  v.stars = fs(v, "GameFontNormal", "RIGHT")
  v.stars:SetPoint("TOPRIGHT", v, "TOPRIGHT", -8, -8)
  v.starIcon = v:CreateTexture(nil, "ARTWORK")
  v.starIcon:SetSize(16, 16)
  v.starIcon:SetTexture(HPI.STAR_TEX)
  v.starIcon:SetPoint("TOPRIGHT", v, "TOPRIGHT", -8, -26)
  v.starNote = fs(v, "GameFontDisableSmall", "RIGHT")
  v.starNote:SetPoint("TOPRIGHT", v, "TOPRIGHT", -28, -28)
  v.histHead = fs(v, "GameFontNormalSmall")
  v.histHead:SetPoint("TOPLEFT", v, "TOPLEFT", 4, -52)
  v.histHead:SetText("Your history")
  v.hist = {}
  for i = 1, VV.HIST do
    local t = fs(v, "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT", v, "TOPLEFT", 10, VV.HIST_TOP - (i - 1) * VV.LINE_H)
    t:SetWidth(VV.W - 20)
    v.hist[i] = t
  end
  v.runsHead = fs(v, "GameFontNormalSmall")
  v.runsHead:SetPoint("TOPLEFT", v, "TOPLEFT", 4, VV.RUNS_TOP + 18)
  v.runsHead:SetText("Recent runs")
  v.runs = {}
  v.runBtn = {}  
  for i = 1, VV.RUNS do
    local t = fs(v, "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT", v, "TOPLEFT", 10, VV.RUNS_TOP - (i - 1) * VV.LINE_H)
    t:SetWidth(VV.W - 20)
    v.runs[i] = t
    local b = CreateFrame("Button", nil, v)
    b:SetPoint("TOPLEFT", v, "TOPLEFT", 6, VV.RUNS_TOP - (i - 1) * VV.LINE_H + 1)
    b:SetSize(VV.W - 16, VV.LINE_H)
    b.id = false
    b:SetScript("OnClick", function(self) if self.id and HPI.RunOpen then HPI.RunOpen(self.id) end end)
    hover(b, "A run together", function() local tx = HPI.Safe and HPI.Safe(v.runs[i].GetText, v.runs[i]); return { type(tx) == "string" and tx or "" } end, nil,
      { hint = "Click to open the run, pull by pull", brighten = t })
    b:Hide()
    v.runBtn[i] = b
  end
   
  local art = HPI.ThumbArt()
  local function thumb(dir, x, rating)
    local b = chip(v, nil, VV.THUMB, VV.THUMB, function()
      if S.key and HPI.db.players[S.key] then
         
        local cur = HPI.db.players[S.key].rating
        if cur == rating then HPI.SetRating(S.key, nil) else HPI.SetRating(S.key, rating) end
        HPI.VetRefresh()
      end
    end)
    b.dir = dir
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.icon:SetSize(VV.THUMB - 4, VV.THUMB - 4)
    HPI.ThumbPaint(b.icon, art, dir)
    b:SetPoint("TOPLEFT", v, "TOPLEFT", x, VV.CHIPS_Y)
    HPI.ThumbPicked(b, false)
    return b
  end
  v.up = thumb("up", 4, "good")
  v.down = thumb("down", 4 + VV.THUMB + 6, "bad")
  v.card = chip(v, "Open card", 80, 20, function() if S.key and HPI.SheetOpen then pcall(HPI.SheetOpen, S.key) end end)
  v.card:SetPoint("TOPLEFT", v, "TOPLEFT", 4 + 2 * (VV.THUMB + 6) + 6, VV.CHIPS_Y - 3)
   
  v.revHead = fs(v, "GameFontNormalSmall")
  v.revHead:SetPoint("TOPLEFT", v, "TOPLEFT", 4, VV.REVIEW_Y - 4)
  v.revHead:SetText("Your review")
  v.revStars = {}
  S.revPick = nil
  for i = 1, 5 do
    local b = CreateFrame("Button", nil, v)
    b:SetSize(VV.REVIEW_STAR, VV.REVIEW_STAR)
    b:SetPoint("TOPLEFT", v, "TOPLEFT", VV.REVIEW_STARS_X + (i - 1) * (VV.REVIEW_STAR + 2), VV.REVIEW_Y)
    b.n = i
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints(b)
    b.tex:SetTexture(HPI.STAR_TEX)
    b:SetScript("OnClick", function(self)
      if S.revPick == self.n then S.revPick = nil else S.revPick = self.n end  
      HPI.VetReviewStarsPaint()
    end)
    hover(b, i .. (i == 1 and " star" or " stars"), { "Your stars for this player. Save keeps them." }, nil,
      { hint = "Click to pick, again to clear" })
    v.revStars[i] = b
  end
  local box = CreateFrame("EditBox", nil, v, "InputBoxTemplate")
  box:SetSize(VV.REVIEW_BOX_W, 20)
  box:SetPoint("TOPLEFT", v, "TOPLEFT", VV.REVIEW_BOX_X, VV.REVIEW_Y + 1)
  box:SetAutoFocus(false)
  box:SetMaxLetters(HPI.REVIEW_CHARS or 200)
  box.hint = fs(box, "GameFontDisableSmall")
  box.hint:SetPoint("LEFT", box, "LEFT", 2, 0)
  box.hint:SetText("A few words (your own)")
  box:SetScript("OnTextChanged", function(self) HPI.UIShowIf(self.hint, (self:GetText() or "") == "" and not self:HasFocus()) end)
  box:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
  box:SetScript("OnEditFocusLost", function(self) HPI.UIShowIf(self.hint, (self:GetText() or "") == "") end)
  box:SetScript("OnEnterPressed", function(self) HPI.VetReviewSave(); self:ClearFocus() end)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  v.revBox = box
  hover(box, "Your review", { "Your own words about this player. Enter or Save keeps them." }, nil,
    { hint = "Click to type" })
  v.revSave = chip(v, "Save", 46, 20, function() HPI.VetReviewSave() end)
  v.revSave:SetPoint("TOPLEFT", v, "TOPLEFT", VV.REVIEW_BOX_X + VV.REVIEW_BOX_W + 6, VV.REVIEW_Y + 1)
  hover(v.revSave, "Save review", { "Keeps your stars and words. They show on their card and hover box." }, nil,
    { hint = "Click to save" })
  v.revClear = chip(v, "Clear", 46, 20, function() HPI.VetReviewClear() end)
  v.revClear:SetPoint("TOPLEFT", v, "TOPLEFT", VV.REVIEW_BOX_X + VV.REVIEW_BOX_W + 56, VV.REVIEW_Y + 1)
  hover(v.revClear, "Clear review", { "Takes your review of this player away." }, nil, { hint = "Click to clear" })
  v.revNote = fs(v, "GameFontDisableSmall")
  v.revNote:SetPoint("TOPLEFT", v, "TOPLEFT", 4, VV.REVIEW_NOTE_Y)
  v.revNote:SetWidth(VV.W - 12)
  hover(v.up, "Thumbs up", { "Marks them as a good player. It shows on their card and the hover box." }, nil,
    { hint = "Click to set it, again to clear it" })
  hover(v.down, "Thumbs down", { "Marks them as a player to avoid. It shows on their card and the hover box." }, nil,
    { hint = "Click to set it, again to clear it" })
  hover(v.card, "Open card", { "Shows their gear, score and notes." }, nil, { hint = "Click to open their card" })
  local line = solid(v:CreateTexture(nil, "ARTWORK"), B.LINE)
  line:SetPoint("TOPLEFT", v, "TOPLEFT", 0, VV.HEARD_HEAD + 6)
  line:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, VV.HEARD_HEAD + 6)
  line:SetHeight(1)
  v.heardHead = fs(v, "GameFontNormalSmall")
  v.heardHead:SetPoint("TOPLEFT", v, "TOPLEFT", 4, VV.HEARD_HEAD)
  v.heardHead:SetText("From others with the addon")
  v.again = chip(v, "Ask again", 72, 18, function() if S.key then HPI.VetAsk(S.key, true); HPI.VetRefresh() end end)
  v.again:SetPoint("TOPRIGHT", v, "TOPRIGHT", -8, VV.HEARD_HEAD + 3)
  hover(v.again, "Ask again", { "Asks other players with the addon what they know about this player." }, nil,
    { hint = "Click to ask" })
  v.heard = fs(v, "GameFontHighlightSmall")
  v.heard:SetPoint("TOPLEFT", v, "TOPLEFT", 10, VV.HEARD_TOP)
  v.heard:SetWidth(VV.W - 20)
  v.answers = {}
  for i = 1, VV.ANSWERS do
    local t = fs(v, "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT", v, "TOPLEFT", 10, VV.HEARD_TOP - 18 - (i - 1) * VV.ANSWER_H)
    t:SetWidth(VV.W - 20)
    t:SetTextColor(0.62, 0.8, 1)
    v.answers[i] = t
  end
  v.foot = fs(v, "GameFontDisableSmall")
  v.foot:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 4, 4)
  v.foot:SetText("Answers are what others say. They never change your numbers.")
  pg.empty = fs(pg, "GameFontHighlight", "CENTER")
  pg.empty:SetPoint("TOPLEFT", pg, "TOPLEFT", VV.X, -230)
  pg.empty:SetWidth(VV.W)
  pg.empty:SetTextColor(0.6, 0.6, 0.62)
  pg.empty:SetText("Pick a player on the left, or type a name.")
  pg.rate = HPI.RatePanelBuild(pg)
   
  local rp = pg.rate
  for _, r in ipairs(type(rp) == "table" and rawget(rp, "rowFrames") or {}) do
    local function who()
      local k = rawget(r, "key")
      if not k then return "" end
      local n, c = nameOf(k)
      return HPI.BoardColorName(n, c)
    end
    for _, st in ipairs(rawget(r, "stars") or {}) do
      local n = st.n
      hover(st, n .. (n == 1 and " star" or " stars"), function() return { who() } end, nil,
        { hint = "Click to give " .. n .. (n == 1 and " star" or " stars") })
    end
    if rawget(r, "skip") then hover(r.skip, "Skip", function() return { who(), "No stars for them this run." } end, nil,
      { hint = "Click to skip them" }) end
  end
  if type(rp) == "table" and rawget(rp, "done") then
    hover(rp.done, "Done", { "Finishes rating this group. Each star you gave is already saved." }, nil, { hint = "Click to finish" })
  end
  pg.picked = picked
end

local function paint(pg)
  if not pg or not pg.view then return end
  local db = HPI.db
  local now = HPI.Now()
  local rows = recentRows()
  for i, b in ipairs(pg.recent) do
    local r = rows[i]
    if r then
      b.key = r.key
      b.name:SetText(HPI.BoardColorName(HPI.FitText(r.full, 22), r.class))
      b.when:SetText(r.now and "now" or (num(r.last) and HPI.AgoWords(now - r.last) or ""))
      HPI.UIShowIf(b.pick, r.key == S.key)
      b:Show()
    else b.key = false; b:Hide() end
  end
  HPI.UIShowIf(pg.recentEmpty, #rows == 0)
  pg.recentEmpty:SetText(S.filter ~= "" and "No one you grouped with matches. Press Enter to look the name up." or
    "Players you group with show here.")
  HPI.UIShowIf(pg.rateChip, HPI.RatePending() ~= nil and not HPI.vetRateMode)
  local rateMode = HPI.vetRateMode == true and HPI.RatePending() ~= nil
  if HPI.vetRateMode and not rateMode then HPI.vetRateMode = false end
  HPI.UIShowIf(pg.rate, rateMode)
  if rateMode then HPI.RatePanelPaint(pg.rate) end
  local v = pg.view
  if rateMode or not S.key then
    v:Hide()
    HPI.UIShowIf(pg.empty, not rateMode)
    return
  end
  pg.empty:Hide()
  v:Show()
  local p = db.players[S.key]
  local name, class = nameOf(S.key)
  v.name:SetText(HPI.BoardColorName(name, class))
  local sub = {}
  if type(p) == "table" then
    if num(p.level) then sub[#sub + 1] = "Level " .. p.level .. " " .. HPI.ClassText(p.class) else sub[#sub + 1] = HPI.ClassText(p.class) end
    if p.guild then sub[#sub + 1] = "<" .. p.guild .. ">" end
  elseif class then sub[1] = HPI.ClassText(class) end
  v.sub:SetText(table.concat(sub, "  "))
  local s = HPI.Stars(db, S.key, now)
  if s then
    v.stars:SetText(hex(string.format("%.1f", math.floor(s.avg * 10 + 0.5) / 10), "ffd100") .. hex(" stars", "e8e8e8"))
    v.starNote:SetText(s.runs .. (s.runs == 1 and " run" or " runs") .. (s.few and ", few ratings" or ""))
    v.starIcon:Show()
  else
    v.stars:SetText(hex("No stars yet", "8a8a90")); v.starNote:SetText(""); v.starIcon:Hide()
  end
  local hist = HPI.VetHistory(db, S.key, now)
  for i, t in ipairs(v.hist) do t:SetText(hist[i] or "") end
  local shown = 0
  if HPI.RunsPlayerLines then
     
    local lines = HPI.RunsPlayerLines(db, S.key, VV.RUNS)
    for i, t in ipairs(v.runs) do
      local l = lines[i]
      t:SetText(l and l.text or "")
      if l then shown = shown + 1 end
      local btn = v.runBtn[i]
      btn.id = l and l.id or false
      HPI.UIShowIf(btn, btn.id ~= false)
    end
  else
    local b = db.groups and db.groups.by[S.key]
    local ids = type(b) == "table" and type(b.runs) == "table" and b.runs or {}
    for i, t in ipairs(v.runs) do
      local run = ids[i] and db.groups.runs[ids[i]]
      if run then shown = shown + 1; t:SetText(HPI.GroupRunLine(run, S.key)) else t:SetText("") end
    end
  end
  HPI.UIShowIf(v.runsHead, shown > 0)
  local has = type(p) == "table"
  HPI.UIShowIf(v.up, has); HPI.UIShowIf(v.down, has); HPI.UIShowIf(v.card, has)
  if has then HPI.ThumbPicked(v.up, p.rating == "good"); HPI.ThumbPicked(v.down, p.rating == "bad") end
  HPI.VetReviewPaint(v)  
  local st = HPI.VetState()
  v.heard:SetText(st.heard or "")
   
  for i, t in ipairs(v.answers) do
    local line = st.answers[i] or ""
    local a, by = line:match("^(.-)( %- said by .+)$")
    if a and #line > VV.ANSWER_CHARS then line = HPI.FitText(a, math.max(20, VV.ANSWER_CHARS - #by)) .. by end
    t:SetText(line)
  end
end

 
local function reviewView() return page and rawget(page, "view") end
function HPI.VetReviewStarsPaint()
  local v = reviewView()
  if not v or not v.revStars then return end
  for i, b in ipairs(v.revStars) do
    local on = S.revPick ~= nil and i <= S.revPick
    pcall(b.tex.SetDesaturated, b.tex, not on)
    b.tex:SetAlpha(on and 1 or 0.35)
  end
end
 
function HPI.VetReviewPaint(v)
  if not v or not v.revBox then return end
  local R = S.key and HPI.ReviewGet(HPI.db, S.key) or nil
  if S.revKey ~= S.key then
    S.revKey = S.key
    S.revPick = R and R.s or nil
    if not v.revBox:HasFocus() then v.revBox:SetText(R and R.text or "") end
  end
  HPI.VetReviewStarsPaint()
  HPI.UIShowIf(v.revClear, R ~= nil)
  if R then v.revNote:SetText("Saved " .. HPI.ReviewText({ t = R.t, e = R.e }) .. ". It shows on their card and hover box.")
  else v.revNote:SetText("Pick stars, add a few words, then Save. Any time, no run needed.") end
end
 
function HPI.VetReviewSave()
  local v = reviewView()
  if not S.key then return false, "no player" end
  local text = v and v.revBox and v.revBox:GetText() or ""
  local ok, why = HPI.ReviewSet(HPI.db, S.key, S.revPick, text, HPI.Now())
  if ok then
    S.revKey = nil  
    if HPI.RefreshCard then pcall(HPI.RefreshCard) end
    HPI.VetRefresh()
  elseif v and v.revNote then v.revNote:SetText("Not saved: " .. tostring(why) .. ".") end
  return ok, why
end
function HPI.VetReviewClear()
  if not S.key then return false end
  local v = reviewView()
  HPI.ReviewSet(HPI.db, S.key, nil, "", HPI.Now())
  S.revPick = nil
  if v and v.revBox then v.revBox:SetText("") end
  S.revKey = nil
  if HPI.RefreshCard then pcall(HPI.RefreshCard) end
  HPI.VetRefresh()
  return true
end

function HPI.VetRefresh()
  if page and HPI.WindowShown() and HPI.WindowCurrentTab() == "vet" then paint(page) end
end

HPI.WindowAddTab("vet", build, function(pg) paint(pg) end, { label = "Vet", order = 35 })

 
local function keyFromSender(sender)
  if sender:find("-", 1, true) then S.forms.dash = S.forms.dash + 1; return sender end
  local first, rest = sender:match("^(%S+)%s+(.+)$")
  if first then S.forms.space = S.forms.space + 1; return first .. "-" .. rest end
  S.forms.bare = S.forms.bare + 1
  return HPI.Key(sender, HPI.RealRealm())
end

local function wantsGroup(text)
  local t = " " .. text:lower() .. " "
  return t:find("%Wlf[gm]%W") ~= nil or t:find("%Wlf%dm%W") ~= nil
end

 
function HPI.VetOnChat(kind, text, sender, ...)
  local db = HPI.db
  if not db or db.settings.vetOffer == false then return end
  if num(S.offerAt) and HPI.Clock() - S.offerAt < 60 then return end  
  if not calm() then return end
  text, sender = HPI.Plain(text, "string"), HPI.Plain(sender, "string")
  if not text or not sender or sender == "" then return end
  if kind ~= "whisper" and not wantsGroup(text) then return end
  local guid = HPI.Plain(select(10, ...), "string")
  if guid and guid == HPI.PlayerGUID() then return end
  local own = HPI.OwnKeys and HPI.OwnKeys() or {}
  for _, k in ipairs(own) do if k == sender then return end end
  if own.raw and own.raw == sender then return end
  local now = HPI.Clock()
  if num(S.offerAt) and now - S.offerAt < 60 then return end
  local key = keyFromSender(sender)
  if not key then return end
  S.offerAt = now
  HPI.Probe("chatSenderForm", string.format("dash %d, space %d, bare %d", S.forms.dash, S.forms.space, S.forms.bare), true)
  local shown = HPI.SenderName(sender) or sender
  HPI.Print("Vet " .. shown .. ": |cffffd100|Haddon:ChaseScore:vet:" .. key .. "|h[Vet]|h|r")
end

local lastLink, lastLinkAt
local function onLink(link)
  if type(link) ~= "string" or HPI.IsSecret(link) then return end
  local what = link:match("^addon:ChaseScore:(.+)$")
  if not what then return end
  local now = HPI.Clock()
  if lastLink == link and num(lastLinkAt) and now - lastLinkAt < 0.3 then return end  
  lastLink, lastLinkAt = link, now
  HPI.Probe("linkClick", "yes", true)
  if what == "rate" then HPI.RateShow(true)
  else
    local key = what:match("^vet:(.+)$")
    if key then HPI.VetOpen(key) end
  end
end
HPI.VetOnLink = onLink

local MENU_TAGS = { "MENU_UNIT_FRIEND", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_PLAYER",
  "MENU_UNIT_COMMUNITIES_GUILD_MEMBER" }
local reg = { link = false, hook = false, menu = false }

local function menuEntry(_, root, ctx)
  if type(root) ~= "table" or type(ctx) ~= "table" then return end
  local name = HPI.Plain(ctx.name, "string")
  if not name or name == "" then return end
  local server = HPI.Plain(ctx.server, "string")
  local text = (server and server ~= "") and (name .. "-" .. server) or name
  pcall(root.CreateDivider, root)
  pcall(root.CreateButton, root, "Vet player", function()
    local key = HPI.VetKeyFromText(text) or (server and server ~= "" and text) or keyFromSender(name)
    HPI.VetOpen(key)
  end)
end

 
function HPI.VetInit()
  if HPI.NetOnAsk then pcall(HPI.NetOnAsk, HPI.VetAnswerFor) end
  local ER = HPI.Global("EventRegistry")
  if not reg.link and type(ER) == "table" and type(ER.RegisterCallback) == "function" then
    reg.link = pcall(ER.RegisterCallback, ER, "SetItemRef", function(_, link) onLink(link) end, HPI)
  end
  if not reg.hook and type(HPI.Global("SetItemRef")) == "function" and type(hooksecurefunc) == "function" then
    reg.hook = pcall(hooksecurefunc, "SetItemRef", function(link) onLink(link) end)
  end
  if HPI.db then HPI.Probe("linkClick", (reg.link or reg.hook) and (HPI.db.probes.linkClick == "yes" and "yes" or "set") or "no", true) end
  local M = HPI.Global("Menu")
  if not reg.menu and type(M) == "table" and type(M.ModifyMenu) == "function" then
    local n = 0
    for _, tag in ipairs(MENU_TAGS) do if pcall(M.ModifyMenu, tag, menuEntry) then n = n + 1 end end
    reg.menu = n > 0
  end
  if HPI.db then HPI.Probe("vetMenu", reg.menu and "yes" or "no", true) end
end

 
function HPI.VetGroupFinderHook() return false end

 
function HPI.VetSlash(rest)
  rest = type(rest) == "string" and rest:gsub("^%s+", ""):gsub("%s+$", "") or ""
  local low = rest:lower()
  if low == "on" or low == "off" then
    HPI.SetSetting("vetAsk", low); HPI.SetSetting("vetAnswer", low)
    HPI.Print(low == "on" and "Asking others about a player, and answering them: on." or
      "Asking others about a player, and answering them: off.")
    return
  end
  local o = low:match("^offer%s+(%a+)$")
  if o == "on" or o == "off" then
    HPI.SetSetting("vetOffer", o)
    HPI.Print(o == "on" and "The Vet line on lfg chat and whispers: on." or "The Vet line on lfg chat and whispers: off.")
    return
  end
  if rest == "" then
    local key = HPI.CurrentKey and HPI.CurrentKey()
    HPI.VetOpen(key)
    return
  end
  local key, why = HPI.VetKeyFromText(rest)
  if not key then HPI.Print("/pi vet: " .. tostring(why)); return end
  HPI.VetOpen(key)
end
