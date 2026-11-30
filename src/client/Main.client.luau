-- Main client script: HUD, station panels, and the experiment flow.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CreatureFactory = require(Shared:WaitForChild("CreatureFactory"))
local UI = require(script.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local IngredientIcon = require(script.Parent:WaitForChild("IngredientIcon"))
local AssemblyBay = require(script.Parent:WaitForChild("AssemblyBay"))
local Trade = require(script.Parent:WaitForChild("Trade"))
local GelMixer = require(script.Parent:WaitForChild("GelMixer"))
local DnaSplicer = require(script.Parent:WaitForChild("Minigames"):WaitForChild("DnaSplicer"))
local SparkStarter = require(script.Parent:WaitForChild("Minigames"):WaitForChild("SparkStarter"))
local Gather = require(script.Parent:WaitForChild("Minigames"):WaitForChild("Gather"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local OpenStation = Remotes:WaitForChild("OpenStation")
local StateChanged = Remotes:WaitForChild("StateChanged")
local Announce = Remotes:WaitForChild("Announce")
local GetState = Remotes:WaitForChild("GetState")
local StartExperiment = Remotes:WaitForChild("StartExperiment")
local FinishExperiment = Remotes:WaitForChild("FinishExperiment")
local ResolveCreature = Remotes:WaitForChild("ResolveCreature")
local BuyIngredient = Remotes:WaitForChild("BuyIngredient")
local SetActive = Remotes:WaitForChild("SetActive")
local SellCreature = Remotes:WaitForChild("SellCreature")
local OpenGather = Remotes:WaitForChild("OpenGather")
local FinishGather = Remotes:WaitForChild("FinishGather")

local screenGui = UI.new("ScreenGui", {
	Name = "LabUI",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

local state = nil
local busy = false -- true while a panel or experiment is open
local onStateChanged: { () -> () } = {}

---------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------
local hud = UI.new("Frame", {
	Name = "HUD",
	BackgroundColor3 = UI.Colors.Panel,
	BackgroundTransparency = 0.15,
	Position = UDim2.fromOffset(12, 12),
	Size = UDim2.fromOffset(250, 96),
	Parent = screenGui,
})
UI.corner(hud, 14)
local coinsLabel = UI.label(hud, "Lab Coins: ...", {
	Position = UDim2.fromOffset(12, 8),
	Size = UDim2.new(1, -24, 0, 30),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = UI.Colors.Yellow,
	Font = UI.TitleFont,
})
local chipRow = UI.new("Frame", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(12, 46),
	Size = UDim2.new(1, -24, 0, 40),
	Parent = hud,
}, {
	UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }),
})
local chipLabels = {}
for _, id in ipairs(Config.IngredientOrder) do
	local chip = UI.new("Frame", {
		BackgroundColor3 = UI.Colors.PanelLight,
		Size = UDim2.fromOffset(52, 40),
		Parent = chipRow,
	})
	UI.corner(chip, 10)
	UI.stroke(chip, Config.Ingredients[id].color, 2)
	local icon = IngredientIcon.create(chip, id, 26)
	icon.Position = UDim2.fromOffset(2, 7)
	chipLabels[id] = UI.label(chip, "0", {
		Position = UDim2.fromOffset(26, 0),
		Size = UDim2.new(1, -28, 1, 0),
		TextColor3 = UI.Colors.Text,
		Font = UI.TitleFont,
	})
end

local menu = UI.new("Frame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 60),
	Size = UDim2.fromOffset(170, 170),
	Parent = screenGui,
}, {
	UI.new("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Right }),
})
local logButton = UI.button(menu, "Creature Log", UI.Colors.Green, { Size = UDim2.fromOffset(170, 48) })
local myButton = UI.button(menu, "My Creatures", UI.Colors.Blue, { Size = UDim2.fromOffset(170, 48) })
local tradeButton = UI.button(menu, "Trade", UI.Colors.Yellow, { Size = UDim2.fromOffset(170, 48) })

local lastCounts = {}
local function refreshHud()
	if not state then
		return
	end
	coinsLabel.Text = "Lab Coins: " .. state.coins
	for id, label in pairs(chipLabels) do
		local n = state.ingredients[id] or 0
		label.Text = tostring(n)
		-- little bounce when you gain an ingredient
		if lastCounts[id] and n > lastCounts[id] then
			local chip = label.Parent :: GuiObject
			local scale = chip:FindFirstChildOfClass("UIScale") or UI.new("UIScale", { Parent = chip })
			scale.Scale = 1.35
			game:GetService("TweenService"):Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		lastCounts[id] = n
	end
end

local function setState(newState)
	if not newState then
		return
	end
	state = newState
	refreshHud()
	for _, callback in ipairs(onStateChanged) do
		task.spawn(callback)
	end
end

StateChanged.OnClientEvent:Connect(setState)
task.spawn(function()
	setState(GetState:InvokeServer())
end)

Announce.OnClientEvent:Connect(function(text)
	UI.toast(screenGui, text, UI.Colors.Yellow)
end)

local function count(t): number
	local n = 0
	for _ in pairs(t) do
		n += 1
	end
	return n
end

---------------------------------------------------------------------------
-- Reveal
---------------------------------------------------------------------------
local function cameraShake(duration: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local t = 0
	while t < duration do
		t += task.wait()
		local strength = 0.4 * (1 - t / duration)
		humanoid.CameraOffset = Vector3.new((math.random() - 0.5) * strength, (math.random() - 0.5) * strength, 0)
	end
	humanoid.CameraOffset = Vector3.zero
end

local function showReveal(sessionId: string, result)
	local def = Config.Creatures[result.creatureId]
	local grade = nil
	for _, g in ipairs(Config.Grades) do
		if g.id == result.grade then
			grade = g
		end
	end

	UI.flash(screenGui)
	task.spawn(cameraShake, 0.5)
	Sfx.play("Reveal")
	if result.shiny or result.firstDiscovery then
		task.delay(0.4, Sfx.play, "Golden", 1.3)
	end

	local done = Instance.new("BindableEvent")
	local panel, content = UI.panel(screenGui, "IT'S ALIVE!", 640, 470)

	local model = CreatureFactory.Build(result.creatureId, { shiny = result.shiny, quirk = result.quirk })
	UI.viewport(content, model, { Size = UDim2.fromOffset(240, 240), Position = UDim2.fromOffset(0, 10) })

	local info = UI.new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(260, 0),
		Size = UDim2.new(1, -260, 1, -70),
		Parent = content,
	}, {
		UI.new("UIListLayout", { Padding = UDim.new(0, 4) }),
	})

	if result.firstDiscovery then
		UI.label(info, "NEW DISCOVERY!", { TextColor3 = UI.Colors.Pink, Font = UI.TitleFont, Size = UDim2.new(1, 0, 0, 30) })
	end
	UI.label(info, (if result.shiny then "Shiny " else "") .. def.name, {
		Font = UI.TitleFont,
		Size = UDim2.new(1, 0, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if result.shiny then Config.ShinyTint else UI.Colors.Text,
		MaxTextSize = 38,
	})
	UI.label(info, def.rarity, { TextColor3 = Config.Rarities[def.rarity].color, TextXAlignment = Enum.TextXAlignment.Left })
	UI.label(info, string.upper(result.grade) .. "  (" .. result.average .. ")", {
		Font = UI.TitleFont,
		TextColor3 = grade and grade.color or UI.Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 32),
	})
	UI.label(info, "Splice " .. result.splice .. "  -  Spark " .. result.spark, {
		TextColor3 = UI.Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 18,
	})
	UI.label(info, "Trait: " .. def.trait, { TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, Size = UDim2.new(1, 0, 0, 22) })
	if result.quirk then
		UI.label(info, "Quirk: " .. def.quirk.text, { TextColor3 = UI.Colors.Yellow, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, Size = UDim2.new(1, 0, 0, 22) })
	end
	UI.label(info, "+" .. result.coins .. " Lab Coins", { TextColor3 = UI.Colors.Yellow, TextXAlignment = Enum.TextXAlignment.Left, Font = UI.TitleFont })
	if result.part then
		local p = result.part
		UI.label(info, "Part brewed: " .. Config.PartName(p.style, p.slot, p.variant) .. (if p.isNew then "  NEW!" else ""), {
			TextColor3 = if p.variant == "Shiny" then Config.ShinyTint else UI.Colors.Pink,
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 18,
			Size = UDim2.new(1, 0, 0, 22),
		})
	end

	local buttons = UI.new("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.new(1, 0, 0, 56),
		Parent = content,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 16),
		}),
	})
	local keep = UI.button(buttons, "Keep it!", UI.Colors.Green, { Size = UDim2.fromOffset(200, 56) })
	local sell = UI.button(buttons, "Sell (+" .. result.sellValue .. ")", UI.Colors.Yellow, { Size = UDim2.fromOffset(200, 56) })

	local working = false
	local function resolve(action: string)
		if working then
			return
		end
		working = true
		local ok, err = ResolveCreature:InvokeServer(sessionId, action)
		working = false
		if ok then
			Sfx.play("Coins", if action == "Sell" then 1.3 else 1)
			if action == "Keep" then
				UI.toast(screenGui, def.name .. " is following you!", UI.Colors.Green)
			end
			done:Fire()
		else
			UI.toast(screenGui, err or "Something went wrong.", UI.Colors.Red)
		end
	end
	keep.Activated:Connect(function()
		resolve("Keep")
	end)
	sell.Activated:Connect(function()
		resolve("Sell")
	end)

	done.Event:Wait()
	panel:Destroy()
	done:Destroy()
