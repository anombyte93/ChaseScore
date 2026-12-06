







local ADDON, HPI = ...

local function say(msg) if HPI.Print then HPI.Print(msg) end end
local function slashWord() return (HPI.BRAND_SLASH or "/cs") .. " spec" end



local ALIAS = { mm = "Marksmanship", sv = "Survival", bear = "Feral Combat", cat = "Feral Combat",
  boomkin = "Balance", moonkin = "Balance", resto = "Restoration", ele = "Elemental Combat", enh = "Enhancement",
  destro = "Destruction", demo = "Demonology", affli = "Affliction", disc = "Discipline", sub = "Subtlety",
  ret = "Retribution", prot = "Protection" }

local function treesOf(class)
  local row = HPI.Rubric and HPI.Rubric.classes and class and HPI.Rubric.classes[class]
  return row and row.tree_order or nil
end

local function squash(s) return (tostring(s or ""):lower():gsub("[^%a]", "")) end


function HPI.OwnSpecParse(class, word)
  local trees = treesOf(class)
  if not trees then return nil end
  local w = squash(word)
  if w == "" then return nil end
  local function inClass(s) for _, t in ipairs(trees) do if t == s then return t end end end
  if ALIAS[w] and inClass(ALIAS[w]) then return ALIAS[w] end
  local hit
  for _, t in ipairs(trees) do
    local full, first = squash(t), squash(t:match("^(%S+)"))
    local initials = squash(t:gsub("(%a)%a*", "%1"))
    if w == full or w == first or (#t:gsub("[^ ]", "") > 0 and w == initials) then return t end
    if #w >= 2 and full:sub(1, #w) == w then
      if hit and hit ~= t then return nil end
      hit = t
    end
  end
  return hit
end

local function ownClass()
  local _, c = HPI.Safe(UnitClass, "player")
  return HPI.Plain(c, "string")
end


function HPI.OwnSpecChosen(class)
  local db, key = HPI.db, HPI.OwnKey and HPI.OwnKey()
  local e = type(db) == "table" and type(db.ownSpec) == "table" and key and db.ownSpec[key]
  if type(e) ~= "table" or type(e.spec) ~= "string" then return nil end
  class = class or ownClass()
  if e.class ~= class then return nil end
  for _, t in ipairs(treesOf(class) or {}) do if t == e.spec then return t end end
  return nil
end


function HPI.OwnSpecWords()
  local ok, card = pcall(function() return HPI.OwnCard and HPI.OwnCard(true) end)
  card = ok and card or nil
  local spec = type(card) == "table" and card.spec or nil
  if not spec then return "not known yet (your character is not readable yet)" end
  if card.specSet then return spec .. " (set by you)" end
  local rec = HPI.OwnRecord and HPI.OwnRecord()
  local t = type(rec) == "table" and type(rec.inspect) == "table" and rec.inspect.talents
  local p = type(t) == "table" and type(t.points) == "table" and t.points
  if card.guessed then
    return spec .. " (guessed: your talents could not be read, so it is your class's first tree)"
  end
  if p and type(p[1]) == "number" then
    return spec .. " (from your talents " .. p[1] .. "/" .. p[2] .. "/" .. p[3] .. ": the most points)"
  end
  return spec .. " (from your talents)"
end

local function refresh()
  if HPI.OwnRefresh then pcall(HPI.OwnRefresh) end
  if HPI.RefreshCard then pcall(HPI.RefreshCard) end
end


function HPI.OwnSpecSlash(rest)
  rest = tostring(rest or ""):match("^%s*(.-)%s*$")
  local class = ownClass()
  local key = HPI.OwnKey and HPI.OwnKey()
  local trees = treesOf(class)
  if not (HPI.db and key and trees) then say("Your character is not readable yet; try again in a moment."); return end
  local list = table.concat(trees, ", ")
  if rest == "" then
    say("Your spec: " .. HPI.OwnSpecWords())
    say(slashWord() .. " <name> sets it (" .. list .. "); " .. slashWord() .. " auto reads it from your talents.")
    return
  end
  if rest:lower() == "auto" then
    if type(HPI.db.ownSpec) == "table" then HPI.db.ownSpec[key] = nil end
    refresh()
    say("Your spec: " .. HPI.OwnSpecWords())
    return
  end
  local spec = HPI.OwnSpecParse(class, rest)
  if not spec then
    say("Not a spec of your class: " .. rest .. ". Use " .. slashWord() .. " with one of: " .. list .. ", or auto.")
    return
  end
  if type(HPI.db.ownSpec) ~= "table" then HPI.db.ownSpec = {} end
  HPI.db.ownSpec[key] = { spec = spec, class = class, t = HPI.Now and HPI.Now() or nil }
  refresh()
  say("Your spec: " .. HPI.OwnSpecWords() .. ". Only your own score uses it; " .. slashWord() .. " auto undoes it.")
end

if HPI.SlashAdd then
  HPI.SlashAdd("spec", function(rest) HPI.OwnSpecSlash(rest) end,
    "/pi spec <name> | /pi spec auto - set your own spec for your own score, or read it from your talents again")
end
