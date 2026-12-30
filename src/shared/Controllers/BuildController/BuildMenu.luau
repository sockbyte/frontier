--!strict
-- Build mode's button, catalog and tools, and who the captain lets build.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local PartDefs = require(Modules:WaitForChild("PartDefs"))
local UI = require(Modules:WaitForChild("UI"))

local Children, OnEvent = Fusion.Children, Fusion.OnEvent

local GAP = 6
local TILE_SIZE = 82
local TOOL_SIZE = 44

-- Parts to draw on the tabs, in one color. Others get their first part.
local TAB_ICONS: { [string]: string } = { Wood = "Door", Structure = "Truss" }

local COLORS = {
	Panel = Color3.fromRGB(239, 238, 244),
	Tile = Color3.fromRGB(224, 224, 226),
	Footer = Color3.fromRGB(214, 214, 217),
	Accent = Color3.fromRGB(255, 122, 51),
	Cost = Color3.fromRGB(10, 184, 88),
	Text = Color3.fromRGB(38, 38, 42),
	Heading = Color3.fromRGB(140, 140, 148),
}

type Scope = Fusion.Scope<typeof(Fusion)>
type Use = (any) -> any -- Fusion's own type trips up the checker
type Props = { [any]: any }

export type State = {
	Ship: Fusion.Value<Grid.Ship?>, -- The one the player is standing on
	CanEnter: Fusion.Value<boolean>,
	CanBuild: Fusion.Value<boolean>, -- Otherwise they can only place what they carry
	IsBuilding: Fusion.Value<boolean>,
	Selected: Fusion.Value<string?>, -- A name from PartDefs, or BuildMenu.Remove
	Floor: Fusion.Value<number>,
	Crew: Fusion.Value<{ number }>, -- UserIds whose permission the player can change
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

-- "RoofSlope" as "Roof Slope"
local function getTitle(name: string): string
	return (name:gsub("(%l)(%u)", "%1 %2"))
end

local function list(scope: Scope, direction: Enum.FillDirection, gap: number): Instance
	return scope:New("UIListLayout")({
		FillDirection = direction,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
	})
end

local function padding(scope: Scope, x: number, y: number): Instance
	return scope:New("UIPadding")({
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
	})
end

local function label(scope: Scope, props: Props): TextLabel
	props.TextColor3 = props.TextColor3 or COLORS.Text
	return UI.Label(scope, props)
end

-- UI.Icon seen from further away, so parts keep their shape. Sways if `isTurning`, so flat parts never face away.
local function icon(scope: Scope, name: string, isTurning: boolean?): ViewportFrame
	local frame = UI.Icon(scope, name)
	local model = frame:FindFirstChildOfClass("Model") :: Model
	local bounds, size = model:GetBoundingBox()
	local camera = frame.CurrentCamera :: Camera
	camera.FieldOfView = 15
	camera.CFrame = CFrame.lookAt(bounds.Position + Vector3.new(0, 0.1, 1) * size.Magnitude * 3.9, bounds.Position)

	if isTurning then
		local start = model:GetPivot()
		local turning = RunService.PreRender:Connect(function()
			model:PivotTo(start * CFrame.Angles(0, math.sin(os.clock()) * 0.35, 0))
		end)
		table.insert(scope, turning)
	end
	return frame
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
			[Children] = icon(scope, "Log"),
		}),
		label(scope, { LayoutOrder = 1, TextSize = 15, Text = amount }),
	}
	return scope:New("Frame")(props) :: Frame
end

local function costTag(scope: Scope, state: State, name: string): TextLabel
	return label(scope, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 4, 1, -4),
		ZIndex = 2,
		BackgroundTransparency = 0,
		BackgroundColor3 = scope:Computed(function(use: Use)
			local ship = use(state.Ship)
			return if ship and Grid.CanAfford(ship, name) then COLORS.Cost else UI.Colors.Bad
		end),
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 14,
		Text = tostring(PartDefs[name].Cost.Wood),
		[Children] = { UI.Corner(scope, 4), padding(scope, 7, 2) },
	})
end

local function tile(scope: Scope, state: State, actions: Actions, name: string, order: number): Frame
	return scope:New("Frame")({
		LayoutOrder = order,
		BackgroundTransparency = 1,
		[Children] = {
			UI.Button(scope, {
				Size = UDim2.fromOffset(TILE_SIZE, TILE_SIZE),
				BackgroundColor3 = COLORS.Tile,
				[Children] = {
					UI.Corner(scope, 4),
					scope:New("UIStroke")({
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Color = COLORS.Accent,
						Thickness = 2,
						Enabled = scope:Computed(function(use: Use)
							return use(state.Selected) == name
						end),
					}),
					icon(scope, name, true),
					costTag(scope, state, name),
				},
			}, function()
				actions.Select(name)
			end),
			label(scope, {
				AutomaticSize = Enum.AutomaticSize.None,
				Position = UDim2.fromOffset(0, TILE_SIZE + 3),
				Size = UDim2.new(1, 0, 0, 26),
				TextSize = 12,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				Text = getTitle(name),
			}),
		},
	}) :: Frame
