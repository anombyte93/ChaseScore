











local ADDON, HPI = ...

if not HPI.IsForever() then return end

local WIDTH, HEIGHT = 400, 420
local panel

local function inCombat()
  if HPI.Safe(InCombatLockdown) ~= false then return true end
  if HPI.Safe(UnitAffectingCombat, "player") ~= false then return true end
  return false
end









local function ownTalents()
  if HPI.OwnTalents then
    local ok, t = pcall(HPI.OwnTalents)
    if ok and type(t) == "table" and type(t.points) == "table" and (t.spent or 0) > 0 then return t end
  end
  if type(GetNumTalentTabs) ~= "function" or type(GetTalentTabInfo) ~= "function" then return nil end
  if HPI.Safe(GetNumTalentTabs) ~= 3 then return nil end
  local pts, deep, cap = {}, {}, {}
  for i = 1, 3 do
    local a, _, c, _, e = HPI.Safe(GetTalentTabInfo, i)
    local p = type(a) == "number" and e or c
    if type(p) ~= "number" or HPI.IsSecret(p) then return nil end
    pts[i] = p
    deep[i] = p > 0 and math.min(7, math.floor(p / 5) + 1) or 0
    cap[i] = p >= 31
  end
  return { points = pts, spent = pts[1] + pts[2] + pts[3], deepest = deep, capstone = cap, approx = true }
end


local recCache, recAt
function HPI.OwnRecord(force)
  local now = HPI.Clock()
  if not force and recAt and now - recAt < 10 and recCache then return recCache end
  recAt = now
  local items, present = {}, {}
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do
    local id = HPI.Safe(GetInventoryItemID, "player", slot)
    if type(id) == "number" and id > 0 then
      present[slot] = true
      local link = HPI.Safe(GetInventoryItemLink, "player", slot)
      if type(link) == "string" then
        local it = HPI.ReadItem(link, slot)
        if it then items[slot] = it end
      end
    end
  end
  local _, class = HPI.Safe(UnitClass, "player")
  local level = HPI.Plain(HPI.Safe(UnitLevel, "player"), "number")
  local okn, myName, mySecond = pcall(UnitName, "player")
  local mySur = okn and HPI.NameParts and select(2, HPI.NameParts(HPI.Plain(myName, "string"), HPI.Plain(mySecond, "string"))) or nil
  local rec = { name = HPI.Plain(HPI.Safe(UnitName, "player"), "string"), sur = mySur,
    key = HPI.OwnKey and HPI.OwnKey() or nil, own = true,
    realm = HPI.Plain(HPI.Safe(GetNormalizedRealmName), "string"), class = HPI.Plain(class, "string"), level = level,
    inspect = { t = HPI.Now(), level = level, items = items, present = present, empty = {}, talents = ownTalents() } }
  recCache = rec
  return rec
end

local ownCache, ownAt
function HPI.OwnPoints(force)
  local now = HPI.Clock()
  if not force and ownAt and now - ownAt < 10 then return ownCache end
  ownAt = now
  local rec = HPI.OwnRecord(force)
  local ok, res = pcall(HPI.Points, rec, { now = HPI.Now(), wcl = HPI.WCLFor(rec) })
  ownCache = ok and res or nil
  return ownCache
end


local cardCache, cardAt
function HPI.OwnWornCard()
  local own, rec = HPI.OwnCard(), recCache
  if type(own) ~= "table" or not own.spec or type(rec) ~= "table" or type(rec.inspect) ~= "table" or not HPI.CanCompute() then return nil end
  local insp = {}
  for f, v in pairs(rec.inspect) do insp[f] = v end
  insp.empty = {}
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do if not insp.present[slot] then insp.empty[slot] = true end end
  local ok, card = pcall(HPI.BuildCard, { class = rec.class, level = rec.level, inspect = insp,
    verdict = { spec = own.spec, specGuessed = own.guessed == true } }, HPI.ReadRawStats, HPI.EnchantCounted())
  if not ok or type(card) ~= "table" or card.partial then return nil end
  return card, rec
