











local ADDON, HPI = ...

HPI.SIM_ITEM, HPI.SIM_SET, HPI.HIT_CAP, HPI.HIT_PAST, HPI.HANDS_LOSS = {}, {}, {}, {}, {}
local W, D = HPI.WEIGHTS or {}, HPI.SIM_SPECS or {}

for key, d in pairs(D) do
  local class, spec = key:match("^(%u+):(.+)$")
  local row = class and W[class] and W[class][spec]
  if row and type(row.w) == "table" then
    local w = row.w
    for id, v in pairs(d.items or {}) do HPI.SIM_ITEM[id] = "#E" .. id; w["#E" .. id] = v end
    for e, v in pairs(d.ench or {}) do
      local st = HPI.ENCHANT_STATS
      if st then
        st[e] = st[e] or {}
        st[e]["#N" .. e] = 1
        w["#N" .. e] = v
      end
    end
    for k, v in pairs(d.sets or {}) do
      HPI.SIM_SET[tonumber(k:match("^%d+"))] = true
      w["#S" .. k] = v
    end
    if type(d.cap) == "number" then HPI.HIT_CAP[w], HPI.HIT_PAST[w] = d.cap, d.past end
    if type(d.hands) == "table" then HPI.HANDS_LOSS[w] = d.hands end
  end
end


local ITEMS = HPI.BiS and HPI.BiS.items
for id, r in pairs(HPI.SIM_NAMES or {}) do if ITEMS and not ITEMS[id] then ITEMS[id] = r end end

if HPI.BiS and HPI.BiS.specs and HPI.BiS.specs.DRUID and W.DRUID and W.DRUID.Bear then
  HPI.BiS.specs.DRUID.Bear = HPI.BiS.specs.DRUID.Bear or { slug = "druid/tank" }
end
