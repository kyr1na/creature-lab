-- AssemblyBay: the creature editor.
-- Pick a body (from discovered species), snap on parts brewed in experiments,
-- choose colors and a name, then bring it to life with the Spark Starter.
--
--   AssemblyBay.Open(screenGui, getState)  -- yields until the player closes it

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Creations = require(Shared:WaitForChild("Creations"))
local CreatureFactory = require(Shared:WaitForChild("CreatureFactory"))
local UI = require(script.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local IngredientIcon = require(script.Parent:WaitForChild("IngredientIcon"))
local SparkStarter = require(script.Parent:WaitForChild("Minigames"):WaitForChild("SparkStarter"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StartCreation = Remotes:WaitForChild("StartCreation")
local FinishCreation = Remotes:WaitForChild("FinishCreation")

local AssemblyBay = {}

local TABS = { "Body", "Eyes", "Top", "Back", "Tail", "Legs", "Colors" }

local function tabName(tab: string): string
	return Config.SlotNames[tab] or tab
end

local function stabilityColor(value: number): Color3
	if value >= 70 then
		return UI.Colors.Green
	elseif value >= 40 then
		return UI.Colors.Yellow
	end
	return UI.Colors.Red
end

-- Shows the finished creation. Yields until the player closes it.
local function showCreationReveal(screenGui: ScreenGui, result)
	UI.flash(screenGui)
	Sfx.play("Reveal")
	local done = Instance.new("BindableEvent")
	local panel, content = UI.panel(screenGui, "IT'S ALIVE!", 620, 440)

	UI.viewport(content, CreatureFactory.BuildEntry(result.entry), { Size = UDim2.fromOffset(240, 240), Position = UDim2.fromOffset(0, 10) })
	local info = UI.new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(260, 10),
		Size = UDim2.new(1, -260, 1, -80),
		Parent = content,
	}, {
		UI.new("UIListLayout", { Padding = UDim.new(0, 6) }),
	})
	UI.label(info, result.name, { Font = UI.TitleFont, Size = UDim2.new(1, 0, 0, 40), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 36 })
	UI.label(info, "Designed by you", { TextColor3 = UI.Colors.Pink, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 20 })
	UI.label(info, "Stability " .. result.stability .. "%", { TextColor3 = stabilityColor(result.stability), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 20 })
	UI.label(info, "Spark " .. result.spark, { TextColor3 = UI.Colors.Muted, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 20 })
	if result.quirk then
		UI.label(info, "A bit unstable... it can't stop twitching!", { TextColor3 = UI.Colors.Yellow, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, Size = UDim2.new(1, 0, 0, 40), TextWrapped = true })
	else
		UI.label(info, "A clean spark! It's following you now.", { TextColor3 = UI.Colors.Green, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, Size = UDim2.new(1, 0, 0, 40), TextWrapped = true })
	end
	local ok = UI.button(content, "Awesome!", UI.Colors.Green, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(240, 56),
	})
	ok.Activated:Connect(function()
		done:Fire()
	end)
	done.Event:Wait()
	panel:Destroy()
	done:Destroy()
end

-- Brings a design to life: server check -> Spark Starter -> reveal.
-- Returns true if it worked (the editor should close), false to stay in the editor.
local function bringToLife(screenGui: ScreenGui, design, closeEditor: () -> (), onError: ((string) -> ())?): boolean
	local ok, sessionId, stability, filteredName = StartCreation:InvokeServer(design)
	if not ok then
		UI.toast(screenGui, sessionId or "Couldn't start.", UI.Colors.Red)
		if onError then
			onError(sessionId or "Couldn't start.")
		end
		return false
	end
	closeEditor()
	local backdrop, status = UI.backdrop(screenGui)
	local success, err = pcall(function()
		status.Text = "Charging " .. filteredName .. "..."
		task.wait(0.6)
		status.Text = ""
		local spark = SparkStarter.Run(screenGui, Creations.ZoneScale(stability))
		status.Text = "Bringing it to life..."
		local result = FinishCreation:InvokeServer(sessionId, { spark = spark })
		status.Text = ""
		if not result then
			UI.toast(screenGui, "The spark fizzled. Your coins were refunded.", UI.Colors.Red)
			return
		end
		showCreationReveal(screenGui, result)
	end)
	backdrop:Destroy()
	if not success then
		error(err, 0)
	end
	return true
