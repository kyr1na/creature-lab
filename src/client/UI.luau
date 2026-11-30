-- UI: small helpers so the rest of the client code stays readable.
-- Placeholder styling: swap for Figma-made assets later without changing the game logic.

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local UI = {}

UI.Colors = {
	Panel = Color3.fromRGB(28, 31, 42),
	PanelLight = Color3.fromRGB(44, 48, 64),
	Text = Color3.fromRGB(240, 244, 255),
	Muted = Color3.fromRGB(160, 168, 190),
	Green = Color3.fromRGB(90, 230, 120),
	Pink = Color3.fromRGB(255, 90, 190),
	Blue = Color3.fromRGB(80, 170, 255),
	Yellow = Color3.fromRGB(255, 205, 70),
	Red = Color3.fromRGB(255, 95, 95),
}

UI.TitleFont = Enum.Font.FredokaOne
UI.BodyFont = Enum.Font.GothamBold

function UI.new(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className)
	for key, value in pairs(props or {}) do
		if key ~= "Parent" then
			(inst :: any)[key] = value
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

function UI.corner(parent: Instance, radius: number?)
	return UI.new("UICorner", { CornerRadius = UDim.new(0, radius or 12), Parent = parent })
end

function UI.stroke(parent: Instance, color: Color3, thickness: number?)
	return UI.new("UIStroke", {
		Color = color,
		Thickness = thickness or 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function UI.label(parent: Instance, text: string, props: { [string]: any }?): TextLabel
	local base = {
		BackgroundTransparency = 1,
		Font = UI.BodyFont,
		TextColor3 = UI.Colors.Text,
		TextScaled = true,
		Text = text,
		Size = UDim2.new(1, 0, 0, 24),
		Parent = parent,
	}
	for k, v in pairs(props or {}) do
		if k ~= "MaxTextSize" then
			base[k] = v
		end
	end
	local label = UI.new("TextLabel", base)
	UI.new("UITextSizeConstraint", { MaxTextSize = (props and props.MaxTextSize) or 28, Parent = label })
	return label
end

function UI.button(parent: Instance, text: string, color: Color3, props: { [string]: any }?): TextButton
	local base = {
		BackgroundColor3 = color,
		AutoButtonColor = true,
		Font = UI.TitleFont,
		TextColor3 = Color3.fromRGB(25, 25, 35),
		TextScaled = true,
		Text = text,
		Size = UDim2.fromOffset(160, 48),
		Parent = parent,
	}
	for k, v in pairs(props or {}) do
		base[k] = v
	end
	local button = UI.new("TextButton", base)
	UI.corner(button, 10)
	UI.new("UIPadding", {
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		Parent = button,
	})
	UI.new("UITextSizeConstraint", { MaxTextSize = 26, Parent = button })
	-- little press bounce
	button.MouseButton1Down:Connect(function()
		Sfx.play("Tap", 0.95 + math.random() * 0.1)
		local scale = button:FindFirstChildOfClass("UIScale") or UI.new("UIScale", { Parent = button })
		scale.Scale = 0.92
		TweenService:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)
	return button
end

-- Shrinks a fixed-size panel to fit small (phone) screens
local function fitToScreen(frame: Frame, width: number, height: number)
	local scale = UI.new("UIScale", { Parent = frame })
	local function update()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local vp = camera.ViewportSize
		scale.Scale = math.min(1, (vp.X - 24) / width, (vp.Y - 24) / height)
	end
	update()
	local conn = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	frame.Destroying:Connect(function()
		conn:Disconnect()
	end)
end

-- Centered modal panel. Returns (panel, content). onClose = nil means no close button.
function UI.panel(screenGui: ScreenGui, title: string, width: number, height: number, onClose: (() -> ())?): (Frame, Frame)
	local panel = UI.new("Frame", {
		Name = "Panel_" .. title,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = UI.Colors.Panel,
		Parent = screenGui,
	})
	UI.corner(panel, 18)
	UI.stroke(panel, UI.Colors.Pink, 3)
	fitToScreen(panel, width, height)

	UI.label(panel, title, {
		Font = UI.TitleFont,
		Size = UDim2.new(1, -100, 0, 40),
		Position = UDim2.fromOffset(50, 12),
		MaxTextSize = 34,
	})

	if onClose then
		local close = UI.button(panel, "X", UI.Colors.Red, {
			Size = UDim2.fromOffset(40, 40),
			Position = UDim2.new(1, -52, 0, 12),
		})
		close.Activated:Connect(onClose)
	end

	local content = UI.new("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(20, 62),
		Size = UDim2.new(1, -40, 1, -80),
		Parent = panel,
	})

	-- pop-in
	local popScale = panel:FindFirstChildOfClass("UIScale") :: UIScale
	local target = popScale.Scale
	popScale.Scale = target * 0.8
	TweenService:Create(popScale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = target }):Play()

	return panel, content
