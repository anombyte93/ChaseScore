

















local ADDON, HPI = ...





HPI.GUILD_QUALIFY = 10
HPI.GUILD_TOP, HPI.GUILD_RANKED, HPI.GUILD_ILVL_TOP, HPI.GUILD_MIN = 10, 10, 10, 10

local WHITE, GREY, DIM, GOLD, GREEN, YELLOW, RED = "ffffff", "8a8a8a", "a0a0a0", "ffd100", "40ff40", "e0c040", "ff6060"
local CROWN = "Interface\\GroupFrame\\UI-Group-LeaderIcon"
local DOT = " \194\183 "
HPI.NATIVE_RECORDS = 3
HPI.NATIVE_MAX = 30

local function num(v) return type(v) == "number" and v == v end
local function str(v) return type(v) == "string" and v ~= "" end
local function c(hex, s) return "|cff" .. (hex or WHITE) .. tostring(s) .. "|r" end
local function settings() return HPI.db and HPI.db.settings or HPI.DEFAULTS.settings end


do
  local D = HPI.DEFAULTS and HPI.DEFAULTS.settings
  if D then
    D.tooltipBox = false
    D.guildColor = true
    D.inspect60First = true
    D.inspectFast = true
    D.inspectFreshMin = 300
  end
  local S = HPI.SETTING_SPEC
  if S then
    S.tooltipBox, S.guildColor, S.inspect60First, S.inspectFast = { kind = "bool" }, { kind = "bool" }, { kind = "bool" },
      { kind = "bool" }
    S.inspectFreshMin = { kind = "num", min = 60, max = 3600, step = 60 }
  end
  local O = HPI.SETTING_ORDER
  if O then
    local have = {}
    for _, k in ipairs(O) do have[k] = true end
    for _, k in ipairs({ "tooltipBox", "guildColor", "inspect60First", "inspectFast", "inspectFreshMin" }) do
      if not have[k] then O[#O + 1] = k end
    end
  end
  if type(HPI.SETTINGS_GROUPS) == "table" then
    local have = false
    for _, g in ipairs(HPI.SETTINGS_GROUPS) do if g.id == "pin23" then have = true end end
    if not have then
      HPI.SETTINGS_GROUPS[#HPI.SETTINGS_GROUPS + 1] = { id = "pin23", head = "Hover, guilds and inspect", col = 1,
        items = { { key = "tooltipBox" }, { key = "guildColor" }, { key = "inspect60First" }, { key = "inspectFast" },
          { key = "inspectFreshMin" } } }
    end
  end
  local HELP = {
    tooltipBox = { "Separate hover box", "Puts the " .. HPI.BRAND .. " lines in their own dark box under the game's " ..
      "tooltip, as before.", "The old box under the tooltip.", HPI.BRAND .. ", enchants and records go inside the " ..
      "game's own tooltip." },
    guildColor = { "Colour guild names", "Colours a guild's name by the average " .. HPI.BRAND .. " of its top " ..
      HPI.GUILD_TOP .. " players you have seen.", "Gold the best guild, then pink, orange, purple, blue, green, grey, " ..
      "as Warcraft Logs colours a parse. Under " .. HPI.GUILD_RANKED .. " seen it says how many.",
      "Guild names keep the game's colour." },
    inspect60First = { "Read level 60s first", "The background inspect reads every level 60 near you before anyone " ..
      "else.", "Level 60s never read, then 60s read long ago, then everyone else.", "Anyone near, never-read first." },
    inspectFast = { "Inspect as fast as the game allows", "Keeps a few players waiting and reads one every 1.5 s, the " ..
      "game's own limit.", "About one player every 1.5 s while unread players are near.",
      "One player every 5 s, as before." },
    inspectFreshMin = { "Read a player again after", "When everyone near has been read, players read longer ago " ..
      "than this are read again (gear changes).", nil, nil, "5 min by default." },
  }
  local orig = HPI.SettingHelp
  HPI.SettingHelp = function(id)
    local h = HELP[id]
    if not h then return orig and orig(id) or nil end
    local d = HPI.DEFAULTS and HPI.DEFAULTS.settings and HPI.DEFAULTS.settings[id]
    local kind = (HPI.SETTING_SPEC and HPI.SETTING_SPEC[id] and HPI.SETTING_SPEC[id].kind) or "bool"
    local default = kind == "bool" and (d and "on" or "off") or (num(d) and (math.floor(d / 60 + 0.5) .. " min") or "-")
    return { label = h[1], what = h[2], on = h[3], off = h[4], more = h[5], kind = kind, default = default }
  end
end


do
  local build, refresh = HPI.SettingsBuild, HPI.SettingsRefresh
  local function paint(page)
    for _, g in ipairs(type(page) == "table" and page.groups or {}) do
      local q = type(g) == "table" and rawget(g, "queueText")
      if g.id == "pin23" and type(q) == "table" then
        local ok, line = pcall(HPI.QueueLine)
        local group = HPI.GroupInspectSummary and HPI.GroupInspectSummary()
        if group then ok, line = true, group end
        pcall(q.SetText, q, ok and line and c(GREY, line) or "")
      end
    end
  end
  if type(build) == "function" then
    HPI.SettingsBuild = function(page, ...)
      local r = { build(page, ...) }
      for _, g in ipairs(type(page) == "table" and page.groups or {}) do
        if g.id == "pin23" and rawget(g, "queueText") == nil and g.CreateFontString then
          g.queueText = g:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
          if g.title then g.queueText:SetPoint("LEFT", g.title, "RIGHT", 8, 0) end
          local acc = 0
          if g.SetScript then
            HPI.PerfFrame(g, "NativeTip")
            g:SetScript("OnUpdate", function(_, dt)
              acc = acc + (tonumber(dt) or 0)
              if acc >= 1 then acc = 0; paint(page) end
            end)
          end
        end
      end
      paint(page)
      return unpack(r)
    end
  end
  if type(refresh) == "function" then
    HPI.SettingsRefresh = function(page, ...)
      local r = { refresh(page, ...) }
      paint(page)
      return unpack(r)
    end
  end
  HPI.NativeQueuePaint = paint
end


function HPI.NativeWanted()
  local st = settings()
  return st.tooltip ~= false and st.tooltipBox ~= true
end


function HPI.ShortAge(sec)
  if not num(sec) or sec < 0 then sec = 0 end
  if sec < 3600 then return math.max(1, math.floor(sec / 60)) .. "m" end
  if sec < 48 * 3600 then return math.floor(sec / 3600) .. "h" end
  return math.floor(sec / 86400) .. "d"
end

local STAT_SHORT = { STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit",
  ATTACK_POWER = "AP", SPELL_POWER = "Spell power", HEALING = "Healing", CRIT = "Crit", HIT = "Hit", DEFENSE = "Defense",
  ARMOR = "Armor", AP_TOTAL = "Total AP" }

function HPI.RecordShort(id)
  if not str(id) then return nil end
  local kind, class, x = id:match("^(%a+):([^:]+):(.+)$")
  if kind == "points" then return "#1 " .. (HPI.SpecLabel and HPI.SpecLabel(class, x) or x) end
  if kind == "ilvl" then return "#1 iLvl" end
  if kind == "stat" then return "#1 " .. (STAT_SHORT[x] or (HPI.RECORD_WORD and HPI.RECORD_WORD[x]) or x) end
  return nil
end





local function recVal(tok, v)
  if not num(v) then return nil end
  if tok == "points" then return HPI.Thousands(HPI.CapScore(v)) end
  if tok == "ilvl" then return (string.format("%.1f", math.floor(v * 10 + 0.5) / 10)) end
  if HPI.SrcValText then return HPI.SrcValText(tok, v) end
  return tostring(math.floor(v + 0.5))
end
function HPI.RecordValueText(id, self)
  if not str(id) then return nil end
  local kind, class, x = id:match("^(%a+):([^:]+):(.+)$")
  local R = HPI.db and HPI.db.records
  if not (kind and type(R) == "table") then return nil end
  local row, tok
  if kind == "stat" then
    row, tok = type(R.class) == "table" and type(R.class[class]) == "table" and R.class[class][x] or nil, x
  elseif kind == "points" or kind == "ilvl" then
    local e = type(R.spec) == "table" and R.spec[class .. ":" .. x] or nil
    row, tok = type(e) == "table" and e[kind] or nil, kind
  end
  local v = type(row) == "table" and row.v or nil
  local text = recVal(tok, v)
  if not text or self then return text end
  local okc, own = pcall(function() return HPI.OwnCard and HPI.OwnCard() end)
  own = okc and type(own) == "table" and not own.partial and own or nil
  if kind == "stat" then
    if own and own.class == class then
      local mine = HPI.RecordStatValue and HPI.RecordStatValue(own, tok) or (type(own.totals) == "table" and own.totals[tok])
      local m = recVal(tok, num(mine) and mine or 0)
      if m then text = text .. " (you " .. m .. ")" end
    end
    return text
  end
  if own and own.class == class and own.spec == x and not own.guessed then
    local m = recVal(tok, kind == "points" and own.points or own.ilvl)
    if m then return text .. " (you " .. m .. ")" end
  end
  if kind == "points" then
    local b = HPI.RecIdx and HPI.RecIdx.spec and HPI.RecIdx.spec[class .. ":" .. x]
    local arr = type(b) == "table" and b.arr or {}
    for _, a in ipairs(arr) do
      if num(a) and a < v - 1e-9 then return text .. " (#2 " .. recVal("points", a) .. ")" end
    end
  end
  return text
end

function HPI.RecordLineText(r, now, self)
  local held = r.since and (DOT .. HPI.ShortAge(now - r.since)) or ""
  local val = HPI.RecordValueText(r.id, self)
  return HPI.RecordIcons(r.id, false) .. " " .. c(GOLD, (HPI.RecordShort(r.id) or "Record") .. (val and (" " .. val) or "") .. held)
end


function HPI.RecordIcons(id, former)
  local out = ""
  if type(HPI.BadgeIcon) == "function" then
    if not former then
      local ok, s = pcall(HPI.BadgeIcon, "crown")
      if ok and str(s) then out = s end
    end
    local b = id
    if type(HPI.BadgeFor) == "function" then
      local okb, bb = pcall(HPI.BadgeFor, { id = id, former = former })
      if okb and type(bb) == "table" then b = bb end
    end
    local ok, s = pcall(HPI.BadgeIcon, b)
    if ok and str(s) then out = out .. s end
    if out ~= "" then return out end
  end
  if former then return "|T" .. CROWN .. ":0:0:0:0:16:16:0:16:0:16:130:130:130|t" end
  return "|T" .. CROWN .. ":0|t"
end


local KIND_ORDER = { points = 1, ilvl = 2, stat = 3 }
function HPI.NativeRecords(key, guid, now)
  local db = HPI.db
  local out = { cur = {}, former = {} }
  if not (db and type(db.records) == "table" and key and HPI.TitlesSync) then return out end
  local okT, T = pcall(HPI.TitlesSync, db, now)
  if not okT or type(T) ~= "table" then return out end
  local MIN = HPI.REC_MIN_SEEN or 5
  local by = type(T.by) == "table" and T.by[key] or nil
  local held = {}
  for id, k in pairs(type(T.cur) == "table" and T.cur or {}) do
    if k == key then
      local kind, cl, x = tostring(id):match("^(%a+):([^:]+):(.+)$")
      local n
      if kind == "stat" then n = HPI.ClassCount and HPI.ClassCount(HPI.RecIdx, cl) or 0
      else n = HPI.SpecCount and HPI.SpecCount(HPI.RecIdx, cl, x) or 0 end
      held[id] = true
      if kind and n >= MIN then
        local e = by and by[id]
        out.cur[#out.cur + 1] = { id = id, kind = kind, since = e and num(e.s) and e.s or nil }
      end
    end
  end
  for id, e in pairs(by or {}) do
    if type(e) == "table" and num(e.l) and not held[id] then
      out.former[#out.former + 1] = { id = id, since = num(e.s) and e.s or nil, lost = e.l, former = true }
    end
  end
  table.sort(out.cur, function(a, b)
    if a.kind ~= b.kind then return (KIND_ORDER[a.kind] or 9) < (KIND_ORDER[b.kind] or 9) end
    return a.id < b.id
  end)
  table.sort(out.former, function(a, b) if a.lost ~= b.lost then return a.lost > b.lost end return a.id < b.id end)
  return out
end


function HPI.EnchantSummary(card)
  if type(card) ~= "table" then return nil end
  local bis, other, empty, total = 0, 0, 0, 0
  if type(card.ed) == "table" then
    for _, e in pairs(card.ed) do
      if type(e) == "table" then
        total = total + 1
        if e.m then empty = empty + 1 elseif e.b == 0 then bis = bis + 1 else other = other + 1 end
      end
    end
  elseif num(card.x) and num(card.y) then
    total, empty, other = card.y, card.y - card.x, card.x
  end
  if total == 0 then return nil end
  local hasBest = type(card.ed) == "table"
  local parts = {}
  if hasBest then parts[#parts + 1] = c(bis > 0 and GREEN or DIM, bis .. "/" .. total .. " BiS") end
  parts[#parts + 1] = c(other > 0 and YELLOW or DIM, other .. "/" .. total .. (hasBest and " other" or " enchanted"))
  parts[#parts + 1] = c(empty > 0 and RED or DIM, empty .. " empty")
  return c(WHITE, "Enchants: ") .. table.concat(parts, c(GREY, DOT)), { bis = bis, other = other, empty = empty,
    total = total }
end

local function hasItems(p)
  local items = p and type(p.inspect) == "table" and p.inspect.items
  return type(items) == "table" and next(items) ~= nil
end



do
  local unitLines = HPI.UnitLines
  HPI.UnitLines = function(unit, ...)
    local lines = unitLines(unit, ...)
    local reason = HPI.GroupInspectLine and HPI.GroupInspectLine(unit)
    if not reason then return lines end
    local out = {}
    for _, row in ipairs(lines or {}) do out[#out + 1] = row end
    out[#out + 1] = { text = reason, hex = GREY }
    return out
  end
end



function HPI.NativeLines(unit, shift)
  if not HPI.db then return nil end
  local diag = HPI.GroupInspectLine and HPI.GroupInspectLine(unit)
  local function diagnosticOnly() if diag then return { { text = diag, hex = GREY } } end end
  local guid = HPI.Plain(HPI.Safe(UnitGUID, unit), "string")
  if not guid or HPI.Safe(UnitIsPlayer, unit) ~= true then return diagnosticOnly() end
  local me = HPI.PlayerGUID and HPI.PlayerGUID()
  local self = me ~= nil and guid == me
  local key, p, card, level
  if self then
    key = HPI.OwnKey and HPI.OwnKey() or nil
    card = HPI.OwnCard and HPI.OwnCard() or nil
    level = HPI.Plain(HPI.Safe(UnitLevel, "player"), "number")
  else
    local id = HPI.Identity(unit)
    if not id then return diagnosticOnly() end
    key = id.key or (HPI.KeyForGUID and HPI.KeyForGUID(guid))
    p = key and HPI.db.players[key] or nil
    level = id.level or (p and p.level)
    if p and hasItems(p) and HPI.CardFor then
      local ok, cd = pcall(HPI.CardFor, p, HPI.CardOpts and HPI.CardOpts() or {})
      card = ok and cd or nil
    end
  end
  local lines = {}
  local function add(text, hex, right, rhex) lines[#lines + 1] = { text = text, hex = hex, right = right, rhex = rhex } end
  local now = HPI.Now()
  local guild = HPI.Plain(HPI.Safe(GetGuildInfo, unit), "string") or (p and str(p.guild) and p.guild) or nil
  local ctx = { key = key, guid = guid, guild = guild, self = self }


  local ilvlR
  if type(card) == "table" and num(card.ilvl) then
    ilvlR = "iLvl " .. (card.ilvlPartial and "~" or "") .. (HPI.IlvlText and HPI.IlvlText(card.ilvl) or tostring(card.ilvl))
  end
  if type(card) == "table" and num(card.points) and not card.partial then
    local hex, pct, few = HPI.RatScoreHexFor(HPI.ScoreRaw(card), card.class, card.spec, level or card.lv)
    if card.guessed then hex, pct, few = GREY, nil, true end
    local rank, n
    if not card.guessed and HPI.RankForCard then
      local ok, r, nn = pcall(HPI.RankForCard, card, guid, (not self) and p or nil, key)
      if ok then rank, n = r, nn end
    end
    local spec = HPI.SpecLabel and HPI.SpecLabel(card.class, card.spec) or tostring(card.spec)
    local text = c(hex, HPI.BRAND .. " " .. HPI.Thousands(HPI.ShowCard(card, level)) .. HPI.LevelWords(level or card.lv))
    if num(rank) then text = text .. c(DIM, DOT .. "#" .. rank .. " " .. spec)
    else text = text .. c(DIM, DOT .. spec .. (card.guessed and "?" or "")) end
    if few and not card.guessed then text = text .. c(GREY, " (few seen)") end
    add(text, nil, ilvlR, WHITE)
    ctx.rank, ctx.n, ctx.pct = rank, n, pct
    if not card.guessed then
      local v = HPI.RankValue and HPI.RankValue(p or {}, card) or HPI.ScoreRaw(card)
      ctx.value = num(v) and v or HPI.ScoreRaw(card)
    end
  elseif type(card) == "table" and card.partial then
    add(c(GREY, HPI.BRAND .. ": reading their gear"), nil, ilvlR, DIM)
  elseif diag then
    add(diag, GREY); diag = nil
  elseif not self and HPI.IsQueued and HPI.IsQueued(guid) then
    add(c(GREY, HPI.BRAND .. ": inspecting soon"))
  elseif not self and p and hasItems(p) then
    add(c(GREY, HPI.BRAND .. " after the fight"))
  else
    add(c(GREY, HPI.BRAND .. " not known yet"))
  end
  if diag then add(diag, GREY) end

  local ench = HPI.EnchantSummary(card)
  if ench then add(ench) end

  local recs = HPI.NativeRecords(key, guid, now)
  local maxCur = shift and 8 or HPI.NATIVE_RECORDS
  for i, r in ipairs(recs.cur) do
    if i > maxCur then add(c(GOLD, "+" .. (#recs.cur - maxCur) .. " more records")); break end
    add(HPI.RecordLineText(r, now, self))
  end
  local maxFormer = shift and 3 or 1
  for i, r in ipairs(recs.former) do
    if i > maxFormer then break end
    add(HPI.RecordIcons(r.id, true) .. " " .. c(GREY, (HPI.RecordShort(r.id) or "Record") .. DOT .. "former, lost " ..
      HPI.ShortAge(now - r.lost) .. " ago"))
  end
  ctx.records = #recs.cur

  if key and HPI.FCTipLine then
    local okf, fl = pcall(HPI.FCTipLine, key)
    if okf and type(fl) == "table" then lines[#lines + 1] = fl end
  end

  if not self and key and HPI.ProfsNativeLine then
    local okp, pl = pcall(HPI.ProfsNativeLine, key, p, now)
    if okp and type(pl) == "table" then lines[#lines + 1] = pl end
  end

  if not self and key and HPI.ReviewLine then
    local okr, rl = pcall(HPI.ReviewLine, key, shift and 120 or 60)
    if okr and type(rl) == "table" then lines[#lines + 1] = rl end
  end

  local with
  if not self and key and HPI.db.settings.interactHover ~= false and HPI.InteractSummaryFor then
    local oks, sm = pcall(HPI.InteractSummaryFor, key, now)
    if oks and type(sm) == "table" and sm.any then with = sm end
  end
  if not shift then
    if with and HPI.InteractShortLine then
      local okl, l = pcall(HPI.InteractShortLine, with, now)
      if okl and type(l) == "table" then lines[#lines + 1] = l elseif okl and type(l) == "string" then add(l, DIM) end
    end
    return lines, ctx
  end
  if with and HPI.InteractRows then
    local okr, rows = pcall(HPI.InteractRows, with, now)
    if okr and type(rows) == "table" then for _, r in ipairs(rows) do lines[#lines + 1] = r end end
  end


  if num(ctx.rank) and num(ctx.n) then
    local w = HPI.PercentileWords and HPI.PercentileWords(ctx.pct)
    add(c(DIM, "#" .. ctx.rank .. " of " .. ctx.n .. " seen" .. (w and (DOT .. w .. " of level 60s") or "")))
  end
  local gs = guild and HPI.GuildStat and HPI.GuildStat(guild)
  if gs then
    local gt = "Guild " .. HPI.BRAND .. " " .. HPI.Thousands(HPI.CapScore(gs.avg)) .. ", top " .. gs.n
    if gs.ranked then gt = gt .. DOT .. "#" .. gs.rank .. " of " .. gs.of .. " guilds"
    else gt = gt .. " of " .. gs.seen .. " seen (" .. HPI.GUILD_RANKED .. " to rank)" end
    add(c(gs.hex or DIM, gt))
  end
  if type(card) == "table" and HPI.EnchantRows then
    local ok, er = pcall(HPI.EnchantRows, card)
    if ok and type(er) == "table" then for _, r in ipairs(er) do lines[#lines + 1] = r end end
  end

  local function more(fname, ...)
    if not (key and type(HPI[fname]) == "function") then return end
    local ok, rows = pcall(HPI[fname], ...)
    if ok and type(rows) == "table" then for _, r in ipairs(rows) do lines[#lines + 1] = r end end
  end
  if not self then
    more("VetShiftRows", key, now)

    if HPI.IntelView and HPI.IntelRows then
      local id = HPI.Identity(unit)
      local okv, v = pcall(HPI.IntelView, unit, id, p, key, true)
      if okv and v then more("IntelRows", v) end
    end
  end
  if type(card) == "table" and HPI.TotalsRows then
    local ok, tr = pcall(HPI.TotalsRows, card, { own = (not self) and HPI.OwnCard and HPI.OwnCard() or nil, self = self })
    if ok and type(tr) == "table" then for _, r in ipairs(tr) do lines[#lines + 1] = r end end
  end
  while #lines > HPI.NATIVE_MAX do table.remove(lines) end
  return lines, ctx
end


local function rgb(hex) if HPI.RGB then return HPI.RGB(hex or WHITE) end return 1, 1, 1 end


function HPI.NativeGuildLine(tooltip, guild, value)
  if not str(guild) or settings().guildColor == false then return false end
  local hex = HPI.GuildHex and HPI.GuildHex(guild)
  if not hex then return false end
  local name = tooltip.GetName and tooltip:GetName()
  if not str(name) then return false end
  local n = tonumber(HPI.Safe(tooltip.NumLines, tooltip)) or 0
  for i = 2, math.min(n, 4) do
    local fs = _G[name .. "TextLeft" .. i]
    local t = fs and HPI.Plain(HPI.Safe(fs.GetText, fs), "string")
    if t and t:find(guild, 1, true) and not t:find("|cff", 1, true) then

      local mark
      local okp, rk, of = pcall(HPI.GuildPlace or function() end, guild, value)
      if okp and num(rk) and num(of) then mark = "#" .. rk .. " in guild of " .. of
      else
        local e = HPI.GuildStat and HPI.GuildStat(guild)
        mark = e and num(e.seen) and ("(" .. e.seen .. " seen)") or ""
      end
      pcall(fs.SetText, fs, t .. (mark ~= "" and (" " .. c(GREY, mark)) or ""))
      pcall(fs.SetTextColor, fs, rgb(hex))
      return true
    end
  end
  return false
end

local function shiftDown() return HPI.Safe(IsShiftKeyDown) == true end

function HPI.NativeTipAdd(tooltip, unit)
  if not tooltip or type(unit) ~= "string" then return false end
  local guid = HPI.Plain(HPI.Safe(UnitGUID, unit), "string")
  if not guid and not (HPI.GroupInspectLine and HPI.GroupInspectLine(unit)) then return false end
  local mark = guid or ("group:" .. unit)


  local count = function() return tonumber(HPI.Safe(tooltip.NumLines, tooltip)) or 0 end
  local n0 = tooltip.hpiNativeN
  if tooltip.hpiNative == mark and type(n0) == "number" and n0 > 0 and count() >= n0 then return false end
  local shift = shiftDown()
  local lines, ctx = HPI.NativeLines(unit, shift)
  if not lines then return false end
  tooltip.hpiNative = mark
  if ctx and ctx.guild then pcall(HPI.NativeGuildLine, tooltip, ctx.guild, ctx.value) end
  for _, l in ipairs(lines) do
    local r, g, b = rgb(l.hex or WHITE)
    if l.right then
      local rr, rg, rb = rgb(l.rhex or WHITE)
      tooltip:AddDoubleLine(l.text, l.right, r, g, b, rr, rg, rb)
    else
      tooltip:AddLine(l.text, r, g, b, false)
    end
  end
  pcall(tooltip.Show, tooltip)
  tooltip.hpiNativeN = count()
  return true
end


do
  local hook = HPI.HookTooltip
  HPI.HookTooltip = function(...)
    local r = { pcall(hook, ...) }
    if HPI.nativeHooked or not GameTooltip then return unpack(r, 2) end
    HPI.nativeHooked = true
    local function clear(self) self.hpiNative, self.hpiNativeN = nil, nil end
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", clear)
    pcall(GameTooltip.HookScript, GameTooltip, "OnHide", clear)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("MODIFIER_STATE_CHANGED")
    HPI.PerfFrame(ev, "NativeTip")
    ev:SetScript("OnEvent", function(_, _, k)
      if k ~= "LSHIFT" and k ~= "RSHIFT" then return end
      if not HPI.NativeWanted() or HPI.Safe(GameTooltip.IsShown, GameTooltip) ~= true then return end
      local _, u = HPI.Safe(GameTooltip.GetUnit, GameTooltip)
      if type(u) == "string" and GameTooltip.SetUnit then
        GameTooltip.hpiNative = nil
        pcall(GameTooltip.SetUnit, GameTooltip, u)
      end
    end)
    HPI.nativeModFrame = ev
    return unpack(r, 2)
  end
end
