# Pakistan Life

Multiplayer Pakistani open-world game for Roblox, built with Luau, Roblox Studio, Blender and Rojo.

- **Version:** 0.1.0
- **Current milestone:** Milestone 1 — Lahore Playable Prototype
- **Starting city:** Lahore, Pakistan

Project-specific development rules for OpenCode live in [`AGENTS.md`](AGENTS.md).

## Current workspace

```text
PakistanLife-central-clean/
├── AGENTS.md
├── CHANGELOG.md
├── README.md
├── default.project.json
├── rokit.toml
├── .github/workflows/
│   ├── build-lahore-central.yml
│   └── lahore-central-validation.yml
├── src/
│   ├── server/
│   │   ├── Main.server.lua
│   │   ├── PlayerDataService.lua
│   │   ├── MissionService.server.lua
│   │   ├── LahoreCentralImporter.lua
│   │   └── LahoreLandmarkImporter.lua
│   ├── client/
│   │   └── HUD.client.lua
│   └── shared/
│       ├── GameConfig.lua
│       ├── GeneratedLahoreCentral/       (Index, Roads, Places + generation.json)
│       ├── GeneratedLahoreCentralBuildings/Buildings.lua (+ buildings-generation.json)
│       └── GeneratedLahoreLandmarks/Landmarks.lua
├── studio-tools/
│   ├── ImportLahoreCentralCityPreview.lua
│   ├── ImportLahoreCentralLandmarksPreview.lua
│   └── ImportLahoreCentralPreview.lua
├── tools/
│   ├── geospatial/
│   └── elevation/
├── data/
├── docs/
│   └── LAHORE_CENTRAL_PREVIEW.md, ARCHITECTURE.md, SETUP.md, ...
├── tests/
│   ├── TESTING.md
│   └── test_validate_lahore_central.py
└── assets/
```

The Lahore map stays inside Roblox Studio. Rojo only manages the script tree in `ReplicatedStorage.Shared`, `ReplicatedStorage.Remotes`, `ServerScriptService.Server` and `StarterGui.MainHUD`; **Workspace is intentionally not mapped**.

## Current phase: Central Lahore map preview (release gate)

The legacy procedural `LahoreWorldGenerator` was removed. The active map pipeline is the
Central Lahore preview built from Overture Maps data (roads, places, building massing
proxies) plus the 50-landmark preview:

- `docs/LAHORE_CENTRAL_PREVIEW.md` — full pipeline, limits, Studio commands and review notes.
- `studio-tools/ImportLahoreCentralCityPreview.lua` — creates/replaces only `Workspace.LahoreCentralPreview`.
- `studio-tools/ImportLahoreCentralLandmarksPreview.lua` — creates/replaces only `Workspace.LahoreCentralLandmarksPreview`.
- Gameplay issues #10–#15 on GitHub stay blocked until the preview is validated in Roblox Studio and explicitly approved by the project owner. Never modify `Workspace.World` while previewing.

## Approved architecture

Decisions approved on 2026-12-26:

- **Development:** Roblox Studio + OpenCode, with ChatGPT optional.
- **Map style:** real Lahore geographic layout with simplified Roblox terrain.
- **Ownership:** the owner's personal Roblox account.
- **Devices:** PC + Mobile for Milestone 1.
- **Regions:** one Roblox experience with separate regional places; Lahore is Phase 1.

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the regional plan, service boundaries, profile evolution and streaming rules.

## Milestone 1 baseline

