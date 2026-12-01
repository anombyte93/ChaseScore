 
 
 
 
 
 
 
local ADDON, HPI = ...

local R = { W = 512, H = 344, X = 258, Y = -36, ROWS = 10, ROW_H = 24, ROW_TOP = 78, STAR = 16, STAR_GAP = 18,
  COL_NAME = 12, COL_ROLE = 196, COL_NUMS = 262, COL_STARS = 378, COL_SKIP = 474 }
HPI.RATE = R
local ROLE = { t = "Tank", h = "Healer", d = "Damage" }
HPI.RATE_ROLE = ROLE
HPI.STAR_TEX = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"

local function num(v) return type(v) == "number" and v == v end
local function calm()
  return HPI.CanCompute() and HPI.Safe(UnitAffectingCombat, "player") ~= true
end
local function rate()
  local G = HPI.db and HPI.db.groups
  local r = G and G.rate
  if type(r) ~= "table" or r.finished then return nil end
  if num(r.t) and HPI.Now() - r.t > (HPI.GROUPS and HPI.GROUPS.OFFER_FOR or 3600) * 6 then return nil end
  if not (HPI.RunView and HPI.RunView(HPI.db, r.id)) then return nil end
  return r
end
HPI.RatePending = rate

 
function HPI.RateRows(db, id)
  local run = HPI.RunView and HPI.RunView(db, id)
  local out = {}
  if not run then return out, nil end
  local me = HPI.GroupSelfKey and HPI.GroupSelfKey()
  for key, m in pairs(run.m or {}) do
    if key ~= me then
      local st = HPI.RunMemberStats(run.fights, key)
      local nums
      if st.fights > 0 then
        local main = st.role == "h" and (HPI.Thousands(math.floor(st.hps + 0.5)) .. " hps") or
          (HPI.Thousands(math.floor(st.dps + 0.5)) .. " dps")
        nums = main .. ", " .. st.deaths .. (st.deaths == 1 and " death" or " deaths")
      else nums = "no fights read" end
       
      local logNums = HPI.RunsStarNums and HPI.RunsStarNums(db, run.id, key)
      if logNums then nums = logNums end
      local role = m.role or st.role
      out[#out + 1] = { key = key, name = HPI.FullName({ name = m.name or key, sur = m.sur }) or key, class = m.class,
        role = role, roleWord = ROLE[role] or "", nums = nums, vote = HPI.VoteGet(db, run.id, key) }
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out, run
end

 
function HPI.RateSubText(run)
  if type(run) ~= "table" then return "" end
  local o = run.outcome or (run.live and "in progress") or "ended"
  return tostring(run.inst or "?") .. ", " .. o .. ". " .. HPI.DayText(run.t0) .. "."
end

 
function HPI.RateOffer(id)
  local G = HPI.db and HPI.db.groups
  if not G or id == nil then return end
  if type(G.rate) ~= "table" or G.rate.id ~= id then G.rate = { id = id, t = HPI.Now() } end
  HPI.RateNudge()
end

function HPI.RateNudge()
  local r = rate()
  if not r then return end
  if not calm() then r.wait = true; return end
  r.wait = nil
  if HPI.WindowShown and HPI.WindowShown() then HPI.RateShow(false); return end
  if r.told then return end
  r.told = true
  local run = HPI.RunView(HPI.db, r.id)
  HPI.Print("Rate your group from " .. tostring(run and run.inst or "your run") ..
    ": |cffffd100|Haddon:ChaseScore:rate|h[Rate]|h|r")  
end

function HPI.RateAfterCombat()
  local r = rate()
  if r and r.wait then HPI.After(1, HPI.RateNudge) end
end

 
function HPI.RateShow(loud)
  if not calm() then if loud then HPI.Print("Not while fighting.") end; return false end
  if not rate() then if loud then HPI.Print("No group to rate yet.") end; return false end
  if not HPI.WindowShow then return false end
  HPI.vetRateMode = true
  HPI.WindowShow("vet")
  if HPI.VetRefresh then pcall(HPI.VetRefresh) end
  return true
end

function HPI.RateDone()
  local G = HPI.db and HPI.db.groups
  if G and type(G.rate) == "table" then G.rate.finished = true end
  HPI.vetRateMode = false
  if HPI.VetRefresh then pcall(HPI.VetRefresh) end
end

 
local function paintStar(b, lit)
  b.icon.lit = lit
  pcall(b.icon.SetDesaturated, b.icon, not lit)
  if lit then pcall(b.icon.SetVertexColor, b.icon, 1, 0.82, 0.2); b.icon:SetAlpha(1)
  else pcall(b.icon.SetVertexColor, b.icon, 0.55, 0.55, 0.58); b.icon:SetAlpha(0.35) end
end

