
local ADDON, HPI = ...
_G.ChaseScore = HPI
HPI.ADDON = ADDON
HPI.VERSION = "0.7.0-alpha11"
HPI.PUBLIC = true
HPI.ISSUES_URL = nil
HPI.FEEDBACK_URL = "https://www.curseforge.com/wow/addons/chasescore"

HPI.INTERFACE = 16001



function HPI.ScoreRaw(card)
  if type(card) ~= "table" then return nil end
  local v = card.scoreRaw
  if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then v = card.points end
  if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
  return v
end



function HPI.CapScore(v)
  if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
  return math.min(1000, math.floor(v + 0.5))
end
-- CSLVL1: without LevelScore.lua every score is shown as it is stored (it replaces these when it loads)
function HPI.LevelValue(raw) return raw end
function HPI.LevelBand() return 60 end
function HPI.LevelWords() return "" end
function HPI.ShowCard(card) return type(card) == "table" and HPI.CapScore(card.points) or nil end


function HPI.IsSecret(v)
  if type(issecretvalue) == "function" then
    local ok, s = pcall(issecretvalue, v)
    return not ok or s == true
  end
  if type(canaccessvalue) == "function" then
    local ok, s = pcall(canaccessvalue, v)
    return not ok or s ~= true
  end
  return false
end



local select = select
local function checked(ok, ...)
  if not ok then return nil end
  local n = select("#", ...)
  if n == 0 then return end
  local IsSecret = HPI.IsSecret
  if n == 1 then
    local a = ...
    if a ~= nil and IsSecret(a) then return nil end
    return a
  end
  if n == 2 then
    local a, b = ...
    if (a ~= nil and IsSecret(a)) or (b ~= nil and IsSecret(b)) then return nil end
    return a, b
  end
  for i = 1, n do
    local v = select(i, ...)
    if v ~= nil and IsSecret(v) then return nil end
  end
  return ...
end


function HPI.Safe(fn, ...)
  if type(fn) ~= "function" then return nil end
  return checked(pcall(fn, ...))
end


function HPI.Plain(v, want)
  if v == nil or HPI.IsSecret(v) then return nil end
  if want and type(v) ~= want then return nil end
  return v
end


function HPI.ItemString(link)
  if type(link) ~= "string" then return nil end
  return link:match("item:%-?%d+[%-%d:]*")
end



function HPI.ChatLinkFor(link)
  if type(link) ~= "string" then return nil end
  if link:find("|Hitem:", 1, true) then return link end
  local str = HPI.ItemString(link)
  if not str then return nil end
  local CI = HPI.Global("C_Item")
  local get = (type(CI) == "table" and CI.GetItemInfo) or HPI.Global("GetItemInfo")
  local _, full = HPI.Safe(get, str)
  if type(full) == "string" and full:find("|Hitem:", 1, true) then return full end
  return nil
end

local function index(t, k) return t[k] end

function HPI.Field(t, k)
  if type(t) ~= "table" or HPI.IsSecret(t) then return nil end
  local ok, v = pcall(index, t, k)
  if not ok or HPI.IsSecret(v) then return nil end
  return v
end


function HPI.Global(path)
  local cur = _G
  for part in string.gmatch(path, "[^%.]+") do
    if type(cur) ~= "table" then return nil end
    cur = rawget(cur, part) or cur[part]
    if cur == nil then return nil end
  end
  return cur
end

function HPI.Now() return (type(time) == "function" and time()) or 0 end
HPI.CHAT_MAX = 255
function HPI.ChatOwnLineOn() return not HPI.FeatureOn or HPI.FeatureOn("chatOwnLine") end
function HPI.ChatInsert(link)
  if type(link) ~= "string" or link == "" then return false end
  local ins = HPI.Global("ChatEdit_InsertLink") or HPI.Global("ChatFrameUtil.InsertLink")
  if type(ins) == "function" then
    local ok, done = pcall(ins, link)
    if ok and done then return true end
  end
  if not HPI.ChatOwnLineOn() then
    local open = HPI.Global("ChatFrame_OpenChat")
    return type(open) == "function" and pcall(open, link) == true
  end
  if HPI.Print then HPI.Print("Open your chat line first (press Enter), then Shift-click again.") end
  return false
