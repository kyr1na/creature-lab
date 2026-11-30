local L = require("./SessionLock")
local function check(c, m) if not c then error("FAIL: " .. m) end print("ok  " .. m) end
local T = 600

-- new player
local rec, out, data = L.TryLock(nil, "A", 1000, T)
check(out == "acquired" and data == nil and rec.lock.jobId == "A", "new player: server A claims an empty save")

-- old (pre-locking) save gets wrapped, data kept
local old = { version = 1, coins = 77 }
rec, out, data = L.TryLock(old, "A", 1000, T)
check(out == "acquired" and data.coins == 77 and rec.format == "locked-save", "old save wrapped, data kept")

-- player data's own version field is not confused with the record format
rec, out, data = L.TryLock({ version = 2, coins = 5 }, "A", 1000, T)
check(data and data.coins == 5, "player data with version=2 still treated as an old save")

-- another server holds a fresh lock
local held = { format = "locked-save", data = { coins = 10 }, lock = { jobId = "A", time = 1000 } }
rec, out = L.TryLock(held, "B", 1100, T)
check(rec == nil and out == "locked", "B must wait while A's lock is fresh")

-- stale lock (crashed server) can be taken
rec, out, data = L.TryLock(held, "B", 1000 + T + 1, T)
check(out == "acquired" and rec.lock.jobId == "B" and data.coins == 10, "B takes over a stale lock")

-- forced takeover on the last attempt
held = { format = "locked-save", data = { coins = 10 }, lock = { jobId = "A", time = 1000 } }
rec, out = L.TryLock(held, "B", 1010, T, true)
check(out == "acquired" and rec.lock.jobId == "B", "forced takeover of a live lock")

-- same server re-claiming (e.g. rejoin same server, or Studio where JobId is always the same) is fine
held = { format = "locked-save", data = {}, lock = { jobId = "A", time = 1000 } }
rec, out = L.TryLock(held, "A", 1010, T)
check(out == "acquired", "same server can re-claim its own lock")

-- saving: owner can save, lock refreshed
held = { format = "locked-save", data = { coins = 1 }, lock = { jobId = "A", time = 1000 } }
rec, out = L.TrySave(held, "A", 1120, { coins = 2 })
check(out == "saved" and rec.data.coins == 2 and rec.lock.time == 1120, "owner saves and refreshes lock")

-- release removes the lock
rec, out = L.TrySave(held, "A", 1200, { coins = 3 }, true)
check(out == "saved" and rec.lock == nil and rec.data.coins == 3, "release saves and removes the lock")

-- THE DUPE CASE: B took over; A (old/frozen server) tries to save stale data with a creature it traded away
held = { format = "locked-save", data = { creatures = { "traded-away" } }, lock = { jobId = "B", time = 2000 } }
rec, out = L.TrySave(held, "A", 2001, { creatures = { "traded-away", "dupe" } })
check(rec == nil and out == "lost", "old server can't overwrite after takeover (no dupes)")

-- after B released, A still can't write
held = { format = "locked-save", data = {}, lock = nil }
rec, out = L.TrySave(held, "A", 3000, { coins = 999 })
check(rec == nil and out == "lost", "no lock = no writes from a server that doesn't own it")

-- saving with nothing stored at all
rec, out = L.TrySave(nil, "A", 3000, { coins = 1 })
check(out == "lost", "can't save without having claimed first")
print("all session lock tests passed")
