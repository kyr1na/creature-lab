-- Trading: swap creatures and ingredients between two players.
--
-- Safety rules (anti-scam):
--   * Items are referenced by permanent creature uid, never by list position.
--   * ANY change to either offer un-accepts BOTH players.
--   * After both accept there's a short countdown; any change during it cancels it.
--   * The server re-checks everything at the moment of the swap, then saves both players.
--   * No coins: only creatures and ingredients can be traded.
--   * Creations keep their "Designed by" credit forever.
--
-- Flow:
--   RequestTrade(targetUserId) -> target gets a request card
--   RespondTrade(fromUserId, accept) -> both get TradeEvent("Open"), then "Update" views
--   TradeAction(tradeId, action, ...) -> AddCreature / RemoveCreature / SetIngredient / Accept / Cancel
--   both accept -> countdown -> Execute -> TradeEvent("Closed", "Trade complete!")

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Trading = {}
local cfg = Config.Trading

---------------------------------------------------------------------------
-- Pure trade logic (no Roblox objects: easy to test)
-- offer = { creatures = { uid, ... }, ingredients = { Goo = 2, ... } }
---------------------------------------------------------------------------
local function findIndex(data, uid: string): number?
	for i, entry in ipairs(data.creatures) do
		if entry.uid == uid then
			return i
		end
	end
	return nil
end

local function offerIsEmpty(offer): boolean
	if #offer.creatures > 0 then
		return false
	end
	for _, n in pairs(offer.ingredients) do
		if n > 0 then
			return false
		end
	end
	return true
end

-- Checks one side can actually give what it offers.
local function checkOffer(data, offer): (boolean, string?)
	if #offer.creatures > cfg.maxCreatures then
		return false, "Too many creatures in one trade."
	end
	local seen = {}
	for _, uid in ipairs(offer.creatures) do
		if seen[uid] or not findIndex(data, uid) then
			return false, "A creature in the trade is no longer available."
		end
		seen[uid] = true
	end
	for id, n in pairs(offer.ingredients) do
		if not Config.Ingredients[id] or n < 0 or n % 1 ~= 0 or n > cfg.maxIngredient then
			return false, "Invalid ingredient amount."
		end
		if (data.ingredients[id] or 0) < n then
			return false, "Not enough " .. Config.Ingredients[id].name .. " anymore."
		end
	end
	return true, nil
end

-- Swaps the offers between dataA and dataB. Either everything moves or nothing does.
function Trading.Execute(dataA, dataB, offerA, offerB, maxStorage: number): (boolean, string?)
	if offerIsEmpty(offerA) and offerIsEmpty(offerB) then
		return false, "There's nothing in the trade."
	end
	local okA, errA = checkOffer(dataA, offerA)
	if not okA then
		return false, errA
	end
	local okB, errB = checkOffer(dataB, offerB)
	if not okB then
		return false, errB
	end
	if #dataA.creatures - #offerA.creatures + #offerB.creatures > maxStorage then
		return false, "Not enough creature storage on one side."
	end
	if #dataB.creatures - #offerB.creatures + #offerA.creatures > maxStorage then
		return false, "Not enough creature storage on one side."
	end

	-- remember who was following each player, by uid
	local activeA = dataA.creatures[dataA.active] and dataA.creatures[dataA.active].uid
	local activeB = dataB.creatures[dataB.active] and dataB.creatures[dataB.active].uid

	local function take(data, offer)
		local taken = {}
		for _, uid in ipairs(offer.creatures) do
			local index = findIndex(data, uid) :: number
			table.insert(taken, table.remove(data.creatures, index))
		end
		for id, n in pairs(offer.ingredients) do
			data.ingredients[id] -= n
		end
		return taken
	end
	local fromA = take(dataA, offerA)
	local fromB = take(dataB, offerB)

	for _, entry in ipairs(fromA) do
		table.insert(dataB.creatures, entry)
	end
	for _, entry in ipairs(fromB) do
		table.insert(dataA.creatures, entry)
	end
	for id, n in pairs(offerA.ingredients) do
		dataB.ingredients[id] = (dataB.ingredients[id] or 0) + n
	end
	for id, n in pairs(offerB.ingredients) do
		dataA.ingredients[id] = (dataA.ingredients[id] or 0) + n
	end

	-- keep the same follower if they still have it, otherwise follow the newest creature
	local function fixActive(data, uid)
		data.active = (uid and findIndex(data, uid)) or #data.creatures
	end
	fixActive(dataA, activeA)
	fixActive(dataB, activeB)
	return true, nil