end

local function section(scope: Scope, state: State, actions: Actions, data: Section, order: number): Frame
	local tiles = {}
	for i, name in data.Parts do
		tiles[i] = tile(scope, state, actions, name, i)
	end
	return scope:New("Frame")({
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		[Children] = {
			label(scope, { TextColor3 = COLORS.Heading, TextSize = 13, Text = data.Name:upper() }),
			scope:New("Frame")({
				Position = UDim2.fromOffset(0, 20),
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				[Children] = {
					scope:New("UIGridLayout")({
						CellSize = UDim2.fromOffset(TILE_SIZE, TILE_SIZE + 32),
						CellPadding = UDim2.fromOffset(GAP, GAP),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					tiles,
				},
			}),
		},
	}) :: Frame
end

-- `open` is the state of which tab is.
local function tabButton(scope: Scope, open: any, index: number): TextButton
	local isOpen = scope:Computed(function(use: Use)
		return use(open) == index
	end)
	local color = scope:Computed(function(use: Use)
		return if use(isOpen) then Color3.new(1, 1, 1) else COLORS.Accent
	end)

	local name = tabs[index].Name
	local image = icon(scope, TAB_ICONS[name] or tabs[index].Sections[1].Parts[1])
	scope:Hydrate(image)({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 2),
		Size = UDim2.fromOffset(38, 38),
		ImageColor3 = color,
	})
	for _, block in (image:FindFirstChildOfClass("Model") :: Model):GetChildren() :: { any } do
		block.Color = Color3.new(1, 1, 1)
		block.Material = Enum.Material.SmoothPlastic
	end

	return UI.Button(scope, {
		LayoutOrder = index,
		Size = UDim2.fromOffset(76, 60),
		BackgroundColor3 = COLORS.Accent,
		BackgroundTransparency = scope:Computed(function(use: Use)
			return if use(isOpen) then 0 else 1
		end),
		[Children] = {
			UI.Corner(scope, 4),
			image,
			label(scope, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -6),
				TextColor3 = color,
				TextSize = 12,
				Text = name,
			}),
		},
	}, function()
		open:set(index)
	end)
end

local function details(scope: Scope, state: State, name: string): { Instance }
	local slots = PartDefs[name].Slots
	return {
		scope:New("Frame")({
			Size = UDim2.fromOffset(60, 60),
			BackgroundColor3 = COLORS.Tile,
			[Children] = { UI.Corner(scope, 4), icon(scope, name, true) },
		}),
		label(scope, {
			Position = UDim2.fromOffset(70, 8),
			TextColor3 = COLORS.Accent,
			TextSize = 18,
			Text = getTitle(name),
		}),
		scope:New("Frame")({
			Position = UDim2.fromOffset(68, 32),
			BackgroundTransparency = 1,
			[Children] = {
				list(scope, Enum.FillDirection.Horizontal, 12),
				wood(scope, {}, Enum.FillDirection.Horizontal, tostring(PartDefs[name].Cost.Wood)),
				slots and label(scope, { LayoutOrder = 1, Size = UDim2.fromOffset(0, 24), Text = `🎒 {slots}` }),
			} :: any,
		}),
	}
end

local function catalog(scope: Scope, state: State, actions: Actions, isShown: any): Frame
	local open = scope:Value(1)
	local buttons = {}
	for i in tabs do
		buttons[i] = tabButton(scope, open, i)
	end

	local part = scope:Computed(function(use: Use): string?
		local selected = use(state.Selected)
		return if PartDefs[selected or ""] then selected else nil
	end)

	return scope:New("Frame")({
		Size = UDim2.fromScale(0.5, 1),
		BackgroundColor3 = COLORS.Panel,
		Active = true, -- So clicks between the buttons don't build
		Visible = isShown,
		[Children] = {
			UI.Corner(scope, 4),
			scope:New("UISizeConstraint")({ MinSize = Vector2.new(210, 0), MaxSize = Vector2.new(382, 720) }),
			scope:New("Frame")({
				Size = UDim2.new(1, 0, 0, 60),
				BackgroundTransparency = 1,
				[Children] = { list(scope, Enum.FillDirection.Horizontal, 0), buttons },
			}),
			scope:New("ScrollingFrame")({
				Position = UDim2.fromOffset(0, 60),
				Size = UDim2.new(1, 0, 1, -136),
				BackgroundTransparency = 1,
				CanvasSize = UDim2.new(),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ScrollBarThickness = 4,
				ScrollBarImageColor3 = COLORS.Heading,
				[Children] = {
					padding(scope, 14, 12),
					list(scope, Enum.FillDirection.Vertical, 8),
					-- Only while it's shown, so hidden icons don't turn
					scope:Computed(function(use: Use, scope: Scope): any
						local sections = {}
						if use(isShown) then
							for i, data in tabs[use(open)].Sections do
								sections[i] = section(scope, state, actions, data, i)
							end
						end
						return sections
					end),
				},
			}),
			scope:New("Frame")({
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, 76),
				BackgroundColor3 = COLORS.Footer,
				[Children] = {
					UI.Corner(scope, 4),
					padding(scope, 8, 8),
					scope:Computed(function(use: Use, scope: Scope): any
						local name = use(part)
						return if name and use(isShown) then details(scope, state, name) else nil
					end),
				},
			}),
		},
	}) :: Frame
