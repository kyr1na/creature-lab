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

-- Saving / session locking (stops the same player's data being open in two servers at once)
Config.Saving = {
	autosaveSeconds = 120, -- each autosave also refreshes this server's claim on the data
	lockTimeout = 600, -- a claim not refreshed for this long belongs to a crashed server and can be taken
	lockAttempts = 4, -- tries to claim the data when joining; the last try takes over a stuck claim
	lockRetrySeconds = 5, -- wait between tries (gives the old server time to save and let go)
}

---------------------------------------------------------------------------
-- Ingredients
---------------------------------------------------------------------------
Config.IngredientOrder = { "Goo", "Spark", "Fluff", "Frost" }

-- icon: the shape drawn in code (Droplet / Bolt / Cloud / Snowflake).
-- image: optional uploaded image ("rbxassetid://123..."). When set, it replaces the drawn icon.
Config.Ingredients = {
	Goo = { name = "Goo Sample", color = Color3.fromRGB(110, 220, 90), price = 10, icon = "Droplet", image = "" },
	Spark = { name = "Spark Cell", color = Color3.fromRGB(255, 214, 60), price = 10, icon = "Bolt", image = "" },
	Fluff = { name = "Fluff Fiber", color = Color3.fromRGB(255, 150, 200), price = 10, icon = "Cloud", image = "" },
	Frost = { name = "Frost Crystal", color = Color3.fromRGB(120, 190, 255), price = 10, icon = "Snowflake", image = "" },
}

---------------------------------------------------------------------------
-- Gathering: free ingredients from spots in the Gathering Grounds outside the lab.
-- Each ingredient has its own 2-3 second micro-game.
---------------------------------------------------------------------------
Config.Gathering = {
	-- what each ingredient's spot is called and which micro-game it uses
	spots = {
		Goo = { name = "Slime Puddle", game = "Scoop", action = "Scoop" },
		Spark = { name = "Spark Crystals", game = "Flash", action = "Catch Spark" },
		Fluff = { name = "Fluff Bush", game = "Pluck", action = "Pluck" },
		Frost = { name = "Frost Rock", game = "Chip", action = "Chip" },
	},
	respawnSeconds = 75, -- a used spot comes back after this long
	claimSeconds = 12, -- how long a spot is reserved for the player gathering it
	maxDistance = 16, -- studs; must be standing near the spot
	minSeconds = 0.8, -- server rejects a micro-game finished faster than this
	successScore = 40, -- micro-game score needed to get anything
	bonusScore = 85, -- score for the bonus ingredient
	baseAmount = 1,
	bonusAmount = 1,
	rareChance = 0.10, -- chance a spot comes back RARE (glows gold)
	rareMultiplier = 3, -- rare spots give 3x ingredients...
	rareCoins = 15, -- ...plus some Lab Coins

	-- micro-game tuning
	Scoop = { growSeconds = 1.7, target = 0.78, band = 0.09 }, -- bubble grows; tap when it fills the ring
	Flash = { minDelay = 0.7, maxDelay = 1.8, window = 0.5 }, -- tap within `window` seconds of the flash
	Pluck = { speed = 0.9, zoneWidth = 0.18, zoneMin = 0.55, zoneMax = 0.8 }, -- hold, release in the zone
	Chip = { seconds = 3, taps = 10 }, -- tap this many times before time runs out
}

---------------------------------------------------------------------------
-- Trading (creatures + ingredients between players; no coins, to keep it fair and safe)
---------------------------------------------------------------------------
Config.Trading = {
	maxCreatures = 6, -- per side
	maxIngredient = 50, -- per ingredient per side
	countdownSeconds = 3, -- after both accept; any change cancels it
	requestSeconds = 20, -- how long a trade request stays open
	requestCooldown = 4, -- seconds between requests from one player
}

-- Each ingredient also gives body parts a style + material in the Assembly Bay
Config.StyleMaterials = {
	Goo = Enum.Material.SmoothPlastic,
	Spark = Enum.Material.Neon,
	Fluff = Enum.Material.Fabric,
	Frost = Enum.Material.Ice,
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
-- Assembly Bay: body parts + creations
-- A part is a style (ingredient) + slot, e.g. "Spark:Top" = Bolt Horns.
-- Experiments unlock parts; the grade picks the variant (Sloppy -> Mutated, etc).
---------------------------------------------------------------------------
Config.PartSlots = { "Eyes", "Top", "Back", "Tail", "Legs" }
Config.SlotNames = { Eyes = "Eyes", Top = "Head", Back = "Back", Tail = "Tail", Legs = "Legs" }

Config.PartNames = {
	Goo = { Eyes = "Jelly Stalk Eyes", Top = "Drip Antenna", Back = "Bubble Lumps", Tail = "Drippy Tail", Legs = "Blob Feet" },
	Spark = { Eyes = "Neon Visor", Top = "Bolt Horns", Back = "Coil Fins", Tail = "Zigzag Tail", Legs = "Spring Legs" },
	Fluff = { Eyes = "Button Eyes", Top = "Puff Ears", Back = "Cotton Wings", Tail = "Pom-pom Tail", Legs = "Fuzzy Paws" },
	Frost = { Eyes = "Crystal Eyes", Top = "Icicle Crown", Back = "Crystal Wings", Tail = "Icicle Tail", Legs = "Crystal Legs" },
}

Config.PartVariants = { "Normal", "Mutated", "Shiny" }
Config.PartVariantForGrade = { Sloppy = "Mutated", Good = "Normal", Perfect = "Shiny" }

Config.PartSizes = { 0.8, 1, 1.25 } -- index 1..3 = S, M, L
Config.PartSizeNames = { "S", "M", "L" }

Config.StarterParts = { "Goo:Eyes", "Fluff:Top" } -- every player starts with these (Normal)

-- Colors players can paint creations with (stored as index numbers).
-- 1-6 are free. 7-14 are unlocked by mixing them at the Bio-Gel Mixer; their exact colors are
-- calculated from their gel recipes (see Config.GelMixer), so every target can be matched exactly.
Config.Palette = {
	Color3.fromRGB(110, 220, 90), -- 1 slime green
	Color3.fromRGB(255, 214, 60), -- 2 spark yellow
	Color3.fromRGB(255, 150, 200), -- 3 bubblegum
	Color3.fromRGB(120, 190, 255), -- 4 ice blue
	Color3.fromRGB(245, 245, 250), -- 5 lab white
	Color3.fromRGB(70, 75, 95), -- 6 midnight
	-- 7-14 filled in from Config.GelMixer.recipes below
}
Config.PaletteNames = { "Slime Green", "Spark Yellow", "Bubblegum", "Ice Blue", "Lab White", "Midnight" }
Config.StarterColors = { 1, 2, 3, 4, 5, 6 }

---------------------------------------------------------------------------
-- Bio-Gel Mixer: pour gels into a beaker to match a target color and unlock it.
-- The mixed color is the average of the poured gels, weighted by how much of each was poured.
---------------------------------------------------------------------------
Config.GelMixer = {
	-- bottles you can pour (ingredient gels + two free tints)
	bottleOrder = { "Goo", "Spark", "Fluff", "Frost", "White", "Shadow" },
	bottles = {
		Goo = { name = "Goo Gel", color = Color3.fromRGB(110, 220, 90) },
		Spark = { name = "Spark Gel", color = Color3.fromRGB(255, 214, 60) },
		Fluff = { name = "Fluff Gel", color = Color3.fromRGB(255, 150, 200) },
		Frost = { name = "Frost Gel", color = Color3.fromRGB(120, 190, 255) },
		White = { name = "Bright Tint", color = Color3.fromRGB(255, 255, 255) },
		Shadow = { name = "Shadow Tint", color = Color3.fromRGB(55, 55, 75) },
	},
	-- palette index -> name + the exact gel recipe that makes it.
	-- A mix attempt costs the ingredient gels in the recipe (tints are free).
	recipes = {
		[7] = { name = "Mint", mix = { Goo = 1, Frost = 1 } },
		[8] = { name = "Lime", mix = { Goo = 1, Spark = 1 } },
		[9] = { name = "Lavender", mix = { Fluff = 1, Frost = 1 } },
		[10] = { name = "Coral", mix = { Fluff = 2, Spark = 1 } },
		[11] = { name = "Peach", mix = { Spark = 1, Fluff = 1, White = 1 } },
		[12] = { name = "Sky", mix = { Frost = 1, White = 1 } },
		[13] = { name = "Forest", mix = { Goo = 2, Shadow = 1 } },
		[14] = { name = "Plum", mix = { Fluff = 1, Frost = 1, Shadow = 1 } },
	},
	pourRate = 1.2, -- units per second while holding a bottle
	maxUnits = 8, -- beaker capacity
	seconds = 20, -- time limit for one mix
	minSeconds = 1.5, -- server rejects faster mixes
	scorePerDistance = 300, -- score = 100 - colorDistance * this (distance is 0..1.73)
	unlockScore = 75, -- match needed to unlock the color
	perfectScore = 92,
	perfectCoins = 10,
}

-- Mixes gels: amounts = { Goo = 1.5, White = 0.5, ... } -> Color3 (nil if the beaker is empty)
function Config.MixGel(amounts): Color3?
	local r, g, b, total = 0, 0, 0, 0
	for id, units in pairs(amounts) do
		local bottle = Config.GelMixer.bottles[id]
		if bottle and units > 0 then
			r += bottle.color.R * units
			g += bottle.color.G * units
			b += bottle.color.B * units
			total += units
		end
	end
	if total <= 0 then
		return nil
	end
	return Color3.new(r / total, g / total, b / total)
end

-- How close a mix is to a target: 0..100
function Config.GelScore(mixed: Color3?, target: Color3): number
	if not mixed then
		return 0
	end
	local dr, dg, db = mixed.R - target.R, mixed.G - target.G, mixed.B - target.B
	local distance = math.sqrt(dr * dr + dg * dg + db * db)
	return math.clamp(100 - distance * Config.GelMixer.scorePerDistance, 0, 100)
end

-- What a mix attempt costs: the ingredient gels in the recipe (tints are free)
function Config.GelCost(paletteIndex: number): { [string]: number }
	local cost = {}
	local recipe = Config.GelMixer.recipes[paletteIndex]
	for id, units in pairs(recipe and recipe.mix or {}) do
		if Config.Ingredients[id] then
			cost[id] = units
		end
	end
	return cost
end

-- Fill in palette colors 7-14 from their recipes
for index, recipe in pairs(Config.GelMixer.recipes) do
	Config.Palette[index] = Config.MixGel(recipe.mix) :: Color3
	Config.PaletteNames[index] = recipe.name
end

Config.Assembly = {
	cost = 25, -- Lab Coins to bring a creation to life
	sellValue = 20,
	maxNameLength = 20,
	quirkBelowSpark = 50, -- spark score under this = the creation comes out quirky
	-- Stability: starts at base, parts lower it. Low stability = smaller spark zones.
	stabilityBase = 100,
	stabilityPerPart = 8,
	stabilityOffStyle = 10, -- part style that isn't one of the body's own ingredients
	stabilityLarge = 4, -- per L-sized part
	stabilityMutated = 5, -- per mutated part
	stabilityShinyBonus = 4, -- per shiny part (shiny parts are well made)
	stabilityMin = 15,
	stabilityMax = 100,
}

function Config.PartKey(style: string, slot: string): string
	return style .. ":" .. slot
end

function Config.PartName(style: string, slot: string, variant: string?): string
	local name = Config.PartNames[style][slot]
	if variant and variant ~= "Normal" then
		name = variant .. " " .. name
	end
	return name
end

---------------------------------------------------------------------------
-- Mini-game tuning
---------------------------------------------------------------------------
-- DNA Splicer: genes scroll right-to-left; tap when one is inside the splice zone.
-- All positions/speeds are fractions of the track width.
Config.DnaSplicer = {
	genes = 8,
	spacing = 0.30, -- gap between genes
	startSpeed = 0.42, -- track widths per second
	speedUp = 0.035, -- added after each gene, so it gets faster
	zoneCenter = 0.28, -- where the splice zone sits on the track
	zoneHalf = 0.075, -- half-width of the zone (a "Good" hit)
	perfectHalf = 0.028, -- half-width of the inner "Perfect" band
	perfectPoints = 100,
	goodPoints = 60,
	goldenChance = 0.15, -- chance each gene is a golden gene
	goldenMultiplier = 1.5,
	comboStep = 0.05, -- bonus per combo step
	comboMax = 0.25, -- max combo bonus
}

-- Spark Starter: 3 pulses. Hold to charge (0 -> 1), release in the green zone.
-- Reaching the end of the meter = OVERCHARGE (that pulse scores 0).
Config.SparkStarter = {
	pulses = 3,
	pulseSeconds = 6, -- time limit per pulse before it fizzles
	speeds = { 0.55, 0.70, 0.85 }, -- meter units per second, per pulse
	zoneWidths = { 0.14, 0.10, 0.07 }, -- sweet spot shrinks each pulse
	zoneMin = 0.40, -- sweet spot center is random between these
	zoneMax = 0.85,
}

---------------------------------------------------------------------------
-- Sounds
-- These use sounds that ship with Roblox Studio so they work with no uploads.
-- Swap any of them for Creator Store sounds ("rbxassetid://123...") to upgrade.
-- A sound that fails to load just stays silent.
---------------------------------------------------------------------------
Config.Sounds = {
	Tap = { id = "rbxasset://sounds/button.wav", volume = 0.5 },
	Hit = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.6 },
	Miss = { id = "rbxasset://sounds/clickfast.wav", volume = 0.6 },
	Golden = { id = "rbxasset://sounds/victory.wav", volume = 0.5 },
	Charge = { id = "rbxasset://sounds/button.wav", volume = 0.35 },
	Overcharge = { id = "rbxasset://sounds/splat.wav", volume = 0.8 },
	Zap = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.8 },
	Thunder = { id = "rbxasset://sounds/HalloweenThunder.wav", volume = 0.7 },
	Reveal = { id = "rbxasset://sounds/victory.wav", volume = 0.6 },
	Coins = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.5 },
}

return Config
