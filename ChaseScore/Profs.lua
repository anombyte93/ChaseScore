 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
 
local ADDON, HPI = ...

local DAY = 86400
local P = { KEEP_CONFIRMED = 60 * DAY, KEEP_LIKELY = 180 * DAY, ADVERT_FRESH = 21 * DAY, ADVERT_MANY = 60 * DAY,
  KEEP_MAYBE = 120 * DAY, PLAYERS_MAX = 3000, ITEMS_MAX = 8, NAME_MAX = 60, MSG_MAX = 400, READ_DELAY = 0.5,
  GAP = { advert = 600, link = 600, craft = 20, ench = 20, made = 60, auction = 3600 }, TRADE_WAIT = 10,
  CONFIRMED = { link = true, craft = true, ench = true, made = true } }
HPI.Profs = P
P.ORDER = { "bs", "lw", "tail", "alch", "eng", "ench", "cook", "fa", "mining", "herb", "skin" }
P.NAME = { bs = "Blacksmithing", lw = "Leatherworking", tail = "Tailoring", alch = "Alchemy", eng = "Engineering",
  ench = "Enchanting", cook = "Cooking", fa = "First Aid", mining = "Mining", herb = "Herbalism", skin = "Skinning" }
P.SHORT = { bs = "BS", lw = "LW", tail = "Tailor", alch = "Alch", eng = "Eng", ench = "Ench", cook = "Cook", fa = "FA",
  mining = "Mining", herb = "Herbs", skin = "Skinning" }
P.WORD = { [3] = "confirmed", [2] = "likely", [1] = "maybe" }
P.HEX = "c8b490"  
P.probe = { chat = 0, adverts = 0, links = 0, tradeskill = 0, casts = 0, castsHidden = 0, inspects = 0, madeReads = 0,
  madeFound = 0, tipMade = 0, ahResults = 0, ahOwners = 0, trades = 0 }

