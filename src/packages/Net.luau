-- Net.lua
local RunService = game:GetService("RunService")
local Promise = require(script.Parent:WaitForChild("Promise"))
local t = require(script.Parent:WaitForChild("t"))

--[=[
	@class Net
	Networking module with typed Request/Event definitions.
]=]
local Net = {}

-- Config
local REQUEST_TIMEOUT = 10
local WARN_ON_REQUEST_FAIL = false

-- Internal state
local requestCounter = 0
local pendingRequests: { [string]: { resolve: (any) -> (), reject: (any) -> (), name: string } } = {}
local requestHandlers: {
	[number]: {
		name: string,
		argsValidator: ((...any) -> (boolean, string?))?,
		responseValidator: ((any) -> (boolean, string?))?,
		handler: (Player, ...any) -> (boolean, any?),
	},
} =
	{}
local isServer = RunService:IsServer()

-- Promise type for better intellisense
type Promise<T> = {
	andThen: (self: Promise<T>, callback: (T) -> ()) -> Promise<T>,
	catch: (self: Promise<T>, callback: (string) -> ()) -> Promise<T>,
	await: (self: Promise<T>) -> (boolean, T),
}

-- ════════════════════════════════════════════════════════════════
-- TYPE DEFINITIONS (mirrors Packet API)
-- ════════════════════════════════════════════════════════════════

Net.String = t.string
Net.Number = t.number
Net.Integer = t.integer
Net.Boolean = t.boolean
Net.Table = t.table
Net.Instance = t.Instance
Net.CFrame = t.CFrame
Net.Vector3 = t.Vector3
Net.Vector2 = t.Vector2
Net.Color3 = t.Color3
Net.UDim2 = t.UDim2
Net.UDim = t.UDim
Net.Any = t.any
Net.Optional = t.optional
Net.Union = t.union

-- ════════════════════════════════════════════════════════════════
-- REMOTE CREATION
-- ════════════════════════════════════════════════════════════════

function Net:RemoteEvent(name: string): RemoteEvent
	name = "RE/" .. name
	if isServer then
		local r = script:FindFirstChild(name)
		if not r then
			r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = script
		end
		return r
	else
		local r = script:WaitForChild(name, 10)
		if not r then
			error("Failed to find RemoteEvent: " .. name, 2)
		end
		return r
	end
end

function Net:UnreliableRemoteEvent(name: string): UnreliableRemoteEvent
	name = "URE/" .. name
	if isServer then
		local r = script:FindFirstChild(name)
		if not r then
			r = Instance.new("UnreliableRemoteEvent")
			r.Name = name
			r.Parent = script
		end
		return r
	else
		local r = script:WaitForChild(name, 10)
		if not r then
			error("Failed to find UnreliableRemoteEvent: " .. name, 2)
		end
		return r
	end
end

-- ════════════════════════════════════════════════════════════════
-- REQUEST SYSTEM (Buffer-based)
-- ════════════════════════════════════════════════════════════════

-- FIX #1: store the *name* per typeId so genuine collisions (two different
-- names hashing to the same u16) can be detected and hard-errored, instead
-- of silently cross-wiring requests. Previously this was an empty if-block.
local requestNamesByTypeId: { [number]: string } = {}

