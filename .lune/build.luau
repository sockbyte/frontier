--[[
	Builds one or more places to build/<place>.rbxl.

	Usage:
		lune run build            -- builds every places/*.project.json
		lune run build main lobby -- builds only the named places

	The output contains only what Rojo manages (code + packages), not the map,
	so it's for testing and CI, not for publishing over a place that has a map.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local places = table.clone(process.args)
if #places == 0 then
	for _, file in fs.readDir("places") do
		local name = file:match("^(.+)%.project%.json$")
		if name then
			table.insert(places, name)
		end
	end
	table.sort(places)
end

fs.writeDir("build")

local failed = false
for _, place in places do
	local project = `places/{place}.project.json`
	if not fs.isFile(project) then
		print(`No project file for "{place}" ({project})`)
		failed = true
		continue
	end
	local result = process.exec("rojo", { "build", project, "--output", `build/{place}.rbxl` }, { stdio = "inherit" })
	failed = failed or not result.ok
end

process.exit(if failed then 1 else 0)
