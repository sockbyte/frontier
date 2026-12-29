# Lithmere Workflow Guide

A quick start for working on Lithmere with Rojo. Read this once top to bottom,
then use the [cheat sheet](CHEATSHEET.md) for day-to-day commands.

---

## 1. The big idea

**Code lives in this folder. Everything else lives in Studio.**

| Lives in the repo (edit in VS Code) | Lives in the place (edit in Studio) |
| --- | --- |
| Scripts and ModuleScripts | The map, Workspace, terrain |
| Wally packages | Lighting, sounds, UI built in Studio |
| | Asset folders like `ReplicatedStorage.SharedAssets` |

**Rojo** is the bridge. While `rojo serve` is running and Studio is connected,
every time you save a file in VS Code it appears in Studio instantly.

> ⚠️ **Don't edit synced scripts inside Studio.** Rojo syncs one way, from files
> to Studio, so edits made in Studio get overwritten. Always edit the file.

### What Rojo will and won't touch

This project is set up to be **scripting-only**, so builders and modellers can
work in the same place without Rojo getting in their way:

- **Never touched:** Workspace, Lighting, StarterGui, SoundService, Teams,
  Terrain and every other service. They aren't part of the project at all.
- **Shared services** (`ReplicatedStorage`, `ServerScriptService`,
  `ServerStorage`, `StarterPlayer`, `StarterPlayerScripts`): Rojo adds and
  updates the things that come from files and **leaves everything else alone**.
  A modeller can keep a `SharedAssets` folder in ReplicatedStorage, for example.
- **Fully owned by Rojo:** the code folders themselves (`ServerStorage.SharedDev`,
  `ServerScriptService.SharedLoader`, `PlaceServices`, `PlaceControllers`, ...).
  Anything inside them that isn't a file gets removed on Connect. **Don't put
  models or assets inside code folders.**

