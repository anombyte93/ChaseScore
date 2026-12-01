 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
local ADDON, HPI = ...

local LA = { PREFIX = "RSZ1", LS_PREFIX = "LayerSwap", ASK_GAP = 30, ASK_WINDOW = 600, ASK_MAX = 5, ZONE_GAP = 60,
  WHO_GAP = 30, WHO_WAIT = 10, IN_GAP = 30, IN_WINDOW = 600, IN_MAX = 5, ANSWER_WAIT = 60, MOVE_WAIT = 90,
  PROMPT_TTL = 60, MAX_ZONE = 48, ANSWER_GAP = 30 }
HPI.LayerAsk = LA
local Z = HPI.Zones

local function num(v) return type(v) == "number" and v == v end
local function str(v) return type(v) == "string" and v ~= "" and not HPI.IsSecret(v) end

 
local function clean(s, max)
  if not str(s) then return "" end
  s = s:gsub("|", "/"):gsub("[%c]", "")
  if #s > (max or LA.MAX_ZONE) then s = s:sub(1, max or LA.MAX_ZONE) end
  return s
end
function LA.JoinMsg(zone) return "1|J|" .. clean(zone) end
function LA.ZoneMsg(zone) return "1|Q|" .. clean(zone) end
function LA.AnswerMsg(zone, level, profCode, accepts)
  return "1|H|" .. clean(zone) .. "|" .. (num(level) and math.floor(level) or "") .. "|" .. clean(profCode, 40) .. "|" ..
    (accepts and "a" or "")
