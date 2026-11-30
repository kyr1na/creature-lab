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

---------------------------------------------------------------------------
-- Player creations (Assembly Bay)
---------------------------------------------------------------------------

local BALL = Enum.PartType.Ball
local GOLD = Config.ShinyTint

-- Surface helpers for a body: where things attach.
local function makeBodyGeometry(def)
	local s = def.size
	local isBall = def.shape == "Ball"
	local r = s.X / 2
	local geo = { s = s, isBall = isBall }

	function geo.front(x: number, y: number): number
		if isBall then
			return -math.sqrt(math.max(r * r - x * x - y * y, 0.01))
		end
		return -s.Z / 2
	end
	function geo.top(x: number, z: number): number
		if isBall then
			return math.sqrt(math.max(r * r - x * x - z * z, 0.01))
		end
		return s.Y / 2
	end
	function geo.side(y: number, z: number): number
		if isBall then
			return math.sqrt(math.max(r * r - y * y - z * z, 0.01))
		end
		return s.X / 2
	end
	function geo.back(x: number, y: number): number
		return -geo.front(x, y)
	end
	geo.bottom = if isBall then -r * 0.8 else -s.Y / 2
	return geo
end

-- Part builders: PartBuilders[slot][style](ctx) adds parts and may return a leg length.
-- ctx.add(name, size, cframe, shape?, colorOverride?, materialOverride?) creates a part.
-- ctx.sc = scale for the part (size choice), ctx.sideScale(side) adds the mutated lopsidedness.
local PartBuilders = {}

