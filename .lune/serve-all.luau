--[[
	Serves several places at once, each on its own fixed port, so one Studio
	window per place can stay connected. Ctrl+C stops them all.

	Usage:
		lune run serve-all              -- every place
		lune run serve-all main Rift    -- only the named places

	In each Studio window, set the Rojo plugin's port to the one printed for
	that place before clicking Connect. Ports are fixed per place (PORTS below),
	so they don't shift when places are added. A place missing from PORTS gets
	a port after the listed ones; add it to PORTS to pin it.
]]

local process = require("@lune/process")

local RuntimeProject = require("./lib/runtime-project")

local PORTS = {
	main = 34872, -- Rojo's default port
	Dev_Place = 34873,
	Test_Place_1 = 34874,
	World = 34875,
	Rift = 34876,
	Fracture = 34877,
	Transit = 34878,
}

local allPlaces = RuntimeProject.places()

local places = if #process.args > 0 then table.clone(process.args) else allPlaces
for _, place in places do
	if not table.find(allPlaces, place) then
		print(`No place "{place}" (expected places/{place}.project.json)`)
		process.exit(1)
	end
end

-- Unlisted places get ports after the highest listed one, in name order.
local nextPort = 0
for _, port in PORTS do
	nextPort = math.max(nextPort, port)
end
local ports: { [string]: number } = table.clone(PORTS)
for _, place in allPlaces do
	if not ports[place] then
		nextPort += 1
		ports[place] = nextPort
		print(`Note: "{place}" isn't in PORTS in .lune/serve-all.luau; using {nextPort} for now.`)
	end
end

table.sort(places, function(a, b)
	return ports[a] < ports[b]
end)

-- Rojo serves one project per process, so run them all from a shell that
-- stops every one of them on Ctrl+C.
local commands = { "trap 'kill 0' INT TERM" }
print("Serving:")
for _, place in places do
	print(`  {place} -> port {ports[place]}`)
	table.insert(commands, `rojo serve 'places/{place}.project.json' --port {ports[place]} &`)
end
table.insert(commands, "wait")
print("Ctrl+C stops all of them.\n")

process.exec("sh", { "-c", table.concat(commands, "\n") }, { stdio = "inherit" })
