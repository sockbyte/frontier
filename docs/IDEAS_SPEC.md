# FrontierWorlds — Ideas Spec

> **Status:** Living brainstorm / early design spec. Sections marked **TBA** are intentionally left open for later iteration.

---

## Working Preferences

How to work on this project. These apply to everything below.

**Code**
- Match the game's existing code style.
- Minimal, concise and boilerplate-free. Don't overbuild.
- Modular and well compartmentalized. This is the backbone of the game, so later systems have to slot in easily.
- Reuse what's already in the project before adding something new, and drop what isn't needed.

**Process**
- Plan first, and present the plan before executing.
- Ask when unsure instead of guessing.
- Keep features testable end-to-end, using Iris windows for dev testing.
- Keep technical detail out of this spec. It describes the design only.

**UI & Art**
- UI is minimal and modern, nothing super fancy, with no text everywhere explaining what things do.
- Menus share one look, set by the build menu: a panel on the left with tabs in the accent color, tiles and a footer. Dark mode is the default, and there's a light mode. Only one is open at a time.
- Items are drawn with a white outline everywhere (dark in light mode). Tools and actions get flat, abstract icons instead, never emojis or pictures of parts.
- The whole UI scales with the screen, from phones to large monitors.
- Fantastic Frontier art style: simple, blocky shapes (e.g. square logs).

**Ownership**
- Models live in Studio, not in the code's repository.
- Terrain and procedural generation are handled by another dev. Build the core logic so it's easy to wire into later.

---

## 1. High-Level Pitch & Tone

A **Fantastic Frontier–inspired** procedurally generated exploration and soft-extraction voyage game built on Roblox.

- **Core Inspirations:**
  - **Fantastic Frontier:** Whimsical-yet-unsettling atmosphere, bizarre creatures and fish, oddball NPCs, cryptic collectibles, surreal landmarks, and a genuinely dangerous Night cycle.
  - **No Man's Sky (Anomaly):** A shared central social hub where persistent player ships dock side-by-side.
  - **Sea of Thieves:** Solo-to-crew ships and physicalized loot loaded onto the vessel.
  - **EVE Online:** Transparent High-Sec / Low-Sec / Null-Sec security ratings that govern risk, PvP rules, and rewards.
- **World Tone:** Procedural island terrain seeded with curated, weird points of interest (shrines, ruins, eccentric NPCs, strange anomalies) so runs stay unpredictable and atmospheric rather than purely generic terrain.

---

## 2. World Layout

### Concentric Rings & Live Ring Map
- The world radiates outward from **The Citadel** in **concentric rings**.
- Players navigate via a circular **Ring Map** centered on the Citadel, where active islands are visually represented as stylized **island icons / nodes** (not sonar pings).
- **Unique, Living Islands:**
  - Every island is one of a kind, with its own procedurally generated terrain, POIs, and spawns.
  - Active islands appear on the Ring Map for everyone, showing their Security Rating, biome, ship count, and age.
  - Picking an existing icon takes your crew to that shared island; if a ring has no open or unvisited islands, a brand-new one is generated and appears on the Ring Map for other players to discover.
  - **No Repeats:** You never revisit the same island on a run, and islands stop accepting new arrivals after a time/capacity window so the Ring Map constantly turns over with new islands.
- **Regions / Biomes (TBA):** Still deciding whether to overlay fixed biome-themed Compass Sectors (e.g., Northern Ice, Western Desert) onto the rings, or let biomes distribute/rotate across rings without fixed sectors.

---

## 3. EVE-Style Security System

Every island on the Ring Map displays a **Security Rating** (e.g., `1.0` down to `0.0`, color-coded) that communicates PvP rules, terrain/weather harshness, and reward scaling at a glance:

| Tier | Ring Position | PvP & Law | World & Rewards |
| --- | --- | --- | --- |
| **High-Sec** (`1.0 – 0.5`) | Inner Rings | Safe; no PvP | Calmer terrain gen & weather, grounded biomes, baseline Essence & loot |
| **Low-Sec** (`0.4 – 0.1`) | Mid Rings | PvP enabled; attackers get flagged/bountied and **local NPC guards/wardens** react to aggressors | Rougher/weirder terrain gen, harsher nights, higher Essence & rarer loot |
| **Null-Sec** (`0.0`) | Outer Rings | Full Lawless; no guards, no bounties | Surreal/hostile FF-style terrain gen & anomalies, apex mobs, top-tier loot/trophies & Essence; requires upgraded Astral Drives to reach |

---

## 4. Core Voyage Loop

1. **Prepare at the Citadel:** Outfit gear, arrange/upgrade your persistent ship, check the Atlas/Forecast Board, optionally form a crew, and pick a destination within your Astral Drive's Ring range.
2. **Launch & Fast First Arrival:** Departing the Citadel drops you near your first island quickly (avoiding a long wait before new players even reach land).
3. **Explore & Gather on Shared Islands:**
   - Multiple player ships can dock at the same island.
   - Core activities: fighting mobs, foraging, hunting, fishing, and discovering surreal POIs.
   - Load physical loot onto your ship's **grid** as you go.