end
function HPI.OwnCard(force)
  local now = HPI.Clock()
  if not force and cardAt and now - cardAt < 10 and cardCache then return cardCache end
  if not HPI.CanCompute() then return cardCache end
  cardAt = now
  local rec = HPI.OwnRecord(force)
  if type(rec) ~= "table" or not rec.class then return cardCache end

  local insp = {}
  for k, v in pairs(rec.inspect) do insp[k] = v end
  insp.empty = {}
  for _, slot in ipairs(HPI.Rules.READ_SLOTS) do if not insp.present[slot] then insp.empty[slot] = true end end
  local r = { class = rec.class, level = rec.level, inspect = insp, key = rec.key, own = true }
  local okv, v = pcall(HPI.Score, r, HPI.Rubric, HPI.Now())
  r.verdict = okv and v or nil

  local pts = type(insp.talents) == "table" and insp.talents.points
  if type(r.verdict) == "table" and type(pts) == "table" and (insp.talents.spent or 0) > 0 and
    (not r.verdict.spec or r.verdict.specGuessed) then
    local row = HPI.Rubric and HPI.Rubric.classes and HPI.Rubric.classes[rec.class]
    local top, main = -1, nil
    for i = 1, 3 do if type(pts[i]) == "number" and pts[i] > top then top, main = pts[i], i end end
    local name = row and row.tree_order and main and row.tree_order[main]
    if name then r.verdict.spec, r.verdict.specGuessed = name, false end
  end

  local okch, chosen = pcall(function() return HPI.OwnSpecChosen and HPI.OwnSpecChosen(rec.class) end)
  chosen = okch and type(chosen) == "string" and chosen or nil
  if chosen then
    if type(r.verdict) ~= "table" then r.verdict = {} end
    r.verdict.spec, r.verdict.specGuessed = chosen, false
  end
  local okc, card = pcall(HPI.BuildCard, r, HPI.ReadRawStats, HPI.EnchantCounted())
  if okc and card then
    card.specSet = chosen and true or nil
    pcall(HPI.OwnLogNote, card, insp)
    cardCache = card
  end
  return cardCache
end





HPI.OWNLOG_MAX = 200
local ownLast
local function wornKeys(insp)
  local out = {}
  for slot, it in pairs(type(insp) == "table" and type(insp.items) == "table" and insp.items or {}) do
    if type(it) == "table" then
      local body = type(it.link) == "string" and (it.link:match("|H(item:[^|]+)|h") or it.link) or tostring(it.id or "")
      out[slot] = body:match("^item:([%-%d]+:[%-%d]*)") or body
    end
  end
  return out
