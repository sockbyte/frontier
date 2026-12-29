local CollectionService = game:GetService("CollectionService")
local StarterGui = game:GetService("StarterGui")

-- OverrideComponent.lua
local Component = require(game.ReplicatedStorage.Packages.Component)
local configs = {} --setmetatable({}, { __mode = "k" })

local configurableExt = {}

-- only extend if the instance has a config
function configurableExt.ShouldExtend(component)
	return configs[component.Instance] ~= nil
end

-- hook into the Component lifecycle *before* the component's own Start
function configurableExt.Constructing(component)
	local cfg = configs[component.Instance]
	local req = component._requireKeys or {}

	for key, typeCheck in req do
		assert(
			cfg[key] ~= nil,
			("[%s] missing required config key '%s' for component '%s'"):format(
				component.Instance:GetFullName(),
				key,
				component["Tag"]
			)
		)

		local ok, err = typeCheck(cfg[key])

		if not ok then
			error(("Typechecker: [%s], key '%s' for component '%s'"):format(err, key, component["Tag"]))
		end
	end
end

function configurableExt.Stopped(component)
	configs[component.Instance] = nil
end

local _origNew = Component.new

--[=[
	@tag ConfigurableComponent
	@param config ComponentConfig
	@return ComponentClass

	Create a new custom ConfigurableComponent class.
	Comes with additional class methods for setting global defaults and instance configs.
	
	```lua
	local MyComponent = ConfigurableComponent.new({Tag = "MyComponent"})
	```

	A full example might look like this:

	```lua
	local MyComponent = ConfigurableComponent.new({
		Tag = "MyComponent",
		Ancestors = {workspace},
		Extensions = {Logger}, -- See Logger example within the example for the Extension type
		RequireKeys = {color = t.Color3}
	})

	local AnotherComponent = require(somewhere.AnotherComponent)

	-- Optional if UpdateRenderStepped should use BindToRenderStep:
	MyComponent.RenderPriority = Enum.RenderPriority.Camera.Value

	function MyComponent:Construct()
		self.MyData = "Hello"
	end

	function MyComponent:Start()
		local cfg = MyComponent.getConfig(self.Instance)
		print(cfg["color"]) -- Should be a Color3 as defined in requireKeys
		
		local another = self:GetComponent(AnotherComponent)
		another:DoSomething()
	end

	function MyComponent:Stop()
		self.MyData = "Goodbye"
	end

	function MyComponent:HeartbeatUpdate(dt)
	end

	function MyComponent:SteppedUpdate(dt)
	end
	
	function MyComponent:RenderSteppedUpdate(dt)
	end
	```
]=]
function Component.new(def)
	def.Extensions = def.Extensions or {}
	def.RequireKeys = def.RequireKeys or {}
	table.insert(def.Extensions, 1, configurableExt)

	-- create the component class
	local comp = _origNew(def)

	-- stash the RequireKeys list for validation
	comp._requireKeys = def.RequireKeys

	-- attach the config API
	function comp.setConfig(instance, params)
		configs[instance] = params
	end

	function comp.modifyConfig(instance, k, v)
		if configs[instance] then
			configs[instance][k] = v
		end
	end

	function comp.getConfig(instance)
		return configs[instance]
	end

	return comp
end

return Component
