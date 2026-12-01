 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
local ADDON, HPI = ...

if not HPI.IsForever() then return end

local B, SU = HPI.BOARD, HPI.SETUP
if not (B and SU and HPI.UIChip and HPI.UIText and HPI.UISolid) then return end

local V = { W = 600, H = 500, BAND = 28, PAD = 20, BAR_Y = -36, TITLE_Y = -52, LINES_Y = -80, LINE_H = 15, ROW_W = 560,
  ROW_H = 56, ROW_GAP = 6, ROWS = 3, BTN_H = 24, CHAR_W = 6.7, DOCK_GAP = 8, PV_H = 150, BOX_H = 230,
  ALL_TOP = -40, ACT_H = 52, ACT_GAP = 8, WSTRIP = 34, TAB_ROW = 30 }
HPI.SETUPVIEW = V
local GOLD, WHITE, GREY, GREEN = B.HEX.GOLD, B.HEX.WHITE, B.HEX.GREY, B.HEX.GREEN
local ON_TRACK, OFF_TRACK = { 0.62, 0.47, 0.1, 1 }, { 0.17, 0.15, 0.12, 1 }
local ON_KNOB, OFF_KNOB = { 1, 0.86, 0.32, 1 }, { 0.55, 0.55, 0.56, 1 }
local FACE, FACE_ON = { 0.1, 0.085, 0.06, 0.95 }, { 0.16, 0.125, 0.05, 0.95 }
local WORLD = { 0.09, 0.11, 0.08, 1 }  

local solid, text, chip, picked = HPI.UISolid, HPI.UIText, HPI.UIChip, HPI.UIPicked
local function hex(t, h) return "|cff" .. h .. tostring(t) .. "|r" end
local function num(v) return type(v) == "number" and v == v end
local function hover(f, title, lines, onClick, opts)
  if HPI.Hoverable then return HPI.Hoverable(f, title, lines, onClick, opts) end
  if onClick then f:SetScript("OnClick", onClick) end
  return f
end
local function geo(f, m)
  if type(f) ~= "table" or type(f[m]) ~= "function" then return nil end
  local ok, v = pcall(f[m], f)
  return ok and num(v) and v or nil
end