end

function AssemblyBay.Open(screenGui: ScreenGui, getState: () -> any)
	local state = getState()
	local bodies = {}
	for _, id in ipairs(Config.CreatureOrder) do
		if state.log[id] then
			table.insert(bodies, id)
		end
	end
	if #bodies == 0 then
		UI.toast(screenGui, "Discover a species at the DNA Splicer first. It unlocks a body!", UI.Colors.Yellow)
		return
	end

	local design = {
		body = bodies[1],
		parts = {},
		primary = 1,
		secondary = 3,
		name = "",
	}

	local closed = Instance.new("BindableEvent")
	local panel, content = UI.panel(screenGui, "ASSEMBLY BAY", 800, 560, function()
		closed:Fire()
	end)

	---------------------------------------------------------------------------
	-- Left column: preview, stability, name, bring to life
	---------------------------------------------------------------------------
	local left = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 300, 1, 0), Parent = content })
	local previewHolder = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(300, 280), Parent = left })

	local stabilityLabel = UI.label(left, "", {
		Position = UDim2.fromOffset(0, 288),
		Size = UDim2.new(1, 0, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 18,
	})
	local barBack = UI.new("Frame", { BackgroundColor3 = UI.Colors.PanelLight, Position = UDim2.fromOffset(0, 314), Size = UDim2.new(1, 0, 0, 12), Parent = left })
	UI.corner(barBack, 6)
	local barFill = UI.new("Frame", { BackgroundColor3 = UI.Colors.Green, Size = UDim2.fromScale(1, 1), Parent = barBack })
	UI.corner(barFill, 6)

	local nameBox = UI.new("TextBox", {
		Position = UDim2.fromOffset(0, 338),
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = UI.Colors.PanelLight,
		ClearTextOnFocus = false,
		PlaceholderText = "Name your creature",
		PlaceholderColor3 = UI.Colors.Muted,
		Text = "",
		Font = UI.BodyFont,
		TextColor3 = UI.Colors.Text,
		TextScaled = true,
		Parent = left,
	})
	UI.corner(nameBox, 10)
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), Parent = nameBox })
	UI.new("UITextSizeConstraint", { MaxTextSize = 22, Parent = nameBox })
	local nameStroke = UI.stroke(nameBox, UI.Colors.PanelLight, 2)
	local nameError = UI.label(left, "", {
		Position = UDim2.fromOffset(0, 382),
		Size = UDim2.new(1, 0, 0, 14),
		TextColor3 = UI.Colors.Red,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 13,
	})
	local function showNameError(text: string)
		nameError.Text = text
		nameStroke.Color = UI.Colors.Red
		nameStroke.Thickness = 3
		UI.shake(nameBox, 6, 0.25)
		Sfx.play("Miss", 0.8)
	end
	nameBox:GetPropertyChangedSignal("Text"):Connect(function()
		if nameError.Text ~= "" and not nameBox.Text:match("^%s*$") then
			nameError.Text = ""
			nameStroke.Color = UI.Colors.PanelLight
			nameStroke.Thickness = 2
		end
		if #nameBox.Text > Config.Assembly.maxNameLength then
			nameBox.Text = nameBox.Text:sub(1, Config.Assembly.maxNameLength)
		end
	end)

	local lifeButton = UI.button(left, "BRING TO LIFE (" .. Config.Assembly.cost .. ")", UI.Colors.Pink, {
		Position = UDim2.fromOffset(0, 402),
		Size = UDim2.new(1, 0, 0, 58),
	})

	---------------------------------------------------------------------------
	-- Right column: tabs + options
	---------------------------------------------------------------------------
	local right = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(316, 0), Size = UDim2.new(1, -316, 1, 0), Parent = content })
	local tabBar = UI.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 50),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 4,
		Parent = right,
	}, {
		UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }),
	})
	local options = UI.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 58),
		Size = UDim2.new(1, 0, 1, -118),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Parent = right,
	})
	local sizeRow = UI.new("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 52),
		Parent = right,
	}, {
		UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Center }),
	})

	local currentTab = "Body"
	local viewState = {} -- keeps the preview's rotation when it's rebuilt after each change
	local tabButtons = {}
	local refreshOptions -- forward declaration

	local function refreshPreview()
		for _, child in ipairs(previewHolder:GetChildren()) do
			child:Destroy()
		end
		UI.viewport(previewHolder, CreatureFactory.BuildCreation(design), { Size = UDim2.fromScale(1, 1), ViewState = viewState })
		UI.label(previewHolder, "Drag to rotate", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -6),
			Size = UDim2.new(1, 0, 0, 18),
			TextColor3 = UI.Colors.Muted,
			MaxTextSize = 14,
			ZIndex = 2,
		})
		local stability = Creations.Stability(design)
		stabilityLabel.Text = "Stability " .. stability .. "%" .. (if stability < 40 then "  (hard spark!)" else "")
		stabilityLabel.TextColor3 = stabilityColor(stability)
		barFill.Size = UDim2.fromScale(stability / 100, 1)
		barFill.BackgroundColor3 = stabilityColor(stability)
	end

	local function clearOptions()
		for _, child in ipairs(options:GetChildren()) do
			child:Destroy()
		end
		for _, child in ipairs(sizeRow:GetChildren()) do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
	end

	local function grid(cellW: number, cellH: number)
		UI.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(cellW, cellH),
			CellPadding = UDim2.fromOffset(8, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = options,
		})
	end

	-- An option card. selected = highlighted border.
	local function card(text: string, color: Color3, selected: boolean, onPick: () -> (), iconStyle: string?)
		local button = UI.button(options, "", UI.Colors.PanelLight)
		UI.stroke(button, if selected then UI.Colors.Pink else color, if selected then 4 else 2)
		if iconStyle then
			local icon = IngredientIcon.create(button, iconStyle, 30)
			icon.AnchorPoint = Vector2.new(0.5, 0)
			icon.Position = UDim2.fromScale(0.5, 0)
		end
		UI.label(button, text, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, if iconStyle then 26 else 40),
			TextWrapped = true,
			TextColor3 = color,
			MaxTextSize = 15,
		})
		button.Activated:Connect(function()
			onPick()
			refreshPreview()
			refreshOptions()
		end)
		return button
	end

	local function showBodyTab()
		grid(132, 60)
		for i, id in ipairs(bodies) do
			local def = Config.Creatures[id]
			card(def.name, UI.Colors.Text, design.body == id, function()
				design.body = id
			end).LayoutOrder = i
		end
	end

	local function showSlotTab(slot: string)
		local owned = state.parts or {}
		grid(132, 74)
		card("None", UI.Colors.Muted, design.parts[slot] == nil, function()
			design.parts[slot] = nil
		end).LayoutOrder = 0
		local count = 0
		for si, style in ipairs(Config.IngredientOrder) do
			local variants = owned[Config.PartKey(style, slot)]
			if variants then
				for vi, variant in ipairs(Config.PartVariants) do
					if variants[variant] then
						count += 1
						local current = design.parts[slot]
						local selected = current ~= nil and current.style == style and current.variant == variant
						local color = if variant == "Shiny" then Config.ShinyTint elseif variant == "Mutated" then UI.Colors.Yellow else UI.Colors.Text
						card(Config.PartName(style, slot, variant), color, selected, function()
							local size = if current then current.size else 2
							design.parts[slot] = { style = style, variant = variant, size = size }
						end, style).LayoutOrder = si * 10 + vi
					end
				end
			end
		end
		if count == 0 then
			local note = UI.label(options, "No " .. tabName(slot) .. " parts yet. Every experiment brews a part!", {
				TextColor3 = UI.Colors.Muted,
				TextWrapped = true,
				MaxTextSize = 16,
			})
			note.LayoutOrder = 999
		end
		-- size buttons for the chosen part
		local current = design.parts[slot]
		if current then
			UI.label(sizeRow, "Size:", { Size = UDim2.fromOffset(60, 30), MaxTextSize = 18 })
			for i, sizeName in ipairs(Config.PartSizeNames) do
				local selected = current.size == i
				local b = UI.button(sizeRow, sizeName, if selected then UI.Colors.Pink else UI.Colors.PanelLight, {
					Size = UDim2.fromOffset(60, 44),
					TextColor3 = if selected then Color3.fromRGB(25, 25, 35) else UI.Colors.Text,
				})
				b.Activated:Connect(function()
					current.size = i
					refreshPreview()
					refreshOptions()
				end)
			end
		end
	end

	local function showColorsTab()
		UI.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = options })
		local function swatchRow(title: string, field: string, order: number)
			UI.label(options, title, { Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18 }).LayoutOrder = order
			local row = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 112), LayoutOrder = order + 1, Parent = options }, {
				UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(44, 44), CellPadding = UDim2.fromOffset(8, 8) }),
			})
			local owned = state.colors or {}
			for i, color in ipairs(Config.Palette) do
				local unlocked = owned[tostring(i)] == true
				local selected = design[field] == i
				local swatch = UI.new("TextButton", {
					Text = if unlocked then "" else "?",
					Font = UI.TitleFont,
					TextScaled = true,
					TextColor3 = Color3.new(1, 1, 1),
					BackgroundColor3 = color,
					BackgroundTransparency = if unlocked then 0 else 0.7, -- locked colors are faded
					AutoButtonColor = unlocked,
					Parent = row,
				})
				UI.corner(swatch, 10)
				UI.stroke(swatch, if selected then Color3.new(1, 1, 1) else UI.Colors.Panel, if selected then 4 else 2)
				swatch.Activated:Connect(function()
					if not unlocked then
						UI.toast(screenGui, "Mix " .. Config.PaletteNames[i] .. " at the Bio-Gel Mixer to unlock it!", UI.Colors.Yellow)
						return
					end
					Sfx.play("Tap")
					design[field] = i
					refreshPreview()
					refreshOptions()
				end)
			end
		end
		swatchRow("Body color", "primary", 1)
		swatchRow("Part color", "secondary", 3)
		UI.label(options, "Faded colors are locked. Unlock them at the Bio-Gel Mixer.", {
			Size = UDim2.new(1, 0, 0, 20),
			TextColor3 = UI.Colors.Muted,
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 14,
		}).LayoutOrder = 10
	end

	refreshOptions = function()
		clearOptions()
		for tab, button in pairs(tabButtons) do
			button.BackgroundColor3 = if tab == currentTab then UI.Colors.Pink else UI.Colors.PanelLight
			button.TextColor3 = if tab == currentTab then Color3.fromRGB(25, 25, 35) else UI.Colors.Text
		end
		if currentTab == "Body" then
			showBodyTab()
		elseif currentTab == "Colors" then
			showColorsTab()
		else
			showSlotTab(currentTab)
		end
	end

	for i, tab in ipairs(TABS) do
		local b = UI.button(tabBar, tabName(tab), UI.Colors.PanelLight, { Size = UDim2.fromOffset(82, 44), LayoutOrder = i, TextColor3 = UI.Colors.Text })
		tabButtons[tab] = b
		b.Activated:Connect(function()
			currentTab = tab
			refreshOptions()
		end)
	end

	local working = false
	lifeButton.Activated:Connect(function()
		if working then
			return
		end
		if nameBox.Text:match("^%s*$") then
			showNameError("Give your creature a name first!")
			UI.toast(screenGui, "Give your creature a name first!", UI.Colors.Yellow)
			return
		end
		working = true
		design.name = nameBox.Text
		local callOk, done = pcall(bringToLife, screenGui, design, function()
			panel.Visible = false
		end, function(message: string)
			if message:lower():find("name") then
				showNameError(message)
			end
		end)
		working = false
		if not callOk then
			warn("[CreatureLab] Assembly error:", done)
			closed:Fire() -- never leave the player stuck
		elseif done then
			closed:Fire()
		end
	end)

	refreshPreview()
	refreshOptions()

	closed.Event:Wait()
	panel:Destroy()
	closed:Destroy()
end

return AssemblyBay
