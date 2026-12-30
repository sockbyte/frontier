--[[
	Publishes the shared code (src/shared, src/server, src/packages) as the model
	asset every place loads through SharedLoader. New servers pick it up; running
	servers keep the version they started with.

	Usage:
		lune run publish-shared beta                     -- check, build, upload to beta (test places)
		lune run publish-shared stable                   -- same, to every other place
		lune run publish-shared versions <channel>       -- list recent uploads
		lune run publish-shared rollback <channel> <n>   -- make version n the latest again
		lune run publish-shared create <channel> --group <id> | --user <id>
		                                                 -- one-time: create the channel's asset
		lune run publish-shared login                    -- save your API key in the system keyring

	Needs an Open Cloud API key with the "assets" API (Read + Write), created by
	the user or group that owns the experience. It's read from ROBLOX_API_KEY if
	set (CI), otherwise from the system keyring (KWallet / GNOME Keyring) where
	`login` stores it. Needs secret-tool: sudo apt install libsecret-tools

	Rules:
		- The working tree must be clean, so every upload matches a commit.
		- `lune run check` must pass.
		- stable only publishes from main. Once SharedConfig.BetaPlaces has a test
		  place, the commit must have been published to beta first too.
		- Each upload is tagged in git as shared-<channel>-v<version>.
		  Push tags with: git push --tags
]]

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")

local SharedConfig = require("../src/bootstrap/SharedLoader/SharedConfig")

local CONFIG_PATH = "src/bootstrap/SharedLoader/SharedConfig.luau"
local BUILD_PATH = "build/Shared.rbxm"
local ASSETS_URL = "https://apis.roblox.com/assets/v1"
local CHANNELS = { beta = true, stable = true }
-- Attributes identifying the key in the system keyring (secret-tool).
local KEYRING_ATTRIBUTES = { "service", "frontier", "key", "roblox-api-key" }

local function fail(message: string): never
	print(message)
	process.exit(1)
	error("unreachable")
end

local function usage(): never
	fail(
		"Usage: lune run publish-shared <beta|stable> | versions <channel> | rollback <channel> <version> | create <channel> --group <id>|--user <id> | login"
	)
end

local function git(args: { string }): string
	local result = process.exec("git", args)
	if not result.ok then
		fail(`git {table.concat(args, " ")} failed:\n{result.stderr}`)
	end
	return (result.stdout:gsub("%s+$", ""))
end

local function checkChannel(channel: string?): string
	if not channel or not CHANNELS[channel] then
		usage()
	end
	return channel :: string
end

local function assetIdFor(channel: string): number
	local assetId = (SharedConfig.Assets :: { [string]: number })[channel]
	if not assetId or assetId == 0 then
		fail(`No asset for "{channel}" yet. Create it with: lune run publish-shared create {channel} --group <id>`)
	end
	return assetId
end

-- Open Cloud ------------------------------------------------------------------

local function hasSecretTool(): boolean
	-- secret-tool has no --version; just check it's on PATH.
	local ok, result = pcall(process.exec, "sh", { "-c", "command -v secret-tool" })
	return ok and result.ok
end

local cachedApiKey: string? = nil

