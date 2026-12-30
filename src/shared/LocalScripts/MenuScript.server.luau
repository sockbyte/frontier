-- Slot picker, until there's real UI.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Iris = require(ReplicatedStorage.Packages.Iris)
local ProfileNetworking = require(ReplicatedStorage.Network.ProfileNetworking)
local SessionNetworking = require(ReplicatedStorage.Network.SessionNetworking)

local windowSize = Iris.State(Vector2.new(420, 200))
local isLoading = true
local slots: { ProfileNetworking.SlotInfo }? = nil

local function describe(number: number, slot: ProfileNetworking.SlotInfo): string
	local played = DateTime.fromUnixTimestamp(slot.LastAccessed):FormatLocalTime("D MMM HH:mm", "en-us")
	local place = if slot.Ring == 0 then "Citadel" else `Ring {slot.Ring}`
	return `{number}.  {slot.Ship} ({slot.Parts} parts)  |  {place}  |  {slot.Lunari} Lunari  |  {played}`
end

Iris:Connect(function()
	if not isLoading then
		return
	end

	Iris.Window({ "Slots" }, { size = windowSize })
	if slots then
		for i, slot in slots do
			if Iris.Button({ describe(i, slot) }).clicked() then
				ProfileNetworking.SetSlot:FireServer(i)
			end
		end
		if Iris.Button({ "+ New slot" }).clicked() then
			ProfileNetworking.CreateSlot:FireServer()
		end
	else
		Iris.Text({ "Loading..." })
	end
	Iris.End()
end)

ProfileNetworking.Slots:Connect(function(newSlots)
	slots = newSlots
end)

SessionNetworking.NewState:Connect(function(state: string)
	isLoading = state == "Loading"
end)
