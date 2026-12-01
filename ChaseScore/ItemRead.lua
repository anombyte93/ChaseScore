 
 
local ADDON, HPI = ...

 
function HPI.ParseLink(link)
  if type(link) ~= "string" then return nil end
  local body = link:match("item:([%-%d:]+)")
  if not body then return nil end
  local fields, i = {}, 0
  for f in (body .. ":"):gmatch("([^:]*):") do i = i + 1; fields[i] = f end
  local id = tonumber(fields[1])
  if not id or id <= 0 then return nil end
  local ench = tonumber(fields[2] or "") or 0
  if ench < 0 then ench = 0 end
  return { id = id, ench = ench }
end

 
 
local function statAmounts(stats)
  if type(stats) ~= "table" then return nil end
  local out, any = {}, false
  for k, v in pairs(stats) do
    local tok = type(k) == "string" and HPI.Rules.STAT_MAP[k]
    if tok and type(v) == "number" and v > 0 then out[tok] = math.max(out[tok] or 0, v); any = true end
  end
  return any and out or nil
end
function HPI.ItemRecord(link, slot, info)
  local p = HPI.ParseLink(link)
  if not p then return nil end
  info = info or {}
  local num = function(v) return type(v) == "number" and v or nil end
  local str = function(v) return type(v) == "string" and v ~= "" and v or nil end
  return { link = link, id = p.id, ench = p.ench, ilvl = num(info.ilvl), q = num(info.q), loc = str(info.loc),
    cls = num(info.cls), sub = num(info.sub), toks = HPI.Rules.StatTokens(info.stats), st = statAmounts(info.stats) }
end

 
function HPI.ReadItem(link, slot)
  if type(link) ~= "string" then return nil end
  local CI = C_Item or {}
  local getInfo = CI.GetItemInfo or GetItemInfo
  local getLevel = CI.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
  local getStats = CI.GetItemStats or GetItemStats
  local _, _, q, ilvl, _, _, _, _, loc, _, _, cls, sub = HPI.Safe(getInfo, link)
  local eff = HPI.Safe(getLevel, link)
  if type(eff) == "number" and eff > 0 then ilvl = eff end
  local stats = HPI.Safe(getStats, link)
  if type(stats) ~= "table" then stats = nil end
  local ok, rec = pcall(HPI.ItemRecord, link, slot, { q = q, ilvl = ilvl, loc = loc, cls = cls, sub = sub, stats = stats })
  if ok and rec then return rec end
   
  ok, rec = pcall(HPI.ItemRecord, link, slot, { q = q, ilvl = ilvl, loc = loc, cls = cls, sub = sub })
  return ok and rec or nil
end
