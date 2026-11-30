-- IngredientIcon: draws a small picture for each ingredient out of UI shapes.
-- If Config.Ingredients[id].image is set (an uploaded "rbxassetid://..."), that image is used instead.
--
--   IngredientIcon.create(parent, "Goo", 40)  -> a 40x40 icon Frame

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local IngredientIcon = {}

local WHITE = Color3.new(1, 1, 1)

local function shape(parent: Instance, props)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	for k, v in pairs(props) do
		if k ~= "Round" and k ~= "Parent" then
			(f :: any)[k] = v
		end
	end
	if props.Round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(props.Round, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local function outline(f: GuiObject, color: Color3)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 2
	stroke.Parent = f
end

local Drawers = {}

-- Green slime droplet: round bottom + pointed top, with a shine
function Drawers.Droplet(holder: Frame, color: Color3)
	local dark = color:Lerp(Color3.new(0, 0, 0), 0.4)
	local tip = shape(holder, { Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.42, 0.42), Rotation = 45, BackgroundColor3 = color, Round = 0.15 })
	local ball = shape(holder, { Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromScale(0.62, 0.62), BackgroundColor3 = color, Round = 0.5 })
	outline(ball, dark)
	tip.ZIndex = ball.ZIndex
	shape(holder, { Position = UDim2.fromScale(0.4, 0.55), Size = UDim2.fromScale(0.14, 0.2), BackgroundColor3 = WHITE, BackgroundTransparency = 0.25, Round = 0.5 })
end

-- Yellow lightning bolt: three slanted bars in a zigzag
function Drawers.Bolt(holder: Frame, color: Color3)
	local dark = color:Lerp(Color3.new(0, 0, 0), 0.45)
	local a = shape(holder, { Position = UDim2.fromScale(0.58, 0.27), Size = UDim2.fromScale(0.2, 0.42), Rotation = 25, BackgroundColor3 = color, Round = 0.2 })
	local b = shape(holder, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.16), Rotation = -20, BackgroundColor3 = color, Round = 0.3 })
	local c = shape(holder, { Position = UDim2.fromScale(0.42, 0.73), Size = UDim2.fromScale(0.2, 0.42), Rotation = 25, BackgroundColor3 = color, Round = 0.2 })
	for _, f in ipairs({ a, b, c }) do
		outline(f, dark)
	end
end

-- Pink fluffy cloud: three overlapping puffs on a base
function Drawers.Cloud(holder: Frame, color: Color3)
	local dark = color:Lerp(Color3.new(0, 0, 0), 0.3)
	local puffs = {
		shape(holder, { Position = UDim2.fromScale(0.32, 0.58), Size = UDim2.fromScale(0.4, 0.4), BackgroundColor3 = color, Round = 0.5 }),
		shape(holder, { Position = UDim2.fromScale(0.68, 0.58), Size = UDim2.fromScale(0.4, 0.4), BackgroundColor3 = color, Round = 0.5 }),
		shape(holder, { Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = color, Round = 0.5 }),
	}
	for _, p in ipairs(puffs) do
		outline(p, dark)
	end
	-- base covers the outlines where puffs overlap at the bottom
	shape(holder, { Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromScale(0.62, 0.22), BackgroundColor3 = color, Round = 0.4 })
	shape(holder, { Position = UDim2.fromScale(0.42, 0.36), Size = UDim2.fromScale(0.12, 0.1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.3, Round = 0.5 })
end

-- Blue snowflake: three crossing bars + a center gem
function Drawers.Snowflake(holder: Frame, color: Color3)
	local dark = color:Lerp(Color3.new(0, 0, 0), 0.4)
	for _, angle in ipairs({ 0, 60, 120 }) do
		local bar = shape(holder, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.16, 0.86), Rotation = angle, BackgroundColor3 = color, Round = 0.5 })
		outline(bar, dark)
	end
	local gem = shape(holder, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.3, 0.3), Rotation = 45, BackgroundColor3 = WHITE, Round = 0.15 })
	outline(gem, dark)
end

function IngredientIcon.create(parent: Instance, ingredientId: string, size: number): GuiObject
	local def = Config.Ingredients[ingredientId]
	if def and def.image and def.image ~= "" then
		local img = Instance.new("ImageLabel")
		img.Name = "Icon_" .. ingredientId
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromOffset(size, size)
		img.Image = def.image
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = parent
		return img
	end
	local holder = Instance.new("Frame")
	holder.Name = "Icon_" .. ingredientId
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(size, size)
	holder.Parent = parent
	local draw = def and Drawers[def.icon]
	if draw then
		draw(holder, def.color)
	end
	return holder
end

return IngredientIcon