end

---------------------------------------------------------------------------
-- Experiment: pick ingredients -> DNA Splicer -> Spark Starter -> reveal
---------------------------------------------------------------------------
-- A dim backdrop that stays up for the whole experiment, so the world never
-- flashes through between the mini-games and the reveal.
local function makeBackdrop(): (Frame, TextLabel)
	return UI.backdrop(screenGui)
end

local function runExperiment(sessionId: string, a: string, b: string)
	local backdrop, status = makeBackdrop()
	local ok, err = pcall(function()
		local splice = DnaSplicer.Run(screenGui, Config.Ingredients[a].color, Config.Ingredients[b].color)
		local spark = SparkStarter.Run(screenGui)
		status.Text = "Bringing it to life..."
		local result = FinishExperiment:InvokeServer(sessionId, { splice = splice, spark = spark })
		status.Text = ""
		if not result then
			UI.toast(screenGui, "The experiment failed. Try again!", UI.Colors.Red)
			return
		end
		showReveal(sessionId, result)
	end)
	backdrop:Destroy()
	if not ok then
		error(err, 0)
	end
end

local function openPicker()
	local finished = Instance.new("BindableEvent")
	local panel, content = UI.panel(screenGui, "PICK 2 INGREDIENTS", 640, 430, function()
		finished:Fire(nil)
	end)

	local slots = { nil, nil }
	local slotFrames = {}

	local slotRow = UI.new("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 80),
		Parent = content,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 12),
		}),
	})
	for i = 1, 2 do
		local slot = UI.button(slotRow, "?", UI.Colors.PanelLight, { Size = UDim2.fromOffset(180, 70), TextColor3 = UI.Colors.Text })
		slot.LayoutOrder = i * 2
		slotFrames[i] = slot
	end
	UI.label(slotRow, "+", { Size = UDim2.fromOffset(30, 40), LayoutOrder = 3, Font = UI.TitleFont })

	local hint = UI.label(content, "Tap ingredients below. Tap a slot to clear it.", {
		Position = UDim2.fromOffset(0, 88),
		TextColor3 = UI.Colors.Muted,
		MaxTextSize = 18,
	})

	local grid = UI.new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 124),
		Size = UDim2.new(1, 0, 0, 100),
		Parent = content,
	}, {
		UI.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(140, 90),
			CellPadding = UDim2.fromOffset(10, 10),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	})

	local start = UI.button(content, "START EXPERIMENT", UI.Colors.Pink, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(300, 60),
	})

	local function refresh()
		for i = 1, 2 do
			local id = slots[i]
			slotFrames[i].Text = if id then Config.Ingredients[id].name else "?"
			slotFrames[i].BackgroundColor3 = if id then Config.Ingredients[id].color else UI.Colors.PanelLight
			slotFrames[i].TextColor3 = if id then Color3.fromRGB(25, 25, 35) else UI.Colors.Text
		end
		if slots[1] and slots[2] then
			local creatureId = Config.CreatureForRecipe(slots[1], slots[2])
			local known = creatureId and state and state.log[creatureId]
			hint.Text = if known then ("Known recipe: " .. Config.Creatures[creatureId].name) else "Unknown result... what will it be?"
		else
			hint.Text = "Tap ingredients below. Tap a slot to clear it."
		end
	end

	for i = 1, 2 do
		slotFrames[i].Activated:Connect(function()
			slots[i] = nil
			refresh()
		end)
	end

	for _, id in ipairs(Config.IngredientOrder) do
		local ing = Config.Ingredients[id]
		local button = UI.button(grid, "", UI.Colors.PanelLight)
		UI.stroke(button, ing.color, 3)
		local icon = IngredientIcon.create(button, id, 40)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.fromScale(0.5, 0)
		UI.label(button, ing.name .. "  x" .. (state and state.ingredients[id] or 0), {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 24),
			MaxTextSize = 18,
		})
		button.Activated:Connect(function()
			local have = state and state.ingredients[id] or 0
			local using = (if slots[1] == id then 1 else 0) + (if slots[2] == id then 1 else 0)
			if have - using <= 0 then
				UI.toast(screenGui, "Out of " .. ing.name .. "! Visit the Supply Shelf.", UI.Colors.Red)
				return
			end
			if not slots[1] then
				slots[1] = id
			elseif not slots[2] then
				slots[2] = id
			else
				slots[2] = id
			end
			refresh()
		end)
	end

	start.Activated:Connect(function()
		if not (slots[1] and slots[2]) then
			UI.toast(screenGui, "Pick two ingredients first!", UI.Colors.Yellow)
			return
		end
		local ok, sessionIdOrError = StartExperiment:InvokeServer(slots[1], slots[2])
		if ok then
			finished:Fire({ sessionId = sessionIdOrError, a = slots[1], b = slots[2] })
		else
			UI.toast(screenGui, sessionIdOrError or "Couldn't start.", UI.Colors.Red)
		end
	end)

	refresh()
	local choice = finished.Event:Wait()
	panel:Destroy()
	finished:Destroy()
	if choice then
		runExperiment(choice.sessionId, choice.a, choice.b)
	end