end

-- Shows a model inside a ViewportFrame. It gently sways until the player drags it,
-- then it turns with their mouse or finger (left/right = spin, up/down = tilt).
-- props.Spin = false: no sway and no dragging (e.g. silhouettes in the log).
-- props.ViewState = a table to keep the angle when the viewport is rebuilt (editor preview).
-- props.Draggable = false: sway only (use inside scrolling lists so swipes still scroll).
function UI.viewport(parent: Instance, model: Model, props: { [string]: any }?): ViewportFrame
	local base = {
		BackgroundColor3 = UI.Colors.PanelLight,
		Ambient = Color3.fromRGB(200, 200, 210),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-1, -1, -1),
		Size = UDim2.fromOffset(200, 200),
		Parent = parent,
	}
	for k, v in pairs(props or {}) do
		if k ~= "Spin" and k ~= "ViewState" and k ~= "Draggable" then
			base[k] = v
		end
	end
	local vpf = UI.new("ViewportFrame", base)
	UI.corner(vpf, 12)

	local camera = UI.new("Camera", { FieldOfView = 40, Parent = vpf })
	vpf.CurrentCamera = camera
	model:PivotTo(CFrame.new())
	model.Parent = vpf

	local _, size = model:GetBoundingBox()
	local distance = size.Magnitude * 1.45 + 1
	camera.CFrame = CFrame.lookAt(Vector3.new(0, size.Y * 0.35, -distance), Vector3.new(0, 0, 0))

	local spin = props and props.Spin
	if spin == nil or spin then
		local view = (props and props.ViewState) or {}
		view.yaw = view.yaw or 0
		view.pitch = view.pitch or 0
		view.angle = view.angle or 0
		local dragging = false
		local lastPos: Vector3? = nil

		local function isPointer(input: InputObject): boolean
			return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
		end

		local draggable = not (props and props.Draggable == false)
		vpf.Active = draggable
		local connections = {
			RunService.RenderStepped:Connect(function(dt)
				if not view.userControlled then
					view.angle += dt * 0.9
					view.yaw = math.sin(view.angle) * 0.7
				end
				model:PivotTo(CFrame.Angles(view.pitch, 0, 0) * CFrame.Angles(0, view.yaw, 0))
			end),
			vpf.InputBegan:Connect(function(input)
				if draggable and isPointer(input) then
					dragging = true
					view.userControlled = true
					lastPos = input.Position
				end
			end),
			UserInputService.InputChanged:Connect(function(input)
				if dragging and lastPos and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
					local delta = input.Position - lastPos
					lastPos = input.Position
					view.yaw += delta.X * 0.012
					view.pitch = math.clamp(view.pitch + delta.Y * 0.008, -0.7, 0.7)
				end
			end),
			UserInputService.InputEnded:Connect(function(input)
				if isPointer(input) then
					dragging = false
				end
			end),
		}
		vpf.Destroying:Connect(function()
			for _, c in ipairs(connections) do
				c:Disconnect()
			end
		end)
	end
	return vpf
end

-- Short message at the top of the screen
function UI.toast(screenGui: ScreenGui, text: string, color: Color3?)
	local holder = screenGui:FindFirstChild("Toasts")
	if not holder then
		holder = UI.new("Frame", {
			Name = "Toasts",
			BackgroundTransparency = 1,
			ZIndex = 100, -- always above panels
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 70),
			Size = UDim2.fromOffset(460, 300),
			Parent = screenGui,
		}, {
			UI.new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		})
	end
	local toast = UI.new("TextLabel", {
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = 0.1,
		Size = UDim2.new(1, 0, 0, 40),
		Font = UI.BodyFont,
		TextScaled = true,
		TextColor3 = color or UI.Colors.Text,
		Text = text,
		Parent = holder,
	})
	UI.corner(toast, 10)
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), Parent = toast })
	UI.new("UITextSizeConstraint", { MaxTextSize = 22, Parent = toast })
	task.delay(3, function()
		local tween = TweenService:Create(toast, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 })
		tween:Play()
		tween.Completed:Wait()
		toast:Destroy()
	end)
