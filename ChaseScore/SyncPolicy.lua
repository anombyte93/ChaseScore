
local ADDON, HPI = ...
local S = HPI.Sync
local PROV = { inspected = true, trusted = true, reported = true }

function S.BindSendBudget(budget, db, clock, epochNow)
  local epoch, now, times = epochNow(), clock(), {}
  local saved = type(db.sendBudget) == 'table' and db.sendBudget or { times = {} }
  local kept = {}
  for _, t in ipairs(type(saved.times) == 'table' and saved.times or {}) do
    if type(t) == 'number' and t == t and t <= epoch + 1 and epoch - t < 61 then
      kept[#kept + 1] = t

      times[#times + 1] = now - math.max(0, epoch - t) + 1
    end
    if #kept >= S.PER_MIN then break end
  end
  saved.times, db.sendBudget = kept, saved
  budget.times, budget.persist, budget.epochNow = times, saved, epochNow
end

function S.ProvenanceFlags(row)
  if not row.provenance then return row.self and 's' or '' end
  return 'p:' .. tostring(row.provenance) .. ':' .. tostring(row.hops or 0) .. ':' ..
    tostring(row.originProvenance or row.provenance)
end
function S.ReadProvenance(flags)
  local p, h, origin = flags:match('^p:(%a+):([012]):(%a+)$')
  if not p then p, h = flags:match('^p:(%a+):([012])$'); origin = p end
  h = tonumber(h)
  if not PROV[p] or not PROV[origin] or (p == 'reported' and h > 1) or (origin == 'reported' and p ~= 'reported') then return nil end
  return p, h, origin
end




function HPI.RankEligible(p)
  return type(p) ~= 'table' or (p.provenance ~= 'reported' and
    not (type(p.inspect) == 'table' and p.inspect.provenance == 'reported'))
end
function HPI.RankIdEligible(id)
  local db = HPI.db
  if not id or not db then return true end
  local p = db.players and db.players[id]
  if not p and HPI.KeyForGUID then local k = HPI.KeyForGUID(id); p = k and db.players[k] end
  return HPI.RankEligible(p)
end
function S.Trusted(db, sender)
  if not S.CleanText(sender, S.MAX_SENDER) then return false end
  if HPI.MyCharName and HPI.MyCharName(sender) then return true end
  local trust = db and db.settings and db.settings.hubTrusted
  local function exact(key)
    return sender:lower():gsub(' ', '-') == key:lower():gsub(' ', '-')
  end
  for k, v in pairs(type(trust) == 'table' and trust or {}) do
    local key = type(k) == 'number' and v or (v == true and k or nil)
    if type(key) == 'string' and S.ValidKey(key) and exact(key) then return true end
  end
  for _, key in ipairs(HPI.OwnKeys and HPI.OwnKeys() or {}) do
    if exact(key) then return true end
  end
  return false
end
function S.ApplyProvenance(db, row, sender)
  local serve = db and db.settings and db.settings.hubServe
  local serving = serve == true or serve == 'hub' or serve == 'node'


  if not row.hub and not row.provenance and not serving then return nil end
  if row.provenance and not PROV[row.provenance] then return false end
  if row.originProvenance and (not PROV[row.originProvenance] or
    (row.originProvenance == 'reported' and row.provenance ~= 'reported')) then return false end
  local hops = row.hops or 0
  if type(hops) ~= 'number' or hops < 0 or hops > 2 or hops ~= math.floor(hops) or
    (row.provenance == 'reported' and hops > 1) then return false end
  if row.provenance ~= 'reported' and S.Trusted(db, sender) then return 'trusted' end
  return 'reported'
end
function S.Protected(p)
  if type(p) ~= 'table' or type(p.inspect) ~= 'table' then return false end
  return p.provenance == 'inspected' or p.provenance == 'trusted' or
    p.inspect.provenance == 'inspected' or p.inspect.provenance == 'trusted' or
    p.provenance == nil
end
function S.SafeItem(rec)
  if type(rec) ~= 'table' then return false end
  if type(rec.id) ~= 'number' or rec.id < 1 or rec.id > 9999999 or rec.id ~= math.floor(rec.id) then return false end
  if type(rec.ilvl) == 'number' and (rec.ilvl ~= rec.ilvl or rec.ilvl < 0 or rec.ilvl > 400) then return false end
  if type(rec.q) == 'number' and (rec.q < 0 or rec.q > 7) then return false end
  for k, v in pairs(type(rec.st) == 'table' and rec.st or {}) do
    if type(k) ~= 'string' or #k > 80 or type(v) ~= 'number' or v ~= v or math.abs(v) > 10000 then return false end
  end
  return true
end
function S.RelayRow(key, p, gearCode)
  local r = S.RowOf(key, p, gearCode)
  if not r then return nil end
  r.provenance = p.provenance or (p.src == nil and 'inspected' or 'reported')
  r.hops = (p.hops or 0) + (p.src ~= nil and 1 or 0)
  r.originProvenance = p.originProvenance or r.provenance
  if r.hops > 2 or (r.provenance == 'reported' and r.hops > 1) then return nil end
  r.guild, r.seen = nil, nil
  return r
end
