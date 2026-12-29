--!strict
--1.06 @spacefighterboss

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Core = {}

Core.Util = script.Parent

local Promise = require(script.Parent.Promise) -- :: any
local Net = require(script.Parent.Net)
local Signal = require(script.Parent.Signal)

--——— Types ———
--type Signal = typeof(Signal.new())
type Signal = Signal.Signal<any>
type Promise = Promise.Promise

Core.Net = Net
Core.Promise = Promise
Core.Signal = Signal

--——— Private ———
local isServer = RunService:IsServer()
local modules: { [string]: any } = {}
local components: { ModuleScript } = {}

--local entityDirectory : Instance? = nil

--——— Public ———
Core.Components = {} :: { [string]: any }

local started: boolean = false

local onStartComplete: Signal = Signal.new()

function Core.CreateModule(module: ModuleScript): ()
	assert(modules[module.Name] == nil, `Module {module.Name} already added.`)
	assert(not started, `Modules cannot be created after calling "Core.Start()"`)

	modules[module.Name] = require(module) :: any
end

function Core.AddModules(directory: Instance): ()
	assert(not started, `Modules cannot be added after calling "Core.Start()"`)

	for _, v in directory:GetChildren() do
		if v:IsA("ModuleScript") then
			Core.CreateModule(v)
		end
	end
end

function Core.componentFromInstance(component: string, fromInstance: Instance): any?
	if not Core.Components[component] then
		warn("No such component: " .. tostring(component))
		return false
	else
		return Core.Components[component]:FromInstance(fromInstance)
	end
end

local function getEntityDirectory(): Instance
	local entityDirectory = workspace:FindFirstChild("Entities")

	if not entityDirectory then
		if isServer then
			local folder = Instance.new("Folder")
			folder.Name = "Entities"
			folder.Parent = workspace
			entityDirectory = folder
		else
			entityDirectory = workspace:WaitForChild("Entities") -- no timeout → guarantees non-nil
		end
	end

	return assert(entityDirectory, "workspace.Entities is missing")
end

--ideally, wait for a characterspawn from characterservice.. but
--TODO: make sure to use component for entities later from core

function Core.CreateEntity(systems: { [string]: { [string]: any } } | { string }): Folder
	local newEntity = Instance.new("Folder")

	for k, v in systems do
		if typeof(v) == "string" then
			CollectionService:AddTag(newEntity, v)
		elseif typeof(v) == "table" then
			local compName = k
			local config = v

			assert(
				Core.Components[compName],
				"Attempted to construct entity with invalid component " .. tostring(compName)
			)
			assert(
				Core.Components[compName]["setConfig"],
				"Attempted to construct entity with config for non-configurable component " .. tostring(compName)
			)

			Core.Components[compName]["setConfig"](newEntity, config)

			CollectionService:AddTag(newEntity, compName)
		end
	end

	newEntity.Name = HttpService:GenerateGUID(false)
	newEntity.Parent = getEntityDirectory()

	return newEntity
end

function Core.AddComponents(directory: Instance): ()
	assert(not started, `Components cannot be added after calling "Core.Start()"`)
	for _, v in directory:GetChildren() do
		if v:IsA("ModuleScript") then
			table.insert(components, v)
		end
	end
end

function Core.AssignConfigurableComponent(inst: Instance, compName: string, config: { any }): Promise.Promise
	assert(inst, "Must pass instance")
	assert(Core.Components[compName], "Attempted to construct entity with invalid component " .. tostring(compName))
	assert(
		Core.Components[compName]["setConfig"],
		"Attempted to construct entity with config for non-configurable component " .. tostring(compName)
	)

	Core.Components[compName]["setConfig"](inst, config)
	CollectionService:AddTag(inst, compName)

	return Core.Components[compName]:WaitForInstance(inst)
end

function Core.Start()
	if started then
		return Promise.reject("Already started")
	end

	started = true

	return Promise.new(function(resolve)
		-- Init
		local promisesInitModules: { Promise } = {}

		for name, module in modules do
			local initFunc: (any) -> () = module.Init

			if type(initFunc) == "function" then
				table.insert(
					promisesInitModules,
					Promise.new(function(resolve: () -> ())
						debug.setmemorycategory(tostring(name))

						initFunc(module)

						resolve()
					end)
				)
			end
		end

		resolve(Promise.all(promisesInitModules))
	end):andThen(function()
		--The lifecycle here is rather important, components are made after init but before start

		--Components
		for _, v in pairs(components) do
			local comp = require(v) :: { Tag: string? }
			if comp.Tag then
				Core.Components[comp.Tag] = comp
			else
				warn("Failed to instantiate component" .. tostring(v.Name) .. " due to missing Tag")
			end
		end

		-- Start
		for name, module in modules do
			local startFunc: () -> ()? = module.Start

			if type(startFunc) == "function" then
				task.spawn(function()
					debug.setmemorycategory(name)

					startFunc(module)
				end)
			end
		end

		debug.resetmemorycategory()

		onStartComplete:Fire()

		--task.defer(function()
		--	onStartComplete:Destroy()
		--end)
	end)
end

--[=[
	Calls all initialized modules with the given function name and arguments
	Will only work once all modules are started

	```lua
	Core.CallAllModules("PlayerDataLoaded", data)
	```
]=]
--function Core.CallAllModules(functionName : string, ...)
--	local promisesModules = {}

--	local varArgs = ...

--	for name, module in modules do
--		local func : ( any )->( any )? = module[functionName]

--		if type(func) == "function" then
--			table.insert(
--				promisesModules,
--				Promise.new(function(r)
--					debug.setmemorycategory(name)
--					func(varArgs)
--					r()
--				end)
--			)
--		end
--	end

--	Promise.all(promisesModules)
--end

function Core.OnStart()
	if started then
		return Promise.resolve()
	else
		return Promise.fromEvent(onStartComplete, nil)
	end
end

return Core
