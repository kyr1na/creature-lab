-- Creations: rules for player-designed creatures (Assembly Bay).
-- Shared so the client preview and the server agree on stability and validity.
--
-- A design is plain data (cheap to save and trade):
-- {
--   body = "Blorp",                       -- a discovered species (gives the body shape)
--   parts = { Eyes = { style = "Goo", variant = "Normal", size = 2 }, ... },
--   primary = 1, secondary = 4,           -- Config.Palette indexes
--   name = "Sir Wobbles",
-- }

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Creations = {}

function Creations.BodyStyles(bodyId: string): { [string]: boolean }
	local styles = {}
	local def = Config.Creatures[bodyId]
	if def then
		for _, ingredient in ipairs(def.recipe) do
			styles[ingredient] = true
		end
	end
	return styles
end

function Creations.Stability(design): number
	local cfg = Config.Assembly
	local value = cfg.stabilityBase
	local bodyStyles = Creations.BodyStyles(design.body)
	for _, part in pairs(design.parts or {}) do
		value -= cfg.stabilityPerPart
		if not bodyStyles[part.style] then
			value -= cfg.stabilityOffStyle
		end
		if part.size == 3 then
			value -= cfg.stabilityLarge
		end
		if part.variant == "Mutated" then
			value -= cfg.stabilityMutated
		elseif part.variant == "Shiny" then
			value += cfg.stabilityShinyBonus
		end
	end
	return math.clamp(value, cfg.stabilityMin, cfg.stabilityMax)
end

-- How much the Spark Starter's green zones are scaled for this stability (low = harder)
function Creations.ZoneScale(stability: number): number
	return 0.55 + (stability / 100) * 0.6
end

local function isPaletteIndex(value: any): boolean
	return typeof(value) == "number" and value % 1 == 0 and value >= 1 and value <= #Config.Palette
end

-- Checks a design against what the player owns. Returns a clean copy, or nil + reason.
-- `data` is the player's saved data (needs .log and .parts). Name filtering is done by the server.
function Creations.Validate(design: any, data: any): (any?, string?)
	if typeof(design) ~= "table" then
		return nil, "Invalid design."
	end
	local body = design.body
	if typeof(body) ~= "string" or not Config.Creatures[body] then
		return nil, "Pick a body."
	end
	if not data.log[body] then
		return nil, "You haven't discovered that body yet."
	end

	local clean = { body = body, parts = {} }
	if typeof(design.parts) == "table" then
		for _, slot in ipairs(Config.PartSlots) do
			local part = design.parts[slot]
			if part ~= nil then
				if typeof(part) ~= "table" then
					return nil, "Invalid part."
				end
				local style, variant, size = part.style, part.variant, part.size
				if typeof(style) ~= "string" or not Config.Ingredients[style] then
					return nil, "Invalid part style."
				end
				if typeof(variant) ~= "string" or not table.find(Config.PartVariants, variant) then
					return nil, "Invalid part variant."
				end
				if typeof(size) ~= "number" or not Config.PartSizes[size] then
					return nil, "Invalid part size."
				end
				local owned = data.parts[Config.PartKey(style, slot)]
				if not (owned and owned[variant]) then
					return nil, "You haven't brewed " .. Config.PartName(style, slot, variant) .. " yet."
				end
				clean.parts[slot] = { style = style, variant = variant, size = size }
			end
		end
	end

	if not (isPaletteIndex(design.primary) and isPaletteIndex(design.secondary)) then
		return nil, "Pick colors."
	end
	local colors = data.colors or {}
	if not (colors[tostring(design.primary)] and colors[tostring(design.secondary)]) then
		return nil, "Mix that color at the Bio-Gel Mixer first."
	end
	clean.primary = design.primary
	clean.secondary = design.secondary

	local name = design.name
	if typeof(name) ~= "string" then
		return nil, "Give it a name."
	end
	name = name:gsub("^%s+", ""):gsub("%s+$", "")
	if #name < 1 then
		return nil, "Give it a name."
	end
	if utf8.len(name) == nil or utf8.len(name) > Config.Assembly.maxNameLength then
		return nil, "Name is too long (max " .. Config.Assembly.maxNameLength .. ")."
	end
	clean.name = name
	return clean, nil
end

function Creations.PartCount(design): number
	local n = 0
	for _ in pairs(design.parts or {}) do
		n += 1
	end
	return n
end

return Creations