end
local function chatTrim(v) return type(v) == "string" and ((v:gsub("^%s+", "")):gsub("%s+$", "")) or "" end
local function chatLineBuild()
  if HPI.chatLine then return HPI.chatLine end
  if type(CreateFrame) ~= "function" then return nil end
  local f = CreateFrame("Frame", "HPIChatLine", UIParent, "BackdropTemplate")
  f:SetSize(460, 78); f:SetPoint("CENTER", UIParent, "CENTER", 0, -140)
  pcall(f.SetFrameStrata, f, "DIALOG")
  if f.SetBackdrop then
    pcall(f.SetBackdrop, f, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    pcall(f.SetBackdropColor, f, 0.05, 0.06, 0.08, 0.96)
    pcall(f.SetBackdropBorderColor, f, 0.35, 0.37, 0.42, 1)
  end
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -8)
  f.edit = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  f.edit:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -26); f.edit:SetSize(352, 22)
  f.edit:SetAutoFocus(false); f.edit:SetMaxLetters(HPI.CHAT_MAX)
  f.edit:SetScript("OnEnterPressed", function() HPI.ChatLineSend() end)
  f.edit:SetScript("OnEscapePressed", function() HPI.ChatLineClose() end)
  f.send = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  f.send:SetSize(70, 22); f.send:SetPoint("TOPLEFT", f, "TOPLEFT", 378, -26); f.send:SetText("Send")
  f.send:SetScript("OnClick", function() HPI.ChatLineSend() end)
  f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.note:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -56); f.note:SetWidth(436)
  if f.note.SetJustifyH then f.note:SetJustifyH("LEFT") end
  f:Hide()
  HPI.chatLine = f
  return f