local win
local paint

 
local function lineHeight(fs, s, w)
  local ok, h = pcall(fs.GetStringHeight, fs)
  if ok and num(h) and h > 0 then return h end
  local per = math.floor(w / V.CHAR_W)
  return V.LINE_H * math.max(1, math.ceil(#tostring(s or "") / math.max(1, per)))
end

 
local function paintRow(r, id)
  local o = SU.OPTIONS[id]
  r.id = id
  local on = o and o.get and o.get() == true or false
  r.on = on
  r.label:SetText(hex(o and o.label or id, on and GOLD or WHITE))
  r.line:SetText(hex(o and o.line or "", GREY))
  local pv = nil
  if o and o.preview then
    local ok, s = pcall(o.preview)
    if ok and type(s) == "string" and s ~= "" then pv = s end
  end
  r.preview:SetText(pv and hex(pv, GREEN) or "")
  if pv then r.preview:Show() else r.preview:Hide() end
  r.state:SetText(hex(on and "On" or "Off", on and GOLD or GREY))
  local c, k, f = on and ON_TRACK or OFF_TRACK, on and ON_KNOB or OFF_KNOB, on and FACE_ON or FACE
  r.track:SetColorTexture(c[1], c[2], c[3], c[4])
  r.knob:SetColorTexture(k[1], k[2], k[3], k[4])
  r.knob:ClearAllPoints()
  r.knob:SetPoint(on and "RIGHT" or "LEFT", r.track, on and "RIGHT" or "LEFT", on and 1 or -1, 0)
  r.face:SetColorTexture(f[1], f[2], f[3], f[4])
  if on then r.mark:Show() else r.mark:Hide() end
  if HPI.HoverSet then
    local def = HPI.DEFAULTS and HPI.DEFAULTS.settings and HPI.DEFAULTS.settings[id]
    local lines = { o and o.line or "" }
    if id == "lowLevels" then def = false end
    if def ~= nil then lines[#lines + 1] = { "Default: " .. (def and "on" or "off"), 0.6, 0.6, 0.62 } end
    HPI.HoverSet(r, o and o.label or id, lines)
  end
end

local function makeRow(parent)
  local r = CreateFrame("Button", nil, parent)
  r:SetSize(V.ROW_W, V.ROW_H)
  r.face = solid(r:CreateTexture(nil, "BACKGROUND"), FACE)
  r.face:SetAllPoints(r)
  r.mark = solid(r:CreateTexture(nil, "BORDER"), B.EDGE)  
  r.mark:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
  r.mark:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
  r.mark:SetWidth(3)
  r.mark:Hide()
  r.label = text(r, "GameFontNormal", "LEFT")
  r.label:SetPoint("TOPLEFT", r, "TOPLEFT", 12, -7)
  r.line = text(r, "GameFontHighlightSmall", "LEFT")
  r.line:SetPoint("TOPLEFT", r, "TOPLEFT", 12, -24)
  r.line:SetWidth(V.ROW_W - 110)
  r.preview = text(r, "GameFontHighlightSmall", "LEFT")
  r.preview:SetPoint("TOPLEFT", r, "TOPLEFT", 12, -41)
  r.preview:SetWidth(V.ROW_W - 110)
  r.track = solid(r:CreateTexture(nil, "ARTWORK"), OFF_TRACK)
  r.track:SetSize(30, 12)
  r.track:SetPoint("RIGHT", r, "RIGHT", -12, 0)
  r.knob = solid(r:CreateTexture(nil, "OVERLAY"), OFF_KNOB)
  r.knob:SetSize(12, 12)
  r.state = text(r, "GameFontNormalSmall", "RIGHT")
  r.state:SetPoint("RIGHT", r.track, "LEFT", -6, 0)
  hover(r, "", nil, function(self)
    if not self.id then return end
    HPI.SetupToggle(self.id)
    paint()  
  end, { hint = "Click to turn it on or off", brighten = r.label })
  return r
end

 
local function makeCardBox(f)
  local box = CreateFrame("Button", nil, f)
  box:SetSize(V.ROW_W, V.BOX_H)
  box.face = solid(box:CreateTexture(nil, "BACKGROUND"), FACE)
  box.face:SetAllPoints(box)
  box.edge = solid(box:CreateTexture(nil, "BORDER"), B.EDGE)
  box.edge:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
  box.edge:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
  box.edge:SetWidth(3)
  box.stage = solid(box:CreateTexture(nil, "BORDER"), { 0.04, 0.035, 0.03, 1 })
  box.stage:SetSize(170, V.BOX_H - 20)
  box.stage:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -10)
  box.icon = box:CreateTexture(nil, "ARTWORK")  
  box.icon:SetSize(64, 64)
  box.icon:SetPoint("CENTER", box.stage, "CENTER", 0, 0)
  local ok, m = pcall(CreateFrame, "DressUpModel", nil, box)
  if ok and m then
    m:SetSize(170, V.BOX_H - 20)
    m:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -10)
    box.model = m
  end
  local x = 200
  box.name = text(box, "GameFontNormalLarge", "LEFT")
  box.name:SetPoint("TOPLEFT", box, "TOPLEFT", x, -22)
  box.spec = text(box, "GameFontHighlight", "LEFT")
  box.spec:SetPoint("TOPLEFT", box, "TOPLEFT", x, -46)
  box.scoreHead = text(box, "GameFontNormalSmall", "LEFT")
  box.scoreHead:SetPoint("TOPLEFT", box, "TOPLEFT", x, -78)
  box.score = text(box, "GameFontNormalHuge", "LEFT")
  box.score:SetPoint("TOPLEFT", box, "TOPLEFT", x, -94)
  box.ilvl = text(box, "GameFontHighlight", "LEFT")
  box.ilvl:SetPoint("TOPLEFT", box, "TOPLEFT", x, -132)
  box.cta = text(box, "GameFontNormal", "LEFT")
  box.cta:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", x, 34)
  box.msg = text(box, "GameFontHighlightSmall", "LEFT")
  box.msg:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", x, 14)
  box.msg:SetWidth(V.ROW_W - x - 12)
  hover(box, "Your card", { "Opens your real " .. HPI.BRAND .. " card. The setup moves beside it." }, function()
    local okc, why = HPI.SetupOpenCard()
    if not okc then box.msg:SetText(hex(why or "It did not open; try again in a moment.", "ff6060")) end
  end, { hint = "Click to open your card", brighten = box.cta })
  return box
end

local function paintCardBox(box)
  local me = HPI.SetupOwnSummary()
  box.name:SetText(hex(me.name or "You", me.classHex))
  local lvl = me.level and ("Level " .. me.level .. " ") or ""
  box.spec:SetText(hex(lvl .. (me.label or ""), me.classHex))
  box.scoreHead:SetText(hex(HPI.BRAND, GOLD))
  box.score:SetText(me.pointsText and hex(me.pointsText, me.pointsHex) or hex("Not read yet", GREY))
  box.ilvl:SetText(me.ilvl and hex("Item level " .. (HPI.IlvlText and HPI.IlvlText(me.ilvl) or tostring(me.ilvl)), WHITE) or "")
  box.cta:SetText(hex("Click to open your card", GOLD))
  box.msg:SetText("")
  box.modelOk = false
  if rawget(box, "model") then
    local okm = pcall(box.model.SetUnit, box.model, "player")
    box.modelOk = okm
    if okm then pcall(box.model.Show, box.model) end
  end
  if box.modelOk then box.icon:Hide() else
    if HPI.ClassIcon then pcall(HPI.ClassIcon, box.icon, me.class) end
    box.icon:Show()
  end
end

 
local function caption(parent, s, x, y)
  local c = text(parent, "GameFontDisableSmall", "LEFT")
  c:SetPoint("TOPLEFT", parent, "TOPLEFT", x or 0, y or 0)
  c:SetText(s)
  return c
end

local function makePlate(pv)
  local p = CreateFrame("Frame", nil, pv)
  p:SetSize(260, V.PV_H)
  p:SetPoint("TOPLEFT", pv, "TOPLEFT", 0, 0)
  p.cap = caption(p, "On a nameplate")
  p.ground = solid(p:CreateTexture(nil, "BACKGROUND"), WORLD)
  p.ground:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -16)
  p.ground:SetSize(260, V.PV_H - 16)
   
  p.name = text(p, "GameFontNormal", "CENTER")
  p.name:SetPoint("TOP", p, "TOP", 0, -58)
  p.bar = solid(p:CreateTexture(nil, "ARTWORK"), { 0.12, 0.62, 0.15, 1 })
  p.bar:SetSize(130, 9)
  p.bar:SetPoint("TOP", p.name, "BOTTOM", 0, -4)
  p.barEdge = solid(p:CreateTexture(nil, "BORDER"), { 0, 0, 0, 1 })
  p.barEdge:SetPoint("TOPLEFT", p.bar, "TOPLEFT", -1, 1)
  p.barEdge:SetPoint("BOTTOMRIGHT", p.bar, "BOTTOMRIGHT", 1, -1)
  p.guild = text(p, "GameFontNormalSmall", "CENTER")
  p.guild:SetPoint("TOP", p.bar, "BOTTOM", 0, -4)
   
  p.score = text(p, "GameFontNormal", "LEFT")
  pcall(function()
    local font, sz = p.score:GetFont()
    if font then p.score:SetFont(font, 13, "OUTLINE") end
  end)
  p.score:SetPoint("LEFT", p.name, "RIGHT", 3, 0)
  p.off = text(p, "GameFontDisableSmall", "CENTER")
  p.off:SetPoint("BOTTOM", p, "BOTTOM", 0, 8)
  return p