end

---------------------------------------------------------------------------
-- Shop
---------------------------------------------------------------------------
local function openShop()
	local closed = Instance.new("BindableEvent")
	local panel, content = UI.panel(screenGui, "SUPPLY SHELF", 600, 440, function()
		closed:Fire()
	end)
	local list = UI.new("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = content,
	}, {
		UI.new("UIListLayout", { Padding = UDim.new(0, 10) }),
	})

	local ownedLabels = {}
	for _, id in ipairs(Config.IngredientOrder) do
		local ing = Config.Ingredients[id]
		local row = UI.new("Frame", { BackgroundColor3 = UI.Colors.PanelLight, Size = UDim2.new(1, 0, 0, 70), Parent = list })
		UI.corner(row, 12)
		local chip = UI.new("Frame", { BackgroundColor3 = UI.Colors.Panel, Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(50, 50), Parent = row })
		UI.corner(chip, 10)
		UI.stroke(chip, ing.color, 2)
		local icon = IngredientIcon.create(chip, id, 40)
		icon.Position = UDim2.fromOffset(5, 5)
		UI.label(row, ing.name, { Position = UDim2.fromOffset(72, 8), Size = UDim2.new(0, 200, 0, 28), TextXAlignment = Enum.TextXAlignment.Left })
		ownedLabels[id] = UI.label(row, "", {
			Position = UDim2.fromOffset(72, 38),
			Size = UDim2.new(0, 200, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = UI.Colors.Muted,
			MaxTextSize = 16,
		})
		for i, amount in ipairs({ 1, 5 }) do
			local buy = UI.button(row, "Buy " .. amount .. " (" .. ing.price * amount .. ")", UI.Colors.Yellow, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10 - (2 - i) * 135, 0.5, 0),
				Size = UDim2.fromOffset(125, 46),
			})
			buy.Activated:Connect(function()
				local ok, err = BuyIngredient:InvokeServer(id, amount)
				if not ok then
					UI.toast(screenGui, err or "Couldn't buy.", UI.Colors.Red)
				end
			end)
		end
	end

	local function refresh()
		if not (state and panel.Parent) then
			return
		end
		for id, label in pairs(ownedLabels) do
			label.Text = "You have " .. (state.ingredients[id] or 0) .. "  -  " .. state.coins .. " coins"
		end
	end
	table.insert(onStateChanged, refresh)
	refresh()

	closed.Event:Wait()
	table.remove(onStateChanged, table.find(onStateChanged, refresh))
	panel:Destroy()
	closed:Destroy()
