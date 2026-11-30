local Config = require("./Config")
local G = require("./GelMixer")
local C = require("./Creations")
local function check(c, m) if not c then error("FAIL: " .. m) end print("ok  " .. m) end
check(G.CleanAmounts({ Fluff = 2, Spark = 1 }, 5) ~= nil, "normal pour accepted")
check(G.CleanAmounts({ Fluff = 2, Spark = 1 }, 1) == nil, "3 units in 1s rejected (pour rate 1.2/s)")
check(G.CleanAmounts({ Fluff = 9 }, 20) == nil, "over beaker capacity rejected")
check(G.CleanAmounts({ Fluff = 5, Spark = 4 }, 20) == nil, "total over capacity rejected")
check(G.CleanAmounts({ Paint = 1 }, 5) == nil, "unknown bottle rejected")
check(G.CleanAmounts({ Fluff = -1, Spark = 2 }, 5) == nil, "negative rejected")
check(G.CleanAmounts({ Fluff = 0/0 }, 5) == nil, "NaN rejected")
check(G.CleanAmounts({}, 5) == nil, "empty beaker rejected")
check(G.CleanAmounts("lots", 5) == nil, "non-table rejected")
local clean = G.CleanAmounts({ Goo = 1, Frost = 1, White = 0 }, 5)
check(clean and clean.White == nil, "zero amounts dropped")
check(Config.GelScore(Config.MixGel(clean), Config.Palette[7]) > 99, "Goo+Frost scores ~100 on Mint")
-- Creations: locked colors rejected
local data = { log = { Blorp = {} }, parts = {}, colors = { ["1"] = true, ["3"] = true } }
local d = { body = "Blorp", parts = {}, primary = 1, secondary = 3, name = "A" }
check(C.Validate(d, data) ~= nil, "unlocked colors ok")
d.primary = 7
local r, e = C.Validate(d, data); check(r == nil, "locked color rejected: " .. tostring(e))
data.colors["7"] = true
check(C.Validate(d, data) ~= nil, "after unlocking Mint it's allowed")
print("all mixer tests passed")
