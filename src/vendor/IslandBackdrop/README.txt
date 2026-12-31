--[[ READ ME: ISLAND BACKDROP

A very cheap stand-in for the next island, for the background of a ship scene. It has the same coast, hills, big rocks,
towns, forests, story structure and horizon islands as the real one, because it's drawn from the same facts. It has no
plants, mushrooms, paths, interiors or water. Nothing in it can be touched or stood on.

WHAT'S IN HERE
  IslandBackdrop      goes in ReplicatedStorage. Builds the model on each player's machine. Config is inside it
  Backdrop            goes in ServerScriptService.PlaceGen.Stages. Writes down the facts about each new island
  BackdropSamples     one island already written down (seed 2037), for trying it without the generator
  BackdropExample     a LocalScript, switched off. Shows how to use it

TRY IT IN AN EMPTY PLACE
  Put IslandBackdrop and BackdropSamples in ReplicatedStorage and BackdropExample in StarterPlayerScripts,
  turn on Enabled on BackdropExample, and press Play.

PUT IT IN THE GAME
  1. IslandBackdrop to ReplicatedStorage, Backdrop to ServerScriptService.PlaceGen.Stages.
  2. In PlaceGen.Modules, add this to the features, above "Surroundings":
         { name = "Backdrop" },
     and this to the stages, right above "Field":
         { name = "Backdrop", on = { "Backdrop" }, reads = { "forms", "links", "structures" } },
  3. On PlaceGen.Switches, add an attribute called Backdrop and tick it. Untick it to turn all of this off.

USE IT (in a LocalScript)
  local IslandBackdrop = require(game.ReplicatedStorage.IslandBackdrop)
  local data = IslandBackdrop.wait()                  -- the server has it early on, long before the island is done
  local island = IslandBackdrop.build(data)           -- yields while it's made
  island:PivotTo(CFrame.new(0, SEA_HEIGHT, -2500))    -- the pivot is the middle of the island, at sea level
  island.Parent = workspace
  ...
  island:Destroy()                                    -- when the ship arrives

GOOD TO KNOW
  - If the server still holds the facts of the last island, wait() gives those at once. Use IslandBackdrop.changed(call)
    to hear about the next one, or IslandBackdrop.clear() on the server when a voyage starts.
  - The game's own "Making an island" screen covers everything while it loads. The ship scene has to go in its place.
  - The generator makes the real island in the middle of the map, so keep the ship scene well away from it.
  - Published games need "Allow Mesh / Image APIs" on in Game Settings, Security. The real island needs it too.

CHANGE IT (IslandBackdrop.Config)
  STEP is how coarse the land is. TREE_STYLE is Tris, Cubes or Planes. ROCKS, TREES, TOWNS, STRUCTURES and
  FAR_ISLANDS switch each part on or off. build(data, { TREES = false }) changes it for one island only.
]]
return nil