local function getApiKey(): string
	if cachedApiKey then
		return cachedApiKey
	end
	local key = process.env.ROBLOX_API_KEY
	if (not key or key == "") and hasSecretTool() then
		local args = { "lookup" }
		table.move(KEYRING_ATTRIBUTES, 1, #KEYRING_ATTRIBUTES, 2, args)
		local result = process.exec("secret-tool", args)
		key = if result.ok then result.stdout:gsub("%s+$", "") else nil
	end
	if not key or key == "" then
		fail("No API key found. Run: lune run publish-shared login (or set ROBLOX_API_KEY).")
	end
	cachedApiKey = key
	return key :: string
end

local function request(method: string, url: string, body: string?, contentType: string?): { [string]: any }
	local headers: { [string]: string } = { ["x-api-key"] = getApiKey() }
	if contentType then
		headers["content-type"] = contentType
	end
	local response = net.request({ url = url, method = method :: any, headers = headers, body = body })
	if not response.ok then
		fail(`{method} {url} failed: {response.statusCode} {response.statusMessage}\n{response.body}`)
	end
	return if response.body == "" then {} else serde.decode("json", response.body)
end

type Part = { name: string, value: string, filename: string?, contentType: string? }

local function multipart(parts: { Part }): (string, string)
	local boundary = `----FrontierBoundary{os.time()}{math.random(1e6, 9e6)}`
	local chunks = {}
	for _, part in parts do
		local disposition = `form-data; name="{part.name}"`
		if part.filename then
			disposition ..= `; filename="{part.filename}"`
		end
		table.insert(chunks, `--{boundary}\r\nContent-Disposition: {disposition}\r\n`)
		if part.contentType then
			table.insert(chunks, `Content-Type: {part.contentType}\r\n`)
		end
		table.insert(chunks, `\r\n{part.value}\r\n`)
	end
	table.insert(chunks, `--{boundary}--\r\n`)
	return table.concat(chunks), `multipart/form-data; boundary={boundary}`
end

-- Uploads go through a long-running operation; wait for it to finish.
local function waitForOperation(operation: { [string]: any }): { [string]: any }
	local path = operation.path
	for _ = 1, 60 do
		if operation.done then
			if operation.response then
				return operation.response
			end
			fail(`Upload failed: {serde.encode("json", operation.status or operation)}`)
		end
		task.wait(1)
		operation = request("GET", `{ASSETS_URL}/{path}`)
	end
	fail(`Timed out waiting for {path}. Check the asset on the Creator Dashboard.`)
	error("unreachable")
end

local function latestVersion(assetId: number): number
	local result = request("GET", `{ASSETS_URL}/assets/{assetId}/versions?maxPageSize=1`)
	local latest = result.assetVersions and result.assetVersions[1]
	local version = latest and tonumber(latest.path:match("versions/(%d+)$"))
	if not version then
		fail(`Couldn't read the latest version of asset {assetId}: {serde.encode("json", result)}`)
	end
	return version :: number
end

-- Building --------------------------------------------------------------------

local function buildModule(channel: string, commit: string): string
	local build = process.exec(
		"rojo",
		{ "build", "shared.project.json", "--output", BUILD_PATH },
		{ stdio = "inherit" }
	)
	if not build.ok then
		fail("rojo build failed")
	end

	-- Stamp the version so servers can log what they're running.
	local instances = roblox.deserializeModel(fs.readFile(BUILD_PATH))
	local root = instances[1]
	root:SetAttribute("Version", `{commit:sub(1, 8)} ({os.date("!%Y-%m-%d %H:%M")} UTC)`)
	root:SetAttribute("Channel", channel)
	local contents = roblox.serializeModel(instances)
	fs.writeFile(BUILD_PATH, contents)
	return contents
end

-- Commands --------------------------------------------------------------------

local function publish(channel: string)
	local assetId = assetIdFor(channel)

	if git({ "status", "--porcelain" }) ~= "" then
		fail("Commit or stash your changes first, so the upload matches a commit.")
	end
	local commit = git({ "rev-parse", "HEAD" })

	if channel == "stable" then
		if git({ "rev-parse", "--abbrev-ref", "HEAD" }) ~= "main" then
			fail("Publish stable from main.")
		end
		local hasBeta = next(SharedConfig.BetaPlaces) ~= nil
		if hasBeta and not git({ "tag", "--points-at", "HEAD" }):match("shared%-beta%-v%d+") then
			fail("This commit hasn't been published to beta. Run: lune run publish-shared beta")
		end
	end

	print("> lune run check")
	if not process.exec("lune", { "run", "check" }, { stdio = "inherit" }).ok then
		fail("Checks failed; not publishing.")
	end

	local contents = buildModule(channel, commit)
	local body, contentType = multipart({
		{ name = "request", value = serde.encode("json", { assetId = tostring(assetId) }) },
		{ name = "fileContent", value = contents, filename = "Shared.rbxm", contentType = "model/x-rbxm" },
	})

	print(`Uploading to {channel} (asset {assetId})...`)
	local operation = request("PATCH", `{ASSETS_URL}/assets/{assetId}`, body, contentType)
	local response = waitForOperation(operation)
	local moderation = response.moderationResult and response.moderationResult.moderationState
	if moderation and moderation ~= "Approved" then
		print(`Note: moderation state is "{moderation}".`)
	end

	local version = latestVersion(assetId)
	local tag = `shared-{channel}-v{version}`
	git({ "tag", tag, commit })
	print(`Published {channel} v{version} ({commit:sub(1, 8)}), tagged {tag}. Push tags with: git push --tags`)
	print("New servers load it; running servers keep their version until they restart.")
end

local function versions(channel: string)
	local assetId = assetIdFor(channel)
	local result = request("GET", `{ASSETS_URL}/assets/{assetId}/versions?maxPageSize=10`)
	for _, entry in result.assetVersions or {} do
		local version = entry.path:match("versions/(%d+)$")
		print(`v{version}  {entry.createTime or ""}`)
	end
end

local function rollback(channel: string, version: string?)
	local versionNumber = tonumber(version)
	if not versionNumber then
		usage()
	end
	local assetId = assetIdFor(channel)
	local body, contentType = multipart({
		{ name = "assetVersion", value = `assets/{assetId}/versions/{versionNumber}` },
	})
	request("POST", `{ASSETS_URL}/assets/{assetId}/versions:rollback`, body, contentType)
	print(`{channel} is back on the contents of v{versionNumber}. New servers load it.`)
	print("Running servers keep their version; shut them down from the Creator Dashboard if needed.")
end

local function create(channel: string, args: { string })
	if (SharedConfig.Assets :: { [string]: number })[channel] ~= 0 then
		fail(`{channel} already has an asset in {CONFIG_PATH}.`)
	end
	local creator: { [string]: string } = {}
	for i, arg in args do
		if arg == "--group" and args[i + 1] then
			creator.groupId = args[i + 1]
		elseif arg == "--user" and args[i + 1] then
			creator.userId = args[i + 1]
		end
	end
	if not next(creator) then
		fail("Pass --group <id> or --user <id>: whoever owns the experience must own the asset.")
	end

	local contents = buildModule(channel, git({ "rev-parse", "HEAD" }))
	local body, contentType = multipart({
		{
			name = "request",
			value = serde.encode("json", {
				assetType = "Model",
				displayName = `Frontier Shared ({channel})`,
				description = "Shared code loaded by every Frontier place. Published by lune run publish-shared.",
				creationContext = { creator = creator },
			}),
		},
		{ name = "fileContent", value = contents, filename = "Shared.rbxm", contentType = "model/x-rbxm" },
	})

	print(`Creating the {channel} asset...`)
	local response = waitForOperation(request("POST", `{ASSETS_URL}/assets`, body, contentType))
	local assetId = response.assetId
	local config = fs.readFile(CONFIG_PATH)
	local updated, count = config:gsub(`(\n%s*{channel} = )0,`, `%1{assetId},`, 1)
	if count == 1 then
		fs.writeFile(CONFIG_PATH, updated)
		print(`Created asset {assetId} and saved it in {CONFIG_PATH}. Commit that file.`)
	else
		print(`Created asset {assetId}. Set Assets.{channel} = {assetId} in {CONFIG_PATH}.`)
	end
end

local function login()
	if not hasSecretTool() then
		fail("secret-tool isn't installed. Install it with: sudo apt install libsecret-tools")
	end
	print("Paste your Open Cloud API key and press Enter (it won't be shown):")
	-- Lune doesn't pass the terminal's input through to child processes, so
	-- secret-tool reads (with echo off) from /dev/tty directly.
	local storeCommand = `secret-tool store --label "Frontier Roblox Open Cloud API key" {table.concat(
		KEYRING_ATTRIBUTES,
		" "
	)} < /dev/tty`
	if not process.exec("sh", { "-c", storeCommand }, { stdio = "inherit" }).ok then
		fail("Saving the key failed.")
	end

	-- secret-tool happily stores an empty value (e.g. Enter with nothing pasted).
	local lookupArgs = { "lookup" }
	table.move(KEYRING_ATTRIBUTES, 1, #KEYRING_ATTRIBUTES, 2, lookupArgs)
	local stored = process.exec("secret-tool", lookupArgs)
	if not stored.ok or stored.stdout:gsub("%s+", "") == "" then
		local clearArgs = { "clear" }
		table.move(KEYRING_ATTRIBUTES, 1, #KEYRING_ATTRIBUTES, 2, clearArgs)
		process.exec("secret-tool", clearArgs)
		fail("No key was entered. Run login again and paste the key.")
	end
	if stored.stdout:gsub("%s+$", ""):find("[%c ]") then
		local clearArgs = { "clear" }
		table.move(KEYRING_ATTRIBUTES, 1, #KEYRING_ATTRIBUTES, 2, clearArgs)
		process.exec("secret-tool", clearArgs)
		fail(
			"The key has stray characters in it. Run login again and paste once with Ctrl+Shift+V (Ctrl+V doesn't paste in a terminal)."
		)
	end
	print("Saved in your system keyring. To replace it, run login again.")
end

local command = process.args[1]
if command == "login" then
	login()
elseif command == "beta" or command == "stable" then
	publish(command)
elseif command == "versions" then
	versions(checkChannel(process.args[2]))
elseif command == "rollback" then
	rollback(checkChannel(process.args[2]), process.args[3])
elseif command == "create" then
	create(checkChannel(process.args[2]), { table.unpack(process.args, 3) })
else
	usage()
end
