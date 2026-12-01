 
 
 
 
 
local ADDON, HPI = ...

if not HPI.IsForever() then return end

local TV = { COL_W = 100, CELL = 22, STEP_X = 24, STEP_Y = 30, TOP = 30 }
HPI.TALENTVIEW = TV
local function num(v) return type(v) == "number" and v == v end

 
function HPI.TalentApi(cfg)
  local CT = C_Traits
  if type(CT) ~= "table" then return {} end
  local ids = {}
  if type(cfg) == "table" and num(cfg.id) then ids[#ids + 1] = cfg.id end
  local c = Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID
  if num(c) then ids[#ids + 1] = c end
  local CC = C_ClassTalents
  local active = CC and HPI.Safe(CC.GetActiveConfigID)
  if num(active) then ids[#ids + 1] = active end
  local api = {}
  api.nodeInfo = function(nodeID)
    for _, id in ipairs(ids) do
      local info = HPI.Safe(CT.GetNodeInfo, id, nodeID)
      if type(info) == "table" and num(HPI.Field(info, "posX")) then return info, id end
    end
    return nil
  end
   
  api.spellInfo = function(spell)
    if not num(spell) then return nil end
    local name, icon
    if C_Spell and C_Spell.GetSpellInfo then
      local si = HPI.Safe(C_Spell.GetSpellInfo, spell)
      if type(si) == "table" then name, icon = HPI.Field(si, "name"), HPI.Field(si, "iconID") end
    end
    if not name and GetSpellInfo then
      local n, _, ic = HPI.Safe(GetSpellInfo, spell)
      name, icon = n, ic
    end
    return HPI.Plain(name, "string"), icon
  end
  api.spell = function(info, cfgId)
    local entries = HPI.Field(info, "entryIDs")
    local entry = type(entries) == "table" and entries[1]
    if not num(entry) then return nil end
    local e = HPI.Safe(CT.GetEntryInfo, cfgId, entry)
    local def = e and HPI.Field(e, "definitionID")
    local d = num(def) and HPI.Safe(CT.GetDefinitionInfo, def)
    local spell = d and HPI.Field(d, "spellID")
    return api.spellInfo(spell)
  end
  return api
end

 
 
 
 
 
function HPI.TalentModel(tal, class, api, layout)
  local m = { mode = "none", trees = {} }
  local cls = HPI.Rubric and HPI.Rubric.classes and HPI.Rubric.classes[class]
  m.names = cls and cls.tree_order or { "Tree 1", "Tree 2", "Tree 3" }
  local pts = type(tal) == "table" and tal.points
  if type(pts) == "table" and num(pts[1]) and num(pts[2]) and num(pts[3]) then m.points = pts; m.mode = "points" end
  local nodes = type(tal) == "table" and tal.nodes
  if type(nodes) ~= "table" or not next(nodes) then return m end
  api = api or {}
  if type(layout) == "table" and next(layout) then
    local fits = true
    for id in pairs(nodes) do if num(id) and not layout[id] then fits = false end end
    if fits then
      for t = 1, 3 do m.trees[t] = { name = m.names[t], points = m.points and m.points[t] or 0, talents = {}, rows = 0 } end
      for id, d in pairs(layout) do
        local rank = num(nodes[id]) and nodes[id] or 0
        local name, icon
        if d.spell and api.spellInfo then local ok, a, b = pcall(api.spellInfo, d.spell); if ok then name, icon = a, b end end
        local tr = m.trees[d.tree]
        table.insert(tr.talents, { id = id, rank = rank, max = d.max, name = name, icon = icon, col = d.col, row = d.row,
          spell = d.spell, entry = d.entry })
        if d.row > tr.rows then tr.rows = d.row end
      end
      for _, t in ipairs(m.trees) do
        table.sort(t.talents, function(a, b)
          if a.row ~= b.row then return a.row < b.row end
          if a.col ~= b.col then return a.col < b.col end
          return a.id < b.id
        end)
      end
      m.mode, m.full = "tree", true
      return m
    end
  end
   
   
  local drawn = HPI.TalentDraw and HPI.TalentDraw(tal) or {}
  local stored = next(drawn) ~= nil
  for id in pairs(nodes) do if num(id) and not drawn[id] then stored = false end end
  if stored then
    for t = 1, 3 do m.trees[t] = { name = m.names[t], points = m.points and m.points[t] or 0, talents = {} } end
    for id, rank in pairs(nodes) do
      local d = drawn[id]
      if num(rank) then
        local name, icon
        if d.spell and api.spellInfo then local ok, a, b = pcall(api.spellInfo, d.spell); if ok then name, icon = a, b end end
        table.insert(m.trees[d.tree].talents, { id = id, rank = rank, max = d.max, name = name, icon = icon, col = d.col,
          row = d.row, spell = d.spell })
      end
    end
    m.mode = "tree"
    for _, t in ipairs(m.trees) do
      table.sort(t.talents, function(a, b)
        if a.row ~= b.row then return a.row < b.row end
        if a.col ~= b.col then return a.col < b.col end
        return a.id < b.id
      end)
    end
    return m
  end
  local list, positioned = {}, true
  for id, rank in pairs(nodes) do
    if num(id) and num(rank) then
      local info, cfgId = nil, nil
      if api.nodeInfo then local ok, a, b = pcall(api.nodeInfo, id); if ok then info, cfgId = a, b end end
      local x = info and HPI.Field and HPI.Field(info, "posX") or (info and info.posX)
      local y = info and HPI.Field and HPI.Field(info, "posY") or (info and info.posY)
      local max = info and (HPI.Field and HPI.Field(info, "maxRanks") or info.maxRanks)
      local name, icon
      if info and api.spell then local ok, a, b = pcall(api.spell, info, cfgId); if ok then name, icon = a, b end end
      if not (num(x) and num(y)) then positioned = false end
      list[#list + 1] = { id = id, rank = rank, max = num(max) and max or nil, name = name, icon = icon, x = x, y = y }
    end
  end
  if not list[1] then return m end
   
  local function split()
    local xs, seen = {}, {}
    for _, n in ipairs(list) do if not seen[n.x] then seen[n.x] = true; xs[#xs + 1] = n.x end end
    table.sort(xs)
    if #xs < 3 then return nil end
    local gaps = {}
    for i = 2, #xs do gaps[#gaps + 1] = xs[i] - xs[i - 1] end
    table.sort(gaps)
    local median = gaps[math.ceil(#gaps / 2)]
    local treeOf, tree, firstX = {}, 1, { xs[1] }
    for i, x in ipairs(xs) do
      if i > 1 and (x - xs[i - 1]) > median * 1.5 then tree = tree + 1; firstX[tree] = x end
      treeOf[x] = tree
    end
    if tree ~= 3 then return nil end
    return treeOf, firstX, median
  end
  local treeOf, firstX, step
  if positioned then treeOf, firstX, step = split() end
  for t = 1, 3 do m.trees[t] = { name = m.names[t], points = m.points and m.points[t] or 0, talents = {} } end
  if treeOf then
    local ys, seenY = {}, {}
    for _, n in ipairs(list) do if not seenY[n.y] then seenY[n.y] = true; ys[#ys + 1] = n.y end end
    table.sort(ys)
    local rowOf = {}
    for i, y in ipairs(ys) do rowOf[y] = i end
    for _, n in ipairs(list) do
      local t = treeOf[n.x]
      n.col = math.floor((n.x - firstX[t]) / (step > 0 and step or 1) + 0.5) + 1
      n.row = rowOf[n.y]
      table.insert(m.trees[t].talents, n)
    end
    m.mode = "tree"
  else
     
    local named = {}
    for _, n in ipairs(list) do if n.name then named[#named + 1] = n end end
    if not named[1] then return m end
    table.sort(named, function(a, b) return a.name < b.name end)
    m.trees = { { name = "Talents", points = (m.points and (m.points[1] + m.points[2] + m.points[3])) or nil, talents = named } }
    m.mode = "list"
  end
  for _, t in ipairs(m.trees) do
    table.sort(t.talents, function(a, b)
      if (a.row or 0) ~= (b.row or 0) then return (a.row or 0) < (b.row or 0) end
      if (a.col or 0) ~= (b.col or 0) then return (a.col or 0) < (b.col or 0) end
      return tostring(a.name) < tostring(b.name)
    end)
  end
  return m
end

 
function HPI.TalentListLine(tree)
  local bits = {}
  for _, n in ipairs(tree.talents or {}) do
    if n.name and n.rank and n.rank > 0 then bits[#bits + 1] = n.name .. " " .. n.rank .. (n.max and ("/" .. n.max) or "") end
  end
  return tree.name .. (num(tree.points) and (" " .. tree.points) or "") .. ": " .. (bits[1] and table.concat(bits, ", ") or "-")
end


 
 
 
 
 
 
 
TV.GRID = { CELL = 28, STEP_X = 56, STEP_Y = 40, TOP = 36, COLS = 4, BOTTOM = 50 }

local function has(obj, name)
  local ok, v = pcall(function() return obj[name] end)
  return ok and type(v) == "function"
end

local function talentsOf(st)
  local p = st and st.p
  if type(p) == "table" and type(p.inspect) == "table" then return p.inspect.talents end
  if st and st.own then
    local okL, live = pcall(HPI.OwnTalents)
    if okL and type(live) == "table" then return live end
    if HPI.OwnRecord then
      local ok, r = pcall(HPI.OwnRecord)
      if ok and type(r) == "table" and type(r.inspect) == "table" and r.inspect.talents then return r.inspect.talents end
    end
  end
   
  local cur = st and st.cur
  local a, b, c = type(cur) == "table" and tostring(cur.tal or ""):match("^(%d+)/(%d+)/(%d+)$")
  if a then return { points = { tonumber(a), tonumber(b), tonumber(c) } } end
  return nil
end

local function ownClass()
  local _, c = HPI.Safe(UnitClass, "player")
  return HPI.Plain(c, "string")
end

 
 
function HPI.OwnTalents()
  local db = HPI.db
  local cls = ownClass()
  if HPI.ReadOwnTalents then
    local want = cls and HPI.TalentLayoutWanted and HPI.TalentLayoutWanted(db, cls) or false
    local ok, t, layout = pcall(HPI.ReadOwnTalents, want)
    if ok and type(t) == "table" then
      if layout and cls and HPI.TalentLayoutPut then HPI.TalentLayoutPut(db, cls, layout) end
      if type(db) == "table" then
        db.talentOwn = { class = cls, t = t.t, nodes = t.nodes, points = t.points, spent = t.spent }
      end
      return t
    end
  end
  local o = type(db) == "table" and db.talentOwn
  if type(o) == "table" and (not cls or o.class == cls) then return o end
  return nil
end

local function widgets(pnl)
  if rawget(pnl, "tv") then return pnl.tv end
  local w = { cells = {}, lists = {}, tree = nil }
  pnl.tv = w
  w.head = pnl:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  w.head:SetJustifyH("LEFT")
  w.head:SetPoint("TOPLEFT", pnl, "TOPLEFT", 10, -6)
  w.big = pnl:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  w.big:SetPoint("TOP", pnl, "TOP", 0, -120)
  w.note = pnl:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  w.note:SetPoint("BOTTOMLEFT", pnl, "BOTTOMLEFT", 10, 6)
  w.note:SetWidth(290)
  w.note:SetJustifyH("LEFT")
   
  w.treeHeads = {}
  for t = 1, 3 do
    local h = CreateFrame("Button", nil, pnl)
    h:SetSize(98, 20)
    h:SetPoint("TOPLEFT", pnl, "TOPLEFT", 6 + (t - 1) * 100, -6)
    h.bg = h:CreateTexture(nil, "BACKGROUND")
    h.bg:SetAllPoints(h)
    h.bg:SetColorTexture(0.13, 0.1, 0.045, 1)
    h.line = h:CreateTexture(nil, "ARTWORK")
    h.line:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 0); h.line:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, 0)
    h.line:SetHeight(2)
    h.line:SetColorTexture(1, 0.82, 0, 1)
    h.label = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h.label:SetPoint("CENTER", h, "CENTER", 0, 1)
    h.tree = t
    h:SetScript("OnClick", function(self)
      w.tree = self.tree
      if pnl.st then HPI.TalentPanelPaint(pnl, pnl.st) end
    end)
    if HPI.Hoverable then HPI.Hoverable(h, nil, nil, nil, { hint = false }) end
    w.treeHeads[t] = h
  end
   
  local c = CreateFrame("Button", nil, pnl)
  c:SetSize(118, 18)
  c:SetPoint("BOTTOMRIGHT", pnl, "BOTTOMRIGHT", -8, 24)
  c.box = c:CreateTexture(nil, "ARTWORK")
  c.box:SetSize(12, 12); c.box:SetPoint("LEFT", c, "LEFT", 0, 0)
  c.box:SetColorTexture(0.2, 0.2, 0.22, 1)
  c.tick = c:CreateTexture(nil, "OVERLAY")
  c.tick:SetSize(8, 8); c.tick:SetPoint("CENTER", c.box, "CENTER", 0, 0)
  c.tick:SetColorTexture(0.35, 0.75, 1, 1)
  c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  c.label:SetPoint("LEFT", c.box, "RIGHT", 5, 0)
  c.label:SetText("Compare with mine")
  c:SetScript("OnClick", function()
    w.compareOn = not w.compareOn
    if pnl.st then HPI.TalentPanelPaint(pnl, pnl.st) end
  end)
  if HPI.Hoverable then
    HPI.Hoverable(c, "Compare with mine", { "Marks the talents where your own rank differs." }, nil, { hint = false })
  end
  w.compare = c
  return w
end

 
 
local function nodeTip(cell)
  local n = rawget(cell, "node")
  local tip = GameTooltip
  if type(n) ~= "table" or not tip then return end
  pcall(function()
    tip:SetOwner(cell, "ANCHOR_RIGHT")
    local rank, max = n.rank or 0, n.max
    local shown = false
    if n.entry and has(tip, "SetTraitEntry") then shown = pcall(tip.SetTraitEntry, tip, n.entry, math.max(rank, 1)) end
    if not shown and n.spell and has(tip, "SetSpellByID") then shown = pcall(tip.SetSpellByID, tip, n.spell) end
    if not shown then
      tip:ClearLines()
      tip:AddLine(n.name or "Talent", 1, 1, 1)
    end
    local rk = "Their rank " .. rank .. "/" .. (max or "?")
    if rank == 0 then tip:AddLine(rk, 0.6, 0.6, 0.62)
    elseif max and rank >= max then tip:AddLine(rk, 1, 0.82, 0)
    else tip:AddLine(rk, 0.25, 1, 0.25) end
    local mine = rawget(cell, "mineRank")
    if mine then tip:AddLine("Your rank " .. mine .. "/" .. (max or "?"), 0.35, 0.75, 1) end
    local TI = C_TooltipInfo
    if rank > 0 and max and rank < max and n.entry and type(TI) == "table" and type(TI.GetTraitEntry) == "function" then
      local ok, data = pcall(TI.GetTraitEntry, n.entry, rank + 1)
      local lines = ok and type(data) == "table" and type(data.lines) == "table" and data.lines or nil
      if lines then
        tip:AddLine(" ")
        tip:AddLine("Next rank:", 1, 1, 1)
        for i = 2, #lines do
          local t = type(lines[i]) == "table" and HPI.Plain(lines[i].leftText, "string")
          if t and t ~= "" and not t:match("^Rank %d") then tip:AddLine(t, 1, 0.82, 0, true) end
        end
      end
    end
    tip:Show()
  end)
end

 
local function nodeLink(cell)
  local n = rawget(cell, "node")
  if type(n) ~= "table" or not n.spell then return end
  local link
  if C_Spell and type(C_Spell.GetSpellLink) == "function" then link = HPI.Plain(HPI.Safe(C_Spell.GetSpellLink, n.spell), "string") end
  if not link and type(GetSpellLink) == "function" then link = HPI.Plain(HPI.Safe(GetSpellLink, n.spell), "string") end
  if link and type(ChatEdit_InsertLink) == "function" then pcall(ChatEdit_InsertLink, link) end
end

local function cell(pnl, w, i)
  local c = w.cells[i]
  if c then return c end
  local G = TV.GRID
  c = CreateFrame("Button", nil, pnl)
  c:SetSize(G.CELL, G.CELL)
  c.edge = c:CreateTexture(nil, "BACKGROUND")
  c.edge:SetPoint("TOPLEFT", c, "TOPLEFT", -2, 2); c.edge:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 2, -2)
  c.icon = c:CreateTexture(nil, "ARTWORK")
  c.icon:SetAllPoints(c)
  c.rankBg = c:CreateTexture(nil, "OVERLAY")
  c.rankBg:SetSize(24, 11); c.rankBg:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 8, -4)
  c.rankBg:SetColorTexture(0, 0, 0, 0.85)
  c.rank = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  c.rank:SetPoint("CENTER", c.rankBg, "CENTER", 0, 0)
  c.mine = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  c.mine:SetPoint("TOPLEFT", c, "TOPLEFT", -4, 4)
  c.mine:SetTextColor(0.35, 0.75, 1)
  c:SetScript("OnEnter", nodeTip)
  c:SetScript("OnLeave", function() if GameTooltip then pcall(GameTooltip.Hide, GameTooltip) end end)
  if HPI.Hoverable then
    HPI.Hoverable(c, nil, nil, function() end, { shift = nodeLink, hint = false })
  else
    c:SetScript("OnClick", function(self)
      if HPI.Safe(IsShiftKeyDown) == true or HPI.Safe(IsModifiedClick, "CHATLINK") == true then nodeLink(self) end
    end)
  end
  w.cells[i] = c
  return c
end

local function rankHex(rank, max)
  if rank == 0 then return 0.55, 0.55, 0.58 end
  if max and rank >= max then return 1, 0.82, 0 end
  return 0.25, 1, 0.25
end

 
function HPI.TalentPanelPaint(pnl, st)
  local w = widgets(pnl)
  pnl.st = st
  local tal = talentsOf(st)
  local layout = HPI.TalentLayout and st and st.class and HPI.TalentLayout(HPI.db, st.class) or nil
  local m = HPI.TalentModel(tal, st and st.class, type(tal) == "table" and tal.nodes and HPI.TalentApi(tal.cfg) or nil, layout)
  pnl.model = m
  for _, c in ipairs(w.cells) do c.node = nil; c.mineRank = nil; c:Hide() end
  for _, l in ipairs(w.lists) do l:Hide() end
  for _, h in ipairs(w.treeHeads) do h:Hide() end
  w.big:Hide(); w.head:Hide(); w.compare:Hide()
  local names = m.names
  if m.points then
    w.head:SetText(names[1] .. " " .. m.points[1] .. "  /  " .. names[2] .. " " .. m.points[2] .. "  /  " .. names[3] ..
      " " .. m.points[3])
  else w.head:SetText("Talents") end
  w.head:SetTextColor(1, 0.82, 0)
  if w.key ~= (st and st.key) then w.key, w.tree, w.compareOn = st and st.key, nil, false end
  if m.mode == "tree" then
     
    local mineNodes, minePts
    local canCompare = st and not st.own and st.class ~= nil and st.class == ownClass() and m.full
    if canCompare then
      w.compare:Show()
      if w.compareOn then w.compare.tick:Show() else w.compare.tick:Hide() end
      if w.compareOn then
        local ok, o = pcall(HPI.OwnTalents)
        if ok and type(o) == "table" then mineNodes, minePts = o.nodes or {}, o.points end
      end
    end
     
    if not w.tree or not m.trees[w.tree] then
      local best, bp = 1, -1
      for t, tree in ipairs(m.trees) do if (tree.points or 0) > bp then best, bp = t, tree.points or 0 end end
      w.tree = best
    end
    for t, tree in ipairs(m.trees) do
      local h = w.treeHeads[t]
      local text = tree.name .. " " .. (tree.points or 0)
      if minePts and num(minePts[t]) then text = text .. " (you " .. minePts[t] .. ")" end
      h.label:SetText(text)
      local on = t == w.tree
      h.label:SetTextColor(on and 1 or 0.62, on and 0.82 or 0.62, on and 0 or 0.65)
      if on then h.line:Show() else h.line:Hide() end
      h:Show()
    end
    local G = TV.GRID
    local tree = m.trees[w.tree]
    local rows = math.max(tree.rows or 0, 1)
    for _, tl in ipairs(tree.talents) do if (tl.row or 1) > rows then rows = tl.row end end
    local stepY = rows > 1 and math.min(G.STEP_Y, math.floor((344 - G.TOP - G.BOTTOM - G.CELL) / (rows - 1))) or G.STEP_Y
    local x0 = math.floor((310 - (G.CELL + (G.COLS - 1) * G.STEP_X)) / 2)
    local n = 0
    for _, tl in ipairs(tree.talents) do
      n = n + 1
      local c = cell(pnl, w, n)
      c.node = tl
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", pnl, "TOPLEFT", x0 + ((tl.col or 1) - 1) * G.STEP_X, -G.TOP - ((tl.row or 1) - 1) * stepY)
      c.icon:SetTexture(tl.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      local learned = (tl.rank or 0) > 0
      pcall(c.icon.SetDesaturated, c.icon, not learned)
      rawset(c.icon, "desat", not learned)
      c.icon:SetAlpha(learned and 1 or 0.4)
      local r, g, b = rankHex(tl.rank or 0, tl.max)
      c.edge:SetColorTexture(learned and r or 0.25, learned and g or 0.25, learned and b or 0.27, 1)
      c.rank:SetText((tl.rank or 0) .. (tl.max and ("/" .. tl.max) or ""))
      c.rank:SetTextColor(r, g, b)
      local mine = mineNodes and (num(mineNodes[tl.id]) and mineNodes[tl.id] or 0) or nil
      if mine and mine ~= (tl.rank or 0) then
        c.mineRank = mine
        c.mine:SetText(tostring(mine)); c.mine:Show()
      else c.mine:SetText(""); c.mine:Hide() end
      c:Show()
    end
    if not m.full then
      w.note:SetText("Only their learned talents are known. Inspect them again to see the whole tree.")
    elseif w.compareOn and mineNodes then
      w.note:SetText("Blue numbers: your rank where it differs.")
    else
      w.note:SetText("Hover a talent to read it. Shift-click links it.")
    end
  elseif m.mode == "list" then
    w.head:Show()
    for i, tree in ipairs(m.trees) do
      local l = w.lists[i]
      if not l then
        l = pnl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l:SetJustifyH("LEFT"); l:SetJustifyV("TOP"); l:SetWidth(290)
        w.lists[i] = l
      end
      l:ClearAllPoints(); l:SetPoint("TOPLEFT", pnl, "TOPLEFT", 10, -TV.TOP - (i - 1) * 90)
      l:SetText(HPI.TalentListLine(tree)); l:Show()
    end
    w.note:SetText("Their talents by name. Inspect them again to see the trees.")
  elseif m.mode == "points" then
    w.head:Show()
    w.big:SetText(m.points[1] .. " / " .. m.points[2] .. " / " .. m.points[3]); w.big:Show()
    w.note:SetText("This look kept only the points per tree. Inspect them again to see each talent.")
  else
    w.head:Show()
    w.note:SetText("Talents show here after a look at this player.")
  end
  return m.mode
end
