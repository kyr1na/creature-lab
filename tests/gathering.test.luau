local Config = require("./Config")
local G = require("./Gathering")
local cfg = Config.Gathering
local cases = { {0,false,0}, {39,false,0}, {40,false,1}, {84,false,1}, {85,false,2}, {100,false,2}, {39,true,0}, {50,true,3}, {90,true,6} }
for _, c in ipairs(cases) do
  local got = G.AmountFor(c[1], c[2])
  assert(got == c[3], ("score %d rare %s: want %d got %d"):format(c[1], tostring(c[2]), c[3], got))
  print(("ok  score %3d rare=%-5s -> %d"):format(c[1], tostring(c[2]), got))
end
for _, id in ipairs(Config.IngredientOrder) do assert(cfg.spots[id] and cfg[cfg.spots[id].game], id) end
print("ok  every ingredient has a spot + tuned micro-game")