end
function HPI.OwnLogNote(card, insp)
  local db = HPI.db
  if type(db) ~= "table" or type(card) ~= "table" or type(card.points) ~= "number" then return end
  local raw = HPI.ScoreRaw(card)
  local worn = wornKeys(insp)
  if ownLast and ownLast.points == raw and ownLast.spec == card.spec then ownLast.worn = worn; return end
  local changed = {}
  if ownLast then
    for slot, k in pairs(worn) do if ownLast.worn[slot] ~= k then changed[#changed + 1] = tostring(slot) .. "=" .. k end end
    for slot in pairs(ownLast.worn) do if worn[slot] == nil then changed[#changed + 1] = tostring(slot) .. "=none" end end
    table.sort(changed)
  end
  local log = db.ownLog
  if type(log) ~= "table" then log = {}; db.ownLog = log end
  log[#log + 1] = { t = (type(time) == "function" and time()) or 0, from = ownLast and ownLast.points or nil,
    to = raw, spec = card.spec, ilvl = type(card.ilvl) == "number" and math.floor(card.ilvl * 10 + 0.5) / 10 or nil,
    partial = card.partial and true or nil, mounted = HPI.Safe and HPI.Safe(IsMounted) == true or nil,
    slots = changed[1] and table.concat(changed, " ") or nil }
  while #log > HPI.OWNLOG_MAX do table.remove(log, 1) end
  ownLast = { points = raw, spec = card.spec, worn = worn }
end


local function rowFor(unit)
  local id = HPI.Identity(unit)
  if not id or not HPI.db then return nil end
  local p = HPI.db.players[id.key]
  if not p then
    local k = HPI.KeyForGUID(id.guid)
    p = k and HPI.db.players[k]
  end
  return p, id
end
HPI.PointsRowFor = rowFor


function HPI.PointsLinesFor(p, curLevel)
  local res, why = HPI.PointsFor(p, HPI.Now(), curLevel)
  if not res then return nil, why end
  local own = HPI.OwnPoints()
  return HPI.PointsExplain(res, own and own.total), res, own
end


local GREY, GOLD, SILVER, DIM, WHITE = "9d9d9d", "ffd100", "b9bcc6", "8a8a8a", "e8e8e8"
local DOT = "\194\183"
local function num(v) return type(v) == "number" and v == v and not HPI.IsSecret(v) end
local function hexText(h, s) return "|cff" .. h .. tostring(s) .. "|r" end
local function hasItems(p)
  local items = type(p) == "table" and type(p.inspect) == "table" and p.inspect.items
  return type(items) == "table" and next(items) ~= nil
end



function HPI.InspectPanelModel(p, key, guid, now)
  if type(p) ~= "table" or not hasItems(p) then return nil end
  now = now or HPI.Now()
  local card
  if HPI.CardFor and HPI.CardOpts then
    local ok, c = pcall(HPI.CardFor, p, HPI.CardOpts())
    card = ok and type(c) == "table" and c or nil
  end
  local own = HPI.OwnCard and HPI.OwnCard() or nil
  local m = { known = false, current = {}, former = {} }
  if HPI.PortraitModel then
    local ok, mm = pcall(HPI.PortraitModel, p, key, guid, { card = card, now = now })
    if ok and type(mm) == "table" then m = mm end
  end
  local c = m.card or card

  local title
  if m.known then
    title = hexText(m.rsHex or WHITE, HPI.BRAND .. " " .. HPI.Thousands(m.rs))
    if m.ilvlText then title = title .. hexText(DIM, "  " .. DOT .. " ilvl ") .. hexText(m.ilvlHex or WHITE, m.ilvlText) end
    if type(own) == "table" and num(own.points) and own.points > 0 and own.class == c.class and own.spec == c.spec then
      title = title .. hexText("a0a0a0", "  (yours " .. HPI.Thousands(HPI.ShowCard(own)) .. ")")
    end
  elseif c and c.partial then title = hexText(GREY, HPI.BRAND .. ": still reading their gear")
  else title = hexText(GREY, HPI.BRAND .. " not known yet") end
  local rows = {}
  local function add(r) rows[#rows + 1] = r end
  local function gap() if rows[1] and rows[#rows].text ~= " " then add({ text = " " }) end end



  local function icon(t)
    if not HPI.BadgeIcon then return "" end
    local ok, s = pcall(HPI.BadgeIcon, t)
    return (ok and type(s) == "string" and s ~= "") and (s .. " ") or ""
  end
  local function compare(fn, x)
    if not HPI[fn] then return end
    local ok, r = pcall(HPI[fn], x)
    if ok and type(r) == "table" then add(r) end
  end
  if m.rankText then add({ text = m.rankText, hex = m.rankHex or WHITE }); compare("PortraitRankCompareRow", m) end
  for _, t in ipairs(m.current or {}) do
    add({ text = icon(t.id) .. "Record: " .. tostring(t.words), hex = GOLD }); compare("RecordCompareRow", t)
  end
  for _, f in ipairs(m.former or {}) do
    local ago = HPI.RecordAgoText and num(f.l) and HPI.RecordAgoText(now - f.l) or nil
    add({ text = icon({ id = f.id, former = true }) .. "Former record: " .. tostring(f.words), hex = SILVER,
      right = (type(ago) == "string" and ago ~= "") and ("lost " .. ago) or nil, rhex = DIM })
    compare("RecordCompareRow", f)
  end
  gap()

  if HPI.HeadLines then
    local ok, head = pcall(HPI.HeadLines, c, p, { own = own })
    if ok and type(head) == "table" then for _, r in ipairs(head) do add(r) end end
  end
  if c and HPI.EnchantRows then
    local ok, er = pcall(HPI.EnchantRows, c)
    if ok and type(er) == "table" and er[1] then
      gap(); add({ text = "Enchants", hex = GOLD })
      for _, r in ipairs(er) do add(r) end
    end
  end

  if key and HPI.InteractSummaryFor and HPI.InteractRows then
    local ok, ir = pcall(function() return HPI.InteractRows(HPI.InteractSummaryFor(key, now), now) end)
    if ok and type(ir) == "table" and ir[1] then gap(); for _, r in ipairs(ir) do add(r) end end
  end

  if HPI.TotalsRows then
    local ok, tr = pcall(HPI.TotalsRows, c, { own = own })
    if ok and type(tr) == "table" and tr[1] then gap(); for _, r in ipairs(tr) do add(r) end end
  end
  while rows[1] and rows[#rows].text == " " do table.remove(rows) end
  return { title = title, rows = rows, card = c, model = m }
end


local ROW_H = 14
local CONTENT_W = WIDTH - 40
local RIGHT_MAX = 190

local function inspectWindow()
  local f = InspectFrame
  if type(f) ~= "table" or HPI.IsSecret(f) then return nil end
  local ok, shown = pcall(f.IsShown, f)
  if not ok or shown ~= true then return nil end
  return f
end

local function create(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(WIDTH, HEIGHT)
  f:SetFrameStrata("HIGH")
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints(f)
  f.bg:SetColorTexture(0.03, 0.03, 0.05, 0.96)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
  f.title:SetWidth(WIDTH - 20)
  f.title:SetJustifyH("LEFT")
  pcall(f.title.SetWordWrap, f.title, false)
  f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -34)
  f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -28, 8)
  f.content = CreateFrame("Frame", nil, f.scroll)
  f.content:SetSize(CONTENT_W, HEIGHT)
  f.scroll:SetScrollChild(f.content)
  f.rows = {}
  return f
end



local function rowAt(f, i)
  local r = f.rows[i]
  if r then return r end
  r = { left = f.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"),
    right = f.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") }
  local y = -(i - 1) * ROW_H
  r.left:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, y)
  r.left:SetJustifyH("LEFT")
  r.right:SetPoint("TOPRIGHT", f.content, "TOPRIGHT", 0, y)
  r.right:SetJustifyH("RIGHT")
  for _, fs in ipairs({ r.left, r.right }) do
    pcall(fs.SetWordWrap, fs, false)
    pcall(fs.SetHeight, fs, ROW_H)
  end
  f.rows[i] = r
  return r
end
local function oneLine(s) return (tostring(s == nil and "" or s):gsub("[\r\n]+", " ")) end

local function paint(f, model)
  f.title:SetText(oneLine(model.title))
  local n = 0
  for i, row in ipairs(model.rows) do
    local r = rowAt(f, i)
    local rw = 0
    if row.right ~= nil then
      r.right:SetText("|cff" .. (row.rhex or WHITE) .. oneLine(row.right) .. "|r")
      local ok, w = pcall(r.right.GetStringWidth, r.right)
      rw = (ok and num(w) and w > 0) and math.min(RIGHT_MAX, math.ceil(w) + 2) or RIGHT_MAX
      r.right:SetWidth(rw)
      r.right:Show()
    else
      r.right:SetText("")
      r.right:Hide()
    end
    r.left:SetWidth(rw > 0 and (CONTENT_W - rw - 8) or CONTENT_W)
    r.left:SetText(row.hex and ("|cff" .. row.hex .. oneLine(row.text) .. "|r") or oneLine(row.text))
    r.left:Show()
    n = i
  end
  for i = n + 1, #f.rows do f.rows[i].left:Hide(); f.rows[i].right:Hide() end
  f.shownRows = n
  f.content:SetHeight(math.max(HEIGHT - 42, n * ROW_H + 10))
end

local function hidePanel() if panel then panel:Hide() end end


function HPI.PointsPanelRefresh(key)
  local win = inspectWindow()
  if not win then hidePanel(); return end
  if inCombat() then hidePanel(); return end
  local unit = HPI.Plain(HPI.Field(win, "unit"), "string") or "target"
  local p, id = rowFor(unit)
  if not p then hidePanel(); return end
  if key and id and key ~= id.key and key ~= HPI.KeyForGUID(id.guid) then return end
  local pk = id and ((HPI.db.players[id.key] == p) and id.key or HPI.KeyForGUID(id.guid)) or nil
  local ok, model = pcall(HPI.InspectPanelModel, p, pk, id and id.guid)
  if not ok or not model then hidePanel(); return end
  if not panel then
    panel = create(win)
    pcall(win.HookScript, win, "OnHide", hidePanel)
  end
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", win, "TOPRIGHT", 4, 0)
  paint(panel, model)
  panel:Show()
end


function HPI.PointsPanelText()
  if not (panel and panel:IsShown()) then return nil end
  local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
  local out = { plain(panel.title:GetText()) }
  for i = 1, panel.shownRows or 0 do
    local r = panel.rows[i]
    local rt = r.right:IsShown() and plain(r.right:GetText()) or ""
    out[#out + 1] = plain(r.left:GetText()) .. (rt ~= "" and ("  |  " .. rt) or "")
  end
  return table.concat(out, "\n")
end

function HPI.PointsPanelFrame() return panel end


local handlers = {}
function handlers.INSPECT_READY() HPI.PointsPanelRefresh() end
function handlers.PLAYER_REGEN_DISABLED() hidePanel() end
function handlers.PLAYER_EQUIPMENT_CHANGED() ownAt, recAt, cardAt = nil, nil, nil end
function handlers.PLAYER_LEVEL_UP() ownAt, recAt, cardAt = nil, nil, nil end

local talentGen = 0
local function talentsChanged()
  ownAt, recAt, cardAt = nil, nil, nil
  talentGen = talentGen + 1
  local gen = talentGen
  if not HPI.After then return end
  HPI.After(2, function()
    if gen ~= talentGen then return end
    local st, r = HPI.recState, HPI.db and HPI.db.records
    if HPI.CheckOwnRecord and type(st) == "table" and not st.seeding and type(r) == "table" and r.seeded then
      pcall(HPI.CheckOwnRecord)
    end
    if HPI.UpdateBadge then pcall(HPI.UpdateBadge) end
  end)
end

function HPI.OwnRefresh() talentsChanged() end
local TALENT_EVENTS = { "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "TRAIT_CONFIG_UPDATED", "PLAYER_ENTERING_WORLD" }

local ev = CreateFrame("Frame")
for e in pairs(handlers) do ev:RegisterEvent(e) end
for _, e in ipairs(TALENT_EVENTS) do pcall(ev.RegisterEvent, ev, e) end
local isTalentEvent = {}
for _, e in ipairs(TALENT_EVENTS) do isTalentEvent[e] = true end
HPI.PerfFrame(ev, "PointsPanel")
ev:SetScript("OnEvent", function(_, e, ...)
  local fn = handlers[e]
  if fn then pcall(fn, ...) end
  if isTalentEvent[e] then pcall(talentsChanged) end
end)