end

---------------------------------------------------------------------------
-- Creature Log
---------------------------------------------------------------------------
local function openLog()
	local closed = Instance.new("BindableEvent")
	local found = state and count(state.log) or 0
	local panel, content = UI.panel(screenGui, "CREATURE LOG  " .. found .. "/" .. #Config.CreatureOrder, 720, 520, function()
		closed:Fire()
	end)
	local grid = UI.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Parent = content,
	}, {
		UI.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(152, 200),
			CellPadding = UDim2.fromOffset(10, 10),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	})

	for _, id in ipairs(Config.CreatureOrder) do
		local def = Config.Creatures[id]
		local entry = state and state.log[id]
		local card = UI.new("Frame", { BackgroundColor3 = UI.Colors.PanelLight, Parent = grid })
		UI.corner(card, 12)
		if entry then
			UI.stroke(card, Config.Rarities[def.rarity].color, 2)
		end
		local model = CreatureFactory.Build(id, { silhouette = not entry, shiny = entry and entry.shiny })
		UI.viewport(card, model, {
			Size = UDim2.new(1, -16, 0, 110),
			Position = UDim2.fromOffset(8, 8),
			BackgroundColor3 = UI.Colors.Panel,
			Spin = entry ~= nil,
			Draggable = false, -- inside a scrolling grid: swipes should scroll
		})
		UI.label(card, if entry then def.name else "???", { Position = UDim2.fromOffset(6, 122), Size = UDim2.new(1, -12, 0, 24), Font = UI.TitleFont })
		UI.label(card, def.rarity, {
			Position = UDim2.fromOffset(6, 146),
			Size = UDim2.new(1, -12, 0, 18),
			TextColor3 = Config.Rarities[def.rarity].color,
			MaxTextSize = 16,
		})
		local detail = "Not discovered"
		if entry then
			detail = Config.Ingredients[def.recipe[1]].name:match("^%S+") .. " + " .. Config.Ingredients[def.recipe[2]].name:match("^%S+")
			if entry.shiny then
				detail ..= "  *SHINY*"
			end
		end
		UI.label(card, detail, {
			Position = UDim2.fromOffset(6, 168),
			Size = UDim2.new(1, -12, 0, 18),
			TextColor3 = if entry and entry.shiny then Config.ShinyTint else UI.Colors.Muted,
			MaxTextSize = 14,
		})
	end

	closed.Event:Wait()
	panel:Destroy()
	closed:Destroy()
