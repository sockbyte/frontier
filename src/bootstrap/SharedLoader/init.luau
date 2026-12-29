--!strict
--[[
	Puts the shared code (src/shared, src/server, src/packages) in place before
	anything else on the server runs. ServerRuntime calls SharedLoader.Load()
	first thing.

	Where the code comes from:
		Studio       ServerStorage.SharedDev, the copy Rojo syncs from your files.
		Live server  The published shared module (require by asset ID), on the
		             beta or stable channel depending on the place (SharedConfig).

	To test a published channel in Studio, set a "SharedChannel" string attribute
	on Workspace to "beta" or "stable". It's ignored on live servers.

	The module's ReplicatedStorage / ServerStorage / ServerScriptService folders
	are copied into the matching services, replacing anything with the same name.
	Clients wait for ReplicatedStorage's "SharedVersion" attribute before using it.

	This file ships inside every place, so changing it means republishing every
	place. Keep it small and stable.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local SharedConfig = require(script.SharedConfig)

local REQUIRE_ATTEMPTS = 3

local SharedLoader = {}

local function loadPublished(channel: string): Instance
	local assetId = (SharedConfig.Assets :: { [string]: number })[channel]
	assert(assetId and assetId ~= 0, `No shared module asset set for channel "{channel}" in SharedConfig`)

	local lastError
	for attempt = 1, REQUIRE_ATTEMPTS do
		local ok, result = pcall(require :: any, assetId)
		if ok then
			return result :: Instance
		end
		lastError = result
		warn(`[SharedLoader] Loading shared module {assetId} failed (attempt {attempt}): {result}`)
		task.wait(attempt * 2)
	end
	error(`[SharedLoader] Could not load shared module {assetId}: {lastError}`)
end

local function getSource(): (Instance, string)
	local devCopy = ServerStorage:FindFirstChild("SharedDev")
	local forcedChannel = workspace:GetAttribute("SharedChannel")

	if RunService:IsStudio() then
		if typeof(forcedChannel) == "string" and forcedChannel ~= "" then
			return loadPublished(forcedChannel), forcedChannel
		end
		assert(devCopy, "[SharedLoader] ServerStorage.SharedDev is missing. Connect Rojo to sync it.")
		return devCopy, "dev"
	end

	local channel = if SharedConfig.BetaPlaces[game.PlaceId] then "beta" else "stable"
	return loadPublished(channel), channel
end

local loaded = false

function SharedLoader.Load(): ()
	assert(not loaded, "[SharedLoader] Load() was already called")
	loaded = true

	local source, channel = getSource()

	-- ReplicatedStorage first so server scripts that start running when copied
	-- into ServerScriptService can already find what they require.
	local targets: { { name: string, service: Instance } } = {
		{ name = "ReplicatedStorage", service = ReplicatedStorage },
		{ name = "ServerStorage", service = ServerStorage },
		{ name = "ServerScriptService", service = ServerScriptService },
	}
	for _, target in targets do
		local folder = source:FindFirstChild(target.name)
		if not folder then
			continue
		end
		for _, child in folder:GetChildren() do
			local existing = target.service:FindFirstChild(child.Name)
			if existing then
				existing:Destroy()
			end
			child:Clone().Parent = target.service
		end
	end

	-- A stale dev copy published with the place would only cause confusion.
	local devCopy = ServerStorage:FindFirstChild("SharedDev")
	if devCopy then
		devCopy:Destroy()
	end

	local version = source:GetAttribute("Version")
	local versionText = if typeof(version) == "string" then version else "dev"
	print(
		`[SharedLoader] Loaded shared code: {if channel == "dev" then "dev (local files)" else `{channel} {versionText}`}`
	)
	ReplicatedStorage:SetAttribute("SharedChannel", channel)
	ReplicatedStorage:SetAttribute("SharedVersion", versionText)
end

return SharedLoader
