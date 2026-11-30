-- SessionLock: pure rules for "only one server may own a player's save at a time".
-- PlayerData runs these inside DataStore UpdateAsync calls, so each read-check-write is atomic.
--
-- Saved record:
--   { format = "locked-save", data = <player data>, lock = { jobId = "<server id>", time = <os.time()> } | nil }
-- (`format` is its own field so it can't be confused with the player data's own `version` number.)
-- Saves from before locking existed were the player data itself; Normalize() wraps them.
--
-- Why this stops duplicates: a server may only write if it still holds the lock. If a newer server
-- takes over (e.g. the old one froze), the old server's later saves are refused, so it can never
-- write back creatures that were already traded away.

local SessionLock = {}

export type Lock = { jobId: string, time: number }
export type Record = { format: string, data: any, lock: Lock? }

local FORMAT = "locked-save"

-- Turns whatever is stored (nothing, an old save, or a record) into a record.
function SessionLock.Normalize(stored: any): Record
	if type(stored) ~= "table" then
		return { format = FORMAT, data = nil, lock = nil }
	end
	if stored.format == FORMAT then
		return stored
	end
	return { format = FORMAT, data = stored, lock = nil } -- an old save: the table IS the player data
end

-- Is someone else holding a live (recently refreshed) lock?
function SessionLock.HeldByOther(record: Record, jobId: string, now: number, timeout: number): boolean
	local lock = record.lock
	return lock ~= nil and lock.jobId ~= jobId and (now - lock.time) < timeout
end

-- Try to claim the save when a player joins.
-- Returns (recordToWrite or nil, outcome, data) where outcome is:
--   "acquired" - claimed it (data is the saved data, or nil for a new player)
--   "locked"   - another server holds a live lock; write nothing and try again later
-- force = true takes over a live lock (used on the last attempt, when the old server seems stuck).
function SessionLock.TryLock(stored: any, jobId: string, now: number, timeout: number, force: boolean?): (Record?, string, any)
	local record = SessionLock.Normalize(stored)
	if not force and SessionLock.HeldByOther(record, jobId, now, timeout) then
		return nil, "locked", nil
	end
	record.lock = { jobId = jobId, time = now }
	return record, "acquired", record.data
end

-- Try to save. Only the lock owner may write.
-- Returns (recordToWrite or nil, outcome) where outcome is:
--   "saved" - written (and the lock refreshed, or removed if release = true)
--   "lost"  - another server owns this save now; write nothing
function SessionLock.TrySave(stored: any, jobId: string, now: number, data: any, release: boolean?): (Record?, string)
	local record = SessionLock.Normalize(stored)
	if record.lock == nil or record.lock.jobId ~= jobId then
		return nil, "lost"
	end
	record.data = data
	record.lock = if release then nil else { jobId = jobId, time = now }
	return record, "saved"
end

return SessionLock
