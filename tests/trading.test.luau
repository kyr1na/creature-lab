local T = require("./Trading")
local function mk(n, prefix, active)
  local d = { creatures = {}, ingredients = { Goo = 5, Spark = 0, Fluff = 2, Frost = 1 }, active = active or 0 }
  for i = 1, n do table.insert(d.creatures, { uid = prefix .. i, id = "Blorp", designerName = prefix .. "-designer" }) end
  return d
end
local function check(c, m) if not c then error("FAIL: " .. m) end print("ok  " .. m) end
local function offer(cs, ings) return { creatures = cs or {}, ingredients = ings or {} } end

-- basic swap: A gives a2 + 3 Goo, B gives b1
local A, B = mk(3, "a", 2), mk(2, "b", 1)
local ok, err = T.Execute(A, B, offer({ "a2" }, { Goo = 3 }), offer({ "b1" }), 20)
check(ok, "basic swap works " .. tostring(err))
check(#A.creatures == 3 and #B.creatures == 2, "counts right after 1-for-1")
check(A.creatures[3].uid == "b1" and B.creatures[2].uid == "a2", "creatures moved")
check(B.creatures[2].designerName == "a-designer", "designer credit travels with the creature")
check(A.ingredients.Goo == 2 and B.ingredients.Goo == 8, "ingredients moved")
check(A.creatures[A.active].uid == "b1", "A was following a2 (traded) -> now follows newest")
check(B.creatures[B.active].uid == "a2", "B was following b1 (traded) -> now follows newest")

-- follower kept if not traded
A, B = mk(3, "a", 1), mk(1, "b", 1)
ok = T.Execute(A, B, offer({ "a3" }), offer({}), 20)
check(ok and A.creatures[A.active].uid == "a1", "untraded follower stays the same")

-- empty trade
A, B = mk(1, "a"), mk(1, "b")
ok, err = T.Execute(A, B, offer(), offer(), 20); check(not ok, "empty trade rejected: " .. tostring(err))
-- creature no longer owned
ok, err = T.Execute(A, B, offer({ "zzz" }), offer(), 20); check(not ok and #A.creatures == 1, "missing creature rejected, nothing moved: " .. tostring(err))
-- duplicate uid in offer
ok, err = T.Execute(A, B, offer({ "a1", "a1" }), offer(), 20); check(not ok, "duplicate rejected: " .. tostring(err))
-- not enough ingredients
ok, err = T.Execute(A, B, offer({}, { Spark = 1 }), offer(), 20); check(not ok and A.ingredients.Spark == 0, "too few ingredients rejected: " .. tostring(err))
-- negative / fractional
ok = T.Execute(A, B, offer({}, { Goo = -2 }), offer(), 20); check(not ok, "negative ingredient rejected")
ok = T.Execute(A, B, offer({}, { Goo = 1.5 }), offer(), 20); check(not ok, "fractional ingredient rejected")
ok = T.Execute(A, B, offer({}, { Coins = 5 }), offer(), 20); check(not ok, "non-ingredient rejected")
-- storage full
A, B = mk(2, "a"), mk(20, "b")
ok, err = T.Execute(A, B, offer({ "a1" }), offer(), 20); check(not ok and #A.creatures == 2 and #B.creatures == 20, "storage full rejected, nothing moved: " .. tostring(err))
-- one-sided gift is allowed
A, B = mk(2, "a"), mk(0, "b")
ok = T.Execute(A, B, offer({ "a1", "a2" }), offer(), 20); check(ok and #A.creatures == 0 and A.active == 0 and B.active == 2, "gift works; giver with none follows nothing")
-- too many creatures
A, B = mk(8, "a"), mk(0, "b")
ok, err = T.Execute(A, B, offer({ "a1","a2","a3","a4","a5","a6","a7" }), offer(), 20); check(not ok, "more than max creatures rejected: " .. tostring(err))
print("all trade tests passed")