function HPI.RatePanelBuild(page)
  local chip, solid, fs = HPI.UIChip, HPI.UISolid, HPI.UIText
  local B = HPI.BOARD
  local p = CreateFrame("Frame", nil, page)
  p.pi7rate = true
  p:SetPoint("TOPLEFT", page, "TOPLEFT", R.X, R.Y)
  p:SetSize(R.W, R.H)
  p.bg = solid(p:CreateTexture(nil, "BACKGROUND"), { 0.075, 0.062, 0.042, 0.98 })
  p.bg:SetAllPoints(p)
  p.edge = solid(p:CreateTexture(nil, "BORDER"), B.LINE)
  p.edge:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
  p.edge:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, 0)
  p.edge:SetHeight(2)
  p.title = fs(p, "GameFontNormalLarge")
  p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -12)
  p.title:SetText("|cffffd100Rate your group|r")
  p.sub = fs(p, "GameFontHighlightSmall")
  p.sub:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -34)
  p.sub:SetTextColor(0.75, 0.75, 0.78)
  p.heads = {}
  for _, h in ipairs({ { "Name", R.COL_NAME }, { "Role", R.COL_ROLE }, { "In this run", R.COL_NUMS }, { "Stars", R.COL_STARS } }) do
    local t = fs(p, "GameFontNormalSmall")
    t:SetPoint("TOPLEFT", p, "TOPLEFT", h[2], -58)
    t:SetText(h[1])
    p.heads[#p.heads + 1] = t
  end
  local line = solid(p:CreateTexture(nil, "ARTWORK"), B.LINE)
  line:SetPoint("TOPLEFT", p, "TOPLEFT", 8, -72)
  line:SetPoint("TOPRIGHT", p, "TOPRIGHT", -8, -72)
  line:SetHeight(1)
  p.rowFrames = {}
  for i = 1, R.ROWS do
    local r = CreateFrame("Frame", nil, p)
    r:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -R.ROW_TOP - (i - 1) * R.ROW_H)
    r:SetSize(R.W, R.ROW_H)
    r.stripe = solid(r:CreateTexture(nil, "BACKGROUND"), B.STRIPE)
    r.stripe:SetAllPoints(r)
    if i % 2 == 1 then r.stripe:Hide() end
    r.name = fs(r, "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r, "LEFT", R.COL_NAME, 0)
    r.name:SetWidth(178)
    r.role = fs(r, "GameFontHighlightSmall")
    r.role:SetPoint("LEFT", r, "LEFT", R.COL_ROLE, 0)
    r.role:SetWidth(62)
    r.nums = fs(r, "GameFontHighlightSmall")
    r.nums:SetPoint("LEFT", r, "LEFT", R.COL_NUMS, 0)
    r.nums:SetWidth(112)
    r.stars = {}
    for s = 1, 5 do
      local b = CreateFrame("Button", nil, r)
      b:SetSize(R.STAR, R.STAR)
      b:SetPoint("LEFT", r, "LEFT", R.COL_STARS + (s - 1) * R.STAR_GAP, 0)
      b.icon = b:CreateTexture(nil, "ARTWORK")
      b.icon:SetAllPoints(b)
      b.icon:SetTexture(HPI.STAR_TEX)
      b.n = s
      b:SetScript("OnClick", function(self)
        local row = self:GetParent()
        local G = HPI.db and HPI.db.groups
        local id = G and G.rate and G.rate.id
        if row and row.key and id then HPI.VoteSet(HPI.db, id, row.key, self.n, HPI.Now()); HPI.RatePanelPaint(p) end
      end)
      paintStar(b, false)
      r.stars[s] = b
    end
    r.skip = chip(r, "Skip", 34, 18, function(self)
      local row = self:GetParent()
      local G = HPI.db and HPI.db.groups
      local id = G and G.rate and G.rate.id
      if row and row.key and id then HPI.VoteSet(HPI.db, id, row.key, nil, HPI.Now()); HPI.RatePanelPaint(p) end
    end)
    r.skip:SetPoint("LEFT", r, "LEFT", R.COL_SKIP, 0)
    r.key = false
    r:Hide()
    p.rowFrames[i] = r
  end
  p.foot = fs(p, "GameFontDisableSmall")
  p.foot:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 12, 14)
  p.foot:SetText("One tap each. Skipping is fine.")
  p.done = chip(p, "Done", 60, 22, function() HPI.RateDone() end)
  p.done:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -12, 10)
  p.empty = fs(p, "GameFontHighlight", "CENTER")
  p.empty:SetPoint("TOP", p, "TOP", 0, -150)
  p.empty:SetTextColor(0.6, 0.6, 0.62)
  p.empty:SetText("No group to rate yet.")
  p.empty:Hide()
  p:Hide()
  return p
end

function HPI.RatePanelPaint(p)
  if not p then return end
  local r = rate()
  local rows, run = HPI.RateRows(HPI.db, r and r.id)
  p.sub:SetText(HPI.RateSubText(run))
  for i, f in ipairs(p.rowFrames) do
    local row = rows[i]
    if row then
      f.key = row.key
      f.name:SetText(HPI.BoardColorName(HPI.FitText and HPI.FitText(row.name, 26) or row.name, row.class))
      f.role:SetText(row.roleWord)
      f.nums:SetText(row.nums)
      for s = 1, 5 do paintStar(f.stars[s], row.vote ~= nil and s <= row.vote) end
      HPI.UIPicked(f.skip, false)
      f:Show()
    else
      f.key = false
      f:Hide()
    end
  end
  if #rows == 0 then p.empty:Show() else p.empty:Hide() end
end
