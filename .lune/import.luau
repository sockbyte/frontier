--[[
	Imports scripts from a Roblox place file (.rbxl / .rbxlx) into this repo,
	using a place's Rojo project file to decide where every instance goes.

	Usage:
		lune run import <place file> [place name] [--force]

	Example:
		lune run import "~/Documents/lithmere scripting blank copy.rbxl" main

	How it works:
		Walks places/<place name>.project.json. For every node with a `$path`, the
		matching instance in the place file is written to that path (the existing
		contents of that path are replaced). Wally folders (Packages, ServerPackages,
		DevPackages) are skipped - those come from `wally install`.

		Nodes with `$ignoreUnknownInstances: true` (e.g. ReplicatedStorage) only
		import children that contain code, so asset folders stay in Studio.

	Because it overwrites files, it refuses to run if `src/` has uncommitted
	changes unless you pass --force.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local WALLY_DIRS = { Packages = true, ServerPackages = true, DevPackages = true }
local INVALID_NAME_CHARS = '[<>:"/\\|%?%*%c]'

local args = {}
local force = false
for _, arg in process.args do
	if arg == "--force" then
		force = true
	else
		table.insert(args, arg)
	end
end

local placeFile = args[1]
local placeName = args[2] or "main"
if not placeFile then
	print("Usage: lune run import <place file> [place name] [--force]")
	process.exit(1)
end
placeFile = placeFile:gsub("^~", process.env.HOME or "~")

local projectPath = `places/{placeName}.project.json`
if not fs.isFile(projectPath) then
	print(`No project file at {projectPath}. Create it first with: lune run new-place {placeName}`)
	process.exit(1)
end

if not force then
	local status = process.exec("git", { "status", "--porcelain", "--", "src" })
	if status.ok and status.stdout ~= "" then
		print("src/ has uncommitted changes, which this import would overwrite:\n" .. status.stdout)
		print("Commit or stash them first, or re-run with --force.")
		process.exit(1)
	end
end

local warnings: { string } = {}
local function warnf(message: string)
	table.insert(warnings, message)
end

-- Paths ----------------------------------------------------------------------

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

local function dirname(path: string): string
	return path:match("^(.*)/[^/]*$") or "."
end

local function basename(path: string): string
	return path:match("([^/]+)$") or path
end

local function safeFileName(inst: Instance): string
	local name = inst.Name
	local safe = name:gsub(INVALID_NAME_CHARS, "_")
	if safe ~= name then
		warnf(`Renamed "{inst:GetFullName()}" to "{safe}" on disk (invalid filename characters)`)
	end
	if
		safe == ""
		or safe:lower():match("^init[%.]?")
		or safe:match("%.server$")
		or safe:match("%.client$")
		or safe:match("%.meta$")
	then
		warnf(`"{inst:GetFullName()}" has a name Rojo treats specially; check it after import`)
	end
	return safe
end

-- Instance helpers -----------------------------------------------------------

local function containsCode(inst: Instance): boolean
	return inst:IsA("LuaSourceContainer") or inst:FindFirstChildWhichIsA("LuaSourceContainer", true) ~= nil
end

local function scriptSuffix(inst: Instance): string
	if inst.ClassName == "Script" then
		return ".server.luau"
	elseif inst.ClassName == "LocalScript" then
		return ".client.luau"
	end
	return ".luau"
end

local function scriptSource(inst: any): string
	return (inst.Source :: string):gsub("\r\n", "\n")
end

local function attributeValue(inst: Instance, key: string, value: any): any
	local kind = typeof(value)
	if kind == "string" or kind == "number" or kind == "boolean" then
		return value
	elseif kind == "Vector3" then
		return { Vector3 = { value.X, value.Y, value.Z } }
	elseif kind == "Vector2" then
		return { Vector2 = { value.X, value.Y } }
	elseif kind == "Color3" then
		return { Color3 = { value.R, value.G, value.B } }
	elseif kind == "UDim" then
		return { UDim = { value.Scale, value.Offset } }
	elseif kind == "UDim2" then
		return { UDim2 = { { value.X.Scale, value.X.Offset }, { value.Y.Scale, value.Y.Offset } } }
	end
	warnf(`Skipped attribute "{key}" ({kind}) on {inst:GetFullName()}; add it to the .meta.json by hand`)
	return nil
end

-- Builds the contents of a Rojo .meta.json for an instance, or nil if it needs none.
local function buildMeta(inst: any, includeClassName: boolean): { [string]: any }?
	local meta: { [string]: any } = {}
	local properties: { [string]: any } = {}

	if includeClassName then
		meta.className = inst.ClassName
	end

	if inst:IsA("BaseScript") then
		if inst.Disabled then
			properties.Disabled = true
		end
		if inst.ClassName == "Script" and inst.RunContext.Name ~= "Legacy" then
			properties.RunContext = inst.RunContext.Name
		end
	end

	local attributes = {}
	for key, value in inst:GetAttributes() do
		attributes[key] = attributeValue(inst, key, value)
	end

	local tags = inst:GetTags()
	if #tags > 0 then
		properties.Tags = tags
	end

	if next(properties) then
		meta.properties = properties
	end
	if next(attributes) then
		meta.attributes = attributes
	end

	return if next(meta) then meta else nil
end

local function writeMeta(path: string, meta: { [string]: any }?)
	if meta then
		fs.writeFile(path, serde.encode("json", meta, true) .. "\n")
	end
end

-- Exporting ------------------------------------------------------------------

local stats = { scripts = 0, folders = 0, models = 0 }

local exportChildren

-- Writes `inst` as a directory at `dir` (init file + children).
local function exportDirectory(
	inst: Instance,
	dir: string,
	excluded: { [string]: boolean }?,
	codeOnly: boolean?,
	isRoot: boolean?
)
	fs.writeDir(dir)

	if inst:IsA("LuaSourceContainer") then
		stats.scripts += 1
		fs.writeFile(`{dir}/init{scriptSuffix(inst)}`, scriptSource(inst))
		writeMeta(`{dir}/init.meta.json`, buildMeta(inst, false))
	elseif inst.ClassName == "Folder" then
		stats.folders += 1
		writeMeta(`{dir}/init.meta.json`, buildMeta(inst, false))
	elseif not isRoot then
		-- Non-folder container that holds code (e.g. a Model with scripts inside).
		writeMeta(`{dir}/init.meta.json`, buildMeta(inst, true))
		warnf(
			`{inst:GetFullName()} ({inst.ClassName}) holds scripts, so it was imported as a directory; its properties were not kept`
		)
	end

	local wrote = exportChildren(inst, dir, excluded, codeOnly)
	if not wrote and not inst:IsA("LuaSourceContainer") then
		fs.writeFile(`{dir}/.gitkeep`, "")
	end
end

local function exportChild(inst: Instance, dir: string)
	local name = safeFileName(inst)

	if inst:IsA("LuaSourceContainer") and #inst:GetChildren() == 0 then
		stats.scripts += 1
		fs.writeFile(`{dir}/{name}{scriptSuffix(inst)}`, scriptSource(inst))
		writeMeta(`{dir}/{name}.meta.json`, buildMeta(inst, false))
	elseif inst:IsA("LuaSourceContainer") or inst.ClassName == "Folder" or containsCode(inst) then
		exportDirectory(inst, `{dir}/{name}`)
	else
		stats.models += 1
		fs.writeFile(`{dir}/{name}.rbxm`, roblox.serializeModel({ inst:Clone() }))
	end
end

function exportChildren(inst: Instance, dir: string, excluded: { [string]: boolean }?, codeOnly: boolean?): boolean
	local seen = {}
	local wrote = false
	for _, child in inst:GetChildren() do
		if excluded and excluded[child.Name] then
			continue
		end
		if codeOnly and not containsCode(child) then
			continue
		end
		local key = child.Name:lower()
		if seen[key] then
			warnf(`Skipped duplicate sibling name "{child:GetFullName()}" (Rojo needs unique names per folder)`)
			continue
		end
		seen[key] = true
		exportChild(child, dir)
		wrote = true
	end
	return wrote
end

local function clearPath(path: string)
	if fs.isDir(path) then
		fs.removeDir(path)
	elseif fs.isFile(path) then
		fs.removeFile(path)
	end
	-- Also clear a sibling meta file for single-file scripts.
	local metaPath = path:gsub("%.server%.luau$", ""):gsub("%.client%.luau$", ""):gsub("%.luau$", "") .. ".meta.json"
	if metaPath ~= path .. ".meta.json" and fs.isFile(metaPath) then
		fs.removeFile(metaPath)
	end
end

-- Writes `inst` exactly at `path` (a script file or a directory).
local function exportAt(inst: Instance, path: string, excluded: { [string]: boolean }, codeOnly: boolean)
	clearPath(path)
	if path:match("%.luau?$") then
		if not inst:IsA("LuaSourceContainer") then
			warnf(`{path} expects a script but {inst:GetFullName()} is a {inst.ClassName}; skipped`)
			return
		end
		if #inst:GetChildren() > 0 then
			warnf(
				`{inst:GetFullName()} has children but is mapped to the single file {path}; children were dropped. Map it to a directory instead.`
			)
		end
		stats.scripts += 1
		fs.writeDir(dirname(path))
		fs.writeFile(path, scriptSource(inst))
		local metaPath = path:gsub("%.server%.luau$", ""):gsub("%.client%.luau$", ""):gsub("%.luau$", "")
			.. ".meta.json"
		writeMeta(metaPath, buildMeta(inst, false))
	else
		exportDirectory(inst, path, excluded, codeOnly, true)
	end
end

-- Project walking ------------------------------------------------------------

local projectDir = dirname(projectPath)
local project = serde.decode("json", fs.readFile(projectPath))

print(`Reading {placeFile}...`)
local game = roblox.deserializePlace(fs.readFile(placeFile))

local function findChild(parent: Instance, name: string): Instance?
	if parent.ClassName == "DataModel" then
		local ok, service = pcall(function()
			return (parent :: any):GetService(name)
		end)
		if ok and service then
			return service
		end
	end
	return parent:FindFirstChild(name)
end

local function walk(node: { [string]: any }, inst: Instance?, instPath: string)
	local children = {}
	for key, child in node do
		if key:sub(1, 1) ~= "$" then
			children[key] = child
		end
	end

	local relPath = node["$path"]
	if relPath then
		local path = normalizePath(`{projectDir}/{relPath}`)
		if path:match("%.project%.json$") then
			warnf(`{instPath} points at nested project {path}; import it separately`)
		elseif WALLY_DIRS[basename(path)] then
			-- Managed by Wally.
		elseif not inst then
			warnf(`{instPath} is in the project but not in the place file; left {path} untouched`)
		else
			local excluded = {}
			for name in children do
				excluded[name] = true
			end
			exportAt(inst, path, excluded, node["$ignoreUnknownInstances"] == true)
			print(`  {instPath} -> {path}`)
		end
	end

	for name, child in children do
		walk(child, if inst then findChild(inst, name) else nil, `{instPath}.{name}`)
	end
end

print(`Importing into the "{placeName}" place layout:`)
walk(project.tree, game, "game")

print(`\nImported {stats.scripts} scripts, {stats.folders} folders, {stats.models} non-code models.`)
if #warnings > 0 then
	print(`\n{#warnings} warning(s):`)
	for _, message in warnings do
		print("  - " .. message)
	end
end
