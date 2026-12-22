




local ADDON, HPI = ...

local GEAR, ITEMS = HPI.RAID_GEAR or {}, HPI.BiS and HPI.BiS.items or {}
for id, r in pairs(GEAR) do
  if not ITEMS[id] then ITEMS[id] = { n = r.n, il = r.il, q = r.q, st = r.st, dps = r.dps } end
  if r.ar and HPI.BIS_ARMOR and not HPI.BIS_ARMOR[id] then HPI.BIS_ARMOR[id] = r.ar end
end
for id, a in pairs(HPI.LIST_ARMOR or {}) do
  if HPI.BIS_ARMOR and not HPI.BIS_ARMOR[id] then HPI.BIS_ARMOR[id] = a end
end
HPI.EQUIP_EXPERTISE = HPI.EQUIP_EXPERTISE or {}
for id, rating in pairs(HPI.RAID_EXPERTISE or {}) do
  if not HPI.EQUIP_EXPERTISE[id] then HPI.EQUIP_EXPERTISE[id] = rating / (HPI.EXPERTISE_RATING_PER_PCT or 10) end
end

local bySlot
function HPI.RaidIdsFor(class, slotName)
  if not bySlot then
    bySlot = {}
    for id, r in pairs(GEAR) do
      for _, s in ipairs(r.s) do bySlot[s] = bySlot[s] or {}; bySlot[s][#bySlot[s] + 1] = id end
    end
    for _, l in pairs(bySlot) do table.sort(l) end
  end
  local out = {}
  for _, id in ipairs(bySlot[slotName] or {}) do
    local c = GEAR[id].c
    if not c or (type(class) == "string" and c:find(" " .. class .. " ", 1, true)) then out[#out + 1] = id end
  end
  return out
end

function HPI.RaidItemFrom(id)
  local r = GEAR[id]
  local b = r and r.b and HPI.RAID_BOSSES and HPI.RAID_BOSSES[r.b]
  if not b then return nil end
  if b[1] == "" then return "Drops in " .. b[2] end
  if b[1] == "*" then return "Raid tier set, from a Corrupted token" end
  return "Drops from " .. (b[1] == "Trash" and "trash" or b[1]) .. " in " .. b[2]
end

if not HPI.NotInGame then
  local OFF = { item = { [22385] = true }, enchant = { [2717] = true } }
  function HPI.NotInGame(kind, id) return OFF[kind] ~= nil and OFF[kind][tonumber(id) or 0] == true end
end
