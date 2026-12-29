












local ADDON, HPI = ...

HPI.TRINKET_SLOTS = { [13] = true, [14] = true }




local BUFFS = {
  { "critical strike chance of your spells", "SPELL_CRIT", "pct" },
  { "spell critical strike chance", "SPELL_CRIT", "pct" },
  { "critical strike chance of your melee weapons and spells", "CRIT", "pct" },
  { "chance to critically hit", "CRIT", "pct" },
  { "critical strike chance", "CRIT", "pct" },
  { "spell hit chance", "SPELL_HIT", "pct" },
  { "spell hit", "SPELL_HIT", "pct" },
  { "chance to hit", "HIT", "pct" },
  { "chance of hitting", "HIT", "pct" },
  { "hit chance", "HIT", "pct" },
  { "chance to dodge", "DODGE", "pct" },
  { "dodge", "DODGE", "pct" },
  { "chance to parry", "PARRY", "pct" },
  { "parry", "PARRY", "pct" },
  { "chance to block", "BLOCK", "pct" },
  { "attack power", "ATTACK_POWER", "flat" },
  { "ranged attack power", "RANGED_ATTACK_POWER", "flat" },
  { "agility", "AGI", "flat" },
  { "strength", "STR", "flat" },
  { "stamina", "STA", "flat" },
  { "max health", "STA", "health" },
  { "intellect", "INT", "flat" },
  { "spirit", "SPI", "flat" },
  { "armor", "ARMOR", "flat" },
  { "defense", "DEFENSE", "flat" },
  { "haste", "HASTE", "pct" },
  { "spell damage", "SPELL_POWER", "flat" },
  { "healing", "HEALING", "flat" },
}


local NON_STATS = { "lowers", "mana", "absorb", "summon", "dispel", "stun", "fear", "charm", "reflect", "charge a magnet",
  "poison", "damage to", "deal", "dealing", "freeze", "disarm", "running and swimming", "speed", "next melee",
  "next attack", "fire damage", "frost damage", "shadow damage", "nature damage", "holy damage", "arcane damage",
  "resurrect", "pet's next", "weapon damage" }

local NON_STATS_PAT = { "restores %d+ hp", "restores %d+ to %d+ hp" }


local AND_HEALING = "spell damage by up to (%d+%.?%d*) and healing by up to (%d+%.?%d*)"
local DUR_PATTERNS = {
  "for (%d+%.?%d*) seconds?", "for (%d+%.?%d*) secs?", "for (%d+%.?%d*) minutes?", "for (%d+%.?%d*) mins?",
  "lasts (%d+%.?%d*) seconds?", "lasts (%d+%.?%d*) secs?", "lasts (%d+%.?%d*) minutes?", "lasts (%d+%.?%d*) mins?",
  "lasts for (%d+%.?%d*) seconds?", "lasts for (%d+%.?%d*) secs?", "lasts for (%d+%.?%d*) minutes?",
  "lasts for (%d+%.?%d*) mins?",
}
local CD_PATTERNS = {
  "%((%d+%.?%d*) min cooldown%)", "%((%d+%.?%d*) mins cooldown%)", "%((%d+%.?%d*) minute cooldown%)",
  "%((%d+%.?%d*) minutes cooldown%)", "%((%d+%.?%d*) sec cooldown%)", "%((%d+%.?%d*) secs cooldown%)",
  "%((%d+%.?%d*) second cooldown%)",
}

local function num(s) local n = tonumber(s); return n and n > 0 and n or nil end

local function seconds(text)
  for _, p in ipairs(DUR_PATTERNS) do
    local n = num(text:match(p))
    if n then return p:find("min") and n * 60 or n end
  end
  return nil
end

local function cooldown(text)
  for _, p in ipairs(CD_PATTERNS) do
    local n = num(text:match(p))
    if n then return p:find("min") and n * 60 or n end
  end
  return nil
end



local function readLine(line)
  local text = (line:match("^Use: (.*)$") or line):lower()
  for _, bad in ipairs(NON_STATS) do if text:find(bad, 1, true) then return nil, "not a stat" end end
  for _, bad in ipairs(NON_STATS_PAT) do if text:match(bad) then return nil, "not a stat" end end
  local a, h = text:match(AND_HEALING)
  local dur, cd = seconds(text), cooldown(text)
  if a then
    if not dur then return nil, "no duration" end
    return { { "SPELL_POWER", tonumber(a), dur, cd }, { "HEALING", tonumber(h), dur, cd } }
  end
  for _, b in ipairs(BUFFS) do
    if text:find(b[1], 1, true) then
      local amount = num(text:match("(%d+%.?%d*)%s*%%") or text:match("by (%d+%.?%d*)"))
      if b[3] == "health" then amount = num(text:match("health by (%d+)")); if amount then amount = amount / 10 end end
      if b[3] == "pct" and not text:find("%", 1, true) then return nil, "percent words without a %" end
      if not amount then return nil, "no number" end
      if not dur then return nil, "no duration" end
      local out = { { b[2], amount, dur, cd } }
      if b[4] then out[2] = { b[4], amount, dur, cd } end
      return out
    end
  end
  return nil, "not read"
