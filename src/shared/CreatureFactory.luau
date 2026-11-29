-- CreatureFactory: builds a placeholder voxel creature Model from its Config entry.
-- Used by the server (pad display + followers) and the client (reveal + creature log viewports).
-- These are placeholder models: swap in real Blender/Studio models later by
-- returning a clone of a stored model from Build() instead.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local CreatureFactory = {}

type BuildOptions = {
	shiny: boolean?,
	quirk: boolean?,
	silhouette: boolean?,
}

local EYE_WHITE = Color3.fromRGB(255, 255, 255)
local EYE_BLACK = Color3.fromRGB(25, 25, 35)

local function newPart(model: Model, name: string, size: Vector3, cframe: CFrame, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	if shape then
		part.Shape = shape
	end
	part.Parent = model
	return part
end

-- z position of the front surface of the body at a given (x, y) offset (front faces -Z)
local function frontZ(def, x: number, y: number): number
	local s = def.size
	if def.shape == "Ball" then
		local r = s.X / 2
		local inside = r * r - x * x - y * y
		return -math.sqrt(math.max(inside, 0.01))
	end
	return -s.Z / 2
end

local function hasFeature(def, feature: string): boolean
	return table.find(def.features, feature) ~= nil
end

function CreatureFactory.Build(creatureId: string, options: BuildOptions?): Model
	local opts: BuildOptions = options or {}
	local def = Config.Creatures[creatureId]
	assert(def, "Unknown creature: " .. tostring(creatureId))

	local model = Instance.new("Model")
	model.Name = def.name

	local s = def.size
	local color = def.color
	if opts.shiny then
		color = color:Lerp(Config.ShinyTint, 0.55)
	end

	-- Body (centered at origin, front = -Z)
	local shape = if def.shape == "Ball" then Enum.PartType.Ball else Enum.PartType.Block
	local body = newPart(model, "Body", s, CFrame.new(), color, shape)
	model.PrimaryPart = body

	local legHeight = 0

	if hasFeature(def, "Ice") then
		body.Material = Enum.Material.Ice
		body.Transparency = 0.15
	end

	if hasFeature(def, "Glow") then
		body.Transparency = 0.3
		local core = newPart(model, "Core", s * 0.55, CFrame.new(), color, shape)
		core.Material = Enum.Material.Neon
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 10
		light.Brightness = 1.5
		light.Parent = body
	end

	-- Eyes + mouth
	for _, side in ipairs({ -1, 1 }) do
		local x = side * s.X * 0.2
		local y = s.Y * 0.12
		local z = frontZ(def, x, y)
		newPart(model, "Eye", Vector3.new(0.55, 0.65, 0.2), CFrame.new(x, y, z + 0.05), EYE_WHITE)
		newPart(model, "Pupil", Vector3.new(0.3, 0.38, 0.1), CFrame.new(x, y - 0.05, z - 0.08), EYE_BLACK)
	end
	do
		local y = -s.Y * 0.1
		local z = frontZ(def, 0, y)
		newPart(model, "Mouth", Vector3.new(0.5, 0.12, 0.1), CFrame.new(0, y, z), EYE_BLACK)
	end

	local accent = color:Lerp(Color3.new(0, 0, 0), 0.2)

	if hasFeature(def, "Legs") then
		legHeight = 0.5
		for _, xs in ipairs({ -1, 1 }) do
			for _, zs in ipairs({ -1, 1 }) do
				newPart(model, "Leg", Vector3.new(0.5, 0.7, 0.5), CFrame.new(xs * s.X * 0.25, -s.Y * 0.42 - 0.15, zs * s.Z * 0.25), accent)
			end
		end
	end

	if hasFeature(def, "Ears") then
		for _, side in ipairs({ -1, 1 }) do
			newPart(model, "Ear", Vector3.new(0.5, 0.8, 0.3), CFrame.new(side * s.X * 0.3, s.Y / 2 + 0.3, 0) * CFrame.Angles(0, 0, math.rad(-side * 15)), accent)
		end
	end

	if hasFeature(def, "Tail") then
		newPart(model, "Tail", Vector3.new(0.3, 0.8, 0.3), CFrame.new(0, 0, s.Z / 2 + 0.25) * CFrame.Angles(math.rad(35), 0, 0), accent)
		newPart(model, "TailTip", Vector3.new(0.3, 0.7, 0.3), CFrame.new(0, 0.6, s.Z / 2 + 0.55) * CFrame.Angles(math.rad(-30), 0, 0), accent)
	end

	if hasFeature(def, "Spikes") then
		local spots = { { 0, 0 }, { -0.5, 0.3 }, { 0.5, 0.3 }, { -0.35, -0.4 }, { 0.35, -0.4 } }
		for _, p in ipairs(spots) do
			local x, z = p[1], p[2]
			newPart(model, "Spike", Vector3.new(0.3, 0.8, 0.3), CFrame.new(x, s.Y / 2, z) * CFrame.Angles(math.rad(-z * 40), 0, math.rad(-x * 40)), accent)
		end
	end

	if hasFeature(def, "Crown") then
		for _, x in ipairs({ -0.5, 0, 0.5 }) do
			local h = if x == 0 then 0.9 else 0.6
			local spike = newPart(model, "Crown", Vector3.new(0.35, h, 0.35), CFrame.new(x, s.Y / 2 - 0.1 + h / 2, 0), Color3.fromRGB(200, 240, 255))
			spike.Material = Enum.Material.Ice
		end
	end

	-- Quirk effect
	if opts.quirk and not opts.silhouette then
		local quirk = def.quirk
		if quirk.fx == "Shiver" then
			model:SetAttribute("Shiver", true)
		else
			local emitter = Instance.new("ParticleEmitter")
			emitter.Color = ColorSequence.new(quirk.color)
			emitter.Rate = 3
			emitter.Lifetime = NumberRange.new(0.8, 1.4)
			emitter.Speed = NumberRange.new(1, 2)
			emitter.SpreadAngle = Vector2.new(180, 180)
			emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
			emitter.Parent = body
		end
	end

	-- Shiny sparkle
	if opts.shiny and not opts.silhouette then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Config.ShinyTint
		sparkles.Parent = body
	end

	-- Silhouette for undiscovered creatures in the log
	if opts.silhouette then
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Color = Color3.fromRGB(20, 20, 28)
				part.Material = Enum.Material.SmoothPlastic
				part.Transparency = 0
			elseif part:IsA("Light") then
				part:Destroy()
			end
		end
	end

	-- How far the body center sits above the ground
	model:SetAttribute("HoverHeight", s.Y / 2 + legHeight)
	model:SetAttribute("CreatureId", creatureId)
	return model
end

return CreatureFactory
