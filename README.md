# Frontier

## Layout

```
places/<place>.project.json   one Rojo project per place
default.project.json          points at places/main.project.json
shared.project.json           the shared module (src/shared + src/server + src/packages),
                              synced into each place's ServerStorage.SharedDev in Studio
                              and published once for live servers (lune run publish-shared)

src/
  bootstrap/   SharedLoader: copies the shared module into place when a server starts
  packages/    vendored/custom packages, mounted into ReplicatedStorage.Packages
               next to the Wally ones (Core, Net, ConfigurableComponent, t)
  vendor/      another dev's code, not checked or formatted. Never edit it, only replace it.
    IslandBackdrop/            used through places/Voyage/ReplicatedStorage/Backdrop.luau
  shared/      ReplicatedStorage.*         shared by every place
  server/      ServerScriptService.*       shared by every place
  places/
    <place>/
      ReplicatedStorage/       place-only children of ReplicatedStorage
      ServerScriptService/     place-only server code (ServerRuntime lives here)
      ServerStorage/           place-only ServerStorage code
      StarterPlayerScripts/    place-only client code (ClientRuntime lives here)

wally.toml     Wally packages -> Packages/ (shared) and ServerPackages/ (server)
```

```bash
lune run serve-all                        # every place, each on its own port
lune run serve-all main Voyage            # only some places
```

Models that code uses are in `ReplicatedStorage.Assets` in Studio, which every place needs a copy of.
Like maps and lighting, they stay in the Studio/published place.

Shared code ships to every place without republishing them; see
[Releasing shared code](docs/GUIDE.md#7-testing-and-releasing).

Docs: [guide](docs/GUIDE.md) (read once) and [cheat sheet](docs/CHEATSHEET.md) (day to day).