end
local function paintPlate(p)
  local d = HPI.SetupPreviewPlate()
  p.name:SetText(hex(d.name, d.classHex or WHITE))
  p.guild:SetText(d.guild and hex(d.guild, "40ff40") or "")
  p.on = d.on
  if d.on and d.score then
    p.score:SetText(hex(d.score, d.hex or WHITE)); p.score:Show()
    p.off:SetText(hex("The score sits beside the name.", GREY))
  else
    p.score:SetText(""); p.score:Hide()
    p.off:SetText(hex(d.on and "No score read yet for you." or "Off: no score on nameplates.", GREY))
  end
  pcall(p.SetAlpha, p, d.on and 1 or 0.55)
end

local TIP_LINES = 9
local function makeTip(pv)
  local t = CreateFrame("Frame", nil, pv, "BackdropTemplate")
  t:SetSize(280, V.PV_H)
  t:SetPoint("TOPLEFT", pv, "TOPLEFT", 280, 0)
  t.cap = caption(t, "In the hover box")
  t.box = CreateFrame("Frame", nil, t, "BackdropTemplate")
  t.box:SetPoint("TOPLEFT", t, "TOPLEFT", 0, -16)
  t.box:SetSize(280, V.PV_H - 16)
  if t.box.SetBackdrop then  
    pcall(t.box.SetBackdrop, t.box, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    pcall(t.box.SetBackdropColor, t.box, 0.03, 0.03, 0.06, 0.92)
    pcall(t.box.SetBackdropBorderColor, t.box, 0.6, 0.6, 0.65, 1)
  end
  t.lines = {}
  for k = 1, TIP_LINES do
    local fs = text(t.box, k == 1 and "GameTooltipHeaderText" or "GameTooltipText", "LEFT")
    fs:SetPoint("TOPLEFT", t.box, "TOPLEFT", 8, -6 - (k == 1 and 0 or (4 + (k - 1) * 13)))
    fs:SetWidth(264)
    t.lines[k] = fs
  end
  return t
end
local function paintTip(t)
  local d = HPI.SetupPreviewTip()
  t.on = d.on
  local all = {}
  for _, l in ipairs(d.head) do all[#all + 1] = l end
  t.head = #all
  if d.on then
    for _, l in ipairs(d.lines) do all[#all + 1] = l end
    if #d.lines == 0 then all[#all + 1] = { text = HPI.BRAND .. " lines show here once your gear is read.", hex = GREY } end
  else
    all[#all + 1] = { text = "Off: no " .. HPI.BRAND .. " lines in the hover box.", hex = GREY }
  end
  t.shownLines = 0
  for k, fs in ipairs(t.lines) do
    local l = all[k]
    if l then
      local s = hex(l.text, l.hex or "e8e8e8")
      if l.right then s = s .. "  " .. hex(l.right, l.rhex or "e8e8e8") end
      fs:SetText(s); fs:Show()
      t.shownLines = k
    else fs:SetText(""); fs:Hide() end
  end
  t.rsLines = d.on and #d.lines or 0
end

local function makeChat(pv)
  local c = CreateFrame("Frame", nil, pv)
  c:SetSize(V.ROW_W, 80)
  c:SetPoint("TOPLEFT", pv, "TOPLEFT", 0, 0)
  c.cap = caption(c, "In your chat")
  c.back = solid(c:CreateTexture(nil, "BACKGROUND"), { 0, 0, 0, 0.55 })
  c.back:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -16)
  c.back:SetSize(V.ROW_W, 44)
  c.line = text(c, "ChatFontNormal", "LEFT")
  c.line:SetPoint("TOPLEFT", c, "TOPLEFT", 8, -24)
  c.line:SetWidth(V.ROW_W - 16)
  c.sound = text(c, "GameFontHighlightSmall", "LEFT")
  c.sound:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -66)
  return c
end
local function paintChat(c)
  local d = HPI.SetupPreviewRecord()
  c.line:SetText(d.line)
  c.on = d.sound
  c.sound:SetText(d.sound and hex("With the record sound. Play it hears it now.", GREEN) or
    hex("Silent: the line still prints, no sound.", GREY))
end

local BOARD_ROWS = 5
local function makeBoard(pv)
  local b = CreateFrame("Frame", nil, pv)
  b:SetSize(V.ROW_W, V.PV_H)
  b:SetPoint("TOPLEFT", pv, "TOPLEFT", 0, 0)
  b.cap = caption(b, "The board's top rows")
  b.back = solid(b:CreateTexture(nil, "BACKGROUND"), B.PANEL)
  b.back:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -16)
  b.back:SetSize(V.ROW_W, 18 * (BOARD_ROWS + 1) + 6)
  b.headRow = text(b, "GameFontNormalSmall", "LEFT")
  b.headRow:SetPoint("TOPLEFT", b, "TOPLEFT", 8, -20)
  b.headRow:SetText(hex("#    Name", GOLD))
  b.headPts = text(b, "GameFontNormalSmall", "RIGHT")
  b.headPts:SetPoint("TOPRIGHT", b, "TOPLEFT", V.ROW_W - 8, -20)
  b.headPts:SetText(hex("Level    " .. HPI.BRAND, GOLD))
  b.rows = {}
  for k = 1, BOARD_ROWS do
    local r = {}
    r.name = text(b, "GameFontHighlightSmall", "LEFT")
    r.name:SetPoint("TOPLEFT", b, "TOPLEFT", 8, -20 - 18 * k)
    r.pts = text(b, "GameFontHighlightSmall", "RIGHT")
    r.pts:SetPoint("TOPRIGHT", b, "TOPLEFT", V.ROW_W - 8, -20 - 18 * k)
    b.rows[k] = r
  end
  b.note = text(b, "GameFontHighlightSmall", "LEFT")
  b.note:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -26 - 18 * (BOARD_ROWS + 1))
  return b
