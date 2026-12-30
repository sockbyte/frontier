--!strict
--[[
	The look every menu shares, and the pieces they're built from. A menu is a dock
	above the hotbar with a window in it, and maybe a bar beside that. Windows have
	tabs, scrolling lists of sections and a footer.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local PartDefs = require(script.Parent:WaitForChild("PartDefs"))
local PartModels = require(script.Parent:WaitForChild("PartModels"))
local Util = require(script.Parent:WaitForChild("Util"))

local Children, OnEvent = Fusion.Children, Fusion.OnEvent

local MARGIN = 12
local TAB_HEIGHT = 60
local TAB_INSET = 6 -- Clears the window's rounded corner
local FOOTER_HEIGHT = 76
local TILE_SIZE = 82
local WINDOW_SIZE = Vector2.new(382, 720) -- At most, which fits four tiles in a row
local STRIPE_GAP = 24
local OUTLINE = 0.03 -- Of a picture's size
local DRAG_SIZE = 56
local DRAG_DISTANCE = 6 -- Less than this is a click

type Scope = Fusion.Scope<typeof(Fusion)>
type Use = (any) -> any -- Fusion's own type trips up the checker
type Props = { [any]: any }

local UI = {}

UI.Gap = 6
UI.HotbarHeight = 60
UI.ToolSize = 44

local shared: Scope = Fusion.scoped(Fusion)

UI.IsDark = shared:Value(true)

local function themed(light: Color3, dark: Color3): any
	return shared:Computed(function(use: Use)
		return if use(UI.IsDark) then dark else light
	end)
end

-- All state, so menus follow the theme
UI.Colors = {
	Panel = themed(Color3.fromRGB(239, 238, 244), Color3.fromRGB(41, 43, 39)),
	Stripe = themed(Color3.fromRGB(232, 231, 238), Color3.fromRGB(46, 48, 44)),
	Tile = themed(Color3.fromRGB(222, 222, 226), Color3.fromRGB(59, 61, 56)),
	Divider = themed(Color3.fromRGB(214, 214, 217), Color3.fromRGB(59, 61, 56)),
	Text = themed(Color3.fromRGB(38, 38, 42), Color3.fromRGB(250, 250, 250)),
	Heading = shared:Value(Color3.fromRGB(140, 140, 148)),
	Accent = shared:Value(Color3.fromRGB(255, 122, 51)),
	Light = shared:Value(Color3.new(1, 1, 1)), -- Text on the colors
	Good = shared:Value(Color3.fromRGB(10, 184, 88)),
	Bad = shared:Value(Color3.fromRGB(224, 92, 92)),
}

UI.Font = Font.fromEnum(Enum.Font.GothamMedium)

-- The name of the open menu. They share a place on the screen, so there's only one.
UI.Menu = shared:Value(nil :: string?)

function UI.CloseMenu(name: string): ()
	if Fusion.peek(UI.Menu :: any) == name then
		UI.Menu:set(nil)
	end
end

-- Creates an instance from defaults that `props` can override.
local function new(scope: Scope, class: string, defaults: Props, props: Props): any
	for key, value in props do
		defaults[key] = value
	end
	return (scope :: any):New(class)(defaults)
end

-- "RoofSlope" as "Roof Slope"
local function getTitle(name: string): string
	return (name:gsub("(%l)(%u)", "%1 %2"))
end

function UI.Screen(scope: Scope, name: string, children: any): ScreenGui
	return scope:New("ScreenGui")({
		Name = name,
		ResetOnSpawn = false,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		[Children] = children,
	}) :: ScreenGui
end

function UI.Corner(scope: Scope): Instance
	return scope:New("UICorner")({ CornerRadius = UDim.new(0, 6) })
end

function UI.List(scope: Scope, direction: Enum.FillDirection, gap: number): Instance
	return scope:New("UIListLayout")({
		FillDirection = direction,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
	})
end

function UI.Padding(scope: Scope, x: number, y: number): Instance
	return scope:New("UIPadding")({
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
	})
end

function UI.Label(scope: Scope, props: Props): TextLabel
	return new(scope, "TextLabel", {
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		TextColor3 = UI.Colors.Text,
		TextSize = 16,
		FontFace = UI.Font,
	}, props)
end

-- A number on a colored box, for the corner of a tile.
function UI.Tag(scope: Scope, props: Props): TextLabel
	return new(scope, "TextLabel", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 4, 1, -4),
		ZIndex = 2,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = UI.Colors.Good,
		TextColor3 = UI.Colors.Light,
		TextSize = 14,
		FontFace = UI.Font,
		[Children] = UI.Padding(scope, 6, 2),
	}, props)
