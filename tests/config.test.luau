local Config = require("./Config")
local n = 0
for k, v in pairs(Config.Recipes) do n += 1 end
assert(n == 10, "expected 10 recipes, got " .. n)
-- every ingredient pair maps to exactly one creature
local ids = Config.IngredientOrder
local pairsCovered = 0
for i = 1, #ids do for j = i, #ids do
  local c = Config.CreatureForRecipe(ids[i], ids[j])
  if c then pairsCovered += 1 end
  assert(Config.CreatureForRecipe(ids[j], ids[i]) == c, "order matters?!")
end end
print("pairs with a creature:", pairsCovered, "of", #ids * (#ids + 1) / 2)
for _, s in ipairs({0, 49, 50, 84, 85, 100}) do print("score", s, "->", Config.GradeFor(s).id) end
print("sell Blorp", Config.SellValue("Blorp", false), "shiny Glacier", Config.SellValue("GlacierBlob", true))
for _, id in ipairs(Config.CreatureOrder) do assert(Config.Creatures[id], id) end
print("all good")
assert(#Config.CreatureOrder == 10)
