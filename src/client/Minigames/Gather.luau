-- Gather micro-games: quick 2-3 second games for collecting ingredients.
--   Scoop (Goo):   a bubble grows; tap when it fills the ring, before it pops
--   Flash (Spark): tap the moment the crystal flashes
--   Pluck (Fluff): hold to pull, let go in the green zone, don't rip it
--   Chip (Frost):  tap fast to chip the ice loose before time runs out
--
--   Gather.Run(screenGui, kind, rare) -> score 0-100

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script.Parent.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))
local IngredientIcon = require(script.Parent.Parent:WaitForChild("IngredientIcon"))

local Gather = {}
local cfg = Config.Gathering

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

-- Hooks up press (button, play area, or Space) and release. Returns a cleanup function.
local function bindInput(ctx, onPress: () -> (), onRelease: (() -> ())?)
	local connections = {
		ctx.button.InputBegan:Connect(function(input)
			if isPointer(input) then
				onPress()
			end
		end),
		ctx.area.InputBegan:Connect(function(input)
			if isPointer(input) then
				onPress()
			end
		end),
		UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.Space then
				onPress()
			end
		end),
	}
	if onRelease then
		table.insert(connections, UserInputService.InputEnded:Connect(function(input)
			if isPointer(input) or input.KeyCode == Enum.KeyCode.Space then
				onRelease()
			end
		end))
	end
	return function()
		for _, c in ipairs(connections) do
			c:Disconnect()
		end
	end
end

local function circle(parent: Instance, color: Color3, transparency: number?): Frame
	local f = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = color,
		BackgroundTransparency = transparency or 0,
		Parent = parent,
	})
	UI.corner(f, 999)
	return f
end

local Games = {}

-- Goo: bubble grows; tap when it fills the ring
function Games.Scoop(ctx): number
	local g = cfg.Scoop
	ctx.instructions.Text = "Tap SCOOP when the bubble fills the ring!"
	ctx.button.Text = "SCOOP!"
	local maxSize = 170
	local ring = circle(ctx.area, Color3.new(1, 1, 1), 1)
	ring.Size = UDim2.fromOffset(maxSize * g.target, maxSize * g.target)
	local ringStroke = UI.stroke(ring, Color3.new(1, 1, 1), 3)
	local bubble = circle(ctx.area, ctx.color, 0.15)
	local shine = circle(bubble, Color3.new(1, 1, 1), 0.35)
	shine.Position = UDim2.fromScale(0.32, 0.3)
	shine.Size = UDim2.fromScale(0.22, 0.22)

	local tapped = false
	local cleanup = bindInput(ctx, function()
		tapped = true
	end)
	local t, frac = 0, 0.15
	while not tapped do
		t += RunService.Heartbeat:Wait()
		frac = 0.15 + (t / g.growSeconds) * 0.85
		bubble.Size = UDim2.fromOffset(maxSize * frac, maxSize * frac)
		local inRing = math.abs(frac - g.target) <= g.band
		ringStroke.Color = if inRing then UI.Colors.Green else Color3.new(1, 1, 1)
		if frac >= 1 then
			break
		end
	end
	cleanup()
	if not tapped then
		bubble.Visible = false
		Sfx.play("Overcharge", 1.4)
		UI.burst(ctx.area, UDim2.fromScale(0.5, 0.5), ctx.color, 16)
		UI.popText(ctx.area, "POP!", UI.Colors.Red, UDim2.fromScale(0.5, 0.5))
		return 0
	end
	local dist = math.abs(frac - g.target)
	if dist <= g.band then
		return 100 - dist / g.band * 15
	end
	return math.max(0, 85 - (dist - g.band) * 300)
end

