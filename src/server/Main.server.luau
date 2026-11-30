-- Main server script: builds the lab, runs experiments, hands out rewards,
-- and makes kept creatures follow their owner.
--
-- Experiment flow:
--   1. Client asks StartExperiment(a, b)    -> server takes the ingredients, opens a session
--   2. Client plays the mini-games
--   3. Client sends FinishExperiment(scores) -> server grades, rolls shiny/quirk, pays coins,
--      fires the lightning reveal, shows the creature on the pad
--   4. Client sends ResolveCreature("Keep" | "Sell")
--   Every experiment also brews a body part for the Assembly Bay.
--
-- Creation flow (Assembly Bay):
--   1. Client sends StartCreation(design)   -> server validates parts/colors, filters the name,
--      takes the coin cost, opens a session
--   2. Client plays the Spark Starter (zones scaled by the design's stability)
--   3. Client sends FinishCreation(scores)  -> server stores the creation and it follows you

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CreatureFactory = require(Shared:WaitForChild("CreatureFactory"))
local Creations = require(Shared:WaitForChild("Creations"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Gathering = require(script.Parent:WaitForChild("Gathering"))
local Trading = require(script.Parent:WaitForChild("Trading"))
local GelMixer = require(script.Parent:WaitForChild("GelMixer"))

local world = WorldBuilder.Build()

---------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

local function remote(className: string, name: string)
	local r = Instance.new(className)
	r.Name = name
	r.Parent = remotes
	return r
end

local OpenStation = remote("RemoteEvent", "OpenStation") -- server -> client: "Experiment" | "Shop" | "Assembly"
local StateChanged = remote("RemoteEvent", "StateChanged") -- server -> client: snapshot
local Announce = remote("RemoteEvent", "Announce") -- server -> all: text for a toast
local GetState = remote("RemoteFunction", "GetState")
local StartExperiment = remote("RemoteFunction", "StartExperiment")
local FinishExperiment = remote("RemoteFunction", "FinishExperiment")
local ResolveCreature = remote("RemoteFunction", "ResolveCreature")
local BuyIngredient = remote("RemoteFunction", "BuyIngredient")
local SetActive = remote("RemoteFunction", "SetActive")
local SellCreature = remote("RemoteFunction", "SellCreature")
local StartCreation = remote("RemoteFunction", "StartCreation")
local FinishCreation = remote("RemoteFunction", "FinishCreation")
local OpenGather = remote("RemoteEvent", "OpenGather") -- server -> client: sessionId, kind, rare
local FinishGather = remote("RemoteFunction", "FinishGather")
local TradeEvent = remote("RemoteEvent", "TradeEvent") -- server -> client: "Request" | "Open" | "Update" | "Closed"
local RequestTrade = remote("RemoteFunction", "RequestTrade")
local RespondTrade = remote("RemoteFunction", "RespondTrade")
local TradeAction = remote("RemoteFunction", "TradeAction")
local StartMix = remote("RemoteFunction", "StartMix")
local FinishMix = remote("RemoteFunction", "FinishMix")

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local sessions: { [Player]: any } = {}
local followers: { [Player]: Model } = {}
local lastCall: { [Player]: number } = {}

local function rateLimited(player: Player): boolean
	local now = os.clock()
	if lastCall[player] and now - lastCall[player] < 0.15 then
		return true
	end
	lastCall[player] = now
	return false
end

local function pushState(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	StateChanged:FireClient(player, PlayerData.Snapshot(player))
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Coins.Value = data.coins
		stats.Found.Value = PlayerData.CountDiscovered(data)
	end
end

local boardLines: { string } = {}
local function postToBoard(text: string)
	table.insert(boardLines, 1, text)
	while #boardLines > 6 do
		table.remove(boardLines)
	end
	world.boardLabel.Text = "LATEST DISCOVERIES\n\n" .. table.concat(boardLines, "\n")
end

local function isIngredient(id: any): boolean
	return typeof(id) == "string" and Config.Ingredients[id] ~= nil
end

-- What a stored creature sells for (species or creation)
local function entryValue(entry): number
	if entry.design then
		return Config.Assembly.sellValue
	end
	return Config.SellValue(entry.id, entry.shiny)
end

-- Runs a player-typed name through Roblox's text filter. Returns nil if it can't be shown.
local function filterName(player: Player, text: string): string?
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(text, player.UserId)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if not ok or typeof(result) ~= "string" or result:find("#") then
		return nil
	end
	return result
end

---------------------------------------------------------------------------
-- Followers
---------------------------------------------------------------------------
local function clearFollower(player: Player)
	if followers[player] then
		followers[player]:Destroy()
		followers[player] = nil
	end
end

local function spawnFollower(player: Player, model: Model?)
	clearFollower(player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local entry = data.creatures[data.active]
	if not entry then
		if model then
			model:Destroy()
		end
		return
	end
	if not model then
		model = CreatureFactory.BuildEntry(entry)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			model:PivotTo(root.CFrame * CFrame.new(3, 0, 2))
		end
		model.Parent = world.folder
	end
	model.Name = player.Name .. "_Creature"
	followers[player] = model
end

RunService.Heartbeat:Connect(function(dt)
	local t = os.clock()
	local alpha = 1 - math.exp(-dt * 6)
	for player, model in pairs(followers) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and model.Parent then
			local groundY = root.Position.Y - (humanoid.HipHeight + root.Size.Y / 2)
			local moving = root.AssemblyLinearVelocity.Magnitude > 2
			local bob = if moving then math.abs(math.sin(t * 9)) * 0.6 else math.sin(t * 2) * 0.12
			local offset = (root.CFrame * CFrame.new(3.5, 0, 2.5)).Position
			local goal = Vector3.new(offset.X, groundY + (model:GetAttribute("HoverHeight") or 1) + bob, offset.Z)
			local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude < 0.01 then
				look = Vector3.new(0, 0, -1)
			end
			local target = CFrame.lookAt(goal, goal + look.Unit)
			local current = model:GetPivot()
			local nextCFrame
			if (current.Position - goal).Magnitude > 40 then
				nextCFrame = target
			else
				nextCFrame = current:Lerp(target, alpha)
			end
			if model:GetAttribute("Shiver") then
				nextCFrame *= CFrame.new((math.random() - 0.5) * 0.12, 0, (math.random() - 0.5) * 0.12)
			end
			model:PivotTo(nextCFrame)
		end
	end
end)

---------------------------------------------------------------------------
-- Lightning reveal effect at the Spark Starter (everyone can see it)
---------------------------------------------------------------------------
local thunder = Instance.new("Sound")
thunder.Name = "Thunder"
thunder.SoundId = Config.Sounds.Thunder.id
thunder.Volume = Config.Sounds.Thunder.volume
thunder.RollOffMaxDistance = 120
thunder.Parent = world.pad

local function lightning()
	thunder:Play()
	local from = world.coilTop.Position
	local to = world.pad.Position + Vector3.new(0, 0.5, 0)
	for _ = 1, 3 do
		local bolts = {}
		local points = { from }
		for i = 1, 5 do
			local p = from:Lerp(to, i / 6)
			table.insert(points, p + Vector3.new(math.random(-10, 10) / 10, math.random(-5, 5) / 10, math.random(-10, 10) / 10))
		end
		table.insert(points, to)
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			local seg = Instance.new("Part")
			seg.Anchored = true
			seg.CanCollide = false
			seg.CanQuery = false
			seg.Material = Enum.Material.Neon
			seg.Color = Color3.fromRGB(200, 230, 255)
			seg.Size = Vector3.new(0.25, 0.25, (b - a).Magnitude)
			seg.CFrame = CFrame.lookAt((a + b) / 2, b)
			seg.Parent = world.folder
			table.insert(bolts, seg)
		end
		world.padLight.Brightness = 8
		task.wait(0.08)
		for _, seg in ipairs(bolts) do
			seg:Destroy()
		end
		world.padLight.Brightness = 0
		task.wait(0.1)
	end
end

local function showOnPad(model: Model): Model
	local spot = world.pad.Position + Vector3.new(math.random(-20, 20) / 10, 0.25 + model:GetAttribute("HoverHeight"), math.random(-20, 20) / 10)
	model:PivotTo(CFrame.lookAt(spot, spot + Vector3.new(0, 0, 1)))
	model.Parent = world.folder
	return model
end

---------------------------------------------------------------------------
-- Remote handlers
---------------------------------------------------------------------------
GetState.OnServerInvoke = function(player)
	return PlayerData.Snapshot(player)
end

local function cancelSession(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	local data = PlayerData.Get(player)
	if session.state == "playing" and data then
		-- refund ingredients from an experiment that was never finished
		data.ingredients[session.a] += 1
		data.ingredients[session.b] += 1
	elseif session.state == "creating" and data then
		data.coins += Config.Assembly.cost -- refund an unfinished creation
	elseif session.state == "reveal" and session.padModel then
		session.padModel:Destroy()
	end
	sessions[player] = nil
end

StartExperiment.OnServerInvoke = function(player, a, b)
	if rateLimited(player) then
		return false, "Slow down!"
	end
	local data = PlayerData.Get(player)
	if not data then
		return false, "Still loading..."
	end
	if not (isIngredient(a) and isIngredient(b)) then
		return false, "Pick two ingredients."
	end
	if not Config.CreatureForRecipe(a, b) then
		return false, "Those two ingredients don't react. Try another mix!"
	end
	cancelSession(player)
	local need = {}
	need[a] = (need[a] or 0) + 1
	need[b] = (need[b] or 0) + 1
	for id, count in pairs(need) do
		if data.ingredients[id] < count then
			return false, "Not enough " .. Config.Ingredients[id].name .. ". Buy more at the Supply Shelf!"
		end
	end
	for id, count in pairs(need) do
		data.ingredients[id] -= count
	end
	local id = HttpService:GenerateGUID(false)
	sessions[player] = { id = id, a = a, b = b, started = os.clock(), state = "playing" }
	pushState(player)
	return true, id
end

FinishExperiment.OnServerInvoke = function(player, sessionId, scores)
	local session = sessions[player]
	local data = PlayerData.Get(player)
	if not (session and data and session.id == sessionId and session.state == "playing") then
		return nil
	end
	if os.clock() - session.started < Config.MinExperimentSeconds then
		return nil
	end
	if typeof(scores) ~= "table" then
		return nil
	end

	-- NOTE: prototype trusts the client's mini-game scores (clamped).
	-- Before launch, move score checks to the server (e.g. send input timings).
	local splice = math.clamp(tonumber(scores.splice) or 0, 0, 100)
	local spark = math.clamp(tonumber(scores.spark) or 0, 0, 100)
	local average = math.floor((splice + spark) / 2 + 0.5)
	local grade = Config.GradeFor(average)

	local creatureId = Config.CreatureForRecipe(session.a, session.b)
	if not creatureId then
		return nil
	end
	local creature = Config.Creatures[creatureId]
	local shiny = math.random() < grade.shinyChance
	local quirk = math.random() < grade.quirkChance

	local firstDiscovery = data.log[creatureId] == nil
	local entry = data.log[creatureId] or { found = true, shiny = false, quirk = false, made = 0 }
	entry.made += 1
	entry.shiny = entry.shiny or shiny
	entry.quirk = entry.quirk or quirk
	data.log[creatureId] = entry

	local coins = grade.coins + (if firstDiscovery then Config.FirstDiscoveryBonus else 0)
	data.coins += coins

	-- Brew a body part: style from one of the two ingredients, variant from the grade.
	-- Re-roll a couple of times to prefer parts the player doesn't have yet.
	local variant = Config.PartVariantForGrade[grade.id] or "Normal"
	local style, slot
	for _ = 1, 3 do
		style = if math.random() < 0.5 then session.a else session.b
		slot = Config.PartSlots[math.random(#Config.PartSlots)]
		local owned = data.parts[Config.PartKey(style, slot)]
		if not (owned and owned[variant]) then
			break
		end
	end
	local partKey = Config.PartKey(style, slot)
	data.parts[partKey] = data.parts[partKey] or {}
	local newPart = not data.parts[partKey][variant]
	data.parts[partKey][variant] = true

	local result = {
		creatureId = creatureId,
		shiny = shiny,
		quirk = quirk,
		grade = grade.id,
		splice = splice,
		spark = spark,
		average = average,
		coins = coins,
		firstDiscovery = firstDiscovery,
		sellValue = Config.SellValue(creatureId, shiny),
		part = { style = style, slot = slot, variant = variant, isNew = newPart },
	}
	session.state = "reveal"
	session.result = result

	task.spawn(lightning)
	session.padModel = showOnPad(CreatureFactory.Build(creatureId, { shiny = shiny, quirk = quirk }))

	-- Tell the server about exciting results
	local label = (if shiny then "Shiny " else "") .. creature.name
	if shiny or creature.rarity ~= "Common" or firstDiscovery then
		postToBoard(player.DisplayName .. " made a " .. label .. "!")
	end
	if shiny then
		Announce:FireAllClients(player.DisplayName .. " just made a SHINY " .. creature.name .. "!")
	end

	pushState(player)
	return result
end

ResolveCreature.OnServerInvoke = function(player, sessionId, action)
	local session = sessions[player]
	local data = PlayerData.Get(player)
	if not (session and data and session.id == sessionId and session.state == "reveal") then
		return false, "Nothing to resolve."
	end
	local result = session.result
	if action == "Keep" then
		if #data.creatures >= Config.MaxStorage then
			return false, "Storage full! Sell this one or sell an old creature."
		end
		table.insert(data.creatures, { uid = PlayerData.NewUid(), id = result.creatureId, shiny = result.shiny, quirk = result.quirk })
		data.active = #data.creatures
		local model = session.padModel
		session.padModel = nil
		sessions[player] = nil
		spawnFollower(player, model)
	elseif action == "Sell" then
		data.coins += result.sellValue
		if session.padModel then
			session.padModel:Destroy()
		end
		sessions[player] = nil
	else
		return false, "Unknown action."
	end
	pushState(player)
	return true
end

BuyIngredient.OnServerInvoke = function(player, id, amount)
	if rateLimited(player) then
		return false, "Slow down!"
	end
	local data = PlayerData.Get(player)
	amount = math.floor(tonumber(amount) or 0)
	if not (data and isIngredient(id) and amount >= 1 and amount <= 10) then
		return false, "Invalid purchase."
	end
	local cost = Config.Ingredients[id].price * amount
	if data.coins < cost then
		return false, "Not enough Lab Coins."
	end
	data.coins -= cost
	data.ingredients[id] += amount
	pushState(player)
	return true
end

SetActive.OnServerInvoke = function(player, index)
	local data = PlayerData.Get(player)
	index = tonumber(index)
	if not (data and index and data.creatures[index]) then
		return false
	end
	data.active = index
	spawnFollower(player)
	pushState(player)
	return true
end

SellCreature.OnServerInvoke = function(player, index)
	if rateLimited(player) then
		return false
	end
	local data = PlayerData.Get(player)
	index = tonumber(index)
	local entry = data and index and data.creatures[index]
	if not entry then
		return false
	end
	data.coins += entryValue(entry)
	table.remove(data.creatures, index)
	if data.active == index then
		data.active = #data.creatures -- follow the newest one left (0 if none)
	elseif data.active > index then
		data.active -= 1
	end
	spawnFollower(player)
	pushState(player)
	return true
end

---------------------------------------------------------------------------
-- Assembly Bay (player creations)
---------------------------------------------------------------------------
StartCreation.OnServerInvoke = function(player, design)
	if rateLimited(player) then
		return false, "Slow down!"
	end
	local data = PlayerData.Get(player)
	if not data then
		return false, "Still loading..."
	end
	local clean, err = Creations.Validate(design, data)
	if not clean then
		return false, err
	end
	if #data.creatures >= Config.MaxStorage then
		return false, "Creature storage is full. Sell one in My Creatures first."
	end
	if data.coins < Config.Assembly.cost then
		return false, "You need " .. Config.Assembly.cost .. " Lab Coins to bring it to life."
	end
	local filtered = filterName(player, clean.name)
	if not filtered then
		return false, "That name can't be used. Try another!"
	end
	clean.name = filtered

	cancelSession(player)
	data.coins -= Config.Assembly.cost
	local id = HttpService:GenerateGUID(false)
	local stability = Creations.Stability(clean)
	sessions[player] = { id = id, state = "creating", design = clean, stability = stability, started = os.clock() }
	pushState(player)
	return true, id, stability, clean.name
end

FinishCreation.OnServerInvoke = function(player, sessionId, scores)
	local session = sessions[player]
	local data = PlayerData.Get(player)
	if not (session and data and session.id == sessionId and session.state == "creating") then
		return nil
	end
	if os.clock() - session.started < 2 or typeof(scores) ~= "table" then
		return nil
	end
	sessions[player] = nil

	local spark = math.clamp(tonumber(scores.spark) or 0, 0, 100)
	local quirk = spark < Config.Assembly.quirkBelowSpark
	local entry = {
		uid = PlayerData.NewUid(),
		design = session.design,
		quirk = quirk,
		designerId = player.UserId,
		designerName = player.DisplayName, -- stays with the creature forever, even after trades
		created = os.time(),
	}
	table.insert(data.creatures, entry)
	data.active = #data.creatures

	task.spawn(lightning)
	local model = showOnPad(CreatureFactory.BuildEntry(entry))
	task.delay(1.5, function()
		-- after a moment on the pad, it walks over and follows its creator
		if data.creatures[data.active] == entry and model.Parent then
			spawnFollower(player, model)
		elseif model.Parent then
			model:Destroy()
		end
	end)

	postToBoard(player.DisplayName .. " created " .. session.design.name .. "!")
	pushState(player)
	return {
		name = session.design.name,
		stability = session.stability,
		spark = spark,
		quirk = quirk,
		entry = entry,
	}
end

---------------------------------------------------------------------------
-- Stations
---------------------------------------------------------------------------
world.experimentPrompt.Triggered:Connect(function(player)
	OpenStation:FireClient(player, "Experiment")
end)
world.shopPrompt.Triggered:Connect(function(player)
	OpenStation:FireClient(player, "Shop")
end)
world.assemblyPrompt.Triggered:Connect(function(player)
	OpenStation:FireClient(player, "Assembly")
end)
world.mixerPrompt.Triggered:Connect(function(player)
	OpenStation:FireClient(player, "Mixer")
end)

GelMixer.Init({
	PlayerData = PlayerData,
	pushState = pushState,
	StartMix = StartMix,
	FinishMix = FinishMix,
})

Gathering.Init({
	spots = world.spots,
	PlayerData = PlayerData,
	pushState = pushState,
	OpenGather = OpenGather,
	FinishGather = FinishGather,
	Announce = Announce,
	postToBoard = postToBoard,
})

Trading.Init({
	PlayerData = PlayerData,
	pushState = pushState,
	spawnFollower = function(player)
		spawnFollower(player)
	end,
	postToBoard = postToBoard,
	Announce = Announce,
	RequestTrade = RequestTrade,
	RespondTrade = RespondTrade,
	TradeAction = TradeAction,
	TradeEvent = TradeEvent,
})

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------
local function onPlayerAdded(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = stats
	local found = Instance.new("IntValue")
	found.Name = "Found"
	found.Parent = stats
	stats.Parent = player

	local data = PlayerData.Load(player) -- may wait a few seconds if their save is still open elsewhere
	if not data then
		return -- couldn't load safely; they were asked to rejoin
	end
	if not player.Parent then
		PlayerData.Release(player) -- left while loading: give the save claim back
		return
	end
	pushState(player)

	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		spawnFollower(player)
	end)
	if player.Character then
		spawnFollower(player)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	cancelSession(player)
	clearFollower(player)
	Gathering.PlayerRemoving(player)
	Trading.PlayerRemoving(player)
	GelMixer.PlayerRemoving(player)
	PlayerData.Release(player)
	lastCall[player] = nil
end)

-- Server shutting down: save everyone at the same time and release their save claims
game:BindToClose(function()
	local pendingSaves = 0
	for _, player in ipairs(Players:GetPlayers()) do
		cancelSession(player)
		GelMixer.PlayerRemoving(player)
		pendingSaves += 1
		task.spawn(function()
			PlayerData.Save(player, true)
			pendingSaves -= 1
		end)
	end
	local waited = 0
	while pendingSaves > 0 and waited < 25 do
		waited += task.wait(0.2)
	end
end)

-- Autosave (also refreshes this server's claim on each player's save)
task.spawn(function()
	while true do
		task.wait(Config.Saving.autosaveSeconds)
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(PlayerData.Save, player)
		end
	end
end)
