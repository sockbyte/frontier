--!strict
-- Build mode's catalog and tools, and who the captain lets build.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local PartDefs = require(Modules:WaitForChild("PartDefs"))
local UI = require(Modules:WaitForChild("UI"))

local Children = Fusion.Children

-- What to draw on the tabs. Others get their first part.
local TAB_ICONS: { [string]: string } = { Wood = "Log" }

type Scope = Fusion.Scope<typeof(Fusion)>
type Use = (any) -> any -- Fusion's own type trips up the checker
type Props = { [any]: any }

export type State = {
	Ship: Fusion.Value<Grid.Ship?>, -- The one the player is standing on
	CanBuild: Fusion.Value<boolean>, -- Otherwise they can only place what they carry
	IsBuilding: Fusion.Value<boolean>,
	Selected: Fusion.Value<string?>, -- A name from PartDefs, or BuildMenu.Remove
	Floor: Fusion.Value<number>,
	Height: Fusion.Value<number>, -- Which of the selected part's heights
	Cost: Fusion.Value<number?>, -- Of what's being drawn
	Crew: Fusion.Value<{ number }>, -- UserIds whose permission the player can change
}

type Actions = {
	Select: (name: string) -> (),
	Rotate: () -> (),
	NextHeight: () -> (),
	NextFloor: () -> (),
	SetBuilder: (userId: number, canBuild: boolean) -> (),
}

local BuildMenu = {}

BuildMenu.Remove = "Remove"

type Section = { Name: string, Parts: { string } }
type Tab = { Name: string, Sections: { Section } }

local names: { string } = {}
for name in PartDefs do
	table.insert(names, name)
end
table.sort(names, function(a, b)
	return (PartDefs[a].Order :: number) < (PartDefs[b].Order :: number)
end)