-- Spark: tap the moment the crystal flashes
function Games.Flash(ctx): number
	local g = cfg.Flash
	ctx.instructions.Text = "Wait for it... tap the moment the crystal FLASHES!"
	ctx.button.Text = "CATCH!"
	local dim = ctx.color:Lerp(Color3.new(0, 0, 0), 0.55)
	local crystal = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(90, 90),
		Rotation = 45,
		BackgroundColor3 = dim,
		Parent = ctx.area,
	})
	UI.corner(crystal, 10)
	local stroke = UI.stroke(crystal, ctx.color, 3)

	local tappedAt: number? = nil
	local cleanup = bindInput(ctx, function()
		tappedAt = tappedAt or os.clock()
	end)
	local delay = g.minDelay + math.random() * (g.maxDelay - g.minDelay)
	local start = os.clock()
	while os.clock() - start < delay do
		RunService.Heartbeat:Wait()
		if tappedAt then
			cleanup()
			UI.popText(ctx.area, "TOO EARLY", UI.Colors.Red, UDim2.fromScale(0.5, 0.25))
			Sfx.play("Miss", 0.7)
			return 0
		end
	end
	-- FLASH
	local flashAt = os.clock()
	crystal.BackgroundColor3 = Color3.new(1, 1, 1)
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 6
	local scale = UI.new("UIScale", { Scale = 1.25, Parent = crystal })
	TweenService:Create(scale, TweenInfo.new(g.window), { Scale = 1 }):Play()
	Sfx.play("Zap", 1.3)
	while os.clock() - flashAt < g.window and not tappedAt do
		RunService.Heartbeat:Wait()
		local k = (os.clock() - flashAt) / g.window
		crystal.BackgroundColor3 = Color3.new(1, 1, 1):Lerp(dim, k)
	end
	cleanup()
	crystal.BackgroundColor3 = ctx.color
	if not tappedAt then
		UI.popText(ctx.area, "MISSED IT", UI.Colors.Red, UDim2.fromScale(0.5, 0.25))
		return 0
	end
	local reaction = tappedAt - flashAt
	UI.burst(ctx.area, UDim2.fromScale(0.5, 0.5), ctx.color, 14)
	return 100 - math.clamp(reaction / g.window, 0, 1) * 50
end

-- Fluff: hold to pull, let go in the green zone
function Games.Pluck(ctx): number
	local g = cfg.Pluck
	ctx.instructions.Text = "HOLD to pull the fluff... let go in the GREEN zone. Don't rip it!"
	ctx.button.Text = "HOLD TO PULL"
	local puff = circle(ctx.area, ctx.color, 0)
	puff.Position = UDim2.fromScale(0.5, 0.42)
	puff.Size = UDim2.fromOffset(90, 90)
	local bar = UI.new("Frame", {
		BackgroundColor3 = UI.Colors.Panel,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(0.9, 0, 0, 26),
		ClipsDescendants = true,
		Parent = ctx.area,
	})
	UI.corner(bar, 8)
	local center = g.zoneMin + math.random() * (g.zoneMax - g.zoneMin)
	local half = g.zoneWidth / 2
	UI.new("Frame", { BackgroundColor3 = UI.Colors.Green, BackgroundTransparency = 0.2, Position = UDim2.fromScale(center - half, 0), Size = UDim2.fromScale(g.zoneWidth, 1), Parent = bar })
	UI.new("Frame", { BackgroundColor3 = UI.Colors.Red, BackgroundTransparency = 0.3, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.05, 1), Parent = bar })
	local needle = UI.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(0, 5, 1, 0), Parent = bar })

	local holding, released = false, false
	local cleanup = bindInput(ctx, function()
		if not released then
			holding = true
		end
	end, function()
		if holding then
			holding = false
			released = true
		end
	end)
	local value, elapsed, ripped = 0, 0, false
	while not released do
		local dt = RunService.Heartbeat:Wait()
		elapsed += dt
		if holding then
			value += g.speed * dt
			if value >= 1 then
				value, ripped, released = 1, true, true
			end
		elseif elapsed > 4 then
			released = true -- never pulled
		end
		needle.Position = UDim2.fromScale(value, 0)
		-- the puff stretches upward as you pull
		puff.Size = UDim2.fromOffset(90 - value * 20, 90 + value * 60)
	end
	cleanup()
	if ripped then
		Sfx.play("Overcharge", 1.2)
		UI.burst(ctx.area, UDim2.fromScale(0.5, 0.42), ctx.color, 18)
		puff.Visible = false
		UI.popText(ctx.area, "RIPPED!", UI.Colors.Red, UDim2.fromScale(0.5, 0.3))
		return 0
	end
	if value <= 0 then
		return 0
	end
	local dist = math.abs(value - center)
	TweenService:Create(puff, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, -0.2) }):Play()
	if dist <= half then
		return 100 - dist / half * 15
	end
	return math.max(0, 85 - (dist - half) * 250)
end

