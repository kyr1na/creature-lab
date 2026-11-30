-- Trade (client): the player list, incoming request cards, and the trade window.
--
--   Trade.Init(screenGui, { getState, isBusy, open })
--   Trade.OpenPlayerList()  -- yields until closed (call through `open`)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CreatureFactory = require(Shared:WaitForChild("CreatureFactory"))
local UI = require(script.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local IngredientIcon = require(script.Parent:WaitForChild("IngredientIcon"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local TradeEvent = Remotes:WaitForChild("TradeEvent")
local RequestTrade = Remotes:WaitForChild("RequestTrade")
local RespondTrade = Remotes:WaitForChild("RespondTrade")
local TradeAction = Remotes:WaitForChild("TradeAction")

local Trade = {}

local screenGui: ScreenGui
local deps
local window = nil -- the open trade window's controller, if any
local latestView = nil

---------------------------------------------------------------------------
-- Creature card (used in the trade window and the add-creature picker)
---------------------------------------------------------------------------
local function entryName(entry): string
	if entry.design then
		return entry.design.name
	end
	local def = Config.Creatures[entry.id]
	return (if entry.shiny then "Shiny " else "") .. (def and def.name or "?")
end

local function creatureCard(parent: Instance, entry, onClick: (() -> ())?, order: number?): GuiObject
	local card = UI.new("TextButton", {
		Text = "",
		AutoButtonColor = onClick ~= nil,
		BackgroundColor3 = UI.Colors.PanelLight,
		LayoutOrder = order or 0,
		Parent = parent,
	})
	UI.corner(card, 10)
	UI.stroke(card, if entry.shiny then Config.ShinyTint elseif entry.design then UI.Colors.Pink else UI.Colors.Panel, 2)
	UI.viewport(card, CreatureFactory.BuildEntry(entry), {
		Size = UDim2.new(1, -12, 0, 80),
		Position = UDim2.fromOffset(6, 6),
		BackgroundColor3 = UI.Colors.Panel,
		Draggable = false,
	})
	UI.label(card, entryName(entry), {
		Position = UDim2.fromOffset(4, 90),
		Size = UDim2.new(1, -8, 0, 20),
		Font = UI.TitleFont,
		MaxTextSize = 16,
		TextColor3 = if entry.shiny then Config.ShinyTint else UI.Colors.Text,
	})
	local sub
	if entry.design then
		sub = "by " .. (entry.designerName or "?")
	else
		local def = Config.Creatures[entry.id]
		sub = def and def.rarity or ""
	end
	UI.label(card, sub .. (if entry.quirk then " - quirky" else ""), {
		Position = UDim2.fromOffset(4, 110),
		Size = UDim2.new(1, -8, 0, 16),
		TextColor3 = if entry.design then UI.Colors.Pink else UI.Colors.Muted,
		MaxTextSize = 13,
	})
	if onClick then
		card.Activated:Connect(onClick)
	end
	return card
end

---------------------------------------------------------------------------
-- Picker: choose one of your creatures to add
---------------------------------------------------------------------------
local function pickCreature(offeredUids: { [string]: boolean }): string?
	local state = deps.getState()
	local chosen = Instance.new("BindableEvent")
	local panel, content = UI.panel(screenGui, "ADD A CREATURE", 620, 480, function()
		chosen:Fire(nil)
	end)
	local list = UI.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Parent = content,
	}, {
		UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(130, 132), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local count = 0
	for i, entry in ipairs(state and state.creatures or {}) do
		if entry.uid and not offeredUids[entry.uid] then
			count += 1
			creatureCard(list, entry, function()
				chosen:Fire(entry.uid)
			end, i)
		end
	end
	if count == 0 then
		UI.label(list, "No more creatures to add.", { TextColor3 = UI.Colors.Muted })
	end
	local uid = chosen.Event:Wait()
	panel:Destroy()
	chosen:Destroy()
	return uid
end

---------------------------------------------------------------------------
-- Trade window
---------------------------------------------------------------------------
local function runWindow(tradeId: string, otherName: string)
	local closed = Instance.new("BindableEvent")
	local panel, content = UI.panel(screenGui, "TRADE WITH " .. string.upper(otherName), 860, 600)
	local view = nil
	local busyAction = false

	local function act(action: string, a1: any?, a2: any?)
		if busyAction then
			return
		end
		busyAction = true
		local ok, err = TradeAction:InvokeServer(tradeId, action, a1, a2)
		busyAction = false
		if not ok and err then
			UI.toast(screenGui, err, UI.Colors.Red)
		end
	end

	local function column(x: number, title: string)
		local col = UI.new("Frame", {
			BackgroundColor3 = UI.Colors.PanelLight,
			BackgroundTransparency = 0.5,
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.new(0.5, -6, 1, -70),
			Parent = content,
		})
		UI.corner(col, 12)
		local stroke = UI.stroke(col, UI.Colors.PanelLight, 2)
		UI.label(col, title, { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -140, 0, 26), Font = UI.TitleFont, TextXAlignment = Enum.TextXAlignment.Left })
		local badge = UI.label(col, "", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 10),
			Size = UDim2.fromOffset(120, 22),
			Font = UI.TitleFont,
			TextColor3 = UI.Colors.Green,
			TextXAlignment = Enum.TextXAlignment.Right,
			MaxTextSize = 18,
		})
		local grid = UI.new("ScrollingFrame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(8, 40),
			Size = UDim2.new(1, -16, 1, -130),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 6,
			Parent = col,
		})
		local ingredientsRow = UI.new("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 8, 1, -8),
			Size = UDim2.new(1, -16, 0, 78),
			Parent = col,
		}, {
			UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		})
		return { frame = col, stroke = stroke, badge = badge, grid = grid, ingredients = ingredientsRow }
	end

	local mine = column(0, "YOUR OFFER")
	local theirs = column(0, string.upper(otherName) .. "'S OFFER")
	theirs.frame.Position = UDim2.new(0.5, 6, 0, 0)

	local status = UI.label(content, "", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -30),
		Size = UDim2.new(1, -380, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 20,
	})
	UI.label(content, "Any change un-accepts both sides. Check the offer before you accept!", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -4),
		Size = UDim2.new(1, -380, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = UI.Colors.Muted,
		MaxTextSize = 14,
	})
	local acceptButton = UI.button(content, "ACCEPT", UI.Colors.Green, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -170, 1, 0),
		Size = UDim2.fromOffset(190, 58),
	})
	local cancelButton = UI.button(content, "CANCEL", UI.Colors.Red, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		Size = UDim2.fromOffset(160, 58),
	})
	acceptButton.Activated:Connect(function()
		if view then
			act("Accept", not view.youAccepted)
		end
	end)
	cancelButton.Activated:Connect(function()
		act("Cancel")
	end)

	local function clear(frame: Instance)
		for _, child in ipairs(frame:GetChildren()) do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
	end

	local function fillColumn(col, offer, isMine: boolean)
		clear(col.grid)
		UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(122, 132), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = col.grid })
		local offered = {}
		for i, entry in ipairs(offer.creatures) do
			offered[entry.uid] = true
			creatureCard(col.grid, entry, if isMine then function()
				act("RemoveCreature", entry.uid) -- tap your own card to take it back
			end else nil, i)
		end
		if isMine and #offer.creatures < Config.Trading.maxCreatures then
			local add = UI.button(col.grid, "+ Add\ncreature", UI.Colors.PanelLight, { TextColor3 = UI.Colors.Text, LayoutOrder = 999 })
			add.Activated:Connect(function()
				local uid = pickCreature(offered)
				if uid then
					act("AddCreature", uid)
				end
			end)
		end

		clear(col.ingredients)
		local state = deps.getState()
		for _, id in ipairs(Config.IngredientOrder) do
			local amount = offer.ingredients[id] or 0
			local chip = UI.new("Frame", { BackgroundColor3 = UI.Colors.Panel, Size = UDim2.fromOffset(88, 78), Parent = col.ingredients })
			UI.corner(chip, 10)
			UI.stroke(chip, if amount > 0 then Config.Ingredients[id].color else UI.Colors.PanelLight, 2)
			local icon = IngredientIcon.create(chip, id, 28)
			icon.Position = UDim2.fromOffset(6, 6)
			UI.label(chip, "x" .. amount, { Position = UDim2.fromOffset(38, 8), Size = UDim2.fromOffset(46, 24), Font = UI.TitleFont, MaxTextSize = 20 })
			if isMine then
				local have = state and state.ingredients[id] or 0
				local minus = UI.button(chip, "-", UI.Colors.PanelLight, { Position = UDim2.fromOffset(6, 40), Size = UDim2.fromOffset(36, 32), TextColor3 = UI.Colors.Text })
				local plus = UI.button(chip, "+", UI.Colors.PanelLight, { Position = UDim2.fromOffset(46, 40), Size = UDim2.fromOffset(36, 32), TextColor3 = UI.Colors.Text })
				minus.Activated:Connect(function()
					if amount > 0 then
						act("SetIngredient", id, amount - 1)
					end
				end)
				plus.Activated:Connect(function()
					if amount < have then
						act("SetIngredient", id, amount + 1)
					else
						UI.toast(screenGui, "You don't have more " .. Config.Ingredients[id].name .. ".", UI.Colors.Yellow)
					end
				end)
			end
		end
	end

	local countdownStart: number? = nil
	local function render(v)
		view = v
		fillColumn(mine, v.you, true)
		fillColumn(theirs, v.them, false)
		mine.badge.Text = if v.youAccepted then "ACCEPTED" else ""
		theirs.badge.Text = if v.themAccepted then "ACCEPTED" else ""
		mine.stroke.Color = if v.youAccepted then UI.Colors.Green else UI.Colors.PanelLight
		theirs.stroke.Color = if v.themAccepted then UI.Colors.Green else UI.Colors.PanelLight
		acceptButton.Text = if v.youAccepted then "UN-ACCEPT" else "ACCEPT"
		acceptButton.BackgroundColor3 = if v.youAccepted then UI.Colors.Yellow else UI.Colors.Green
		countdownStart = if v.countdown then os.clock() else nil
		if v.countdown then
			Sfx.play("Charge", 1.2)
		elseif v.youAccepted then
			status.Text = "Waiting for " .. otherName .. " to accept..."
			status.TextColor3 = UI.Colors.Text
		elseif v.themAccepted then
			status.Text = otherName .. " accepted! Check their offer, then accept."
			status.TextColor3 = UI.Colors.Green
		else
			status.Text = "Add creatures or ingredients, then press Accept."
			status.TextColor3 = UI.Colors.Text
		end
		if v.notice then
			UI.toast(screenGui, v.notice, UI.Colors.Red)
		end
	end

	-- countdown text
	local heartbeat = RunService.Heartbeat:Connect(function()
		if countdownStart and view and view.countdown then
			local left = math.max(0, view.countdown - (os.clock() - countdownStart))
			status.Text = "Trading in " .. math.ceil(left) .. "..."
			status.TextColor3 = UI.Colors.Yellow
		end
	end)

	window = {
		update = render,
		close = function(reason: string)
			closed:Fire(reason)
		end,
	}
	if latestView and latestView.id == tradeId then
		render(latestView)
	end

	local reason = closed.Event:Wait()
	window = nil
	latestView = nil
	heartbeat:Disconnect()
	panel:Destroy()
	closed:Destroy()
	if reason == "Trade complete!" then
		UI.flash(screenGui, Color3.fromRGB(200, 255, 210))
		Sfx.play("Reveal")
		UI.toast(screenGui, "Trade complete!", UI.Colors.Green)
	else
		UI.toast(screenGui, reason or "Trade closed.", UI.Colors.Muted)
	end
