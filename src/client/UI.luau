-- UI: small helpers so the rest of the client code stays readable.
-- Placeholder styling: swap for Figma-made assets later without changing the game logic.

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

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

-- Shows a model spinning inside a ViewportFrame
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
		if k ~= "Spin" then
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
		local angle = 0
		local conn = RunService.RenderStepped:Connect(function(dt)
			angle += dt * 0.9
			model:PivotTo(CFrame.Angles(0, math.sin(angle) * 0.7, 0))
		end)
		vpf.Destroying:Connect(function()
			conn:Disconnect()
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

return UI
