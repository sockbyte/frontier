--!strict
-- Build mode's catalog, its tools above the hotbar, and who the captain lets build.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local PartDefs = require(Modules:WaitForChild("PartDefs"))
local UI = require(Modules:WaitForChild("UI"))

local Children = Fusion.Children

-- What to draw on the tabs. Others get their first part.
local TAB_ICONS: { [string]: string } = { Wood = "Log" }
local TOOL_SIZE = UDim2.fromOffset(52, 52)

type Scope = Fusion.Scope<typeof(Fusion)>
type Use = (any) -> any -- Fusion's own type trips up the checker
type Props = { [any]: any }

export type State = {
	Ship: Fusion.Value<Grid.Ship?>, -- The one the player is standing on
	CanBuild: Fusion.Value<boolean>, -- Otherwise they can only place what they carry
	IsBuilding: Fusion.Value<boolean>,
	IsCatalogOpen: Fusion.Value<boolean>,
	Selected: Fusion.Value<string?>, -- A name from PartDefs, or BuildMenu.Remove
	Floor: Fusion.Value<number>,
	Height: Fusion.Value<number>, -- Which of the selected part's heights (see Grid.GetHeights)
	Cost: Fusion.Value<number?>, -- Of what's being drawn
	Crew: Fusion.Value<{ number }>, -- UserIds whose permission the player can change
}

type Actions = {
	Select: (name: string) -> (),
	ToggleCatalog: () -> (),
	ToggleRemove: () -> (),
	Rotate: () -> (),
	NextHeight: () -> (),
	NextFloor: () -> (),
	SetBuilder: (userId: number, canBuild: boolean) -> (),
}

local BuildMenu = {}

BuildMenu.Remove = "Remove"

-- By the action they're for
BuildMenu.Keys = {
	ToggleCatalog = Enum.KeyCode.Q,
	ToggleRemove = Enum.KeyCode.X,
	Rotate = Enum.KeyCode.R,
	NextHeight = Enum.KeyCode.T,
	NextFloor = Enum.KeyCode.F,
} :: { [string]: Enum.KeyCode }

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

-- What drawing the selected part costs in wood, or a typical one until they draw.
local function getCost(use: Use, state: State): number?
	local def = PartDefs[use(state.Selected) or ""]
	return if def then use(state.Cost) or def.Cost.Wood else nil
end

local function getHeight(use: Use, state: State): number?
	local ship, selected = use(state.Ship), use(state.Selected)
	local heights = ship and PartDefs[selected or ""] and Grid.GetHeights(ship.Class, selected, use(state.Floor))
	return if heights then heights[use(state.Height)] else nil
end

local function canRotate(use: Use, state: State): boolean
	local selected = use(state.Selected)
	local def = PartDefs[selected or ""]
	if not def then
		return selected == nil -- They may be moving something
	end
	local isSlope = def.Drawn == "Area" and (getHeight(use, state) or 0) > 0
	return def.Size ~= nil or def.IsTriangle == true or isSlope
end

-- A small picture beside a number.
local function stat(scope: Scope, order: number, picture: string, amount: any): Frame
	return scope:New("Frame")({
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		[Children] = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 5),
			}),
			scope:New("Frame")({
				Size = UDim2.fromOffset(24, 24),
				BackgroundTransparency = 1,
				[Children] = UI.Icon(scope, picture),
			}),
			UI.Label(scope, { LayoutOrder = 1, TextSize = 15, Text = amount }),
		} :: any,
	}) :: Frame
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
		return getCost(use, state) or 0
	end)
	return { stat(scope, 1, "Log", cost), slots and stat(scope, 2, "Backpack", slots) }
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

local function tools(scope: Scope, state: State, actions: Actions): Frame
	local function tool(order: number, action: string, isShown: any, isSelected: any, children: any): TextButton
		local props = { LayoutOrder = order, Size = TOOL_SIZE, Visible = isShown }
		return UI.Slot(scope, props, BuildMenu.Keys[action].Name, isSelected, (actions :: any)[action], children)
	end

	local wood = scope:Computed(function(use: Use)
		local ship = use(state.Ship)
		return ship and ship.Materials.Wood or 0
	end)
	local cost = scope:Computed(function(use: Use)
		local amount = getCost(use, state)
		return if amount then `-{amount}` else ""
	end)
	local height = scope:Computed(function(use: Use)
		return getHeight(use, state)
	end)
	return scope:New("Frame")({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -UI.Margin - UI.HotbarHeight - UI.Gap),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Visible = state.IsBuilding,
		[Children] = {
			UI.List(scope, Enum.FillDirection.Horizontal, UI.Gap),
			UI.Slot(
				scope,
				{ LayoutOrder = 1, Size = TOOL_SIZE, AutoButtonColor = false, Visible = state.CanBuild },
				cost,
				false,
				nil,
				{ UI.Icon(scope, "Log"), UI.Count(scope, wood) }
			),
			tool(2, "ToggleCatalog", state.CanBuild, state.IsCatalogOpen, UI.Glyph(scope, "four-squares-grid")),
			tool(
				3,
				"ToggleRemove",
				state.CanBuild,
				scope:Computed(function(use: Use)
					return use(state.Selected) == BuildMenu.Remove
				end),
				UI.Glyph(scope, "trash-can")
			),
			tool(4, "Rotate", true, false, {
				UI.Glyph(scope, "arrow-spin-clockwise"),
				UI.Shade(
					scope,
					scope:Computed(function(use: Use)
						return not canRotate(use, state)
					end)
				),
			}),
			tool(5, "NextHeight", state.CanBuild, false, {
				UI.Glyph(scope, "dual-arrows-vertical"),
				UI.Count(
					scope,
					scope:Computed(function(use: Use)
						return use(height) or ""
					end)
				),
				UI.Shade(
					scope,
					scope:Computed(function(use: Use)
						return use(height) == nil
					end)
				),
			}),
			tool(6, "NextFloor", true, false, {
				UI.Glyph(scope, "three-stacked-squares-tilted"),
				UI.Count(
					scope,
					scope:Computed(function(use: Use)
						local floor = use(state.Floor)
						return if floor == 0 then "B" else floor
					end)
				),
			}),
		} :: any,
	}) :: Frame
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
	local isShown = scope:Computed(function(use: Use)
		return use(state.IsCatalogOpen) and use(state.IsBuilding) and use(state.CanBuild)
	end)

	UI.Screen(scope, "Build", {
		UI.Dock(scope, state.IsBuilding, {
			catalog(scope, state, actions, isShown),
			permissions(scope, state, actions),
		}),
		tools(scope, state, actions),
	})
end

return BuildMenu
