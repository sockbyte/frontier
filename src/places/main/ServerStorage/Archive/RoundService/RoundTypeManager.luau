--!strict
local ServerScriptService = game:GetService("ServerScriptService")

local RoundTypeBase = require(ServerScriptService:WaitForChild("RoundTypes"):WaitForChild("RoundTypeBase"))

export type RoundType = RoundTypeBase.RoundTypeBase

local RoundTypeManager = {}

local roundTypes: { [string]: typeof(RoundTypeBase) } = {}

function RoundTypeManager:Register(name: string, roundTypeClass: typeof(RoundTypeBase))
	roundTypes[name] = roundTypeClass
end

function RoundTypeManager:Create(name: string): RoundType?
	local class = roundTypes[name]
	if class then
		return class.new()
	end
	warn(`[RoundTypeManager] Unknown round type: {name}`)
	return nil
end

function RoundTypeManager:GetRandomName(): string
	local names = {}
	for name in roundTypes do
		table.insert(names, name)
	end
	return names[math.random(1, #names)]
end

function RoundTypeManager:Init()
	local RoundTypesFolder = ServerScriptService:WaitForChild("RoundTypes")

	for _, module in RoundTypesFolder:GetChildren() do
		if module:IsA("ModuleScript") and module.Name ~= "RoundTypeBase" then
			local success, roundTypeClass = pcall(require, module)
			if success and roundTypeClass then
				local name = module.Name:gsub("RoundType$", "")
				self:Register(name, roundTypeClass)
				--print(`[RoundTypeManager] Registered: {name}`)
			else
				--warn(`[RoundTypeManager] Failed to load: {module.Name}`)
			end
		end
	end
end

return RoundTypeManager