local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

-- Must run first: puts the shared code (Packages, Network, Services, ...) in place.
require(ServerScriptService:WaitForChild("SharedLoader")).Load()

local Core = require(ReplicatedStorage.Packages.Core)

Core.AddModules(ReplicatedStorage.Network)
Core.AddModules(ServerScriptService.Services)
Core.AddModules(ServerScriptService.PlaceServices) -- services for this place only
Core.AddComponents(ServerScriptService.Components)
Core.Start()
