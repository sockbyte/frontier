-- Test window for voyages, until there's real UI.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Iris = require(ReplicatedStorage.Packages.Iris)
local Replion = require(ReplicatedStorage.Packages.Replion)
local PlaceIds = require(ReplicatedStorage.Modules.PlaceIds)
local Ships = require(ReplicatedStorage.Modules.Ships)
local VoyageDefs = require(ReplicatedStorage.Modules.VoyageDefs)
local VoyageNetworking = require(ReplicatedStorage.Network.VoyageNetworking)
local player = Players.LocalPlayer

local position, size = Iris.State(Vector2.zero), Iris.State(Vector2.new(420, 280))
local ringState = Iris.State(1)
local joining = {} -- UserId -> whether they're coming, for everyone who's been aboard
local data = nil
local status = ""

local function send(request, ...)
	status = "Requested..."
	request
		:Fire(...)
		:andThen(function()
			status = "Accepted"
		end)
		:catch(function(err)
			status = tostring(err)
		end)
end

local function button(label: string, request, ...)
	if Iris.Button({ label }).clicked() then
		send(request, ...)
	end
end

-- Rings are how far out the island is: further is riskier and better paid.
local function destination(label: string, request, ...)
	Iris.InputNum({ "Destination ring", 1, 1, #VoyageDefs.Rings }, { number = ringState })
	button(label, request, ringState.value, ...)
end

-- Ticks for who comes along, out of everyone aboard. Returns the UserIds picked.
local function crewPicker()
	local picked = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and Ships.GetAboard(other) == player.UserId then
			local id = other.UserId
			joining[id] = joining[id] or Iris.State(false)
			Iris.PushId(id)
			Iris.Checkbox({ other.DisplayName }, { isChecked = joining[id] })
			Iris.PopId()
			if joining[id].value then
				table.insert(picked, id)
			end
		end
	end
	return picked
end

local function citadelMenu(voyage)
	if voyage.Ring == 0 then
		Iris.Text({ "At the Citadel" })
		destination("Launch voyage", VoyageNetworking.Launch, crewPicker())
	else
		Iris.Text({ `You left a voyage in ring {voyage.Ring}` })
		button("Resume voyage", VoyageNetworking.Resume)
		button("End voyage", VoyageNetworking.Return)
	end
end

local function voyageMenu(voyage, ship)
	local phase = ship and ship:GetAttribute("Phase")
	if phase == "Transit" then
		local arrivesIn = math.max(0, math.ceil(ship:GetAttribute("ArrivesAt") - workspace:GetServerTimeNow()))
		Iris.Text({ `At sea, arriving in {arrivesIn}s` })
	elseif phase == "Docking" then
		Iris.Text({ "Sailing into the harbor" })
	elseif phase == "Docked" then
		Iris.Text({ `Docked at an island in ring {voyage.Ring}` })
		if player:GetAttribute("CaptainId") == player.UserId then
			destination("Sail to another island", VoyageNetworking.Jump)
			button("Return to Citadel", VoyageNetworking.Return)
		end
	else
		Iris.Text({ "Waiting for the ship. If this stays, this place was saved without its own code." })
	end
end

Iris:Connect(function()
	if not data then
		return
	end

	local voyage = data:Get("Voyage")
	Iris.Window({ "Voyage" }, { position = position, size = size })

	if game.PlaceId == PlaceIds.Voyage then
		local ships = workspace:FindFirstChild("Ships")
		voyageMenu(voyage, ships and ships:FindFirstChild(tostring(player:GetAttribute("CaptainId"))))
	else
		citadelMenu(voyage)
	end

	local ship = data:Get("Ship")
	Iris.Text({
		`{data:Get("Lunari")} Lunari, essence {voyage.Essence}, ship parts {#ship.Parts}, wood {ship.Materials.Wood or 0}`,
	})

	local backpack = {}
	for _, stack in data:Get("Inventory") do
		table.insert(backpack, `{stack.Q} {stack.N}`)
	end
	Iris.Text({ `Backpack: {table.concat(backpack, ", ")}` })
	if RunService:IsStudio() then
		Iris.SameLine()
		for _, name in { "Cabin", "Treasure", "IronOre", "Clear", "Board", "Knock" } do
			if Iris.Button({ name }).clicked() then
				VoyageNetworking.DebugBuild:FireServer(name)
			end
		end
		Iris.End()
	end
	Iris.Text({ status })
	Iris.End()
end)

Replion.Client:AwaitReplion("PlayerData", function(replion)
	data = replion
	position:set(Vector2.new(workspace.CurrentCamera.ViewportSize.X - 440, 0)) -- Clear of the game's menus
end)