end

-- How many there are, for the corner of a tile. `count` is state, and one isn't shown.
function UI.Count(scope: Scope, count: any): TextLabel
	return UI.Label(scope, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -5, 1, -3),
		ZIndex = 2,
		TextSize = 14,
		Text = count,
		Visible = scope:Computed(function(use: Use)
			return use(count) > 1
		end),
	})
end

-- `selected` can be state, and `children` goes on top of the button.
function UI.Button(scope: Scope, props: Props, onClick: (() -> ())?, selected: any?, children: any?): TextButton
	return new(scope, "TextButton", {
		Size = UDim2.fromOffset(56, 56),
		BackgroundColor3 = scope:Computed(function(use: Use)
			return use(if use(selected) then UI.Colors.Accent else UI.Colors.Tile)
		end),
		Text = "",
		TextColor3 = scope:Computed(function(use: Use)
			return use(if use(selected) then UI.Colors.Light else UI.Colors.Text)
		end),
		TextSize = 16,
		FontFace = UI.Font,
		[OnEvent("Activated") :: any] = onClick,
		[Children] = children,
	}, props)
end

-- A strip of buttons.
function UI.Bar(scope: Scope, props: Props, direction: Enum.FillDirection, children: any): Frame
	return new(scope, "Frame", {
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = UI.Colors.Panel,
		Active = true, -- So clicks between the buttons don't reach the world
		[Children] = { UI.Corner(scope), UI.Padding(scope, 4, 4), UI.List(scope, direction, 4), children },
	}, props)
end

local function sway(scope: Scope, model: Model): ()
	local start = model:GetPivot()
	local turning = RunService.PreRender:Connect(function()
		model:PivotTo(start * CFrame.Angles(0, math.sin(os.clock()) * 0.35, 0))
	end)
	table.insert(scope, turning)
end

-- So a picture can take the color of its ImageColor3.
local function paintWhite(model: Model): ()
	for _, block in model:GetChildren() :: { any } do
		block.Color = Color3.new(1, 1, 1)
		block.Material = Enum.Material.SmoothPlastic
	end
end

-- The same picture, but a bit bigger and all in the color of the text.
local function createSilhouette(scope: Scope, icon: ViewportFrame): ViewportFrame
	local silhouette = scope:New("ViewportFrame")({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.new(1, 1, 1),
		ImageColor3 = UI.Colors.Text,
	}) :: ViewportFrame
	local model = (icon:FindFirstChildOfClass("Model") :: Model):Clone()
	local margin = Vector3.one * model:GetExtentsSize().Magnitude * OUTLINE * 2
	for _, block in model:GetChildren() :: { any } do
		block.Size += margin
	end
	paintWhite(model)
	model.Parent = silhouette

	local camera = (icon.CurrentCamera :: Camera):Clone()
	camera.Parent = silhouette
	silhouette.CurrentCamera = camera
	return silhouette
end

