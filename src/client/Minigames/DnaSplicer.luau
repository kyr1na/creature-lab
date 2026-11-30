-- DNA Splicer mini-game (v2: timing + combos)
-- Genes scroll right-to-left along a track. Tap (or press Space) when a gene is inside
-- the splice zone. Dead center = PERFECT, inside the zone = GOOD, otherwise MISS.
-- Hits in a row build a combo bonus. Golden genes are worth extra.
-- Tapping with nothing in the zone breaks your combo, so no spamming.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script.Parent.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))

local DnaSplicer = {}

local GOLD = Color3.fromRGB(255, 205, 60)
local MISS_GREY = Color3.fromRGB(80, 84, 96)

function DnaSplicer.Run(screenGui: ScreenGui, colorA: Color3, colorB: Color3): number
	local cfg = Config.DnaSplicer
	local n = cfg.genes
	local panel, content = UI.panel(screenGui, "DNA SPLICER", 640, 440)

	UI.label(content, "Tap when a gene hits the zone! Center = PERFECT. Gold = bonus!", {
		Size = UDim2.new(1, 0, 0, 24),
		TextColor3 = UI.Colors.Muted,
		MaxTextSize = 18,
	})

	-- Progress: one slot per gene, fills in as you splice (builds the strand)
	local slotRow = UI.new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.new(1, 0, 0, 30),
		Parent = content,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
	})
	local slots = {}
	for i = 1, n do
		local slot = UI.new("Frame", {
			BackgroundColor3 = UI.Colors.PanelLight,
			Size = UDim2.fromOffset(44, 26),
			LayoutOrder = i,
			Parent = slotRow,
		})
		UI.corner(slot, 8)
		slots[i] = slot
	end

	-- The track (a button, so tapping anywhere on it counts)
	local track = UI.new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = UI.Colors.PanelLight,
		Position = UDim2.fromOffset(0, 76),
		Size = UDim2.new(1, 0, 0, 120),
		ClipsDescendants = true,
		Parent = content,
	})
	UI.corner(track, 14)

	-- backbone line the genes ride on
	UI.new("Frame", {
		BackgroundColor3 = UI.Colors.Panel,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 10),
		Parent = track,
	})

	-- splice zone + perfect band
	local zone = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(cfg.zoneCenter, 0),
		Size = UDim2.fromScale(cfg.zoneHalf * 2, 1),
		BackgroundColor3 = UI.Colors.Green,
		BackgroundTransparency = 0.8,
		Parent = track,
	})
	local zoneStroke = UI.stroke(zone, UI.Colors.Green, 2)
	UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(cfg.perfectHalf / cfg.zoneHalf, 1),
		BackgroundColor3 = UI.Colors.Green,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Parent = zone,
	})

	local comboLabel = UI.label(content, "", {
		Position = UDim2.fromOffset(0, 204),
		Size = UDim2.new(1, 0, 0, 30),
		Font = UI.TitleFont,
		TextColor3 = UI.Colors.Yellow,
		MaxTextSize = 26,
	})

	local spliceButton = UI.button(content, "SPLICE!", UI.Colors.Green, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.fromOffset(320, 80),
	})

	-- Build the genes
	local genes = {}
	for i = 1, n do
		local golden = math.random() < cfg.goldenChance
		local color = if golden then GOLD elseif i % 2 == 1 then colorA else colorB
		local frame = UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(58, 58),
			BackgroundColor3 = color,
			ZIndex = 5,
			Parent = track,
		})
		UI.corner(frame, 12)
		UI.stroke(frame, if golden then Color3.new(1, 1, 1) else color:Lerp(Color3.new(0, 0, 0), 0.35), if golden then 4 else 3)
		-- little "rung" so it reads as a DNA piece
		UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(12, 40),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.4,
			ZIndex = 6,
			Parent = frame,
		})
		table.insert(genes, {
			x = 1.1 + (i - 1) * cfg.spacing,
			frame = frame,
			golden = golden,
			color = color,
			done = false,
		})
	end

	local speed = cfg.startSpeed
	local nextIndex = 1
	local combo = 0
	local total = 0
	local zonePos = UDim2.fromScale(cfg.zoneCenter, 0.5)

	local function resolve(gene, quality: string)
		gene.done = true
		local slot = slots[nextIndex]
		nextIndex += 1
		speed += cfg.speedUp

		if quality == "Miss" then
			combo = 0
			comboLabel.Text = ""
			gene.frame.BackgroundColor3 = MISS_GREY
			slot.BackgroundColor3 = UI.Colors.Red
			Sfx.play("Miss", 0.8)
			UI.popText(track, "MISS", UI.Colors.Red, zonePos)
			UI.shake(panel, 6, 0.2)
			return
		end

		gene.hit = true
		combo += 1
		local base = if quality == "Perfect" then cfg.perfectPoints else cfg.goodPoints
		local bonus = math.min((combo - 1) * cfg.comboStep, cfg.comboMax)
		local mult = if gene.golden then cfg.goldenMultiplier else 1
		total += base * mult * (1 + bonus)

		slot.BackgroundColor3 = gene.color
		UI.burst(track, UDim2.fromScale(cfg.zoneCenter, 0.5), gene.color, if quality == "Perfect" then 14 else 8)
		Sfx.play("Hit", 1 + math.min(combo, 8) * 0.07)
		if gene.golden then
			Sfx.play("Golden", 1.2, 0.8)
			UI.popText(track, "GOLDEN!", GOLD, zonePos - UDim2.fromOffset(0, 10))
		else
			UI.popText(track, if quality == "Perfect" then "PERFECT!" else "GOOD", if quality == "Perfect" then UI.Colors.Green else UI.Colors.Yellow, zonePos)
		end
		if combo >= 2 then
			comboLabel.Text = "x" .. combo .. " COMBO"
			local s = comboLabel:FindFirstChildOfClass("UIScale") or UI.new("UIScale", { Parent = comboLabel })
			s.Scale = 1.3
			TweenService:Create(s, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		zoneStroke.Thickness = 5
		TweenService:Create(zoneStroke, TweenInfo.new(0.2), { Thickness = 2 }):Play()

		-- the spliced gene pops up out of the track
		local frame = gene.frame
		TweenService:Create(frame, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
			Position = frame.Position - UDim2.fromOffset(0, 70),
			BackgroundTransparency = 1,
		}):Play()
		task.delay(0.3, function()
			frame:Destroy()
		end)
	end

	local function tap()
		local gene = genes[nextIndex]
		if not gene then
			return
		end
		local dist = math.abs(gene.x - cfg.zoneCenter)
		if dist <= cfg.zoneHalf then
			resolve(gene, if dist <= cfg.perfectHalf then "Perfect" else "Good")
		else
			-- tapped with nothing in the zone: break the combo
			combo = 0
			comboLabel.Text = ""
			Sfx.play("Tap", 0.7)
			UI.popText(track, "TOO EARLY", UI.Colors.Muted, zonePos, 30)
			UI.shake(track, 4, 0.15)
		end
	end

	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	local connections = {
		spliceButton.InputBegan:Connect(function(input)
			if isPress(input) then
				tap()
			end
		end),
		track.InputBegan:Connect(function(input)
			if isPress(input) then
				tap()
			end
		end),
		UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.Space then
				tap()
			end
		end),
	}

	-- Main loop: move genes until all are resolved and off the zone
	while nextIndex <= n do
		local dt = RunService.Heartbeat:Wait()
		for _, gene in ipairs(genes) do
			gene.x -= speed * dt
			if gene.frame.Parent and not gene.hit then -- hit genes are mid pop-up tween
				gene.frame.Position = UDim2.fromScale(gene.x, 0.5)
			end
		end
		local current = genes[nextIndex]
		if current and current.x < cfg.zoneCenter - cfg.zoneHalf then
			resolve(current, "Miss")
		end
	end

	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	spliceButton.Active = false

	local score = math.clamp(math.floor(total / (n * cfg.perfectPoints) * 100 + 0.5), 0, 100)
	task.wait(0.35)
	Sfx.play("Reveal", 1.1, 0.6)
	UI.popText(content, "SPLICED!  " .. score, if score >= 85 then UI.Colors.Green elseif score >= 50 then UI.Colors.Yellow else UI.Colors.Red, UDim2.new(0.5, 0, 0, 220), 56)
	task.wait(1.2)
	panel:Destroy()
	return score
end

return DnaSplicer