PartBuilders.Eyes = {
	Goo = function(ctx)
		for _, side in ipairs({ -1, 1 }) do
			local sc = ctx.sideScale(side)
			local x, y = side * ctx.geo.s.X * 0.22, ctx.geo.s.Y * 0.25
			local z = ctx.geo.front(x, y)
			local stalkH = 0.8 * sc
			ctx.add("EyeStalk", Vector3.new(0.22, stalkH, 0.22) * Vector3.new(sc, 1, sc), CFrame.new(x, y + stalkH / 2, z + 0.2))
			local top = Vector3.new(x, y + stalkH + 0.25 * sc, z + 0.1)
			ctx.add("Eye", Vector3.one * 0.65 * sc, CFrame.new(top), BALL, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
			ctx.add("Pupil", Vector3.one * 0.32 * sc, CFrame.new(top + Vector3.new(0, 0, -0.22 * sc)), BALL, EYE_BLACK, Enum.Material.SmoothPlastic)
		end
	end,
	Spark = function(ctx)
		local y = ctx.geo.s.Y * 0.14
		local z = ctx.geo.front(0, y)
		ctx.add("Visor", Vector3.new(ctx.geo.s.X * 0.62, 0.38, 0.2) * ctx.sc, CFrame.new(0, y, z - 0.02) * CFrame.Angles(0, 0, math.rad(ctx.tilt)))
	end,
	Fluff = function(ctx)
		for _, side in ipairs({ -1, 1 }) do
			local sc = ctx.sideScale(side)
			local x, y = side * ctx.geo.s.X * 0.21, ctx.geo.s.Y * 0.12
			local z = ctx.geo.front(x, y)
			ctx.add("Eye", Vector3.one * 0.8 * sc, CFrame.new(x, y, z + 0.15), BALL, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
			ctx.add("Pupil", Vector3.one * 0.45 * sc, CFrame.new(x, y - 0.05, z - 0.15 * sc), BALL, EYE_BLACK, Enum.Material.SmoothPlastic)
			ctx.add("Shine", Vector3.one * 0.15 * sc, CFrame.new(x + 0.12 * sc, y + 0.12 * sc, z - 0.32 * sc), BALL, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
		end
	end,
	Frost = function(ctx)
		for _, side in ipairs({ -1, 1 }) do
			local sc = ctx.sideScale(side)
			local x, y = side * ctx.geo.s.X * 0.21, ctx.geo.s.Y * 0.13
			local z = ctx.geo.front(x, y)
			ctx.add("Eye", Vector3.new(0.5, 0.5, 0.2) * sc, CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(45)))
			ctx.add("Pupil", Vector3.new(0.22, 0.22, 0.1) * sc, CFrame.new(x, y, z - 0.12) * CFrame.Angles(0, 0, math.rad(45)), nil, EYE_BLACK, Enum.Material.SmoothPlastic)
		end
	end,
}

PartBuilders.Top = {
	Goo = function(ctx)
		local h = 1.0 * ctx.sc
		local y = ctx.geo.top(0, 0)
		ctx.add("Antenna", Vector3.new(0.22, h, 0.22), CFrame.new(0, y + h / 2 - 0.1, 0) * CFrame.Angles(0, 0, math.rad(ctx.tilt)))
		ctx.add("AntennaBlob", Vector3.one * 0.55 * ctx.sc, CFrame.new(0, y + h, 0), BALL)
	end,
	Spark = function(ctx)
		for _, side in ipairs({ -1, 1 }) do
			local sc = ctx.sideScale(side)
			local x = side * ctx.geo.s.X * 0.22
			local y = ctx.geo.top(x, 0)
			ctx.add("Horn", Vector3.new(0.25, 0.7, 0.25) * sc, CFrame.new(x, y + 0.25 * sc, 0) * CFrame.Angles(0, 0, math.rad(-side * 25)))
			ctx.add("HornTip", Vector3.new(0.22, 0.6, 0.22) * sc, CFrame.new(x + side * 0.15 * sc, y + 0.75 * sc, 0) * CFrame.Angles(0, 0, math.rad(side * 20)))
		end
	end,
	Fluff = function(ctx)
		for _, side in ipairs({ -1, 1 }) do
			local sc = ctx.sideScale(side)
			local x = side * ctx.geo.s.X * 0.28
			local y = ctx.geo.top(x, 0)
			ctx.add("Ear", Vector3.one * 0.85 * sc, CFrame.new(x, y + 0.2 * sc, 0), BALL)
		end
	end,
	Frost = function(ctx)
		for i, x in ipairs({ -0.45, 0, 0.45 }) do
			local h = (if i == 2 then 1.0 else 0.65) * ctx.sc
			local y = ctx.geo.top(x, 0)
			ctx.add("Icicle", Vector3.new(0.32, h, 0.32), CFrame.new(x, y + h / 2 - 0.1, 0) * CFrame.Angles(0, math.rad(45), math.rad(i == 1 and 10 or i == 3 and -10 or 0)))
		end
	end,
}

PartBuilders.Back = {
	Goo = function(ctx)
		local spots = { { -0.35, 0.6 }, { 0.3, 0.5 }, { 0, 0.42 } }
		for i, p in ipairs(spots) do
			local x, size = p[1], p[2] * (if i == 1 then ctx.sideScale(-1) else ctx.sc)
			local z = ctx.geo.s.Z * 0.25
			ctx.add("Bubble", Vector3.one * size, CFrame.new(x, ctx.geo.top(x, z) - 0.05, z), BALL)
		end
	end,
	Spark = function(ctx)
		for i = 1, 3 do
			local z = -0.2 + i * 0.4
			local y = ctx.geo.top(0, math.min(z, ctx.geo.s.Z * 0.45))
			ctx.add("Fin", Vector3.new(0.15, 0.55 + (3 - i) * 0.12, 0.45) * ctx.sc, CFrame.new(0, y + 0.2 * ctx.sc, z) * CFrame.Angles(math.rad(-20), 0, 0))
		end
	end,
	Fluff = function(ctx)
		for _, side in ipairs({ -1, 1 }) do
			local sc = ctx.sideScale(side)
			local y, z = ctx.geo.s.Y * 0.15, ctx.geo.s.Z * 0.15
			local x = side * (ctx.geo.side(y, z) + 0.25 * sc)
			for j = 0, 2 do
				ctx.add("Wing", Vector3.one * (0.7 - j * 0.12) * sc, CFrame.new(x + side * j * 0.35 * sc, y + j * 0.25 * sc, z + j * 0.15), BALL)
			end
		end
	end,
	Frost = function(ctx)
		for _, side in ipairs({ -1, 1 }) do
			local sc = ctx.sideScale(side)
			local y, z = ctx.geo.s.Y * 0.15, ctx.geo.s.Z * 0.1
			local x = side * (ctx.geo.side(y, z) + 0.3 * sc)
			ctx.add("Wing", Vector3.new(0.12, 1.3, 0.9) * sc, CFrame.new(x, y + 0.4 * sc, z) * CFrame.Angles(math.rad(-15), 0, math.rad(-side * 35)))
		end
	end,
}

PartBuilders.Tail = {
	Goo = function(ctx)
		local y = -ctx.geo.s.Y * 0.15
		local z = ctx.geo.back(0, y)
		for i = 0, 2 do
			ctx.add("TailDrop", Vector3.one * (0.6 - i * 0.14) * ctx.sc, CFrame.new(0, y - i * 0.2, z + 0.15 + i * 0.4 * ctx.sc), BALL)
		end
	end,
	Spark = function(ctx)
		local y = 0
		local z = ctx.geo.back(0, y)
		ctx.add("Tail", Vector3.new(0.3, 0.8, 0.3) * ctx.sc, CFrame.new(0, y, z + 0.25) * CFrame.Angles(math.rad(35), 0, math.rad(ctx.tilt)))
		ctx.add("TailTip", Vector3.new(0.3, 0.7, 0.3) * ctx.sc, CFrame.new(0, y + 0.6 * ctx.sc, z + 0.55 * ctx.sc) * CFrame.Angles(math.rad(-30), 0, 0))
	end,
	Fluff = function(ctx)
		local y = -ctx.geo.s.Y * 0.1
		local z = ctx.geo.back(0, y)
		ctx.add("PomPom", Vector3.one * 0.9 * ctx.sc, CFrame.new(0, y, z + 0.25 * ctx.sc), BALL)
	end,
	Frost = function(ctx)
		local y = -ctx.geo.s.Y * 0.1
		local z = ctx.geo.back(0, y)
		ctx.add("Icicle", Vector3.new(0.35, 0.35, 1.3) * ctx.sc, CFrame.new(0, y - 0.1, z + 0.5 * ctx.sc) * CFrame.Angles(math.rad(-15), math.rad(45), math.rad(ctx.tilt)))
	end,
}

-- Legs return how long they are, so the creature stands on the ground
PartBuilders.Legs = {
	Goo = function(ctx)
		local len = 0.55 * ctx.sc -- foot center 0.2 below the body, radius 0.35
		for _, xs in ipairs({ -1, 1 }) do
			for _, zs in ipairs({ -1, 1 }) do
				local sc = ctx.sideScale(xs)
				ctx.add("Foot", Vector3.one * 0.7 * sc, CFrame.new(xs * ctx.geo.s.X * 0.25, ctx.geo.bottom - 0.2 * ctx.sc, zs * ctx.geo.s.Z * 0.25), BALL)
			end
		end
		return len
	end,
	Spark = function(ctx)
		local len = 0.8 * ctx.sc
		for _, xs in ipairs({ -1, 1 }) do
			for _, zs in ipairs({ -1, 1 }) do
				local x, z = xs * ctx.geo.s.X * 0.25, zs * ctx.geo.s.Z * 0.25
				ctx.add("Spring", Vector3.new(0.18, len, 0.18), CFrame.new(x, ctx.geo.bottom - len / 2, z))
				ctx.add("SpringFoot", Vector3.new(0.5, 0.12, 0.5) * ctx.sideScale(xs), CFrame.new(x, ctx.geo.bottom - len, z))
			end
		end
		return len + 0.06
	end,
	Fluff = function(ctx)
		local len = 0.6 * ctx.sc -- paw center 0.275 below the body, radius 0.325
		for _, xs in ipairs({ -1, 1 }) do
			for _, zs in ipairs({ -1, 1 }) do
				local sc = ctx.sideScale(xs)
				ctx.add("Paw", Vector3.one * 0.65 * sc, CFrame.new(xs * ctx.geo.s.X * 0.25, ctx.geo.bottom - 0.275 * ctx.sc, zs * ctx.geo.s.Z * 0.25), BALL)
			end
		end
		return len
	end,
	Frost = function(ctx)
		local len = 0.75 * ctx.sc
		for _, xs in ipairs({ -1, 1 }) do
			for _, zs in ipairs({ -1, 1 }) do
				ctx.add("CrystalLeg", Vector3.new(0.4, len, 0.4) * Vector3.new(ctx.sideScale(xs), 1, ctx.sideScale(xs)), CFrame.new(xs * ctx.geo.s.X * 0.25, ctx.geo.bottom - len / 2, zs * ctx.geo.s.Z * 0.25) * CFrame.Angles(0, math.rad(45), 0))
			end
		end
		return len
	end,
}

-- Builds a creature from a player design (see Creations.luau for the format).
-- options.quirk = add a shiver; options.silhouette = all black
function CreatureFactory.BuildCreation(design, options: BuildOptions?): Model
	local opts: BuildOptions = options or {}
	local def = Config.Creatures[design.body] or Config.Creatures[Config.CreatureOrder[1]]
	local primary = Config.Palette[design.primary] or def.color
	local secondary = Config.Palette[design.secondary] or primary

	local model = Instance.new("Model")
	model.Name = design.name or "Creation"
	local s = def.size
	local shape = if def.shape == "Ball" then Enum.PartType.Ball else Enum.PartType.Block
	local body = newPart(model, "Body", s, CFrame.new(), primary, shape)
	model.PrimaryPart = body
	local geo = makeBodyGeometry(def)

	-- Mouth always; default eyes if no Eyes part
	do
		local y = -s.Y * 0.1
		newPart(model, "Mouth", Vector3.new(0.5, 0.12, 0.1), CFrame.new(0, y, geo.front(0, y)), EYE_BLACK)
	end
	if not (design.parts and design.parts.Eyes) then
		for _, side in ipairs({ -1, 1 }) do
			local x, y = side * s.X * 0.2, s.Y * 0.12
			local z = geo.front(x, y)
			newPart(model, "Eye", Vector3.new(0.55, 0.65, 0.2), CFrame.new(x, y, z + 0.05), EYE_WHITE)
			newPart(model, "Pupil", Vector3.new(0.3, 0.38, 0.1), CFrame.new(x, y - 0.05, z - 0.08), EYE_BLACK)
		end
	end

	local legLength = 0
	for _, slot in ipairs(Config.PartSlots) do
		local part = design.parts and design.parts[slot]
		local builder = part and PartBuilders[slot] and PartBuilders[slot][part.style]
		if builder then
			local mutated = part.variant == "Mutated"
			local shiny = part.variant == "Shiny"
			local color = if shiny then secondary:Lerp(GOLD, 0.45) else secondary
			local material = Config.StyleMaterials[part.style] or Enum.Material.SmoothPlastic
			local firstPart: BasePart? = nil
			local ctx = {
				geo = geo,
				sc = Config.PartSizes[part.size] or 1,
				tilt = if mutated then 15 else 0,
			}
			-- Mutated parts are lopsided: one side big, the other small
			function ctx.sideScale(side: number): number
				local base = ctx.sc
				if mutated then
					return base * (if side > 0 then 1.4 else 0.8)
				end
				return base
			end
			function ctx.add(name: string, size: Vector3, cframe: CFrame, partShape: Enum.PartType?, colorOverride: Color3?, materialOverride: Enum.Material?)
				local p = newPart(model, slot .. "_" .. name, size, cframe, colorOverride or color, partShape)
				p.Material = materialOverride or material
				if p.Material == Enum.Material.Ice then
					p.Transparency = 0.1
				end
				firstPart = firstPart or p
				return p
			end
			local length = builder(ctx)
			if slot == "Legs" and typeof(length) == "number" then
				legLength = length
			end
			if shiny and firstPart and not opts.silhouette then
				local sparkles = Instance.new("Sparkles")
				sparkles.SparkleColor = GOLD
				sparkles.Parent = firstPart
			end
		end
	end

	if opts.quirk and not opts.silhouette then
		model:SetAttribute("Shiver", true)
	end
	if opts.silhouette then
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Color = Color3.fromRGB(20, 20, 28)
				p.Material = Enum.Material.SmoothPlastic
			elseif p:IsA("Sparkles") then
				p:Destroy()
			end
		end
	end

	local bodyBottom = -geo.bottom
	model:SetAttribute("HoverHeight", if legLength > 0 then bodyBottom + legLength else s.Y / 2)
	model:SetAttribute("CreatureId", design.body)
	return model
end

-- Builds whatever a stored creature entry is: a species ({ id = ... }) or a creation ({ design = ... })
function CreatureFactory.BuildEntry(entry, options: BuildOptions?): Model
	if entry.design then
		return CreatureFactory.BuildCreation(entry.design, { quirk = entry.quirk, silhouette = options and options.silhouette })
	end
	return CreatureFactory.Build(entry.id, { shiny = entry.shiny, quirk = entry.quirk, silhouette = options and options.silhouette })
end

return CreatureFactory
