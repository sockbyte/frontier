--[[
	Installs Wally packages and prepares them for luau-lsp.

	Usage:
		lune run install

	Steps:
		1. wally install
		2. rojo sourcemap of the main place's runtime layout (so luau-lsp and
		   wally-package-types can resolve requires; see lib/runtime-project)
		3. wally-package-types, which re-exports each package's types through its
		   link file so `Promise.Promise`, `Janitor.Janitor` etc. work in your code
]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local RuntimeProject = require("./lib/runtime-project")

local function run(program: string, args: { string })
	print(`> {program} {table.concat(args, " ")}`)
	local result = process.exec(program, args, { stdio = "inherit" })
	if not result.ok then
		print(`{program} failed with exit code {result.code}`)
		process.exit(result.code)
	end
end

run("wally", { "install" })
RuntimeProject.write("main", "sourcemap.project.json")
run("rojo", { "sourcemap", "sourcemap.project.json", "--include-non-scripts", "--output", "sourcemap.json" })

for _, dir in { "Packages", "ServerPackages", "DevPackages" } do
	if fs.isDir(dir) then
		run("wally-package-types", { "--sourcemap", "sourcemap.json", `{dir}/` })
	end
end

print("Packages installed.")
