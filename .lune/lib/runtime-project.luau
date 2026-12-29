--[[
	Generates a Rojo project of a place laid out the way it is
	at runtime, after SharedLoader has copied the shared module's folders into
	ReplicatedStorage / ServerScriptService / ServerStorage.

	Place projects keep the shared code under ServerStorage.SharedDev, which is
	not where code requires it from, so luau-lsp (editor and `lune run check`)
	uses these generated projects for its sourcemaps instead.

	Rojo writes sourcemap paths relative to the project file's folder, so the
	editor's project (sourcemap.project.json) sits in the repo root, and the
	ones `lune run check` makes in build/runtime are mapped with --absolute.
]]

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local SHARED_PROJECT = "shared.project.json"

local function normalizePath(path: string): string
	local parts = {}
	for part in path:gmatch("[^/]+") do
		if part == ".." and #parts > 0 and parts[#parts] ~= ".." then
			table.remove(parts)
		elseif part ~= "." then
			table.insert(parts, part)
		end
	end
	return table.concat(parts, "/")
end

-- Deep-copies a project node, rewriting every $path from `fromDir` (relative to
-- the repo root) so it resolves from a folder `toRoot` levels below the root.
local function rebase(node: { [string]: any }, fromDir: string, toRoot: string): { [string]: any }
	local copy = {}
	for key, value in node do
		if key == "$path" then
			copy[key] = toRoot .. normalizePath(`{fromDir}/{value}`)
		elseif type(value) == "table" and key:sub(1, 1) ~= "$" then
			copy[key] = rebase(value, fromDir, toRoot)
		else
			copy[key] = value
		end
	end
	return copy
end

local function readProject(path: string): { [string]: any }
	return serde.decode("json", fs.readFile(path))
end

local RuntimeProject = {}

-- Writes the runtime project of `place` to `outputPath` (relative to the repo root).
function RuntimeProject.write(place: string, outputPath: string): ()
	local outputDir = outputPath:match("^(.*)/[^/]*$")
	local toRoot = ""
	if outputDir then
		fs.writeDir(outputDir)
		toRoot = string.rep("../", #outputDir:split("/"))
	end

	local placeProject = readProject(`places/{place}.project.json`)
	local sharedProject = readProject(SHARED_PROJECT)

	local tree = rebase(placeProject.tree, "places", toRoot)
	local sharedTree = rebase(sharedProject.tree, ".", toRoot)

	if tree.ServerStorage then
		tree.ServerStorage.SharedDev = nil
	end

	for serviceName, folder in sharedTree do
		if serviceName:sub(1, 1) == "$" then
			continue
		end
		tree[serviceName] = tree[serviceName] or { ["$ignoreUnknownInstances"] = true }
		for name, child in folder do
			if name:sub(1, 1) ~= "$" then
				tree[serviceName][name] = child
			end
		end
	end

	local output = {
		name = place,
		globIgnorePaths = placeProject.globIgnorePaths,
		tree = tree,
	}

	fs.writeFile(outputPath, serde.encode("json", output, true) .. "\n")
end

-- Every place with a places/<name>.project.json, sorted.
function RuntimeProject.places(): { string }
	local places = {}
	for _, file in fs.readDir("places") do
		local name = file:match("^(.+)%.project%.json$")
		if name then
			table.insert(places, name)
		end
	end
	table.sort(places)
	return places
end

return RuntimeProject
