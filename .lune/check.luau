--[[
	Checks that every place still works with the current shared code. Run by CI
	on every push, and by `lune run publish-shared` before uploading.

	Usage:
		lune run check

	Steps:
		1. stylua --check and selene (lint errors fail; warnings are only shown)
		2. rojo build of every place and of the shared module
		3. luau-lsp type check of each place in its runtime layout (shared code
		   + that place's code), so a shared change that breaks any place's code
		   is caught here instead of on live servers. Any type error fails.

	Third-party packages and the unused Archive are skipped.
]]

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")

local RuntimeProject = require("./lib/runtime-project")

-- Roblox API types for luau-lsp. Pinned to the luau-lsp version in aftman.toml.
local DEFINITIONS_URL =
	"https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.70.1/scripts/globalTypes.None.d.luau"
local DEFINITIONS_PATH = "build/globalTypes.None.d.luau"
local IGNORED = { "Packages/**", "ServerPackages/**", "DevPackages/**", "src/packages/**", "**/Archive/**" }

local failures: { string } = {}

local function run(program: string, args: { string }): boolean
	print(`> {program} {table.concat(args, " ")}`)
	return process.exec(program, args, { stdio = "inherit" }).ok
end

local function step(name: string, ok: boolean)
	if not ok then
		table.insert(failures, name)
	end
end

-- 1. Formatting and lint -------------------------------------------------------

step("stylua", run("stylua", { "--check", "src", ".lune" }))
step("selene", run("selene", { "--allow-warnings", "--display-style", "quiet", "src" }))

-- 2. Builds -------------------------------------------------------------------

fs.writeDir("build")
local places = RuntimeProject.places()
for _, place in places do
	step(`build {place}`, run("rojo", { "build", `places/{place}.project.json`, "--output", `build/{place}.rbxl` }))
end
step("build shared module", run("rojo", { "build", "shared.project.json", "--output", "build/Shared.rbxm" }))

-- 3. Type check -----------------------------------------------------------------

if not fs.isFile(DEFINITIONS_PATH) then
	print(`Downloading Roblox type definitions to {DEFINITIONS_PATH}`)
	local response = net.request(DEFINITIONS_URL)
	assert(response.ok, `Couldn't download {DEFINITIONS_URL}: {response.statusCode} {response.statusMessage}`)
	fs.writeFile(DEFINITIONS_PATH, response.body)
end

local cwd = process.cwd:gsub("/$", "") .. "/"

-- Picks the type/syntax errors (with their continuation lines) out of luau-lsp's
-- output, skipping lint warnings, which it prints in the same format.
local function errorBlocks(output: string): { string }
	local blocks = {}
	local current: { string }? = nil
	for line in output:gsub(cwd:gsub("%p", "%%%0"), ""):gmatch("[^\n]+") do
		local kind = line:match("^.-%(%d+,%d+%): (%w+):")
		if kind then
			current = if kind:match("Error$") then { line } else nil
			if current then
				table.insert(blocks, current)
			end
		elseif current and not line:match("^%[") then
			table.insert(current, line)
		end
	end
	local texts = {}
	for _, block in blocks do
		table.insert(texts, table.concat(block, "\n"))
	end
	return texts
end

local reported: { [string]: boolean } = {}
local typeErrors = 0

for _, place in places do
	local projectPath = `build/runtime/{place}.project.json`
	local sourcemapPath = `build/runtime/{place}.sourcemap.json`
	RuntimeProject.write(place, projectPath)
	local sourcemap = process.exec(
		"rojo",
		{ "sourcemap", projectPath, "--absolute", "--include-non-scripts", "--output", sourcemapPath }
	)
	if not sourcemap.ok then
		print(sourcemap.stderr)
		step(`sourcemap {place}`, false)
		continue
	end

	local args = {
		"analyze",
		"--flag:LuauSolverV2=true",
		`--sourcemap={sourcemapPath}`,
		`--definitions=@roblox={DEFINITIONS_PATH}`,
	}
	for _, glob in IGNORED do
		table.insert(args, `--ignore={glob}`)
	end
	for _, dir in { "src/bootstrap", "src/shared", "src/server", `src/places/{place}` } do
		table.insert(args, dir)
	end

	print(`> luau-lsp analyze ({place})`)
	local result = process.exec("luau-lsp", args)
	for _, text in errorBlocks(result.stdout .. "\n" .. result.stderr) do
		typeErrors += 1
		-- Shared code is checked once per place; report each error once.
		if not reported[text] then
			reported[text] = true
			print(`  [{place}] {text}`)
		end
	end
end

step("type check", typeErrors == 0)

if #failures > 0 then
	print(`\nCheck failed: {table.concat(failures, ", ")}`)
	process.exit(1)
end
print("\nAll checks passed.")
