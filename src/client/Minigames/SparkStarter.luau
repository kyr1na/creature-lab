-- Spark Starter mini-game (v2: three pulses + overcharge)
-- Each pulse: hold to charge, the meter fills from 0 to 1, release inside the green zone.
-- Hold too long and the coil OVERCHARGES (goo everywhere, that pulse scores 0).
-- The zone gets smaller and the meter gets faster every pulse. Final score = average.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script.Parent.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))

local SparkStarter = {}

local GOO = Color3.fromRGB(120, 230, 80)

local function scoreFor(value: number, center: number, half: number): number
	local dist = math.abs(value - center)
	if dist <= half then
		return 100 - (dist / half) * 15
	end
	return math.max(0, 85 - (dist - half) * 220)
end

-- Goo blobs splatted across the panel
local function splatter(parent: GuiObject)
	for _ = 1, 9 do
		local size = math.random(40, 110)
		local blob = UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(math.random(10, 90) / 100, math.random(15, 85) / 100),
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = GOO,
			BackgroundTransparency = 0.1,
			ZIndex = 30,
			Parent = parent,
		})
		UI.corner(blob, size)
		local scale = UI.new("UIScale", { Scale = 0.2, Parent = blob })
		TweenService:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		local fade = TweenService:Create(blob, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.5), {
			BackgroundTransparency = 1,
			Position = blob.Position + UDim2.fromOffset(0, 40), -- drips down
		})
		fade:Play()
		fade.Completed:Connect(function()
			blob:Destroy()
		end)
	end
end

