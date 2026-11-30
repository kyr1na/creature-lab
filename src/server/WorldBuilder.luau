-- WorldBuilder: builds the grey-box lab when the server starts.
-- Everything is plain parts so you can open the place in Studio, see the layout,
-- and later replace each piece with a real model in the same spot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local WorldBuilder = {}

local LAB_WHITE = Color3.fromRGB(235, 238, 242)
local LAB_GREY = Color3.fromRGB(170, 175, 185)
local METAL = Color3.fromRGB(120, 125, 135)
local NEON_PINK = Color3.fromRGB(255, 80, 190)
local NEON_GREEN = Color3.fromRGB(90, 255, 120)
local NEON_BLUE = Color3.fromRGB(80, 180, 255)

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function cylinder(parent: Instance, name: string, height: number, diameter: number, position: Vector3, color: Color3, material: Enum.Material?): Part
	-- Cylinders run along X in Roblox, so rotate them upright
	return part(parent, name, Vector3.new(height, diameter, diameter), CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)), color, material, Enum.PartType.Cylinder)
end

local function sign(parent: Instance, name: string, text: string, cframe: CFrame, size: Vector3, textColor: Color3, face: Enum.NormalId?): (Part, TextLabel)
	local board = part(parent, name, size, cframe, Color3.fromRGB(35, 38, 48))
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Back -- Back face points +Z, toward the spawn
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = textColor
	label.Text = text
	label.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.04, 0)
	padding.PaddingRight = UDim.new(0.04, 0)
	padding.PaddingTop = UDim.new(0.06, 0)
	padding.PaddingBottom = UDim.new(0.06, 0)
	padding.Parent = label
	return board, label
end

local function prompt(parent: Instance, actionText: string, objectText: string): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = actionText
	p.ObjectText = objectText
	p.HoldDuration = 0
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

---------------------------------------------------------------------------
-- Gathering spots (one look per ingredient). Each returns its model + the part holding the prompt.
---------------------------------------------------------------------------
local SpotBuilders = {}

function SpotBuilders.Goo(model: Model, at: Vector3): BasePart
	local puddle = cylinder(model, "Puddle", 0.3, 7, at + Vector3.new(0, 0.15, 0), Config.Ingredients.Goo.color, Enum.Material.Neon)
	puddle.Transparency = 0.35
	for i, offset in ipairs({ Vector3.new(-1.5, 0, 0.8), Vector3.new(1.2, 0, -1), Vector3.new(0.4, 0, 1.6) }) do
		local bubble = part(model, "Bubble", Vector3.one * (0.7 + i * 0.25), CFrame.new(at + offset + Vector3.new(0, 0.4, 0)), Config.Ingredients.Goo.color:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.Glass, Enum.PartType.Ball)
		bubble.Transparency = 0.3
		bubble.CanCollide = false
	end
	return puddle
end

function SpotBuilders.Spark(model: Model, at: Vector3): BasePart
	local rock = part(model, "Rock", Vector3.new(3.5, 1.2, 3.5), CFrame.new(at + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, math.rad(20), 0), Color3.fromRGB(90, 90, 105), Enum.Material.Slate)
	local tilts = { { 0, 0, 0, 3.4 }, { 1, 0.8, 25, 2.4 }, { -1, -0.6, -20, 2.6 }, { 0.4, -1.1, 15, 2 } }
	for _, t in ipairs(tilts) do
		part(model, "Crystal", Vector3.new(0.8, t[4], 0.8), CFrame.new(at + Vector3.new(t[1], 1.2 + t[4] / 2, t[2])) * CFrame.Angles(math.rad(t[3]), math.rad(45), math.rad(t[3] * 0.6)), Config.Ingredients.Spark.color, Enum.Material.Neon)
	end
	return rock
end

