







local ADDON, HPI = ...

local VT = { MAX = 3000, LAST_RUNS = 50, OLD = 60 * 86400, FEW = 3 }
HPI.VOTES = VT

local function num(v) return type(v) == "number" and v == v end
local function r1(x) return string.format("%.1f", math.floor(x * 10 + 0.5) / 10) end

function HPI.VotesInit(db)
  if type(db) ~= "table" then return nil end
  local V = db.votes
  if type(V) ~= "table" then V = {}; db.votes = V end
  V.v = 1
  if type(V.list) ~= "table" then V.list = {} end
  if V.mine ~= nil and type(V.mine) ~= "table" then V.mine = nil end
  return V
end
local function votes(db)
  if type(db) ~= "table" then return nil end
  if type(db.votes) ~= "table" or type(db.votes.list) ~= "table" then HPI.VotesInit(db) end
  return db.votes
end

local cache = {}
function HPI.StarsDirty(key) if key then cache[key] = nil else cache = {} end end

local function selfKey() return HPI.GroupSelfKey and HPI.GroupSelfKey() or nil end


local function runWith(db, run, key)
  local r = HPI.RatingRun and HPI.RatingRun(db, run) or (HPI.RunView and HPI.RunView(db, run))
  if not r or type(r.m) ~= "table" or not r.m[key] then return nil end
  return r
end


function HPI.VoteSet(db, run, key, stars, now, note)
  local Vv = votes(db)
  if not Vv or type(run) ~= "string" or type(key) ~= "string" then return false, "no run" end
  local me = selfKey()
  if key == me then return false, "not yourself" end
  local r = runWith(db, run, key)
  if not r then return false, "not in that run" end
  local id = run .. "|" .. key
  local old = Vv.list[id]
  local words = note ~= nil and HPI.RatingNote and HPI.RatingNote(note) or (old and old.n)
  if stars == nil and (note == nil or not words or words == "") then Vv.list[id] = nil; HPI.StarsDirty(key); return true end
  if stars ~= nil and (not num(stars) or stars ~= math.floor(stars) or stars < 1 or stars > 5) then return false, "1 to 5 stars" end
  Vv.list[id] = { r = me, p = key, run = run, role = r.m[key].role or r.m[key].r, s = stars,
    t = num(now) and now or HPI.Now(), n = words ~= "" and words or nil }

  local n = 0
  for _ in pairs(Vv.list) do n = n + 1 end
  while n > VT.MAX do
    local oldK, oldT
    for k, v in pairs(Vv.list) do if not oldT or (v.t or 0) < oldT then oldK, oldT = k, v.t or 0 end end
    Vv.list[oldK] = nil
    n = n - 1
  end
  HPI.StarsDirty(key)
  return true
end

function HPI.VoteGet(db, run, key)
  local Vv = votes(db)
  local v = Vv and run and key and Vv.list[run .. "|" .. key]
  return v and v.s or nil
end


