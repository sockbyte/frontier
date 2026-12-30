local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- The server sets this once the shared code is in place (see SharedLoader).
if ReplicatedStorage:GetAttribute("SharedVersion") == nil then
	ReplicatedStorage:GetAttributeChangedSignal("SharedVersion"):Wait()
end

local Iris = require(ReplicatedStorage.Packages.Iris)
local Core = require(ReplicatedStorage.Packages.Core)

--tempCache = Instance.new("Folder")
--tempCache.Name = "cachedObjects"
--tempCache.Parent = ReplicatedStorage

Iris.Init()

Core.AddModules(ReplicatedStorage.Network)
Core.AddModules(ReplicatedStorage.Controllers)
Core.AddModules(script.Parent:WaitForChild("PlaceControllers")) -- controllers for this place only
Core.AddComponents(ReplicatedStorage.Components)

Core.Start()
