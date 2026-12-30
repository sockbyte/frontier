# Frontier Cheat Sheet

Quick reference. For the why and the details, see the [guide](GUIDE.md).

## Commands

```bash
aftman install                               # install/update tools
lune run install                             # install packages + types (after pulling or changing wally.toml)
lune run serve-all                           # sync every place to Studio
lune run serve-all main Voyage               # sync only some places
lune run new-place <name>                    # create a new place
lune run build                               # build all places to build/
lune run check                               # format + lint + build + type-check every place (CI runs this)
lune run publish-shared stable               # ship shared code to every place
lune run publish-shared versions stable      # list published versions
lune run publish-shared rollback stable <n>  # undo: make version n the latest again
lune run publish-shared login                # save a new API key (paste with Ctrl+Shift+V)
stylua src .lune                             # format (VS Code does it on save)
selene src                                   # lint, with all warnings
```

## Rojo ports

Set the port in each place's Rojo plugin before clicking Connect.

| Place | Port |
| --- | --- |
| main (Project DownBelow) | 34872 |
| Voyage | 34873 |

New places: add them to `PORTS` in `.lune/serve-all.luau`.

## Testing

- **No push needed to test.** Studio playtests run your local files, shared code included.
- One place: `lune run serve-all <place>`, edit, save, playtest.
- Multiplayer: **Test → Clients and Servers**, 2+ players.
- Pushing to `main` is safe: nothing goes live until you publish.

| Change | Goes live by |
| --- | --- |
| Shared code | `publish-shared stable` |
| Place-only code | Publishing that place from Studio (live immediately, so playtest well first) |

## Branches (optional when working alone)

```bash
git switch -c my-change            # start a branch for an experiment or long change
git switch main                    # back to main
git merge --ff-only my-change      # merge it when done (stable only publishes from main)
```

## Shipping a shared change

1. Playtest in Studio with `lune run serve-all`
2. `lune run check`, then commit and push (commit small and often)
3. `lune run publish-shared stable` (from `main`)
4. `git push --tags`

Place-only code (`src/places/<name>/`): playtest, then publish that place from Studio.

## Rules

- Shared changes: **add → switch places over → remove**. Never remove what live place code still uses.
- Saved player data: only add fields; playtest data changes in Studio first.
- Builder folders (e.g. `SharedAssets`) may not exist in every place: use `FindFirstChild`.
- `src/bootstrap/` changes need every place republished. Avoid.
- New shared files start with `--!strict`.