end




function HPI.TrinketUseStats(lines, cd)
  local st, info = {}, { lines = {}, skip = {} }
  if type(lines) ~= "table" then return st, info end
  for _, line in ipairs(lines) do
    if type(line) == "string" and line:match("^Use:") then
      local read, why = readLine(line)
      if not read then
        info.skip[#info.skip + 1] = line
        info.skip[#info.skip + 1] = why
      else
        for _, r in ipairs(read) do
          local use = r[4] or cd
          if use then
            st[r[1]] = (st[r[1]] or 0) + r[2] * r[3] / use
            info.lines[#info.lines + 1] = { text = line, tok = r[1], amount = r[2], dur = r[3], cd = use, how = "tooltip" }
          else
            info.skip[#info.skip + 1] = line
            info.skip[#info.skip + 1] = "no cooldown"
          end
        end
      end
    end
  end
  return st, info
end







HPI.TRINKET_TIP_KEEP, HPI.TRINKET_TIP_RETRY = 600, 5
local tipCache, tipCacheN = {}, 0
local scanTip
function HPI.TrinketScanTip()
  if scanTip ~= nil then return scanTip or nil end
  if type(CreateFrame) ~= "function" then return nil end
  local ok, f = pcall(CreateFrame, "GameTooltip", "ChaseScoreTrinketScan", nil, "GameTooltipTemplate")
  scanTip = ok and type(f) == "table" and f or false
  return scanTip or nil
end
local function tipLinesRaw(link)
  local CT = rawget(_G, "C_TooltipInfo")
  if type(CT) == "table" and type(CT.GetHyperlink) == "function" then
    local ok, data = pcall(CT.GetHyperlink, link)
    if ok and type(data) == "table" and type(data.lines) == "table" then
      local out = {}
      for _, l in ipairs(data.lines) do
        local t = type(l) == "table" and (l.leftText or l.text)
        if type(t) == "string" then out[#out + 1] = t end
      end
      return out
    end
  end






  local tip = HPI.TrinketScanTip and HPI.TrinketScanTip() or nil
  if type(tip) == "table" and type(tip.SetHyperlink) == "function" and type(tip.NumLines) == "function" then
    pcall(tip.SetOwner, tip, rawget(_G, "WorldFrame") or rawget(_G, "UIParent"), "ANCHOR_NONE")
    pcall(tip.ClearLines, tip)
    local ok = pcall(tip.SetHyperlink, tip, link)
    if not ok then return nil end
    local n = tonumber(HPI.Safe and HPI.Safe(tip.NumLines, tip) or 0) or 0
    local out = {}
    for i = 1, math.min(n, 40) do
      local fs = rawget(_G, "ChaseScoreTrinketScanTextLeft" .. i)
      local text = fs and HPI.Safe and HPI.Safe(fs.GetText, fs)
      if type(text) == "string" then out[#out + 1] = text end
    end
    return #out > 0 and out or nil
  end
  return nil
end
function HPI.TrinketTipLines(link)
  if type(link) ~= "string" then return nil end
  local now = HPI.Clock and HPI.Clock() or 0
  local e = tipCache[link]
  if e and now >= e.t and now - e.t < e.keep then return e.lines or nil end

  local clk = type(debugprofilestop) == "function" and debugprofilestop or nil
  local t0 = clk and clk()
  local lines = tipLinesRaw(link)
  if t0 and HPI.PerfAdd then HPI.PerfAdd("sub:trinketTip", clk() - t0) end
  local wait = rawget(_G, "RETRIEVING_ITEM_INFO")
  local loaded = type(lines) == "table" and #lines > 1 and not (type(wait) == "string" and lines[1] == wait)
  if not e then
    tipCacheN = tipCacheN + 1
    if tipCacheN > 300 then tipCache, tipCacheN = {}, 1 end
  end
  tipCache[link] = { t = now, lines = lines or false, keep = loaded and HPI.TRINKET_TIP_KEEP or HPI.TRINKET_TIP_RETRY }
  return lines
end





local SRC = "Forever 1.60.1.71091 tooltip (WCLBox)"
HPI.TRINKET_TABLE = {
  [13965] = { token = "CRIT", amount = 5, dur = 20, cd = 300, name = "Blackhand's Breadth",
    text = "Use: Marks the target, increasing your chance to critically hit by 5% for 20 seconds.", src = SRC },
  [13966] = { token = "STA", amount = 62, hp = 620, dur = 15, cd = 300, name = "Mark of Tyranny",
    text = "Use: Increases max health by 620 for 15 seconds.", src = SRC },
  [13968] = { token = "SPELL_HIT", amount = 7, dur = 20, cd = 300, name = "Eye of the Beast",
    text = "Use: Increases your spell hit chance by 7% for 20 seconds.", src = SRC },
  [11811] = { token = "ARMOR", amount = 520, dur = 20, cd = 360, name = "Smoking Heart of the Mountain",
    text = "Use: Armor increased by 520 for 20 seconds.", src = SRC },
  [249470] = { token = "ATTACK_POWER", amount = 55, dur = 15, cd = 300, name = "Molten Heart of the Mountain",
    text = "Use: Increases Attack Power by 55 for 15 seconds.", src = SRC },
  [280071] = { token = "AGI", amount = 33, dur = 30, cd = 300, name = "Flamebreak Talisman",
    text = "Use: Increases Agility by 33 for 30 seconds.", src = SRC },
  [280060] = { token = "DODGE", amount = 5, dur = 15, cd = 300, name = "Lucky Shovelnose Tuft",
    text = "Use: Increases your chance to dodge by 5% for 15 sec.", src = SRC },
  [274386] = { token = "DODGE", amount = 3, dur = 20, cd = 300, name = "Toy Soldier",
    text = "Use: Increases your chance to dodge by 3% for 20 seconds.", src = SRC },
  [20512] = { token = "CRIT", amount = 3, dur = 25, cd = 180, name = "Sanctified Orb",
    text = "Use: Increases the critical strike chance of your melee weapons and spells by 3% for 25 seconds.", src = SRC },
}




local function measured(id) return nil end







function HPI.TrinketOnUse(it, slot, opts)
  opts = opts or {}
  if type(it) ~= "table" or not HPI.TRINKET_SLOTS[slot] then return nil end
  local id = tonumber(it.id) or tonumber(tostring(it.link or ""):match("item:(%d+)"))
  if not id then return nil end

  if HPI.SIM_ITEM and HPI.SIM_ITEM[id] then
    return { stats = {}, source = "sim", how = "measured in the simulator", lines = {}, id = id }
  end
  local w = HPI.WeightsFor and HPI.WeightsFor(opts.class, opts.spec) or nil

  local m = measured(id)
  local cd = nil
  if m and w and type(w.MH_DPS) == "number" then

    local tip = HPI.TrinketTipLines(it.link)
    local st, info = HPI.TrinketUseStats(tip or {}, nil)
    cd = info.lines[1] and info.lines[1].cd or nil
    if not cd and type(rawget(_G, "C_Item")) == "table" and type(C_Item.GetItemCooldown) == "function" then
      local ok, c = pcall(C_Item.GetItemCooldown, id)
      if ok and type(c) == "number" and c > 0 then cd = c end
    end
    if not cd then local r = HPI.TRINKET_TABLE[id]; cd = r and r.cd or nil end
  end
  if m and cd and w and type(w.MH_DPS) == "number" then
    local dps = m.perUse / cd
    local how = string.format("measured: %d per use over %d uses, / %ds cd = %.2f dps", m.perUse - m.perUse % 1, m.n, cd, dps)
    return { stats = { MH_DPS = dps }, source = "measured", how = how, lines = {}, id = id, cd = cd, n = m.n,
      perUse = m.perUse }
  end

  local tip = HPI.TrinketTipLines(it.link)
  if tip then
    local st, info = HPI.TrinketUseStats(tip, nil)
    if info.lines[1] then
      return { stats = st, source = "tooltip", how = "tooltip: " .. #info.lines .. " line" .. (#info.lines > 1 and "s" or ""),
        lines = info.lines, id = id, cd = info.lines[1].cd }
    end

    local unk
    for _, l in ipairs(tip) do
      if type(l) == "string" and (l:match("^Use:") or l:match("^Chance on hit:") or l:match("^Equip: .*[Cc]hance")) then
        unk = unk or {}; unk[#unk + 1] = l
      end
    end
    if unk and not HPI.TRINKET_TABLE[id] then
      return { stats = {}, source = "unknown", how = "on-use/proc value not known", lines = {}, skipped = unk, id = id }
    end
  end

  local r = HPI.TRINKET_TABLE[id]
  if r then
    local st = { [r.token] = r.amount * r.dur / r.cd }
    if r.also then st[r.also] = r.amount * r.dur / r.cd end
    local line = { text = r.text, tok = r.token, amount = r.amount, dur = r.dur, cd = r.cd, how = "table" }
    return { stats = st, source = "table", how = "table: " .. r.src, lines = { line }, id = id, cd = r.cd }
  end
  return nil
end