> **Shared code isn't synced where it runs.** Rojo puts `src/shared`,
> `src/server` and `src/packages` into `ServerStorage.SharedDev`. When a server
> starts, `SharedLoader` copies them into ReplicatedStorage, ServerScriptService
> and ServerStorage. On live servers the loader uses the *published* shared
> module instead, so every place gets shared changes without being republished.
> See [Releasing shared code](#7-testing-and-releasing).

One side effect: if you delete or rename a *top-level* script file (such as
`ServerRuntime`) while Rojo isn't connected, the old copy stays in the place.
Delete it in Studio by hand. Files inside the code folders don't have this
problem.

**Git** saves the history of the code. Since the code is now plain text files,
you can see exactly what changed, undo mistakes, and work with other people.

---

## 2. One-time setup

1. **Install the tools.** From the project folder:
   ```bash
   aftman install
   ```
   This installs everything pinned in `aftman.toml` (Rojo, Wally, Lune, Selene,
   StyLua, luau-lsp).
2. **Install the packages:**
   ```bash
   lune run install
   ```
3. **Install the Rojo plugin in Studio.** Its version must match Rojo's
   (7.7.1). Get it from the Creator Store or Rojo's GitHub releases.
4. **VS Code extensions.** Open the folder in VS Code and accept the
   recommended extensions popup: Rojo, Luau Language Server, StyLua, Selene.
5. **Publishing shared code (only if you'll run `publish-shared`).** Install
   `secret-tool` and save the Open Cloud API key in your system keyring (see
   [Shipping a shared change](#shipping-a-shared-change) for what the key needs):
   ```bash
   sudo apt install libsecret-tools
   ```
   ```bash
   lune run publish-shared login
   ```
   Paste the key once with **Ctrl+Shift+V** (Ctrl+V doesn't paste in a terminal).

> **VS Code installed as a Flatpak?** It can't see `~/.aftman/bin` by default.
> Run this once, then fully restart VS Code:
> `flatpak override --user --env=PATH=/app/bin:/usr/bin:$HOME/.aftman/bin com.visualstudio.code`

---

## 3. The daily loop

1. Open the place(s) in Studio.
2. In a terminal, serve every place at once:
   ```bash
   lune run serve-all
   ```
   Or only some of them: `lune run serve-all main Rift`. Ctrl+C stops them all.
3. In each Studio window, open the **Rojo** plugin, set the port for that place
   (see [the port table](#work-on-several-places-at-once)), and click **Connect**.
4. Edit files in VS Code and save. Changes appear in Studio straight away.
5. Playtest in Studio as normal.
6. When something works, commit it (see [Git basics](#9-git-basics)).

Working in just one place? Serve only that one (`lune run serve-all Rift`).
See [Testing changes](#testing-changes) for how testing, pushing and going live
fit together.

The first time you connect, Rojo shows a list of changes it's about to make.
That's normal: it's making Studio match the files.

---

## 4. Where does my code go?

Shared code ends up in these services at runtime (SharedLoader copies it there
when the server starts), so require it from those paths as usual:

```
src/
  bootstrap/       SharedLoader + SharedConfig, synced into every place (rarely changes)
  shared/          → ReplicatedStorage      (every place)
    Components/      client components
    Controllers/     client controllers (Core modules)
    LocalScripts/
    Modules/         shared utility modules
    Network/         packet/remote definitions
  server/          → ServerScriptService    (every place)
    Components/      server components
    Modules/
    Scripts/
    Services/        server services (Core modules)
  packages/        → ReplicatedStorage.Packages  (our own libraries: Core, Net, Packet, ...)
  places/
    <place>/       code for ONE place only
      ServerScriptService/
        ServerRuntime.server.luau    starts the server for this place
        PlaceServices/               services for this place only
      StarterPlayerScripts/
        ClientRuntime.client.luau    starts the client for this place
        PlaceControllers/            controllers for this place only
      ReplicatedStorage/             other place-only shared stuff
      ServerStorage/                 place-only ServerStorage code
```

**Rule of thumb:** if every place needs it, put it in `src/shared` or
`src/server`. If only one place needs it, put it in `src/places/<place>/`.

Place code (`src/places/`) is type-checked in strict mode, so a shared change
that breaks a place is caught by `lune run check`. The check also fails on
unformatted code (run `stylua src .lune`, or let VS Code format on save), on
Selene errors, and on any type error. Add `--!strict` to new shared
files too.

### File names decide the script type

| File name | Becomes |
| --- | --- |
| `Foo.luau` | ModuleScript |
| `Foo.server.luau` | Script |
| `Foo.client.luau` | LocalScript |
| `Foo/init.luau` + other files in `Foo/` | ModuleScript `Foo` with child modules |
| a folder | Folder |
| `Foo.meta.json` | extra properties for `Foo` (e.g. `"Disabled": true`) |

---

## 5. Recipes

### Add a controller for one place only

Say the **main** place needs an `InventoryController`. Create
`src/places/main/StarterPlayerScripts/PlaceControllers/InventoryController.luau`:

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local InventoryController = {}

-- Runs first, for every module, before any Start. Set things up here.
function InventoryController:Init(): ()
end

-- Runs after every module has finished Init. Safe to use other modules here.
function InventoryController:Start(): ()
	print("Inventory ready for", Players.LocalPlayer.Name)
end

return InventoryController
```

Save it, and that's all. The place's `ClientRuntime` loads everything in
`PlaceControllers` automatically.

### Add a controller for every place

Same file, but put it in `src/shared/Controllers/` instead.

### Add a server service

- Every place: `src/server/Services/MyService.luau`
- One place: `src/places/<place>/ServerScriptService/PlaceServices/MyService.luau`

Same `Init` / `Start` shape as the controller above. Other services can
`require` it, and it's picked up automatically.

> Module names must be unique across shared and place folders: Core refuses to
> load two modules with the same name.

### Add a networked event

Add a file to `src/shared/Network/`, copying `SessionNetworking.luau` as a
starting point.

---

## 6. Places and subplaces

Each place in the experience gets:

- a project file: `places/<name>.project.json`
- a code folder: `src/places/<name>/`

Shared code reaches every place automatically: in Studio through Rojo, and on
live servers through the published shared module (see the next section).

### Create a new place

1. **Make the place on Roblox.** In Studio, open the main game, go to
   **Asset Manager → Places → Add New Place**, and give it a name. Open it.
2. **Create its code folder:**
   ```bash
   lune run new-place lobby
   ```
   This creates `places/lobby.project.json` and `src/places/lobby/`. It starts
   with a copy of main's runtime scripts, so it boots the same framework.
3. **Give it a port:** add it to `PORTS` in `.lune/serve-all.luau` (next free
   number), then serve it:
   ```bash
   lune run serve-all lobby
   ```
   Connect from the Rojo plugin in the lobby place's Studio window.
4. **Add its place ID** to `src/shared/Modules/PlaceIds.luau`.
5. Build the map in Studio, and write lobby-only code in `src/places/lobby/`.

Edit `src/places/lobby/ServerScriptService/ServerRuntime.server.luau` if the
lobby shouldn't load some shared services.

### Work on several places at once

`lune run serve-all` serves every place, each on its own fixed port. Set that
port in each place's Rojo plugin before clicking Connect:

| Place | Port |
| --- | --- |
| main (Project Abyssal) | 34872 (Rojo's default) |
| Dev_Place | 34873 |
| Test_Place_1 | 34874 |
| World | 34875 |
| Rift | 34876 |
| Fracture | 34877 |
| Transit | 34878 |

The ports live in `PORTS` in `.lune/serve-all.luau`. A place missing from it
still gets served, on a port after these, with a note to add it.

### Moving between places

Use `TeleportService` with the target place's **place ID**, found in Asset
Manager → Places → right-click → Copy ID. Keep the IDs in one shared module
(e.g. `src/shared/Modules/PlaceIds.luau`) so every place uses the same values.

### Import scripts from an existing place file

If a place already has scripts written in Studio, pull them into the repo
(commit first, because this overwrites the place's folders):

```bash
lune run import ~/Downloads/lobby.rbxl lobby
```

This imports the place's own code into `src/places/<name>/`. Shared code isn't
imported (it lives in `src/shared` / `src/server`, synced into
`ServerStorage.SharedDev`), so move any scripts that every place needs there by hand.

---

## 7. Testing and releasing

`src/shared`, `src/server` and `src/packages` are published once, as a model
asset, and every place loads it when a server starts. **You never open the
places to ship a shared change.** Place-only code (`src/places/<name>/`) is
still published with that place from Studio, as before.

There are two channels:

| Channel | Loaded by |
| --- | --- |
| `beta` | `Dev_Place` only |
| `stable` | every other place |

The asset IDs and the beta place list live in
`src/bootstrap/SharedLoader/SharedConfig.luau`.

### Testing changes

**You don't need to push anything to test.** Rojo syncs your files into Studio
as you save, and a playtest runs exactly what's on disk, shared code included.

1. Serve the place you're working in (`lune run serve-all <place>`) and connect.
2. Edit, save, playtest. For multiplayer, use **Test → Clients and Servers**
   with 2+ players: a local server with several clients.
3. Commit when it works. Push whenever you like.

**Pushing to `main` is safe, even half-finished work.** A push only backs the
code up and runs the GitHub check. Nothing reaches players until you publish:

- **Shared code** only goes live through `publish-shared`, and stable refuses
  any commit that wasn't on beta first.
- **Place code** only goes live when you publish that place from Studio.

**When it's ready for a live server:**

| Change | How it goes live |
| --- | --- |
| Shared code | `publish-shared beta`, test in `Dev_Place`, then `publish-shared stable` |
| Place-only code | Publish that place from Studio. It's live for players straight away |

Place-only code has no beta step (it only exists in that one place), so the
Studio playtest is the test: make it a thorough one, with a multi-client test.

### Shipping a shared change

1. Edit, `lune run serve-all` (or just the places you need), and playtest in
   Studio. Studio always uses your local files.
2. Check, commit and push. Every push runs `lune run check` on GitHub too
   (builds every place and type-checks each one against the new shared code).
   ```bash
   lune run check
   ```
3. Publish to beta, then test on a live `Dev_Place` server:
   ```bash
   lune run publish-shared beta
   ```
   `Dev_Place` is a subplace, so you can't join it from the website. Join the
   game, press F9, switch to **Server**, and teleport yourself from the
   command line at the bottom:
   ```lua
   game:GetService("TeleportService"):TeleportAsync(93801053180686, { game.Players.YourName })
   ```
   In `Dev_Place`'s server log, look for
   `[SharedLoader] Loaded shared code: beta <commit>`.
4. Publish the same commit to everyone (only from `main`, and only a commit
   that already went to beta):
   ```bash
   lune run publish-shared stable
   ```
5. Push the release tags it created: `git push --tags`.

New servers pick it up straight away. Servers that are already running keep the
old version until they shut down.

The publish commands need an Open Cloud API key with the **assets** API
(Read + Write), made by whoever owns the experience. Save it once in your
system keyring (KWallet / GNOME Keyring):

```bash
sudo apt install libsecret-tools   # once, provides secret-tool
lune run publish-shared login      # paste the key; it's stored encrypted
```

The `ROBLOX_API_KEY` environment variable also works and takes priority (for CI).

### When to commit

**Commit small and often, every time something works**, not only when you're
ready for stable. Commits are just save points in the repo; nothing goes live
until you run `publish-shared`. So:

- **Commit** whenever a step works in a Studio playtest (and push, so GitHub
  runs the check and you have a backup).
- **Publish beta** when you want to see a batch of commits on a live server.
  Publishing needs everything committed, which is why small commits help.
- **Publish stable** when beta looks good. It ships the commit you tested on
  beta; if you've committed anything since, publish beta again first.

### Branches

Working alone, committing straight to `main` is fine. Use a branch when:

- it's an experiment you might throw away,
- it's a long change and you want `main` to stay known-good,
- someone else is working in the repo at the same time.

```bash
git switch -c my-change            # start a branch; commit as normal
git switch main                    # go back to main
git merge --ff-only my-change      # bring the finished branch into main
```

You can `publish-shared beta` from a branch. Stable only publishes from `main`,
so merge first, then publish stable.

### Don't break the places

Shared code goes live everywhere at once, but place code only changes when that
place is republished. So a shared change must keep working with the place code
that's live right now:

1. **Add** the new function/behaviour, keeping the old one working.
2. **Switch** places over to it, republishing them when convenient.
3. **Remove** the old one later. `lune run check` tells you if any place still uses it.

`lune run check` catches removed modules and functions, and wrong arguments, in
any place. It doesn't catch behaviour changes; that's what beta is for.

**Player data** is the riskiest part: code can be rolled back, data written by a
bug can't. Only add fields to saved data; never rename or remove one without
migration code, and test data changes in `Dev_Place` first.

### Something broke: roll back

```bash
lune run publish-shared versions stable     # list recent versions
lune run publish-shared rollback stable 41  # make v41's contents the latest again
```

New servers get the rolled-back version. To get rid of the broken version on
running servers, shut them down from the Creator Dashboard.

### Testing a published channel in Studio

Add a string attribute `SharedChannel` to **Workspace** with the value `beta` or
`stable`, then playtest: the loader uses the published module instead of your
files. Remove the attribute afterwards. It's ignored on live servers.

### What's running?

Every server prints `[SharedLoader] Loaded shared code: <channel> <commit> (<date>)`
at startup, and sets the `SharedChannel` / `SharedVersion` attributes on
ReplicatedStorage.

### Changing the loader

`src/bootstrap/` is the one piece of shared code that lives inside each place,
so changing it (including `SharedConfig`) only takes effect once every place is
republished. Keep it rare.

---

## 8. Packages (Wally)

Third-party libraries come from [Wally](https://wally.run).

**Add a package:**

1. Find it on wally.run and copy its line, e.g. `Trove = "sleitnick/trove@1.8.0"`.
2. Paste it into `wally.toml`:
   - under `[dependencies]` for code both server and client use
     (goes to `ReplicatedStorage.Packages`)
   - under `[server-dependencies]` for server-only code
     (goes to `ServerStorage.Packages`)
3. Run:
   ```bash
   lune run install
   ```
4. Use it:
   ```lua
   local Trove = require(ReplicatedStorage.Packages.Trove)
   ```

The `Packages/` and `ServerPackages/` folders are generated and not committed.
After cloning or pulling, run `lune run install` again.

Our own libraries (Core, Net, Packet, ...) live in `src/packages/` and are
committed like normal code.

---

## 9. Git basics

| Command | What it does |
| --- | --- |
| `git status` | See what you've changed |
| `git diff` | See the exact changed lines |
| `git add -A` | Stage everything for a commit |
| `git commit -m "Add inventory controller"` | Save a snapshot |
| `git log --oneline` | See history |
| `git restore <file>` | Throw away uncommitted changes to a file |

Commit small and often, each time something works. See
[When to commit](#when-to-commit) for how commits relate to publishing.

---

## 10. Troubleshooting

| Problem | Fix |
| --- | --- |
| VS Code says "Rojo not found" | VS Code can't see `~/.aftman/bin`. Flatpak: see [setup](#2-one-time-setup). Otherwise restart VS Code from a terminal. |
| Plugin says version mismatch | Update the Studio plugin to match `rojo --version`. |
| Rojo wants to delete something on connect | It's inside a code folder but not in the files. If it's code, copy it into `src/`. If it's an asset, move it out of the code folder (e.g. into `SharedAssets`). |
| An old script still runs after I deleted/renamed its file | A top-level script was removed while Rojo wasn't connected. Delete it in Studio. |
| `require` can't find a package | Run `lune run install`. |
| Red squiggles on package types | Run `lune run install` (regenerates `sourcemap.json`) and reload VS Code. |
| "Module X already added" in output | Two modules share a name across shared and place folders. Rename one. |
| A script I edited in Studio got reverted | Expected: edit the file in VS Code instead. |
| `ServerStorage.SharedDev is missing` when playtesting | Connect Rojo, so the shared code is synced. |
| `No shared module asset set for channel ...` | `SharedConfig.luau` has no asset ID for that channel yet (see [Releasing shared code](#7-testing-and-releasing)). |
| `lune run check` reports type errors | Something broke (often a shared change some place still relies on). Fix it, or keep the old API until places are switched over. |
| `lune run check` fails on `stylua` | Run `stylua src .lune` to format, then commit. |
| A place has old `Network`/`Services`/... folders from before SharedLoader | Harmless (the loader replaces them on start), but delete them in Studio to keep things tidy. |
