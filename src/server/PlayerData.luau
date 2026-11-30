-- PlayerData: loads, holds and saves each player's progress.
-- If DataStores aren't available (e.g. "Enable Studio Access to API Services" is off),
-- the game still runs with fresh data each time and prints a warning.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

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

function PlayerData.Load(player: Player)
	local data = nil
	canSave[player] = false
	if store then
		local ok, result = pcall(function()
			return store:GetAsync(key(player))
		end)
		if ok then
			data = result
			canSave[player] = true
		else
			warn("[CreatureLab] Could not load data for", player.Name, result)
		end
	end
	data = reconcile(data or defaultData())
	cache[player] = data
	return data
end

function PlayerData.Get(player: Player)
	return cache[player]
end

function PlayerData.Save(player: Player)
	local data = cache[player]
	if not (data and store and canSave[player]) then
		return
	end
	local ok, err = pcall(function()
		store:SetAsync(key(player), data)
	end)
	if not ok then
		warn("[CreatureLab] Save failed for", player.Name, err)
	end
end

function PlayerData.Release(player: Player)
	PlayerData.Save(player)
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