end
local function paintBoard(b)
  local d = HPI.SetupPreviewBoard(BOARD_ROWS)
  b.low = d.low
  b.lowShown = 0
  for k, r in ipairs(b.rows) do
    local e = d.rows[k]
    if e then
      local ch = HPI.BoardClassHex and HPI.BoardClassHex(e.class) or (HPI.ClassHex and HPI.ClassHex(e.class)) or WHITE
      r.name:SetText(hex(k .. "    ", GREY) .. hex(e.name or "?", ch) .. (e.low and hex("  under 10", GREY) or ""))
      local pts = num(e.points) and hex(HPI.Thousands and HPI.Thousands(e.points) or e.points,
        HPI.RatScoreHex and HPI.RatScoreHex(e.points) or WHITE) or hex("-", GREY)
      r.pts:SetText(hex(tostring(e.level or "?") .. "      ", WHITE) .. pts)
      if e.low then b.lowShown = b.lowShown + 1 end
    else
      r.name:SetText(k == 1 and hex("Players you see show here, ranked.", GREY) or "")
      r.pts:SetText("")
    end
  end
  local hid = num(d.hidden) and d.hidden or 0
  if d.low then b.note:SetText(hex("Players under level 10 are listed.", GREEN))
  else b.note:SetText(hex(hid > 0 and (hid .. (hid == 1 and " player" or " players") .. " under level 10 left out.")
    or "Players under level 10 are left out.", GREY)) end
end

local function makeOrder(pv)
  local o = CreateFrame("Frame", nil, pv)
  o:SetSize(V.ROW_W, 70)
  o:SetPoint("TOPLEFT", pv, "TOPLEFT", 0, 0)
  o.cap = caption(o, "Your card's numbers, first after General")
  o.back = solid(o:CreateTexture(nil, "BACKGROUND"), B.PANEL)
  o.back:SetPoint("TOPLEFT", o, "TOPLEFT", 0, -16)
  o.back:SetSize(V.ROW_W, 50)
  o.head = text(o, "GameFontNormal", "LEFT")
  o.head:SetPoint("TOPLEFT", o, "TOPLEFT", 8, -22)
  o.list = text(o, "GameFontHighlightSmall", "LEFT")
  o.list:SetPoint("TOPLEFT", o, "TOPLEFT", 8, -42)
  o.list:SetWidth(V.ROW_W - 16)
  return o
end
local function paintOrder(o)
  local d = HPI.SetupPreviewOrder(5)
  o.role = d.role
  o.head:SetText(hex(d.head or "General", GOLD))
  o.list:SetText(d.labels[1] and hex(table.concat(d.labels, ",  "), WHITE) or
    hex(d.role and "Their numbers fill in once your gear is read." or "None picked: your card keeps its usual order.", GREY))
end