end
function LA.ReplyMsg(kind, why) return "1|" .. kind .. (why and ("|" .. clean(why, 12)) or "") end

 
function LA.Parse(text)
  if type(text) ~= "string" or #text > 255 or HPI.IsSecret(text) then return nil end
  local f = {}
  for part in (text .. "|"):gmatch("([^|]*)|") do f[#f + 1] = part end
  if f[1] ~= "1" then return nil end
  local k = f[2]
  if k == "J" or k == "Q" then
    if #f ~= 3 or f[3] == "" or #f[3] > LA.MAX_ZONE then return nil end
    return { kind = k, zone = f[3] }
  elseif k == "H" then
    if #f ~= 6 or f[3] == "" or #f[3] > LA.MAX_ZONE then return nil end
    local lv = tonumber(f[4])
    return { kind = "H", zone = f[3], level = (lv and lv >= 1 and lv <= 60) and lv or nil,
      profs = Z.ProfDecode(f[5]), accepts = f[6] == "a" }
  elseif k == "K" or k == "N" then
    if #f ~= 2 then return nil end
    return { kind = k }
  elseif k == "B" then
    if #f ~= 3 or #f[3] > 12 then return nil end
    return { kind = "B", why = f[3] }
  end
  return nil
end

 
function LA.RateWait(times, now, gap, window, max)
  local keep = {}
  for _, t in ipairs(times) do if now - t < window then keep[#keep + 1] = t end end
  for i = #times, 1, -1 do times[i] = nil end
  for i, t in ipairs(keep) do times[i] = t end
  local wait = 0
  local last = times[#times]
  if last and now - last < gap then wait = gap - (now - last) end
  if #times >= max then wait = math.max(wait, window - (now - times[1])) end
  return math.ceil(wait)
end

 
function LA.KindOf(user)
  if type(user) ~= "table" or not str(user.s) then return nil end
  if num(user.rs) or num(user.rsz) then return "rs" end
  if num(user.ls) then return "ls" end
  return nil
end

 
local st = { asks = {}, zoneAsks = {}, whoTimes = {}, inTimes = {}, inBy = {}, answered = {}, pending = nil,
  prompt = nil, who = nil, status = nil, statusAt = nil, sent = {} }
LA.st = st
function HPI.LayerAskState() return st end
function LA.Reset()
  st.asks, st.zoneAsks, st.whoTimes, st.inTimes, st.inBy, st.answered = {}, {}, {}, {}, {}, {}
  st.pending, st.prompt, st.who, st.status, st.statusAt, st.sent = nil, nil, nil, nil, nil, {}
  if LA.frame then LA.frame:Hide() end
end

local function clock() return HPI.Clock() end
local function say(text)
  st.status, st.statusAt = text, clock()
  if HPI.ZonesRefresh then HPI.ZonesRefresh() end
end
function LA.Status() return st.status, st.statusAt end

 
local function inCombat()
  return HPI.Safe(InCombatLockdown) == true or HPI.Safe(UnitAffectingCombat, "player") == true
end
local function homeArg() return rawget(_G, "LE_PARTY_CATEGORY_HOME") end
local function grouped() return HPI.Safe(IsInGroup, homeArg()) == true or HPI.Safe(IsInRaid, homeArg()) == true end
local function leader() return HPI.Safe(UnitIsGroupLeader, "player") == true end
local function zoneNow()
  local z = HPI.Plain(HPI.Safe(GetRealZoneText), "string")
  return z ~= "" and z or nil
end
local function inInstance() return HPI.Safe(IsInInstance) == true end
local function answersOn()
  local zf = Z.DB()
  return zf ~= nil and zf.answer == true
end
function LA.AnswersOn() return answersOn() end
function LA.SetAnswers(on)
  local zf = Z.DB()
  if zf then zf.answer = on and true or false end
  return answersOn()
end

 
 
function LA.Register()
  if LA.registered then return end
  local reg = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or rawget(_G, "RegisterAddonMessagePrefix")
  if type(reg) ~= "function" then return end
  LA.registered = true
  pcall(reg, LA.PREFIX)
  pcall(reg, LA.LS_PREFIX)  
end

local function send(text, channel, target)
  LA.Register()
  local f = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or rawget(_G, "SendAddonMessage")
  if type(f) ~= "function" or #text > 255 then return false end
  local ok, res = pcall(f, LA.PREFIX, text, channel, target)
  if not ok then return false end
  st.sent[#st.sent + 1] = { text = text, channel = channel, target = target }
  while #st.sent > 30 do table.remove(st.sent, 1) end
  return res ~= false
end

local function isOwn(sender)
  local n = Z.Norm(sender)
  if not n then return true end
  local forms = HPI.OwnKeys and HPI.OwnKeys() or {}
  for _, k in ipairs(forms) do
    local f = Z.Norm(k)
    if f == n or (f and f:match("^(.+)%-[^%-]+$") == n) then return true end
  end
  return forms.raw ~= nil and Z.Norm(forms.raw) == n
end
LA.IsOwn = isOwn

local function displayName(sender)
  return (HPI.SenderName and HPI.SenderName(sender)) or tostring(sender)
end

 
local function promptFrame()
  if LA.frame then return LA.frame end
  if type(CreateFrame) ~= "function" or not HPI.UIChip then return nil end
  local f = CreateFrame("Frame", "ChaseScoreLayerAsk", UIParent)
  f:SetSize(400, 104)
  f:SetPoint("TOP", UIParent, "TOP", 0, -150)
  pcall(f.SetFrameStrata, f, "DIALOG")
  f.bg = HPI.UISolid(f:CreateTexture(nil, "BACKGROUND"), { 0.06, 0.05, 0.04, 0.95 })
  f.bg:SetAllPoints(f)
  f.edge = HPI.UISolid(f:CreateTexture(nil, "BORDER"), { 0.85, 0.68, 0.18, 0.9 })
  f.edge:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  f.edge:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
  f.edge:SetHeight(2)
  f.title = HPI.UIText(f, "GameFontNormalSmall", "LEFT")
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -8)
  f.title:SetText(HPI.BRAND .. " layer ask")
  f.text = HPI.UIText(f, "GameFontHighlightSmall", "LEFT")
  f.text:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -24)
  f.text:SetWidth(380)
  pcall(f.text.SetWordWrap, f.text, true)
  f.a = HPI.UIChip(f, "", 110, 20, function() LA.PromptClick("a") end)
  f.a:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 8)
  f.b = HPI.UIChip(f, "", 110, 20, function() LA.PromptClick("b") end)
  f.b:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 8)
  if HPI.Hoverable then
    HPI.Hoverable(f.a, function() return st.prompt and st.prompt.a or "" end,
      function() return st.prompt and st.prompt.aHelp or nil end, nil, { hint = "Click" })
    HPI.Hoverable(f.b, function() return st.prompt and st.prompt.b or "" end,
      function() return st.prompt and st.prompt.bHelp or nil end, nil, { hint = "Click" })
  end
  f:Hide()
  LA.frame = f
  return f
end

 
function LA.PromptShow(p)
  st.prompt = p
  p.at = clock()
  local f = promptFrame()
  if f then
    f.text:SetText(p.text)
    if f.a.label then f.a.label:SetText(p.a) end
    if f.b.label then f.b.label:SetText(p.b) end
    f:Show()
  end
  if p.ttl then
    HPI.After(p.ttl, function()
      if st.prompt == p then
        st.prompt = nil
        if LA.frame then LA.frame:Hide() end
        if p.onTimeout then pcall(p.onTimeout) end
      end
    end)
  end
  return f