4. **Day / Night Cycle:**
   - Every island has a **Day mode** and a **Night mode**.
   - Jumping to the next island requires **Essence** (earned from mobs, foraging, hunting, fishing) to power the ship's **Astral Drive**.
   - Because of Essence requirements, players will naturally be pushed to stay through Night — which is significantly more dangerous, but offers **rarer items** and **higher Essence payouts**.
5. **Push Deeper or Return:**
   - You can **end your voyage and return to the Citadel at any time** to keep and sell your full haul.
   - Continuing deeper escalates mob difficulty, environmental weirdness, and loot value.
6. **Death & Forced Return (Soft Extraction):**
   - Running out of health knocks you down instead of killing you. You ragdoll and can only drag yourself along slowly.
   - Anyone on the island can revive you or drag you somewhere safe, whether or not they're in your crew.
   - If you're the only one on your voyage right now, you can also revive yourself once per voyage.
   - You die if nobody revives you within **2 minutes**, or as soon as you give up. If there's nobody left in the server who could help, you die right away.
   - Leaving the game while knocked counts as giving up.
   - Every death costs the crew **25 Essence** (whether from mobs, transit threats, or PvP). Being knocked doesn't. Voyages start with 100, and gathering earns more. It isn't shown on screen until its look is decided.
   - If Essence runs out, the voyage forcibly ends and returns you to the Citadel.
   - **Penalty:** A **30% salvage fee** on the loot brought aboard that voyage. Your backpack, your ship, its decorations and materials are safe.

---

## 5. Transit System

Inspired by Lithmere's open-water travel, with a seamless visual arrival at the destination island.

- **Private Crossing:**
  - While in transit, a crew sees only its own ship, the open ocean, and local threats, never the island or other transiting ships.
  - When transit finishes, the ship reaches the island's **outer harbor approach** (a brief sail-in where the island and docked ships come into view).
- **Vessels:** Regular **boats** for now (airships were considered earlier and remain parked).
- **Social Isolation:**
  - While in **Transit**, players are placed in a **separate chat channel** (talking only with their own crew/transit group) and see a **crew-only player list / leaderboard**.
  - Upon **entering the island/harbor**, chat and the player list merge with all other players/ships on that island (and split back into crew-only upon departing).
- **Inter-Travel Threats:** Pirates/boarding parties, mob spawns, and weather hazards encountered on the water between islands/rings.
- **TBA:** Exact transit triggers (every island hop vs. deeper/ring crossings), transit duration, downtime deck activities (fishing, cooking, repairs), and whether storms/pirates can affect deck cargo or hull state.

---

## 6. Persistent Ships, Grid Cargo & Decor

- **Persistence:** Ships persist between runs and are visibly docked at the Citadel and on shared islands.
- **Crew Scaling:** Sea of Thieves–style model (solo-viable starter vessel scaling up to multi-player crew ships — exact ship classes TBA).
- **Grid-Style Cargo System:**
  - Collected loot is physically placed onto your ship on a **grid**, filling up the ship visually as a voyage progresses.
- **Decorations & Trophies:**
  - Some items discovered on voyages are **decorative** and can be kept on your ship instead of sold.
  - Additional decorations can be purchased at the Citadel.
  - Permanent decorations and ship upgrades are always bolted down and safe.
- **Ship Building:**
  - An in-game editor places primitives (walls, floors, windows, etc.) on a visible grid of 1 stud squares.
  - Pieces are picked from a catalog with tabs for wooden and structural ones.
  - The tools are a row of slots above the hotbar, in the same style: the ship's wood and what the piece will cost, the catalog (Q), removing (X), rotating (R), height (T) and floor (F). Ones that do nothing for the selected piece are greyed out. Pressing X again goes back to the last piece.
  - Players can build whenever they're on the ship, including while it sails in.
  - Pieces cost wood, which is chopped on islands and carried back to the ship.
  - Walls are drawn from one corner of the grid to another at any angle, so they can follow the ship's edge. The next one goes on from where the last ended.
  - Wedges are drawn the same way, but rise from nothing to full height, for gables and the like.
  - Floors and roofs are the same piece, drawn as a rectangle that's flat or sloped. Triangular ones fill in corners.
  - Walls and slopes come in a few heights, in steps of 3 studs. Bigger pieces cost more.
  - Doors and windows are cut out of walls that are already there, and removing one fills the wall back up. Windows are square or rectangular, in a wooden frame. Other materials may come later.
  - The wood is dark, with lighter floors and reddish roofs.
  - Ships can have several floors, set per hull. The starter hull supports 2.
  - Each hull's grid follows the shape of its deck. The masts, the wheel and the hatch take up their squares, and the raised bow is kept free for spawning.
  - The hold below deck can be built in too, and is just high enough to stand in. Only heights that fit are offered there, starting with the full height of the hold. A ladder leads down through the hatch, and the deck is hidden for whoever's below it.
  - Part of the hold is reserved for the wood pallet. Logs go there by themselves when whoever carries them comes aboard, and its menu lets the crew take them back out.
  - If a hull or the rules change, ships that no longer fit are taken apart: materials are refunded, and chests and items are moved to where there's room.
  - Trusses are columns that players can climb.
  - Upper floors need a full wall or truss below or another floor beside them. Nothing collapses when one is removed.
  - Only floors, slopes and wedges go on top of the highest floor's walls, as its roof.
  - Bigger hulls can eventually be bought, with more floors, more space and different stats.
  - Only the captain can build, but a permission panel in the editor lets them give others access and take it back, even from players who aren't there. Moving placed items counts as building.
  - EVE-style customization (rigs and such) is future content.
