-- Config: every tunable number and all game content lives here.
-- Change values here first when balancing; the rest of the code reads from this file.

local Config = {}

---------------------------------------------------------------------------
-- Economy
---------------------------------------------------------------------------
Config.StartingCoins = 50
Config.StartingIngredients = { Goo = 3, Spark = 3, Fluff = 3, Frost = 3 }
Config.MaxStorage = 20 -- creatures a player can keep
Config.FirstDiscoveryBonus = 25 -- coins for discovering a creature the first time
Config.MinExperimentSeconds = 2.5 -- server rejects experiments finished faster than this

---------------------------------------------------------------------------
-- Ingredients
---------------------------------------------------------------------------
Config.IngredientOrder = { "Goo", "Spark", "Fluff", "Frost" }

Config.Ingredients = {
	Goo = { name = "Goo Sample", color = Color3.fromRGB(110, 220, 90), price = 10 },
	Spark = { name = "Spark Cell", color = Color3.fromRGB(255, 214, 60), price = 10 },
	Fluff = { name = "Fluff Fiber", color = Color3.fromRGB(255, 150, 200), price = 10 },
	Frost = { name = "Frost Crystal", color = Color3.fromRGB(120, 190, 255), price = 10 },
}

---------------------------------------------------------------------------
-- Rarity
---------------------------------------------------------------------------
Config.Rarities = {
	Common = { color = Color3.fromRGB(200, 200, 200), sellValue = 8 },
	Uncommon = { color = Color3.fromRGB(90, 220, 120), sellValue = 15 },
	Rare = { color = Color3.fromRGB(80, 160, 255), sellValue = 30 },
	Epic = { color = Color3.fromRGB(190, 100, 255), sellValue = 60 },
	Mythic = { color = Color3.fromRGB(255, 90, 90), sellValue = 150 },
}
Config.ShinySellMultiplier = 5

---------------------------------------------------------------------------
-- Grades: the average mini-game score (0-100) sets the grade
---------------------------------------------------------------------------
Config.Grades = {
	-- checked top to bottom; first one whose minScore is met wins
	{ id = "Perfect", minScore = 85, shinyChance = 0.10, quirkChance = 0.0, coins = 20, color = Color3.fromRGB(255, 215, 80) },
	{ id = "Good", minScore = 50, shinyChance = 0.03, quirkChance = 0.15, coins = 10, color = Color3.fromRGB(110, 220, 120) },
	{ id = "Sloppy", minScore = 0, shinyChance = 0.01, quirkChance = 1.0, coins = 5, color = Color3.fromRGB(255, 140, 90) },
}