| System | Location | Behaviour |
| --- | --- | --- |
| Shared rules | `src/shared/GameConfig.lua` | `Pakistan Life` / `Lahore`, starting cash `PKR 5,000`, 12-player capacity target, delivery reward `PKR 500`, 30-second cooldown, map size `1200` and road width `36` |
| Player data | `src/server/PlayerDataService.lua` | Server-only schema v2 profiles in `PakistanLife_Profiles_v1` (migrates v1 data in place), creates `leaderstats.PKR`, retries saves, never overwrites data after a failed or invalid load |
| Delivery mission | `src/server/MissionService.server.lua` | Neon green `LahoreDeliveryOffice` part with a `ProximityPrompt` in `Workspace.World.MissionPoints`; server validates distance, profile and 30-second cooldown before awarding `PKR 500` |
| City preview | `src/server/LahoreCentralImporter.lua` | Builds `Workspace.LahoreCentralPreview` from generated roads (13,578 features), places (1,500) and building proxies (5,912). Road budget (4,500 segments) is spread over an 8×8 grid and prioritised by road class so the whole city extent is covered; ground uses 4×5 tiles. Only preview limits apply (`MaxInstances = 13000`, `MaxPlaces = 500`, `MaxBuildings = 6000`) |
| Landmark preview | `src/server/LahoreLandmarkImporter.lua` | Builds `Workspace.LahoreCentralLandmarksPreview` with 50 medium-detail landmark archetypes (mosque, tomb, gate, church, civic, historic); heights are visual estimates |
| Server bootstrap | `src/server/Main.server.lua` | Starts `PlayerDataService` and creates missing `Workspace.Vehicles` / `Workspace.PlayerSpawns` folders without touching existing content. The legacy world generator is removed; it never creates or modifies `Workspace.World` |
| HUD | `src/client/HUD.client.lua` | Top-right dark-green card showing `PKR` from `leaderstats.PKR`, `LAHORE | PAKISTAN`, and delivery notifications; hides the overlapping default player list and scales down on narrow phone screens |

The delivery is a **physical terminal prototype**: when a Studio-owned `Workspace.World` exists, `MissionService` places the green `LahoreDeliveryOffice` terminal inside `Workspace.World.MissionPoints`; the server validates distance, profile and the 30-second cooldown, then awards PKR 500. Without `Workspace.World` (current preview-only place) the terminal is not created and the service logs a warning. The car and motorcycle prototypes are not implemented yet.

Generated modules are committed for the current preview snapshot; raw Overture downloads and intermediate GeoJSON stay outside Git. See `docs/LAHORE_CENTRAL_PREVIEW.md`.

## Toolchain

- Roblox Studio (installed)
- OpenCode `2.6.6` (run `opencode.cmd` in PowerShell while the `opencode.ps1` wrapper is blocked by execution policy)
- Rokit `1.2.0` with Rojo `7.8.1` (see `rokit.toml`)
- Luau, Blender, Git and GitHub

## Common commands

Run these from `C:\RobloxProjects\PakistanLife-central-clean` in a **new** PowerShell window:

```powershell
rokit install
rojo --version
rojo build default.project.json -o "$env:TEMP\PakistanLife-check.rbxl"
python -m unittest discover -s tests -p "test_*.py" -v
rojo serve
```

In Roblox Studio, open the Rojo plugin and click **Connect** while `rojo serve` is running. The expected tree is:

```text
ReplicatedStorage
├── Shared
│   ├── GameConfig (ModuleScript)
│   ├── GeneratedLahoreCentral (Folder: Index, Roads, Places)
│   ├── GeneratedLahoreCentralBuildings (Folder: Buildings)
│   └── GeneratedLahoreLandmarks (Folder: Landmarks)
└── Remotes
    └── EconomyUpdate (RemoteEvent)

ServerScriptService
└── Server
    ├── Main (Script)
    ├── LahoreCentralImporter (ModuleScript)
    ├── LahoreLandmarkImporter (ModuleScript)
    ├── MissionService (Script)
    └── PlayerDataService (ModuleScript)

StarterGui
└── MainHUD (ScreenGui)
    └── HUD (LocalScript)
```

## Setup and testing

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — approved regional architecture and phased service plan.
- [`docs/SETUP.md`](docs/SETUP.md) — what is configured and the remaining manual Studio/GitHub steps.
- [`tests/TESTING.md`](tests/TESTING.md) — multiplayer, economy, cooldown, mobile and security test checklist.

Never publish this experience or push credentials without the project owner's explicit approval.