local function num(v) return type(v) == "number" and v == v end
local function plain(v) return v ~= nil and not (HPI.IsSecret and HPI.IsSecret(v)) end
local function str(v) return type(v) == "string" and v ~= "" and plain(v) end
local function settings() return HPI.db and HPI.db.settings or {} end
local function on(k) return HPI.db ~= nil and settings().profInfer ~= false and (k == nil or settings()[k] ~= false) end

 
P.SETTINGS = { "profInfer", "profChat", "profHover" }
do
  local D = HPI.DEFAULTS and HPI.DEFAULTS.settings
  local inOrder = {}
  for _, k in ipairs(type(HPI.SETTING_ORDER) == "table" and HPI.SETTING_ORDER or {}) do inOrder[k] = true end
  for _, k in ipairs(P.SETTINGS) do
    if type(D) == "table" and D[k] == nil then D[k] = true end
    if type(HPI.SETTING_SPEC) == "table" and not HPI.SETTING_SPEC[k] then HPI.SETTING_SPEC[k] = { kind = "bool" } end
    if type(HPI.SETTING_ORDER) == "table" and not inOrder[k] then HPI.SETTING_ORDER[#HPI.SETTING_ORDER + 1] = k end
  end
end

 
 
function P.Norm(s)
  if not str(s) then return nil end
  return (string.lower(s):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", "-"))
end
local norm = P.Norm

 
function P.CleanName(s)
  if not str(s) or #s > 200 then return nil end
  local linked = s:match("|Hplayer:([^:|]+)")
  if linked then s = linked end
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
  if s == "" or #s > P.NAME_MAX or s:find("[|<>%[%]%d]") then return nil end
  return s
end

 
function P.KeyFromName(name)
  name = P.CleanName(name)
  if not name then return nil end
  local key
  if HPI.InteractKeyFromName then
    local ok, k = pcall(HPI.InteractKeyFromName, name)
    if ok and str(k) then key = k end
  end
  return norm(key or name)
end

 
function P.IsMine(name)
  if not str(name) then return false end
  if HPI.InteractIsMine then
    local ok, r = pcall(HPI.InteractIsMine, name)
    if ok then return r == true end
  end
  local f = norm(name)
  for _, n in ipairs(type(HPI.MY_CHARS) == "table" and HPI.MY_CHARS or {}) do if norm(n) == f then return true end end
  for _, k in ipairs(HPI.OwnKeys and HPI.OwnKeys() or {}) do if norm(k) == f then return true end end
  return false
end

 
local function dataRow(tbl, id)
  local D = HPI.PROF_DATA
  local v = type(D) == "table" and type(D[tbl]) == "table" and num(id) and D[tbl][id] or nil
  if type(v) ~= "string" then return nil end
  local code, skill = v:match("^(%a+):(%d+)$")
  if not code or not P.NAME[code] then return nil end
  return code, tonumber(skill)
end
function P.MadeOf(itemID) return dataRow("made", itemID) end
function P.SpellOf(spellID) return dataRow("spell", spellID) end
function P.RecipeOf(itemID) return dataRow("recipe", itemID) end

 
function P.DB(db)
  db = db or HPI.db
  if type(db) ~= "table" then return nil end
  local s = db.profInfer
  if type(s) ~= "table" then s = { v = 1 }; db.profInfer = s end
  if type(s.by) ~= "table" then s.by = {} end
  return s
end

local function trimPlayers(by)
  local keys = {}
  for k, v in pairs(by) do keys[#keys + 1] = { k = k, t = type(v) == "table" and num(v.t) and v.t or 0 } end
  if #keys <= P.PLAYERS_MAX then return end
  table.sort(keys, function(a, b) return a.t > b.t end)
  for i = P.PLAYERS_MAX + 1, #keys do by[keys[i].k] = nil end
end
local function trimItems(i)
  local keys = {}
  for id, t in pairs(i) do keys[#keys + 1] = { id = id, t = t } end
  if #keys <= P.ITEMS_MAX then return end
  table.sort(keys, function(a, b) return a.t > b.t end)
  for x = P.ITEMS_MAX + 1, #keys do i[keys[x].id] = nil end
end

 
 
function P.Note(db, key, prof, kind, now, o)
  local s = P.DB(db)
  if not s or type(key) ~= "string" or key == "" or #key > P.NAME_MAX or not P.NAME[prof] or not P.GAP[kind]
    or not num(now) then return false end
  o = type(o) == "table" and o or {}
  local who = s.by[key]
  if type(who) ~= "table" then who = { t = now, p = {} }; s.by[key] = who end
  if type(who.p) ~= "table" then who.p = {} end
  local pf = who.p[prof]
  if type(pf) ~= "table" then pf = {}; who.p[prof] = pf end
  local e = pf[kind]
  local item = num(o.item) and o.item > 0 and o.item < 1e7 and math.floor(o.item) or nil
  if type(e) ~= "table" then
    e = { n = 0, t = 0, f = now }
    pf[kind] = e
  else
     
    local same = item == nil or (type(e.i) == "table" and e.i[item] ~= nil)
    if same and num(e.t) and now - e.t < P.GAP[kind] then
      if item and e.i then e.i[item] = now end
      return false
    end
  end
  e.n = (num(e.n) and e.n or 0) + 1
  e.t = math.max(num(e.t) and e.t or 0, now)
  if num(o.skill) and o.skill >= 1 and o.skill <= 450 and (not num(e.s) or o.skill > e.s) then e.s = math.floor(o.skill) end
  if type(o.c) == "string" and #o.c <= 12 and o.c:match("^%a+$") then e.c = o.c end
  if item then
    if type(e.i) ~= "table" then e.i = {} end
    e.i[item] = now
    trimItems(e.i)
  end
  who.t = math.max(who.t or 0, now)
  trimPlayers(s.by)
  return true
end

local function count(t) local n = 0; for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end; return n end

 
function P.KindLevel(kind, e, now)
  if type(e) ~= "table" or not num(e.t) then return nil end
  local age = now - e.t
  if P.CONFIRMED[kind] then
    if age <= P.KEEP_CONFIRMED then return 3 end
    if age <= P.KEEP_LIKELY then return 2 end
    return nil
  end
  if kind == "advert" then
    if age <= P.ADVERT_FRESH or ((e.n or 0) >= 3 and age <= P.ADVERT_MANY) then return 2 end
    if age <= P.KEEP_MAYBE then return 1 end
    return nil
  end
  if kind == "auction" then
    if count(e.i) >= 3 and age <= P.ADVERT_MANY then return 2 end
    if age <= P.KEEP_MAYBE then return 1 end
    return nil
  end
  return nil
end

 
function P.Prune(db, now)
  local s = P.DB(db)
  if not s or not num(now) then return 0 end
  local dropped = 0
  for key, who in pairs(s.by) do
    local any = false
    for prof, pf in pairs(type(who) == "table" and type(who.p) == "table" and who.p or {}) do
      local keep = false
      for kind, e in pairs(type(pf) == "table" and pf or {}) do
        if P.KindLevel(kind, e, now) then keep = true else pf[kind] = nil; dropped = dropped + 1 end
      end
      if keep then any = true else who.p[prof] = nil end
    end
    if not any then s.by[key] = nil end
  end
  return dropped
end

 
 
 
function P.IsGear(itemID)
  if not num(itemID) then return false end
  local inst = HPI.Global and (HPI.Global("C_Item.GetItemInfoInstant") or HPI.Global("GetItemInfoInstant"))
  if type(inst) == "function" then
    local _, _, _, loc, _, cls = HPI.Safe(inst, itemID)
    if loc ~= nil or cls ~= nil then
      return (type(loc) == "string" and loc ~= "" and loc ~= "INVTYPE_NON_EQUIP_IGNORE") or cls == 1 or cls == 2 or cls == 4
    end
  end
  local CI = HPI.Global and HPI.Global("C_Item")
  local get = (type(CI) == "table" and CI.GetItemInfo) or (HPI.Global and HPI.Global("GetItemInfo"))
  local r = { HPI.Safe(get, "item:" .. itemID) }
  local loc, cls = r[9], r[12]
  return (type(loc) == "string" and loc ~= "") or cls == 1 or cls == 2 or cls == 4
end

 
 
function P.FromLedgers(key) return {} end

 
 
function P.FormsOf(key, p)
  if HPI.Zones and HPI.Zones.FormsOf then
    local ok, f = pcall(HPI.Zones.FormsOf, key, p)
    if ok and type(f) == "table" then return f end
  end
  local out = {}
  if str(key) then
    out[#out + 1] = norm(key)
    local nm = key:match("^(.+)%-[^%-]+$")
    if nm then out[#out + 1] = norm(nm) end
  end
  return out
end

 
 
function P.Summary(db, key, p, now, opts)
  opts = type(opts) == "table" and opts or {}
  local s = P.DB(db)
  local merged = {}
  local function take(prof, kind, e)
    if not P.NAME[prof] or type(e) ~= "table" then return end
    local m = merged[prof]
    if not m then m = { id = prof, kinds = {} }; merged[prof] = m end
    local old = m.kinds[kind]
    if not old then
      local i
      if type(e.i) == "table" then i = {}; for id, t in pairs(e.i) do i[id] = t end end
      m.kinds[kind] = { n = e.n, t = e.t, s = e.s, c = e.c, i = i }
    else
      old.n = (old.n or 0) + (e.n or 0)
      if num(e.t) and e.t > (old.t or 0) then old.t = e.t; old.c = e.c or old.c end
      if num(e.s) and e.s > (old.s or 0) then old.s = e.s end
      if type(e.i) == "table" then
        old.i = old.i or {}
        for id, t in pairs(e.i) do old.i[id] = t end
      end
    end
  end
  local seen = {}
  for _, f in ipairs(P.FormsOf(key, p)) do
    local who = s and f and not seen[f] and s.by[f]
    if f then seen[f] = true end
    if type(who) == "table" and type(who.p) == "table" then
      for prof, pf in pairs(who.p) do
        for kind, e in pairs(type(pf) == "table" and pf or {}) do take(prof, kind, e) end
      end
    end
  end
  if opts.ledgers ~= false and type(key) == "string" then
    for prof, e in pairs(P.FromLedgers(key)) do take(prof, "auction", e) end
  end
  local out = {}
  for prof, m in pairs(merged) do
    if not (opts.said and opts.said[prof]) then
      local best, skill = nil, nil
      for kind, e in pairs(m.kinds) do
        local l = P.KindLevel(kind, e, now)
        if not l then m.kinds[kind] = nil
        else
          if not best or l > best then best = l end
          if num(e.s) and (not skill or e.s > skill) then skill = e.s end
        end
         
        for id in pairs(l and type(e.i) == "table" and e.i or {}) do
          local _, sk = P.MadeOf(id)
          if kind ~= "auction" and sk and sk > 1 and (not skill or sk > skill) then skill = sk end
        end
      end
      if best then
        m.level, m.word, m.skill = best, P.WORD[best], skill
        out[#out + 1] = m
      end
    end
  end
  local rank = {}
  for i, id in ipairs(P.ORDER) do rank[id] = i end
  table.sort(out, function(a, b)
    if a.level ~= b.level then return a.level > b.level end
    return (rank[a.id] or 99) < (rank[b.id] or 99)
  end)
  return out
end

local function ago(now, t) return HPI.AgoWords and HPI.AgoWords(now - (t or now)) or "" end
local function times(n) return (num(n) and n > 1) and (" " .. n .. "x") or "" end
local WHERE = { trade = "Trade", general = "General", lfg = "Looking For Group", say = "say", yell = "yell" }

 
function P.EvidenceWords(m, now)
  local parts = {}
  local order = { "made", "craft", "ench", "link", "advert", "auction" }
  for _, kind in ipairs(order) do
    local e = m.kinds[kind]
    if e then
      local k = count(e.i)
      if kind == "made" then
        parts[#parts + 1] = "made " .. (k > 0 and k or (e.n or 1)) .. ((k == 1 or (k == 0 and e.n == 1)) and " item" or " items") ..
          " you saw (made-by tag), " .. ago(now, e.t)
      elseif kind == "craft" then
        parts[#parts + 1] = "you saw them craft" .. times(e.n) .. ", " .. ago(now, e.t)
      elseif kind == "ench" then
        parts[#parts + 1] = (e.c == "trade" and "enchanted in a trade with you" or "you saw them enchant") .. times(e.n) ..
          ", " .. ago(now, e.t)
      elseif kind == "link" then
        parts[#parts + 1] = "linked their profession" .. (num(e.s) and (" (" .. e.s .. ")") or "") .. ", " .. ago(now, e.t)
      elseif kind == "advert" then
        parts[#parts + 1] = "offered crafting in " .. (WHERE[e.c] or "chat") .. times(e.n) .. ", " .. ago(now, e.t)
      elseif kind == "auction" then
        local n = k > 0 and k or (e.n or 1)
        parts[#parts + 1] = (e.c == "ledger" and "sold you " or e.c == "listed" and "listed " or "listed ") .. n ..
          " crafted " .. (n == 1 and "item" or "items") .. " on the auction house, " .. ago(now, e.t)
      end
    end
  end
  return table.concat(parts, "; ")
end

 
function P.Lines(summary, now)
  local out = {}
  for _, m in ipairs(type(summary) == "table" and summary or {}) do
    out[#out + 1] = P.NAME[m.id] .. (m.skill and (" " .. m.skill .. "+") or "") .. " (" .. m.word .. "): " ..
      P.EvidenceWords(m, now)
  end
  return out
end

 
function P.ShortText(summary, max)
  local b = {}
  for i, m in ipairs(type(summary) == "table" and summary or {}) do
    if i > (max or 3) then break end
    b[#b + 1] = P.SHORT[m.id] .. (m.level < 3 and "?" or "")
  end
  return table.concat(b, ", ")
end

 
 
function P.AhNote()
  return "Auction house: Forever hides who sells in a scan; only an item search you run names some sellers (crafted " ..
    "gear they list counts as maybe)"
end

function P.NotKnownLine()
  return "Professions: not known (inspect shows none; seen gathering or crafting, made-by tags, trade chat or a " ..
    (HPI.BRAND or "ChaseScore") .. " answer fill it)"
end

 
 
P.NOUN = {
  blacksmith = "bs", blacksmiths = "bs", blacksmithing = "bs", bs = "bs", smith = "bs", smithing = "bs",
  weaponsmith = "bs", armorsmith = "bs",
  leatherworker = "lw", leatherworking = "lw", lw = "lw", lwer = "lw",
  tailor = "tail", tailoring = "tail",
  alchemist = "alch", alchemy = "alch", alch = "alch", transmute = "alch", transmutes = "alch", transmuting = "alch",
  xmute = "alch", xmutes = "alch",
  engineer = "eng", engineering = "eng", engi = "eng", engy = "eng",
  enchanter = "ench", enchanting = "ench", enchants = "ench", enchant = "ench", chanter = "ench", ench = "ench",
  enchs = "ench",
  cook = "cook", cooking = "cook",
  smelting = "mining", smelter = "mining", smelt = "mining",
}
 
P.NOT_SERVICE = { mats = true, mat = true, materials = true, dust = true, dusts = true, shards = true, shard = true,
  essence = true, essences = true, plans = true, plan = true, patterns = true, pattern = true, recipes = true,
  recipe = true, formula = true, formulas = true, schematic = true, schematics = true, items = true, gear = true,
  stuff = true, leveling = true, lvling = true, supplies = true, trainer = true, guide = true }
 
P.STRONG = { "lfw", "lf work", "lf job", "lf customers", "lf orders", "can craft", "can make", "can do", "can cook",
  "your mats", "ur mats", "yo mats", "your own mats", "own mats", "you mats", "bring mats", "bring your mats",
  "for tips", "tips", "at your service", "offering", "my services", "services" }
P.WEAK = { "wts", "selling", "craft", "crafting", "crafts", "pst", "pm", "pm me", "slashw", "whisper", "msg me",
  "available", "free", "open", "service" }
P.BUYER = { "wtb", "lf", "lfm", "looking for", "need", "needs", "anyone", "someone", "somebody", "who can", "where", "?" }
 
P.CRAFT = { "lfw", "can craft", "can make", "can do", "your mats", "ur mats", "yo mats", "own mats", "you mats",
  "bring mats", "crafting", "craft", "crafts", "tips", "for tips", "have recipe", "have the recipe", "have pattern",
  "have plans", "have formula", "know" }

local function has(s, list)
  for _, w in ipairs(list) do if s:find(" " .. w .. " ", 1, true) then return true end end
  return false
end

 
function P.ChannelKind(base)
  if not str(base) then return "chat" end
  local b = base:lower()
  if b:find("trade", 1, true) then return "trade" end
  if b:find("general", 1, true) then return "general" end
  if b:find("lookingforgroup", 1, true) or b:find("looking for group", 1, true) then return "lfg" end
  return "chat"
end

 
 
function P.ParseChat(msg, senderGUID)
  local out = {}
  if not str(msg) or #msg > P.MSG_MAX then return out end
  local items, spells, trades = {}, {}, {}
  local text = msg:gsub("|H(.-)|h(.-)|h", function(link, shown)
    local kind, rest = link:match("^(%a+):(.*)$")
    if kind == "item" then
      local id = tonumber(rest:match("^(%d+)"))
      if id then items[#items + 1] = id end
    elseif kind == "enchant" or kind == "spell" then
      local id = tonumber(rest:match("^(%d+)"))
      if id then spells[#spells + 1] = id end
    elseif kind == "trade" then
      trades[#trades + 1] = { rest = rest, shown = shown }
    end
    return " linkx "
  end)
  text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
   
  local s = " " .. text:lower():gsub("/w%f[%A]", " slashw "):gsub("%?", " ? "):gsub("[^%w%?%+]", " ") .. " "
  s = s:gsub("%s+", " ")
  local found, seen = {}, {}
  local function add(prof, kind, item, skill)
    if not P.NAME[prof] then return end
    local k = prof .. "|" .. kind
    local e = seen[k]
    if not e then e = { prof = prof, kind = kind }; seen[k] = e; found[#found + 1] = e end
    if item and not e.item then e.item = item end
    if num(skill) and (not e.skill or skill > e.skill) then e.skill = skill end
  end
   
  for _, tr in ipairs(trades) do
    local shown = (tr.shown or ""):gsub("^%[", ""):gsub("%]$", "")
    local prof
    for id, name in pairs(P.NAME) do if shown:lower() == name:lower() then prof = id end end
    local guid = tr.rest:match("(Player%-[%x%-]+)")
    if prof and not (guid and str(senderGUID) and guid ~= senderGUID) then
      local _, cur = tr.rest:match("^(%d+):(%d+):%d+")
      add(prof, "link", nil, tonumber(cur))
    end
  end
  local strong, weak, buyer = has(s, P.STRONG), has(s, P.WEAK), has(s, P.BUYER)
  local advert = strong or (weak and not buyer)
  if not advert then
    for _, e in ipairs(found) do out[#out + 1] = e end
    return out
  end
   
  local words = {}
  for w in s:gmatch("%S+") do words[#words + 1] = w end
  local function skillAt(i)
    local v = tonumber(words[i] or "")
    if v and v >= 1 and v <= 450 and v == math.floor(v) then return v end
    return nil
  end
  for i, w in ipairs(words) do
    local prof = P.NOUN[w]
    if prof and not P.NOT_SERVICE[words[i + 1] or ""] then
      add(prof, "advert", nil, skillAt(i - 1) or skillAt(i + 1) or skillAt(i + 2) or skillAt(i - 2))
    end
  end
   
  if has(s, P.CRAFT) or strong then
    for _, id in ipairs(items) do
      local prof, sk = P.MadeOf(id)
      if not prof then prof, sk = P.RecipeOf(id) end
      if prof then add(prof, "advert", id, sk) end
    end
    for _, id in ipairs(spells) do
      local prof, sk = P.SpellOf(id)
      if prof then add(prof, "advert", nil, sk) end
    end
  end
  for _, e in ipairs(found) do out[#out + 1] = e end
  return out
end

 
 
local function esc(s) return (s:gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%0")) end
function P.PatternFrom(fmt)
  if not str(fmt) then return nil end
  fmt = fmt:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%%%d%$s", "%%s")
  local out, i = {}, 1
  while true do
    local a, b = fmt:find("%s", i, true)
    if not a then out[#out + 1] = esc(fmt:sub(i)); break end
    out[#out + 1] = esc(fmt:sub(i, a - 1))
    out[#out + 1] = "(.+)"
    i = b + 1
  end
  return "^" .. table.concat(out) .. "$"
end

local function global(name, fallback)
  local v = rawget(_G, name)
  if str(v) then return v end
  return fallback
end

 
function P.ParseTradeskill(msg)
  if not str(msg) or #msg > P.MSG_MAX then return nil end
  local pat = P.PatternFrom(global("TRADESKILL_LOG_THIRDPERSON", "%s creates %s."))
  local who, what = msg:match(pat or "^(.+) creates (.+)%.$")
  if not who then who, what = msg:match("^(.+) creates (.+)%.$") end
  if not who or not what then return nil end
  local id = tonumber(what:match("item:(%d+)"))
  local name = P.CleanName(who)
  if not name or not id then return nil end
  return name, id
end

 
function P.MadeByName(line)
  if not str(line) or #line > 120 then return nil end
  local clean = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
  local pat = P.PatternFrom(global("ITEM_CREATED_BY", "<Made by %s>"))
  local who = pat and clean:match(pat) or clean:match("^<Made by (.+)>$")
  return who and P.CleanName(who) or nil
end

 
local function noteName(name, prof, kind, o)
  if not on() or not name or P.IsMine(name) then return false end
  local key = P.KeyFromName(name)
  if not key then return false end
  return P.Note(HPI.db, key, prof, kind, HPI.Now(), o)
end

local function keyOfGUID(guid)
  if not str(guid) then return nil end
  if guid == (HPI.PlayerGUID and HPI.PlayerGUID()) then return nil end
  local key = HPI.KeyForGUID and HPI.KeyForGUID(guid)
  return key and norm(key) or nil
end

 
function P.OnChat(event, msg, sender, ...)
  if not on("profChat") then return end
  if not (HPI.CanCompute and HPI.CanCompute()) then return end
  if not str(msg) or not str(sender) then return end
  local base, guid = select(7, ...), select(10, ...)
  if guid ~= nil and not plain(guid) then return end
  P.probe.chat = P.probe.chat + 1
  local found = P.ParseChat(msg, str(guid) and guid or nil)
  if #found == 0 then return end
  local name = P.CleanName(sender)
  if not name or P.IsMine(name) then return end
  local key = keyOfGUID(guid) or P.KeyFromName(name)
  if not key then return end
  local c = event == "CHAT_MSG_SAY" and "say" or event == "CHAT_MSG_YELL" and "yell" or P.ChannelKind(plain(base) and base or nil)
  local now = HPI.Now()
  for _, e in ipairs(found) do
    if P.Note(HPI.db, key, e.prof, e.kind, now, { item = e.item, skill = e.skill, c = c }) then
      if e.kind == "link" then P.probe.links = P.probe.links + 1 else P.probe.adverts = P.probe.adverts + 1 end
    end
  end
end

 
function P.OnTradeskill(msg)
  local name, id = P.ParseTradeskill(plain(msg) and msg or nil)
  if not name then return end
  local prof = P.MadeOf(id)
  if not prof then return end
  P.probe.tradeskill = P.probe.tradeskill + 1
  noteName(name, prof, prof == "ench" and "ench" or "craft", { item = id })
end

 
P.nameIndex = nil
function P.CastProf(spellId, spellName)
  if num(spellId) then
    local prof = P.SpellOf(spellId)
    if prof then return prof end
  end
  if not str(spellName) then return nil end
  if spellName:match("^Enchant ") then return "ench" end
  if P.nameIndex == nil then
     
    P.nameIndex = {}
    local get = HPI.Global and HPI.Global("C_Spell.GetSpellName")
    local D = HPI.PROF_DATA
    if type(get) == "function" and type(D) == "table" and type(D.spell) == "table" then
      for id in pairs(D.spell) do
        local nm = HPI.Safe(get, id)
        if str(nm) and not P.nameIndex[nm] then P.nameIndex[nm] = (P.SpellOf(id)) end
      end
    end
  end
  return P.nameIndex[spellName]
end

function P.OnCast(unit, spellId)
  if not on() or type(unit) ~= "string" or not plain(unit) then return end
   
  if not (HPI.CanCompute and HPI.CanCompute()) then return end
  if not (unit == "target" or unit == "mouseover" or unit == "focus" or unit:match("^nameplate%d+$")) then return end
  if HPI.Safe(UnitIsPlayer, unit) ~= true then return end
  local id
  if spellId ~= nil and not plain(spellId) then P.probe.castsHidden = P.probe.castsHidden + 1
  elseif num(spellId) then id = spellId end
  local name
  if not (id and P.SpellOf(id)) then
    local nm = HPI.Safe(UnitCastingInfo, unit)
    if nm ~= nil and plain(nm) then name = nm end
  end
  local prof = P.CastProf(id, name)
   
  if not prof then return end
  local guid = HPI.Safe(UnitGUID, unit)
  local key = keyOfGUID(plain(guid) and guid or nil)
  if not key then
    local id2 = HPI.Identity and HPI.Identity(unit)
    key = id2 and norm(id2.key) or nil
  end
  if not key then return end
  P.probe.casts = P.probe.casts + 1
  P.Note(HPI.db, key, prof, prof == "ench" and "ench" or "craft", HPI.Now(), {})
end

 
local scan
function P.TipLines(unit, slot)
  local lines = {}
  local get = HPI.Global and HPI.Global("C_TooltipInfo.GetInventoryItem")
  if type(get) == "function" then
    local data = HPI.Safe(get, unit, slot)
    local L = HPI.Field(data, "lines")
    if type(L) == "table" then
      for i = 1, math.min(#L, 40) do
        local t = HPI.Field(L[i], "leftText")
        if str(t) then lines[#lines + 1] = t end
      end
      return lines
    end
  end
  if type(CreateFrame) ~= "function" then return lines end
  if not scan then
    local ok, f = pcall(CreateFrame, "GameTooltip", "ChaseScoreProfScan", nil, "GameTooltipTemplate")
    if not ok or not f then return lines end
    scan = f
  end
  pcall(scan.SetOwner, scan, rawget(_G, "WorldFrame") or UIParent, "ANCHOR_NONE")
  pcall(scan.ClearLines, scan)
  local ok = pcall(scan.SetInventoryItem, scan, unit, slot)
  if not ok then return lines end
  local n = HPI.Plain(HPI.Safe(scan.NumLines, scan), "number") or 0
  for i = 1, math.min(n, 40) do
    local fs = rawget(_G, "ChaseScoreProfScanTextLeft" .. i)
    local t = fs and HPI.Safe(fs.GetText, fs)
    if str(t) then lines[#lines + 1] = t end
  end
  return lines
end

 
function P.ReadInspect(guid)
  if not on() or not str(guid) then return 0 end
  local unit = HPI.FindUnit and HPI.FindUnit(guid)
  if not unit then return 0 end
  P.probe.inspects = P.probe.inspects + 1
  local credited = 0
  for slot = 1, 18 do
    local id = HPI.Plain(HPI.Safe(GetInventoryItemID, unit, slot), "number")
    local prof = id and P.MadeOf(id)
    if prof then
      P.probe.madeReads = P.probe.madeReads + 1
      for _, line in ipairs(P.TipLines(unit, slot)) do
        local who = P.MadeByName(line)
        if who then
          P.probe.madeFound = P.probe.madeFound + 1
          if noteName(who, prof, "made", { item = id }) then credited = credited + 1 end
          break
        end
      end
    end
  end
  return credited
end

 
function P.OnItemTip(tooltip, data)
  if not on() then return end
  local id = HPI.Plain(HPI.Field(data, "id"), "number")
  local prof = id and P.MadeOf(id)
  if not prof then return end
  local L = HPI.Field(data, "lines")
  if type(L) ~= "table" then return end
  for i = 1, math.min(#L, 40) do
    local who = P.MadeByName(HPI.Field(L[i], "leftText"))
    if who then
      if noteName(who, prof, "made", { item = id }) then P.probe.tipMade = P.probe.tipMade + 1 end
      return
    end
  end
end

 
function P.OnSearchResults(itemKey)
  if not on() then return end
  local AH = HPI.Global and HPI.Global("C_AuctionHouse")
  if type(AH) ~= "table" then return end
  local id = HPI.Plain(HPI.Field(itemKey, "itemID"), "number")
  local prof = id and P.MadeOf(id)
  if not prof or not P.IsGear(id) then return end
  local n = HPI.Plain(HPI.Safe(AH.GetNumItemSearchResults, itemKey), "number") or 0
  for i = 1, math.min(n, 50) do
    local r = HPI.Safe(AH.GetItemSearchResultInfo, itemKey, i)
    local owners = HPI.Field(r, "owners")
    P.probe.ahResults = P.probe.ahResults + 1
    if type(owners) == "table" then
      for j = 1, math.min(#owners, 6) do
        local o = HPI.Field(owners, j)
        if str(o) and o ~= "player" then
          P.probe.ahOwners = P.probe.ahOwners + 1
          noteName(o, prof, "auction", { item = id, c = "listed" })
        end
      end
    end
  end
end

 
P.trade = {}
function P.OnTrade(event, a, b)
  if event == "TRADE_SHOW" then
    P.trade = {}
  elseif event == "TRADE_PLAYER_ITEM_CHANGED" or event == "TRADE_ACCEPT_UPDATE" then
    local slot = rawget(_G, "TRADE_ENCHANT_SLOT") or 7
    local r = { HPI.Safe(GetTradePlayerItemInfo, slot) }
    local ench = r[5]
    if str(ench) then
      local who = HPI.Identity and HPI.Identity("NPC")
      if who and who.key and not P.IsMine(who.key) then P.trade = { key = norm(who.key), t = HPI.Clock() } end
    end
  elseif event == "UI_INFO_MESSAGE" then
    local msg = HPI.Plain(b, "string") or HPI.Plain(a, "string")
    local want = HPI.Plain(rawget(_G, "ERR_TRADE_COMPLETE"), "string") or "Trade complete."
    local T = P.trade
    if msg == want and T.key and HPI.Clock() - (T.t or 0) <= P.TRADE_WAIT * 6 then
      P.trade = {}
      if on() and P.Note(HPI.db, T.key, "ench", "ench", HPI.Now(), { c = "trade" }) then P.probe.trades = P.probe.trades + 1 end
    end
  end
end

 
local function saidOf(list)
  local said, seen = {}, {}
  for _, e in ipairs(type(list) == "table" and list or {}) do
    if type(e) == "table" and e.id then
      seen[e.id] = true
      if e.src == "said" then said[e.id] = true end
    end
  end
  return said, seen
end

function P.ForList(list, now)
  if type(list) ~= "table" or not list.pinKey or not HPI.db then return {} end
  local _, seen = saidOf(list)
   
  return P.Summary(HPI.db, list.pinKey, list.pinP, now, { said = seen })
end

local Z = HPI.Zones
if type(Z) == "table" then
  local profsOf, profLines, profText = Z.ProfsOf, Z.ProfLines, Z.ProfText
  if type(profsOf) == "function" then
    Z.ProfsOf = function(db, key, ...)
      local out = profsOf(db, key, ...)
      if type(out) == "table" and type(key) == "string" then
        out.pinKey = key
        out.pinP = type(db) == "table" and type(db.players) == "table" and db.players[key] or nil
      end
      return out
    end
  end
  if type(profLines) == "function" then
    Z.ProfLines = function(list, now, ...)
      local ok, inferred = pcall(P.ForList, list, now or HPI.Now())
      if not ok then inferred = {} end
      local out = {}
      if type(list) == "table" and #list > 0 then out = profLines(list, now, ...)
      elseif #inferred == 0 then return { P.NotKnownLine(), P.AhNote() } end
      for _, l in ipairs(P.Lines(inferred, now or HPI.Now())) do out[#out + 1] = l end
      out[#out + 1] = P.AhNote()
      return out
    end
  end
  if type(profText) == "function" then
    Z.ProfText = function(list, ...)
      local base = profText(list, ...)
      local ok, inferred = pcall(P.ForList, list, HPI.Now())
      if not ok or #inferred == 0 then return base end
      local extra = P.ShortText(inferred, 3)
      if base == "?" then return extra end
      return base .. ", " .. extra
    end
  end
end

 
 
function P.HoverLine(key, p, now)
  if not str(key) or not HPI.db then return nil end
  local zl = (Z and Z.ProfsOf) and Z.ProfsOf(HPI.db, key) or {}
  local _, seen = saidOf(zl)
  local sum = P.Summary(HPI.db, key, p, now, { said = seen })
  local b = {}
  for _, e in ipairs(zl) do if P.NAME[e.id] then b[#b + 1] = P.NAME[e.id] end end
  for _, m in ipairs(sum) do b[#b + 1] = P.NAME[m.id] .. (m.level < 3 and (" (" .. m.word .. ")") or "") end
  if #b == 0 then return nil end
  return "Professions: " .. table.concat(b, ", ")
end

 
function HPI.ProfsNativeLine(key, p, now)
  if not on("profHover") then return nil end
  local line = P.HoverLine(key, p, now or HPI.Now())
  return line and { text = line, hex = P.HEX } or nil
end

 
local unitLinesOrig = HPI.UnitLines
if type(unitLinesOrig) == "function" then
  HPI.UnitLines = function(unit, maxReasons, kind)
    local lines = unitLinesOrig(unit, maxReasons, kind)
    if type(lines) ~= "table" or type(unit) ~= "string" or not on("profHover") then return lines end
    local ok, out = pcall(function()
      local id = HPI.Identity and HPI.Identity(unit)
      if not (id and id.key) then return lines end
      local line = P.HoverLine(id.key, HPI.db.players and HPI.db.players[id.key], HPI.Now())
      if not line then return lines end
      local o = {}
      for i, l in ipairs(lines) do o[i] = l end
      local last = o[#o]
      local hint = type(last) == "table" and type(last.text) == "string" and last.text:find("^Hold Shift")
      local entry = { text = line, hex = P.HEX }
      if hint then table.insert(o, #o, entry) else o[#o + 1] = entry end
      return o
    end)
    return ok and out or lines
  end
end

 
local HELP = {
  profInfer = { "Work out professions", "Fills in a player's professions from what you see: crafting adverts in " ..
    "chat, \"X creates\" lines, crafting and enchanting casts, made-by tags on crafted items and crafted gear on the " ..
    "auction house. Only the profession and where it came from are kept, never the chat words.",
    "\"Blacksmithing (likely): offered crafting in Trade\" shows.", "Professions come only from gathering seen and answers." },
  profChat = { "Read crafting adverts in chat", "Reads Trade, General, say and yell lines for crafting adverts (\"BS LFW\", " ..
    "\"can craft\" with an item). The words are read once and never stored.", "Adverts count as likely.",
    "Chat is not read for professions." },
  profHover = { "Show professions on hover", "One line in a player's hover box with the professions known or worked out.",
    "\"Professions: Blacksmithing, Enchanting (likely)\" shows.", "No professions line in the hover box." },
}
P.HELP = HELP
local helpOrig = HPI.SettingHelp
if type(helpOrig) == "function" then
  HPI.SettingHelp = function(id)
    local h = HELP[id]
    if not h then return helpOrig(id) end
    local d = HPI.DEFAULTS and HPI.DEFAULTS.settings and HPI.DEFAULTS.settings[id]
    return { label = h[1], what = h[2], on = h[3], off = h[4], kind = "bool", default = d ~= false and "on" or "off" }
  end
end
if type(HPI.SETTINGS_GROUPS) == "table" then
  local have = false
  for _, g in ipairs(HPI.SETTINGS_GROUPS) do if g.id == "profs" then have = true end end
  if not have then
    local items = {}
    for _, k in ipairs(P.SETTINGS) do items[#items + 1] = { key = k } end
    HPI.SETTINGS_GROUPS[#HPI.SETTINGS_GROUPS + 1] = { id = "profs", head = "Professions", col = 2, items = items }
  end
end

 
local function probeLine()
  local p = P.probe
  return "Professions seen this session: chat lines read " .. p.chat .. ", adverts kept " .. p.adverts ..
    ", profession links " .. p.links .. ", \"creates\" lines " .. p.tradeskill .. ", casts " .. p.casts ..
    " (hidden " .. p.castsHidden .. "), inspects read " .. p.inspects .. ", crafted items read " .. p.madeReads ..
    " (made-by found " .. p.madeFound .. "), made-by on item tooltips " .. p.tipMade .. ", auction results " ..
    p.ahResults .. " (owners " .. p.ahOwners .. "), trade enchants " .. p.trades .. "."
end
P.ProbeLine = probeLine

if HPI.SlashAdd then
  HPI.SlashAdd("profs", function(rest)
    rest = type(rest) == "string" and rest:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if rest:lower() == "probe" then HPI.Print(probeLine()); return end
    local key = rest ~= "" and HPI.FindPlayer and HPI.FindPlayer(rest) or nil
    if rest == "" then key = HPI.CurrentKey and HPI.CurrentKey() end
    if not key and rest ~= "" then key = P.KeyFromName(rest) end
    if not key then HPI.Print("No player by that name is stored."); return end
    local now = HPI.Now()
    local zl = (Z and Z.ProfsOf) and Z.ProfsOf(HPI.db, key) or {}
    local lines = (Z and Z.ProfLines) and Z.ProfLines(zl, now) or P.Lines(P.Summary(HPI.db, key, nil, now), now)
    for _, l in ipairs(lines) do HPI.Print(l) end
    if not (Z and Z.ProfLines) then HPI.Print(P.AhNote()) end
  end, "/cs profs [name | probe] - a player's professions and where each came from")
end

 
if type(CreateFrame) == "function" and HPI.IsForever and HPI.IsForever() then
  local f = CreateFrame("Frame")
  P.frame = f
  for _, e in ipairs({ "PLAYER_LOGIN", "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_TRADESKILLS",
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "INSPECT_READY", "ITEM_SEARCH_RESULTS_UPDATED", "TRADE_SHOW",
    "TRADE_PLAYER_ITEM_CHANGED", "TRADE_ACCEPT_UPDATE", "UI_INFO_MESSAGE" }) do
    pcall(f.RegisterEvent, f, e)
  end
  HPI.PerfFrame(f, "Profs")
  f:SetScript("OnEvent", function(_, ev, a1, a2, a3, ...)
    if not HPI.db then return end
    if ev == "CHAT_MSG_CHANNEL" or ev == "CHAT_MSG_SAY" or ev == "CHAT_MSG_YELL" then pcall(P.OnChat, ev, a1, a2, a3, ...)
    elseif ev == "CHAT_MSG_TRADESKILLS" then pcall(P.OnTradeskill, a1)
    elseif ev == "UNIT_SPELLCAST_START" or ev == "UNIT_SPELLCAST_SUCCEEDED" then pcall(P.OnCast, a1, a3)
    elseif ev == "INSPECT_READY" then
      if str(a1) then HPI.After(P.READ_DELAY, function() pcall(P.ReadInspect, a1) end) end
    elseif ev == "ITEM_SEARCH_RESULTS_UPDATED" then pcall(P.OnSearchResults, a1)
    elseif ev == "TRADE_SHOW" or ev == "TRADE_PLAYER_ITEM_CHANGED" or ev == "TRADE_ACCEPT_UPDATE" or ev == "UI_INFO_MESSAGE" then
      pcall(P.OnTrade, ev, a1, a2)
    elseif ev == "PLAYER_LOGIN" then pcall(P.Prune, HPI.db, HPI.Now())
    end
  end)
  local TDP = rawget(_G, "TooltipDataProcessor")
  local kinds = HPI.Global("Enum.TooltipDataType")
  if type(TDP) == "table" and type(TDP.AddTooltipPostCall) == "function" and type(kinds) == "table" and kinds.Item then
    pcall(TDP.AddTooltipPostCall, kinds.Item, HPI.PerfFn("Profs:itemtip", function(tt, data) pcall(P.OnItemTip, tt, data) end))
  end
end