end

---------------------------------------------------------------------------
-- My Creatures (switch follower, sell)
---------------------------------------------------------------------------
local function openMyCreatures()
	local closed = Instance.new("BindableEvent")
	local panel, content = UI.panel(screenGui, "MY CREATURES", 600, 500, function()
		closed:Fire()
	end)
	local header = UI.label(content, "", { TextColor3 = UI.Colors.Muted, MaxTextSize = 18 })
	local list = UI.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.new(1, 0, 1, -32),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Parent = content,
	})

	local function rebuild()
		if not (state and panel.Parent) then
			return
		end
		for _, child in ipairs(list:GetChildren()) do
			child:Destroy()
		end
		UI.new("UIListLayout", { Padding = UDim.new(0, 8), Parent = list })
		header.Text = #state.creatures .. " / " .. state.maxStorage .. " creature slots used"
		if #state.creatures == 0 then
			UI.label(list, "No creatures yet. Start an experiment at the DNA Splicer!", { TextColor3 = UI.Colors.Muted, MaxTextSize = 18 })
		end
		for index, entry in ipairs(state.creatures) do
			local row = UI.new("Frame", { BackgroundColor3 = UI.Colors.PanelLight, Size = UDim2.new(1, -10, 0, 64), Parent = list })
			UI.corner(row, 10)
			local name, subtitle, subColor
			if entry.design then
				-- a player creation
				name = entry.design.name .. (if entry.quirk then " (quirky)" else "")
				subtitle = "Designed by " .. (entry.designerName or "someone")
				subColor = UI.Colors.Pink
			else
				local def = Config.Creatures[entry.id]
				name = (if entry.shiny then "Shiny " else "") .. def.name .. (if entry.quirk then " (quirky)" else "")
				subtitle = def.rarity
				subColor = Config.Rarities[def.rarity].color
			end
			UI.label(row, name, {
				Position = UDim2.fromOffset(12, 8),
				Size = UDim2.new(0, 260, 0, 26),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = if entry.shiny then Config.ShinyTint else UI.Colors.Text,
			})
			UI.label(row, subtitle, {
				Position = UDim2.fromOffset(12, 36),
				Size = UDim2.new(0, 260, 0, 18),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = subColor,
				MaxTextSize = 15,
			})
			local following = state.active == index
			local follow = UI.button(row, if following then "Following" else "Follow", if following then UI.Colors.PanelLight else UI.Colors.Green, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -150, 0.5, 0),
				Size = UDim2.fromOffset(120, 44),
			})
			follow.Activated:Connect(function()
				if not following then
					SetActive:InvokeServer(index)
				end
			end)
			local value = if entry.design then Config.Assembly.sellValue else Config.SellValue(entry.id, entry.shiny)
			local sell = UI.button(row, "Sell +" .. value, UI.Colors.Yellow, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(126, 44),
			})
			sell.Activated:Connect(function()
				SellCreature:InvokeServer(index)
			end)
		end
	end
	table.insert(onStateChanged, rebuild)
	rebuild()

	closed.Event:Wait()
	table.remove(onStateChanged, table.find(onStateChanged, rebuild))
	panel:Destroy()
	closed:Destroy()