end

---------------------------------------------------------------------------
-- Incoming request card (not a modal: sits on the right side)
---------------------------------------------------------------------------
local function showRequest(fromUserId: number, fromName: string)
	Sfx.play("Golden", 1.1, 0.7)
	local card = UI.new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.55, 0),
		Size = UDim2.fromOffset(300, 124),
		BackgroundColor3 = UI.Colors.Panel,
		ZIndex = 90,
		Parent = screenGui,
	})
	UI.corner(card, 14)
	UI.stroke(card, UI.Colors.Yellow, 3)
	UI.label(card, fromName .. " wants to trade!", {
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.new(1, -24, 0, 28),
		Font = UI.TitleFont,
		ZIndex = 91,
	})
	local accept = UI.button(card, "Accept", UI.Colors.Green, { Position = UDim2.fromOffset(12, 56), Size = UDim2.fromOffset(130, 52), ZIndex = 91 })
	local decline = UI.button(card, "Decline", UI.Colors.Red, { Position = UDim2.new(1, -142, 0, 56), Size = UDim2.fromOffset(130, 52), ZIndex = 91 })
	local done = false
	local function finish()
		done = true
		card:Destroy()
	end
	accept.Activated:Connect(function()
		if done then
			return
		end
		if deps.isBusy() then
			UI.toast(screenGui, "Close your current window first, then accept.", UI.Colors.Yellow)
			return
		end
		finish()
		local ok, err = RespondTrade:InvokeServer(fromUserId, true)
		if not ok then
			UI.toast(screenGui, err or "Couldn't start the trade.", UI.Colors.Red)
		end
	end)
	decline.Activated:Connect(function()
		if not done then
			finish()
			RespondTrade:InvokeServer(fromUserId, false)
		end
	end)
	task.delay(Config.Trading.requestSeconds, function()
		if not done then
			finish()
		end
	end)