-- Cached request/response remotes (FIX #5: avoid re-lookup on every Fire)
local requestEvent: RemoteEvent? = nil
local responseEvent: RemoteEvent? = nil

--- Deterministic hash of a request name into a u16 range.
--- Both client and server will always produce the same ID for the same name.
local function hashRequestName(name: string): number
	local hash = 5381
	for i = 1, #name do
		-- hash * 33 + byte, kept within 32-bit integer range
		hash = (hash * 33 + string.byte(name, i)) % 2147483647
	end
	return hash % 65536
end

local requestTypeIdCache: { [string]: number } = {}

local function getRequestTypeId(name: string): number
	if not requestTypeIdCache[name] then
		requestTypeIdCache[name] = hashRequestName(name)
	end
	return requestTypeIdCache[name]
end

local function writeRequestHeader(requestTypeId: number, requestId: number): buffer
	local buf = buffer.create(4)
	buffer.writeu16(buf, 0, requestTypeId)
	buffer.writeu16(buf, 2, requestId)
	return buf
end

local function readRequestHeader(buf: buffer): (number, number)
	local requestTypeId = buffer.readu16(buf, 0)
	local requestId = buffer.readu16(buf, 2)
	return requestTypeId, requestId
end

local function writeResponseHeader(requestTypeId: number, requestId: number, success: boolean): buffer
	local buf = buffer.create(5)
	buffer.writeu16(buf, 0, requestTypeId)
	buffer.writeu16(buf, 2, requestId)
	buffer.writeu8(buf, 4, if success then 1 else 0)
	return buf
end

local function readResponseHeader(buf: buffer): (number, number, boolean)
	local requestTypeId = buffer.readu16(buf, 0)
	local requestId = buffer.readu16(buf, 2)
	local success = buffer.readu8(buf, 4) == 1
	return requestTypeId, requestId, success
end

-- ════════════════════════════════════════════════════════════════
-- DEFINE REQUEST (Client → Server with response)
-- ════════════════════════════════════════════════════════════════

export type RequestDefinition<T> = {
	Name: string,
	Connect: (self: RequestDefinition<T>, handler: (player: Player, ...any) -> (boolean, T?)) -> (),
	Fire: (self: RequestDefinition<T>, ...any) -> Promise<T>,
}

--[=[
	Defines a request with typed parameters and response.

	```lua
	-- With args and response type
	Equip = Net:DefineRequest("Tools/Equip", { Net.String }, Net.Table)

	-- With args only (no response validation)
	Attack = Net:DefineRequest("Combat/Attack", { Net.String, Net.Number })

	-- With response only (no args)
	GetData = Net:DefineRequest("Data/Get", nil, Net.Table)

	-- No validation at all
	Simple = Net:DefineRequest("Simple/Request")
	```
]=]
function Net:DefineRequest<T>(name: string, argTypes: { any }?, responseType: any?): RequestDefinition<T>
	-- Build args validator
	local argsValidator: ((...any) -> (boolean, string?))? = nil
	if type(argTypes) == "table" and #argTypes > 0 then
		argsValidator = t.tuple(table.unpack(argTypes))
	end

	-- Build response validator
	local responseValidator: ((any) -> (boolean, string?))? = nil
	if type(responseType) == "function" then
		responseValidator = responseType
	end

	local requestTypeId = getRequestTypeId(name)

	-- FIX #1: hard-error on a genuine hash collision. With a u16 ID space,
	-- collisions become likely (~50%) at only ~300 distinct request names,
	-- and a silent collision would route one request's responses to another.
	local existingName = requestNamesByTypeId[requestTypeId]
	if existingName ~= nil and existingName ~= name then
		error(
			`[Net] Request name hash collision: "{name}" and "{existingName}" both map to typeId {requestTypeId}. Rename one of them.`,
			2
		)
	end
	requestNamesByTypeId[requestTypeId] = name

	local definition = {
		Name = name,
	}

	function definition:Connect(handler: (player: Player, ...any) -> (boolean, T?))
		assert(isServer, `{name}:Connect() can only be called on server`)
		assert(not requestHandlers[requestTypeId], `{name} already has a handler connected`)

		requestHandlers[requestTypeId] = {
			name = name,
			argsValidator = argsValidator,
			responseValidator = responseValidator,
			handler = handler,
		}
	end

	function definition:Fire(...: any): Promise<T>
		assert(not isServer, `{name}:Fire() can only be called on client`)

		-- Validate args on client before sending
		if argsValidator then
			local success, errMsg = argsValidator(...)
			if not success then
				warn(`[{name}] Client validation failed: {errMsg or "Unknown"}`)
				return Promise.reject(`[{name}] Invalid arguments: {errMsg or "Unknown"}`)
			end
		end

		-- FIX #2: table.pack preserves the true arg count so nil holes in the
		-- middle of the tuple (e.g. Fire("a", nil, "b")) aren't truncated.
		local args = table.pack(...)

		requestCounter = (requestCounter + 1) % 65536
		local requestId = requestCounter
		local compositeKey = `{requestTypeId}:{requestId}`

		return Promise.new(function(resolve, reject)
			-- If there's already a pending request with this exact key, reject the old one
			-- to prevent stale entries from capturing new responses
			local existing = pendingRequests[compositeKey]
			if existing then
				existing.reject(`[{existing.name}] Replaced by new request (ID recycled)`)
			end

			pendingRequests[compositeKey] = {
				resolve = resolve,
				reject = reject,
				name = name,
			}

			task.delay(REQUEST_TIMEOUT, function()
				local pending = pendingRequests[compositeKey]
				-- Only timeout if this is still OUR request (not a recycled one)
				if pending and pending.resolve == resolve then
					pendingRequests[compositeKey] = nil
					warn(`[{name}] Timeout (requestId: {requestId})`)
					reject(`[{name}] Request timed out`)
				end
			end)

			local headerBuf = writeRequestHeader(requestTypeId, requestId)
			-- FIX #5: use the cached remote (falls back to lookup pre-setup)
			local remote = requestEvent or Net:RemoteEvent("__NetRequest")
			remote:FireServer(headerBuf, table.unpack(args, 1, args.n))
		end)
	end

	return definition
end

-- ════════════════════════════════════════════════════════════════
-- DEFINE EVENT (Bidirectional)
-- ════════════════════════════════════════════════════════════════

export type EventDefinition = {
	Name: string,
	Connect: (self: EventDefinition, handler: (...any) -> ()) -> RBXScriptConnection,
	Fire: (self: EventDefinition, ...any) -> (),
	FireClient: (self: EventDefinition, player: Player, ...any) -> (),
	FireAllClients: (self: EventDefinition, ...any) -> (),
	FireServer: (self: EventDefinition, ...any) -> (),
}

--[=[
	Defines a bidirectional event with typed parameters.

	```lua
	-- Shared/Network.lua
	return {
		Tools = {
			ActionExecuted = Net:DefineEvent("Tools/ActionExecuted", Net.String, Net.Number),
		}
	}

	-- Server: Fire to client
	Network.Tools.ActionExecuted:FireClient(player, "Swing", 5)
	Network.Tools.ActionExecuted:FireAllClients("GlobalEvent", 10)

	-- Client: Fire to server
	Network.Tools.ActionExecuted:FireServer("ClientAction", 3)
	-- or just
	Network.Tools.ActionExecuted:Fire("ClientAction", 3)

	-- Server: Listen
	Network.Tools.ActionExecuted:Connect(function(player, action, value)
		print(player, action, value)
	end)

	-- Client: Listen
	Network.Tools.ActionExecuted:Connect(function(action, value)
		print(action, value)
	end)
	```
]=]
function Net:DefineEvent(name: string, ...: any): EventDefinition
	local argTypes = { ... }
	local clientValidator = if #argTypes > 0 then t.tuple(table.unpack(argTypes)) else nil
	local serverValidator = if #argTypes > 0 then t.tuple(t.instanceOf("Player"), table.unpack(argTypes)) else nil

	-- FIX #4: eagerly create the RemoteEvent on the server at definition time.
	-- Previously it was only created lazily in Connect/FireClient, so if the
	-- server defined an event but hadn't touched it yet, a client Fire() would
	-- stall in WaitForChild for 10s and then error.
	if isServer then
		Net:RemoteEvent(name)
	end

	local definition = {
		Name = name,
	}

	--[=[
		Connects a handler for this event.
		On server: handler receives (player, ...args)
		On client: handler receives (...args)
	]=]
	function definition:Connect(handler: (...any) -> ()): RBXScriptConnection
		local remoteEvent = Net:RemoteEvent(name)

		if isServer then
			return remoteEvent.OnServerEvent:Connect(function(player, ...)
				if serverValidator then
					local success, errMsg = serverValidator(player, ...)
					if not success then
						warn(`[{name}] Type check failed for {player.Name}: {errMsg or "Unknown"}`)
						return
					end
				end
				handler(player, ...)
			end)
		else
			return remoteEvent.OnClientEvent:Connect(function(...)
				if clientValidator then
					local success, errMsg = clientValidator(...)
					if not success then
						warn(`[{name}] Type check failed: {errMsg or "Unknown"}`)
						return
					end
				end
				handler(...)
			end)
		end
	end

	--[=[
		@client
		Fires this event to the server. Alias for FireServer.
	]=]
	function definition:Fire(...: any)
		assert(not isServer, `{name}:Fire() / :FireServer() can only be called on client`)

		if clientValidator then
			local success, errMsg = clientValidator(...)
			if not success then
				warn(`[{name}] Client validation failed: {errMsg or "Unknown"}`)
				return
			end
		end

		Net:RemoteEvent(name):FireServer(...)
	end

	--[=[
		@client
		Fires this event to the server.
	]=]
	function definition:FireServer(...: any)
		-- FIX #6: assert message above now mentions both entry points
		definition:Fire(...)
	end

	--[=[
		@server
		Fires this event to a specific client.
	]=]
	function definition:FireClient(player: Player, ...: any)
		assert(isServer, `{name}:FireClient() can only be called on server`)
		Net:RemoteEvent(name):FireClient(player, ...)
	end

	--[=[
		@server
		Fires this event to all clients.
	]=]
	function definition:FireAllClients(...: any)
		assert(isServer, `{name}:FireAllClients() can only be called on server`)
		Net:RemoteEvent(name):FireAllClients(...)
	end

	return definition
end

-- ════════════════════════════════════════════════════════════════
-- REQUEST/RESPONSE HANDLERS
-- ════════════════════════════════════════════════════════════════

local function setupRequestSystem()
	requestEvent = Net:RemoteEvent("__NetRequest")
	responseEvent = Net:RemoteEvent("__NetResponse")

	if isServer then
		requestEvent.OnServerEvent:Connect(function(player, headerBuf, ...)
			-- Validate header buffer
			if typeof(headerBuf) ~= "buffer" or buffer.len(headerBuf) < 4 then
				warn(`[Net] Invalid request header from {player.Name}`)
				return
			end

			local requestTypeId, requestId = readRequestHeader(headerBuf)
			local handlerData = requestHandlers[requestTypeId]

			if not handlerData then
				warn(`[Net] No handler registered for typeId {requestTypeId}`)
				local responseBuf = writeResponseHeader(requestTypeId, requestId, false)
				responseEvent:FireClient(player, responseBuf, "No handler registered")
				return
			end

			local name = handlerData.name
			local argsValidator = handlerData.argsValidator
			local responseValidator = handlerData.responseValidator
			local handler = handlerData.handler

			-- Validate arguments
			if argsValidator then
				local success, errMsg = argsValidator(...)
				if not success then
					warn(`[{name}] Type check failed for {player.Name}: {errMsg or "Unknown"}`)
					local responseBuf = writeResponseHeader(requestTypeId, requestId, false)
					responseEvent:FireClient(player, responseBuf, "Invalid arguments")
					return
				end
			end

			-- Call handler safely (table.pack keeps nil results intact)
			local results = table.pack(pcall(handler, player, ...))
			local pcallSuccess = results[1]

			if pcallSuccess then
				local opSuccess = results[2] :: boolean
				local result = results[3] :: any?

				if opSuccess then
					-- Validate response data
					if responseValidator then
						local valid, errMsg = responseValidator(result)
						if not valid then
							warn(`[{name}] Response validation failed: {errMsg or "Unknown"} (got {typeof(result)})`)
							local responseBuf = writeResponseHeader(requestTypeId, requestId, false)
							responseEvent:FireClient(player, responseBuf, "Internal server error: invalid response")
							return
						end
					end

					local responseBuf = writeResponseHeader(requestTypeId, requestId, true)
					responseEvent:FireClient(player, responseBuf, result)
				else
					local errorMsg = result or "Unknown error"
					if WARN_ON_REQUEST_FAIL then
						warn(`[{name}] Request #{requestId} failed for {player.Name}: {errorMsg}`)
					end
					local responseBuf = writeResponseHeader(requestTypeId, requestId, false)
					responseEvent:FireClient(player, responseBuf, errorMsg)
				end
			else
				warn(`[{name}] Handler error for {player.Name}: {results[2]}`)
				local responseBuf = writeResponseHeader(requestTypeId, requestId, false)
				responseEvent:FireClient(player, responseBuf, "Internal server error")
			end
		end)
	else
		responseEvent.OnClientEvent:Connect(function(headerBuf, result)
			-- Validate header buffer
			if typeof(headerBuf) ~= "buffer" or buffer.len(headerBuf) < 5 then
				warn("[Net] Invalid response header")
				return
			end

			local requestTypeId, requestId, success = readResponseHeader(headerBuf)
			local compositeKey = `{requestTypeId}:{requestId}`
			local pending = pendingRequests[compositeKey]

			if pending then
				if success then
					pending.resolve(result)
				else
					local errorMsg = `[{pending.name}] {result or "Unknown error"}`
					pending.reject(errorMsg)
				end
				pendingRequests[compositeKey] = nil
			end
		end)
	end
end

task.defer(setupRequestSystem)

-- ════════════════════════════════════════════════════════════════
-- LEGACY API
-- ════════════════════════════════════════════════════════════════

function Net:ConnectToEvent(
	name: string,
	handler: (...any) -> (boolean?, string?),
	typeCheck: ((...any) -> (boolean, string?))?
): RBXScriptConnection
	local originTrace = debug.traceback("", 2)

	local wrappedHandler = function(...)
		if typeCheck then
			local ok, err = typeCheck(...)
			if not ok then
				warn(`{err or ""}\n{debug.traceback()}{originTrace}`)
				return
			end
		end
		handler(...)
	end

	if isServer then
		return self:RemoteEvent(name).OnServerEvent:Connect(wrappedHandler)
	else
		return self:RemoteEvent(name).OnClientEvent:Connect(wrappedHandler)
	end
end

function Net:FireEvent(name: string, ...: any)
	assert(not isServer, "Net:FireEvent() can only be called on client")
	self:RemoteEvent(name):FireServer(...)
end

function Net:Clean()
	-- FIX #3: reject in-flight requests before clearing so callers'
	-- Promises settle immediately instead of hanging until timeout.
	for _, pending in pendingRequests do
		pending.reject(`[{pending.name}] Net cleaned before response`)
	end
	table.clear(pendingRequests)

	script:ClearAllChildren()
	table.clear(requestHandlers)
	table.clear(requestNamesByTypeId)
	requestEvent = nil
	responseEvent = nil
	-- NOTE: Do NOT clear requestTypeIdCache — the hash is deterministic
	-- and clearing it has no effect, but keeping it avoids re-hashing.
	requestCounter = 0
end

return Net
