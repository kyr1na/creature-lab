-- PlayerData: loads, holds and saves each player's progress.
-- If DataStores aren't available (e.g. "Enable Studio Access to API Services" is off),
-- the game still runs with fresh data each time and prints a warning.
--
-- Session locking: only one server may own a player's save at a time (see SessionLock.luau).
--   * Joining: claim the save with UpdateAsync. If another server still has it (the player just
--     came from there), wait for it to save and let go; on the last try, take over a stuck claim.
--   * Saving: only written if this server still owns the claim; each save refreshes it.
--   * Leaving / shutdown: final save releases the claim.
--   * If another server took over, this server's saves are refused and the player is asked to rejoin.
--     That's what makes it impossible to duplicate traded creatures by being in two servers.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local SessionLock = require(script.Parent:WaitForChild("SessionLock"))

-- This server's id (JobId is empty in Studio, so use a fixed name there)
local JOB_ID = if game.JobId ~= "" then game.JobId else "studio"
local saving = Config.Saving

local PlayerData = {}

-- Every stored creature gets a permanent id, so trades can point at exactly one creature
-- even if the list is re-ordered.
function PlayerData.NewUid(): string
	return HttpService:GenerateGUID(false)
end

local STORE_NAME = "CreatureLab_v1"
local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[CreatureLab] DataStore unavailable, progress will not save:", result)
	end
end

local cache: { [Player]: any } = {}
local canSave: { [Player]: boolean } = {}

local function defaultData()
	local ingredients = {}
	for id, count in pairs(Config.StartingIngredients) do
		ingredients[id] = count
	end
	return {
		version = 1,
		coins = Config.StartingCoins,
		ingredients = ingredients,
		log = {}, -- [creatureId] = { found = true, shiny = bool, quirk = bool, made = number }
		creatures = {}, -- array of species { id, shiny, quirk } or creations { design, quirk, designerId, designerName }
		parts = {}, -- [partKey "Style:Slot"] = { Normal = true, Mutated = true, Shiny = true }
		colors = {}, -- [tostring(paletteIndex)] = true (string keys: DataStores dislike sparse number keys)
		active = 0, -- index into creatures of the one following you (0 = none)
	}
end

-- Fill in anything missing (e.g. a new ingredient added in an update)
local function reconcile(data)
	local fresh = defaultData()
	for key, value in pairs(fresh) do
		if data[key] == nil then
			data[key] = value
		end
	end
	for id in pairs(Config.Ingredients) do
		if data.ingredients[id] == nil then
			data.ingredients[id] = 0
		end
	end
	for _, entry in ipairs(data.creatures) do
		entry.uid = entry.uid or PlayerData.NewUid() -- creatures saved before trading existed
	end
	for _, index in ipairs(Config.StarterColors) do
		data.colors[tostring(index)] = true
	end
	-- everyone gets the starter parts (also covers players from before the Assembly Bay)
	for _, key in ipairs(Config.StarterParts) do
		data.parts[key] = data.parts[key] or {}
		data.parts[key].Normal = true
	end
	return data
end

local function key(player: Player): string
	return "player_" .. player.UserId
end

-- Loads the player's data and claims their save for this server.
-- Returns nil if the player was kicked because their data couldn't be loaded safely.
function PlayerData.Load(player: Player)
	local data = nil
	canSave[player] = false
	if store then
		local loaded = false
		for attempt = 1, saving.lockAttempts do
			if not player.Parent then
				return nil -- left while we were waiting
			end
			local force = attempt == saving.lockAttempts
			local outcome, saved = nil, nil
			local ok, err = pcall(function()
				store:UpdateAsync(key(player), function(stored)
					local record, result, d = SessionLock.TryLock(stored, JOB_ID, os.time(), saving.lockTimeout, force)
					outcome, saved = result, d
					return record -- nil = don't write anything
				end)
			end)
			if ok and outcome == "acquired" then
				data = saved
				loaded = true
				canSave[player] = true
				if force then
					warn("[CreatureLab] Took over a stuck save claim for", player.Name)
				end
				break
			elseif ok then
				-- another server still has it (the player probably just came from there)
				task.wait(saving.lockRetrySeconds)
			else
				warn("[CreatureLab] Could not load data for", player.Name, err)
				task.wait(attempt * 2)
			end
		end
		if not loaded then
			if RunService:IsStudio() then
				warn("[CreatureLab] Playing without saving (DataStore not reachable from Studio).")
			elseif player.Parent then
				-- never play on blank data that could later overwrite their real save
				player:Kick("We couldn't load your lab right now. Please rejoin in a minute!")
				return nil
			end
		end
	end
	data = reconcile(data or defaultData())
	cache[player] = data
	return data
end

function PlayerData.Get(player: Player)
	return cache[player]
end

-- Saves the player's data if this server still owns their save.
-- release = true also gives up the claim (when they leave or the server shuts down).
function PlayerData.Save(player: Player, release: boolean?)
	local data = cache[player]
	if not (data and store and canSave[player]) then
		return
	end
	local outcome = nil
	local ok, err = pcall(function()
		store:UpdateAsync(key(player), function(stored)
			local record, result = SessionLock.TrySave(stored, JOB_ID, os.time(), data, release)
			outcome = result
			return record -- nil = don't write anything
		end)
	end)
	if not ok then
		warn("[CreatureLab] Save failed for", player.Name, err)
		return
	end
	if outcome == "lost" then
		-- another server owns this save now: stop saving here so nothing can be duplicated
		canSave[player] = false
		warn("[CreatureLab] Save claim lost for", player.Name, "- not saving from this server")
		if player.Parent then
			player:Kick("Your lab was opened in another server. Please rejoin!")
		end
	elseif release then
		canSave[player] = false
	end
end

function PlayerData.Release(player: Player)
	PlayerData.Save(player, true)
	cache[player] = nil
	canSave[player] = nil
end

function PlayerData.CountDiscovered(data): number
	local n = 0
	for _ in pairs(data.log) do
		n += 1
	end
	return n
end

-- What the client is allowed to see
function PlayerData.Snapshot(player: Player)
	local data = cache[player]
	if not data then
		return nil
	end
	return {
		coins = data.coins,
		ingredients = data.ingredients,
		log = data.log,
		creatures = data.creatures,
		active = data.active,
		parts = data.parts,
		colors = data.colors,
		maxStorage = Config.MaxStorage,
	}
end

return PlayerData