local tabs: { Tab } = {}
for _, name in names do
	local def, tab = PartDefs[name], tabs[#tabs]
	if not tab or tab.Name ~= def.Tab then
		tab = { Name = def.Tab :: string, Sections = {} }
		table.insert(tabs, tab)
	end
	local section = tab.Sections[#tab.Sections]
	if not section or section.Name ~= def.Section then
		section = { Name = def.Section :: string, Parts = {} }
		table.insert(tab.Sections, section)
	end
	table.insert(section.Parts, name)
end

-- A small picture of a log beside or above a number.
local function wood(scope: Scope, props: Props, direction: Enum.FillDirection, amount: any): Frame
	props.AutomaticSize = Enum.AutomaticSize.XY
	props.BackgroundTransparency = 1
	props[Children] = {
		scope:New("UIListLayout")({
			FillDirection = direction,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, if direction == Enum.FillDirection.Horizontal then 5 else 0),
		}),
		scope:New("Frame")({
			Size = UDim2.fromOffset(24, 24),
			BackgroundTransparency = 1,
			[Children] = UI.Icon(scope, "Log"),
		}),
		UI.Label(scope, { LayoutOrder = 1, TextSize = 15, Text = amount }),
	}
	return scope:New("Frame")(props) :: Frame
end

local function tile(scope: Scope, state: State, actions: Actions, name: string, order: number): Frame
	return UI.Tile(scope, { LayoutOrder = order }, name, function()
		actions.Select(name)
	end, {
		UI.Outline(
			scope,
			scope:Computed(function(use: Use)
				return use(state.Selected) == name
			end)
		),
		UI.Tag(scope, {
			BackgroundColor3 = scope:Computed(function(use: Use)
				local ship = use(state.Ship)
				return use(if ship and Grid.CanAfford(ship, PartDefs[name].Cost) then UI.Colors.Good else UI.Colors.Bad)
			end),
			Text = tostring(PartDefs[name].Cost.Wood),
		}),
	})
end

local function section(scope: Scope, state: State, actions: Actions, data: Section, order: number): Frame
	local tiles = {}
	for i, name in data.Parts do
		tiles[i] = tile(scope, state, actions, name, i)
	end
	return UI.Section(scope, { LayoutOrder = order }, data.Name:upper(), tiles)
end

local function getStats(scope: Scope, state: State, name: string): any
	local slots = PartDefs[name].Slots
	local cost = scope:Computed(function(use: Use)
		return tostring(use(state.Cost) or PartDefs[name].Cost.Wood)
	end)
	return {
		wood(scope, {}, Enum.FillDirection.Horizontal, cost),
		slots and UI.Label(scope, { LayoutOrder = 1, Size = UDim2.fromOffset(0, 24), Text = `🎒 {slots}` }),
	}
end

local function catalog(scope: Scope, state: State, actions: Actions, isShown: any): Frame
	local open = scope:Value(1)
	local buttons = {}
	for i, tab in tabs do
		local isOpen = scope:Computed(function(use: Use)
			return use(open) == i
		end)
		buttons[i] = UI.Tab(scope, tab.Name, TAB_ICONS[tab.Name] or tab.Sections[1].Parts[1], isOpen, function()
			open:set(i)
		end)
		buttons[i].LayoutOrder = i
	end

	-- Only while it's shown, so hidden icons don't turn
	local sections = scope:Computed(function(use: Use, scope: Scope): any
		local new = {}
		if use(isShown) then
			for i, data in tabs[use(open)].Sections do
				new[i] = section(scope, state, actions, data, i)
			end
		end
		return new
	end)
	local part = scope:Computed(function(use: Use): string?
		local selected = use(state.Selected)
		return if use(isShown) and PartDefs[selected or ""] then selected else nil
	end)

	local details = UI.Details(scope, part, function(scope: Scope, name: string)
		return getStats(scope, state, name)
	end)
	return UI.Window(scope, isShown, buttons, UI.Scroll(scope, {}, sections), details)
end

local function tools(scope: Scope, state: State, actions: Actions, isOpen: any): Frame
	local height = scope:Computed(function(use: Use): number?
		local def = PartDefs[use(state.Selected) or ""]
		return if def and def.Heights then def.Heights[use(state.Height)] else nil
	end)
	return UI.Bar(scope, { LayoutOrder = 2 }, Enum.FillDirection.Vertical, {
		wood(
			scope,
			{ Size = UDim2.fromOffset(UI.ToolSize, UI.ToolSize), Visible = state.CanBuild },
			Enum.FillDirection.Vertical,
			scope:Computed(function(use: Use)
				local ship = use(state.Ship)
				return tostring(ship and ship.Materials.Wood or 0)
			end)
		),
		UI.Tool(scope, {
			LayoutOrder = 1,
			TextSize = 30,
			Visible = state.CanBuild,
			Text = scope:Computed(function(use: Use)
				return if use(isOpen) then "‹" else "›"
			end),
		}, function()
			isOpen:set(not Fusion.peek(isOpen))
		end),
		UI.Tool(
			scope,
			{ LayoutOrder = 2, Text = "🗑", TextSize = 22, Visible = state.CanBuild },
			function()
				actions.Select(BuildMenu.Remove)
			end,
			scope:Computed(function(use: Use)
				return use(state.Selected) == BuildMenu.Remove
			end)
		),
		UI.Tool(scope, { LayoutOrder = 3, Text = "⤵", TextSize = 24 }, actions.Rotate),
		UI.Tool(scope, {
			LayoutOrder = 4,
			TextSize = 18,
			Visible = scope:Computed(function(use: Use)
				return use(height) ~= nil
			end),
			Text = scope:Computed(function(use: Use)
				return `↕{use(height) or ""}`
			end),
		}, actions.NextHeight),
		UI.Tool(scope, {
			LayoutOrder = 5,
			TextSize = 18,
			Text = scope:Computed(function(use: Use)
				local floor = use(state.Floor)
				return if floor == 0 then "B" else tostring(floor)
			end),
		}, actions.NextFloor),
	})
end

local function permissions(scope: Scope, state: State, actions: Actions): Frame
	return UI.Bar(
		scope,
		{
			LayoutOrder = 3,
			Visible = scope:Computed(function(use: Use)
				return #use(state.Crew) > 0
			end),
		},
		Enum.FillDirection.Vertical,
		{
			scope:ForValues(state.Crew, function(_, crewScope: Scope, userId: number)
				local canBuild = crewScope:Computed(function(use: Use)
					local ship = use(state.Ship)
					return ship ~= nil and table.find(ship.Builders, userId) ~= nil
				end)
				return UI.Tool(
					crewScope,
					{},
					function()
						actions.SetBuilder(userId, not Fusion.peek(canBuild :: any))
					end,
					canBuild,
					crewScope:New("ImageLabel")({
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=100&h=100`,
					})
				)
			end),
		}
	)
end

function BuildMenu.Create(scope: Scope, state: State, actions: Actions): ()
	local isOpen = scope:Value(true)
	local isShown = scope:Computed(function(use: Use)
		return use(isOpen) and use(state.IsBuilding) and use(state.CanBuild)
	end)

	UI.Screen(scope, "Build", {
		UI.Dock(scope, state.IsBuilding, {
			catalog(scope, state, actions, isShown),
			tools(scope, state, actions, isOpen),
			permissions(scope, state, actions),
		}),
	})
end

return BuildMenu
