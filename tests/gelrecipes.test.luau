local Config = require("./Config")
local g = Config.GelMixer
assert(#Config.Palette == 14, "palette size " .. #Config.Palette)
local function rgb(c) return ("(%3d,%3d,%3d)"):format(math.floor(c.R*255+.5), math.floor(c.G*255+.5), math.floor(c.B*255+.5)) end
for i = 1, 14 do print(i, rgb(Config.Palette[i]), Config.PaletteNames[i]) end
-- exact recipe scores 100
for i, r in pairs(g.recipes) do
  local s = Config.GelScore(Config.MixGel(r.mix), Config.Palette[i])
  assert(math.abs(s - 100) < 1e-6, "recipe " .. i .. " not exact")
end
print("ok  every recipe matches its target exactly")
-- closest OTHER palette color to each target must score below unlock (targets are distinct)
for i = 7, 14 do
  local best, bestJ = -1, nil
  for j = 1, 14 do if j ~= i then local s = Config.GelScore(Config.Palette[j], Config.Palette[i]); if s > best then best, bestJ = s, j end end end
  print(("    %-9s nearest other color %-12s would score %5.1f"):format(Config.PaletteNames[i], Config.PaletteNames[bestJ], best))
end
-- how forgiving is the ratio? Coral = Fluff 2 : Spark 1
for _, f in ipairs({ 1.0, 1.5, 1.8, 2.0, 2.3, 3.0 }) do
  print(("    Coral with Fluff %.1f : Spark 1 -> score %5.1f"):format(f, Config.GelScore(Config.MixGel({ Fluff = f, Spark = 1 }), Config.Palette[10])))
end
print("ok  empty beaker scores", Config.GelScore(Config.MixGel({}), Config.Palette[7]))
local c = Config.GelCost(11); print("ok  Peach costs", c.Spark, "Spark", c.Fluff, "Fluff", c.White)
