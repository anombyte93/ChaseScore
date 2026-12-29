








local ADDON, HPI = ...

local ST = { given = 0, waiting = 0 }
HPI.ScoredState = ST


function HPI.ScoreWaits(p)
  local c = type(p) == "table" and p.pts
  if type(c) ~= "table" or type(p.inspect) ~= "table" or c.t ~= p.inspect.t then return false end
  return c.wv ~= HPI.WEIGHTS_VERSION or c.v ~= HPI.CARD_V or c.ev ~= HPI.ENCHANT_DATA_VERSION
end

function HPI.ScoredApply(db)
  local feed = rawget(_G, "ChaseScoreScored")
  ChaseScoreScored = nil
  ST.given = 0
  if type(feed) ~= "table" or type(db) ~= "table" or type(db.players) ~= "table" then return 0 end
  local ench = HPI.EnchantCounted()
  for _, part in ipairs(feed) do
    local cards = {}
    if type(part) == "function" and pcall(part, cards) then
      for id, card in pairs(cards) do
        local key = type(id) == "string" and id:match("^(.+)|%d+$")
        local p = key and db.players[key]
        if type(p) == "table" and type(card) == "table" and not card.partial and HPI.CardFresh(card, p, ench) then
          local old = p.pts
          local keep = HPI.CardFresh(old, p, ench) and not old.partial
          local bear = p.class == "DRUID" and card.spec == "Bear"
          if not keep and (bear or not (type(old) == "table" and old.spec ~= card.spec)) then
            p.pts = card; ST.given = ST.given + 1
            if p.class == "DRUID" then p.bear = bear or nil end
          end
        end
      end
    end
  end
  return ST.given
end

local init = HPI.InitDB
if type(init) == "function" then
  function HPI.InitDB(...)
    local r = init(...)
    pcall(HPI.ScoredApply, HPI.db)
    return r
  end
end
