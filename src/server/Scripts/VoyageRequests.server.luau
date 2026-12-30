local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VoyageNetworking =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Network"):WaitForChild("VoyageNetworking"))
local VoyageService = require(game:GetService("ServerScriptService").Services.VoyageService)

local function report(player: Player, ok: boolean, err: string?)
	if not ok then
		warn(`[Voyage] Refused {player.Name}: {err}`)
	end
end

VoyageNetworking.Launch:Connect(function(player, ring)
	-- Until crews can be formed, Studio tests take everyone along
	local crew = if RunService:IsStudio() then Players:GetPlayers() else { player }
	report(player, VoyageService:Launch(player, crew, ring))
end)

VoyageNetworking.Jump:Connect(function(player, ring)
	report(player, VoyageService:Jump(player, ring))
end)

VoyageNetworking.Return:Connect(function(player)
	report(player, VoyageService:Return(player))
end)

VoyageNetworking.Resume:Connect(function(player)
	report(player, VoyageService:Resume(player))
end)