end

---------------------------------------------------------------------------
-- Wiring: only one panel at a time
---------------------------------------------------------------------------
local function open(fn: () -> ())
	if busy or not state then
		return
	end
	busy = true
	menu.Visible = false
	ProximityPromptService.Enabled = false -- hide "Start Experiment" etc. while a panel is open
	local ok, err = pcall(fn)
	if not ok then
		warn("[CreatureLab] UI error:", err)
	end
	ProximityPromptService.Enabled = true
	menu.Visible = true
	busy = false
end

OpenStation.OnClientEvent:Connect(function(station)
	if station == "Experiment" then
		open(openPicker)
	elseif station == "Shop" then
		open(openShop)
	elseif station == "Mixer" then
		open(function()
			GelMixer.Open(screenGui, function()
				return state
			end)
		end)
	elseif station == "Assembly" then
		open(function()
			AssemblyBay.Open(screenGui, function()
				return state
			end)
		end)
	end
end)
-- Gathering: the server reserved a spot for us; play its micro-game
OpenGather.OnClientEvent:Connect(function(sessionId, kind, rare)
	if busy or not state then
		FinishGather:InvokeServer(sessionId, { cancel = true })
		return
	end
	open(function()
		local score = Gather.Run(screenGui, kind, rare)
		local result = FinishGather:InvokeServer(sessionId, { score = score })
		local name = Config.Ingredients[kind].name
		if result and result.success then
			Sfx.play("Coins", 1.1)
			local text = "+" .. result.amount .. " " .. name
			if result.rare then
				text ..= "  (RARE! +" .. result.coins .. " coins)"
			end
			UI.toast(screenGui, text, if result.rare then Config.ShinyTint else UI.Colors.Green)
		elseif result and result.reason then
			UI.toast(screenGui, result.reason, UI.Colors.Red)
		else
			UI.toast(screenGui, "Nothing this time. Try again!", UI.Colors.Muted)
		end
	end)
end)

logButton.Activated:Connect(function()
	open(openLog)
end)
myButton.Activated:Connect(function()
	open(openMyCreatures)
end)
tradeButton.Activated:Connect(function()
	open(Trade.OpenPlayerList)
end)

Trade.Init(screenGui, {
	getState = function()
		return state
	end,
	isBusy = function()
		return busy
	end,
	open = open,
})