-- A picture of an item or ship part, filling its parent. Sways if `isTurning`, so flat
-- parts never face away. Items are inside an outline, but not parts, as some are see-through.
function UI.Icon(scope: Scope, picture: string, isTurning: boolean?): ViewportFrame
	local isPart = PartDefs[picture] ~= nil
	local icon = scope:New("ViewportFrame")({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(170, 170, 170),
	}) :: ViewportFrame
	local model = PartModels.Create(picture)
	local extents = model:GetExtentsSize()
	Util.setupViewportWith(icon, model, Vector3.new(0.4, 0.6, 0))

	-- From far away, so parts keep their shape
	local bounds, size = model:GetBoundingBox()
	local camera = icon.CurrentCamera :: Camera
	camera.FieldOfView = 15
	camera.CFrame = CFrame.lookAt(bounds.Position + Vector3.new(0, 0.1, 1) * size.Magnitude * 4.2, bounds.Position)

	-- Long items lie diagonally, like in a hand
	if not isPart and extents.Y > 2 * math.min(extents.X, extents.Z) then
		local tilt = CFrame.fromAxisAngle(camera.CFrame.LookVector, math.pi / 4)
		model:PivotTo(CFrame.new(bounds.Position) * tilt * CFrame.new(-bounds.Position) * model:GetPivot())
	end

	local outer = icon
	if not isPart then
		outer = createSilhouette(scope, icon)
		icon.Parent = outer
	end
	if isTurning then
		sway(scope, model)
		if outer ~= icon then
			sway(scope, outer:FindFirstChildOfClass("Model") :: Model)
		end
	end
	return outer
end

-- A picture with its name below. `name` can be state, and the tile's gone while it's nil.
function UI.Tile(scope: Scope, props: Props, name: any, onClick: (() -> ())?, children: any?): Frame
	props.Size = UDim2.fromOffset(TILE_SIZE, TILE_SIZE)
	return scope:New("Frame")({
		Name = props.Name,
		LayoutOrder = props.LayoutOrder,
		BackgroundTransparency = 1,
		Visible = scope:Computed(function(use: Use)
			return use(name) ~= nil
		end),
		[Children] = {
			UI.Button(
				scope,
				props,
				onClick,
				nil,
				{
					scope:Computed(function(use: Use, scope: Scope): any
						local item = use(name)
						return item and UI.Icon(scope, item, true)
					end),
					children,
				} :: any
			),
			UI.Label(scope, {
				AutomaticSize = Enum.AutomaticSize.None,
				Position = UDim2.fromOffset(0, TILE_SIZE + 3),
				Size = UDim2.new(1, 0, 0, 26),
				TextSize = 12,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				Text = scope:Computed(function(use: Use)
					return getTitle(use(name) or "")
				end),
			}),
		},
	}) :: Frame
end

-- An accent outline for a tile, while `isShown`.
function UI.Outline(scope: Scope, isShown: any): Instance
	return scope:New("UIStroke")({
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = UI.Colors.Accent,
		Thickness = 2,
		Enabled = isShown,
	})
end

local hovered = shared:Value(nil :: (string | number)?) -- The zone something's being dragged over

-- Lets things be dropped on its parent, outlined while they would be.
function UI.Zone(scope: Scope, id: string | number): Instance
	local outline = UI.Outline(
		scope,
		scope:Computed(function(use: Use)
			return use(hovered) == id
		end)
	)
	outline.Name = "Zone"
	outline:SetAttribute("Id", id)
	return outline
end

local function getZone(position: Vector2): any
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") :: PlayerGui
	for _, object in gui:GetGuiObjectsAtPosition(position.X, position.Y) do
		local zone = object:FindFirstChild("Zone")
		if zone then
			return zone:GetAttribute("Id")
		end
	end
	return nil
end