end

---------------------------------------------------------------------------
-- Player list: pick someone to send a request to
---------------------------------------------------------------------------
function Trade.OpenPlayerList()
	local closed = Instance.new("BindableEvent")
	local panel, content = UI.panel(screenGui, "TRADE", 520, 460, function()
		closed:Fire()
	end)
	UI.label(content, "Pick a player to send a trade request:", { TextColor3 = UI.Colors.Muted, MaxTextSize = 18 })
	local list = UI.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.new(1, 0, 1, -32),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Parent = content,
	}, {
		UI.new("UIListLayout", { Padding = UDim.new(0, 8) }),
	})
	local count = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= Players.LocalPlayer then
			count += 1
			local row = UI.new("Frame", { BackgroundColor3 = UI.Colors.PanelLight, Size = UDim2.new(1, -10, 0, 60), Parent = list })
			UI.corner(row, 10)
			UI.label(row, p.DisplayName, { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -170, 1, 0), TextXAlignment = Enum.TextXAlignment.Left })
			local send = UI.button(row, "Request", UI.Colors.Yellow, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(140, 44) })
			send.Activated:Connect(function()
				local ok, err = RequestTrade:InvokeServer(p.UserId)
				if ok then
					UI.toast(screenGui, "Trade request sent to " .. p.DisplayName .. "!", UI.Colors.Green)
					closed:Fire()
				else
					UI.toast(screenGui, err or "Couldn't send the request.", UI.Colors.Red)
				end
			end)
		end
	end
	if count == 0 then
		UI.label(list, "Nobody else is here right now. Invite a friend!", { TextColor3 = UI.Colors.Muted, MaxTextSize = 18 })
	end
	closed.Event:Wait()
	panel:Destroy()
	closed:Destroy()
end

function Trade.Init(gui: ScreenGui, dependencies)
	screenGui = gui
	deps = dependencies
	TradeEvent.OnClientEvent:Connect(function(kind, a1, a2)
		if kind == "Request" then
			showRequest(a1, a2)
		elseif kind == "Open" then
			local tradeId, otherName = a1, a2
			if deps.isBusy() then
				TradeAction:InvokeServer(tradeId, "Cancel")
				UI.toast(screenGui, "Trade cancelled: you were busy.", UI.Colors.Yellow)
				return
			end
			task.spawn(deps.open, function()
				runWindow(tradeId, otherName)
			end)
		elseif kind == "Update" then
			latestView = a1
			if window then
				window.update(a1)
			end
		elseif kind == "Closed" then
			if window then
				window.close(a1)
			else
				latestView = nil
				UI.toast(screenGui, a1 or "Trade closed.", UI.Colors.Muted)
			end
		end
	end)
end

return Trade