function HPI.StarsFrom(list, now)
  local l = {}
  for _, v in ipairs(type(list) == "table" and list or {}) do
    if type(v) == "table" and num(v.s) and v.s >= 1 and v.s <= 5 then l[#l + 1] = v end
  end
  if #l == 0 then return nil end
  table.sort(l, function(a, b) return (a.t or 0) > (b.t or 0) end)
  while #l > VT.LAST_RUNS do table.remove(l) end
  local sum, wsum, raters, nr, spread = 0, 0, {}, 0, { 0, 0, 0, 0, 0 }
  for _, v in ipairs(l) do
    local w = (num(now) and num(v.t) and now - v.t > VT.OLD) and 0.5 or 1
    sum, wsum = sum + v.s * w, wsum + w
    local r = v.r or "?"
    if not raters[r] then raters[r] = true; nr = nr + 1 end
    local b = math.floor(v.s + 0.5)
    spread[b] = spread[b] + 1
  end
  return { avg = sum / wsum, runs = #l, raters = nr, few = nr < VT.FEW, spread = spread }
end


function HPI.StarsText(s)
  if type(s) ~= "table" or not num(s.avg) then return "" end
  return r1(s.avg) .. " stars, " .. s.runs .. (s.runs == 1 and " run" or " runs") .. (s.few and ", few ratings" or "")
end


function HPI.StarsSpreadText(s)
  if type(s) ~= "table" or type(s.spread) ~= "table" then return "" end
  local words = { "one", "two", "three", "four", "five" }
  local out = {}
  for i = 5, 1, -1 do if (s.spread[i] or 0) > 0 then out[#out + 1] = s.spread[i] .. " " .. words[i] end end
  return "Stars: " .. table.concat(out, ", ")
end





HPI.REVIEW_CHARS = 200
local function reviews(db)
  local Vv = votes(db)
  if not Vv then return nil end
  if type(Vv.reviews) ~= "table" then Vv.reviews = {} end
  return Vv.reviews
end
function HPI.ReviewGet(db, key)
  local R = type(key) == "string" and type(db) == "table" and type(db.votes) == "table" and
    type(db.votes.reviews) == "table" and db.votes.reviews[key] or nil
  if type(R) ~= "table" then return nil end
  if not (num(R.s) or (type(R.text) == "string" and R.text ~= "")) then return nil end
  return R
end


function HPI.ReviewSet(db, key, stars, text, now)
  local list = reviews(db)
  if not list or type(key) ~= "string" or key == "" then return false, "no player" end
  if key == selfKey() then return false, "not yourself" end
  if stars ~= nil and (not num(stars) or stars ~= math.floor(stars) or stars < 1 or stars > 5) then
    return false, "1 to 5 stars"
  end
  text = type(text) == "string" and text:gsub("[\r\n]+", " "):gsub("^%s+", ""):gsub("%s+$", "") or ""
  text = text:gsub("|", "/")
  if #text > HPI.REVIEW_CHARS then text = text:sub(1, HPI.REVIEW_CHARS) end
  now = num(now) and now or HPI.Now()
  if stars == nil and text == "" then
    list[key] = nil; HPI.StarsDirty(key); return true, "cleared"
  end
  local old = list[key]
  list[key] = { s = stars, text = text ~= "" and text or nil, t = type(old) == "table" and num(old.t) and old.t or now,
    e = now }
  HPI.StarsDirty(key)
  return true, "saved"
end

function HPI.ReviewText(R, opts)
  if type(R) ~= "table" then return nil end
  opts = opts or {}
  local bits = {}
  if num(R.s) then bits[#bits + 1] = R.s .. "/5 stars" end
  local day = num(R.t) and HPI.DayText and HPI.DayText(R.t) or nil
  if day then
    local ed = num(R.e) and num(R.t) and HPI.DayText(R.e) ~= day and HPI.DayText(R.e) or nil
    bits[#bits + 1] = day .. (ed and (", edited " .. ed) or "")
  end
  local s = table.concat(bits, ", ")
  local words = type(R.text) == "string" and R.text ~= "" and R.text or nil
  if words and num(opts.chars) and #words > opts.chars then words = words:sub(1, math.max(1, opts.chars - 3)) .. "..." end
  if words then s = s .. (s ~= "" and ": " or "") .. "\"" .. words .. "\"" end
  return s
end

function HPI.ReviewKeyOf(p)
  if type(p) ~= "table" then return nil end
  local db = HPI.db
  local players = type(db) == "table" and type(db.players) == "table" and db.players or {}
  local k = HPI.Key and HPI.Key(p.name, p.sur)
  if k and players[k] == p then return k end
  if type(HPI.cardKey) == "string" and players[HPI.cardKey] == p then return HPI.cardKey end
  for key, row in pairs(players) do if row == p then return key end end
  return nil
end

function HPI.ReviewLine(key, chars)
  local R = HPI.db and HPI.ReviewGet(HPI.db, key)
  if not R then return nil end
  return { text = "Your review: " .. HPI.ReviewText(R, { chars = chars or 60 }), hex = "ffd100" }
end


function HPI.Stars(db, key, now)
  if type(key) ~= "string" then return nil end
  local c = cache[key]
  if c ~= nil and db == HPI.db then return c or nil end
  local Vv = votes(db)
  local list = {}
  for _, v in pairs(Vv and Vv.list or {}) do if v.p == key and num(v.s) then list[#list + 1] = v end end

  local R = HPI.ReviewGet(db, key)
  if R and num(R.s) then list[#list + 1] = { run = "review", p = key, s = R.s, t = R.e or R.t or now, r = selfKey() } end
  if #list == 0 then
    local p = type(db) == "table" and type(db.players) == "table" and db.players[key]
    if type(p) == "table" and (p.rating == "good" or p.rating == "bad") then
      list[1] = { run = "thumb", s = p.rating == "good" and 5 or 1, t = num(p.last) and p.last or now, r = selfKey() }
    end
  end
  local s = HPI.StarsFrom(list, num(now) and now or HPI.Now())
  if db == HPI.db then cache[key] = s or false end
  return s
end


local function lastSeen(p)
  local s = type(p) == "table" and type(p.seen) == "table" and p.seen[1]
  if type(s) == "table" and num(s.t) then return s.t, type(s.zone) == "string" and s.zone or nil end
  return nil
end

function HPI.VetIlvl(db, key)
  local p = db.players and db.players[key]
  local best, bt
  local card = type(p) == "table" and p.pts
  if type(card) == "table" and num(card.ilvl) then best, bt = card.ilvl, card.t end
  local e = type(db.snaps) == "table" and type(db.snaps.by) == "table" and db.snaps.by[key]
  local cur = type(e) == "table" and (e.cur or (type(e.marks) == "table" and e.marks[#e.marks])) or nil
  if type(cur) == "table" and num(cur.ilvl) and (not bt or (num(cur.t) and cur.t > bt)) then best, bt = cur.ilvl, cur.t end
  return best, bt
end


function HPI.VetAnswer(db, key, now)
  if type(db) ~= "table" or type(key) ~= "string" then return nil end
  local a = {}
  local G = db.groups
  local b = type(G) == "table" and type(G.by) == "table" and G.by[key]
  if type(b) == "table" then
    a.grouped = num(b.n) and b.n or nil
    a.lastT = num(b.last) and b.last or nil
    a.lastPlace = type(b.place) == "string" and b.place or nil
    a.runs = num(b.nr) and b.nr or nil
    if num(b.fights) and b.fights > 0 then
      a.fights = b.fights
      a.dps = math.floor((b.dps or 0) / b.fights + 0.5)
      a.hps = math.floor((b.hps or 0) / b.fights + 0.5)
    end
  end
  local s = HPI.Stars(db, key, now)
  if s then
    local v = math.floor(s.avg * 10 + 0.5) / 10
    a.stars = math.max(1, math.min(5, v))
  end
  local p = type(db.players) == "table" and db.players[key]
  if type(p) == "table" then
    a.seenT, a.seenPlace = lastSeen(p)
    a.ilvl, a.ilvlT = HPI.VetIlvl(db, key)
  end
  if next(a) == nil then return nil end
  return a
end
function HPI.VetAnswerFor(key)
  if not HPI.db or HPI.db.settings.vetAnswer == false then return nil end
  return HPI.VetAnswer(HPI.db, key, HPI.Now())
end


local function hm(min)
  min = math.floor(min or 0)
  if min < 60 then return min .. " min" end
  local h, m = math.floor(min / 60), min % 60
  return h .. " h" .. (m > 0 and (" " .. m .. " min") or "")
end
local function times(n) return n == 1 and "once" or (n == 2 and "twice") or (n .. " times") end
local function per(b)
  if not (num(b.fights) and b.fights > 0) then return nil end
  local d, h = (b.dps or 0) / b.fights, (b.hps or 0) / b.fights
  local main = h > d and (HPI.Thousands(math.floor(h + 0.5)) .. " healing per second") or
    (HPI.Thousands(math.floor(d + 0.5)) .. " damage per second")
  local dn = b.deaths or 0
  return main .. ", " .. dn .. (dn == 1 and " death" or " deaths") .. " in " .. b.fights ..
    (b.fights == 1 and " fight." or " fights.")
end
HPI.VetPerText = per


function HPI.VetHistory(db, key, now)
  local out = {}
  local G = type(db) == "table" and db.groups
  local b = type(G) == "table" and type(G.by) == "table" and G.by[key]
  local p = type(db) == "table" and type(db.players) == "table" and db.players[key]
  if type(b) == "table" then
    out[#out + 1] = "Grouped " .. times(b.n or 0) .. ", " .. hm(b.min) .. " together."
    if num(b.last) then out[#out + 1] = "Last " .. HPI.DayText(b.last) .. ", " .. tostring(b.place or "?") .. "." end
    if (b.nr or 0) > 0 then
      local parts = {}
      if (b.fin or 0) > 0 then parts[#parts + 1] = b.fin .. " finished" end
      if (b.fell or 0) > 0 then parts[#parts + 1] = b.fell .. " fell apart" end
      if (b.ended or 0) > 0 then parts[#parts + 1] = b.ended .. " ended" end
      out[#out + 1] = "Runs: " .. table.concat(parts, ", ") .. "."
    end
    local pr = per(b)
    if pr then out[#out + 1] = pr end
  else
    out[#out + 1] = "Not grouped with you yet."
  end
  if type(p) == "table" then
    local il, it = HPI.VetIlvl(db, key)
    if il then
      out[#out + 1] = "Item level " .. HPI.IlvlText(il) .. (num(it) and num(now) and (", " .. HPI.AgoWords(now - it)) or "") .. "."
    end
    local st, sz = lastSeen(p)
    if st and num(now) then out[#out + 1] = "Last seen " .. HPI.AgoWords(now - st) .. (sz and (" in " .. sz) or "") .. "." end
  end
  local Vv = votes(db)
  local mine = {}
  for _, v in pairs(Vv and Vv.list or {}) do if v.p == key and num(v.s) then mine[#mine + 1] = v end end
  local s = HPI.StarsFrom(mine, now)
  if s then
    out[#out + 1] = "Your stars: " .. r1(s.avg) .. ", " .. s.runs .. (s.runs == 1 and " run." or " runs.")
  elseif type(p) == "table" and p.rating == "good" then out[#out + 1] = "Your thumb: up."
  elseif type(p) == "table" and p.rating == "bad" then out[#out + 1] = "Your thumb: down."
  elseif type(b) == "table" then out[#out + 1] = "You have not rated them." end
  if type(p) == "table" and type(p.note) == "string" and p.note ~= "" then out[#out + 1] = "Your note: " .. p.note end
  local R = HPI.ReviewGet(db, key)
  if R then out[#out + 1] = "Your review: " .. HPI.ReviewText(R, { chars = 90 }) end
  if #out == 1 and out[1] == "Not grouped with you yet." then return out end
  return out
end



function HPI.VetAnswerLine(a, from, now)
  if type(a) ~= "table" then return "" end
  local parts = {}
  if num(a.stars) then
    local s = a.stars == math.floor(a.stars) and tostring(a.stars) or r1(a.stars)
    parts[#parts + 1] = s .. (a.stars == 1 and " star" or " stars")
  end
  if num(a.grouped) then parts[#parts + 1] = "grouped " .. times(a.grouped) end
  if num(a.fights) and a.fights > 0 then
    local h, d = a.hps or 0, a.dps or 0
    parts[#parts + 1] = (h > d and (HPI.Thousands(h) .. " hps") or (HPI.Thousands(d) .. " dps")) .. " in " .. a.fights ..
      (a.fights == 1 and " fight" or " fights")
  end
  if num(a.lastT) then parts[#parts + 1] = "last " .. HPI.DayText(a.lastT) .. (a.lastPlace and (" in " .. a.lastPlace) or "")
  elseif a.lastPlace then parts[#parts + 1] = "last in " .. a.lastPlace end
  if num(a.ilvl) then parts[#parts + 1] = "item level " .. HPI.IlvlText(a.ilvl) end
  if num(a.seenT) and num(now) then
    parts[#parts + 1] = "seen " .. HPI.AgoWords(now - a.seenT) .. (a.seenPlace and (" in " .. a.seenPlace) or "")
  end
  if #parts == 0 then parts[1] = "knows them" end
  local text = table.concat(parts, ", ")
  return text:sub(1, 1):upper() .. text:sub(2) .. " - said by " .. tostring(from or "someone")
end


function HPI.VetHeardSummary(list)
  local n = #(type(list) == "table" and list or {})
  if n == 0 then return "No one online knows them." end
  local s, c = 0, 0
  for _, e in ipairs(list) do if num(e.a and e.a.stars) then s, c = s + e.a.stars, c + 1 end end
  local out = n .. (n == 1 and " player knows them." or " players know them.")
  if c > 0 then out = out .. " " .. r1(s / c) .. " stars from " .. c .. "." end
  return out
end


function HPI.VetShiftRows(key, now)
  local db = HPI.db
  local rows = {}
  if not db or type(key) ~= "string" then return rows end
  now = now or HPI.Now()
  local s = HPI.Stars(db, key, now)
  if s then
    rows[#rows + 1] = { text = HPI.StarsText(s), hex = "ffd100" }
    rows[#rows + 1] = { text = HPI.StarsSpreadText(s), hex = "c7c7cf" }
  end
  local b = type(db.groups) == "table" and db.groups.by[key]
  if type(b) == "table" then
    rows[#rows + 1] = { text = "Grouped " .. times(b.n or 0) .. (b.place and (", last in " .. b.place) or ""), hex = "e8e8e8" }
    local pr = per(b)
    if pr then rows[#rows + 1] = { text = pr:gsub("%.$", ""), hex = "e8e8e8" } end
  end
  while #rows > 4 do table.remove(rows, 2) end
  return rows
end


function HPI.VetKeyFromText(text)
  if type(text) ~= "string" then return nil, "no name" end
  text = text:gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then return nil, "no name" end
  local key, why = HPI.FindPlayer(text)
  if key then return key end
  local want = text:lower()
  local G = HPI.db and HPI.db.groups
  local hit = {}
  for k, b in pairs(G and G.by or {}) do
    local full = HPI.FullName({ name = b.name, sur = b.sur }, " ")
    if k:lower() == want or (full and full:lower() == want) or (type(b.name) == "string" and b.name:lower() == want) then
      hit[#hit + 1] = k
    end
  end
  if #hit == 1 then return hit[1] end
  if #hit > 1 then return nil, "more than one player named " .. text end
  return nil, why == "not stored" and ("no player named " .. text .. " is stored") or why
end


function HPI.CardStarsText(key, own)
  if not HPI.db then return "" end
  if own then
    local m = HPI.db.votes and HPI.db.votes.mine
    if type(m) == "table" and num(m.avg) and num(m.n) and m.n > 0 then
      return "Your stars: " .. r1(m.avg) .. " from " .. m.n .. (m.n == 1 and " player" or " players")
    end
    return "No stars for you yet"
  end
  local s = HPI.Stars(HPI.db, key, HPI.Now())
  local out = s and HPI.StarsText(s) or ""

  local R = HPI.ReviewGet(HPI.db, key)
  if R then out = out .. (out ~= "" and "  " or "") .. "Your review: " .. (num(R.s) and (R.s .. "/5") or "words only") end
  return out
end