- **Gathering & Carrying:**
  - **Minor** finds (flowers, ores) go in the backpack, and can be stored in crates/chests on the ship.
  - **Major** finds (torches, treasures) are carried by hand and have to be placed on the ship.
  - Chopped trees drop square logs. A player can carry up to 3, and bringing them aboard adds to the ship's building wood.
  - A hotbar has 7 slots for tools and backpack items, which can be held, then the inventory (8 or I) and build mode (9 or B). Build's picture is a miniature of your own ship. It's just the slots, with no bar behind them, and empty ones only show while the inventory is open. Build is greyed out off the ship, and pressing it says why.
  - Opening a chest splits the inventory in two, with the chest below. Clicking an item moves it across, or adds it to the hotbar if no chest is open.
  - Items can also be dragged between the backpack, chest and hotbar, or off the hotbar to clear a slot. The layout is saved.
  - The player inventory isn't fully settled yet.
- **Crews & Loot Split:**
  - The captain picks the crew from whoever is aboard when they launch.
  - Every crew member gets a random accent color when the voyage starts, different from the rest of the crew's. They keep it until the voyage ends.
  - Your accent color is the accent of your own menus and the color of your name in chat. Later it also marks you wherever the crew is shown, like a crew overview. Off a voyage, menus are orange.
  - Loot on the ship is split between the crew of the voyage it was found on, even if it's sold later or some of them are offline. Nobody outside that crew gets a share. What you find and keep in your backpack is yours.
  - Selling is off for now: there's no market, and no prices are shown anywhere.
  - Selling everything at once leaves out what's placed on the ship, as it may be decoration. Those are sold one kind at a time.
  - Only a ship's own crew can open its chests.
  - The captain keeps the ship.
- **Ship Upgrades *(TBA — planned)*:**
  - Currency from selling voyage hauls funds better gear, more efficient **Astral Drives** (extending voyage length and unlocking outer Security rings), and ship/utility upgrades.

---

## 7. The Citadel (Central Hub)

A shared social hub modeled after *No Man's Sky*'s Anomaly:
- **Ship Docks:** Persistent player ships docked and visible to other players.
- **Economy & Progression:** Sell voyage haul for currency; buy gear, ship upgrades, Astral Drives, and ship decorations.
- **Crew Formation:** Group up with other players before launching a voyage.
- **Live Atlas / Forecast Board:** Displays active bounties (including Low-Sec outlaws), regional storms/weather, rare spawns, and live Ring Map info.

---

## 8. PvP & Lawless Rules

- **Telegraphed Risk:** Lawless status and Security Rating are visible on the Ring Map before jumping.
- **No Ship Sinking:** PvP is on-foot / boarding only; persistent ships cannot be sunk.
- **PvP Death:** Being knocked by another player works the same way as by a mob, and dying from it drains **Essence** the same (risking forced return + salvage fee).
- **Loot Rules *(leaning Option B, final details TBA)*:**
  - Current direction: Ship grid is protected; loot drops on player death while carrying it back to the ship.
  - *TBA idea to revisit:* Potentially allowing un-bolted items gathered from *that specific island* to be raidable until secured. Permanent decor and upgrades are always untouchable.

---

## 9. Open Questions / TBA Checklist

- [ ] **Weapon, Combat & Gear System:** Combat feel, weapon types, armor/accessory slots, stats, and progression.
- [ ] **Regions / Biome Distribution:** Fixed Compass Sectors on the Ring Map vs. rotating/distributed biomes.
- [ ] **Transit Mechanics:** Trigger cadence (every hop vs. ring crossing), duration, hull damage/failure rules, and downtime activities.
- [ ] **Ship Classes & Upgrade Tree:** Hull tiers, crew caps, grid sizes, Astral Drive tiers, and deck utility stations.
- [ ] **PvP Grid Looting Final Rule:** Carried loot only vs. un-bolted current-island cargo.
- [ ] **Non-Combat Systems Depth:** Crafting, cooking/brewing, fishing mechanics, and FF-style bestiary/compendium.
