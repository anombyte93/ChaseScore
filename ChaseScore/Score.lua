 
 
local ADDON, HPI = ...

local RANK = { good = 1, ok = 2, weak = 3, bad = 4 }
local LABELS = { "good", "ok", "weak", "bad" }
local ORDER = { "gear_fit", "spec", "gear_level", "enchants" }
local floor, abs = math.floor, math.abs

local function round(x) return floor(x + 0.5) end
local function worse(a, b)
  if not a then return b end
  if not b then return a end
  return RANK[a] >= RANK[b] and a or b
end
local function lower(label, steps)
  return LABELS[math.min(4, RANK[label] + steps)]
end
local function inList(list, v)
  for _, x in ipairs(list or {}) do if x == v then return true end end
  return false
end
local function names(list)
  local R, out = HPI.Rules, {}
  for _, t in ipairs(list) do out[#out + 1] = R.STAT_NAMES[t] or t end
  return table.concat(out, ", ")
end
local function slotName(s) return HPI.Rules.SLOT_NAMES[s] or ("slot " .. s) end
local function slotList(slots)
  local out = {}
  for _, s in ipairs(slots) do out[#out + 1] = slotName(s) end
  return table.concat(out, ", ")
end

 
local function itemTokens(it, slot)
  local R = HPI.Rules
  local toks = {}
  for _, t in ipairs(it.toks or {}) do toks[#toks + 1] = t end
  if slot == 16 and it.cls == R.CLASS_WEAPON then toks[#toks + 1] = "WEAPON_DPS" end
  if slot == 18 and it.cls == R.CLASS_WEAPON and R.RANGED_SUBS[it.sub or -1] then toks[#toks + 1] = "RANGED_WEAPON_DPS" end
  return toks
end

 
local function classify(spec, toks, level)
  if #toks == 0 then return "neutral" end
  for _, t in ipairs(toks) do
    if t ~= "ARMOR" then
      if inList(spec.primary, t) then return "on" end
      if t ~= "STA" and inList(spec.secondary, t) then return "on" end
    end
  end
  local rest = {}
  for _, t in ipairs(toks) do
    if t ~= "STA" and t ~= "ARMOR" and not (t == "SPI" and level < 60) then rest[#rest + 1] = t end
  end
  if #rest == 0 then return "neutral" end
  local badToks = {}
  for _, t in ipairs(rest) do if inList(spec.bad, t) then badToks[#badToks + 1] = t end end
  if #badToks > 0 then return "off", badToks end
  return "other"
end

 
local function classifyUnion(cls, toks, level)
  local anyOn, allOff, anyNeutral, badToks, any = false, true, false, nil, false
  for _, spec in pairs(cls.specs) do
    any = true
    local k, b = classify(spec, toks, level)
    if k == "on" then anyOn = true end
    if k == "neutral" then anyNeutral = true end
    if k ~= "off" then allOff = false elseif not badToks or #b > #badToks then badToks = b end
  end
  if not any then return "neutral" end
  if anyOn then return "on" end
  if allOff then return "off", badToks end
  if anyNeutral then return "neutral" end
  return "other"
end

local function isShield(it) return it and it.loc == "INVTYPE_SHIELD" end
local function isOneHand(it) return it and HPI.Rules.ONE_HAND_LOCS[it.loc or ""] == true end
local function isDagger(it) return it and it.cls == HPI.Rules.CLASS_WEAPON and it.sub == HPI.Rules.SUB_DAGGER end

 
local function slotState(insp, s)
  if insp.empty and insp.empty[s] then return "empty" end
  local it = insp.items and insp.items[s]
  if it and it.loc then return "item", it end
  return nil
end

 
local function weaponRule(classToken, specName, insp, level, talents, specFromTalents)
  local rule = HPI.Rules.WEAPON_RULES[classToken] and HPI.Rules.WEAPON_RULES[classToken][specName]
  if not rule or level < (rule.from or 0) then return false end
  local s16, mh = slotState(insp, 16)
  local s17, oh = slotState(insp, 17)
  local s18, rg = slotState(insp, 18)
  local code = rule.code
  if code == "TWOHAND" then
    if s17 == "item" and isShield(oh) then return true, "shield on " .. specName end
    if s17 == "item" and s16 == "item" and isOneHand(mh) and isOneHand(oh) then
      return true, "two one-handers on " .. specName
    end
  elseif code == "NO_SHIELD" then
    if s17 == "item" and isShield(oh) then return true, "shield on " .. specName end
  elseif code == "SHIELD" then
    if s17 == "empty" or (s17 == "item" and not isShield(oh)) then return true, "no shield on " .. specName end
  elseif code == "RANGED" then
    if s18 == "empty" then return true, "no bow, gun or crossbow" end
    if s18 == "item" and not (rg.cls == HPI.Rules.CLASS_WEAPON and HPI.Rules.RANGED_SUBS[rg.sub or -1]) then
      return true, "no bow, gun or crossbow"
    end
  elseif code == "DAGGERS" then
    if not specFromTalents or not talents then return false end
    local cls = HPI.Rubric.classes[classToken]
    local tree = cls and cls.specs[specName] and cls.specs[specName].tree
    if not tree or (talents.points[tree] or 0) < 31 then return false end
    if s16 == nil or s17 == nil then return false end
    if not isDagger(mh) or not isDagger(oh) then return true, "not daggers on " .. specName end
  elseif code == "NO_CASTER_WEAPON" then
    if s16 == "item" then
      for _, t in ipairs(mh.toks or {}) do
        if t == "SPELL_POWER" or t == "HEALING" then return true, "caster weapon on " .. specName end
      end
    end
  elseif code == "MH_DAGGER" then
    if s16 == "item" and isDagger(mh) then return false, "main-hand dagger on Combat", true end
  end
  return false
end

local function primaryText(spec)
  local out = {}
  for _, t in ipairs(spec and spec.primary or {}) do
    if t ~= "WEAPON_DPS" and t ~= "RANGED_WEAPON_DPS" and t ~= "ARMOR" then out[#out + 1] = HPI.Rules.STAT_NAMES[t] or t end
  end
  if #out == 0 then return "spec stats" end
  return table.concat(out, "/")
end

 
local function talentShape(t, level, th)
  if type(t) ~= "table" or type(t.points) ~= "table" then return nil end
  local a, b, c = t.points[1], t.points[2], t.points[3]
  if type(a) ~= "number" or type(b) ~= "number" or type(c) ~= "number" then return nil end
  local spent = a + b + c
  local maxPossible = math.min(th.max_points, math.max(0, level - th.max_offset))
  local minExpected = math.max(0, math.min(th.max_points, level - th.min_offset))
  local valid = not (spent > maxPossible or (spent == 0 and level >= th.min_level))
  local top, main, tie = -1, nil, false
  for i = 1, 3 do
    local p = t.points[i]
    if p > top then top, main, tie = p, i, false elseif p == top then tie = true end
  end
  local share = spent > 0 and top / spent or 0
  return { a = a, b = b, c = c, spent = spent, valid = valid, main = main, tie = tie, share = share,
    minExpected = minExpected, maxPossible = maxPossible }
end

 
local function guessSpec(classToken, insp, statItems)
  local R = HPI.Rules
  local defense, healing, strAgi = 0, 0, 0
  for _, e in ipairs(statItems) do
    for _, t in ipairs(e.toks) do
      if t == "DEFENSE" then defense = defense + 1 end
      if t == "HEALING" then healing = healing + 1 end
    end
    for _, t in ipairs(e.toks) do if t == "STR" or t == "AGI" then strAgi = strAgi + 1; break end end
  end
  local s16, mh = slotState(insp, 16)
  local s17, oh = slotState(insp, 17)
  if R.PROT_TREE[classToken] and s17 == "item" and isShield(oh) and s16 == "item" and isOneHand(mh) and defense >= 3 then
    return R.PROT_TREE[classToken]
  end
  if R.HEAL_TREE[classToken] and healing >= 3 then return R.HEAL_TREE[classToken] end
   
   
  if classToken == "WARRIOR" and s16 == "item" then
    if s17 == "item" and isShield(oh) and R.PROT_TREE[classToken] then return R.PROT_TREE[classToken] end
    if s17 == "item" and oh.cls == R.CLASS_WEAPON and isOneHand(mh) then return "Fury" end
    if mh.loc == "INVTYPE_2HWEAPON" then return "Arms" end
  end
  if R.MELEE_TREE[classToken] and ((s16 == "item" and mh.loc == "INVTYPE_2HWEAPON") or
    (#statItems > 0 and strAgi * 2 > #statItems)) then
    return R.MELEE_TREE[classToken]
  end
  if classToken == "ROGUE" and s16 == "item" and s17 == "item" and isDagger(mh) and isDagger(oh) then return "Assassination" end
  return nil
end

 
local function gearFit(cls, classToken, specName, insp, level, th, talents, fromTalents, guessed)
  local spec = specName and cls.specs[specName]
  local on, n, offs = 0, 0, {}
  for _, s in ipairs(HPI.Rules.READ_SLOTS) do
    local it = insp.items and insp.items[s]
    if it then
      local toks = itemTokens(it, s)
      local kind, badToks
      if spec then kind, badToks = classify(spec, toks, level) else kind, badToks = classifyUnion(cls, toks, level) end
      if kind == "on" then on = on + 1; n = n + 1
      elseif kind == "off" then n = n + 1; offs[#offs + 1] = { slot = s, toks = badToks }
      elseif kind == "other" then n = n + 1 end
    end
  end
  local info = { on = on, n = n, off = #offs }
  local res = { scored = true, info = info }
  if level < th.min_level then res.reason = "too low to judge"; return res end
  if n < th.min_items then res.reason = "only " .. n .. " items read"; return res end
  local wr, wtext, winfo = false, nil, nil
  if spec then
    local broken, text, isInfo = weaponRule(classToken, specName, insp, level, talents, fromTalents)
    if isInfo then winfo = text
    elseif broken and guessed then winfo = "wrong weapon? " .. text    
    elseif broken then wr, wtext = true, text end
  end
  info.weapon = wtext or winfo
  local label = specName or (HPI.Rules.CLASS_NAMES[classToken] or "class")
  local slots, stoks, seen = {}, {}, {}
  for _, o in ipairs(offs) do
    slots[#slots + 1] = o.slot
    for _, t in ipairs(o.toks or {}) do if not seen[t] then seen[t] = true; stoks[#stoks + 1] = t end end
  end
  local wrong = "wrong stats for " .. label .. ": " .. slotList(slots) .. " (" .. names(stoks) .. ")"
  local off = #offs
  if off >= th.bad_off or (wr and off >= th.bad_wr_off) then res.label, res.reason = "bad", wrong
  elseif (off >= th.weak_off_lo and off <= th.weak_off_hi) or wr then
    res.label = "weak"
    res.reason = off >= th.weak_off_lo and wrong or ("wrong weapon: " .. wtext)
  elseif off == th.ok_off then
    res.label = "ok"
    res.reason = "one off-spec piece: " .. slotName(offs[1].slot) .. " (" .. names(offs[1].toks or {}) .. ")"
  elseif on / n < th.ok_ratio then
    res.label = "ok"
    res.reason = "only " .. on .. " of " .. n .. " pieces carry " .. primaryText(spec)
  else
    res.label = "good"
    res.reason = "gear matches " .. label .. ": " .. on .. " of " .. n .. " pieces carry " .. primaryText(spec)
  end
  if spec and HPI.Rules.ScopeBorrowed(spec.scope) then res.reason = res.reason .. " (class stat line)" end
  return res
end

local function gearLevel(rubric, classToken, insp, level, th)
  local R = HPI.Rules
  local res = { scored = true }
  if level < th.min_level then res.reason = "too low to judge"; return res end
  local expected = {}
  for key, from in pairs(rubric.expected_from_level or {}) do
    local slot = R.EXPECTED_SLOTS[key]
    if slot and from <= level and (key ~= "ranged_hunter" or classToken == "HUNTER") then expected[#expected + 1] = slot end
  end
  table.sort(expected)
  local sum, cnt = 0, 0
  for _, s in ipairs(R.READ_SLOTS) do
    local it = insp.items and insp.items[s]
    if it and type(it.ilvl) == "number" and it.ilvl > 0 then sum = sum + it.ilvl; cnt = cnt + 1 end
  end
  local need = math.min(th.min_slots, #expected)
  if cnt == 0 or cnt < need then res.reason = "only " .. cnt .. " items read"; return res end
  local avg = round(sum / cnt)
  res.avg = avg
  if level >= 60 then
    if avg >= th.l60_good then res.label = "good" elseif avg >= th.l60_ok then res.label = "ok"
    elseif avg >= th.l60_weak then res.label = "weak" else res.label = "bad" end
    res.reason = "average item level " .. avg .. " at 60"
  else
    local age = level + 5 - avg
    if age <= th.age_good then res.label = "good" elseif age <= th.age_ok then res.label = "ok"
    elseif age <= th.age_weak then res.label = "weak" else res.label = "bad" end
    res.reason = "average item level " .. avg .. " at level " .. level .. ": gear is about " .. age .. " levels old"
  end
  local empties = {}
  for _, s in ipairs(expected) do if insp.empty and insp.empty[s] then empties[#empties + 1] = s end end
  if #empties > 0 then
    res.label = lower(res.label, math.min(th.max_empty_steps, #empties))
    res.reason = res.reason .. "; empty slot: " .. slotList(empties)
  end
  return res
end

local function bandFor(rubric, level)
  for _, b in ipairs(rubric.enchant_bands or {}) do
    if level >= b.from and level <= b.to then return b end
  end
  return nil
end

local function enchSlotItem(insp, key)
  local d = HPI.Rules.ENCHANT_SLOTS[key]
  if not d then return nil end
  local it = insp.items and insp.items[d.slot]
  if not it then return nil, d.slot end
  if d.shield and it.loc ~= "INVTYPE_SHIELD" then return false, d.slot end
  if d.holdable and it.loc ~= "INVTYPE_HOLDABLE" then return false, d.slot end
  if d.weapon and not (it.cls == HPI.Rules.CLASS_WEAPON) then return false, d.slot end
  return it, d.slot
end

local function enchants(rubric, insp, level, th, avg)
  local res = { scored = true, info = {} }
  local band = bandFor(rubric, math.min(level, 60))
  if level < 60 then
    local on = {}
    for _, s in ipairs(HPI.Rules.READ_SLOTS) do
      local it = insp.items and insp.items[s]
      if it and (it.ench or 0) > 0 then on[#on + 1] = s end
    end
    if level >= 55 then
      local mh = insp.items and insp.items[16]
      if mh and (mh.ench or 0) == 0 then res.info[#res.info + 1] = "no weapon enchant" end
    end
    if #on > 0 then res.label = "ok"; res.reason = "enchanted: " .. slotList(on)
    else res.scored = false end
    return res
  end
  local resolved, missing, mhMissing = 0, {}, false
  for _, key in ipairs(band and band.required or {}) do
    local it, slot = enchSlotItem(insp, key)
    if it and type(it.q) == "number" and type(it.ilvl) == "number" then
      resolved = resolved + 1
      if (it.q or 0) >= th.min_quality and (it.ilvl or 0) >= th.min_ilvl and (it.ench or 0) == 0 then
        missing[#missing + 1] = slot
        if slot == 16 then mhMissing = true end
      end
    end
  end
  for _, key in ipairs(band and band.soft or {}) do
    local it, slot = enchSlotItem(insp, key)
    if it and (it.q or 0) >= th.min_quality and (it.ilvl or 0) >= th.min_ilvl and (it.ench or 0) == 0 then
      res.info[#res.info + 1] = "no enchant: " .. slotName(slot) .. " (info)"
    end
  end
  if resolved < th.min_resolved then res.reason = "only " .. resolved .. " enchantable items read"; return res end
  local m = #missing
  if m >= th.bad_min or (mhMissing and avg and avg >= th.bad_mh_avg) then res.label = "bad"
  elseif m > th.ok_max then res.label = "weak"
  elseif m > 0 then res.label = "ok"
  else res.label = "good" end
  res.reason = m > 0 and ("missing enchant: " .. slotList(missing)) or "required slots enchanted"
  return res
end

local function specCat(cls, shape, t, level, th, specName)
  local res = { scored = true, info = {} }
  if not t then res.reason = "talents not readable"; return res end
  if level < th.min_level then res.reason = "too low to judge a spec"; return res end
  if not shape or not shape.valid then res.reason = "talent data did not load"; return res end
  local abc = shape.a .. "/" .. shape.b .. "/" .. shape.c
  local name = specName or "Hybrid"
  local hits = {}
  local u = shape.minExpected - shape.spent
  if u >= 1 and u <= th.unspent_info_max then res.info[#res.info + 1] = u .. " talent points unspent"
  elseif u > th.unspent_info_max then
    hits[#hits + 1] = { u >= th.unspent_bad_min and "bad" or "weak", u .. " talent points unspent" }
  end
  local deepest
  if type(t.deepest) == "table" then
    for i = 1, 3 do
      local d = t.deepest[i]
      if type(d) ~= "number" then deepest = nil; break end
      deepest = math.max(deepest or 0, d)
    end
  end
  if level >= th.thin_level and shape.share < th.thin_share and deepest and deepest <= th.thin_tier then
    hits[#hits + 1] = { "bad", "points spread thin: " .. abc .. ", nothing past tier " .. deepest }
  end
  if level >= th.spread_level and shape.share < th.spread_share then hits[#hits + 1] = { "weak", "no main tree: " .. abc } end
  local any31 = false
  for i = 1, 3 do if t.points[i] >= th.cap_points then any31 = true end end
  if level >= th.cap_level and not any31 then
    hits[#hits + 1] = { "weak", "no tier-7 talent at level " .. level .. " (" .. abc .. ")" }
  end
  for i = 1, 3 do
    if t.points[i] >= th.cap_points and type(t.capstone) == "table" and t.capstone[i] == false then
      local treeName = cls.tree_order[i]
      local s = cls.specs[treeName]
      hits[#hits + 1] = { "weak", treeName .. " tier-7 talent " .. table.concat(s and s.capstone or { "?" }, " or ") ..
        " not taken" }
    end
  end
  if #hits == 0 and level >= th.pop_level and specName then
    local s = cls.specs[specName]
    local p = s and s.popular_split
    if p and shape.spent > 0 then
      local ptot = p[1] + p[2] + p[3]
      if ptot > 0 then
        local d = 0
        for i = 1, 3 do d = d + abs(t.points[i] / shape.spent - p[i] / ptot) end
        if d <= th.pop_dist + 1e-9 then
          hits[#hits + 1] = { "good", "matches the popular " .. specName .. " shape (" .. abc .. " vs " .. p[1] .. "/" ..
            p[2] .. "/" .. p[3] .. ")" }
        end
      end
    end
  end
  if #hits == 0 then hits[1] = { "ok", name .. " " .. abc } end
  local best
  for _, h in ipairs(hits) do if not best or RANK[h[1]] > RANK[best[1]] then best = h end end
  res.label, res.reason = best[1], best[2]
  return res
end

 
function HPI.CombineOverall(cats)
  local known = {}
  for _, k in ipairs(ORDER) do
    local c = cats[k]
    if c and c.scored and c.label then known[#known + 1] = k end
  end
  local out = { reasons = {} }
  local function why()
    for _, k in ipairs({ "gear_fit", "gear_level", "spec", "enchants" }) do
      local c = cats[k]
      if c and c.scored and not c.label and c.reason then return c.reason end
    end
    return "not enough data"
  end
  if #known < 2 then
    out.label = "unknown"
    out.why = why()
    if #known == 1 then
      local c = cats[known[1]]
      out.partial, out.partialLabel = true, c.label
      out.basis = known[1] == "spec" and "talents only" or "gear only"
      out.reasons = { c.reason }
    end
    return out
  end
  local hasSpec = false
  local counts = { good = 0, ok = 0, weak = 0, bad = 0 }
  local label
  for _, k in ipairs(known) do
    if k == "spec" then hasSpec = true end
    local l = cats[k].label
    counts[l] = counts[l] + 1
    label = worse(label, l)
  end
  if label == "weak" and counts.weak == 1 and counts.good >= 2 then label = "ok" end
  if label == "bad" then
    local fitBad = cats.gear_fit and cats.gear_fit.label == "bad"
    local specBad = cats.spec and cats.spec.label == "bad"
    if not (fitBad or specBad or counts.bad >= 2) then label = "weak" end
  end
  out.label = label
  if not hasSpec then out.partial, out.basis = true, "gear only" else out.partial = false end
  local sorted = {}
  for i, k in ipairs(known) do sorted[i] = k end
  local pos = {}
  for i, k in ipairs(ORDER) do pos[k] = i end
  table.sort(sorted, function(x, y)
    local rx, ry = RANK[cats[x].label], RANK[cats[y].label]
    if rx ~= ry then return rx > ry end
    return pos[x] < pos[y]
  end)
  for i = 1, math.min(3, #sorted) do out.reasons[i] = cats[sorted[i]].reason end
  return out
end

 
local function daysFromCivil(y, m, d)
  y = m <= 2 and y - 1 or y
  local era = floor(y / 400)
  local yoe = y - era * 400
  local mp = (m + 9) % 12
  local doy = floor((153 * mp + 2) / 5) + d - 1
  local doe = yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy
  return era * 146097 + doe - 719468
end

local function pvpFlags(rubric, honor, now, opts, th)
  local flags = {}
  local rank = honor and honor.rank
  if HPI.PvpRank and type(rank) == "number" then rank = HPI.PvpRank(rank) end  
  if type(rank) ~= "number" or rank < 1 then return flags end
  if opts and opts.pvpCeiling then
    local y, m, d = tostring(rubric.season_start or ""):match("^(%d+)-(%d+)-(%d+)$")
    if y then
      local start = daysFromCivil(tonumber(y), tonumber(m), tonumber(d)) * 86400
      local week = math.min(#rubric.weekly_ceiling, floor((now - start) / 604800) + 1)
      local ceiling = week >= 1 and rubric.weekly_ceiling[week]
      if ceiling and rank >= th.ceiling_min_rank and rank >= ceiling - 1 then
        flags[#flags + 1] = "pvp: at the rank ceiling"
        return flags
      end
    end
  end
  flags[#flags + 1] = "pvp: plays PvP, rank " .. rank
  return flags
end

function HPI.Score(rec, rubric, now, opts)
  rubric = rubric or HPI.Rubric
  local th = rubric.thresholds
  local insp = rec and rec.inspect
  local level = insp and insp.level or (rec and rec.level)
  local v = { t = now, level = level, rubric = rubric.schema, cats = {}, reasons = {}, flags = {}, info = {},
    label = "unknown", partial = false }
  if not insp then v.why = "not inspected yet"; return v end
  if type(level) ~= "number" or level < th.overall.too_low_level then v.why = "too low to judge"; return v end
  local classToken = rec.class
  local cls = classToken and rubric.classes[classToken]
  if not cls then v.why = "class not known"; return v end

   
  local statItems = {}
  for _, s in ipairs(HPI.Rules.READ_SLOTS) do
    local it = insp.items and insp.items[s]
    if it and #(it.toks or {}) > 0 then statItems[#statItems + 1] = { slot = s, toks = itemTokens(it, s) } end
  end

  local t = insp.talents
  local shape = talentShape(t, level, th.spec)
  local specName, fromTalents, guessed
  if shape and shape.valid and level >= th.spec.min_level and shape.spent > 0 then
    if not shape.tie and shape.share >= th.spec.hybrid_share then
      specName, fromTalents = cls.tree_order[shape.main], true
    end
  end
  if not specName and not (shape and shape.valid and shape.spent > 0) then
    specName = guessSpec(classToken, insp, statItems)
    guessed = specName ~= nil
  end

  local fit = gearFit(cls, classToken, specName, insp, level, th.gear_fit, t, fromTalents, guessed)
  v.cats.gear_fit = fit
  local gl = gearLevel(rubric, classToken, insp, level, th.gear_level)
  v.cats.gear_level = gl
  v.cats.enchants = enchants(rubric, insp, level, th.enchants, gl.avg)
  v.cats.spec = specCat(cls, shape, t, level, th.spec, fromTalents and specName or nil)

   
  if fromTalents and (fit.label == "weak" or fit.label == "bad") then
    for other in pairs(cls.specs) do
      if other ~= specName then
        local alt = gearFit(cls, classToken, other, insp, level, th.gear_fit, t, false, true)
        if alt.label == "good" then
          v.info[#v.info + 1] = specName .. " talents in " .. other .. " gear"
          break
        end
      end
    end
  end
  if fit.info and fit.info.weapon then v.info[#v.info + 1] = fit.info.weapon end
  for _, k in ipairs({ "enchants", "spec" }) do
    for _, line in ipairs(v.cats[k].info or {}) do v.info[#v.info + 1] = line end
  end

  local o = HPI.CombineOverall(v.cats)
  v.label, v.partial, v.basis, v.partialLabel, v.why = o.label, o.partial or false, o.basis, o.partialLabel, o.why
  v.reasons = o.reasons
  v.spec = specName
  v.specGuessed = guessed or false
  v.points = shape and shape.valid and { shape.a, shape.b, shape.c } or nil
  v.flags = pvpFlags(rubric, insp.honor, now, opts, th.pvp)
  return v
end

 
 
 
 
 
 
 
 
 
 
 
 
 
 
local BANDS = { bad = { 0, 39 }, weak = { 40, 59 }, ok = { 60, 79 }, good = { 80, 100 } }
local LABEL_VALUE = { good = 1, ok = 2 / 3, weak = 1 / 3, bad = 0 }
local SCORE_HEX = { good = "40c040", ok = "ffd030", weak = "ff9a30", bad = "ff4040", unknown = "8a8a90" }
local PART_NAMES = { gear_fit = "gear fit", spec = "spec", gear_level = "gear level", enchants = "enchants" }
HPI.SCORE_BANDS = BANDS

 
function HPI.ScoreHex(label) return SCORE_HEX[label or "unknown"] or SCORE_HEX.unknown end

local function clamp01(x)
  if x ~= x or x < 0 then return 0 end
  if x > 1 then return 1 end
  return x
end

 
local function partValue(k, c, level, th)
  local base = LABEL_VALUE[c.label]
  if k == "gear_fit" then
    local info = c.info
    if type(info) == "table" and type(info.on) == "number" and type(info.n) == "number" and info.n > 0 then
      return 0.5 * base + 0.5 * clamp01(info.on / info.n), info.on .. " of " .. info.n .. " stat pieces on-spec"
    end
  elseif k == "gear_level" and type(c.avg) == "number" and type(level) == "number" and type(th) == "table" then
    if level >= 60 and type(th.l60_weak) == "number" and type(th.l60_good) == "number" then
      local lo, hi = th.l60_weak - 7, th.l60_good + 3
      return 0.5 * base + 0.5 * clamp01((c.avg - lo) / (hi - lo)), "average item level " .. c.avg
    elseif level < 60 and type(th.age_weak) == "number" then
      local age = level + 5 - c.avg
      return 0.5 * base + 0.5 * clamp01(1 - age / (th.age_weak + 6)), "gear about " .. age .. " levels old"
    end
  end
  return base, nil
end

 
function HPI.ScoreNumber(v, rubric)
  if type(v) ~= "table" then return nil end
  local band = BANDS[v.label]
  if not band then return nil end
  rubric = rubric or HPI.Rubric
  local th = type(rubric) == "table" and type(rubric.thresholds) == "table" and rubric.thresholds.gear_level or nil
  local parts, sum = {}, 0
  for _, k in ipairs(ORDER) do
    local c = type(v.cats) == "table" and v.cats[k]
    if type(c) == "table" and c.scored and LABEL_VALUE[c.label] then
      local val, note = partValue(k, c, v.level, th)
      parts[#parts + 1] = { key = k, name = PART_NAMES[k], label = c.label, value = val, note = note }
      sum = sum + val
    end
  end
  local lo, hi = band[1], band[2]
  local mean = #parts > 0 and sum / #parts or 0.5
  return lo + round(mean * (hi - lo)), { label = v.label, lo = lo, hi = hi, mean = mean, parts = parts,
    partial = v.partial == true }
end

 
 
function HPI.ScoreFor(rec, now, curLevel, rubric)
  local v = type(rec) == "table" and rec.verdict
  if type(v) ~= "table" or not rec.inspect then return nil, "unknown", "not inspected yet" end
  local days = ((now or 0) - (v.t or 0)) / 86400
  local lvlDiff = 0
  if type(curLevel) == "number" and curLevel > 0 and type(v.level) == "number" then lvlDiff = abs(curLevel - v.level) end
  if days > 30 then return nil, "unknown", "last checked " .. floor(days) .. "d ago" end
  if lvlDiff >= 3 then return nil, "unknown", "levelled " .. lvlDiff .. " since the last check" end
  local n, how = HPI.ScoreNumber(v, rubric)
  if not n then return nil, "unknown", v.why or "not enough data" end
  return n, v.label, how
end

 
function HPI.ScoreExplain(rec, now, curLevel, rubric)
  local n, label, how = HPI.ScoreFor(rec, now, curLevel, rubric)
  if not n then return { "? no score: " .. tostring(how) } end
  local out = { string.format("score %d/100 (%s)%s: the %s band is %d-%d", n, label,
    how.partial and " from gear only (talents not read)" or "", label, how.lo, how.hi) }
  if #how.parts == 0 then
    out[#out + 1] = "  no parts stored with this verdict: the middle of the band"
  end
  for _, p in ipairs(how.parts) do
    out[#out + 1] = string.format("  %s %s: %.2f%s", p.name, p.label, p.value, p.note and (" (" .. p.note .. ")") or "")
  end
  out[#out + 1] = string.format("  mean %.2f: %d + %.2f x %d = %d", how.mean, how.lo, how.mean, how.hi - how.lo, n)
  return out
end
