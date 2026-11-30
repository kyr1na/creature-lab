-- GelMixer (server): unlock palette colors by matching them at the Bio-Gel Mixer.
--
-- Flow:
--   1. StartMix(paletteIndex)  -> checks the color is locked + takes the recipe's ingredients,
--      opens a session
--   2. Client plays the pour mini-game
--   3. FinishMix(sessionId, amounts) -> the SERVER mixes the color from the amounts poured and
--      scores it (the client never sends a score). Amounts are checked against how much could
--      physically be poured in the time taken.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local GelMixer = {}
local cfg = Config.GelMixer
local sessions: { [Player]: any } = {}
local playerData = nil

-- Checks and cleans the poured amounts. Returns nil if they're impossible. (Pure: tested.)
function GelMixer.CleanAmounts(amounts: any, elapsed: number): { [string]: number }?
	if typeof(amounts) ~= "table" then
		return nil
	end
	local clean, total = {}, 0
	for id, units in pairs(amounts) do
		if typeof(id) ~= "string" or not cfg.bottles[id] then
			return nil
		end
		if typeof(units) ~= "number" or units ~= units or units < 0 or units > cfg.maxUnits then
			return nil -- (units ~= units catches NaN)
		end
		if units > 0 then
			clean[id] = units
			total += units
		end
	end
	if total <= 0 or total > cfg.maxUnits + 0.01 then
		return nil
	end
	-- can't pour faster than the bottles allow (small allowance for network timing)
	if total > cfg.pourRate * elapsed + 0.5 then
		return nil
	end
	return clean
end

-- deps: { PlayerData, pushState, StartMix, FinishMix }
function GelMixer.Init(deps)
	playerData = deps.PlayerData

	deps.StartMix.OnServerInvoke = function(player, index)
		local data = deps.PlayerData.Get(player)
		local recipe = typeof(index) == "number" and cfg.recipes[index]
		if not (data and recipe) then
			return false, "Unknown color."
		end
		if data.colors[tostring(index)] then
			return false, "You already have " .. recipe.name .. "!"
		end
		local cost = Config.GelCost(index)
		for id, n in pairs(cost) do
			if (data.ingredients[id] or 0) < n then
				return false, "You need " .. n .. " " .. Config.Ingredients[id].name .. " for this mix."
			end
		end
		-- refund an unfinished mix before starting a new one
		local old = sessions[player]
		if old then
			for id, n in pairs(old.cost) do
				data.ingredients[id] += n
			end
		end
		for id, n in pairs(cost) do
			data.ingredients[id] -= n
		end
		local id = HttpService:GenerateGUID(false)
		sessions[player] = { id = id, index = index, cost = cost, started = os.clock() }
		deps.pushState(player)
		return true, id
	end

	deps.FinishMix.OnServerInvoke = function(player, sessionId, amounts)
		local session = sessions[player]
		local data = deps.PlayerData.Get(player)
		if not (session and data and session.id == sessionId) then
			return nil
		end
		sessions[player] = nil
		if amounts == "cancel" then
			for id, n in pairs(session.cost) do
				data.ingredients[id] += n -- backed out before pouring: give the gels back
			end
			deps.pushState(player)
			return nil
		end
		local elapsed = os.clock() - session.started
		if elapsed < cfg.minSeconds then
			return nil
		end
		local clean = GelMixer.CleanAmounts(amounts, elapsed)
		local target = Config.Palette[session.index]
		local score = if clean then math.floor(Config.GelScore(Config.MixGel(clean), target) + 0.5) else 0
		local unlocked = score >= cfg.unlockScore
		local perfect = score >= cfg.perfectScore
		local coins = 0
		if unlocked then
			data.colors[tostring(session.index)] = true
			if perfect then
				coins = cfg.perfectCoins
				data.coins += coins
			end
		end
		deps.pushState(player)
		return { score = score, unlocked = unlocked, perfect = perfect, coins = coins, index = session.index }
	end
end

-- Leaving mid-mix gives the gels back (called before the player's data is saved)
function GelMixer.PlayerRemoving(player: Player)
	local session = sessions[player]
	sessions[player] = nil
	local data = session and playerData and playerData.Get(player)
	if data then
		for id, n in pairs(session.cost) do
			data.ingredients[id] += n
		end
	end
end

return GelMixer