local function makeMap(pv)
  local m = CreateFrame("Frame", nil, pv)
  m:SetSize(V.ROW_W, V.PV_H)
  m:SetPoint("TOPLEFT", pv, "TOPLEFT", 0, 0)
  m.cap = caption(m, "On your minimap")
  m.map = CreateFrame("Frame", nil, m)
  m.map:SetSize(110, 110)
  m.map:SetPoint("TOPLEFT", m, "TOPLEFT", 40, -26)
  m.disc = m.map:CreateTexture(nil, "BACKGROUND")
  m.disc:SetAllPoints(m.map)
  pcall(m.disc.SetTexture, m.disc, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  pcall(m.disc.SetVertexColor, m.disc, 0.25, 0.33, 0.22, 1)
  if HPI.MinimapButtonMake then m.btn = HPI.MinimapButtonMake(m.map, nil, true) end
  m.note = text(m, "GameFontHighlightSmall", "LEFT")
  m.note:SetPoint("TOPLEFT", m, "TOPLEFT", 190, -40)
  m.note:SetWidth(V.ROW_W - 200)
  return m
end
local function paintMap(m)
  local on = HPI.MinimapWanted and HPI.MinimapWanted() or false
  m.on = on
  local st = HPI.MinimapStore and HPI.MinimapStore()
  if rawget(m, "btn") then
    HPI.MinimapPlace(m.btn, m.map, st and st.minimapPos or (HPI.MINIMAP and HPI.MINIMAP.ANGLE))
    if on then m.btn:Show() else m.btn:Hide() end
  end
  m.note:SetText(on and hex("Left-click: open or close the board.\nRight-click: all settings.\nDrag it round the edge.", WHITE)
    or hex("Off: no button on the minimap.", GREY))
end

local PREVIEWS = {
  show = { make = function(pv) return { makePlate(pv), makeTip(pv) } end, paint = function(ps) paintPlate(ps[1]); paintTip(ps[2]) end },
  record = { make = function(pv) return { makeChat(pv) } end, paint = function(ps) paintChat(ps[1]) end },
  board = { make = function(pv) return { makeBoard(pv) } end, paint = function(ps) paintBoard(ps[1]) end },
  order = { make = function(pv) return { makeOrder(pv) } end, paint = function(ps) paintOrder(ps[1]) end },
  minimap = { make = function(pv) return { makeMap(pv) } end, paint = function(ps) paintMap(ps[1]) end },
}
 
local function preview(kind)
  local pv = win.pv[kind]
  if pv then return pv end
  local holder = CreateFrame("Frame", nil, win)
  holder:SetSize(V.ROW_W, V.PV_H)
  holder.parts = PREVIEWS[kind].make(holder)
  win.pv[kind] = holder
  return holder
end

 
local function makeAction(f)
  local a = CreateFrame("Button", nil, f)
  a:SetSize(V.ROW_W, V.ACT_H)
  a.face = solid(a:CreateTexture(nil, "BACKGROUND"), FACE)
  a.face:SetAllPoints(a)
  a.edge = solid(a:CreateTexture(nil, "BORDER"), B.EDGE)
  a.edge:SetPoint("TOPLEFT", a, "TOPLEFT", 0, 0)
  a.edge:SetPoint("BOTTOMLEFT", a, "BOTTOMLEFT", 0, 0)
  a.edge:SetWidth(3)
  a.label = text(a, "GameFontNormalLarge", "LEFT")
  a.label:SetPoint("TOPLEFT", a, "TOPLEFT", 14, -8)
  a.line = text(a, "GameFontHighlightSmall", "LEFT")
  a.line:SetPoint("TOPLEFT", a, "TOPLEFT", 14, -31)
  a.line:SetWidth(V.ROW_W - 40)
  a.arrow = text(a, "GameFontNormalLarge", "RIGHT")
  a.arrow:SetPoint("RIGHT", a, "RIGHT", -14, 0)
  a.arrow:SetText(hex(">", GOLD))
  hover(a, "", nil, function(self)
    if not self.id then return end
    local ok, why = HPI.SetupAction(self.id)
    if not ok then self.line:SetText(hex(why or "It did not open; try again in a moment.", "ff6060")) end
  end, { hint = "Click to open it", brighten = a.label })
  return a
end
local function paintAction(a, id)
  local d = SU.ACTIONS[id]
  a.id = id
  a.label:SetText(hex(d and d.label or id, GOLD))
  a.line:SetText(hex(d and d.line or "", GREY))
  if HPI.HoverSet then HPI.HoverSet(a, d and d.label or id, { d and d.line or "" }) end
end

 
local function makeGlow()
  local g = CreateFrame("Frame", nil, UIParent)
  pcall(g.SetFrameStrata, g, "FULLSCREEN_DIALOG")
  pcall(g.EnableMouse, g, false)
  local c = { 1, 0.82, 0.2, 0.95 }
  g.fill = solid(g:CreateTexture(nil, "BACKGROUND"), { 1, 0.82, 0.2, 0.12 })
  g.fill:SetAllPoints(g)
  g.edges = {}
  for k, sides in ipairs({ { "TOPLEFT", "TOPRIGHT", "h" }, { "BOTTOMLEFT", "BOTTOMRIGHT", "h" },
    { "TOPLEFT", "BOTTOMLEFT", "w" }, { "TOPRIGHT", "BOTTOMRIGHT", "w" } }) do
    local e = solid(g:CreateTexture(nil, "OVERLAY"), c)
    e:SetPoint(sides[1], g, sides[1], 0, 0)
    e:SetPoint(sides[2], g, sides[2], 0, 0)
    if sides[3] == "h" then e:SetHeight(2) else e:SetWidth(2) end
    g.edges[k] = e
  end
  g:Hide()
  return g
end
local function pointAt()
  local target, point = HPI.SetupHighlight()
  local g = win.glow
  g.target, g.point = target, target and point or nil
  if target then
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", target, "TOPLEFT", -4, 4)
    g:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 4, -4)
    g:Show()
  else
    g:Hide()
  end