-- Lets its parent be dragged to a zone. `name` is state, what's drawn at the cursor.
-- `onDrop` gets the zone's id, or nil if there's none. Its parent no longer gets clicks,
-- so they go to `onClick`.
function UI.Drag(
	scope: Scope,
	name: any,
	onClick: (name: string) -> (),
	onDrop: (name: string, zone: any) -> ()
): Instance
	local start: Vector2, dragged: string?
	local dragScope: Scope?
	local position = scope:Value(Vector2.zero)

	return scope:New("UIDragDetector")({
		ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset, -- Only the picture moves
		[OnEvent("DragStart") :: any] = function(input: Vector2)
			start, dragged = input, Fusion.peek(name)
		end,
		[OnEvent("DragContinue") :: any] = function(input: Vector2)
			position:set(input)
			if dragScope then
				hovered:set(getZone(input))
			elseif dragged and (input - start).Magnitude > DRAG_DISTANCE then
				local new: Scope = (scope :: any):innerScope()
				dragScope = new
				local icon = UI.Icon(new, dragged)
				new:Hydrate(icon)({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromOffset(DRAG_SIZE, DRAG_SIZE),
					Position = new:Computed(function(use: Use)
						local current = use(position)
						return UDim2.fromOffset(current.X, current.Y)
					end),
				})
				UI.Screen(new, "Drag", icon).DisplayOrder = 1
			end
		end,
		[OnEvent("DragEnd") :: any] = function(input: Vector2)
			local ended = dragScope
			if ended then
				dragScope = nil
				(ended :: any):doCleanup()
				hovered:set(nil)
			end
			if not dragged or dragged ~= Fusion.peek(name) then
				return -- It changed on the way
			elseif ended then
				onDrop(dragged, getZone(input))
			else
				onClick(dragged)
			end
		end,
	})
end

-- Tiles under a heading. `title` can be state.
function UI.Section(scope: Scope, props: Props, title: any, tiles: any): Frame
	return new(scope, "Frame", {
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		[Children] = {
			UI.Label(scope, { TextColor3 = UI.Colors.Heading, TextSize = 13, Text = title }),
			scope:New("Frame")({
				Position = UDim2.fromOffset(0, 20),
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				[Children] = {
					scope:New("UIGridLayout")({
						CellSize = UDim2.fromOffset(TILE_SIZE, TILE_SIZE + 32),
						CellPadding = UDim2.fromOffset(UI.Gap, UI.Gap),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					tiles,
				},
			}),
		},
	}, props)
end

function UI.Scroll(scope: Scope, props: Props, sections: any): ScrollingFrame
	return new(scope, "ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = UI.Colors.Heading,
		[Children] = {
			UI.Padding(scope, 14, 12),
			UI.List(scope, Enum.FillDirection.Vertical, 8),
			sections,
		},
	}, props)
end

-- `picture` is the item or part to draw on it. Parts are in one color. `isOpen` can be state.
function UI.Tab(scope: Scope, name: string, picture: string, isOpen: any, onClick: (() -> ())?): TextButton
	local color = scope:Computed(function(use: Use)
		return use(if use(isOpen) then UI.Colors.Light else UI.Colors.Accent)
	end)

	local icon = UI.Icon(scope, picture)
	if PartDefs[picture] then
		scope:Hydrate(icon)({ ImageColor3 = color })
		paintWhite(icon:FindFirstChildOfClass("Model") :: Model)
	end
	scope:Hydrate(icon)({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(38, 38),
	})
	return UI.Button(
		scope,
		{
			Size = UDim2.new(0, 76, 1, 0),
			BackgroundTransparency = scope:Computed(function(use: Use)
				return if use(isOpen) then 0 else 1
			end),
		},
		onClick,
		isOpen,
		{
			icon,
			UI.Label(scope, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -3),
				TextColor3 = color,
				TextSize = 12,
				Text = name,
			}),
		}
	)
end

-- What a footer shows about an item or part: its picture, name and `getStats`. `name` is state.
function UI.Details(scope: Scope, name: any, getStats: (scope: Scope, name: string) -> any): any
	return scope:Computed(function(use: Use, scope: Scope): any
		local item = use(name)
		return item
			and {
				scope:New("Frame")({
					Size = UDim2.fromOffset(60, 60),
					BackgroundColor3 = UI.Colors.Tile,
					[Children] = UI.Icon(scope, item, true),
				}),
				UI.Label(scope, {
					Position = UDim2.fromOffset(70, 8),
					TextColor3 = UI.Colors.Accent,
					TextSize = 18,
					Text = getTitle(item),
				}),
				scope:New("Frame")({
					Position = UDim2.fromOffset(68, 32),
					BackgroundTransparency = 1,
					[Children] = { UI.List(scope, Enum.FillDirection.Horizontal, 12), getStats(scope, item) } :: any,
				}),
			}
	end)