function SpotBuilders.Fluff(model: Model, at: Vector3): BasePart
	local core = part(model, "Bush", Vector3.one * 3.2, CFrame.new(at + Vector3.new(0, 1.6, 0)), Config.Ingredients.Fluff.color, Enum.Material.Fabric, Enum.PartType.Ball)
	for _, offset in ipairs({ Vector3.new(1.6, -0.4, 0.5), Vector3.new(-1.5, -0.5, -0.4), Vector3.new(0.3, -0.5, 1.6), Vector3.new(-0.4, 0.9, -0.8) }) do
		part(model, "Puff", Vector3.one * 2.2, CFrame.new(at + Vector3.new(0, 1.6, 0) + offset), Config.Ingredients.Fluff.color:Lerp(Color3.new(1, 1, 1), 0.2), Enum.Material.Fabric, Enum.PartType.Ball)
	end
	return core
end

function SpotBuilders.Frost(model: Model, at: Vector3): BasePart
	local rock = part(model, "Rock", Vector3.new(4, 2.6, 3.6), CFrame.new(at + Vector3.new(0, 1.3, 0)) * CFrame.Angles(0, math.rad(-15), math.rad(4)), Color3.fromRGB(120, 125, 140), Enum.Material.Slate)
	for i, offset in ipairs({ Vector3.new(-0.8, 0, 0.3), Vector3.new(0.7, 0, -0.4), Vector3.new(0.1, 0, 0.9) }) do
		local ice = part(model, "Ice", Vector3.new(0.9, 1.2 + i * 0.4, 0.9), CFrame.new(at + offset + Vector3.new(0, 2.9 + i * 0.2, 0)) * CFrame.Angles(0, math.rad(45), math.rad(i * 8 - 12)), Config.Ingredients.Frost.color, Enum.Material.Ice)
		ice.Transparency = 0.1
	end
	return rock
end

-- Where the 12 spots go (3 of each ingredient), spread around the Gathering Grounds
local SPOT_LAYOUT = {
	{ "Goo", Vector3.new(-28, 0, 54) },
	{ "Goo", Vector3.new(-10, 0, 84) },
	{ "Goo", Vector3.new(22, 0, 94) },
	{ "Spark", Vector3.new(26, 0, 52) },
	{ "Spark", Vector3.new(-30, 0, 92) },
	{ "Spark", Vector3.new(4, 0, 66) },
	{ "Fluff", Vector3.new(-18, 0, 68) },
	{ "Fluff", Vector3.new(30, 0, 74) },
	{ "Fluff", Vector3.new(-4, 0, 98) },
	{ "Frost", Vector3.new(14, 0, 80) },
	{ "Frost", Vector3.new(-34, 0, 72) },
	{ "Frost", Vector3.new(34, 0, 96) },
}