end

 
 
local function dock()
  if SU.moved then SU.dock = "moved"; return end
  local frames = {}
  if HPI.WindowShown and HPI.WindowShown() and HPI.WindowFrame then frames[#frames + 1] = HPI.WindowFrame() end
  if HPI.SheetShown and HPI.SheetShown() and HPI.SheetFrame then frames[#frames + 1] = HPI.SheetFrame() end
  win:ClearAllPoints()
  if not frames[1] then
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    SU.dock = "center"
    return
  end
  local leftF, rightF, l, r = frames[1], frames[1], nil, nil
  for _, f in ipairs(frames) do
    local fl, fr = geo(f, "GetLeft"), geo(f, "GetRight")
    if fl and (not l or fl < l) then l, leftF = fl, f end
    if fr and (not r or fr > r) then r, rightF = fr, f end
  end
  local w = geo(win, "GetWidth") or V.W
  local sw = UIParent and geo(UIParent, "GetWidth")
  local card = HPI.SheetShown and HPI.SheetShown() and HPI.SheetFrame and HPI.SheetFrame() or nil
  if l == nil or l >= w + V.DOCK_GAP then
    win:SetPoint("TOPRIGHT", leftF, "TOPLEFT", -V.DOCK_GAP, 0)
    SU.dock = "left"
  elseif r and sw and sw - r >= w + V.DOCK_GAP then
    win:SetPoint("TOPLEFT", rightF, "TOPRIGHT", V.DOCK_GAP, 0)
    SU.dock = "right"
  elseif card and card ~= leftF then
     
     
    win:SetPoint("TOPRIGHT", card, "TOPLEFT", -V.DOCK_GAP, -V.TAB_ROW)
    SU.dock = "card"
  else
    win:SetPoint("TOPRIGHT", leftF, "TOPLEFT", -V.DOCK_GAP, 0)
    SU.dock = "left"
  end
end
HPI.SetupViewDock = function() if win then dock() end return SU.dock end

 
local function layout(w, h)
  win:SetSize(w, h)
  win.size = { w, h }
  local n = #SU.PAGES
  local gap = 4
  local segW = (w - 2 * V.PAD - (n - 1) * gap) / n
  for k, seg in ipairs(win.bar) do
    seg:SetSize(segW, 3)
    seg:ClearAllPoints()
    seg:SetPoint("TOPLEFT", win, "TOPLEFT", V.PAD + (k - 1) * (segW + gap), V.BAR_Y)
  end
end

paint = function()
  if not win then return end
  local i = SU.page
  local p = SU.PAGES[i]
  if not p then return end
  local n = #SU.PAGES
   
  if p.all then layout(B.W, B.H - V.ALL_TOP + V.BTN_H + 26 + V.WSTRIP * #HPI.SetupExtras()) else layout(V.W, V.H) end
  win.step:SetText(hex("Step " .. i .. " of " .. n, GREY))
  for k, seg in ipairs(win.bar) do
    local c = k <= i and B.EDGE or { 0.2, 0.17, 0.12, 1 }
    seg:SetColorTexture(c[1], c[2], c[3], c[4])
  end
  win.pageTitle:SetText(hex(p.title, GOLD))
  HPI.UIShowIf(win.pageTitle, not p.all)
  local lines = p.all and {} or HPI.SetupPageLines(i)
  local y = V.LINES_Y
  local w = V.W - 2 * V.PAD
  for k, fs in ipairs(win.lines) do
    local s = lines[k]
    if s then
      fs:SetText(hex(s, WHITE))
      fs:SetHeight(0)  
      local h = lineHeight(fs, s, w)
      fs:SetHeight(h)
      fs:ClearAllPoints()
      fs:SetPoint("TOPLEFT", win, "TOPLEFT", V.PAD, y)
      fs:Show()
      y = y - h - 4
    else
      fs:SetText("")
      fs:Hide()
    end
  end
  y = y - 8
   
  if p.box == "card" then
    if not rawget(win, "cardBox") then win.cardBox = makeCardBox(win) end
    paintCardBox(win.cardBox)
    win.cardBox:ClearAllPoints()
    win.cardBox:SetPoint("TOPLEFT", win, "TOPLEFT", V.PAD, y)
    win.cardBox:Show()
    y = y - V.BOX_H - V.ROW_GAP
  elseif rawget(win, "cardBox") then win.cardBox:Hide() end
   
  local opts = HPI.SetupPageOptions(i)
  for k, r in ipairs(win.rows) do
    local id = opts[k]
    if id then
      paintRow(r, id)
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", win, "TOPLEFT", V.PAD, y)
      r:Show()
      y = y - V.ROW_H - V.ROW_GAP
    else
      r.id = nil
      r:Hide()
    end
  end
   
  for kind, holder in pairs(win.pv) do if kind ~= p.preview then holder:Hide() end end
  win.preview = nil
  if p.preview and PREVIEWS[p.preview] then
    local holder = preview(p.preview)
    y = y - 4
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", win, "TOPLEFT", V.PAD, y)
    PREVIEWS[p.preview].paint(holder.parts)
    holder:Show()
    win.preview = holder
  end
   
  local acts = p.actions or {}
  for k = 1, math.max(#acts, #win.actions) do
    local id = acts[k]
    local a = win.actions[k]
    if id then
      if not a then a = makeAction(win); win.actions[k] = a end
      paintAction(a, id)
      a:ClearAllPoints()
      a:SetPoint("TOPLEFT", win, "TOPLEFT", V.PAD, y)
      a:Show()
      y = y - V.ACT_H - V.ACT_GAP
    elseif a then a.id = nil; a:Hide() end
  end
   
  if p.all then
    if not rawget(win, "all") and HPI.SettingsBuild then
      local pg = CreateFrame("Frame", nil, win)
      pg:SetPoint("TOPLEFT", win, "TOPLEFT", 0, V.ALL_TOP)
      pg:SetSize(B.W, B.H)
      pcall(HPI.SettingsBuild, pg)
      if rawget(pg, "setupBtn") then pg.setupBtn:Hide() end  
      pcall(pg.EnableMouseWheel, pg, true)
      pg:SetScript("OnMouseWheel", function(self, delta) if rawget(self, "wheel") then pcall(self.wheel, delta) end end)
      win.all = pg
    end
    if rawget(win, "all") then
      if HPI.SettingsRefresh then pcall(HPI.SettingsRefresh, win.all) end
      win.all:Show()
    end
  elseif rawget(win, "all") then win.all:Hide() end
   
   
  local extras = p.all and HPI.SetupExtras() or {}
  for k = 1, math.max(#extras, #win.extraRows) do
    local e, st = extras[k], win.extraRows[k]
    if e then
      if not st then
        st = CreateFrame("Frame", nil, win)
        st:SetSize(B.W - 2 * V.PAD, V.WSTRIP - 6)
        st.head = text(st, "GameFontNormal", "LEFT")
        st.head:SetPoint("LEFT", st, "LEFT", 0, 0)
        st.chips = {}
        for c = 1, 2 do
          local ch = chip(st, "", 190, 22, nil)
          ch:SetPoint("LEFT", st, "LEFT", 70 + (c - 1) * 198, 0)
          hover(ch, "", nil, function(self) if rawget(self, "id") then HPI.SetupToggle(self.id); paint() end end,
            { hint = "Click to turn it on or off" })
          st.chips[c] = ch
        end
        st.minus = chip(st, "-", 20, 22, function() local n = rawget(st, "num"); if n then n.step(-1); paint() end end)
        st.minus:SetPoint("LEFT", st, "LEFT", 268, 0)
        st.numText = text(st, "GameFontHighlightSmall", "CENTER")
        st.numText:SetWidth(130)
        st.numText:SetPoint("LEFT", st.minus, "RIGHT", 4, 0)
        st.plus = chip(st, "+", 20, 22, function() local n = rawget(st, "num"); if n then n.step(1); paint() end end)
        st.plus:SetPoint("LEFT", st.numText, "RIGHT", 4, 0)
        st.open = chip(st, "", 170, 22, nil)
        st.open:SetPoint("LEFT", st, "LEFT", 476, 0)
        hover(st.open, "", nil, function()
          local en = rawget(st, "entry")
          if not en then return end
          local ok, why = en.open()
          st.msg:SetText(ok and "" or hex(why or "", "ff6060"))
          paint()
        end, { hint = "Click to open it" })
        st.msg = text(st, "GameFontHighlightSmall", "LEFT")
        st.msg:SetPoint("LEFT", st.open, "RIGHT", 8, 0)
        win.extraRows[k] = st
      end
      st.entry, st.num = e, e.num
      st.head:SetText(hex(e.head, GOLD))
      for c, ch in ipairs(st.chips) do
        local id = e.opts[c]
        ch.id = id
        if id then
          local o = SU.OPTIONS[id]
          local on = o.get() == true
          ch.on = on
          ch.label:SetText(o.label .. ": " .. (on and "On" or "Off"))
          picked(ch, on)
          if HPI.HoverSet then HPI.HoverSet(ch, o.label, { o.line }) end
          ch:Show()
        else ch:Hide() end
      end
      HPI.UIShowIf(st.minus, e.num ~= nil); HPI.UIShowIf(st.plus, e.num ~= nil); HPI.UIShowIf(st.numText, e.num ~= nil)
      if e.num then
        st.numText:SetText(hex(e.num.text(), WHITE))
        if HPI.HoverSet then HPI.HoverSet(st.minus, e.num.label, { e.num.line }); HPI.HoverSet(st.plus, e.num.label, { e.num.line }) end
      end
      st.open.label:SetText(e.openLabel)
      if HPI.HoverSet then HPI.HoverSet(st.open, e.openLabel, { e.openLine }) end
      st:ClearAllPoints()
      st:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", V.PAD, V.BTN_H + 22 + (#extras - k) * V.WSTRIP)
      st:Show()
    elseif st then st.entry, st.num = nil, nil; st:Hide() end
  end
   
  HPI.UIShowIf(win.backBtn, i > 1)
  HPI.UIShowIf(win.skipBtn, i < n)
  win.skipBtn:ClearAllPoints()  
  win.skipBtn:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", V.PAD + (i > 1 and 88 or 0), 10)
  win.nextBtn.label:SetText(i < n and "Next" or "Finish")
  if p.extra then
    win.extraBtn.label:SetText(p.extra.label)
    win.extraBtn:SetSize(math.max(80, 18 + 7 * #p.extra.label), V.BTN_H)
    if HPI.HoverSet then HPI.HoverSet(win.extraBtn, p.extra.label, { p.extra.hint }) end
    win.extraBtn:Show()
  else
    win.extraBtn:Hide()
  end
  dock()
  pointAt()
end
HPI.SetupViewPaint = function() return paint() end

local function create()
  local f = CreateFrame("Frame", "ChaseScoreSetup", UIParent, "BackdropTemplate")
  win = f
  f.pv, f.actions, f.extraRows = {}, {}, {}
  f:SetSize(V.W, V.H)
  f:SetFrameStrata("FULLSCREEN")  
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetClampedToScreen(true)
  f:SetScript("OnDragStart", function(self) pcall(self.StartMoving, self) end)
  f:SetScript("OnDragStop", function(self) pcall(self.StopMovingOrSizing, self); SU.moved = true end)
  if f.SetBackdrop then
    pcall(f.SetBackdrop, f, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    pcall(f.SetBackdropColor, f, B.PANEL[1], B.PANEL[2], B.PANEL[3], B.PANEL[4])
    pcall(f.SetBackdropBorderColor, f, B.EDGE[1], B.EDGE[2], B.EDGE[3], B.EDGE[4])
  end
  f:ClearAllPoints()
  f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
  local band = solid(f:CreateTexture(nil, "BORDER"), B.BAND)
  band:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
  band:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
  band:SetHeight(V.BAND)
  local bandLine = solid(f:CreateTexture(nil, "ARTWORK"), B.LINE)
  bandLine:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -V.BAND - 1)
  bandLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -V.BAND - 1)
  bandLine:SetHeight(1)
   
  f.logo = f:CreateTexture(nil, "ARTWORK")
  f.logo:SetSize(20, 20)
  f.logo:SetPoint("TOPLEFT", f, "TOPLEFT", 9, -5)
  pcall(f.logo.SetTexture, f.logo, HPI.LogoPath and HPI.LogoPath() or nil)
  f.title = text(f, "GameFontNormalLarge", "LEFT")
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 33, -7)
  f.title:SetText(hex(HPI.BRAND .. " setup", GOLD))
  f.step = text(f, "GameFontHighlightSmall", "RIGHT")
  f.step:SetPoint("TOPRIGHT", f, "TOPRIGHT", -34, -10)
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 1)
  f.closeBtn = close
  hover(close, "Close", { "Closes the setup. Run setup again is in the Settings tab." },
    function() HPI.SetupEnd("closed") end, { glow = false })
   
  f.bar = {}
  for k = 1, #SU.PAGES do f.bar[k] = solid(f:CreateTexture(nil, "ARTWORK"), B.EDGE) end
  f.pageTitle = text(f, "GameFontNormalLarge", "LEFT")
  f.pageTitle:SetPoint("TOPLEFT", f, "TOPLEFT", V.PAD, V.TITLE_Y)
  f.lines = {}
  for k = 1, 5 do
    local fs = text(f, "GameFontHighlight", "LEFT")
    fs:SetWidth(V.W - 2 * V.PAD)
    pcall(fs.SetWordWrap, fs, true)
    f.lines[k] = fs
  end
  f.rows = {}
  for k = 1, V.ROWS do f.rows[k] = makeRow(f) end
   
  local line = solid(f:CreateTexture(nil, "ARTWORK"), B.LINE)
  line:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, V.BTN_H + 18)
  line:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, V.BTN_H + 18)
  line:SetHeight(1)
  f.backBtn = chip(f, "Back", 80, V.BTN_H, nil)
  f.backBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", V.PAD, 10)
  hover(f.backBtn, "Back", { "The page before." }, function() HPI.SetupBack() end, { hint = false })
  f.skipBtn = chip(f, "Skip setup", 96, V.BTN_H, nil)
  hover(f.skipBtn, "Skip setup", { "Closes the setup and keeps every setting as it is now.",
    "Run setup again is in the Settings tab." }, function() HPI.SetupEnd("skipped") end, { hint = false })
  f.nextBtn = chip(f, "Next", 96, V.BTN_H, nil)
  f.nextBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -V.PAD, 10)
  picked(f.nextBtn, true)
  hover(f.nextBtn, "Next", { "Your choices on this page are saved as you go." }, function() HPI.SetupNext() end,
    { hint = false })
  f.extraBtn = chip(f, "", 96, V.BTN_H, nil)
  f.extraBtn:SetPoint("BOTTOMRIGHT", f.nextBtn, "BOTTOMLEFT", -8, 0)
  hover(f.extraBtn, "", nil, function() HPI.SetupExtra() end, { hint = false })
  f.extraBtn:Hide()
  f.glow = makeGlow()
  f:SetScript("OnHide", function()
    if f.glow then f.glow:Hide() end
    pcall(HPI.SetupOnHide)
  end)
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "ChaseScoreSetup") end
  layout(V.W, V.H)
  f:Hide()
end

function HPI.SetupViewShow(i)
  if not win then create() end
  paint()
  if not win:IsShown() then win:Show() end
  return true
end
function HPI.SetupViewHide() if win then win:Hide(); if win.glow then win.glow:Hide() end end end
function HPI.SetupViewShown() return win ~= nil and win:IsShown() end
function HPI.SetupViewFrame() return win end
