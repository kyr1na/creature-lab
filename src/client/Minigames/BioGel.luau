-- Bio-Gel Mixer mini-game
-- Hold a bottle to pour that gel into the beaker. The beaker's color is the mix of everything
-- poured. Match the target color, then press MIX! DUMP empties the beaker to start over.
--
--   BioGel.Run(screenGui, paletteIndex) -> amounts poured, e.g. { Fluff = 2.1, Spark = 1.0 }
-- (The server works out the color and score from the amounts.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script.Parent.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))

local BioGel = {}
local cfg = Config.GelMixer

local EMPTY = Color3.fromRGB(60, 64, 80)

function BioGel.Run(screenGui: ScreenGui, index: number): { [string]: number }
	local target = Config.Palette[index]
	local name = Config.PaletteNames[index]
	local panel, content = UI.panel(screenGui, "MIX: " .. string.upper(name), 680, 540)

	UI.label(content, "HOLD a bottle to pour. Match the target color, then press MIX!", {
		Size = UDim2.new(1, 0, 0, 22),
		TextColor3 = UI.Colors.Muted,
		MaxTextSize = 17,
	})

	-- Target swatch
	local targetSwatch = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.2, 0, 0, 40),
		Size = UDim2.fromOffset(130, 130),
		BackgroundColor3 = target,
		Parent = content,
	})
	UI.corner(targetSwatch, 999)
	UI.stroke(targetSwatch, Color3.new(1, 1, 1), 3)
	UI.label(content, "TARGET", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.2, 0, 0, 176), Size = UDim2.fromOffset(160, 22), Font = UI.TitleFont, MaxTextSize = 18 })

	-- Beaker
	local beaker = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 30),
		Size = UDim2.fromOffset(120, 170),
		BackgroundColor3 = UI.Colors.Panel,
		ClipsDescendants = true,
		Parent = content,
	})
	UI.corner(beaker, 16)
	UI.stroke(beaker, Color3.fromRGB(200, 230, 255), 3)
	local liquid = UI.new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = EMPTY,
		BorderSizePixel = 0,
		Parent = beaker,
	})
	local stream = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, 34),
		Size = UDim2.fromOffset(10, 30),
		BackgroundColor3 = EMPTY,
		BorderSizePixel = 0,
		Visible = false,
		Parent = content,
	})

	-- Match readout
	local matchLabel = UI.label(content, "Match: 0%", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.8, 0, 0, 60),
		Size = UDim2.fromOffset(180, 40),
		Font = UI.TitleFont,
		MaxTextSize = 32,
	})
	UI.label(content, "Need " .. cfg.unlockScore .. "%  -  Perfect " .. cfg.perfectScore .. "%", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.8, 0, 0, 104),
		Size = UDim2.fromOffset(200, 20),
		TextColor3 = UI.Colors.Muted,
		MaxTextSize = 15,
	})
	local fullLabel = UI.label(content, "", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.8, 0, 0, 130),
		Size = UDim2.fromOffset(200, 20),
		TextColor3 = UI.Colors.Yellow,
		MaxTextSize = 15,
	})

	-- Timer
	local timerBack = UI.new("Frame", { BackgroundColor3 = UI.Colors.PanelLight, Position = UDim2.fromOffset(0, 210), Size = UDim2.new(1, 0, 0, 10), Parent = content })
	UI.corner(timerBack, 5)
	local timerFill = UI.new("Frame", { BackgroundColor3 = UI.Colors.Blue, Size = UDim2.fromScale(1, 1), Parent = timerBack })
	UI.corner(timerFill, 5)

	-- Bottles
	local bottleRow = UI.new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 232),
		Size = UDim2.new(1, 0, 0, 108),
		Parent = content,
	}, {
		UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8) }),
	})

	local amounts: { [string]: number } = {}
	local pouring: string? = nil
	local finished = false

	local function isPointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end

	local connections = {}
	for i, id in ipairs(cfg.bottleOrder) do
		local bottle = cfg.bottles[id]
		local button = UI.new("TextButton", {
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = UI.Colors.PanelLight,
			Size = UDim2.fromOffset(96, 108),
			LayoutOrder = i,
			Parent = bottleRow,
		})
		UI.corner(button, 12)
		local stroke = UI.stroke(button, bottle.color, 2)
		-- bottle shape: neck + body
		local neck = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(18, 16), BackgroundColor3 = bottle.color, Parent = button })
		UI.corner(neck, 4)
		local body = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(46, 52), BackgroundColor3 = bottle.color, Parent = button })
		UI.corner(body, 12)
		UI.label(button, bottle.name, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 2, 1, -4), Size = UDim2.new(1, -4, 0, 24), MaxTextSize = 14, TextWrapped = true })
		table.insert(connections, button.InputBegan:Connect(function(input)
			if isPointer(input) and not finished and not pouring then
				pouring = id
				stroke.Thickness = 5
				button.Rotation = -12 -- tip the bottle
			end
		end))
		table.insert(connections, UserInputService.InputEnded:Connect(function(input)
			if isPointer(input) and pouring == id then
				pouring = nil
				stroke.Thickness = 2
				button.Rotation = 0
			end
		end))
	end

	-- Buttons
	local dump = UI.button(content, "DUMP", UI.Colors.Red, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromOffset(170, 62) })
	local mix = UI.button(content, "MIX!", UI.Colors.Green, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(260, 62) })
	dump.Activated:Connect(function()
		if finished then
			return
		end
		amounts = {}
		Sfx.play("Overcharge", 1.5, 0.6)
		UI.shake(beaker, 6, 0.2)
	end)
	mix.Activated:Connect(function()
		finished = true
	end)

	local elapsed, lastTick = 0, 0
	while not finished do
		local dt = RunService.Heartbeat:Wait()
		elapsed += dt
		local total = 0
		for _, units in pairs(amounts) do
			total += units
		end
		if pouring then
			if total < cfg.maxUnits then
				local add = math.min(cfg.pourRate * dt, cfg.maxUnits - total)
				amounts[pouring] = (amounts[pouring] or 0) + add
				total += add
				lastTick += add
				if lastTick >= 0.3 then
					lastTick = 0
					Sfx.play("Charge", 0.6 + total / cfg.maxUnits, 0.6)
				end
				fullLabel.Text = ""
			else
				fullLabel.Text = "Beaker full! MIX or DUMP."
			end
		end
		local mixed = Config.MixGel(amounts)
		liquid.BackgroundColor3 = mixed or EMPTY
		liquid.Size = UDim2.fromScale(1, total / cfg.maxUnits)
		stream.Visible = pouring ~= nil and total < cfg.maxUnits
		stream.BackgroundColor3 = if pouring then cfg.bottles[pouring].color else EMPTY
		local score = math.floor(Config.GelScore(mixed, target) + 0.5)
		matchLabel.Text = "Match: " .. score .. "%"
		matchLabel.TextColor3 = if score >= cfg.perfectScore then UI.Colors.Green elseif score >= cfg.unlockScore then UI.Colors.Yellow else UI.Colors.Text
		timerFill.Size = UDim2.fromScale(math.max(0, 1 - elapsed / cfg.seconds), 1)
		if elapsed >= cfg.seconds then
			finished = true -- time's up: mix whatever is in the beaker
		end
	end

	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	stream.Visible = false
	Sfx.play("Zap", 1)
	UI.burst(content, UDim2.new(0.5, 0, 0, 110), liquid.BackgroundColor3, 16)
	task.wait(0.5)
	panel:Destroy()
	return amounts
end

return BioGel
