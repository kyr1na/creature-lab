-- Spark Starter mini-game
-- Hold to charge the coil (the meter sweeps up and back down), release in the green zone.
-- Score: 85-100 inside the zone, dropping off fast outside it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script.Parent.Parent:WaitForChild("UI"))

local SparkStarter = {}

local function scoreFor(value: number, center: number, half: number): number
	local dist = math.abs(value - center)
	if dist <= half then
		return 100 - (dist / half) * 15
	end
	return math.max(0, 85 - (dist - half) * 220)
end

function SparkStarter.Run(screenGui: ScreenGui): number
	local cfg = Config.SparkStarter
	local panel, content = UI.panel(screenGui, "SPARK STARTER", 640, 400)

	UI.label(content, "Hold to charge. Let go in the GREEN zone! (Space works too)", {
		Size = UDim2.new(1, 0, 0, 26),
		TextColor3 = UI.Colors.Muted,
		MaxTextSize = 20,
	})

	local center = cfg.zoneMin + math.random() * (cfg.zoneMax - cfg.zoneMin)
	local half = cfg.zoneWidth / 2

	local meter = UI.new("Frame", {
		BackgroundColor3 = UI.Colors.PanelLight,
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 0, 54),
		ClipsDescendants = true,
		Parent = content,
	})
	UI.corner(meter, 12)
	UI.stroke(meter, UI.Colors.Yellow, 2)

	local fill = UI.new("Frame", {
		BackgroundColor3 = UI.Colors.Yellow,
		BackgroundTransparency = 0.5,
		Size = UDim2.fromScale(0, 1),
		Parent = meter,
	})
	UI.new("Frame", {
		BackgroundColor3 = UI.Colors.Green,
		BackgroundTransparency = 0.25,
		Position = UDim2.fromScale(center - half, 0),
		Size = UDim2.fromScale(half * 2, 1),
		Parent = meter,
	})
	local needle = UI.new("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.new(0, 6, 1, 0),
		Parent = meter,
	})

	local button = UI.button(content, "HOLD TO CHARGE", UI.Colors.Yellow, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 140),
		Size = UDim2.fromOffset(320, 90),
	})

	local status = UI.label(content, "", {
		Position = UDim2.new(0, 0, 1, -36),
		Size = UDim2.new(1, 0, 0, 34),
		Font = UI.TitleFont,
		MaxTextSize = 30,
	})

	local charging = false
	local released = false
	local value = 0
	local direction = 1

	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space
	end

	local connections = {}
	table.insert(connections, button.InputBegan:Connect(function(input)
		if isPress(input) and not released then
			charging = true
		end
	end))
	table.insert(connections, UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space and not released then
			charging = true
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if charging and isPress(input) then
			charging = false
			released = true
		end
	end))

	local elapsed = 0
	while not released do
		local dt = RunService.Heartbeat:Wait()
		elapsed += dt
		if charging then
			value += direction * cfg.chargeSpeed * dt
			if value >= 1 then
				value = 1
				direction = -1
			elseif value <= 0 then
				value = 0
				direction = 1
			end
		end
		needle.Position = UDim2.fromScale(value, 0)
		fill.Size = UDim2.fromScale(value, 1)
		local inZone = math.abs(value - center) <= half
		needle.BackgroundColor3 = if inZone then UI.Colors.Green else Color3.new(1, 1, 1)
		if elapsed >= cfg.seconds then
			released = true -- auto-fire when time runs out
		end
	end

	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	button.Active = false
	button.AutoButtonColor = false

	local score = math.floor(scoreFor(value, center, half) + 0.5)
	UI.flash(screenGui, Color3.fromRGB(220, 235, 255))
	if score >= 85 then
		status.Text = "PERFECT SPARK! " .. score
		status.TextColor3 = UI.Colors.Green
	elseif score >= 50 then
		status.Text = "Nice spark! " .. score
		status.TextColor3 = UI.Colors.Yellow
	else
		status.Text = "Fizzle... " .. score
		status.TextColor3 = UI.Colors.Red
	end
	task.wait(1.1)
	panel:Destroy()
	return score
end

return SparkStarter
