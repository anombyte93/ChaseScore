

















local ADDON, HPI = ...

HPI.MAX_LEVEL = HPI.MAX_LEVEL or 60
local TABS = { points = true, ilvl = true, week = true, alltime = true, recent = true }




local function num(v) return type(v) == "number" and v == v end








HPI.BOARD_MIN_LEVEL = HPI.BOARD_MIN_LEVEL or 10
HPI.BOARD_ABOUT_MISSING = HPI.BOARD_ABOUT_MISSING or 3



local aboutMemo = setmetatable({}, { __mode = "k" })
local function aboutPoints(card)
  if type(card) ~= "table" or not card.partial or type(card.totals) ~= "table" then return nil end
  local m = aboutMemo[card]
  if m ~= nil then return m or nil end
  local v = false
  local need = type(card.need) == "table" and #card.need or nil
  if need and need <= HPI.BOARD_ABOUT_MISSING and HPI.WeightsFor and HPI.StatPointsRaw and HPI.BisRaw then
    local okw, w = pcall(HPI.WeightsFor, card.class, card.spec)
    if okw and type(w) == "table" then
      local oks, sum = pcall(HPI.StatPointsRaw, card.totals, w)
      local okb, bis = pcall(HPI.BisRaw, card.class, card.spec)
      if oks and okb and num(sum) and num(bis) and bis > 0 then v = math.floor(sum / bis * 1000 + 0.5) end
    end
  end
  aboutMemo[card] = v
  return v or nil
end
HPI.BoardAboutPoints = aboutPoints





local function pick(card, cur, wv, insp)
  local okCard = type(card) == "table" and not card.partial and (num(card.points) or num(card.ilvl))
  local okCur = type(cur) == "table" and num(cur.t)
  if okCard and (not okCur or (num(card.t) and card.t >= cur.t)) then
    return card, num(card.t) and card.t or (okCur and cur.t) or 0, wv == nil or card.wv == wv
  end
  if type(insp) == "table" then
    local curOk = okCur and (wv == nil or cur.wv == nil or cur.wv == wv)
    if type(card) == "table" and card.partial then
      local newer = num(card.t) and (not okCur or card.t > cur.t)
      if not curOk or (newer and aboutPoints(card)) then
        return card, num(card.t) and card.t or (okCur and cur.t) or 0, wv == nil or card.wv == wv, true
      end
    elseif type(card) ~= "table" and not okCur then
      local ilvl, ip
      if HPI.AvgItemLevel then
        local ok, a, part = pcall(HPI.AvgItemLevel, insp)
        if ok and num(a) then ilvl, ip = a, part == true end
      end
      return { t = insp.t, level = insp.level, ilvl = ilvl, ilvlPartial = ip, partial = true },
        num(insp.t) and insp.t or 0, false, true
    end
  end
  if okCur then return cur, cur.t, wv == nil or cur.wv == nil or cur.wv == wv end
  return nil
end




local function specRow(r, sp, sn, wv)
  local x = {}
  for k, v in pairs(r) do x[k] = v end
  x.spec, x.guessed, x.about, x.reading, x.ilvlAbout = sp, false, nil, nil, nil
  x.dPoints, x.dIlvl, x.days, x.rkMove = nil, nil, nil, nil
  x.ilvl = num(sn.ilvl) and sn.ilvl or nil
  local raw = (wv == nil or sn.wv == nil or sn.wv == wv) and HPI.ScoreRaw(sn) or nil
  x.scoreRaw, x.points = raw, raw and HPI.CapScore(raw) or nil
  x.x, x.y, x.t, x.specT = sn.x, sn.y, sn.t, sn.t
  if num(sn.level) then x.level = sn.level end
  x.otherSpec = true
  HPI.LevelRow(x)
  x.points = HPI.CapScore(x.rankRaw)
  return x
end

local function progressed(r)
  return (r.dPoints and r.dPoints > 0) or (r.dIlvl and r.dIlvl > 0) or false
end