-- zoneScale (optional): multiplies the green zone width. Creations use it so unstable
-- designs are harder to bring to life.
function SparkStarter.Run(screenGui: ScreenGui, zoneScale: number?): number
	local cfg = Config.SparkStarter
	local panel, content = UI.panel(screenGui, "SPARK STARTER", 640, 440)

	UI.label(content, "Hold to charge, let go in the GREEN zone. Don't overcharge! (Space works too)", {
		Size = UDim2.new(1, 0, 0, 24),
		TextColor3 = UI.Colors.Muted,
		MaxTextSize = 18,
	})

	-- Pulse indicator bulbs
	local bulbRow = UI.new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.new(1, 0, 0, 34),
		Parent = content,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 12),
		}),
	})
	local pulseLabel = UI.label(bulbRow, "PULSE 1/" .. cfg.pulses, { Size = UDim2.fromOffset(130, 28), Font = UI.TitleFont, LayoutOrder = 0 })
	local bulbs = {}
	for i = 1, cfg.pulses do
		local bulb = UI.new("Frame", { BackgroundColor3 = UI.Colors.PanelLight, Size = UDim2.fromOffset(28, 28), LayoutOrder = i, Parent = bulbRow })
		UI.corner(bulb, 14)
		UI.stroke(bulb, UI.Colors.Yellow, 2)
		bulbs[i] = bulb
	end

	-- Meter
	local meter = UI.new("Frame", {
		BackgroundColor3 = UI.Colors.PanelLight,
		Position = UDim2.fromOffset(0, 80),
		Size = UDim2.new(1, 0, 0, 60),
		ClipsDescendants = true,
		Parent = content,
	})
	UI.corner(meter, 12)
	local meterStroke = UI.stroke(meter, UI.Colors.Yellow, 2)
	local fill = UI.new("Frame", { BackgroundColor3 = UI.Colors.Yellow, BackgroundTransparency = 0.5, Size = UDim2.fromScale(0, 1), Parent = meter })
	-- danger tip: reaching it = overcharge
	UI.new("Frame", {
		BackgroundColor3 = UI.Colors.Red,
		BackgroundTransparency = 0.35,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.04, 1),
		Parent = meter,
	})
	local zone = UI.new("Frame", { BackgroundColor3 = UI.Colors.Green, BackgroundTransparency = 0.25, Parent = meter })
	local needle = UI.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(0, 6, 1, 0), ZIndex = 3, Parent = meter })

	local button = UI.button(content, "HOLD TO CHARGE", UI.Colors.Yellow, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.fromOffset(340, 96),
	})

	-- Input
	local charging = false
	local released = false
	local accepting = false -- only true while a pulse is waiting for input

	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space
	end
	local connections = {
		button.InputBegan:Connect(function(input)
			if accepting and isPress(input) and not charging then
				charging = true
			end
		end),
		UserInputService.InputBegan:Connect(function(input)
			if accepting and input.KeyCode == Enum.KeyCode.Space and not charging then
				charging = true
			end
		end),
		UserInputService.InputEnded:Connect(function(input)
			if charging and isPress(input) then
				charging = false
				released = true
			end
		end),
	}

	local scores = {}
	local zonePopPos = UDim2.new(0.5, 0, 0, 110)

	for p = 1, cfg.pulses do
		pulseLabel.Text = "PULSE " .. p .. "/" .. cfg.pulses
		local width = (cfg.zoneWidths[p] or cfg.zoneWidths[#cfg.zoneWidths]) * (zoneScale or 1)
		local half = width / 2
		local speed = cfg.speeds[p] or cfg.speeds[#cfg.speeds]
		local center = math.clamp(cfg.zoneMin + math.random() * (cfg.zoneMax - cfg.zoneMin), half + 0.02, 0.95 - half)
		zone.Position = UDim2.fromScale(center - half, 0)
		zone.Size = UDim2.fromScale(width, 1)

		local value = 0
		local lastTick = 0
		local elapsed = 0
		local overcharged = false
		local pressed = false
		charging = false
		released = false
		accepting = true
		bulbs[p].BackgroundColor3 = Color3.fromRGB(90, 80, 40)

		while not released do
			local dt = RunService.Heartbeat:Wait()
			elapsed += dt
			if charging then
				pressed = true
				value += speed * dt
				-- rising "charge" ticks
				if value - lastTick >= 0.1 then
					lastTick = value
					Sfx.play("Charge", 0.7 + value * 0.9)
				end
				if value >= 1 then
					value = 1
					overcharged = true
					charging = false
					released = true
				end
			elseif elapsed >= cfg.pulseSeconds then
				released = true -- never pressed: fizzle
			end
			needle.Position = UDim2.fromScale(value, 0)
			fill.Size = UDim2.fromScale(value, 1)
			local inZone = math.abs(value - center) <= half
			needle.BackgroundColor3 = if inZone then UI.Colors.Green else Color3.new(1, 1, 1)
			meterStroke.Color = if value > 0.9 then UI.Colors.Red else UI.Colors.Yellow
		end
		accepting = false

		local score = 0
		if overcharged then
			Sfx.play("Overcharge")
			splatter(panel)
			UI.shake(panel, 14, 0.4)
			UI.popText(content, "OVERCHARGE!", GOO, zonePopPos, 50)
			bulbs[p].BackgroundColor3 = GOO
		elseif not pressed then
			Sfx.play("Miss", 0.6)
			UI.popText(content, "FIZZLE...", UI.Colors.Muted, zonePopPos)
			bulbs[p].BackgroundColor3 = UI.Colors.Red
		else
			score = scoreFor(value, center, half)
			UI.flash(screenGui, Color3.fromRGB(220, 235, 255))
			Sfx.play("Zap", 0.8 + score / 200)
			UI.burst(meter, UDim2.fromScale(value, 0.5), if score >= 85 then UI.Colors.Green else UI.Colors.Yellow, if score >= 85 then 16 else 8)
			if score >= 85 then
				UI.popText(content, "PERFECT!", UI.Colors.Green, zonePopPos)
				bulbs[p].BackgroundColor3 = UI.Colors.Green
				UI.shake(panel, 5, 0.2)
			elseif score >= 50 then
				UI.popText(content, "NICE", UI.Colors.Yellow, zonePopPos)
				bulbs[p].BackgroundColor3 = UI.Colors.Yellow
			else
				UI.popText(content, "WEAK", UI.Colors.Red, zonePopPos)
				bulbs[p].BackgroundColor3 = UI.Colors.Red
			end
		end
		table.insert(scores, score)
		task.wait(0.75)
		fill.Size = UDim2.fromScale(0, 1)
		needle.Position = UDim2.fromScale(0, 0)
	end

	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	button.Active = false

	local sum = 0
	for _, s in ipairs(scores) do
		sum += s
	end
	local final = math.floor(sum / #scores + 0.5)
	UI.popText(content, "SPARK  " .. final, if final >= 85 then UI.Colors.Green elseif final >= 50 then UI.Colors.Yellow else UI.Colors.Red, UDim2.new(0.5, 0, 0, 200), 56)
	task.wait(1.1)
	panel:Destroy()
	return final
end

return SparkStarter