-- Frost: tap fast to chip the ice loose
function Games.Chip(ctx): number
	local g = cfg.Chip
	ctx.instructions.Text = "TAP FAST to chip the ice loose!"
	ctx.button.Text = "CHIP!"
	local rock = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.55),
		Size = UDim2.fromOffset(150, 90),
		BackgroundColor3 = Color3.fromRGB(120, 125, 140),
		Parent = ctx.area,
	})
	UI.corner(rock, 14)
	local ice = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.15),
		Size = UDim2.fromOffset(70, 60),
		Rotation = 8,
		BackgroundColor3 = ctx.color,
		Parent = rock,
	})
	UI.corner(ice, 8)
	local counter = UI.label(ctx.area, "0 / " .. g.taps, {
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 0, 26),
		Font = UI.TitleFont,
		MaxTextSize = 24,
	})
	local timerBack = UI.new("Frame", { BackgroundColor3 = UI.Colors.Panel, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(0.9, 0, 0, 10), Parent = ctx.area })
	UI.corner(timerBack, 5)
	local timerFill = UI.new("Frame", { BackgroundColor3 = UI.Colors.Blue, Size = UDim2.fromScale(1, 1), Parent = timerBack })
	UI.corner(timerFill, 5)

	local taps = 0
	local cleanup = bindInput(ctx, function()
		if taps >= g.taps then
			return
		end
		taps += 1
		counter.Text = taps .. " / " .. g.taps
		Sfx.play("Hit", 0.8 + taps * 0.06, 0.7)
		UI.shake(rock, 5, 0.12)
		UI.burst(ctx.area, UDim2.fromScale(0.5, 0.3), ctx.color, 4)
		-- a crack appears
		UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(math.random(20, 80) / 100, math.random(25, 85) / 100),
			Size = UDim2.fromOffset(math.random(18, 36), 3),
			Rotation = math.random(-60, 60),
			BackgroundColor3 = Color3.fromRGB(40, 42, 50),
			BorderSizePixel = 0,
			Parent = rock,
		})
	end)
	local elapsed = 0
	while elapsed < g.seconds and taps < g.taps do
		elapsed += RunService.Heartbeat:Wait()
		timerFill.Size = UDim2.fromScale(math.max(0, 1 - elapsed / g.seconds), 1)
	end
	cleanup()
	if taps >= g.taps then
		TweenService:Create(ice, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, -0.6), Rotation = 40 }):Play()
		UI.burst(ctx.area, UDim2.fromScale(0.5, 0.3), ctx.color, 14)
		return 85 + 15 * math.max(0, 1 - elapsed / g.seconds) -- faster = more likely to get the bonus
	end
	UI.popText(ctx.area, "TOO SLOW", UI.Colors.Red, UDim2.fromScale(0.5, 0.3))
	return taps / g.taps * 84
end

function Gather.Run(screenGui: ScreenGui, kind: string, rare: boolean?): number
	local info = cfg.spots[kind]
	local color = Config.Ingredients[kind].color
	local panel, content = UI.panel(screenGui, (if rare then "RARE " else "") .. string.upper(info.name), 480, 400)
	if rare then
		local stroke = panel:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = Config.ShinyTint
		end
	end

	local icon = IngredientIcon.create(content, kind, 30)
	icon.Position = UDim2.fromOffset(0, -2)
	local instructions = UI.label(content, "", {
		Position = UDim2.fromOffset(38, 0),
		Size = UDim2.new(1, -38, 0, 26),
		TextColor3 = UI.Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 17,
	})
	local area = UI.new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = UI.Colors.PanelLight,
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 0, 196),
		ClipsDescendants = true,
		Parent = content,
	})
	UI.corner(area, 14)
	local button = UI.button(content, "", color, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.fromOffset(300, 72),
	})

	local play = Games[info.game]
	local score = math.floor((if play then play({ area = area, button = button, instructions = instructions, color = color }) else 0) + 0.5)
	button.Active = false

	local label, labelColor
	if score >= cfg.bonusScore then
		label, labelColor = "PERFECT!", UI.Colors.Green
	elseif score >= cfg.successScore then
		label, labelColor = "GOT IT!", UI.Colors.Yellow
	else
		label, labelColor = "MISSED...", UI.Colors.Red
	end
	if score >= cfg.successScore then
		Sfx.play("Golden", 1.2, 0.7)
	end
	UI.popText(content, label, labelColor, UDim2.new(0.5, 0, 0, 130), 52)
	task.wait(0.9)
	panel:Destroy()
	return score
end

return Gather
