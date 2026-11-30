local Config = require("./Config")
local C = require("./Creations")
local function check(cond, msg) if not cond then error("FAIL: " .. msg) end print("ok  " .. msg) end

local allColors = {}
for i = 1, #Config.Palette do allColors[tostring(i)] = true end
local data = { colors = allColors, log = { Blorp = {}, Zaplet = {} }, parts = { ["Goo:Eyes"] = { Normal = true }, ["Fluff:Top"] = { Normal = true }, ["Spark:Tail"] = { Shiny = true }, ["Frost:Legs"] = { Mutated = true } } }
local base = { body = "Blorp", parts = {}, primary = 1, secondary = 3, name = "  Sir Wobbles  " }

local clean, err = C.Validate(base, data)
check(clean ~= nil, "plain design validates")
check(clean.name == "Sir Wobbles", "name trimmed -> '" .. tostring(clean and clean.name) .. "'")
check(C.Stability(clean) == 100, "no parts = 100 stability")

local d = { body = "Blorp", parts = { Eyes = { style = "Goo", variant = "Normal", size = 2 } }, primary = 1, secondary = 3, name = "A" }
check(C.Validate(d, data) ~= nil, "owned part ok")
check(C.Stability(d) == 92, "1 on-style part = 92 (got " .. C.Stability(d) .. ")")

d.parts.Top = { style = "Fluff", variant = "Normal", size = 3 }
check(C.Stability(d) == 100 - 8 - 8 - 10 - 4, "off-style L part (got " .. C.Stability(d) .. ")")

local bad = { body = "Blorp", parts = { Eyes = { style = "Spark", variant = "Normal", size = 2 } }, primary = 1, secondary = 3, name = "A" }
local r, e = C.Validate(bad, data); check(r == nil, "unowned part rejected: " .. tostring(e))
bad = { body = "Puffkin", parts = {}, primary = 1, secondary = 3, name = "A" }
r, e = C.Validate(bad, data); check(r == nil, "undiscovered body rejected: " .. tostring(e))
bad = { body = "Blorp", parts = {}, primary = 99, secondary = 3, name = "A" }
r, e = C.Validate(bad, data); check(r == nil, "bad color rejected: " .. tostring(e))
bad = { body = "Blorp", parts = {}, primary = 1, secondary = 3, name = string.rep("x", 25) }
r, e = C.Validate(bad, data); check(r == nil, "long name rejected: " .. tostring(e))
bad = { body = "Blorp", parts = {}, primary = 1, secondary = 3, name = "   " }
r, e = C.Validate(bad, data); check(r == nil, "blank name rejected: " .. tostring(e))
bad = { body = "Blorp", parts = { Eyes = { style = "Goo", variant = "Normal", size = 7 } }, primary = 1, secondary = 3, name = "A" }
r, e = C.Validate(bad, data); check(r == nil, "bad size rejected: " .. tostring(e))
bad = { body = "Blorp", parts = { Wings = { style = "Goo", variant = "Normal", size = 2 } }, primary = 1, secondary = 3, name = "A" }
r, e = C.Validate(bad, data); check(r ~= nil and r.parts.Wings == nil, "unknown slot dropped")

-- worst case: 5 parts, all off-style, large, mutated
local worst = { body = "Blorp", parts = {} , primary = 1, secondary = 1, name = "W"}
for _, slot in ipairs(Config.PartSlots) do worst.parts[slot] = { style = "Frost", variant = "Mutated", size = 3 } end
check(C.Stability(worst) == Config.Assembly.stabilityMin, "stability floors at min (" .. C.Stability(worst) .. ")")
print("zone scale at 15 / 100:", C.ZoneScale(15), C.ZoneScale(100))
-- every slot/style has a name
for _, st in ipairs(Config.IngredientOrder) do for _, sl in ipairs(Config.PartSlots) do assert(Config.PartNames[st][sl], st..sl) end end
check(true, "all 20 parts named")
print(Config.PartName("Spark", "Top", "Shiny"))
