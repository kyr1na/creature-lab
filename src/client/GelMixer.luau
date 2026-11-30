-- GelMixer (client): the Bio-Gel Mixer station. Lists the colors you can unlock,
-- what each mix costs, and runs the pour mini-game.
--
--   GelMixer.Open(screenGui, getState)  -- yields until the player closes it

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local IngredientIcon = require(script.Parent:WaitForChild("IngredientIcon"))
local BioGel = require(script.Parent:WaitForChild("Minigames"):WaitForChild("BioGel"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StartMix = Remotes:WaitForChild("StartMix")
local FinishMix = Remotes:WaitForChild("FinishMix")

local GelMixer = {}
local cfg = Config.GelMixer

-- Plays one mix. Returns when the result has been shown.
local function playMix(screenGui: ScreenGui, index: number)
	local ok, sessionIdOrError = StartMix:InvokeServer(index)
	if not ok then
		UI.toast(screenGui, sessionIdOrError or "Couldn't start the mix.", UI.Colors.Red)
		return
	end
	local backdrop, status = UI.backdrop(screenGui)
	local success, err = pcall(function()
		local amounts = BioGel.Run(screenGui, index)
		status.Text = "Mixing..."
		local result = FinishMix:InvokeServer(sessionIdOrError, amounts)
		status.Text = ""
		if not result then
			UI.toast(screenGui, "The mix didn't take. Try again!", UI.Colors.Red)
			return
		end
		local name = Config.PaletteNames[index]
		if result.unlocked then
			UI.flash(screenGui, Config.Palette[index])
			Sfx.play("Reveal")
			local text = name .. " unlocked! (" .. result.score .. "% match)"
			if result.perfect then
				text = "PERFECT MIX! " .. text .. " +" .. result.coins .. " coins"
			end
			UI.toast(screenGui, text, UI.Colors.Green)
		else
			Sfx.play("Miss", 0.7)
			UI.toast(screenGui, "Only " .. result.score .. "% match. You need " .. cfg.unlockScore .. "%. Try again!", UI.Colors.Yellow)
		end
	end)
	backdrop:Destroy()
	if not success then
		warn("[CreatureLab] Mixer error:", err)
	end
end

function GelMixer.Open(screenGui: ScreenGui, getState: () -> any)
	while true do
		local state = getState()
		local choice = Instance.new("BindableEvent")
		local panel, content = UI.panel(screenGui, "BIO-GEL MIXER", 720, 560, function()
			choice:Fire(nil)
		end)
		UI.label(content, "Mix gels to unlock new colors for your creations. Each try uses the ingredients shown.", {
			Size = UDim2.new(1, 0, 0, 22),
			TextColor3 = UI.Colors.Muted,
			MaxTextSize = 16,
		})
		local grid = UI.new("ScrollingFrame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 32),
			Size = UDim2.new(1, 0, 1, -32),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 6,
			Parent = content,
		}, {
			UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(160, 196), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		})

		local indexes = {}
		for index in pairs(cfg.recipes) do
			table.insert(indexes, index)
		end
		table.sort(indexes)

		for order, index in ipairs(indexes) do
			local unlocked = state and state.colors and state.colors[tostring(index)]
			local card = UI.new("Frame", { BackgroundColor3 = UI.Colors.PanelLight, LayoutOrder = order, Parent = grid })
			UI.corner(card, 12)
			UI.stroke(card, if unlocked then UI.Colors.Green else UI.Colors.Panel, 2)
			local swatch = UI.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 10),
				Size = UDim2.fromOffset(64, 64),
				BackgroundColor3 = Config.Palette[index],
				Parent = card,
			})
			UI.corner(swatch, 999)
			UI.label(card, Config.PaletteNames[index], { Position = UDim2.fromOffset(4, 80), Size = UDim2.new(1, -8, 0, 24), Font = UI.TitleFont, MaxTextSize = 20 })

			if unlocked then
				UI.label(card, "UNLOCKED", { Position = UDim2.fromOffset(4, 140), Size = UDim2.new(1, -8, 0, 24), TextColor3 = UI.Colors.Green, Font = UI.TitleFont, MaxTextSize = 18 })
			else
				-- cost: ingredient icons + amounts
				local costRow = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 108), Size = UDim2.new(1, -8, 0, 28), Parent = card }, {
					UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4) }),
				})
				local affordable = true
				for _, id in ipairs(Config.IngredientOrder) do
					local n = Config.GelCost(index)[id]
					if n then
						IngredientIcon.create(costRow, id, 24)
						local have = state and state.ingredients[id] or 0
						if have < n then
							affordable = false
						end
						UI.label(costRow, "x" .. n, {
							Size = UDim2.fromOffset(26, 24),
							TextColor3 = if have >= n then UI.Colors.Text else UI.Colors.Red,
							MaxTextSize = 16,
						})
					end
				end
				local mixButton = UI.button(card, "MIX", if affordable then UI.Colors.Green else UI.Colors.PanelLight, {
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -8),
					Size = UDim2.new(1, -16, 0, 44),
					TextColor3 = if affordable then Color3.fromRGB(25, 25, 35) else UI.Colors.Muted,
				})
				mixButton.Activated:Connect(function()
					if affordable then
						choice:Fire(index)
					else
						UI.toast(screenGui, "Not enough ingredients. Gather more outside!", UI.Colors.Yellow)
					end
				end)
			end
		end

		local picked = choice.Event:Wait()
		panel:Destroy()
		choice:Destroy()
		if not picked then
			return
		end
		playMix(screenGui, picked)
		task.wait(0.2) -- let the new state arrive, then show the list again
	end
end

return GelMixer