end

-- Dim full-screen backdrop that sits behind panels during multi-step flows,
-- so the world never flashes through between steps. Returns (backdrop, statusLabel).
function UI.backdrop(screenGui: ScreenGui): (Frame, TextLabel)
	local backdrop = UI.new("Frame", {
		Name = "Backdrop",
		BackgroundColor3 = Color3.fromRGB(10, 12, 20),
		BackgroundTransparency = 0.35,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
		Parent = screenGui,
	})
	local status = UI.label(backdrop, "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(500, 50),
		Font = UI.TitleFont,
		TextColor3 = UI.Colors.Yellow,
		ZIndex = 0,
		MaxTextSize = 36,
	})
	return backdrop, status
end

-- Full-screen white flash (for reveals)
function UI.flash(screenGui: ScreenGui, color: Color3?)
	local flash = UI.new("Frame", {
		BackgroundColor3 = color or Color3.new(1, 1, 1),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
		Parent = screenGui,
	})
	local tween = TweenService:Create(flash, TweenInfo.new(0.6), { BackgroundTransparency = 1 })
	tween:Play()
	tween.Completed:Connect(function()
		flash:Destroy()
	end)
end

---------------------------------------------------------------------------
-- Juice: quick feedback effects for mini-games
---------------------------------------------------------------------------

-- Text that pops up, floats upward and fades (e.g. "PERFECT!")
function UI.popText(parent: GuiObject, text: string, color: Color3, position: UDim2, size: number?)
	local label = UI.new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(260, size or 44),
		BackgroundTransparency = 1,
		Font = UI.TitleFont,
		TextScaled = true,
		Text = text,
		TextColor3 = color,
		TextStrokeTransparency = 0.3,
		ZIndex = 20,
		Parent = parent,
	})
	local scale = UI.new("UIScale", { Scale = 0.4, Parent = label })
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local rise = TweenService:Create(label, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.25), {
		Position = position - UDim2.fromOffset(0, 40),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	rise:Play()
	rise.Completed:Connect(function()
		label:Destroy()
	end)
end

-- Little squares that fly outward from a point
function UI.burst(parent: GuiObject, position: UDim2, color: Color3, count: number?)
	for _ = 1, count or 10 do
		local bit = UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position,
			Size = UDim2.fromOffset(math.random(6, 12), math.random(6, 12)),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Rotation = math.random(0, 90),
			ZIndex = 15,
			Parent = parent,
		})
		local angle = math.random() * math.pi * 2
		local dist = math.random(40, 110)
		local tween = TweenService:Create(bit, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = position + UDim2.fromOffset(math.cos(angle) * dist, math.sin(angle) * dist),
			BackgroundTransparency = 1,
			Rotation = bit.Rotation + math.random(-180, 180),
		})
		tween:Play()
		tween.Completed:Connect(function()
			bit:Destroy()
		end)
	end
end

-- Shakes a GUI object in place for a moment
function UI.shake(frame: GuiObject, strength: number?, duration: number?)
	-- remember the true resting position so overlapping shakes don't drift
	local origin = frame:GetAttribute("ShakeOrigin") or frame.Position
	frame:SetAttribute("ShakeOrigin", origin)
	local power = strength or 8
	local total = duration or 0.25
	task.spawn(function()
		local t = 0
		while t < total and frame.Parent do
			local falloff = 1 - t / total
			frame.Position = origin + UDim2.fromOffset((math.random() - 0.5) * 2 * power * falloff, (math.random() - 0.5) * 2 * power * falloff)
			t += RunService.Heartbeat:Wait()
		end
		if frame.Parent then
			frame.Position = origin
			frame:SetAttribute("ShakeOrigin", nil)
		end
	end)
end

return UI
