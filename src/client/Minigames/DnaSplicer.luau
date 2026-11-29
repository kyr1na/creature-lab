-- DNA Splicer mini-game
-- Tap each strand piece to rotate it 90 degrees. A piece locks when it points straight up.
-- Score: 70 points for locked pieces + up to 30 for time left (only if all pieces lock).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script.Parent.Parent:WaitForChild("UI"))

local DnaSplicer = {}

function DnaSplicer.Run(screenGui: ScreenGui, colorA: Color3, colorB: Color3): number
	local cfg = Config.DnaSplicer
	local panel, content = UI.panel(screenGui, "DNA SPLICER", 640, 400)

	UI.label(content, "Tap each strand piece until it locks pointing UP!", {
		Size = UDim2.new(1, 0, 0, 26),
		TextColor3 = UI.Colors.Muted,
		MaxTextSize = 20,
	})

	-- Timer bar
	local timerBack = UI.new("Frame", {
		BackgroundColor3 = UI.Colors.PanelLight,
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 14),
		Parent = content,
	})
	UI.corner(timerBack, 7)
	local timerFill = UI.new("Frame", {
		BackgroundColor3 = UI.Colors.Green,
		Size = UDim2.fromScale(1, 1),
		Parent = timerBack,
	})
	UI.corner(timerFill, 7)

	local row = UI.new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 70),
		Size = UDim2.new(1, 0, 0, 200),
		Parent = content,
	})

	local status = UI.label(content, "", {
		Position = UDim2.new(0, 0, 1, -36),
		Size = UDim2.new(1, 0, 0, 34),
		Font = UI.TitleFont,
		MaxTextSize = 30,
	})

	local locked = 0
	local n = cfg.pieces

	-- draw a "backbone" line behind the pieces
	UI.new("Frame", {
		BackgroundColor3 = UI.Colors.PanelLight,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.05, 0.5),
		Size = UDim2.new(0.9, 0, 0, 8),
		Parent = row,
	})

	for i = 1, n do
		local color = if i % 2 == 1 then colorA else colorB
		local yOffset = if i % 2 == 1 then -28 else 28 -- zig-zag like a helix
		local rotation = math.random(1, 3) * 90 -- never starts locked
		local visual = rotation

		local piece = UI.new("TextButton", {
			Text = "",
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new((i - 0.5) / n, 0, 0.5, yOffset),
			Size = UDim2.fromOffset(92, 92),
			BackgroundColor3 = UI.Colors.PanelLight,
			Rotation = rotation,
			Parent = row,
		})
		UI.corner(piece, 14)
		local stroke = UI.stroke(piece, color, 3)
		-- stem + knob shows which way the piece points
		local stem = UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.55),
			Size = UDim2.fromOffset(14, 56),
			BackgroundColor3 = color,
			Parent = piece,
		})
		UI.corner(stem, 7)
		local knob = UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.2),
			Size = UDim2.fromOffset(40, 20),
			BackgroundColor3 = color,
			Parent = piece,
		})
		UI.corner(knob, 8)

		local isLocked = false
		piece.Activated:Connect(function()
			if isLocked then
				return
			end
			rotation = (rotation + 90) % 360
			visual += 90
			TweenService:Create(piece, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Rotation = visual }):Play()
			if rotation == 0 then
				isLocked = true
				locked += 1
				stroke.Color = UI.Colors.Green
				stroke.Thickness = 5
				piece.BackgroundColor3 = Color3.fromRGB(40, 90, 60)
				stem.BackgroundColor3 = UI.Colors.Green
				knob.BackgroundColor3 = UI.Colors.Green
			end
		end)
	end

	-- Run until all locked or time is up
	local elapsed = 0
	while locked < n and elapsed < cfg.seconds do
		elapsed += RunService.Heartbeat:Wait()
		local left = math.max(0, 1 - elapsed / cfg.seconds)
		timerFill.Size = UDim2.fromScale(left, 1)
		timerFill.BackgroundColor3 = if left < 0.3 then UI.Colors.Red elseif left < 0.6 then UI.Colors.Yellow else UI.Colors.Green
	end

	local score = locked / n * 70
	if locked == n then
		score += math.max(0, 1 - elapsed / cfg.seconds) * 30
	end
	score = math.floor(score + 0.5)

	status.Text = if locked == n then ("SPLICED! " .. score) else ("Time's up! " .. score)
	status.TextColor3 = if locked == n then UI.Colors.Green else UI.Colors.Yellow
	task.wait(1.1)
	panel:Destroy()
	return score
end

return DnaSplicer