end
function HPI.ChatLine(to, text, channel)
  channel = channel == "GUILD" and "GUILD" or "WHISPER"
  text = type(text) == "string" and text or ""
  if channel == "WHISPER" and (type(to) ~= "string" or chatTrim(to) == "") then return false end
  if not HPI.ChatOwnLineOn() then
    if channel == "WHISPER" then
      local tell = HPI.Global("ChatFrame_SendTell")
      if type(tell) == "function" and pcall(tell, to) then
        local active = HPI.Global("ChatEdit_GetActiveWindow")
        local eb = type(active) == "function" and select(2, pcall(active)) or nil
        if text ~= "" and type(eb) == "table" and type(eb.Insert) == "function" then pcall(eb.Insert, eb, text) end
        return true
      end
    end
    local open = HPI.Global("ChatFrame_OpenChat")
    return type(open) == "function" and pcall(open, (channel == "GUILD" and "/g " or ("/w " .. to .. " ")) .. text) == true
  end
  local ok, f = pcall(chatLineBuild)
  if not ok or not f then return false end
  f.channel, f.to = channel, channel == "WHISPER" and to or nil
  f.title:SetText(channel == "GUILD" and "Guild chat" or ("Whisper to " .. to))
  f.edit:SetText(text:sub(1, HPI.CHAT_MAX))
  f.note:SetText("|cff9aa3adEnter sends it. Escape closes. Nothing is sent until you press Enter.|r")
  f:Show()
  f.edit:SetFocus()
  if f.edit.SetCursorPosition then pcall(f.edit.SetCursorPosition, f.edit, #text) end
  return true
end
function HPI.ChatLineClose()
  local f = HPI.chatLine
  if not f then return end
  f.channel, f.to = nil, nil
  f.edit:SetText(""); f.edit:ClearFocus(); f:Hide()
end

function HPI.ChatLineSend()
  local f = HPI.chatLine
  if not f or not f.channel or (f.IsShown and not f:IsShown()) then return false end
  local text = chatTrim(f.edit:GetText())
  if text == "" then f.note:SetText("|cffffd100Type a message first.|r") return false end
  if #text > HPI.CHAT_MAX then text = text:sub(1, HPI.CHAT_MAX) end
  local send = HPI.Global("SendChatMessage") or HPI.Global("C_ChatInfo.SendChatMessage")
  local sent, result = false, nil
  if type(send) == "function" then sent, result = pcall(send, text, f.channel, nil, f.to) end
  if not sent or result == false then
    f.note:SetText("|cffff7070The game refused it. Copy the words (Ctrl+C), close this, and type " ..
      (f.channel == "GUILD" and "/g" or ("/w " .. tostring(f.to))) .. " in chat.|r")
    return false
  end
  local channel, to = f.channel, f.to
  HPI.ChatLineClose()


  if channel == "WHISPER" and type(HPI.OnOwnWhisper) == "function" then pcall(HPI.OnOwnWhisper, to) end
  return true
end
function HPI.Clock() return (type(GetTime) == "function" and GetTime()) or 0 end

function HPI.ServerNow()
  local t = HPI.Plain(HPI.Safe(GetServerTime), "number")
  if t and t > 0 then return t end
  return HPI.Now()
end

function HPI.Key(name, realm)
  if type(name) ~= "string" or name == "" then return nil end
  if type(realm) ~= "string" or realm == "" then return nil end
  return name .. "-" .. realm
end

function HPI.IsForever()
  local ok, a, b, c, iface = pcall(GetBuildInfo)
  return ok and iface == HPI.INTERFACE
end





function HPI.PvpRank(v)
  if type(v) ~= "number" or v ~= v or (HPI.IsSecret and HPI.IsSecret(v)) then return nil end
  v = math.floor(v)
  if v > 14 and v <= 18 then v = v - 4 end
  if v < 1 or v > 14 then return nil end
  return v
end



HPI.PVP_IMPRESSIVE_RANK = 10
function HPI.PvpImpressive(rank)
  local r = HPI.PvpRank(rank)
  return r ~= nil and r >= HPI.PVP_IMPRESSIVE_RANK
end

HPI.COLORS = { good = "40c040", ok = "e0e0e0", weak = "ff9a30", bad = "ff4040", unknown = "8a8a90" }

function HPI.RGB(hex)
  hex = hex or "ffffff"
  return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end





HPI.BRAND = "ChaseScore"
HPI.BRAND_SHORT = "CS"
HPI.BRAND_SLASH = "/cs"
HPI.BRAND_BANG = "!cs"

function HPI.Print(msg)
  local line = "|cff40c0ff" .. HPI.BRAND .. "|r " .. tostring(msg)
  local f = DEFAULT_CHAT_FRAME
  if f and f.AddMessage then f:AddMessage(line) else print(line) end
end

function HPI.After(sec, fn)
  if C_Timer and C_Timer.After then HPI.PerfAfter("Util", sec, fn) end
end






HPI.STAGGER_ROWS, HPI.STAGGER_GAP, HPI.STAGGER_MS = 300, 0.02, 0.3
local bigAt, big = nil, false
function HPI.BigSave()
  local now = HPI.Clock()
  if bigAt == nil or now - bigAt >= 60 or now < bigAt then
    bigAt, big = now, false
    local players = HPI.db and HPI.db.players
    if type(players) == "table" then
      local n = 0
      for _ in pairs(players) do
        n = n + 1
        if n >= HPI.STAGGER_ROWS then big = true; break end
      end
    end
  end
  return big
end
function HPI.StaggerOn()
  if HPI.STAGGER_ROWS == false or not C_Timer or type(C_Timer.After) ~= "function" then return false end

  local site = rawget(_G, "ChaseScoreBoard")
  local wire = HPI.db and HPI.db.wireBoard
  local function hasRows(src)
    return type(src) == "table" and src.v == 1 and type(src.rows) == "table" and src.rows[1] ~= nil
  end
  return hasRows(site) or hasRows(wire) or HPI.BigSave()
end

function HPI.Stagger(module, steps, first)
  if not HPI.StaggerOn() then
    for i = 1, #steps do pcall(steps[i]) end
    return false
  end
  local clk = type(debugprofilestop) == "function" and debugprofilestop or nil
  local i = 0
  local function run()
    while true do
      i = i + 1
      local f = steps[i]
      if not f then return end
      local t0 = clk and clk()
      local ok, job = pcall(f)


      if ok and type(job) == "table" and job.sliceJob and not job.done and steps[i + 1] then
        local until_ = HPI.Clock and (HPI.Clock() + HPI.SLICE_WAIT_MAX) or nil
        local function poll()
          if job.done or not until_ or not HPI.Clock or HPI.Clock() >= until_ then return run() end
          return HPI.PerfAfter(module, HPI.STAGGER_GAP, poll)
        end
        return HPI.PerfAfter(module, HPI.STAGGER_GAP, poll)
      end
      if steps[i + 1] and (not clk or clk() - t0 >= HPI.STAGGER_MS) then
        return HPI.PerfAfter(module, HPI.STAGGER_GAP, run)
      end
    end
  end
  if first then HPI.PerfAfter(module, HPI.STAGGER_GAP, run) else run() end
  return true
end







HPI.SLICE_MS, HPI.SLICE_WAIT_MAX = 1, 5
function HPI.KeysOf(t, buf, y)
  buf = buf or {}
  local n = 0
  for k in pairs(t) do
    n = n + 1; buf[n] = k
    if y and n % 256 == 0 then y() end
  end
  for i = #buf, n + 1, -1 do
    buf[i] = nil
    if y and i % 256 == 0 then y() end
  end
  if y then y() end
  return buf, n
end





function HPI.SortSliced(arr, cmp, y)
  if not y then table.sort(arr, cmp); return arr end
  y()
  cmp = cmp or function(a, b) return a < b end
  local n, tmp = #arr, {}
  local function merge(lo, hi, width)
    for first = lo, hi, width * 2 do
      local mid, last = math.min(first + width - 1, hi), math.min(first + width * 2 - 1, hi)
      local a, b = first, mid + 1
      for k = first, last do
        if b > last or (a <= mid and not cmp(arr[b], arr[a])) then
          tmp[k] = arr[a]; a = a + 1
        else
          tmp[k] = arr[b]; b = b + 1
        end
        if k % 8 == 0 then y() end
      end
      for k = first, last do
        arr[k] = tmp[k]; tmp[k] = nil
        if k % 8 == 0 then y() end
      end
      y()
    end
  end
  for first = 1, n, 512 do
    local last = math.min(first + 511, n)
    for lo = first, last, 8 do
      local run = {}
      for i = lo, math.min(lo + 7, last) do run[#run + 1] = arr[i] end
      table.sort(run, cmp)
      for i = 1, #run do arr[lo + i - 1] = run[i] end
      y()
    end
    local width = 8
    while width < last - first + 1 do merge(first, last, width); width = width * 2 end
    y()
  end
  local width = 512
  while width < n do merge(1, n, width); width = width * 2 end
  return arr
end
function HPI.SliceRun(module, job, done)
  local h = { sliceJob = true, done = false }
  local function finish(ok, res)
    if h.done then return end
    h.done = true
    if done then pcall(done, ok and res or nil, h) end
  end
  if not HPI.StaggerOn() or not (coroutine and coroutine.create) then
    local ok, res = pcall(job, nil)
    finish(ok, res)
    return h
  end
  local clock = type(debugprofilestop) == "function" and debugprofilestop or nil
  local function now() return clock and clock() or 0 end
  local t0 = 0

  local function y() if not clock or now() - t0 >= HPI.SLICE_MS then coroutine.yield() end end
  local co = coroutine.create(job)
  local slice = HPI.PerfFn(module, function()
    t0 = now()
    local ok, res = coroutine.resume(co, y)
    if not ok then
      if HPI.CaptureError then pcall(HPI.CaptureError, module, res) end
      return finish(false, res)
    end
    if coroutine.status(co) == "dead" then return finish(true, res) end
    return "again"
  end)
  local step
  step = function()
    if h.done then return end
    if HPI.OFF or h.cancelled then return finish(false, "stopped") end
    if HPI.CanCompute and not HPI.CanCompute() then return C_Timer.After(0.5, step) end
    local ok, r = pcall(slice)
    if not ok then return finish(false, r) end
    if r == "again" then C_Timer.After(HPI.STAGGER_GAP, step) end
  end
  C_Timer.After(HPI.STAGGER_GAP, step)
  return h
end








HPI.PACE_OVER, HPI.PACE_REST, HPI.PACE_MAX = 8, 3, 2
function HPI.Paced(state)
  local u = state.restUntil
  if not u then return false end
  local now = HPI.Clock()
  if now < u and now >= u - HPI.PACE_MAX - 1 then return true end
  state.restUntil = nil
  return false
end
function HPI.Pace(state, ms)
  if type(ms) ~= "number" or ms <= HPI.PACE_OVER then return end
  state.restUntil = HPI.Clock() + math.min(HPI.PACE_MAX, ms * HPI.PACE_REST / 1000)
  state.rests = (state.rests or 0) + 1
end


function HPI.PlayerGUID()
  if not HPI.myGUID then HPI.myGUID = HPI.Plain(HPI.Safe(UnitGUID, "player"), "string") end
  return HPI.myGUID
end






function HPI.NameSep()
  local C = HPI.Global("Constants")
  local c = type(C) == "table" and C.CharacterNameSeparatorConsts
  local s = type(c) == "table" and c.CHARACTERNAME_SURNAME_SEPARATOR
  if type(s) == "string" and not HPI.IsSecret(s) then return s end
  return " "
end


function HPI.FullName(p, sep)
  if type(p) ~= "table" then return nil end
  local first = p.name
  if type(first) ~= "string" or first == "" then return nil end
  local sur = p.sur
  if type(sur) == "string" and sur ~= "" then return first .. (sep or HPI.NameSep()) .. sur end
  return first
end


function HPI.RealRealm()
  local r = HPI.Plain(HPI.Safe(GetNormalizedRealmName), "string")
  if r and r ~= "" then return r end
  return nil
end


function HPI.NameParts(name, second)
  local real = HPI.RealRealm()
  local part, sur = real, nil
  if type(second) == "string" and second ~= "" then
    part = second
    if second ~= real then sur = second end
  end
  return HPI.Key(name, part), sur, real
end


function HPI.SenderName(sender)
  if type(sender) ~= "string" or sender == "" or HPI.IsSecret(sender) then return nil end
  local p = HPI.db and HPI.db.players and HPI.db.players[sender]
  local full = type(p) == "table" and HPI.FullName(p)
  if full then return full end
  local first, rest = sender:match("^([^%-]+)%-(.+)$")
  if first and not first:find(" ", 1, true) then return first .. HPI.NameSep() .. rest end
  return sender
end


function HPI.OwnFullName()
  local okn, name, second = pcall(UnitName, "player")
  if not okn or HPI.IsSecret(name) or HPI.IsSecret(second) or type(name) ~= "string" or name == "" then return nil end
  local _, sur = HPI.NameParts(name, second)
  return HPI.FullName({ name = name, sur = sur })
end



function HPI.Identity(unit)
  if not unit then return nil end
  if HPI.Safe(UnitIsPlayer, unit) ~= true then return nil end
  local guid = HPI.Plain(HPI.Safe(UnitGUID, unit), "string")
  if not guid then return nil end
  if guid == HPI.PlayerGUID() then return nil end
  local okn, name, second = pcall(UnitName, unit)
  if not okn or HPI.IsSecret(name) or HPI.IsSecret(second) then return nil end
  if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT then return nil end
  local key, sur, realm = HPI.NameParts(name, second)
  if not key then return nil end
  local _, class = HPI.Safe(UnitClass, unit)
  local okl, level = pcall(UnitLevel, unit)
  local levelSecret = okl and HPI.IsSecret(level)
  local skull = okl and not levelSecret and level == -1 or nil
  if not okl or levelSecret or type(level) ~= "number" or level <= 0 then level = nil end

  local _, race = HPI.Safe(UnitRace, unit)
  local sex = HPI.Plain(HPI.Safe(UnitSex, unit), "number")
  if sex ~= 2 and sex ~= 3 then sex = nil end
  race = HPI.Plain(race, "string")
  if race and not race:match("^%a+$") then race = nil end
  return { name = name, sur = sur, realm = realm, guid = guid, key = key, class = HPI.Plain(class, "string"), level = level,
    levelSecret = levelSecret, faction = HPI.Plain(HPI.Safe(UnitFactionGroup, unit), "string"), race = race, sex = sex,
    skull = skull }
end


function HPI.OwnKey()
  if HPI.ownKey then return HPI.ownKey end
  local okn, name, realm = pcall(UnitName, "player")
  if not okn or HPI.IsSecret(name) or HPI.IsSecret(realm) or type(name) ~= "string" or name == "" then return nil end
  if type(realm) ~= "string" or realm == "" then realm = HPI.Plain(HPI.Safe(GetNormalizedRealmName), "string") end
  local key = HPI.Key(name, realm)
  if key then HPI.ownKey = key end
  return key
end



function HPI.OwnKeys()
  local forms = {}
  local key = HPI.OwnKey()
  if key then forms[#forms + 1] = key end
  local okn, name = pcall(UnitName, "player")
  if okn and type(name) == "string" and not HPI.IsSecret(name) and name ~= "" then
    local C = HPI.Global("Constants")
    local c = type(C) == "table" and C.CharacterNameSeparatorConsts
    local sep = type(c) == "table" and type(c.CHARACTERNAME_SURNAME_SEPARATOR) == "string" and
      c.CHARACTERNAME_SURNAME_SEPARATOR or " "
    local i = sep ~= "" and string.find(name, sep, 1, true)
    if i then forms[#forms + 1] = string.sub(name, 1, i - 1) .. "-" .. string.sub(name, i + #sep) end
    forms.raw = name
  end
  return forms
end



HPI.CLASS_HEX = { WARRIOR = "c79c6e", PALADIN = "f58cba", HUNTER = "abd473", ROGUE = "fff569", PRIEST = "ffffff",
  SHAMAN = "0070de", MAGE = "69ccf0", WARLOCK = "9482c9", DRUID = "ff7d0a" }
function HPI.ClassHex(class) return HPI.CLASS_HEX[class] or "ffffff" end
function HPI.ColorName(name, class) return "|cff" .. HPI.ClassHex(class) .. tostring(name or "?") .. "|r" end


function HPI.DayText(t)
  if type(t) ~= "number" then return "?" end
  local d = (type(date) == "function" and date) or (os and os.date)
  local ok, s = pcall(d, "%d %b", t)
  if not ok or type(s) ~= "string" then return "?" end
  return (s:gsub("^0", ""))
end