end
function LA.PromptClick(which)
  local p = st.prompt
  if not p then return false end
  st.prompt = nil
  if LA.frame then LA.frame:Hide() end
  local fn = which == "a" and p.aFn or p.bFn
  if fn then pcall(fn) end
  return true
end
function LA.PromptShown() return st.prompt ~= nil and st.prompt or nil end

 
 
function LA.AskJoin(row)
  local now = clock()
  local user = type(row) == "table" and row.user
  if LA.KindOf(user) ~= "rs" then return false, "They are not known to run " .. HPI.BRAND .. "." end
  if inCombat() then return false, "Not in a fight." end
  if grouped() then return false, "Leave your group first: they can only invite you when you are not in one." end
  local wait = LA.RateWait(st.asks, now, LA.ASK_GAP, LA.ASK_WINDOW, LA.ASK_MAX)
  if wait > 0 then return false, "Wait " .. wait .. " s (at most 1 ask per 30 s and 5 per 10 min)." end
  local z = zoneNow() or row.zone or ""
  if not send(LA.JoinMsg(z), "WHISPER", user.s) then return false, "The game did not send it." end
  st.asks[#st.asks + 1] = now
  local p = { to = user.s, key = row.key, name = row.name or displayName(user.s), at = now, state = "asked", zone = z }
  st.pending = p
  say("Asked " .. p.name .. " to invite you onto their layer. Waiting for their answer.")
  HPI.After(LA.ANSWER_WAIT, function()
    if st.pending == p and p.state == "asked" then
      p.state = "silent"
      say("No answer from " .. p.name .. " in " .. LA.ANSWER_WAIT .. " s: they may be away, offline or on an older " ..
        HPI.BRAND .. ". You can whisper them.")
    end
  end)
  return true
end

 
function LA.Whisper(row)
  local user = type(row) == "table" and row.user
  local to = user and str(user.s) and user.s or nil
  if not to then return false end
  local msg = "Hi, could you invite me so I can join your layer? I leave the group right after."
   
  local tell = rawget(_G, "ChatFrame_SendTell")
  if type(tell) == "function" and pcall(tell, to) then
    local active = rawget(_G, "ChatEdit_GetActiveWindow")
    local eb = type(active) == "function" and select(2, pcall(active)) or nil
    if type(eb) == "table" and type(eb.Insert) == "function" then pcall(eb.Insert, eb, msg) end
    return true
  end
  local open = rawget(_G, "ChatFrame_OpenChat")
  if type(open) == "function" and not to:find(" ", 1, true) then pcall(open, "/w " .. to .. " " .. msg) return true end
  return false
end

local function leaveGroup()
  local f = (C_PartyInfo and C_PartyInfo.LeaveParty) or rawget(_G, "LeaveParty")
  if type(f) == "function" then pcall(f) end
end
LA.LeaveGroup = leaveGroup

local function offerLeave(p, moved)
  p.state = moved and "moved" or "waited"
  LA.PromptShow({ kind = "leave",
    text = moved and ("The game moved you to another layer (" .. (p.name or "their") .. "'s). You can leave the group now.")
      or ("No layer move seen " .. LA.MOVE_WAIT .. " s after you joined " .. (p.name or "them") ..
        "'s group. You may already be on their layer, or the game has not moved you yet."),
    a = "Leave group", b = moved and "Stay in group" or "Keep waiting",
    aHelp = { "Leaves the group. You stay on the layer you are on." },
    bHelp = { moved and "Stays in the group. Leave it yourself when you like." or "Waits a little more." },
    aFn = function() leaveGroup(); p.state = "done"; say("You left the group.") end,
    bFn = function() if moved then p.state = "done" else p.state = "grouped" end end })
end

 
local function reply(to, kind, why) return send(LA.ReplyMsg(kind, why), "WHISPER", to) end

function LA.OnJoinAsk(sender, zone)
  local now = clock()
  if not answersOn() then reply(sender, "B", "off"); return "off" end
  if inCombat() then reply(sender, "B", "combat"); return "combat" end
  if grouped() and not leader() then reply(sender, "B", "group"); return "group" end
  local n = Z.Norm(sender)
  if st.inBy[n] and now - st.inBy[n] < LA.IN_GAP then return "again" end
  st.inBy[n] = now
  if st.prompt then reply(sender, "B", "busy"); return "busy" end
  if LA.RateWait(st.inTimes, now, 0, LA.IN_WINDOW, LA.IN_MAX) > 0 then reply(sender, "B", "busy"); return "busy" end
  st.inTimes[#st.inTimes + 1] = now
  local name = displayName(sender)
  local mine = zoneNow()
  local where = ""
  if str(zone) then where = (mine and zone ~= mine) and (" (they are in " .. zone .. ", you are in " .. mine .. ")")
    or (" (in " .. zone .. ")") end
  LA.PromptShow({ kind = "join", from = sender,
    text = name .. " asks to join your layer" .. where .. ".\nInvite puts them in your group; the game moves them to " ..
      "your layer, then they leave.",
    a = "Invite", b = "Ignore", ttl = LA.PROMPT_TTL,
    aHelp = { "Sends them a group invite. Nothing else is done for you." },
    bHelp = { "Tells them no. They are not invited." },
    aFn = function()
      local f = (C_PartyInfo and C_PartyInfo.InviteUnit) or rawget(_G, "InviteUnit")
      if type(f) == "function" then pcall(f, sender) end
      reply(sender, "K")
      say("Invited " .. name .. ".")
    end,
    bFn = function() reply(sender, "N"); say("Ignored " .. name .. "'s ask.") end })
  return "prompt"
end

 
function LA.AskZone(zone)
  if not str(zone) then return false, "Pick a zone first." end
  local now = clock()
  local wait = LA.RateWait(st.zoneAsks, now, LA.ZONE_GAP, LA.ZONE_GAP, 1)
  if wait > 0 then return false, "Wait " .. wait .. " s (one zone ask a minute)." end
  local chans = {}
  if HPI.Safe(IsInGuild) == true then chans[#chans + 1] = "GUILD" end
  if HPI.Safe(IsInRaid, homeArg()) == true then chans[#chans + 1] = "RAID"
  elseif HPI.Safe(IsInGroup, homeArg()) == true then chans[#chans + 1] = "PARTY" end
  if #chans == 0 then return false, "Not in a guild or a group: no one to ask." end
  local n = 0
  for _, ch in ipairs(chans) do if send(LA.ZoneMsg(zone), ch) then n = n + 1 end end
  if n == 0 then return false, "The game did not send it." end
  st.zoneAsks[#st.zoneAsks + 1] = now
  say("Asked " .. HPI.BRAND .. " users in your " .. table.concat(chans, " and "):lower() .. " who is in " .. zone .. ".")
  return true
end

local function answerZone(sender, zone)
  if not answersOn() or inInstance() then return false end
  local mine = zoneNow()
  if not mine or mine ~= zone then return false end
  local n = Z.Norm(sender)
  local now = clock()
  if st.answered[n] and now - st.answered[n] < LA.ANSWER_GAP then return false end
  st.answered[n] = now
  local level = HPI.Plain(HPI.Safe(UnitLevel, "player"), "number")
  local code = Z.ProfCode(Z.OwnProfs())
  HPI.After(0.5 + (math.random and math.random() * 2 or 1), function()
    send(LA.AnswerMsg(mine, level, code, answersOn()), "WHISPER", sender)
  end)
  return true
end

function LA.WhoZone(zone)
  if not str(zone) then return false, "Pick a zone first." end
  local F = C_FriendList
  if type(F) ~= "table" or type(F.SendWho) ~= "function" then return false, "This client has no /who for addons." end
  local now = clock()
  if st.who and now - st.who.at < LA.WHO_WAIT then return false, "Waiting for the last /who." end
  local wait = LA.RateWait(st.whoTimes, now, LA.WHO_GAP, LA.WHO_GAP, 1)
  if wait > 0 then return false, "Wait " .. wait .. " s (one /who per 30 s)." end
  local ff = rawget(_G, "FriendsFrame")
  local quiet = type(ff) == "table" and HPI.Safe(ff.IsShown, ff) ~= true
  if quiet then pcall(ff.UnregisterEvent, ff, "WHO_LIST_UPDATE") end
  if type(F.SetWhoToUi) == "function" then pcall(F.SetWhoToUi, true) end
  local ok = pcall(F.SendWho, 'z-"' .. clean(zone) .. '"')
  st.whoTimes[#st.whoTimes + 1] = now
  local w = { zone = zone, at = now, quiet = quiet }
  st.who = w
  local function restore()
    if w.restored then return end
    w.restored = true
    if w.quiet and type(ff) == "table" then pcall(ff.RegisterEvent, ff, "WHO_LIST_UPDATE") end
    if type(F.SetWhoToUi) == "function" then pcall(F.SetWhoToUi, false) end
  end
  w.restore = restore
  HPI.After(LA.WHO_WAIT, function()
    if st.who == w then st.who = nil; restore(); say("/who gave no answer in " .. LA.WHO_WAIT .. " s (the game throttles it).") end
  end)
  if not ok then st.who = nil; restore(); return false, "The game did not take the /who." end
  say("/who sent for " .. zone .. ".")
  return true
end

function LA.OnWho()
  local w = st.who
  if not w then return end
  st.who = nil
  local n = Z.ReadWho(HPI.Now())
  if w.restore then w.restore() end
  say("/who: " .. n .. (n == 1 and " player" or " players") .. " online in " .. w.zone .. " (the game lists at most 50).")
end

 
function LA.OnAddon(prefix, text, channel, sender)
  if not HPI.db or not str(prefix) or not str(text) or not str(sender) or not str(channel) then return end
  if channel:match("^BN") or isOwn(sender) then return end
  local now = HPI.Now()
  if prefix == LA.LS_PREFIX then Z.NoteUser(HPI.db, sender, "ls", now); return end
  if prefix == (HPI.Sync and HPI.Sync.PREFIX or "HPI1") then
    local v = text:match("^1|H|([^|]+)|")
    Z.NoteUser(HPI.db, sender, "rs", now, v)
    return
  end
  if prefix ~= LA.PREFIX then return end
  Z.NoteUser(HPI.db, sender, "rsz", now)
  local m = LA.Parse(text)
  if not m then return end
  if m.kind == "J" and channel == "WHISPER" then LA.OnJoinAsk(sender, m.zone)
  elseif m.kind == "Q" then answerZone(sender, m.zone)
  elseif m.kind == "H" and channel == "WHISPER" then
    Z.NoteAnswer(HPI.db, sender, m.zone, m.level, m.profs, now)
    if HPI.ZonesRefresh then HPI.ZonesRefresh() end
  elseif (m.kind == "K" or m.kind == "N" or m.kind == "B") and channel == "WHISPER" then
    local p = st.pending
    if not p or Z.Norm(p.to) ~= Z.Norm(sender) or (p.state ~= "asked" and p.state ~= "silent") then return end
    if m.kind == "K" then p.state = "invited"; say(p.name .. " is inviting you: accept the game's group invite.")
    elseif m.kind == "N" then p.state = "done"; say(p.name .. " said no.")
    else
      p.state = "done"
      local why = { off = "they turned layer asks off", combat = "they are in a fight", group = "they are in a group " ..
        "they do not lead", busy = "they are busy with another ask" }
      say(p.name .. " cannot invite you now: " .. (why[m.why] or "busy") .. ".")
    end
  end
end

function LA.OnChannel(text, sender, channelName)
  if not str(text) or not str(sender) or not str(channelName) then return end
  local c = channelName:lower()
  if c ~= "layer" and c ~= "layerswap" then return end
  if not text:lower():find("inv%s*layer") or isOwn(sender) then return end
  Z.NoteUser(HPI.db, sender, "ls", HPI.Now())
end

function LA.OnGroup()
  local p = st.pending
  if not p or not grouped() then return end
  if p.state == "asked" or p.state == "invited" or p.state == "silent" then
    p.state = "grouped"
    p.joinedAt = clock()
    say("In " .. p.name .. "'s group: waiting for the game to move you to their layer.")
    HPI.After(LA.MOVE_WAIT, function()
      if st.pending == p and p.state == "grouped" and grouped() then offerLeave(p, false) end
    end)
  end
end

function LA.OnMove()
  local p = st.pending
  if p and (p.state == "grouped" or p.state == "invited") and grouped() then offerLeave(p, true) end
end

if type(CreateFrame) == "function" and HPI.IsForever and HPI.IsForever() then
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "CHAT_MSG_ADDON", "CHAT_MSG_CHANNEL", "GROUP_ROSTER_UPDATE", "SHARD_TRANSFER", "WHO_LIST_UPDATE",
    "PLAYER_ENTERING_WORLD" }) do
    pcall(f.RegisterEvent, f, e)
  end
  HPI.PerfFrame(f, "LayerAsk")
  f:SetScript("OnEvent", function(_, ev, ...)
    if ev == "PLAYER_ENTERING_WORLD" then pcall(LA.Register)
    elseif ev == "CHAT_MSG_ADDON" then pcall(LA.OnAddon, ...)
    elseif ev == "CHAT_MSG_CHANNEL" then
      local text, sender, _, _, _, _, _, _, base = ...
      pcall(LA.OnChannel, text, sender, base)
    elseif ev == "GROUP_ROSTER_UPDATE" then pcall(LA.OnGroup)
    elseif ev == "SHARD_TRANSFER" then pcall(LA.OnMove)
    elseif ev == "WHO_LIST_UPDATE" then pcall(LA.OnWho)
    end
  end)
  LA.events = f
end
