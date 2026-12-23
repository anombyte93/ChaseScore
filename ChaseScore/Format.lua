

local ADDON, HPI = ...

local DAY = 86400
local LETTERS = { good = "G", ok = "O", weak = "W", bad = "B", unknown = "?" }
local COLORS = { good = "40c040", ok = "e0e0e0", weak = "ff9a30", bad = "ff4040", unknown = "8a8a90" }
HPI.LETTERS = LETTERS

function HPI.LabelHex(label) return COLORS[label or "unknown"] or COLORS.unknown end

function HPI.ClassText(token)
  if type(token) ~= "string" then return "?" end
  local n = HPI.Rules and HPI.Rules.CLASS_NAMES[token]
  if n then return n end
  return token:sub(1, 1) .. token:sub(2):lower()
end

function HPI.LevelText(level)
  if type(level) == "number" and level > 0 then return tostring(level) end
  return "??"
end

function HPI.AgeText(sec)
  if type(sec) ~= "number" or sec < 0 then sec = 0 end
  if sec < 3600 then return math.floor(sec / 60) .. "m" end
  if sec < DAY then return math.floor(sec / 3600) .. "h" end
  return math.floor(sec / DAY) .. "d"
end


function HPI.Badges(rec, ctx)
  local out = {}
  ctx = ctx or {}
  local rel = {}
  for k, v in pairs(rec and rec.rel or {}) do rel[k] = v end
  for k, v in pairs(ctx.liveRel or {}) do rel[k] = v end
  rec = rec or {}
  local now = ctx.now or 0
  if rel.guild then out[#out + 1] = "[Guild]" end
  if rel.friend or rel.bnet then out[#out + 1] = "[Friend]" end
  if ctx.groupedNow then out[#out + 1] = "[Group]"
  elseif type(rel.grouped) == "number" then out[#out + 1] = "[Grouped " .. HPI.AgeText(now - rel.grouped) .. "]" end
  if rel.ally and ctx.allyLive then out[#out + 1] = "[Ally]" end
  local count = rec.count or 0
  if count == 1 then out[#out + 1] = "[New]"
  elseif count > 1 then
    local prior
    for _, s in ipairs(rec.seen or {}) do
      if type(s.t) == "number" and (not ctx.sessionStart or s.t < ctx.sessionStart) then prior = s; break end
    end
    if prior and ctx.sessionStart then
      out[#out + 1] = "[Seen " .. count .. "x, " .. HPI.AgeText(now - prior.t) .. "]"
    else
      out[#out + 1] = "[Seen " .. count .. "x]"
    end
  end
  return out
end


function HPI.FormatVerdictLine(rec, now, curLevel, queued, maxReasons)
  maxReasons = maxReasons or 2
  local v = rec and rec.verdict
  if not v or not rec.inspect then
    if queued then return "? inspecting...", COLORS.unknown end
    return "? not inspected yet", COLORS.unknown
  end
  local days = math.floor(((now or 0) - (v.t or 0)) / DAY)
  if days < 0 then days = 0 end
  local lvlDiff = 0
  if type(curLevel) == "number" and curLevel > 0 and type(v.level) == "number" then lvlDiff = math.abs(curLevel - v.level) end
  if days > 30 or lvlDiff >= 3 then return "? last checked " .. days .. "d ago", COLORS.unknown end
  local stale = (days > 7 or lvlDiff > 0) and (" (seen " .. days .. "d ago)") or ""
  local reasons = {}
  for i = 1, math.min(maxReasons, #(v.reasons or {})) do reasons[i] = v.reasons[i] end
  local text, hex
  if v.label == "unknown" or not v.label then
    if v.partial and v.partialLabel and #reasons > 0 then
      text = v.partialLabel .. "? (" .. (v.basis or "gear only") .. "): " .. reasons[1]
      hex = HPI.LabelHex(v.partialLabel)
    else
      text = "? " .. (v.why or "not enough data")
      hex = COLORS.unknown
    end
  elseif #reasons == 0 then
    return "? " .. (v.why or "not enough data") .. stale, COLORS.unknown
  elseif v.partial then
    text = v.label .. "? (" .. (v.basis or "gear only") .. "): " .. table.concat(reasons, "; ")
    hex = HPI.LabelHex(v.label)
  else
    text = v.label .. ": " .. table.concat(reasons, "; ")
    hex = HPI.LabelHex(v.label)
  end
  return text .. stale, hex
end



function HPI.TooltipLines(rec, live, ctx, maxReasons)
  ctx = ctx or {}
  live = live or {}
  local lines = {}
  local class = live.class or (rec and rec.class)
  local level = live.level or (rec and rec.level)
  local headLevel = live.unit and live.level or level
  local head = HPI.ClassText(class) .. " " .. HPI.LevelText(headLevel)
  local badges = HPI.Badges(rec, ctx)
  if #badges > 0 then head = head .. "  " .. table.concat(badges, " ") end
  lines[#lines + 1] = { text = head, hex = "c8c8c8" }
  if rec and (rec.rating == "good" or rec.rating == "bad") then
    lines[#lines + 1] = { text = "You rated: " .. rec.rating, hex = HPI.LabelHex(rec.rating) }
  end
  local rvKey = rec and HPI.ReviewLine and (ctx.key or (HPI.Key(rec.name, rec.sur) and HPI.db and HPI.db.players[HPI.Key(rec.name, rec.sur)] == rec and HPI.Key(rec.name, rec.sur)))
  local rvl = rvKey and HPI.ReviewLine(rvKey, 60)
  if rvl then lines[#lines + 1] = rvl end
  local text, hex = HPI.FormatVerdictLine(rec, ctx.now, level, ctx.queued, maxReasons)
  lines[#lines + 1] = { text = text, hex = hex }


  local res = HPI.PointsFor and HPI.PointsFor(rec, ctx.now, level)
  if res then
    local own = HPI.OwnPoints and HPI.OwnPoints()
    lines[#lines + 1] = { text = "Points " .. HPI.PointsText(res) .. (own and ("  (you " .. HPI.PointsText(own) .. ")") or ""),
      hex = HPI.PointsHex(res.total, own and own.total) }
    for _, t in ipairs(HPI.PointsTop(res, 3)) do lines[#lines + 1] = { text = "  " .. t, hex = "a0a0a0" } end
  end
  if rec and type(rec.note) == "string" and rec.note ~= "" then
    local note = rec.note
    if #note > 60 then note = note:sub(1, 60) end
    lines[#lines + 1] = { text = "note: " .. note, hex = "a0a0a0" }
  end
  return lines
end


function HPI.SpecLine(v)
  if not v or not v.spec then
    if v and v.points then return "Hybrid " .. table.concat(v.points, "/") end
    return nil
  end
  if v.specGuessed then return v.spec .. "?" end
  if v.points then return v.spec .. " " .. table.concat(v.points, "/") end
  return v.spec
end




HPI.SHORT_MAX, HPI.LONG_MAX, HPI.ROW_CHARS = 5, 25, 40
local GREEN, YELLOW, RED, GREY, WHITE, GOLD = "40c040", "ffd030", "ff4040", "9a9a9a", "e8e8e8", "ffd100"

local function r0(x) return math.floor(x + 0.5) end
local function r1(x)
  if math.abs(x - r0(x)) < 0.05 then return tostring(r0(x)) end
  return string.format("%.1f", x)
end
local function plainStr(v) if type(v) == "string" and not HPI.IsSecret(v) then return v end end
local function plainNum(v) if type(v) == "number" and not HPI.IsSecret(v) then return v end end

local function fit(s, n)
  s = tostring(s or "")
  if #s <= n then return s end
  local cut = s:sub(1, n - 3):gsub("%s+%S*$", "")
  if #cut < n / 2 then cut = s:sub(1, n - 3) end
  return cut .. "..."
end
HPI.FitText = fit


function HPI.AgoWords(sec)
  if type(sec) ~= "number" or sec < 0 then sec = 0 end
  if sec < 3600 then return math.max(1, math.floor(sec / 60)) .. " min ago" end
  if sec < DAY then return math.floor(sec / 3600) .. " h ago" end
  local d = math.floor(sec / DAY)
  return d .. (d == 1 and " day ago" or " days ago")
end


function HPI.VerdictWords(res, own)
  local n = (res.partial and "about " or "") .. r0(res.total)
  local mine = type(own) == "table" and plainNum(own.total) or nil
  if not mine then return "Points " .. n, WHITE end
  local d = r0(res.total) - r0(mine)
  local you = (own.partial and "about " or "") .. r0(mine)
  if d <= -10 then return "Weaker than you: " .. n .. " against your " .. you, GREEN end
  if d >= 10 then return "Stronger than you: " .. n .. " against your " .. you, RED end
  return "About even: " .. n .. " against your " .. you, YELLOW
end

local LABEL_WORDS = { good = "Looks strong", ok = "Looks average", weak = "Looks weak", bad = "Looks very weak" }
local NO_SLOT = { [1] = "no helm", [2] = "no necklace", [3] = "no shoulders", [5] = "no chest", [6] = "no belt",
  [7] = "no legs", [8] = "no boots", [9] = "no bracers", [10] = "no gloves", [11] = "a ring missing",
  [12] = "a ring missing", [13] = "a trinket missing", [14] = "a trinket missing", [15] = "no cloak",
  [16] = "no weapon", [17] = "no off hand", [18] = "no ranged weapon" }


local function avgIlvl(rec)
  local v = rec.verdict
  local gl = v and v.cats and v.cats.gear_level
  if gl and plainNum(gl.avg) then return gl.avg end
  local sum, n = 0, 0
  for _, it in pairs(rec.inspect and rec.inspect.items or {}) do
    if type(it) == "table" and plainNum(it.ilvl) and it.ilvl > 0 then sum, n = sum + it.ilvl, n + 1 end
  end
  return n > 0 and r0(sum / n) or nil
end

local function group(res, key)
  for _, g in ipairs(res and res.groups or {}) do if g.key == key then return g end end
end


function HPI.ShortReasons(rec, res, level)
  local out = {}
  local insp = rec and rec.inspect
  if type(insp) ~= "table" then return out end
  local avg = avgIlvl(rec)
  level = plainNum(level) or plainNum(insp.level) or plainNum(rec.level)
  if avg and level then
    if level >= 60 then out[#out + 1] = "Gear item level " .. avg
    else
      local age = level + 5 - avg
      if age >= 5 then out[#out + 1] = "Gear about " .. age .. " levels old"
      elseif age <= 0 then out[#out + 1] = "Gear up to date" end
    end
  end
  local empties = {}
  for _, s in ipairs(HPI.Rules and HPI.Rules.READ_SLOTS or {}) do
    if insp.empty and insp.empty[s] and NO_SLOT[s] then empties[#empties + 1] = NO_SLOT[s] end
  end
  if empties[1] then out[#out + 1] = empties[1] end
  if #out < 2 and res then

    local worst, worstLoss = nil, 0
    for _, g in ipairs(res.groups or {}) do
      local known = true
      for _, l in ipairs(g.lines) do if l.info and l.info.unknown then known = false end end
      local loss = known and (g.max - g.pts) / g.max or 0
      if loss > worstLoss then worst, worstLoss = g, loss end
    end
    local words = { gear = "gear far from the best list", enchants = "few enchants", talents = "talents off spec",
      level = "low for the bracket" }
    if worst and worstLoss >= 0.4 and words[worst.key] then out[#out + 1] = words[worst.key] end
  end
  return { out[1], out[2] }
end


function HPI.HurtLine(cds)
  local bits = {}
  for _, e in ipairs(cds or {}) do
    local d = HPI.CD_DATA and HPI.CD_DATA[e.id]
    local name = d and plainStr(d.n)
    if name and plainNum(e.left) and (e.cat == "defensive" or e.cat == "cc_break" or e.cat == "interrupt" or
      e.cat == "stun" or e.cat == "cc") then
      local back = e.left >= 60 and (math.ceil(e.left / 60) .. " min") or (math.ceil(e.left) .. " s")
      bits[#bits + 1] = name .. " used, back in " .. back
      if #bits == 2 then break end
    end
  end
  if #bits == 0 then return nil end
  return table.concat(bits, "; ")
end

local function who(rec, live, res, ctx)
  local class = plainStr(live.class) or (rec and plainStr(rec.class))
  local level = plainNum(live.level)
  if not level and not (live.unit and live.levelSecret) then level = rec and plainNum(rec.level) end
  local s = (class and HPI.ClassText(class) or "Player") .. (level and (" " .. level) or "")
  local spec, guessed
  if res and res.spec then spec, guessed = res.spec, res.specGuessed
  elseif rec and rec.verdict and rec.verdict.spec then spec, guessed = rec.verdict.spec, rec.verdict.specGuessed end
  if plainStr(spec) then s = s .. ", " .. (guessed and "probably " or "") .. spec end

  local rel = {}
  for k, v in pairs(rec and rec.rel or {}) do rel[k] = v end
  for k, v in pairs(ctx and ctx.liveRel or {}) do rel[k] = v end
  if rel.guild then s = s .. ", guildmate"
  elseif rel.friend or rel.bnet then s = s .. ", friend"
  elseif ctx and ctx.groupedNow then s = s .. ", in your group" end
  if rec and (rec.rating == "good" or rec.rating == "bad") then s = s .. ", you rated " .. rec.rating end
  return s
end

local function seenWords(rec, ctx)
  local count = rec and plainNum(rec.count) or 0
  if count <= 1 then return count == 1 and "first time seen" or nil end
  local prior
  for _, s in ipairs(rec.seen or {}) do
    if type(s) == "table" and plainNum(s.t) and (not ctx.sessionStart or s.t < ctx.sessionStart) then prior = s; break end
  end
  local now = plainNum(ctx.now)
  if prior and now then return "seen " .. count .. " times, last " .. HPI.AgoWords(now - prior.t) end
  return "seen " .. count .. " times"
end



function HPI.ShortLines(rec, live, ctx, res, own, why)
  live, ctx = live or {}, ctx or {}
  local lines = {}
  lines[1] = { text = who(rec, live, res, ctx), hex = WHITE, right = seenWords(rec, ctx), rhex = GREY }
  local level = plainNum(live.level) or (rec and plainNum(rec.level))
  if res then
    local t, hex = HPI.VerdictWords(res, own)
    lines[#lines + 1] = { text = t, hex = hex }
  else
    local v = rec and rec.verdict
    local label = v and rec.inspect and (v.label ~= "unknown" and v.label or (v.partial and v.partialLabel))
    if type(why) == "string" and why:find("^last checked") and v then
      local days = math.floor(((plainNum(ctx.now) or 0) - (v.t or 0)) / DAY)
      lines[#lines + 1] = { text = "Last checked " .. days .. " days ago", hex = GREY }
    elseif label and LABEL_WORDS[label] then
      lines[#lines + 1] = { text = LABEL_WORDS[label], hex = HPI.LabelHex(label) }
    elseif ctx.queued then
      lines[#lines + 1] = { text = "Inspecting...", hex = GREY }
    else
      lines[#lines + 1] = { text = "Not inspected yet", hex = GREY }
    end
  end
  if rec and rec.inspect then
    local rs = HPI.ShortReasons(rec, res, level)
    if rs[1] then
      local s = rs[1] .. (rs[2] and (", " .. rs[2]) or "")
      lines[#lines + 1] = { text = s, hex = "c8c8c8" }
    end
  end
  local hurt = HPI.HurtLine(ctx.cds)
  if not hurt and type(ctx.enemy) == "table" then
    local k, y = tonumber(ctx.enemy.killedYou) or 0, tonumber(ctx.enemy.youKilled) or 0
    local bits = {}
    if k > 0 then bits[#bits + 1] = "killed you " .. k .. (k == 1 and " time" or " times") end
    if y > 0 then bits[#bits + 1] = "you killed them " .. y .. (y == 1 and " time" or " times") end
    if #bits > 0 then hurt = (table.concat(bits, ", "):gsub("^%l", string.upper)) end
  end
  if hurt then lines[#lines + 1] = { text = hurt, hex = "ff9a30" } end
  if res then lines[#lines + 1] = { text = "Hold Shift for the full breakdown", hex = "8a8a8a" } end
  while #lines > HPI.SHORT_MAX do table.remove(lines, #lines - 1) end
  return lines
end


local SLOT_LABEL = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs",
  [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Ring 1", [12] = "Ring 2", [13] = "Trinket 1", [14] = "Trinket 2",
  [15] = "Back", [16] = "Main hand", [17] = "Off hand", [18] = "Ranged" }
local SLOT_WORD = { [1] = "head", [3] = "shoulder", [5] = "chest", [6] = "waist", [7] = "legs", [8] = "feet",
  [9] = "wrist", [10] = "hands", [15] = "back", [16] = "main hand", [17] = "off hand", [18] = "ranged" }
local NEAR = 0.8

local function of(p, m) return r1(p) .. " of " .. r1(m) end
local function slotRow(slot, label, what, n)
  local name = (label == "two-hand" and "Two-hand") or SLOT_LABEL[slot] or ("Slot " .. tostring(slot))
  return fit(name .. "  " .. what, n)
end




function HPI.LongRows(res, own, opts)
  opts = opts or {}
  local MAX, N = opts.max or HPI.LONG_MAX, opts.chars or HPI.ROW_CHARS
  local rows = {}
  local function add(text, right, hex, rhex, extra)
    local r = { text = text, right = right, hex = hex or "c8c8c8", rhex = rhex or WHITE }
    for k, v in pairs(extra or {}) do r[k] = v end
    rows[#rows + 1] = r
    return r
  end
  local t, hex = HPI.VerdictWords(res, own)

  local mine = type(own) == "table" and plainNum(own.total) or nil
  t = "Points " .. (res.partial and "about " or "") .. r0(res.total) .. (mine and (", yours " .. r0(mine)) or "")
  add(fit(t, N), nil, hex)
  local rec = opts.rec
  if rec and (rec.rating == "good" or rec.rating == "bad") then add("You rated them " .. rec.rating, nil, HPI.LabelHex(rec.rating)) end
  if rec and plainStr(rec.note) and rec.note ~= "" then add(fit("Note: " .. rec.note, N), nil, "a0a0a0") end
  local gearRows, folds = {}, {}
  for _, g in ipairs(res.groups) do
    local head = add(g.key == "talents" and "Talents" or g.name, r0(g.pts) .. " of " .. r0(g.max), GOLD, GOLD,
      { header = true })
    if g.key == "gear" then
      local near = { n = 0, pts = 0, max = 0 }
      for _, l in ipairs(g.lines) do
        local i = l.info or {}
        if i.none then add("No list rows at this level", of(l.pts, l.max))
        elseif i.unknown then add(slotRow(i.slot, i.label, "could not read", N), of(l.pts, l.max), GREY)
        elseif i.empty then add(slotRow(i.slot, i.label, "empty", N), of(l.pts, l.max), "ff8080")
        elseif (i.ratio or 0) >= NEAR and not opts.all then near.n, near.pts, near.max = near.n + 1, near.pts + l.pts, near.max + l.max
        else
          gearRows[#gearRows + 1] = add(slotRow(i.slot, i.label, plainStr(i.item) or "?", N), of(l.pts, l.max), nil, nil,
            { ratio = i.ratio or 0, pts = l.pts, max = l.max, bis = opts.bis and (i.ratio or 0) < NEAR and i.bis or nil })
        end
      end
      if near.n > 0 then
        folds.near = add(near.n .. (near.n == 1 and " slot" or " slots") .. " at or near best", of(near.pts, near.max),
          "80c080", nil, near)
      end
    elseif g.key == "enchants" then
      local miss, mp, mm, near = {}, 0, 0, { n = 0, pts = 0, max = 0 }
      for _, l in ipairs(g.lines) do
        local i = l.info or {}
        if i.none and not i.slot then add("Nothing to enchant at this level", of(l.pts, l.max))
        elseif i.none then miss[#miss + 1] = SLOT_WORD[i.slot] or "slot"; mp, mm = mp + l.pts, mm + l.max
        elseif (i.ratio or 0) >= NEAR and not opts.all then near.n, near.pts, near.max = near.n + 1, near.pts + l.pts, near.max + l.max
        else
          local name = opts.enchName and plainStr(opts.enchName(i.slot)) or (not i.unknown and not i.asListed and
            plainStr(i.name)) or "unknown enchant"
          add(slotRow(i.slot, nil, name, N), of(l.pts, l.max))
        end
      end
      if near.n > 0 then
        add(near.n .. (near.n == 1 and " enchant" or " enchants") .. " at or near best", of(near.pts, near.max), "80c080")
      end
      if #miss > 0 then
        local s = "Missing  " .. table.concat(miss, ", ")
        if #s > N then s = "Missing on " .. #miss .. " slots" end
        add(s, of(mp, mm), "ff8080")
      end
    elseif g.key == "talents" then
      for _, l in ipairs(g.lines) do
        local i = l.info or {}
        if i.unknown then
        elseif l.pts >= l.max - 1e-9 and not opts.all then
        elseif l.key == "fit" then add(fit("Gear fits " .. tostring(res.spec), N), of(l.pts, l.max))
        elseif l.key == "depth" then
          add(i.noTalents and "No talents yet at this level" or (i.cap == true and "Capstone taken") or
            (i.cap == false and "Capstone not taken") or ("Deepest tier " .. tostring(i.deep) .. " of " ..
            tostring(i.expTier)), of(l.pts, l.max))
        elseif l.key == "focus" and not i.noTalents then
          add(fit("Points in " .. tostring(res.spec) .. ": " .. tostring(i.mp) .. " of " .. tostring(i.expMain), N),
            of(l.pts, l.max))
        end
      end
    elseif g.key == "level" then
      for _, l in ipairs(g.lines) do
        local i = l.info or {}
        if l.key == "unspent" and plainNum(i.unspent) and i.unspent > 0 then
          add(i.unspent .. " talent points unspent", of(l.pts, l.max))
        end
      end
    end
  end
  local skill = res.skillLines or {}
  local s1 = skill[1] and skill[1].info or {}
  local sr = (s1.unknown and "not checked") or (s1.notFound and "not on Logs") or (s1.noFights and "no fights yet") or
    ("+" .. r0(res.skill))
  add("Skill, Warcraft Logs", sr, GOLD, GOLD, { header = true })
  if plainNum(s1.median) then add("Median " .. HPI.Ordinal(s1.median) .. " percentile", "+" .. r1(skill[1].pts)) end
  if skill[2] and skill[2].info and plainNum(skill[2].info.best) then
    add("Best average " .. HPI.Ordinal(skill[2].info.best), "+" .. r1(skill[2].pts))
  end

  if #rows > MAX and #gearRows > 0 then
    table.sort(gearRows, function(a, b) return a.ratio > b.ratio end)
    local more = { n = 0, pts = 0, max = 0 }
    local drop = {}
    local need = #rows - MAX + 1
    for i = 1, math.min(need, #gearRows) do
      local g = gearRows[i]
      drop[g] = true
      more.n, more.pts, more.max = more.n + 1, more.pts + g.pts, more.max + g.max
    end
    local kept, placed = {}, false
    for _, r in ipairs(rows) do
      if drop[r] then
        if not placed then
          kept[#kept + 1] = { text = more.n .. " more slots", right = of(more.pts, more.max), hex = "c8c8c8", rhex = WHITE }
          placed = true
        end
      else kept[#kept + 1] = r end
    end
    rows = kept
  end
  while #rows > MAX do table.remove(rows) end
  return rows
end




local function ilvlText(x)
  local s = string.format("%.1f", math.floor(x * 10 + 0.5) / 10):gsub("%.0$", "")
  return s
end
HPI.IlvlText = ilvlText

local function ordinal(n)
  local m100, m10 = n % 100, n % 10
  if m100 >= 11 and m100 <= 13 then return n .. "th" end
  return n .. (m10 == 1 and "st" or m10 == 2 and "nd" or m10 == 3 and "rd" or "th")
end
HPI.Ordinal = ordinal



function HPI.HeadLines(card, rec, info)
  info = info or {}
  local insp = rec and rec.inspect
  local ilvl, ilvlPartial, x, y
  if card then ilvl, ilvlPartial, x, y = card.ilvl, card.ilvlPartial, card.x, card.y
  else
    ilvl, ilvlPartial = HPI.AvgItemLevel(insp)
    x, y = HPI.EnchantSlots(rec and rec.class, insp)
  end
  local lines = {}
  if plainNum(ilvl) then
    lines[1] = { text = "Item level " .. (ilvlPartial and "about " or "") .. ilvlText(ilvl), hex = WHITE }
  else
    lines[1] = { text = "Item level not known yet", hex = GREY }
  end
  if not y or y == 0 then lines[2] = { text = "Nothing to enchant", hex = GREY }
  else
    local hex = (x == y and GREEN) or (2 * x < y and RED) or YELLOW

    local eb = card and plainNum(card.eb) and x > 0 and (", " .. card.eb .. " best") or ""
    lines[2] = { text = "Enchanted " .. x .. " of " .. y .. eb, hex = hex }
  end
  local class = card and card.class or (rec and rec.class)
  local spec, guessed
  if card then spec, guessed = card.spec, card.guessed else spec, guessed = HPI.SpecFor(rec) end
  local right = HPI.SpecLabel(class, spec) .. (guessed and ", guessed" or "")
  local text, hex = nil, WHITE
  if card and plainNum(card.points) then
    local lvl = HPI.RowLevel(rec, card)
    text = HPI.BRAND .. " " .. HPI.Thousands(HPI.ShowCard(card, lvl)) .. HPI.LevelWords(lvl) ..
      (HPI.WeightsCardMark and HPI.WeightsCardMark(card) or "")
    local own = info.own
    if not info.self and type(own) == "table" and plainNum(own.points) and own.points > 0 and own.class == card.class and
      own.spec == card.spec then
      local d = (HPI.ScoreRaw(card) - HPI.ScoreRaw(own)) / HPI.ScoreRaw(own)
      hex = (d <= -0.05 and GREEN) or (d >= 0.05 and RED) or YELLOW
    end
    if plainNum(info.rank) and plainNum(info.n) then
      if info.n <= 1 then right = right .. ", first one seen"
      else right = right .. ", " .. ordinal(info.rank) .. " of " .. info.n .. (HPI.BandWords(lvl) and " at " .. HPI.BandWords(lvl) or " seen") end
    end
  elseif card and card.partial then text, hex = HPI.BRAND .. ": still reading their gear", GREY
  elseif card then text, hex = HPI.BRAND .. " not known for this spec", GREY
  elseif info.why == "after the fight" then text, hex = HPI.BRAND .. " after the fight", GREY
  else text, hex = HPI.BRAND .. " not known yet", GREY end
  lines[3] = { text = text, hex = hex, right = right, rhex = GREY }

  if rec and HPI.MedalsFor and HPI.MedalLine then
    local okm, ml = pcall(HPI.MedalsFor, rec, info.key)
    local line = okm and HPI.MedalLine(ml) or nil
    if line then lines[#lines + 1] = line end
  end

  if card and HPI.SimView and info.key then
    local oks, sv = pcall(HPI.SimView, card.class, card.spec, info.key)
    if oks and type(sv) == "table" and sv.text:find("^Sim score") then lines[#lines + 1] = { text = sv.text, hex = sv.hex } end
  end
  return lines
end

local TOTAL_ROWS = {
  { "STR", "Strength" }, { "AGI", "Agility" }, { "STA", "Stamina" }, { "INT", "Intellect" }, { "SPI", "Spirit" },
  { "ATTACK_POWER", "Attack power" }, { "SPELL_POWER", "Spell power" }, { "HEALING", "Healing" }, { "CRIT", "Crit", true },
  { "HIT", "Hit", true }, { "DEFENSE", "Defense" }, { "ARMOR", "Armor" }, { "RANGED_ATTACK_POWER", "Ranged attack power" },
  { "SPELL_CRIT", "Spell crit", true }, { "SPELL_HIT", "Spell hit", true }, { "HASTE", "Haste", true },
  { "DODGE", "Dodge", true }, { "PARRY", "Parry", true }, { "BLOCK", "Block", true }, { "BLOCK_VALUE", "Block value" },
  { "MP5", "Mana per 5" },
}


do
  local have = {}
  for _, r in ipairs(TOTAL_ROWS) do have[r[1]] = true end
  for _, r in ipairs(HPI.STAT_ROWS or {}) do
    if not have[r[1]] and r[5] ~= 1 then TOTAL_ROWS[#TOTAL_ROWS + 1] = { r[1], r[2], r[3] or nil } end
  end
end




local ENCH_ORDER = { 1, 3, 5, 15, 9, 10, 7, 8, 16, 17, 18 }
local ENCH_SLOT_WORD = { [1] = "Head", [3] = "Shoulders", [5] = "Chest", [15] = "Back", [9] = "Wrist", [10] = "Hands",
  [7] = "Legs", [8] = "Feet", [16] = "Main hand", [17] = "Off hand", [18] = "Ranged" }
function HPI.EnchantRows(card, enchName)
  local rows = {}
  if type(card) ~= "table" or type(card.ed) ~= "table" then return rows end
  local N = HPI.ROW_CHARS or 40
  local names = HPI.ENCHANT_NAMES or {}
  local function nameIn(slot, eid)
    if not plainNum(eid) then return nil end
    local key = slot == 17 and ((names.shield or {})[eid] and "shield" or "weapon") or
      (HPI.EnchantOptionKey and HPI.EnchantOptionKey(slot, nil)) or nil
    return key and names[key] and names[key][eid] or nil
  end
  for _, slot in ipairs(ENCH_ORDER) do
    local e = card.ed[slot]
    if type(e) == "table" then
      local word = ENCH_SLOT_WORD[slot]
      if e.m then rows[#rows + 1] = { text = word .. "  no enchant", right = "missing", hex = "c8c8c8", rhex = "ff8080" }
      else
        local worn = (enchName and plainStr(enchName(slot))) or nameIn(slot, e.i) or "an enchant"
        if e.u then rows[#rows + 1] = { text = fit(word .. "  " .. worn, N), right = "value not known", hex = "c8c8c8",
          rhex = GREY }
        elseif e.b == 0 then rows[#rows + 1] = { text = fit(word .. "  " .. worn, N), right = "best", hex = "c8c8c8",
          rhex = GREEN }
        else
          local better = nameIn(slot, e.b) or "another enchant"
          rows[#rows + 1] = { text = fit(word .. "  " .. better .. " is better", N), right = "not best", hex = "c8c8c8",
            rhex = YELLOW }
        end
      end
    end
  end
  return rows
end


function HPI.TotalsRows(card, info)
  info = info or {}
  local rows = {}
  local N = HPI.ROW_CHARS
  local function add(text, right, hex, rhex) rows[#rows + 1] = { text = fit(text, N), right = right, hex = hex or "c8c8c8",
    rhex = rhex or "c8c8c8" } end
  local own = info.own
  if not info.self and type(own) == "table" and plainNum(own.points) then
    if card and own.class == card.class and own.spec == card.spec then
      add("You: " .. HPI.BRAND .. " " .. HPI.Thousands(HPI.ShowCard(own)) .. (HPI.WeightsCardMark and HPI.WeightsCardMark(own) or "") ..
        (plainNum(own.ilvl) and (", item level " .. ilvlText(own.ilvl)) or ""), nil, "a0a0a0")
    else
      add("You: " .. HPI.Thousands(HPI.ShowCard(own)) .. " as " .. HPI.SpecLabel(own.class, own.spec), nil, "a0a0a0")
    end
  end
  if card and type(card.totals) == "table" then
    add(card.partial and "Totals from the gear read so far" or "Totals from gear and enchants", nil, GOLD)
    local cells = {}
    local shown = HPI.ShowTotals and HPI.ShowTotals(card) or card.totals
    for _, r in ipairs(TOTAL_ROWS) do
      local v = shown[r[1]]
      if plainNum(v) and v > 0.0005 then
        cells[#cells + 1] = r[2] .. " " .. (r[3] and HPI.PctText(v) or HPI.Thousands(v))
      end
    end
    for i = 1, #cells, 2 do add(cells[i], cells[i + 1], WHITE, WHITE) end
    if plainStr(card.words) then
      if card.words == (HPI.WEIGHT_SOURCE_WORDS and HPI.WEIGHT_SOURCE_WORDS.healer_rule) or
        card.words == HPI.WEIGHTS_MINE_WORDS then
        add("Weights: " .. card.words, nil, GREY)
      else
        add("Weights from " .. card.words, nil, GREY)
      end
    end

    if plainNum(card.raw) and plainNum(card.bis) then
      add("Raw points " .. HPI.Thousands(card.raw) .. ", the best gear" .. (HPI.LevelWords(card.lv) ~= "" and HPI.LevelWords(card.lv) or " there is") .. " " .. HPI.Thousands(card.bis / HPI.LevelScale(card.class, card.spec, card.lv)), nil, GREY)
    end
    if card.guessed then add("Spec guessed from gear", nil, GREY) end
  end
  local rawScore = card and HPI.ShowCardRaw(card)
  if plainNum(rawScore) and rawScore > 1000 then add("raw CS " .. HPI.Thousands(rawScore), nil, GREY) end
  local b = info.build
  if type(b) == "table" and plainNum(b.total) then
    local _, hex = HPI.VerdictWords(b, info.ownBuild)
    local mine = type(info.ownBuild) == "table" and plainNum(info.ownBuild.total) or nil
    add("Build score " .. r0(b.total) .. (mine and (", yours " .. r0(mine)) or ""), nil, hex)
  end
  return rows
end


function HPI.ExtrasLine(rec, ctx)
  ctx = ctx or {}
  if type(rec) ~= "table" then return nil end
  local bits = {}
  local rel = {}
  for k, v in pairs(rec.rel or {}) do rel[k] = v end
  for k, v in pairs(ctx.liveRel or {}) do rel[k] = v end
  if rel.guild then bits[#bits + 1] = "guildmate"
  elseif rel.friend or rel.bnet then bits[#bits + 1] = "friend"
  elseif ctx.groupedNow then bits[#bits + 1] = "in your group" end
  if rec.rating == "good" or rec.rating == "bad" then bits[#bits + 1] = "you rated them " .. rec.rating end
  local seen = seenWords(rec, ctx)
  if seen then bits[#bits + 1] = seen end
  if #bits == 0 then return nil end
  return { text = (table.concat(bits, ", "):gsub("^%l", string.upper)), hex = GREY }
end


function HPI.HurtWords(ctx)
  ctx = ctx or {}
  local hurt = HPI.HurtLine(ctx.cds)
  if not hurt and type(ctx.enemy) == "table" then
    local k, y = tonumber(ctx.enemy.killedYou) or 0, tonumber(ctx.enemy.youKilled) or 0
    local bits = {}
    if k > 0 then bits[#bits + 1] = "killed you " .. k .. (k == 1 and " time" or " times") end
    if y > 0 then bits[#bits + 1] = "you killed them " .. y .. (y == 1 and " time" or " times") end
    if #bits > 0 then hurt = (table.concat(bits, ", "):gsub("^%l", string.upper)) end
  end
  return hurt
end


function HPI.SelfLines(card, info, shift)
  info = info or {}
  info.self = true
  if not card then return { { text = "Your " .. HPI.BRAND .. " after the fight", hex = GREY } } end
  local lines = HPI.HeadLines(card, { class = card.class }, info)
  if shift and card then
    for _, r in ipairs(HPI.TotalsRows(card, info)) do lines[#lines + 1] = r end
    while #lines > HPI.LONG_MAX do table.remove(lines) end
  end
  return lines
end
