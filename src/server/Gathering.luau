-- Gathering: free ingredients from spots in the Gathering Grounds.
--
-- Flow:
--   1. Player triggers a spot's prompt -> server checks it's ready + nearby, reserves it for them,
--      and sends OpenGather(sessionId, kind, rare) to that player
--   2. Client plays the kind's micro-game (Scoop / Flash / Pluck / Chip)
--   3. Client sends FinishGather(sessionId, { score = n }) (or { cancel = true })
--   4. Server pays out, empties the spot, and refills it after Config.Gathering.respawnSeconds.
--      Refilled spots are sometimes RARE (gold glow, 3x ingredients + coins).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Gathering = {}

local cfg = Config.Gathering

type Spot = {
	id: number,
	kind: string,
	model: Model,
	prompt: ProximityPrompt,
	holder: BasePart,
	ready: boolean,
	rare: boolean,
	claimedBy: Player?,
	claimUntil: number,
}

local sessions: { [Player]: any } = {}

-- Score -> how many ingredients (pure function, easy to tune/test)
function Gathering.AmountFor(score: number, rare: boolean): number
	if score < cfg.successScore then
		return 0
	end
	local amount = cfg.baseAmount + (if score >= cfg.bonusScore then cfg.bonusAmount else 0)
	if rare then
		amount *= cfg.rareMultiplier
	end
	return amount
end

local function setLook(spot: Spot)
	for _, p in ipairs(spot.model:GetDescendants()) do
		if p:IsA("BasePart") then
			if p:GetAttribute("BaseTransparency") == nil then
				p:SetAttribute("BaseTransparency", p.Transparency)
			end
			p.Transparency = if spot.ready then p:GetAttribute("BaseTransparency") else 0.85
		end
	end
	spot.prompt.Enabled = spot.ready

	local info = cfg.spots[spot.kind]
	local glow = spot.holder:FindFirstChild("RareGlow")
	local sparkle = spot.holder:FindFirstChild("RareSparkles")
	if spot.ready and spot.rare then
		spot.prompt.ObjectText = "RARE " .. info.name
		if not glow then
			glow = Instance.new("PointLight")
			glow.Name = "RareGlow"
			glow.Color = Config.ShinyTint
			glow.Brightness = 3
			glow.Range = 16
			glow.Parent = spot.holder
		end
		if not sparkle then
			sparkle = Instance.new("Sparkles")
			sparkle.Name = "RareSparkles"
			sparkle.SparkleColor = Config.ShinyTint
			sparkle.Parent = spot.holder
		end
	else
		spot.prompt.ObjectText = info.name
		if glow then
			glow:Destroy()
		end
		if sparkle then
			sparkle:Destroy()
		end
	end
end

-- deps: { spots, PlayerData, pushState, OpenGather, FinishGather, Announce, postToBoard }
function Gathering.Init(deps)
	local spots: { Spot } = {}
	for _, s in ipairs(deps.spots) do
		local spot: Spot = {
			id = s.id,
			kind = s.kind,
			model = s.model,
			prompt = s.prompt,
			holder = s.holder,
			ready = true,
			rare = false,
			claimedBy = nil,
			claimUntil = 0,
		}
		table.insert(spots, spot)
		setLook(spot)

		spot.prompt.Triggered:Connect(function(player)
			local data = deps.PlayerData.Get(player)
			if not data or not spot.ready then
				return
			end
			local now = os.clock()
			if spot.claimedBy and spot.claimedBy ~= player and now < spot.claimUntil then
				deps.Announce:FireClient(player, "Someone else is gathering here!")
				return
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or (root.Position - spot.holder.Position).Magnitude > cfg.maxDistance then
				return
			end
			-- one gather at a time per player: release any old reservation
			local old = sessions[player]
			if old and old.spot.claimedBy == player then
				old.spot.claimedBy = nil
			end
			local id = HttpService:GenerateGUID(false)
			sessions[player] = { id = id, spot = spot, started = now }
			spot.claimedBy = player
			spot.claimUntil = now + cfg.claimSeconds
			deps.OpenGather:FireClient(player, id, spot.kind, spot.rare)
		end)
	end

	local function respawn(spot: Spot)
		task.delay(cfg.respawnSeconds, function()
			spot.ready = true
			spot.rare = math.random() < cfg.rareChance
			setLook(spot)
			if spot.rare then
				deps.Announce:FireAllClients("A RARE " .. cfg.spots[spot.kind].name .. " appeared in the Gathering Grounds!")
			end
		end)
	end

	deps.FinishGather.OnServerInvoke = function(player, sessionId, payload)
		local session = sessions[player]
		if not (session and session.id == sessionId) then
			return nil
		end
		sessions[player] = nil
		local spot: Spot = session.spot
		if spot.claimedBy == player then
			spot.claimedBy = nil
		end
		if typeof(payload) ~= "table" or payload.cancel then
			return nil
		end
		if os.clock() - session.started < cfg.minSeconds then
			return nil
		end
		local data = deps.PlayerData.Get(player)
		if not data then
			return nil
		end
		if not spot.ready then
			return { success = false, reason = "Too slow, it's already gone!" }
		end

		-- NOTE: prototype trusts the client's micro-game score (clamped), like the experiments.
		local score = math.clamp(tonumber(payload.score) or 0, 0, 100)
		local amount = Gathering.AmountFor(score, spot.rare)
		if amount <= 0 then
			return { success = false, score = score, kind = spot.kind }
		end

		local rare = spot.rare
		data.ingredients[spot.kind] += amount
		local coins = 0
		if rare then
			coins = cfg.rareCoins
			data.coins += coins
			deps.postToBoard(player.DisplayName .. " gathered a RARE " .. cfg.spots[spot.kind].name .. "!")
		end
		spot.ready = false
		spot.rare = false
		setLook(spot)
		respawn(spot)
		deps.pushState(player)
		return { success = true, score = score, kind = spot.kind, amount = amount, rare = rare, coins = coins }
	end

	-- a couple of spots start rare so players see what it looks like
	for _ = 1, 2 do
		local spot = spots[math.random(#spots)]
		spot.rare = true
		setLook(spot)
	end
end

function Gathering.PlayerRemoving(player: Player)
	local session = sessions[player]
	if session and session.spot.claimedBy == player then
		session.spot.claimedBy = nil
	end
	sessions[player] = nil
end

return Gathering
