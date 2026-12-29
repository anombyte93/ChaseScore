






local ADDON, HPI = ...

local BG = { 0.03, 0.03, 0.05, 0.96 }
local MAX_W, MAX_SHARE = 460, 0.45
local tip, state = nil, {}


function HPI.DisplayContext(unit)
  local id = HPI.Identity(unit)
  if not id then return nil end
  local p = HPI.db and HPI.db.players[id.key]
  local rel, grouped = HPI.ReadRelations(unit, id.guid)
  local ctx = { now = HPI.Now(), sessionStart = HPI.sessionStart, groupedNow = grouped, liveRel = rel,
    allyLive = HPI.FlagLive("recentAllies"), queued = HPI.IsQueued(id.guid) }
  return id, p, ctx
end

local function mode() return HPI.db and HPI.db.settings.tooltipMode == "full" and "full" or "short" end
local function shiftDown() return HPI.Safe(IsShiftKeyDown) == true end



local enchCache = {}
local function enchantNameFromGame(link)
  if type(link) ~= "string" or HPI.IsSecret(link) then return nil end
  if enchCache[link] ~= nil then return enchCache[link] or nil end
  local name = false
  local get = HPI.Global("C_TooltipInfo.GetHyperlink")
  local data = get and HPI.Safe(get, link)
  local want = HPI.Global("Enum.TooltipDataLineType.ItemEnchantmentPermanent")
  for _, l in ipairs(type(data) == "table" and HPI.Field(data, "lines") or {}) do
    local t = HPI.Plain(HPI.Field(l, "leftText"), "string")
    local kind = HPI.Field(l, "type")
    if t and ((want ~= nil and kind == want) or t:find("^Enchanted: ")) then
      name = t:gsub("^Enchanted: ", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      break
    end
  end
  enchCache[link] = name
  return name or nil
end

local function addRow(tooltip, l)
  local r, g, b = HPI.RGB(l.hex or "e8e8e8")
  if l.right then
    local rr, rg, rb = HPI.RGB(l.rhex or "e8e8e8")
    tooltip:AddDoubleLine(l.text, l.right, r, g, b, rr, rg, rb)
  else
    tooltip:AddLine(l.text, r, g, b, true)
  end
end


local function hasItems(p)
  local items = p and type(p.inspect) == "table" and p.inspect.items
  return type(items) == "table" and next(items) ~= nil
end



local function rankFor(card, guid, rec, key)
  if not (card and card.points and not card.partial and HPI.RankIn and HPI.RecIdx) then return nil end
  if not HPI.RankReady() then return nil end
  local v = HPI.ScoreRaw(card)
  local lvl = HPI.RowLevel(rec, card)
  if rec and HPI.RankValue then v = HPI.RankValue(rec, card) or v
  elseif not rec and HPI.RecIdx.spec and HPI.LevelBand(lvl) == 60 then
    local b = HPI.RecIdx.spec[tostring(card.class) .. ":" .. tostring(card.spec)]
    local mine = b and guid and b.by[guid]
    if mine and mine > v then v = mine end
  end
  local okr, rank, n = pcall(HPI.RankInLevel, HPI.RecIdx, card.class, card.spec, guid or key, v, key, lvl)
  if okr then return rank, n end
end
HPI.RankForCard = rankFor


function HPI.OwnLines(shift)
  local card = HPI.OwnCard and HPI.OwnCard()
  local rank, n = rankFor(card, HPI.PlayerGUID())
  return HPI.SelfLines(card, { rank = rank, n = n }, shift)
end







HPI.GLANCE_KEEP = 5
local glance = {}
HPI.glanceCache = glance
function HPI.GlanceForget(key) if key then glance[key] = nil else for k in pairs(glance) do glance[k] = nil end end end

local meAt, meVal
local function meInfo()
  local now = HPI.Clock()
  if meAt and now - meAt < 10 and meVal then return meVal end
  local card = HPI.OwnCard and HPI.OwnCard()
  meVal = { level = HPI.Plain(HPI.Safe(UnitLevel, "player"), "number"), ilvl = card and not card.ilvlPartial and card.ilvl or nil }
  meAt = now
  return meVal
end
HPI.MeInfo = meInfo


function HPI.SpecAverage(class, spec, canCompute)
  local b = HPI.RecIdx and HPI.RecIdx.spec and HPI.RecIdx.spec[tostring(class) .. ":" .. tostring(spec)]
  if type(b) ~= "table" or type(b.arr) ~= "table" then return nil, 0 end
  local n = #b.arr
  if b.avgN ~= n and canCompute then
    local sum = 0
    for i = 1, n do sum = sum + (tonumber(b.arr[i]) or 0) end
    b.avg, b.avgN = n > 0 and sum / n or nil, n
  end
  return b.avg, b.avgN or 0
end


HPI.GUILD_PLACE_EVERY = 30
local placeKept = { of = nil, at = nil, stamp = nil, job = nil, db = nil, failAt = nil }
HPI.placeCache = placeKept
local function placeStamp()
  return tostring(HPI.PLATE_CARDS_GEN or 0) .. ":" .. tostring(HPI.RECORDS_GEN or 0) .. ":" ..
    tostring(HPI.BOARD_LIST_GEN or 0) .. ":" .. tostring(HPI.WEIGHTS_VERSION or 0)
end
function HPI.GuildPlace(guild, canCompute)
  if type(guild) ~= "string" then return nil end
  if canCompute == nil then canCompute = not HPI.CanCompute or HPI.CanCompute() end
  local db = HPI.db
  local now = HPI.Clock()
  local stamp = placeStamp()
  local k = placeKept
  local fresh = k.of ~= nil and k.db == db and k.stamp == stamp and now - k.at < HPI.GUILD_PLACE_EVERY

  local failed = k.failAt ~= nil and now - k.failAt < HPI.GUILD_PLACE_EVERY
  if not fresh and not failed and canCompute and not HPI.OFF and type(HPI.GuildRowsSliced) == "function" and
    not (k.job and not k.job.done) then

    local jobDb, jobStamp = db, stamp
    k.job = HPI.SliceRun("GuildPlace", function(y) return HPI.GuildRowsSliced(jobDb, { minGeared = 3, sort = "ilvl" }, y) end,
      function(rows, handle)
        if k.job == nil or handle == nil or k.job == handle then k.job = nil end
        if rows == "stopped" then return end
        if type(rows) ~= "table" then k.failAt = HPI.Clock(); return end
        if jobDb ~= HPI.db then return end
        local of, n = {}, 0
        for _, r in ipairs(rows) do if type(r) == "table" and type(r.rank) == "number" then n = n + 1 end end
        for _, r in ipairs(rows) do
          if type(r) == "table" and type(r.guild) == "string" then
            of[r.guild] = { rank = r.rank, of = n, seen = r.seen, avgIlvl = r.avgIlvl }
          end
        end
        k.of, k.at, k.stamp, k.db, k.failAt = of, HPI.Clock(), jobStamp, jobDb, nil

        if HPI.ShiftLinesDrop then HPI.ShiftLinesDrop() end

        if HPI.TipRefresh then
          if HPI.PerfAfter then HPI.PerfAfter("Tooltip:refresh", 0, HPI.TipRefresh) else pcall(HPI.TipRefresh) end
        end
      end)
  end
  if k.db ~= db then return nil end
  return k.of and k.of[guild] or nil
end

local function itemName(id)
  local CI = C_Item or {}
  local get = CI.GetItemInfo or GetItemInfo
  local n = get and HPI.Safe(get, id)
  return HPI.Plain(n, "string")
end


function HPI.IntelView(unit, id, p, key, shift)
  local can = HPI.CanCompute()
  local db = HPI.db
  local row = p or { class = id.class, level = id.level, faction = id.faction, sex = id.sex }
  local card
  if p and hasItems(p) then card = HPI.CardFor(p, HPI.CardOpts()) end
  local guild = type(row.guild) == "string" and row.guild ~= "" and row.guild or nil
  local v = { p = row, card = card, now = HPI.Now(), me = meInfo(), key = key,
    live = { class = id.class, level = id.level, skull = id.skull, faction = id.faction, sex = id.sex } }
  if key and HPI.Outfits then v.outfits = HPI.Outfits(db, key) end
  if key and HPI.PvpGear then local ok, g = pcall(HPI.PvpGear, db, key); v.pvp = ok and g or nil end
  if guild and HPI.GuildKills then v.kills = HPI.GuildKills(db, guild, { now = v.now, canCompute = can }) end
  if guild and HPI.GuildKillsFromLogs then local ok, l = pcall(HPI.GuildKillsFromLogs, guild); v.logs = ok and l or nil end
  if HPI.EnemyLogRowForUnit then v.enemy = HPI.EnemyLogRowForUnit(unit) end
  if not v.enemy and key and HPI.EnemyLogRow then v.enemy = HPI.EnemyLogRow(key) end
  if key and HPI.SpyRow then v.spy = HPI.SpyRow(key) end
  if card and card.spec then
    v.specAvg, v.specN = HPI.SpecAverage(card.class, card.spec, can)

    local lvl = id.level or (p and p.level)
    if can and HPI.RecordCompare and type(card.points) == "number" and not card.partial and not card.guessed then
      local okc, c = pcall(HPI.RecordCompare, "points", card.class, card.spec, HPI.ScoreRaw(card), lvl)
      if okc and type(c) == "table" then v.specAvg, v.specN, v.specBracket = c.avg, c.n, c.bracket end
    end
  end

  if card then v.rank, v.rankN = rankFor(card, id.guid, p, key) end
  if p and HPI.RecordHolderWords and db then
    local okh, held = pcall(HPI.RecordHolderWords, p, key, db.players, db.records, v.now, db.settings.platePct, can)
    v.held = okh and held or nil
  end
  if shift then
    if guild then v.guildRow = HPI.GuildPlace(guild, can) end
    v.item = itemName
    local L = HPI.CurrentLayer and HPI.CurrentLayer()
    v.layerNow = L and L.id
  end
  return v
end

local function glanceLines(unit, id, p, key)
  local c = key and glance[key]
  local now = HPI.Clock()
  local t = p and type(p.inspect) == "table" and p.inspect.t or nil
  if c and c.t == t and (now - c.at < HPI.GLANCE_KEEP or not HPI.CanCompute()) then return c.lines end
  local ok, lines = pcall(function() return (HPI.GlanceLines(HPI.IntelView(unit, id, p, key, false))) end)
  if not ok or type(lines) ~= "table" then return nil end
  if key then glance[key] = { at = now, t = t, lines = lines } end
  return lines
end

function HPI.UnitLines(unit, maxReasons, kind)
  if mode() == "short" then
    local guid = HPI.Plain(HPI.Safe(UnitGUID, unit), "string")
    local me = HPI.PlayerGUID()
    if guid and me and guid == me then return HPI.OwnLines(shiftDown()) end
  end
  local id, p, ctx = HPI.DisplayContext(unit)
  if not id then return nil end

  if mode() == "short" and HPI.GlanceLines and HPI.db.settings.hoverGlance ~= false then
    local key = id.key or (HPI.KeyForGUID and HPI.KeyForGUID(id.guid))
    if not shiftDown() then
      local lines = glanceLines(unit, id, p, key)
      if lines then return lines end
    else
      local okv, v = pcall(HPI.IntelView, unit, id, p, key, true)
      if okv and v then
        local rows = {}
        if hasItems(p) and HPI.HeadLines then
          local rank, n = rankFor(v.card, id.guid, p, key)
          for _, l in ipairs(HPI.HeadLines(v.card, p, { rank = rank, n = n, own = HPI.OwnCard and HPI.OwnCard() })) do
            rows[#rows + 1] = l
          end
          if v.held then rows[#rows + 1] = { text = HPI.FitText("Record holder: " .. v.held, HPI.ROW_CHARS + 8), hex = "ffd100" } end

          if HPI.EnchantRows then
            local items = p.inspect and p.inspect.items or {}
            local oke, er = pcall(HPI.EnchantRows, v.card, function(slot) return enchantNameFromGame(items[slot] and items[slot].link) end)
            if oke and type(er) == "table" then for _, r in ipairs(er) do rows[#rows + 1] = r end end
          end
        end

        if key and HPI.VetShiftRows then
          local okr, vr = pcall(HPI.VetShiftRows, key, ctx and ctx.now)
          if okr and type(vr) == "table" then for _, r in ipairs(vr) do rows[#rows + 1] = r end end
        end

        local oki, intel = pcall(HPI.IntelRows, v)
        if oki then for _, r in ipairs(intel) do rows[#rows + 1] = r end end
        if hasItems(p) and HPI.TotalsRows then
          local level = id.level or (p and p.level)
          local res = HPI.PointsFor and HPI.PointsFor(p, ctx.now, level) or nil
          local info = { own = HPI.OwnCard and HPI.OwnCard(), build = res, ownBuild = res and HPI.OwnPoints and HPI.OwnPoints() or nil }
          for _, r in ipairs(HPI.TotalsRows(v.card, info)) do rows[#rows + 1] = r end
        elseif p and HPI.PointsFor and HPI.LongRows then
          local res = HPI.PointsFor(p, ctx.now, id.level or p.level)
          if res then
            local items = p.inspect and p.inspect.items or {}
            for _, r in ipairs(HPI.LongRows(res, HPI.OwnPoints and HPI.OwnPoints() or nil, { rec = p, max = HPI.LONG_MAX - 1,
              enchName = function(slot) return enchantNameFromGame(items[slot] and items[slot].link) end })) do rows[#rows + 1] = r end
          end
        end
        while #rows > HPI.INTEL_MAX do table.remove(rows) end
        if rows[1] then return rows end
      end
    end
  end
  if mode() == "full" then
    local lines = HPI.TooltipLines(p, { unit = true, class = id.class, level = id.level }, ctx, maxReasons)
    if kind == "badge" and p and HPI.PointsLinesFor then
      for i, l in ipairs(HPI.PointsLinesFor(p, id.level or p.level) or {}) do
        lines[#lines + 1] = { text = l, hex = (i == 1 or l:sub(1, 2) == "  ") and "d9d9d9" or "ffd100" }
      end
    end
    return lines
  end
  local level = id.level or (p and p.level)
  local res, why
  if p and HPI.PointsFor then res, why = HPI.PointsFor(p, ctx.now, level) end

  if hasItems(p) and HPI.HeadLines then
    local card, cwhy = HPI.CardFor(p, HPI.CardOpts())
    local mine = HPI.OwnCard and HPI.OwnCard()
    local rank, n = rankFor(card, id.guid, p, id.key or (HPI.KeyForGUID and HPI.KeyForGUID(id.guid)))
    local info = { rank = rank, n = n, own = mine, why = cwhy, key = id.key }
    local lines = HPI.HeadLines(card, p, info)
    if shiftDown() then
      local own = res and HPI.OwnPoints and HPI.OwnPoints() or nil
      info.build, info.ownBuild = res, own
      if HPI.EnchantRows then
        local items = p.inspect and p.inspect.items or {}
        local oke, er = pcall(HPI.EnchantRows, card, function(slot) return enchantNameFromGame(items[slot] and items[slot].link) end)
        if oke and type(er) == "table" then for _, r in ipairs(er) do lines[#lines + 1] = r end end
      end
      for _, r in ipairs(HPI.TotalsRows(card, info)) do lines[#lines + 1] = r end
      while #lines > HPI.LONG_MAX do table.remove(lines) end
      return lines
    end
    if HPI.CdList and id.guid then
      local ok, cds = pcall(HPI.CdList, id.guid, HPI.Clock())
      ctx.cds = ok and cds or nil
    end
    if HPI.EnemyLogRowForUnit then ctx.enemy = HPI.EnemyLogRowForUnit(unit) end
    local hurt = HPI.HurtWords(ctx)
    local extras = HPI.ExtrasLine(p, ctx)
    local room = HPI.SHORT_MAX - #lines - 1
    if hurt and room > 0 then lines[#lines + 1] = { text = hurt, hex = "ff9a30" }; room = room - 1 end
    if extras and room > 0 then lines[#lines + 1] = extras end
    lines[#lines + 1] = { text = "Hold Shift for the full breakdown", hex = "8a8a8a" }
    return lines
  end
  local own = res and HPI.OwnPoints and HPI.OwnPoints() or nil
  local live = { unit = true, class = id.class, level = id.level, levelSecret = id.levelSecret }
  if res and shiftDown() then
    local head = HPI.ShortLines(p, live, ctx, nil, nil, why)[1]
    local items = p.inspect and p.inspect.items or {}
    local rows = HPI.LongRows(res, own, { rec = p, max = HPI.LONG_MAX - 1,
      enchName = function(slot) return enchantNameFromGame(items[slot] and items[slot].link) end })
    table.insert(rows, 1, head)
    return rows
  end
  if HPI.CdList and id.guid then
    local ok, cds = pcall(HPI.CdList, id.guid, HPI.Clock())
    ctx.cds = ok and cds or nil
  end
  if HPI.EnemyLogRowForUnit then ctx.enemy = HPI.EnemyLogRowForUnit(unit) end
  return HPI.ShortLines(p, live, ctx, res, own, why)
end

function HPI.AddUnitLines(tooltip, unit, maxReasons, kind)
  local lines = HPI.UnitLines(unit, maxReasons, kind)
  if not lines then return false end
  for _, l in ipairs(lines) do addRow(tooltip, l) end
  return true
end


function HPI.InfoMaxWidth()
  local sw = UIParent and HPI.Plain(HPI.Safe(UIParent.GetWidth, UIParent), "number") or nil
  if not sw or sw <= 0 then sw = 1024 end
  return math.min(MAX_W, math.floor(sw * MAX_SHARE))
end

local function onModifier()
  if tip and tip:IsShown() and state.unit then pcall(HPI.InfoRender) end
end

function HPI.InfoTooltip()
  if tip then return tip end
  tip = CreateFrame("GameTooltip", "ChaseScoreTooltip", UIParent, "GameTooltipTemplate")
  tip:SetFrameStrata("TOOLTIP")
  tip:SetClampedToScreen(true)

  tip.bg = tip:CreateTexture(nil, "BACKGROUND", nil, -8)
  tip.bg:SetAllPoints(tip)
  tip.bg:SetColorTexture(BG[1], BG[2], BG[3], BG[4])
  local ns = HPI.Field(tip, "NineSlice")
  if type(ns) == "table" and ns.SetCenterColor then pcall(ns.SetCenterColor, ns, BG[1], BG[2], BG[3], BG[4]) end

  tip:HookScript("OnHide", function() state = {} end)
  tip.ev = CreateFrame("Frame")
  tip.ev:RegisterEvent("MODIFIER_STATE_CHANGED")
  HPI.PerfFrame(tip.ev, "Tooltip")
  tip.ev:SetScript("OnEvent", onModifier)
  return tip
end


local function finish(t)
  pcall(t.SetScale, t, 1)
  t:Show()
  local w = HPI.Plain(HPI.Safe(t.GetWidth, t), "number")
  local maxW = HPI.InfoMaxWidth()
  if w and w > maxW then pcall(t.SetScale, t, maxW / w) end
end


function HPI.InfoRender()
  local t = HPI.InfoTooltip()
  if not state.unit then t:Hide(); return false end
  t:ClearLines()
  local ok, added = pcall(HPI.AddUnitLines, t, state.unit, state.maxReasons, state.kind)
  if not ok or not added then t:Hide(); return false end
  finish(t)
  return true
end


function HPI.InfoTipIsShort(tooltip) return tip ~= nil and tooltip == tip and mode() == "short" end


function HPI.ShowInfo(owner, unit, maxReasons, kind)
  local t = HPI.InfoTooltip()
  state = { unit = unit, maxReasons = maxReasons, kind = kind }
  if kind == "unit" then
    t:SetOwner(owner, "ANCHOR_NONE")
    t:ClearAllPoints()
    local bottom = HPI.Plain(HPI.Safe(owner.GetBottom, owner), "number")
    if bottom and bottom < 260 then t:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 2)
    else t:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2) end
  else
    t:SetOwner(owner, "ANCHOR_RIGHT")
  end
  state = { unit = unit, maxReasons = maxReasons, kind = kind }
  return HPI.InfoRender()
end

function HPI.HideInfo()
  state = {}
  if tip then tip:Hide() end
end

local function onUnitTooltip(tooltip)
  if not HPI.db or not HPI.db.settings.tooltip then return end
  if tooltip ~= GameTooltip then return end
  local _, unit = HPI.Safe(tooltip.GetUnit, tooltip)
  if type(unit) ~= "string" and HPI.Safe(UnitExists, "mouseover") then unit = "mouseover" end
  if type(unit) ~= "string" then return end

  if HPI.LightTooltipSkip and HPI.LightTooltipSkip() then return end

  if HPI.NativeWanted and HPI.NativeWanted() and HPI.NativeTipAdd then
    if state.kind == "unit" then HPI.HideInfo() end
    pcall(HPI.NativeTipAdd, tooltip, unit)
    return
  end
  pcall(HPI.ShowInfo, tooltip, unit, 2, "unit")
end

function HPI.HookTooltip()
  if HPI.tooltipHooked then return end
  HPI.tooltipHooked = true
  local TDP = TooltipDataProcessor
  local kind = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
  if TDP and TDP.AddTooltipPostCall and kind then
    TDP.AddTooltipPostCall(kind, HPI.PerfFn("Tooltip:unit", function(tooltip) onUnitTooltip(tooltip) end))
  elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", HPI.PerfFn("Tooltip:unit", onUnitTooltip))
  end

  if GameTooltip and GameTooltip.HookScript then
    local function drop() if state.kind == "unit" then HPI.HideInfo() end end
    pcall(GameTooltip.HookScript, GameTooltip, "OnHide", drop)
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", drop)
  end
end