function Config.GradeFor(score: number)
	for _, grade in ipairs(Config.Grades) do
		if score >= grade.minScore then
			return grade
		end
	end
	return Config.Grades[#Config.Grades]
end

Config.ShinyTint = Color3.fromRGB(255, 215, 90)

---------------------------------------------------------------------------
-- Creatures
-- shape: "Ball" or "Block"
-- features: any of "Legs", "Ears", "Tail", "Spikes", "Crown", "Glow", "Ice"
-- quirk.fx: "Particles" (uses quirk.color) or "Shiver"
---------------------------------------------------------------------------
Config.CreatureOrder = { "Blorp", "Zaplet", "Puffkin", "Chillbit", "Fizzlegoo", "Cloudpup", "GummyPuff", "StaticFluff", "GlacierBlob", "Thunderflake" }

Config.Creatures = {
	Blorp = {
		name = "Blorp",
		recipe = { "Goo", "Goo" },
		rarity = "Common",
		color = Color3.fromRGB(110, 220, 90),
		shape = "Ball",
		size = Vector3.new(2.6, 2.6, 2.6),
		features = {},
		trait = "Bounces when happy",
		quirk = { text = "Leaves little slime drips", fx = "Particles", color = Color3.fromRGB(90, 200, 70) },
	},
	Zaplet = {
		name = "Zaplet",
		recipe = { "Spark", "Spark" },
		rarity = "Common",
		color = Color3.fromRGB(255, 214, 60),
		shape = "Block",
		size = Vector3.new(1.8, 1.8, 1.8),
		features = { "Tail", "Legs" },
		trait = "Crackles when petted",
		quirk = { text = "Sneezes sparks", fx = "Particles", color = Color3.fromRGB(255, 240, 120) },
	},
	Puffkin = {
		name = "Puffkin",
		recipe = { "Fluff", "Fluff" },
		rarity = "Common",
		color = Color3.fromRGB(255, 160, 205),
		shape = "Ball",
		size = Vector3.new(2.4, 2.4, 2.4),
		features = { "Legs" },
		trait = "Floats for a second when it jumps",
		quirk = { text = "Sheds fluff everywhere", fx = "Particles", color = Color3.fromRGB(255, 200, 230) },
	},
	Chillbit = {
		name = "Chillbit",
		recipe = { "Frost", "Frost" },
		rarity = "Common",
		color = Color3.fromRGB(150, 205, 255),
		shape = "Block",
		size = Vector3.new(2, 2, 2),
		features = { "Ice" },
		trait = "Leaves frost on the floor",
		quirk = { text = "Shivers nonstop", fx = "Shiver" },
	},
	Fizzlegoo = {
		name = "Fizzlegoo",
		recipe = { "Goo", "Spark" },
		rarity = "Uncommon",
		color = Color3.fromRGB(170, 255, 80),
		shape = "Ball",
		size = Vector3.new(2.6, 2.6, 2.6),
		features = { "Glow" },
		trait = "Glows in the dark",
		quirk = { text = "Hiccups bubbles", fx = "Particles", color = Color3.fromRGB(220, 255, 180) },
	},
	Cloudpup = {
		name = "Cloudpup",
		recipe = { "Fluff", "Frost" },
		rarity = "Uncommon",
		color = Color3.fromRGB(225, 240, 255),
		shape = "Block",
		size = Vector3.new(2.2, 1.8, 2.6),
		features = { "Ears", "Legs", "Tail" },
		trait = "Leaves snowflakes behind",
		quirk = { text = "Melts a little when happy", fx = "Particles", color = Color3.fromRGB(170, 210, 255) },
	},
	StaticFluff = {
		name = "Static Fluff",
		recipe = { "Fluff", "Spark" },
		rarity = "Rare",
		color = Color3.fromRGB(255, 120, 190),
		shape = "Ball",
		size = Vector3.new(2.4, 2.4, 2.4),
		features = { "Spikes", "Legs" },
		trait = "Sticks to walls",
		quirk = { text = "Zaps whoever pets it", fx = "Particles", color = Color3.fromRGB(255, 255, 140) },
	},
	GlacierBlob = {
		name = "Glacier Blob",
		recipe = { "Goo", "Frost" },
		rarity = "Rare",
		color = Color3.fromRGB(100, 210, 190),
		shape = "Ball",
		size = Vector3.new(2.8, 2.8, 2.8),
		features = { "Crown" },
		trait = "Slides instead of walking",
		quirk = { text = "Cracks when it sneezes", fx = "Particles", color = Color3.fromRGB(230, 250, 255) },
	},
	GummyPuff = {
		name = "Gummy Puff",
		recipe = { "Goo", "Fluff" },
		rarity = "Uncommon",
		color = Color3.fromRGB(255, 130, 160),
		shape = "Ball",
		size = Vector3.new(2.4, 2.4, 2.4),
		features = { "Ears", "Legs" },
		trait = "Squishes flat when hugged",
		quirk = { text = "Sticks to its own feet", fx = "Shiver" },
	},
	Thunderflake = {
		name = "Thunderflake",
		recipe = { "Spark", "Frost" },
		rarity = "Rare",
		color = Color3.fromRGB(170, 160, 255),
		shape = "Block",
		size = Vector3.new(2, 2, 2),
		features = { "Spikes", "Glow" },
		trait = "Makes tiny snow-storms with lightning",
		quirk = { text = "Static-frizzes everything nearby", fx = "Particles", color = Color3.fromRGB(210, 230, 255) },
	},
}

---------------------------------------------------------------------------
-- Recipes: built automatically from the creature list (order doesn't matter)
---------------------------------------------------------------------------
function Config.RecipeKey(a: string, b: string): string
	if a > b then
		a, b = b, a
	end
	return a .. "+" .. b
end

Config.Recipes = {}
for id, creature in pairs(Config.Creatures) do
	Config.Recipes[Config.RecipeKey(creature.recipe[1], creature.recipe[2])] = id
end

function Config.CreatureForRecipe(a: string, b: string): string?
	return Config.Recipes[Config.RecipeKey(a, b)]
end

function Config.SellValue(creatureId: string, shiny: boolean): number
	local creature = Config.Creatures[creatureId]
	local value = Config.Rarities[creature.rarity].sellValue
	if shiny then
		value *= Config.ShinySellMultiplier
	end
	return value
end

---------------------------------------------------------------------------
-- Mini-game tuning
---------------------------------------------------------------------------
Config.DnaSplicer = {
	pieces = 5,
	seconds = 10,
}

Config.SparkStarter = {
	seconds = 8, -- time limit before it auto-fires
	chargeSpeed = 0.9, -- meter units per second (meter runs 0 -> 1 -> 0)
	zoneWidth = 0.10,
	zoneMin = 0.60, -- sweet spot center is random between these
	zoneMax = 0.85,
}

return Config
