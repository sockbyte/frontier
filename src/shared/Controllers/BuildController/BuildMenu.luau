--!strict
-- Build mode's button, palette and the captain's permission panel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local PartDefs = require(Modules:WaitForChild("PartDefs"))
local UI = require(Modules:WaitForChild("UI"))

local Children = Fusion.Children

type Scope = Fusion.Scope<typeof(Fusion)>
type Use = (any) -> any -- Fusion's own type trips up the checker

export type State = {
	Ship: Fusion.Value<Grid.Ship?>, -- The one the player is standing on
	CanEnter: Fusion.Value<boolean>,
	CanBuild: Fusion.Value<boolean>, -- Otherwise they can only place what they carry
	IsBuilding: Fusion.Value<boolean>,
	Selected: Fusion.Value<string?>, -- A name from PartDefs, or BuildMenu.Remove
	Floor: Fusion.Value<number>,
	Crew: Fusion.Value<{ Player }>, -- Whose permission the player can change
}

type Actions = {
	Toggle: () -> (),
	Select: (name: string) -> (),
	Rotate: () -> (),
	NextFloor: () -> (),
	SetBuilder: (userId: number, canBuild: boolean) -> (),
}

local BuildMenu = {}

BuildMenu.Remove = "Remove"

local names: { string } = {}
for name in PartDefs do
	table.insert(names, name)
end
table.sort(names)

local function row(scope: Scope): Instance
	return scope:New("UIListLayout")({
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	})
end

local function countedIcon(scope: Scope, name: string, count: any): { Instance }
	return {
		UI.Icon(scope, name),
		UI.Label(scope, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -5, 1, -3),
			TextSize = 14,
			Text = count,
		}),
	}
end

local function palette(scope: Scope, state: State, actions: Actions): Frame
	local function selectButton(name: string, props: { [any]: any }, children: any?): TextButton
		props.Visible = state.CanBuild
		return UI.Button(
			scope,
			props,
			function()
				actions.Select(name)
			end,
			scope:Computed(function(use: Use)
				return use(state.Selected) == name
			end),
			children
		)
	end

	local wood = scope:Computed(function(use: Use)
		local ship = use(state.Ship)
		return tostring(ship and ship.Materials.Wood or 0)
	end)

	local parts = {}
	for i, name in names do
		parts[i] = selectButton(name, { LayoutOrder = i }, countedIcon(scope, name, tostring(PartDefs[name].Cost.Wood)))
	end

	return UI.Panel(scope, {
		Active = true, -- So clicks between the buttons don't build
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -90),
		Visible = state.IsBuilding,
	}, {
		row(scope),
		scope:New("Frame")({
			Size = UDim2.fromOffset(56, 56),
			BackgroundTransparency = 1,
			Visible = state.CanBuild,
			[Children] = countedIcon(scope, "Log", wood),
		}),
		parts,
		selectButton(BuildMenu.Remove, { LayoutOrder = 100, Text = "×", TextSize = 32 }),
		UI.Button(scope, { LayoutOrder = 101, Text = "↻", TextSize = 28 }, actions.Rotate),
		UI.Button(scope, {
			LayoutOrder = 102,
			TextSize = 20,
			Text = scope:Computed(function(use: Use)
				return tostring(use(state.Floor))
			end),
		}, actions.NextFloor),
	})
end

local function permissions(scope: Scope, state: State, actions: Actions): Frame
	return UI.Panel(scope, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Visible = scope:Computed(function(use: Use)
			return use(state.IsBuilding) and #use(state.Crew) > 0
		end),
	}, {
		row(scope),
		scope:ForValues(state.Crew, function(_, crewScope: Scope, member: Player)
			local canBuild = crewScope:Computed(function(use: Use)
				local ship = use(state.Ship)
				return ship ~= nil and table.find(ship.Builders, member.UserId) ~= nil
			end)
			return UI.Button(
				crewScope,
				{},
				function()
					actions.SetBuilder(member.UserId, not Fusion.peek(canBuild :: any))
				end,
				canBuild,
				crewScope:New("ImageLabel")({
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Image = `rbxthumb://type=AvatarHeadShot&id={member.UserId}&w=100&h=100`,
				})
			)
		end),
	})
end

function BuildMenu.Create(scope: Scope, state: State, actions: Actions): ()
	UI.Screen(scope, "Build", {
		UI.Button(scope, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, -34),
			Visible = state.CanEnter,
		}, actions.Toggle, state.IsBuilding, UI.Icon(scope, "Wall")),
		palette(scope, state, actions),
		permissions(scope, state, actions),
	})
end

return BuildMenu