function HPI.BoardRows(db, opts)
  opts = type(opts) == "table" and opts or {}
  local rows, meta = {}, { total = 0, shown = 0, classes = {} }
  if type(db) ~= "table" then return rows, meta end
  local tab = TABS[opts.tab] and opts.tab or "points"
  local mode = tab == "alltime" and "all" or "week"
  local prog = tab == "week" or tab == "alltime"
  local wv = HPI.WEIGHTS_VERSION
  local by = type(db.snaps) == "table" and type(db.snaps.by) == "table" and db.snaps.by or {}
  local search = type(opts.search) == "string" and opts.search:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
  local maxLevel = HPI.MAX_LEVEL

  local minLevel = opts.minLevel
  if minLevel == nil then minLevel = HPI.BOARD_MIN_LEVEL end
  if not num(minLevel) then minLevel = 0 end
  meta.lowHidden, meta.about = 0, 0
  local own = type(opts.own) == "table" and opts.own or nil
  local ownKey = own and own.key


  local ownSet = {}
  if type(ownKey) == "string" then ownSet[ownKey:lower()] = true end
  for _, k in ipairs(own and type(own.keys) == "table" and own.keys or {}) do
    if type(k) == "string" then ownSet[k:lower()] = true end
  end

  local sep = HPI.NameSep and HPI.NameSep() or " "

  local guildOpt = type(opts.guild) == "string" and opts.guild ~= "" and opts.guild or nil
  local lastSeen = HPI.LastSeen
  local have = {}
  local function consider(key, who, class, level, card, rel, src, sharer, isSelf, guild)
    if HPI.RankEligible and not HPI.RankEligible(who) then return end
    local e = by[key]

    local cur = type(e) == "table" and (e.cur or (type(e.marks) == "table" and e.marks[#e.marks])) or nil

    local insp = not isSelf and type(who.inspect) == "table" and who.inspect or nil
    local from, t, ptsOk, about = pick(card, cur, wv, insp)
    if not from then return end
    local name = HPI.FullName(who, sep) or who.name
    local pts = ptsOk and num(from.points) and from.points or nil
    if about then pts = ptsOk and aboutPoints(from) or nil end
    local rawScore = pts and (about and pts or HPI.ScoreRaw(from)) or nil
    pts = HPI.CapScore(rawScore)
    local r = { key = key, name = name, class = class, spec = from.spec, guessed = from.guessed == true,
      level = num(level) and level or (num(from.level) and from.level or nil), ilvl = num(from.ilvl) and from.ilvl or nil,
      points = pts, scoreRaw = rawScore, x = from.x, y = from.y, t = t, src = src, by = sharer,
      self = isSelf or nil, guild = type(guild) == "string" and guild ~= "" and guild or nil }

    have[key .. "|" .. tostring(r.spec)] = true
    if e and HPI.SnapSpecs then
      local okS, sp = pcall(HPI.SnapSpecs, e)
      for s in pairs(okS and type(sp) == "table" and sp or {}) do have[key .. "|" .. tostring(s)] = true end
    end
    HPI.LevelRow(r)
    r.points = HPI.CapScore(r.rankRaw)
    if about then
      r.about = true
      r.reading = type(from.need) == "table" and #from.need or nil
    end
    if from.ilvlPartial == true and r.ilvl then r.ilvlAbout = true end
    if lastSeen then
      local ls = lastSeen(who)
      if ls then r.zone, r.sub, r.seenT, r.seenBy, r.seenAny, r.layer = ls.zone, ls.sub, ls.t, ls.by, true, ls.layer end
    end
    if e then
      local pr = HPI.SnapProgress(db, key, mode, true)
      if pr then r.dPoints, r.dIlvl, r.days = HPI.LevelValue(pr.dPoints, r.class, r.spec, r.level), pr.dIlvl, pr.days end
      local wk = mode == "week" and pr or HPI.SnapProgress(db, key, "week", true)
      if wk and num(wk.from.rk) and num(wk.to.rk) and wk.from.rk ~= wk.to.rk then r.rkMove = wk.from.rk - wk.to.rk end
    end
    if tab == "points" and not r.points and not insp then return end
    if tab == "ilvl" and not r.ilvl and not insp then return end
    if prog and not progressed(r) then return end
    if tab == "recent" and num(opts.since) and not (num(r.seenT) and r.seenT >= opts.since) then return end
    meta.total = meta.total + 1
    if not isSelf and minLevel > 0 and num(r.level) and r.level < minLevel then meta.lowHidden = meta.lowHidden + 1; return end
    if opts.guildOnly and not isSelf and not (type(rel) == "table" and rel.guild) then return end
    if opts.topLevelOnly and not (r.level and r.level >= maxLevel) then return end
    if guildOpt and r.guild ~= guildOpt then return end
    if search ~= "" and not (type(name) == "string" and name:lower():find(search, 1, true)) and
      not (r.guild and r.guild:lower():find(search, 1, true)) then return end
    if class then meta.classes[class] = (meta.classes[class] or 0) + 1 end
    if opts.class and class ~= opts.class then return end

    if (tab == "points" or tab == "ilvl") and e and HPI.SnapSpecs then
      local ok, specs = pcall(HPI.SnapSpecs, e)
      for sp, sn in pairs(ok and type(specs) == "table" and specs or {}) do
        if sp ~= r.spec and type(sn) == "table" and num(sn.t) and not (opts.spec and sp ~= opts.spec) then
          local x = specRow(r, sp, sn, wv)
          if (tab == "points" and x.points) or (tab == "ilvl" and x.ilvl) then
            meta.otherSpecs = (meta.otherSpecs or 0) + 1
            rows[#rows + 1] = x
          end
        end
      end
    end
    if opts.spec and r.spec ~= opts.spec then return end
    if r.about then meta.about = meta.about + 1 end
    rows[#rows + 1] = r
  end

  for key, p in pairs(type(db.players) == "table" and db.players or {}) do
    if type(p) == "table" and not (type(key) == "string" and ownSet[key:lower()]) then
      consider(key, p, p.class, p.level, p.pts, p.rel, p.src, p.by, false, p.guild)
    end
  end
  if own and ownKey then
    local rec = type(own.rec) == "table" and own.rec or {}
    local card = type(own.card) == "table" and own.card or nil
    consider(ownKey, rec, (card and card.class) or rec.class, rec.level, card, nil, nil, nil, true, own.guild or rec.guild)
  end




  if (tab == "points" or tab == "ilvl") and HPI.BoardList then
    local okL, list = pcall(HPI.BoardList)
    local ownGuild = own and (own.guild or (type(own.rec) == "table" and own.rec.guild)) or nil
    for _, lr in ipairs(okL and type(list) == "table" and list or {}) do
      local k = lr.key
      if not have[k .. "|" .. lr.spec] and not ownSet[k:lower()] then
        local pts = HPI.BoardListPoints(lr)
        local name = HPI.FullName({ name = lr.name, sur = lr.sur }, sep) or lr.name or k
        local r = { key = k, name = name, class = lr.class, spec = lr.spec, guessed = false, level = lr.level, ilvl = lr.ilvl,
          points = pts and HPI.CapScore(pts) or nil, scoreRaw = pts, t = lr.t, guild = lr.guild, listed = true,
          listSrc = lr.src, guid = lr.guid }
        HPI.LevelRow(r)
        if r.band < 60 then r.points = HPI.CapScore(r.rankRaw) end
        local ok = (tab == "points" and r.points) or (tab == "ilvl" and r.ilvl)
        if ok then
          meta.total = meta.total + 1
          if minLevel > 0 and num(r.level) and r.level < minLevel then meta.lowHidden = meta.lowHidden + 1; ok = false end
        end
        if ok and opts.guildOnly and not (ownGuild and r.guild == ownGuild) then ok = false end
        if ok and opts.topLevelOnly and not (r.level and r.level >= maxLevel) then ok = false end
        if ok and guildOpt and r.guild ~= guildOpt then ok = false end
        if ok and search ~= "" and not (name:lower():find(search, 1, true)) and
          not (r.guild and r.guild:lower():find(search, 1, true)) then ok = false end
        if ok then meta.classes[r.class] = (meta.classes[r.class] or 0) + 1 end
        if ok and opts.class and r.class ~= opts.class then ok = false end
        if ok and opts.spec and r.spec ~= opts.spec then ok = false end
        if ok then meta.listed = (meta.listed or 0) + 1; rows[#rows + 1] = r end
      end
    end
  end

  local byPoints = prog and opts.class ~= nil
  local function after(a, b)
    if a.t ~= b.t then return (a.t or 0) > (b.t or 0) end
    local an, bn = a.name or "", b.name or ""
    if an ~= bn then return an < bn end
    return a.key < b.key
  end
  local cmp
  if tab == "recent" then
    cmp = function(a, b)
      local sa, sb = a.seenT, b.seenT
      if sa ~= sb then
        if not num(sa) then return false end
        if not num(sb) then return true end
        return sa > sb
      end
      return after(a, b)
    end

  elseif tab == "points" then
    cmp = function(a, b)
      if a.band ~= b.band then return a.band > b.band end
      local pa, pb = a.rankRaw, b.rankRaw
      if pa ~= pb then
        if pa == nil then return false end
        if pb == nil then return true end
        return pa > pb
      end
      if pa == nil and a.ilvl ~= b.ilvl then return (a.ilvl or -1) > (b.ilvl or -1) end
      return after(a, b)
    end
  elseif tab == "ilvl" then
    cmp = function(a, b)
      local ia, ib = a.ilvl, b.ilvl
      if ia ~= ib then
        if ia == nil then return false end
        if ib == nil then return true end
        return ia > ib
      end
      return after(a, b)
    end
  else


    cmp = function(a, b)
      local ga = (byPoints and a.dPoints) and 0 or 1
      local gb = (byPoints and b.dPoints) and 0 or 1
      if ga ~= gb then return ga < gb end
      local va, vb
      if ga == 0 then va, vb = a.dPoints, b.dPoints else va, vb = a.dIlvl or -1e9, b.dIlvl or -1e9 end
      if va ~= vb then return va > vb end
      local pa, pb = a.dPoints or -1e9, b.dPoints or -1e9
      if pa ~= pb then return pa > pb end
      return after(a, b)
    end
  end
  table.sort(rows, cmp)
  local band, first = nil, 0
  for i, r in ipairs(rows) do
    if tab == "points" and r.band ~= band then band, first = r.band, i - 1 end
    r.rank = i - first
    if r.self and not r.otherSpec then meta.ownRank, meta.ownWords = r.rank, tab == "points" and HPI.BandWords(r.level) or nil end
  end
  meta.shown = #rows
  return rows, meta
end
















HPI.GUILD_EVERY, HPI.GUILD_MIN, HPI.GUILD_HIST_MAX, HPI.GUILD_HIST_GAP = 5, 3, 26, 7 * 86400




HPI.GUILD_ILVL_TOP = HPI.GUILD_ILVL_TOP or 40
HPI.GUILD_TOP = HPI.GUILD_TOP or 25
local function topMean(list, n)
  table.sort(list, function(x, y) return x > y end)
  local k = math.min(n, #list)
  if k == 0 then return nil, 0 end
  local s = 0
  for i = 1, k do s = s + list[i] end
  return s / k, k
end
HPI.ROLE_OF = { Protection = { WARRIOR = "tank", PALADIN = "tank" }, Holy = { PALADIN = "heal", PRIEST = "heal" },
  Discipline = { PRIEST = "heal" }, Restoration = { DRUID = "heal", SHAMAN = "heal" } }

local function roleOf(class, spec)
  local r = spec and HPI.ROLE_OF[spec]
  return r and r[class] or "dps"
end

local gcache = { db = nil, at = -1e9, top = nil, agg = nil }





HPI.GUILD_ROWS_YIELD = 8
local function aggregate(db, opts, y)
  local by = type(db.snaps) == "table" and type(db.snaps.by) == "table" and db.snaps.by or {}
  local wv = HPI.WEIGHTS_VERSION
  local maxLevel = HPI.MAX_LEVEL
  local sep = HPI.NameSep and HPI.NameSep() or " "
  local agg = {}
  local function member(key, who, class, level, card, guild, isSelf)
    if HPI.RankEligible and not HPI.RankEligible(who) then return end
    if type(guild) ~= "string" or guild == "" then return end
    if opts.topLevelOnly and not (num(level) and level >= maxLevel) then return end
    local a = agg[guild]
    if not a then
      a = { guild = guild, seen = 0, geared = 0, sI = 0, nI = 0, sP = 0, nP = 0, classes = {}, lI = {}, lP = {},
        roles = { tank = 0, heal = 0, dps = 0 }, wI = 0, wP = 0, wN = 0, wNP = 0, aI = 0, aP = 0, aN = 0, aNP = 0 }
      agg[guild] = a
    end
    a.seen = a.seen + 1
    if isSelf then a.own = true end
    if class then a.classes[class] = (a.classes[class] or 0) + 1 end

    if num(who.guildSize) and (not a.size or who.guildSize > a.size) then a.size = who.guildSize end
    if type(who.guildFaction) == "string" then a.faction = who.guildFaction end
    local e = by[key]
    local cur = type(e) == "table" and (e.cur or (type(e.marks) == "table" and e.marks[#e.marks])) or nil




    local insp = not isSelf and type(who.inspect) == "table" and who.inspect or nil
    local from, _, ptsOk, about = pick(card, cur, wv, insp)
    if not from or not (num(from.ilvl) or num(from.points)) then return end
    a.geared = a.geared + 1

    local lv = num(level) and level or (num(from.level) and from.level or nil)
    local is60 = lv ~= nil and lv >= maxLevel
    if num(from.ilvl) then
      a.sI, a.nI = a.sI + from.ilvl, a.nI + 1
      if is60 then a.lI[#a.lI + 1] = from.ilvl end
      if not a.mI or from.ilvl > a.mI then a.mI = from.ilvl end
      if not a.bestI or from.ilvl > a.bestI.ilvl then
        a.bestI = { key = key, name = HPI.FullName and HPI.FullName(who, sep) or who.name, class = class, ilvl = from.ilvl,
          byIlvl = true }
      end
    end
    local pts = ptsOk and num(from.points) and HPI.ScoreRaw(from) or nil
    if about then pts = ptsOk and aboutPoints(from) or nil end
    if pts then
      a.sP, a.nP = a.sP + pts, a.nP + 1
      if is60 then a.lP[#a.lP + 1] = pts end
      if about then a.aboutP = true end
      if not a.best or pts > a.best.points then
        a.best = { key = key, name = HPI.FullName and HPI.FullName(who, sep) or who.name, class = class, points = pts, spec = from.spec, level = lv,
          about = about or nil }
      end
    end
    if from.spec and not from.guessed then local r = roleOf(class, from.spec); a.roles[r] = a.roles[r] + 1 end
    if e then
      for _, m in ipairs({ "week", "all" }) do
        local pr = HPI.SnapProgress(db, key, m, true)
        if pr and ((num(pr.dIlvl) and pr.dIlvl ~= 0) or (num(pr.dPoints) and pr.dPoints ~= 0)) then
          if m == "week" then
            a.wI, a.wN = a.wI + (pr.dIlvl or 0), a.wN + 1
            if num(pr.dPoints) then a.wP, a.wNP = a.wP + pr.dPoints, a.wNP + 1 end
          else
            a.aI, a.aN = a.aI + (pr.dIlvl or 0), a.aN + 1
            if num(pr.dPoints) then a.aP, a.aNP = a.aP + pr.dPoints, a.aNP + 1 end
          end
        end
      end
    end
  end
  local own = type(opts.own) == "table" and opts.own or nil
  local ownSet = {}
  if own and type(own.key) == "string" then ownSet[own.key:lower()] = true end
  for _, k in ipairs(own and type(own.keys) == "table" and own.keys or {}) do
    if type(k) == "string" then ownSet[k:lower()] = true end
  end
  local n = 0
  for key, p in pairs(type(db.players) == "table" and db.players or {}) do
    if type(p) == "table" and type(p.guild) == "string" and not (type(key) == "string" and ownSet[key:lower()]) then
      member(key, p, p.class, p.level, p.pts, p.guild, false)
    end
    n = n + 1
    if y and n % HPI.GUILD_ROWS_YIELD == 0 then y() end
  end
  if own and own.key then
    local rec = type(own.rec) == "table" and own.rec or {}
    local card = type(own.card) == "table" and own.card or nil
    member(own.key, rec, (card and card.class) or rec.class, rec.level, card, own.guild or rec.guild, true)
  end
  local list = {}
  local g = 0
  for _, a in pairs(agg) do
    g = g + 1
    if y and g % HPI.GUILD_ROWS_YIELD == 0 then y() end


    local avgI, nI = topMean(a.lI, HPI.GUILD_ILVL_TOP)
    local avgP, nP = topMean(a.lP, HPI.GUILD_TOP)
    local best = a.best or a.bestI
    if a.best then a.best.scoreRaw, a.best.points = a.best.points, HPI.CapScore(HPI.LevelValue(a.best.points, a.best.class, a.best.spec, a.best.level)) end
    local r = { guild = a.guild, seen = a.seen, geared = a.geared, classes = a.classes, roles = a.roles,
      best = best, own = a.own, avgIlvl = avgI, avgPoints = avgP and math.min(1000, avgP), avgScoreRaw = avgP, pointsAbout = a.aboutP or nil,
      ilvlN = nI, pointsN = nP, ilvlShort = nI > 0 and nI < HPI.GUILD_ILVL_TOP or nil,
      pointsShort = nP > 0 and nP < HPI.GUILD_TOP or nil,
      maxIlvl = a.mI, size = a.size, faction = a.faction }
    if a.wN > 0 then r.week = { dIlvl = a.wI / a.wN, dPoints = a.wNP > 0 and a.wP / a.wNP or nil, n = a.wN } end
    if a.aN > 0 then r.all = { dIlvl = a.aI / a.aN, dPoints = a.aNP > 0 and a.aP / a.aNP or nil, n = a.aN } end
    list[#list + 1] = r
  end
  return list
end


local GSORT = {
  ilvl = function(r) return r.avgIlvl end, points = function(r) return r.avgScoreRaw or r.avgPoints end,
  seen = function(r) return r.seen end, geared = function(r) return r.geared end,
  week = function(r) return r.week and r.week.dIlvl end, all = function(r) return r.all and r.all.dIlvl end,
  best = function(r) return r.best and (r.best.scoreRaw or r.best.points) end,
}
HPI.GuildSortKey = GSORT
local function finishRows(opts, list)
  local min = opts.minGeared or HPI.GUILD_MIN
  local sort = opts.sort
  local key = GSORT[sort] or (sort ~= "name" and GSORT.ilvl) or nil
  local sorted = {}
  for i, r in ipairs(list) do sorted[i] = r end
  table.sort(sorted, function(a, b)
    local ra, rb = a.geared >= min, b.geared >= min
    if ra ~= rb then return ra end
    if key then
      local va, vb = key(a), key(b)
      if va ~= vb then
        if va == nil then return false end
        if vb == nil then return true end
        return va > vb
      end
      local ia, ib = a.avgIlvl or -1, b.avgIlvl or -1
      if ia ~= ib then return ia > ib end
    end
    return a.guild < b.guild
  end)
  local ranked = 0
  for _, r in ipairs(sorted) do
    if r.geared >= min then ranked = ranked + 1; r.rank = ranked else r.rank = nil end
  end
  local search = type(opts.search) == "string" and opts.search:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
  local rows = sorted
  if search ~= "" then
    rows = {}
    for _, r in ipairs(sorted) do if r.guild:lower():find(search, 1, true) then rows[#rows + 1] = r end end
  end
  return rows, { total = #list, ranked = ranked, shown = #rows }
end


function HPI.GuildHistNote(db, guild, avgIlvl, geared, now)
  if type(db) ~= "table" or type(guild) ~= "string" or not num(avgIlvl) or not num(now) then return end
  if type(db.guildHist) ~= "table" then db.guildHist = {} end
  local h = db.guildHist[guild]
  if type(h) ~= "table" then h = {}; db.guildHist[guild] = h end
  local last = h[#h]
  if type(last) == "table" and num(last[1]) and now - last[1] < HPI.GUILD_HIST_GAP then return end
  h[#h + 1] = { now, math.floor(avgIlvl * 10 + 0.5) / 10, geared }
  while #h > HPI.GUILD_HIST_MAX do table.remove(h, 1) end
end



local function noteHistory(db, opts, list, y)
  local top = opts.topLevelOnly and true or false
  local t = num(opts.now) and opts.now or (HPI.Now and HPI.Now()) or nil
  if top or not num(t) then return end
  local g = 0
  for _, r in ipairs(list) do
    if r.geared >= (opts.minGeared or HPI.GUILD_MIN) then HPI.GuildHistNote(db, r.guild, r.avgIlvl, r.geared, t) end
    g = g + 1
    if y and g % HPI.GUILD_ROWS_YIELD == 0 then y() end
  end
end

function HPI.GuildRows(db, opts)
  opts = type(opts) == "table" and opts or {}
  if type(db) ~= "table" then return {}, { total = 0, ranked = 0, shown = 0 } end
  local now = HPI.Clock and HPI.Clock() or 0
  local top = opts.topLevelOnly and true or false
  local list
  if not opts.fresh and gcache.db == db and gcache.top == top and now - gcache.at < HPI.GUILD_EVERY and gcache.agg then
    list = gcache.agg
  else
    list = aggregate(db, opts)
    gcache.db, gcache.at, gcache.top, gcache.agg = db, now, top, list
    noteHistory(db, opts, list)
  end
  return finishRows(opts, list)
end





function HPI.GuildRowsSliced(db, opts, y)
  opts = type(opts) == "table" and opts or {}
  if type(db) ~= "table" then return {}, { total = 0, ranked = 0, shown = 0 } end
  local list = aggregate(db, opts, y)
  noteHistory(db, opts, list, y)
  return finishRows(opts, list)
end


function HPI.GuildWeekText(w)
  if type(w) ~= "table" or not num(w.dIlvl) then return "" end
  local v = math.floor(w.dIlvl * 10 + 0.5) / 10
  local s = (v >= 0 and "+" or "-") .. (string.format("%.1f", math.abs(v)):gsub("%.0$", ""))
  return s .. " item level, " .. w.n .. (w.n == 1 and " player" or " players")
end







HPI.RECORD_RECENT = 10
local STAT_WORD = { STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit",
  ATTACK_POWER = "Attack power", SPELL_POWER = "Spell power", HEALING = "Healing", CRIT = "Crit", HIT = "Hit",
  DEFENSE = "Defense", ARMOR = "Armor",


  FIRE_RES = "Fire resistance", NATURE_RES = "Nature resistance", FROST_RES = "Frost resistance",
  SHADOW_RES = "Shadow resistance", ARCANE_RES = "Arcane resistance", EXPERTISE = "Expertise", WEAPON_SKILL = "Weapon skill" }
HPI.RECORD_STAT_WORD = STAT_WORD

STAT_WORD.AP_TOTAL = "Total attack power"
local STAT_ORDER = { "STR", "AGI", "STA", "INT", "SPI", "ATTACK_POWER", "AP_TOTAL", "SPELL_POWER", "HEALING", "CRIT", "HIT",
  "DEFENSE", "ARMOR", "FIRE_RES", "NATURE_RES", "FROST_RES", "SHADOW_RES", "ARCANE_RES", "EXPERTISE", "WEAPON_SKILL" }
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local function agoText(sec)
  if not num(sec) then return "" end
  if sec < 120 then return "just now" end
  if sec < 3600 then return math.floor(sec / 60) .. " m ago" end
  if sec < 86400 then return math.floor(sec / 3600) .. " h ago" end
  return math.floor(sec / 86400) .. " d ago"
end
HPI.RecordAgoText = agoText


function HPI.RecordHeldText(t, now)
  if not (num(t) and num(now)) then return "" end
  local s = now - t
  if s < 3600 then return "set just now" end
  if s < 86400 then local h = math.floor(s / 3600); return "held " .. h .. (h == 1 and " hour" or " hours") end
  local d = math.floor(s / 86400)
  return "held " .. d .. (d == 1 and " day" or " days")
end

local function specLabel(class, spec)
  if HPI.SpecLabel then
    local ok, s = pcall(HPI.SpecLabel, class, spec)
    if ok and type(s) == "string" then return s end
  end
  return tostring(spec or class)
end

function HPI.RecordRows(db, opts)
  opts = type(opts) == "table" and opts or {}
  local out = { top = {}, specs = {}, stats = {}, recent = {} }
  if type(db) ~= "table" then return out end
  local now = HPI.Now and HPI.Now() or 0
  local players = type(db.players) == "table" and db.players or {}
  local own = type(opts.own) == "table" and opts.own or {}
  local byGuid
  local function keyOf(id)
    if type(id) ~= "string" then return nil end
    if own.guid and id == own.guid then return own.key end
    if players[id] then return id end
    if not byGuid then
      byGuid = {}
      for k, p in pairs(players) do if type(p) == "table" and type(p.guid) == "string" then byGuid[p.guid] = k end end
    end
    return byGuid[id]
  end
  local function holder(R, class, spec)
    if type(R) ~= "table" or not num(R.v) then return nil end
    local key = keyOf(R.guid)
    local p = key and players[key]
    return { v = R.v, name = R.name, guid = R.guid, t = R.t, class = class, spec = spec, key = key,
      own = (own.guid ~= nil and R.guid == own.guid) or nil,
      shared = (type(p) == "table" and (p.src == "sync" or p.src == "self")) or nil,
      held = HPI.RecordHeldText(R.t, now) }
  end
  local rec = type(db.records) == "table" and db.records or {}
  local bestP, bestI
  local keys = {}
  for k in pairs(type(rec.spec) == "table" and rec.spec or {}) do keys[#keys + 1] = k end
  table.sort(keys)
  local corder = {}
  for i, c in ipairs(CLASS_ORDER) do corder[c] = i end
  local specs = {}
  for _, k in ipairs(keys) do
    local e = rec.spec[k]
    local class, spec = k:match("^([^:]+):(.+)$")
    if type(e) == "table" and class then
      local hp, hi = holder(e.points, class, spec), holder(e.ilvl, class, spec)
      if hp then hp.scoreRaw, hp.v = hp.v, HPI.CapScore(hp.v) end
      if hp and (not bestP or hp.scoreRaw > bestP.scoreRaw) then bestP = hp end
      if hi and (not bestI or hi.v > bestI.v) then bestI = hi end
      if (hp or hi) and (not opts.class or opts.class == class) then
        local known
        if type(opts.counts) == "function" then
          local ok, n = pcall(opts.counts, class, spec)
          if ok and num(n) then known = n end
        end
        specs[#specs + 1] = { class = class, spec = spec, label = specLabel(class, spec), points = hp, ilvl = hi, known = known }
      end
    end
  end
  table.sort(specs, function(a, b)
    local ca, cb = corder[a.class] or 99, corder[b.class] or 99
    if ca ~= cb then return ca < cb end
    return a.spec < b.spec
  end)
  out.specs = specs
  if bestP then bestP.kind, bestP.label = "points", HPI.BRAND; out.top[#out.top + 1] = bestP end
  if bestI then bestI.kind, bestI.label = "ilvl", "Item level"; out.top[#out.top + 1] = bestI end

  local by = type(db.snaps) == "table" and type(db.snaps.by) == "table" and db.snaps.by or {}
  local week
  for key in pairs(by) do
    local pr = HPI.SnapProgress and HPI.SnapProgress(db, key, "week", true)
    if pr and num(pr.dIlvl) and pr.dIlvl > 0 and (not week or pr.dIlvl > week.v) then
      local p = players[key]
      local isOwn = key == own.key
      if type(p) == "table" or isOwn then
        week = { kind = "week", label = "Week gain", v = pr.dIlvl, dPoints = pr.dPoints, key = key, t = pr.to.t,
          name = type(p) == "table" and (HPI.FullName and HPI.FullName(p) or p.name) or own.name,
          class = type(p) == "table" and p.class or own.class, own = isOwn or nil,
          shared = type(p) == "table" and (p.src == "sync" or p.src == "self") or nil }
      end
    end
  end
  if week then week.held = HPI.RecordHeldText(week.t, now); out.top[#out.top + 1] = week end

  local pvp, kills
  for key, p in pairs(players) do
    local h = type(p) == "table" and type(p.inspect) == "table" and type(p.inspect.honor) == "table" and p.inspect.honor
    if h then
      local function tile(kind, label, v)
        return { kind = kind, label = label, v = v, key = key, t = h.t or p.inspect.t,
          name = HPI.FullName and HPI.FullName(p) or p.name, class = p.class,
          shared = (p.src == "sync" or p.src == "self") or nil }
      end
      local rk = HPI.PvpRank and HPI.PvpRank(h.rank) or (num(h.rank) and h.rank > 0 and h.rank or nil)
      if rk and (not pvp or rk > pvp.v) then pvp = tile("pvp", "PvP rank", rk) end
      if num(h.lifetimeHK) and h.lifetimeHK > 0 and (not kills or h.lifetimeHK > kills.v) then
        kills = tile("kills", "Honorable kills", h.lifetimeHK)
      end
    end
  end
  for _, t in ipairs({ pvp, kills }) do
    if t then t.held = HPI.RecordHeldText(t.t, now); out.top[#out.top + 1] = t end
  end

  local first = opts.class or own.class
  local classes = {}
  for c in pairs(type(rec.class) == "table" and rec.class or {}) do classes[#classes + 1] = c end
  table.sort(classes, function(a, b)
    if a == first then return true end
    if b == first then return false end
    return (corder[a] or 99) < (corder[b] or 99)
  end)
  for _, c in ipairs(classes) do
    local list = {}
    for _, tok in ipairs(STAT_ORDER) do
      local h = holder(rec.class[c][tok], c, nil)
      if h then h.token, h.label = tok, STAT_WORD[tok]; list[#list + 1] = h end
    end
    if list[1] then out.stats[#out.stats + 1] = { class = c, list = list } end
  end

  local log = rec.log
  if type(log) ~= "table" then
    out.recentEmpty = "Records broken from now on show here."
    return out
  end
  for i = #log, 1, -1 do
    local e = log[i]
    if type(e) == "table" and num(e.t) and num(e.new) and type(e.name) == "string" and e.class then
      local what
      if e.kind == "points" then what = specLabel(e.class, e.spec) .. " " .. HPI.BRAND
      elseif e.kind == "ilvl" then what = specLabel(e.class, e.spec) .. " item level"
      elseif e.kind == "stat" then what = specLabel(e.class, nil) .. " " .. (STAT_WORD[e.stat] or tostring(e.stat)) end
      if what then
        local fmt = (e.kind == "ilvl") and function(v) return (string.format("%.1f", v):gsub("%.0$", "")) end or
          (e.kind == "points" and function(v) return HPI.Thousands(HPI.CapScore(v)) end) or (HPI.Thousands or tostring)
        local s = e.name .. " took " .. what .. ", " .. fmt(e.new)
        if num(e.old) then
          s = s .. " (was " .. fmt(e.old) .. ((type(e.prevName) == "string" and e.prevName ~= "") and (", " .. e.prevName) or "") .. ")"
        end
        out.recent[#out.recent + 1] = { t = e.t, text = s .. " " .. agoText(now - e.t), key = e.key, class = e.class }
        if #out.recent >= HPI.RECORD_RECENT then break end
      end
    end
  end
  if not out.recent[1] then out.recentEmpty = "Records broken from now on show here." end
  return out
end
