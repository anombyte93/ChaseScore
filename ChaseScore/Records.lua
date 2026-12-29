












local ADDON, HPI = ...



HPI.RECORD_STATS = { "STR", "AGI", "STA", "INT", "SPI", "ATTACK_POWER", "SPELL_POWER", "HEALING", "CRIT", "HIT", "DEFENSE",
  "ARMOR", "AP_TOTAL",



  "FIRE_RES", "NATURE_RES", "FROST_RES", "SHADOW_RES", "ARCANE_RES", "EXPERTISE", "WEAPON_SKILL" }


HPI.RECORD_SV = 2
HPI.REC_MIN_SEEN, HPI.REC_SOUND_GAP, HPI.SEED_SLICE, HPI.SEED_EVERY = 5, 10, 10, 0.1



HPI.REC_ANNOUNCE_LEVEL = 60
HPI.REC_LOG_MAX = 50
HPI.SEED_BUDGET_MS = 1

local STAT_WORD = { STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit",
  ATTACK_POWER = "Attack power", SPELL_POWER = "Spell power", HEALING = "Healing", CRIT = "Crit", HIT = "Hit",
  DEFENSE = "Defense", ARMOR = "Armor", AP_TOTAL = "Total attack power",
  FIRE_RES = "Fire resistance", NATURE_RES = "Nature resistance", FROST_RES = "Frost resistance",
  SHADOW_RES = "Shadow resistance", ARCANE_RES = "Arcane resistance", EXPERTISE = "Expertise",
  WEAPON_SKILL = "Weapon skill" }
HPI.RECORD_WORD = STAT_WORD
local PCT = { CRIT = true, HIT = true, EXPERTISE = true }

local function plainNum(v) return type(v) == "number" and v == v end



HPI.RECORDS_GEN = 0
function HPI.RecordsChanged() HPI.RECORDS_GEN = HPI.RECORDS_GEN + 1 end


local function statValue(card, tok)
  if HPI.RecordStatValue then return HPI.RecordStatValue(card, tok) end
  if tok == "AP_TOTAL" then return HPI.ApTotal and HPI.ApTotal(card.class, card.totals) or nil end
  return card.totals[tok]
end
local function specKey(class, spec) return tostring(class) .. ":" .. tostring(spec) end

