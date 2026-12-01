-- Public-only current-character protection, without private interaction history or alt lists.
local ADDON, HPI = ...
function HPI.InteractIsMine(name)
  name = HPI.Plain(name, "string")
  local first, second = HPI.Safe(UnitName, "player")
  first, second = HPI.Plain(first, "string"), HPI.Plain(second, "string")
  if not first or first == "" or type(HPI.NameParts) ~= "function" then
    error("current character unavailable")
  end
  local own = HPI.NameParts(first, second)
  if type(own) ~= "string" or own == "" then error("current character unavailable") end
  if not name or name == "" then error("candidate identity unavailable") end
  local a, b = name:match("^([^%- ]+)[%- ](.+)$")
  local key = HPI.NameParts(a or name, b)
  if type(key) ~= "string" then error("candidate identity unavailable") end
  return key:lower() == own:lower()
end