end

-- Splits a window across its width.
function UI.Divider(scope: Scope, position: UDim2): Frame
	return scope:New("Frame")({
		Position = position,
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = UI.Colors.Divider,
		BorderSizePixel = 0,
	}) :: Frame
end

-- Thin diagonal lines, for behind a window. A CanvasGroup, as others don't clip what's rotated.
local function createStripes(scope: Scope): CanvasGroup
	local lines = {}
	for i = 1, (WINDOW_SIZE.X + WINDOW_SIZE.Y) // STRIPE_GAP do
		local reach = i * STRIPE_GAP -- Along both sides, from the top left
		lines[i] = scope:New("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(reach / 2, reach / 2),
			Size = UDim2.fromOffset(reach * 1.5, 3),
			Rotation = -45,
			BackgroundColor3 = UI.Colors.Stripe,
			BorderSizePixel = 0,
		})
	end
	return scope:New("CanvasGroup")({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UI.Colors.Panel,
		[Children] = { UI.Corner(scope), lines } :: any,
	}) :: CanvasGroup
end

local shown: { [Instance]: boolean? } = {}

-- `isShown` is state.
function UI.Window(scope: Scope, isShown: any, tabs: any, body: any, footer: any): Frame
	local window = scope:New("Frame")({
		Size = UDim2.fromScale(0.5, 1),
		BackgroundTransparency = 1,
		Active = true,
		Visible = isShown,
		[Children] = {
			createStripes(scope),
			scope:New("UISizeConstraint")({ MinSize = Vector2.new(210, 0), MaxSize = WINDOW_SIZE }),
			scope:New("Frame")({
				Position = UDim2.fromOffset(TAB_INSET, TAB_INSET),
				Size = UDim2.new(1, -TAB_INSET * 2, 0, TAB_HEIGHT - TAB_INSET),
				BackgroundTransparency = 1,
				[Children] = { UI.List(scope, Enum.FillDirection.Horizontal, 0), tabs },
			}),
			scope:New("Frame")({
				Position = UDim2.fromOffset(0, TAB_HEIGHT),
				Size = UDim2.new(1, 0, 1, -TAB_HEIGHT - FOOTER_HEIGHT),
				BackgroundTransparency = 1,
				[Children] = body,
			}),
			scope:New("Frame")({
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, FOOTER_HEIGHT),
				BackgroundTransparency = 1,
				[Children] = { UI.Padding(scope, 8, 8), footer },
			}),
			UI.Divider(scope, UDim2.new(0, 0, 1, -FOOTER_HEIGHT)),
		},
	}) :: Frame

	-- Roblox's chat is in the same corner, and would take the clicks
	scope:Observer(isShown):onChange(function()
		shown[window] = Fusion.peek(isShown) or nil
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, next(shown) == nil)
	end)
	return window
end

-- A small button for a bar beside a window.
function UI.Tool(scope: Scope, props: Props, onClick: () -> (), selected: any?, children: any?): TextButton
	props.Size = UDim2.fromOffset(UI.ToolSize, UI.ToolSize)
	return UI.Button(scope, props, onClick, selected, children)
end

-- Lines up a window and what's beside it at the left of the screen, above the hotbar.
function UI.Dock(scope: Scope, isShown: any, children: any): Frame
	return scope:New("Frame")({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = isShown,
		[Children] = {
			scope:New("UIPadding")({
				PaddingTop = UDim.new(0, MARGIN),
				PaddingBottom = UDim.new(0, MARGIN + UI.HotbarHeight + UI.Gap),
				PaddingLeft = UDim.new(0, MARGIN),
				PaddingRight = UDim.new(0, MARGIN),
			}),
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, UI.Gap),
			}),
			children,
		},
	}) :: Frame
end

return UI