end

local function column(scope: Scope, props: Props, children: any): Frame
	props.AutomaticSize = Enum.AutomaticSize.XY
	props.BackgroundColor3 = COLORS.Panel
	props.Active = true
	props[Children] = {
		UI.Corner(scope, 4),
		padding(scope, 4, 4),
		list(scope, Enum.FillDirection.Vertical, 4),
		children,
	}
	return scope:New("Frame")(props) :: Frame
end

local function tool(scope: Scope, props: Props, onClick: () -> (), selected: any?, child: any?): TextButton
	props.Size = UDim2.fromOffset(TOOL_SIZE, TOOL_SIZE)
	props.BackgroundColor3 = scope:Computed(function(use: Use)
		return if use(selected) then COLORS.Accent else COLORS.Tile
	end)
	props.TextColor3 = scope:Computed(function(use: Use)
		return if use(selected) then Color3.new(1, 1, 1) else COLORS.Text
	end)
	props[Children] = { UI.Corner(scope, 4), child }
	return UI.Button(scope, props, onClick)
end

local function tools(scope: Scope, state: State, actions: Actions, isOpen: any): Frame
	return column(scope, { LayoutOrder = 2 }, {
		wood(
			scope,
			{ Size = UDim2.fromOffset(TOOL_SIZE, TOOL_SIZE), Visible = state.CanBuild },
			Enum.FillDirection.Vertical,
			scope:Computed(function(use: Use)
				local ship = use(state.Ship)
				return tostring(ship and ship.Materials.Wood or 0)
			end)
		),
		tool(scope, {
			LayoutOrder = 1,
			TextSize = 30,
			Visible = state.CanBuild,
			Text = scope:Computed(function(use: Use)
				return if use(isOpen) then "‹" else "›"
			end),
		}, function()
			isOpen:set(not Fusion.peek(isOpen))
		end),
		tool(
			scope,
			{ LayoutOrder = 2, Text = "🗑", TextSize = 22, Visible = state.CanBuild },
			function()
				actions.Select(BuildMenu.Remove)
			end,
			scope:Computed(function(use: Use)
				return use(state.Selected) == BuildMenu.Remove
			end)
		),
		tool(scope, { LayoutOrder = 3, Text = "⤵", TextSize = 24 }, actions.Rotate),
		tool(scope, {
			LayoutOrder = 4,
			TextSize = 18,
			Text = scope:Computed(function(use: Use)
				return tostring(use(state.Floor))
			end),
		}, actions.NextFloor),
	})
end

local function permissions(scope: Scope, state: State, actions: Actions): Frame
	return column(scope, {
		LayoutOrder = 3,
		Visible = scope:Computed(function(use: Use)
			return #use(state.Crew) > 0
		end),
	}, {
		scope:ForValues(state.Crew, function(_, crewScope: Scope, userId: number)
			local canBuild = crewScope:Computed(function(use: Use)
				local ship = use(state.Ship)
				return ship ~= nil and table.find(ship.Builders, userId) ~= nil
			end)
			return tool(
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
	})
end

function BuildMenu.Create(scope: Scope, state: State, actions: Actions): ()
	local isOpen = scope:Value(true)
	local isShown = scope:Computed(function(use: Use)
		return use(isOpen) and use(state.IsBuilding) and use(state.CanBuild)
	end)
	-- Roblox's chat is in the same corner, and would take the clicks
	scope:Observer(isShown):onChange(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, not Fusion.peek(isShown :: any))
	end)

	UI.Screen(scope, "Build", {
		UI.Button(scope, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, -34),
			Visible = state.CanEnter,
			Text = "🔨",
			TextSize = 28,
		}, actions.Toggle, state.IsBuilding),
		scope:New("Frame")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = state.IsBuilding,
			[Children] = {
				padding(scope, 12, 12),
				scope:New("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, GAP),
				}),
				catalog(scope, state, actions, isShown),
				tools(scope, state, actions, isOpen),
				permissions(scope, state, actions),
			},
		}),
	})
end

return BuildMenu