function HPI.RecordsInit(db, wv)
  if type(db) ~= "table" then return nil end
  local r = db.records
  if type(r) ~= "table" or r.v ~= 1 then
    r = { v = 1, wv = wv, seeded = false, spec = {}, class = {} }
    db.records = r
  end
  if type(r.spec) ~= "table" then r.spec = {} end
  if type(r.class) ~= "table" then r.class = {} end




  if r.sv ~= HPI.RECORD_SV then r.sv, r.resv = HPI.RECORD_SV, true end
  if r.wv ~= wv then

    for _, e in pairs(r.spec) do if type(e) == "table" then e.points = nil end end

    if type(r.log) == "table" then
      local keep = {}
      for _, x in ipairs(r.log) do if type(x) == "table" and x.kind ~= "points" then keep[#keep + 1] = x end end
      r.log = keep
    end
    r.wv = wv
    r.seeded = false
  end
  HPI.RecordsChanged()
  return r
end














function HPI.RecordsSeedInto(r, now)
  if type(r) ~= "table" or type(r.spec) ~= "table" or type(r.class) ~= "table" then return 0 end
  local seed = HPI.RECORD_SEED
  if type(seed) ~= "table" or seed.v ~= 1 then return 0 end
  local id = (type(seed.id) == "string" and seed.id ~= "") and seed.id or "v1"
  if r.seedId == id then return 0 end
  local pointsOK = seed.wv ~= nil and seed.wv == r.wv
  local n = 0
  local function holderRow(row, cls)
    if type(row) ~= "table" or not plainNum(row.v) or row.v <= 0 then return nil end
    return { v = row.v, name = type(row.name) == "string" and row.name ~= "" and row.name or nil,
      level = plainNum(row.level) and row.level or nil, t = plainNum(row.t) and row.t or now,
      seed = true }
  end
  local function merge(old, new)
    if not new then return old end
    if type(old) == "table" and plainNum(old.v) and old.v >= new.v then return old end

    return new
  end
  if type(seed.spec) == "table" then
    for k, e in pairs(seed.spec) do
      if type(k) == "string" and type(e) == "table" then
        local cls, spec = k:match("^([A-Z]+):(.+)$")
        if cls and spec and spec ~= "" then
          local cur = r.spec[k]
          if type(cur) ~= "table" then cur = {}; r.spec[k] = cur end
          for kind in pairs({ points = true, ilvl = true }) do
            local new = (kind ~= "points" or pointsOK) and holderRow(e[kind], cls) or nil
            if new then
              local old = cur[kind]
              local merged = merge(old, new)
              if merged == new and merged ~= old then
                cur[kind] = merged
                n = n + 1
              end
            end
          end
        end
      end
    end
  end
  if type(seed.class) == "table" then
    for cls, c in pairs(seed.class) do
      if type(cls) == "string" and cls:match("^[A-Z]+$") and type(c) == "table" then
        local cur = r.class[cls]
        if type(cur) ~= "table" then cur = {}; r.class[cls] = cur end
        for tok, row in pairs(c) do
          if type(tok) == "string" then
            local new = holderRow(row, cls)
            if new then
              local old = cur[tok]
              local merged = merge(old, new)
              if merged == new and merged ~= old then
                cur[tok] = merged
                n = n + 1
              end
            end
          end
        end
      end
    end
  end
  r.seededFrom, r.seedId, r.seedAt = n, id, now
  return n
end


function HPI.NewIndex() return { spec = {}, class = {}, classN = {} } end



local indexVersions = setmetatable({}, { __mode = "k" })
function HPI.IndexVersion(idx) return indexVersions[idx] or 0 end
function HPI.IndexChanged(idx) indexVersions[idx] = HPI.IndexVersion(idx) + 1 end

local function bucket(idx, class, spec, make)
  local k = specKey(class, spec)
  local b = idx.spec[k]
  if not b and make then b = { arr = {}, by = {} }; idx.spec[k] = b end
  return b
end


local function countAbove(arr, v)
  local lo, hi = 1, #arr + 1
  while lo < hi do
    local mid = math.floor((lo + hi) / 2)
    if arr[mid] > v then lo = mid + 1 else hi = mid end
  end
  return lo - 1
end

function HPI.IndexPut(idx, class, spec, guid, points)
  if not (idx and class and spec and guid and plainNum(points)) then return end
  local b = bucket(idx, class, spec, true)
  local old = b.by[guid]
  if old == points then return end
  local arr = b.arr
  if old then
    local i = countAbove(arr, old) + 1
    while arr[i] ~= nil and arr[i] ~= old do i = i + 1 end
    if arr[i] == old then table.remove(arr, i) end
  end
  table.insert(arr, countAbove(arr, points) + 1, points)
  b.by[guid] = points
  HPI.IndexChanged(idx)
end


function HPI.IndexClassPut(idx, class, guid)
  if not (idx and class and guid) then return end
  local c = idx.class[class]
  if not c then c = {}; idx.class[class] = c end
  if not c[guid] then
    c[guid] = true; idx.classN[class] = (idx.classN[class] or 0) + 1
    HPI.IndexChanged(idx)
  end
end



function HPI.RowId(rec, key)
  local g = type(rec) == "table" and rec.guid
  if type(g) == "string" and g ~= "" then return g end
  if type(key) == "string" and key ~= "" then return key end
  return nil
end


function HPI.IndexDrop(idx, id)
  if not (idx and id) then return end
  HPI.IndexChanged(idx)
  for _, b in pairs(idx.spec) do
    local old = b.by[id]
    if old then
      local arr = b.arr
      local i = countAbove(arr, old) + 1
      while arr[i] ~= nil and arr[i] ~= old do i = i + 1 end
      if arr[i] == old then table.remove(arr, i) end
      b.by[id] = nil
    end
  end
  for class, c in pairs(idx.class) do
    if c[id] then c[id] = nil; idx.classN[class] = math.max(0, (idx.classN[class] or 1) - 1) end
  end
end







function HPI.RankReady()
  if HPI.FeatureOn and not HPI.FeatureOn("seed") then return true end
  return type(HPI.seedState) == "table" and HPI.seedState.done == true
end

function HPI.RankIn(idx, class, spec, guid, points, alt)
  if HPI.RankIdEligible and (not HPI.RankIdEligible(guid) or not HPI.RankIdEligible(alt)) then return nil end
  if not plainNum(points) then return nil end
  local b = idx and bucket(idx, class, spec, false)
  if not b then return 1, 1 end
  local above = countAbove(b.arr, points)
  local mine = (guid and b.by[guid]) or (alt and b.by[alt])
  if mine and mine > points then above = above - 1 end
  return 1 + above, #b.arr + (mine and 0 or 1)
end

function HPI.SpecCount(idx, class, spec)
  local n = 0
  for _, band in ipairs(idx and HPI.LEVEL_BANDS or {}) do
    local b = bucket(idx, class, HPI.RankSpec(spec, band), false)
    n = n + (b and #b.arr or 0)
  end
  return n
end
function HPI.ClassCount(idx, class) return idx and idx.classN[class] or 0 end



function HPI.BestUpdate(rec, card)
  if HPI.RankEligible and not HPI.RankEligible(rec) then return nil end
  if type(rec) ~= "table" or type(card) ~= "table" or card.partial or card.guessed or not card.spec then return nil end
  if type(rec.best) ~= "table" then rec.best = {} end
  local b = rec.best[card.spec]
  if type(b) ~= "table" then b = {}; rec.best[card.spec] = b end
  if b.wv ~= card.wv then b.points, b.wv = nil, card.wv end
  local raw = HPI.ScoreRaw(card)
  if plainNum(raw) and (not b.points or raw > b.points) then b.points, b.t = raw, card.t end
  if plainNum(card.ilvl) and not card.ilvlPartial and (not b.ilvl or card.ilvl > b.ilvl) then b.ilvl = card.ilvl end
  return b
end


function HPI.RowLevel(rec, card)
  local l = type(rec) == "table" and rec.level
  if not plainNum(l) and type(rec) == "table" and type(rec.inspect) == "table" then l = rec.inspect.level end
  if not plainNum(l) and type(card) == "table" then l = card.lv or card.level end
  return plainNum(l) and l or nil
end
function HPI.RankValue(rec, card)
  local p = HPI.ScoreRaw(card)
  local b = type(rec) == "table" and type(rec.best) == "table" and card and rec.best[card.spec]
  if type(b) == "table" and b.wv == card.wv and plainNum(b.points) and (not p or b.points > p) then return b.points end
  return p
end


local function sameHolder(old, holder)
  if type(old) ~= "table" then return false end
  if old.guid ~= nil and old.guid == holder.guid then return true end
  return old.key ~= nil and old.key == holder.key
end


local function holderGear(holder)
  local g = holder.gear
  if g == nil and type(holder.gearFn) == "function" then
    local ok, v = pcall(holder.gearFn)
    g = ok and v or nil
    holder.gear, holder.gearFn = g or false, nil
  end
  return type(g) == "string" and g or nil
end
HPI.HolderGear = holderGear
local function holderRow(holder, v, now, card, old)
  local row = { v = v, guid = holder.guid, name = holder.name, t = now, level = holder.level or card.level,
    key = holder.key, g = holderGear(holder) }
  if type(old) == "table" then
    if sameHolder(old, holder) then row.prev = old.prev
    else row.prev = { name = old.name, v = old.v, t = old.t } end
  end
  if type(holder.pass) == "table" then holder.pass[row] = true end
  return row
end





local function logBreak(records, kind, card, tok, old, holder, v, now)
  if type(old) ~= "table" or sameHolder(old, holder) then return end
  if old.seed == true then return end
  if type(holder.pass) == "table" and holder.pass[old] then return end
  if type(records.log) ~= "table" then records.log = {} end
  local log = records.log
  log[#log + 1] = { t = now, kind = kind, class = card.class, spec = kind ~= "stat" and card.spec or nil,
    stat = kind == "stat" and tok or nil, new = v, old = old.v, key = holder.key, name = holder.name,
    prevKey = old.key, prevName = old.name, shared = holder.shared and true or nil }
  while #log > HPI.REC_LOG_MAX do table.remove(log, 1) end
end







function HPI.RecordsRevalue(db, cards, now, y)
  local r = type(db) == "table" and db.records
  if type(r) ~= "table" or not r.resv or type(cards) ~= "table" then return 0 end
  local list = {}
  for _, h in pairs(cards) do
    if y then y() end
    if type(h) == "table" and type(h.card) == "table" and
      (not HPI.RankIdEligible or HPI.RankIdEligible(h.key)) then list[#list + 1] = h end
  end
  local function cardOf(R) return R and ((R.guid and cards[R.guid]) or (R.key and cards[R.key])) or nil end
  local n = 0
  local function redo(R, get, keep)
    if y then y() end
    local h = cardOf(R)
    if not h or not plainNum(R.v) or h.card.partial then return R end
    if keep and keep(h.card) then return R end
    local v = get(h.card)
    if plainNum(v) and v >= R.v - 1e-9 then return R end
    local best, bv
    for _, x in ipairs(list) do
      if y then y() end
      local xv = get(x.card)
      if plainNum(xv) and xv > 0 and (not bv or xv > bv + 1e-9) then best, bv = x, xv end
    end
    if not best then return nil, true end
    local row = { v = bv, guid = best.guid, key = best.key, name = best.name, level = best.level, t = now,
      g = best.gear, prev = R.prev, was = R.v }
    return row, true
  end
  local function apply(bucket, key, get, keep)
    local old = bucket[key]
    local row, changed = redo(old, get, keep)


    if bucket[key] == old then
      bucket[key] = row
      if changed then n = n + 1 end
    end
  end
  for class, c in pairs(r.class) do
    if type(c) == "table" then
      for _, tok in ipairs(HPI.RECORD_STATS) do
        if type(c[tok]) == "table" then
          apply(c, tok, function(card)
            if card.class ~= class or card.partial then return nil end
            return statValue(card, tok)
          end)
        end
      end
    end
  end
  for k, e in pairs(r.spec) do
    if type(e) == "table" then
      if type(e.points) == "table" then
        apply(e, "points", function(card)
          if card.partial or card.guessed or specKey(card.class, card.spec) ~= k then return nil end
          return HPI.ScoreRaw(card)
        end, function(card) return card.guessed or specKey(card.class, card.spec) ~= k end)
      end
    end
  end
  r.resv = nil
  r.revalued = { t = now, n = n }
  if n > 0 then HPI.RecordsChanged() end
  return n
end





function HPI.RecordsFill(db, cards, now, skipGuid, y)
  local r = type(db) == "table" and db.records
  if type(r) ~= "table" or type(cards) ~= "table" then return 0 end
  if type(r.toks) ~= "table" then r.toks = {} end
  local want = {}
  for _, tok in ipairs(HPI.RECORD_STATS) do if not r.toks[tok] then want[#want + 1] = tok end end
  if not want[1] then return 0 end
  local seen, n = {}, 0
  for _, h in pairs(cards) do
    if y then y() end
    local c = type(h) == "table" and h.card
    if type(c) == "table" and not c.partial and c.class and not seen[h] and (skipGuid == nil or h.guid ~= skipGuid) and
      (not HPI.RankIdEligible or HPI.RankIdEligible(h.key)) then
      seen[h] = true
      if type(r.class[c.class]) ~= "table" then r.class[c.class] = {} end
      local cr = r.class[c.class]
      for _, tok in ipairs(want) do
        local v = statValue(c, tok)
        if plainNum(v) and v > 0 and (type(cr[tok]) ~= "table" or not plainNum(cr[tok].v) or v > cr[tok].v + 1e-9) then
          local old = cr[tok]
          cr[tok] = { v = v, guid = h.guid, key = h.key, name = h.name, level = h.level, t = now, g = h.gear,
            prev = type(old) == "table" and plainNum(old.v) and { name = old.name, v = old.v, t = old.t } or nil,
            fill = true }
          n = n + 1
        end
      end
    end
  end
  for _, tok in ipairs(want) do r.toks[tok] = true end
  r.filled = { t = now, n = n, toks = #want }
  if n > 0 then HPI.RecordsChanged() end
  return n
end



function HPI.RecordsPassWanted(db)
  local r = type(db) == "table" and db.records
  if type(r) ~= "table" then return false end
  if r.resv then return true end
  if type(r.toks) ~= "table" then return true end
  for _, tok in ipairs(HPI.RECORD_STATS) do if not r.toks[tok] then return true end end
  return false
end

function HPI.RecordCheck(records, card, holder, now)
  local broken = {}
  if HPI.RankIdEligible and not HPI.RankIdEligible(holder and holder.key) then return broken end
  if type(records) ~= "table" or type(card) ~= "table" or card.partial or type(holder) ~= "table" then return broken end
  if not card.guessed and card.spec then
    local k = specKey(card.class, card.spec)
    local e = records.spec[k]
    if type(e) ~= "table" then e = {}; records.spec[k] = e end
    local raw = HPI.ScoreRaw(card)
    if plainNum(raw) and (not e.points or raw > e.points.v) then
      broken[#broken + 1] = { kind = "points", old = e.points and e.points.v, new = raw,
        oldGuid = e.points and e.points.guid, oldRow = e.points }
      logBreak(records, "points", card, nil, e.points, holder, raw, now)
      e.points = holderRow(holder, raw, now, card, e.points)
    end
    if plainNum(card.ilvl) and not card.ilvlPartial and (not e.ilvl or card.ilvl > e.ilvl.v + 1e-9) then
      broken[#broken + 1] = { kind = "ilvl", old = e.ilvl and e.ilvl.v, new = card.ilvl, oldGuid = e.ilvl and e.ilvl.guid,
        oldRow = e.ilvl }
      logBreak(records, "ilvl", card, nil, e.ilvl, holder, card.ilvl, now)
      e.ilvl = holderRow(holder, card.ilvl, now, card, e.ilvl)
    end
  end
  if card.class and type(card.totals) == "table" then
    local c = records.class[card.class]
    if type(c) ~= "table" then c = {}; records.class[card.class] = c end
    for _, tok in ipairs(HPI.RECORD_STATS) do
      local v = statValue(card, tok)
      if plainNum(v) and v > 0 and (not c[tok] or v > c[tok].v + 1e-9) then
        broken[#broken + 1] = { kind = "stat", token = tok, old = c[tok] and c[tok].v, new = v, oldGuid = c[tok] and c[tok].guid,
          oldRow = c[tok] }
        logBreak(records, "stat", card, tok, c[tok], holder, v, now)
        c[tok] = holderRow(holder, v, now, card, c[tok])
      end
    end
  end
  if broken[1] then HPI.RecordsChanged() end
  return broken
end

local function ilvlText(x)
  return (string.format("%.1f", math.floor(x * 10 + 0.5) / 10):gsub("%.0$", ""))
end
local function statText(tok, v)
  if PCT[tok] then return HPI.PctText(v) end
  return HPI.Thousands(v)
end


function HPI.RecordLine(broken, card, holder)
  if type(broken) ~= "table" or not broken[1] then return nil end
  local order = { points = 1, ilvl = 2, stat = 3 }
  local first = broken[1]
  for _, b in ipairs(broken) do if order[b.kind] < order[first.kind] then first = b end end

  local named = holder and not holder.self and type(holder.name) == "string" and holder.name ~= ""
  local head = function(label)
    if holder and holder.self then return "New " .. label .. " record by you: " end
    if named then return HPI.ColorName(holder.name, card.class) .. " set a new " .. label .. " record: " end
    return "New " .. label .. " record: "
  end
  local s
  if first.kind == "points" then
    s = head(HPI.SpecLabel(card.class, card.spec)) .. HPI.BRAND .. " " .. HPI.Thousands(HPI.CapScore(first.new)) ..
      (first.old and (", was " .. HPI.Thousands(HPI.CapScore(first.old))) or "") ..
      (HPI.WeightsCardMark and HPI.WeightsCardMark(card) or "")
  elseif first.kind == "ilvl" then
    s = head(HPI.SpecLabel(card.class, card.spec)) .. "item level " .. ilvlText(first.new) ..
      (first.old and (", was " .. ilvlText(first.old)) or "")
  else
    s = head(HPI.SpecLabel(card.class, nil)) .. statText(first.token, first.new) .. " " ..
      STAT_WORD[first.token] .. (first.old and (", was " .. statText(first.token, first.old)) or "")
  end
  local more = #broken - 1
  if more > 0 then s = s .. ", and " .. more .. (more == 1 and " more record" or " more records") end

  if holder and holder.shared then
    local by = type(holder.by) == "string" and holder.by ~= "" and (HPI.SenderName and HPI.SenderName(holder.by) or holder.by)
    s = s .. (by and (" (shared by " .. by .. ")") or " (shared)")
  end
  return s
end









local SEED_EPS = 1e-6
function HPI.ShouldAnnounce(broken, card, holder, idx, state, now, settings)
  state, settings = state or {}, settings or {}
  if not state.seeded or state.seeding or type(broken) ~= "table" or not broken[1] then return nil, false end
  local lowOK = settings.recordLowLevel == true
  local lvl = holder and holder.level
  if not lowOK and not (plainNum(lvl) and lvl >= (HPI.REC_ANNOUNCE_LEVEL or 60)) then return nil, false end
  local keep = {}
  for _, b in ipairs(broken) do
    local enough
    if b.kind == "stat" then enough = HPI.ClassCount(idx, card.class) >= HPI.REC_MIN_SEEN
    else enough = HPI.SpecCount(idx, card.class, card.spec) >= HPI.REC_MIN_SEEN end
    local other
    if type(b.oldRow) == "table" and b.oldRow.seed == true then
      local own = holder and holder.self and type(b.oldRow.name) == "string" and b.oldRow.name == holder.name
      other = not own and plainNum(b.new) and plainNum(b.old) and
        b.new > b.old + math.max(SEED_EPS, math.abs(b.old) * 1e-9)
    else
      other = b.oldGuid ~= nil and not (holder and holder.self and b.oldGuid == holder.guid)
    end
    if enough and b.old ~= nil and other then keep[#keep + 1] = b end
  end
  if not keep[1] then return nil, false end
  local line = HPI.RecordLine(keep, card, holder)
  local sound = settings.recordSound ~= false and (not state.lastSound or now - state.lastSound >= HPI.REC_SOUND_GAP)
  if sound then state.lastSound = now end
  return line, sound
end




function HPI.RecordSaidKey(card, holder)
  local who = type(holder) == "table" and (holder.guid or holder.key) or nil
  if who == nil or type(card) ~= "table" or not card.class or not card.spec then return nil end
  return tostring(who) .. "\1" .. specKey(card.class, card.spec)
end


function HPI.SeedNew(db)
  local keys = {}
  for k, p in pairs(db and db.players or {}) do if type(p) == "table" and type(p.inspect) == "table" then keys[#keys + 1] = k end end
  table.sort(keys)

  return { keys = keys, i = 1, pass = 1, retry = {}, retried = 0, db = db, done = false, handled = 0,
    pass_rows = setmetatable({}, { __mode = "k" }) }
end





function HPI.CardIntoRecords(rec, card, idx, records, now, key, holderExtra, kept)
  if HPI.RankEligible and not HPI.RankEligible(rec) then return nil end
  if type(card) ~= "table" or card.partial then return nil end
  local id = HPI.RowId(rec, key)
  if idx and key and id ~= key then HPI.IndexDrop(idx, key) end
  if not card.guessed then
    HPI.BestUpdate(rec, card)
    local v = HPI.RankValue(rec, card)
    if v then HPI.IndexPutLevel(idx, card.class, card.spec, id, v, HPI.RowLevel(rec, card)) end
  end
  HPI.IndexClassPut(idx, card.class, id)
  local holder = { guid = id, key = key, name = HPI.FullName and HPI.FullName(rec) or rec.name, level = rec.level }


  if HPI.ScoredGearCode then holder.gearFn = function() return HPI.ScoredGearCode(rec, key, kept) end end

  if type(holderExtra) == "table" then holder.pass, holder.shared = holderExtra.pass, holderExtra.shared end
  if holder.shared == nil and (rec.src == "sync" or rec.src == "self") then holder.shared = true end
  return HPI.RecordCheck(records, card, holder, now)
end



function HPI.SeedStep(state, opts)
  opts = opts or {}
  if state.done or state.rowsDone then return true, 0 end
  if not opts.canCompute then return false, 0 end
  local db, records = state.db, state.db.records
  local n, worked = 0, false
  local clock = type(opts.clock) == "function" and opts.clock or nil
  local t0 = clock and clock()
  while n < HPI.SEED_SLICE do
    if worked and t0 and clock() - t0 >= HPI.SEED_BUDGET_MS then break end
    local row = state.row
    if not row then
      local list = state.pass == 1 and state.keys or state.retry
      local key = list[state.i]
      if not key then
        if state.pass == 1 then state.pass, state.i = 2, 1
        else


          if not opts.deferBoard and HPI.BoardListIntoIndex and opts.idx then
            if state.boardJob and not state.boardJob.done then return false, n end
            if not state.boardJob or not state.boardJob.applied then
              local ok, _, job = pcall(HPI.BoardListIntoIndex, opts.idx)
              state.boardJob = ok and job or nil
              if state.boardJob and not state.boardJob.done then return false, n end
            end
          end
          state.rowsDone = true
          if not opts.deferBoard then state.done, records.seeded = true, true end
          break
        end
      else
        state.i = state.i + 1
        local p = db.players[key]
        if type(p) == "table" and type(p.inspect) == "table" then
          state.row = { key = key, p = p, phase = 1, now = opts.now }
        else n = n + 1 end
      end
    else
      worked = true
      local p, key, card = row.p, row.key, row.card
      if row.phase == 1 then
        if HPI.ScoreWaits and HPI.ScoreWaits(p) then row.card = nil
        elseif HPI.CardWaits and HPI.CardWaits(p, p.pts, opts.enchCounted == true) then
          row.card = p.pts
          if state.pass == 2 then state.retried = state.retried + 1 end
        else
          if state.pass == 2 then p.pts = nil; state.retried = state.retried + 1 end
          row.card = HPI.CardFor(p, opts)
        end
        row.phase = 2
      elseif row.phase == 2 then
        if card and HPI.CardFillExtras and HPI.CardFillExtras(p, card) then state.filled = (state.filled or 0) + 1 end
        if card and card.partial then
          if state.pass == 1 and not (HPI.GaveUpHeld and HPI.GaveUpHeld(card)) then state.retry[#state.retry + 1] = key end
        end
        row.phase = card and not card.partial and 3 or 6
      elseif row.phase == 3 then
        HPI.CardIntoRecords(p, card, opts.idx, records, row.now, key, { pass = state.pass_rows })
        row.phase = 4
      elseif row.phase == 4 then
        if HPI.SnapMerge and HPI.SnapOf then HPI.SnapMerge(db, key, HPI.SnapOf(p, card, key)) end
        row.phase = 5
      elseif row.phase == 5 then
        if HPI.OutfitMerge then pcall(HPI.OutfitMerge, db, key, p, card, row.now) end
        row.phase = 6
      else
        if opts.raceFor and state.pass == 1 and not (p.race and p.sex) and p.guid then pcall(opts.raceFor, p) end
        state.row = nil
        n = n + 1
      end
    end
  end
  state.handled = n
  return state.done or state.rowsDone == true, n
end
