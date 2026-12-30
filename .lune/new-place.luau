--[[
	Scaffolds a new place (e.g. a subplace of the experience).

	Usage:
		lune run new-place <name> [--from <place>]

	Creates places/<name>.project.json from the --from place's project (default:
	main), so it mounts the same shared code and packages, plus its own
	src/places/<name>/ folders for place-specific code. The --from place's
	ServerScriptService and StarterPlayerScripts folders (its runtime entry
	points) are copied so the new place boots the same way; edit them freely.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local name: string? = nil
local from = "main"
local i = 1
while i <= #process.args do
	local arg = process.args[i]
	if arg == "--from" then
		from = process.args[i + 1]
		i += 1
	else
		name = arg
	end
	i += 1
end

if not name or not from then
	print("Usage: lune run new-place <name> [--from <place>]")
	process.exit(1)
end
assert(name)

if not name:match("^[%w_-]+$") then
	print("Place names may only contain letters, numbers, - and _")
	process.exit(1)
end

local sourceProject = `places/{from}.project.json`
local targetProject = `places/{name}.project.json`
if not fs.isFile(sourceProject) then
	print(`Template place "{from}" not found ({sourceProject})`)
	process.exit(1)
end
if fs.isFile(targetProject) or fs.isDir(`src/places/{name}`) then
	print(`Place "{name}" already exists`)
	process.exit(1)
end

-- Point the copied project at the new place's folders.
local function escapePattern(text: string): string
	return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end
local project = fs.readFile(sourceProject)
project = project:gsub(escapePattern(`src/places/{from}/`), `src/places/{name}/`)
project = project:gsub(`"name": "{escapePattern(from)}"`, `"name": "{name}"`, 1)
project = project:gsub('%s*"servePlaceIds": %b[],', "", 1) -- Only allows the --from place
fs.writeFile(targetProject, project)

local function copyDir(source: string, target: string)
	fs.writeDir(target)
	for _, entry in fs.readDir(source) do
		local sourcePath = `{source}/{entry}`
		if fs.isDir(sourcePath) then
			copyDir(sourcePath, `{target}/{entry}`)
		else
			fs.writeFile(`{target}/{entry}`, fs.readFile(sourcePath))
		end
	end
end

local COPIED = { ServerScriptService = true, StarterPlayerScripts = true }
for _, service in { "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterPlayerScripts" } do
	local source = `src/places/{from}/{service}`
	local target = `src/places/{name}/{service}`
	if COPIED[service] and fs.isDir(source) then
		copyDir(source, target)
	else
		fs.writeDir(target)
		fs.writeFile(`{target}/.gitkeep`, "")
	end
end

print(`Created {targetProject} and src/places/{name}/ (runtime copied from "{from}").`)
print("Next:")
print(`  - give it a port in PORTS in .lune/serve-all.luau, then: lune run serve-all {name}`)
print(`  - add its place ID to src/shared/Modules/PlaceIds.luau, and to {targetProject} as "servePlaceIds": [<id>]`)