-- Returns a table of the important pieces other scripts need.
function WorldBuilder.Build()
	local old = workspace:FindFirstChild("CreatureLab")
	if old then
		old:Destroy()
	end

	local lab = Instance.new("Folder")
	lab.Name = "CreatureLab"
	lab.Parent = workspace

	-- Floor + walls (room is 80 x 80, front side open toward the spawn)
	part(lab, "Floor", Vector3.new(80, 1, 80), CFrame.new(0, -0.5, 0), LAB_WHITE)
	for x = -35, 35, 10 do
		part(lab, "FloorStripe", Vector3.new(0.3, 0.05, 80), CFrame.new(x + 5, 0.01, 0), LAB_GREY)
	end
	part(lab, "BackWall", Vector3.new(80, 14, 1), CFrame.new(0, 7, -40), LAB_WHITE)
	part(lab, "LeftWall", Vector3.new(1, 14, 80), CFrame.new(-40, 7, 0), LAB_WHITE)
	part(lab, "RightWall", Vector3.new(1, 14, 80), CFrame.new(40, 7, 0), LAB_WHITE)
	part(lab, "NeonTrim", Vector3.new(80, 0.4, 0.2), CFrame.new(0, 10, -39.4), NEON_PINK, Enum.Material.Neon)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(0, -0.45, 28)
	spawn.Anchored = true
	spawn.Color = NEON_BLUE
	spawn.Material = Enum.Material.Neon
	spawn.Transparency = 0.4
	spawn.Duration = 0
	spawn.Parent = lab

	sign(lab, "TitleSign", "CREATURE LAB", CFrame.new(0, 11.5, -39.3), Vector3.new(30, 4, 0.4), Color3.fromRGB(120, 255, 160))

	-------------------------------------------------------------------------
	-- Station 1: Experiment bench (DNA Splicer)
	-------------------------------------------------------------------------
	local bench = Instance.new("Model")
	bench.Name = "ExperimentBench"
	bench.Parent = lab
	local benchTop = part(bench, "Top", Vector3.new(10, 1, 5), CFrame.new(-14, 3, -6), METAL, Enum.Material.DiamondPlate)
	part(bench, "Base", Vector3.new(9, 2.5, 4), CFrame.new(-14, 1.25, -6), LAB_GREY)
	-- glowing helix decoration
	for i = 0, 7 do
		local angle = i * math.rad(45)
		local y = 4 + i * 0.5
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 0.9
		part(bench, "HelixA", Vector3.new(0.5, 0.5, 0.5), CFrame.new(Vector3.new(-14, y, -6) + offset), NEON_GREEN, Enum.Material.Neon, Enum.PartType.Ball)
		part(bench, "HelixB", Vector3.new(0.5, 0.5, 0.5), CFrame.new(Vector3.new(-14, y, -6) - offset), NEON_PINK, Enum.Material.Neon, Enum.PartType.Ball)
	end
	for _, x in ipairs({ -17, -11 }) do
		local beaker = cylinder(bench, "Beaker", 1.6, 1, Vector3.new(x, 4.3, -5.5), NEON_BLUE, Enum.Material.Glass)
		beaker.Transparency = 0.3
	end
	sign(bench, "BenchSign", "DNA SPLICER", CFrame.new(-14, 9, -8.4), Vector3.new(9, 2, 0.3), NEON_GREEN)
	local experimentPrompt = prompt(benchTop, "Start Experiment", "DNA Splicer")

	-------------------------------------------------------------------------
	-- Station 2: Spark Starter (reveal machine)
	-------------------------------------------------------------------------
	local spark = Instance.new("Model")
	spark.Name = "SparkStarter"
	spark.Parent = lab
	cylinder(spark, "Base", 1, 7, Vector3.new(14, 0.5, -8), METAL, Enum.Material.DiamondPlate)
	cylinder(spark, "Column", 7, 1.6, Vector3.new(14, 4.5, -8), LAB_GREY, Enum.Material.Metal)
	for i = 1, 4 do
		cylinder(spark, "CoilRing", 0.4, 2.6, Vector3.new(14, 2 + i * 1.4, -8), Color3.fromRGB(255, 170, 60), Enum.Material.Neon)
	end
	local coilTop = part(spark, "CoilTop", Vector3.new(2.4, 2.4, 2.4), CFrame.new(14, 9, -8), NEON_PINK, Enum.Material.Neon, Enum.PartType.Ball)
	local pad = cylinder(spark, "RevealPad", 0.5, 8, Vector3.new(14, 0.25, 0), NEON_BLUE, Enum.Material.Neon)
	pad.Transparency = 0.2
	sign(spark, "SparkSign", "SPARK STARTER", CFrame.new(14, 12, -11.5), Vector3.new(10, 2, 0.3), Color3.fromRGB(255, 200, 80))
	local padLight = Instance.new("PointLight")
	padLight.Color = Color3.fromRGB(200, 220, 255)
	padLight.Range = 18
	padLight.Brightness = 0
	padLight.Parent = pad

	-------------------------------------------------------------------------
	-- Station 3: Supply shelf (ingredient shop)
	-------------------------------------------------------------------------
	local shelf = Instance.new("Model")
	shelf.Name = "SupplyShelf"
	shelf.Parent = lab
	local shelfBody = part(shelf, "Shelf", Vector3.new(12, 8, 2), CFrame.new(-26, 4, -37), LAB_GREY)
	for row = 0, 1 do
		part(shelf, "Board", Vector3.new(12, 0.3, 2.4), CFrame.new(-26, 2.5 + row * 3, -36.3), METAL)
		for i, id in ipairs(Config.IngredientOrder) do
			local jar = cylinder(shelf, "Jar", 1.6, 1.2, Vector3.new(-30.5 + i * 1.8 + row * 0.6, 3.5 + row * 3, -36), Config.Ingredients[id].color, Enum.Material.Neon)
			jar.Transparency = 0.15
		end
	end
	sign(shelf, "ShopSign", "SUPPLIES", CFrame.new(-26, 9.5, -37.9), Vector3.new(8, 2, 0.3), Color3.fromRGB(255, 220, 120))
	local shopPrompt = prompt(shelfBody, "Buy Ingredients", "Supply Shelf")

	-------------------------------------------------------------------------
	-- Station 4: Assembly Bay (build your own creature)
	-------------------------------------------------------------------------
	local bay = Instance.new("Model")
	bay.Name = "AssemblyBay"
	bay.Parent = lab
	local bayCenter = Vector3.new(-24, 0, 12)
	cylinder(bay, "Platform", 1, 12, bayCenter + Vector3.new(0, 0.5, 0), METAL, Enum.Material.DiamondPlate)
	local turntable = cylinder(bay, "Turntable", 0.4, 6, bayCenter + Vector3.new(0, 1.2, 0), NEON_PINK, Enum.Material.Neon)
	turntable.Transparency = 0.3
	-- two robotic arms leaning over the turntable
	for _, side in ipairs({ -1, 1 }) do
		local base = bayCenter + Vector3.new(side * 5, 0, -2)
		part(bay, "ArmBase", Vector3.new(1.6, 6, 1.6), CFrame.new(base + Vector3.new(0, 3, 0)), LAB_GREY, Enum.Material.Metal)
		part(bay, "Arm", Vector3.new(4, 0.8, 0.8), CFrame.new(base + Vector3.new(-side * 1.8, 6.2, 0)) * CFrame.Angles(0, 0, math.rad(side * 20)), METAL, Enum.Material.Metal)
		part(bay, "Claw", Vector3.new(0.8, 0.8, 0.8), CFrame.new(base + Vector3.new(-side * 3.6, 5.4, 0)), NEON_GREEN, Enum.Material.Neon, Enum.PartType.Ball)
	end
	sign(bay, "BaySign", "ASSEMBLY BAY", CFrame.new(bayCenter + Vector3.new(0, 10, -5)), Vector3.new(10, 2, 0.3), Color3.fromRGB(255, 120, 210))
	local assemblyPrompt = prompt(turntable, "Build a Creature", "Assembly Bay")

	-------------------------------------------------------------------------
	-- Station 5: Bio-Gel Mixer (unlock colors)
	-------------------------------------------------------------------------
	local mixer = Instance.new("Model")
	mixer.Name = "BioGelMixer"
	mixer.Parent = lab
	local mixerCenter = Vector3.new(26, 0, 16)
	local mixerTable = part(mixer, "Table", Vector3.new(10, 1, 5), CFrame.new(mixerCenter + Vector3.new(0, 3, 0)), METAL, Enum.Material.DiamondPlate)
	part(mixer, "TableBase", Vector3.new(9, 2.5, 4), CFrame.new(mixerCenter + Vector3.new(0, 1.25, 0)), LAB_GREY)
	for i, id in ipairs(Config.GelMixer.bottleOrder) do
		local bottle = cylinder(mixer, "Bottle", 1.6, 0.9, mixerCenter + Vector3.new(-4.3 + i * 1.25, 4.3, -1.2), Config.GelMixer.bottles[id].color, Enum.Material.Glass)
		bottle.Transparency = 0.15
	end
	local beaker = cylinder(mixer, "Beaker", 2.6, 2.4, mixerCenter + Vector3.new(0, 4.8, 1), Color3.fromRGB(200, 230, 255), Enum.Material.Glass)
	beaker.Transparency = 0.5
	local gel = cylinder(mixer, "Gel", 1.2, 2.1, mixerCenter + Vector3.new(0, 4.2, 1), NEON_PINK, Enum.Material.Neon)
	gel.Transparency = 0.2
	sign(mixer, "MixerSign", "BIO-GEL MIXER", CFrame.new(mixerCenter + Vector3.new(0, 9, -3)), Vector3.new(10, 2, 0.3), Color3.fromRGB(120, 230, 255))
	local mixerPrompt = prompt(mixerTable, "Mix Colors", "Bio-Gel Mixer")

	-------------------------------------------------------------------------
	-- Gathering Grounds: outside the lab's open front (z 40 to 104)
	-------------------------------------------------------------------------
	local grounds = Instance.new("Folder")
	grounds.Name = "GatheringGrounds"
	grounds.Parent = lab
	part(grounds, "Grass", Vector3.new(80, 1, 64), CFrame.new(0, -0.5, 72), Color3.fromRGB(110, 190, 100), Enum.Material.Grass)
	part(grounds, "Path", Vector3.new(8, 0.1, 30), CFrame.new(0, 0.02, 52), Color3.fromRGB(200, 185, 150), Enum.Material.Sand)
	for _, x in ipairs({ -40, 40 }) do
		part(grounds, "Fence", Vector3.new(1, 3, 64), CFrame.new(x, 1.5, 72), Color3.fromRGB(150, 110, 70), Enum.Material.Wood)
	end
	part(grounds, "Fence", Vector3.new(80, 3, 1), CFrame.new(0, 1.5, 104), Color3.fromRGB(150, 110, 70), Enum.Material.Wood)
	sign(grounds, "GroundsSign", "GATHERING GROUNDS", CFrame.new(0, 7, 103.6), Vector3.new(20, 3, 0.4), Color3.fromRGB(180, 255, 170), Enum.NormalId.Front)

	local spots = {}
	for i, entry in ipairs(SPOT_LAYOUT) do
		local kind, at = entry[1], entry[2]
		local model = Instance.new("Model")
		model.Name = kind .. "Spot" .. i
		model.Parent = grounds
		local holder = SpotBuilders[kind](model, at)
		model.PrimaryPart = holder
		local info = Config.Gathering.spots[kind]
		local spotPrompt = prompt(holder, info.action, info.name)
		spotPrompt.MaxActivationDistance = 10
		table.insert(spots, { id = i, kind = kind, model = model, prompt = spotPrompt, holder = holder })
	end

	-------------------------------------------------------------------------
	-- Plaza board: shows the server's latest discoveries
	-------------------------------------------------------------------------
	local _, boardLabel = sign(lab, "DiscoveryBoard", "LATEST DISCOVERIES\n\nNothing yet. Be the first!", CFrame.new(26, 6, -39.3), Vector3.new(16, 9, 0.4), Color3.fromRGB(220, 230, 255))
	boardLabel.TextXAlignment = Enum.TextXAlignment.Left
	boardLabel.TextYAlignment = Enum.TextYAlignment.Top
	boardLabel.Font = Enum.Font.GothamBold

	return {
		folder = lab,
		experimentPrompt = experimentPrompt,
		shopPrompt = shopPrompt,
		assemblyPrompt = assemblyPrompt,
		mixerPrompt = mixerPrompt,
		spots = spots,
		coilTop = coilTop,
		pad = pad,
		padLight = padLight,
		boardLabel = boardLabel,
	}
end

return WorldBuilder