end

---------------------------------------------------------------------------
-- Live trades
---------------------------------------------------------------------------
-- deps: { PlayerData, pushState, spawnFollower, postToBoard, Announce,
--         RequestTrade, RespondTrade, TradeAction, TradeEvent }
function Trading.Init(deps)
	local trades: { [string]: any } = {}
	local playerTrade: { [Player]: any } = {}
	local pending: { [Player]: { from: Player, expires: number } } = {} -- target -> request
	local lastRequest: { [Player]: number } = {}

	local function newOffer()
		return { creatures = {}, ingredients = {} }
	end

	local function other(trade, player: Player): Player
		return if trade.a == player then trade.b else trade.a
	end

	-- What a player sees: full creature entries so the client can draw them
	local function viewOffer(player: Player, offer)
		local data = deps.PlayerData.Get(player)
		local creatures = {}
		for _, uid in ipairs(offer.creatures) do
			local index = data and findIndex(data, uid)
			if index then
				table.insert(creatures, data.creatures[index])
			end
		end
		return { creatures = creatures, ingredients = offer.ingredients }
	end

	local function broadcast(trade, notice: string?)
		for _, p in ipairs({ trade.a, trade.b }) do
			local o = other(trade, p)
			deps.TradeEvent:FireClient(p, "Update", {
				id = trade.id,
				otherName = o.DisplayName,
				you = viewOffer(p, trade.offers[p]),
				them = viewOffer(o, trade.offers[o]),
				youAccepted = trade.accepted[p],
				themAccepted = trade.accepted[o],
				countdown = if trade.countdown then cfg.countdownSeconds else nil,
				notice = notice,
			})
		end
	end

	local function close(trade, reason: string)
		if trades[trade.id] ~= trade then
			return
		end
		trades[trade.id] = nil
		trade.countdown = nil
		for _, p in ipairs({ trade.a, trade.b }) do
			if playerTrade[p] == trade then
				playerTrade[p] = nil
			end
			if p.Parent then
				deps.TradeEvent:FireClient(p, "Closed", reason)
			end
		end
	end

	-- any change: both must accept again
	local function changed(trade)
		trade.accepted[trade.a] = false
		trade.accepted[trade.b] = false
		trade.countdown = nil
		broadcast(trade)
	end

	local function execute(trade)
		local dataA = deps.PlayerData.Get(trade.a)
		local dataB = deps.PlayerData.Get(trade.b)
		if not (dataA and dataB) then
			close(trade, "Trade cancelled.")
			return
		end
		local ok, err = Trading.Execute(dataA, dataB, trade.offers[trade.a], trade.offers[trade.b], Config.MaxStorage)
		if not ok then
			trade.accepted[trade.a] = false
			trade.accepted[trade.b] = false
			trade.countdown = nil
			broadcast(trade, err)
			return
		end
		close(trade, "Trade complete!")
		for _, p in ipairs({ trade.a, trade.b }) do
			deps.pushState(p)
			deps.spawnFollower(p)
			task.spawn(deps.PlayerData.Save, p) -- save right away so the trade sticks
		end
		deps.postToBoard(trade.a.DisplayName .. " and " .. trade.b.DisplayName .. " traded!")
	end

	deps.RequestTrade.OnServerInvoke = function(player, targetUserId)
		local target = typeof(targetUserId) == "number" and Players:GetPlayerByUserId(targetUserId)
		if not target or target == player then
			return false, "That player isn't here."
		end
		local now = os.clock()
		if lastRequest[player] and now - lastRequest[player] < cfg.requestCooldown then
			return false, "Wait a moment before sending another request."
		end
		if playerTrade[player] or playerTrade[target] then
			return false, "One of you is already trading."
		end
		if not (deps.PlayerData.Get(player) and deps.PlayerData.Get(target)) then
			return false, "Still loading..."
		end
		lastRequest[player] = now
		pending[target] = { from = player, expires = now + cfg.requestSeconds }
		deps.TradeEvent:FireClient(target, "Request", player.UserId, player.DisplayName)
		return true
	end

	deps.RespondTrade.OnServerInvoke = function(player, fromUserId, accept)
		local request = pending[player]
		if not request or request.from.UserId ~= fromUserId then
			return false, "That request has expired."
		end
		pending[player] = nil
		local from = request.from
		if not accept then
			if from.Parent then
				deps.Announce:FireClient(from, player.DisplayName .. " declined your trade.")
			end
			return true
		end
		if os.clock() > request.expires or not from.Parent then
			return false, "That request has expired."
		end
		if playerTrade[player] or playerTrade[from] then
			return false, "One of you is already trading."
		end
		local trade = {
			id = HttpService:GenerateGUID(false),
			a = from,
			b = player,
			offers = { [from] = newOffer(), [player] = newOffer() },
			accepted = { [from] = false, [player] = false },
			countdown = nil,
		}
		trades[trade.id] = trade
		playerTrade[from] = trade
		playerTrade[player] = trade
		deps.TradeEvent:FireClient(from, "Open", trade.id, player.DisplayName)
		deps.TradeEvent:FireClient(player, "Open", trade.id, from.DisplayName)
		broadcast(trade)
		return true
	end

	deps.TradeAction.OnServerInvoke = function(player, tradeId, action, arg1, arg2)
		local trade = playerTrade[player]
		if not trade or trade.id ~= tradeId then
			return false
		end
		local data = deps.PlayerData.Get(player)
		if not data then
			return false
		end
		local offer = trade.offers[player]

		if action == "Cancel" then
			close(trade, player.DisplayName .. " cancelled the trade.")
			return true
		elseif action == "AddCreature" then
			if typeof(arg1) ~= "string" or not findIndex(data, arg1) or table.find(offer.creatures, arg1) then
				return false
			end
			if #offer.creatures >= cfg.maxCreatures then
				return false, "You can offer up to " .. cfg.maxCreatures .. " creatures."
			end
			table.insert(offer.creatures, arg1)
			changed(trade)
		elseif action == "RemoveCreature" then
			local index = typeof(arg1) == "string" and table.find(offer.creatures, arg1)
			if not index then
				return false
			end
			table.remove(offer.creatures, index)
			changed(trade)
		elseif action == "SetIngredient" then
			local amount = math.floor(tonumber(arg2) or -1)
			if typeof(arg1) ~= "string" or not Config.Ingredients[arg1] or amount < 0 then
				return false
			end
			amount = math.min(amount, cfg.maxIngredient, data.ingredients[arg1] or 0)
			offer.ingredients[arg1] = if amount > 0 then amount else nil
			changed(trade)
		elseif action == "Accept" then
			trade.accepted[player] = arg1 == true
			if trade.accepted[trade.a] and trade.accepted[trade.b] then
				local token = {}
				trade.countdown = token
				broadcast(trade)
				task.delay(cfg.countdownSeconds, function()
					if trades[trade.id] == trade and trade.countdown == token then
						execute(trade)
					end
				end)
			else
				trade.countdown = nil
				broadcast(trade)
			end
		else
			return false
		end
		return true
	end

	function Trading.PlayerRemoving(player: Player)
		local trade = playerTrade[player]
		if trade then
			close(trade, player.DisplayName .. " left the game.")
		end
		pending[player] = nil
		for target, request in pairs(pending) do
			if request.from == player then
				pending[target] = nil
			end
		end
		lastRequest[player] = nil
	end
end

function Trading.PlayerRemoving(_player: Player)
	-- replaced in Init
end

return Trading
