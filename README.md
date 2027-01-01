# Pakistan Life

Multiplayer Pakistani open-world game for Roblox, built with Luau, Roblox Studio, Blender and Rojo.

- **Version:** 0.1.0
- **Current milestone:** Milestone 1 — Lahore Playable Prototype
- **Starting city:** Lahore, Pakistan

Project-specific development rules for OpenCode live in [`AGENTS.md`](AGENTS.md).

## Current workspace

```text
PakistanLife/
├── AGENTS.md
├── CHANGELOG.md
├── README.md
├── default.project.json
├── rokit.toml
├── src/
│   ├── server/
│   │   ├── Main.server.lua
│   │   ├── PlayerDataService.lua
│   │   ├── MissionService.server.lua
│   │   ├── UC1MapData.lua
│   │   ├── UC1WorldGenerator.lua
│   │   └── VehicleService.server.lua
│   ├── client/
│   │   ├── HUD.client.lua
│   │   └── VehicleControls.client.lua
│   └── shared/
│       └── GameConfig.lua
├── assets/
│   ├── maps/
│   │   ├── README.md
│   │   ├── uc1-shahdara-boundary.geojson
│   │   └── uc1-shahdara-osm.json
│   ├── buildings/
│   └── vehicles/
├── tools/
│   └── build_uc1_map_data.py
├── docs/
│   ├── ARCHITECTURE.md
│   └── SETUP.md
├── tests/
│   └── TESTING.md
└── .gitignore
```

The Lahore map stays inside Roblox Studio. Rojo only manages the script tree in `ReplicatedStorage.Shared`, `ReplicatedStorage.Remotes`, `ServerScriptService.Server` and `StarterGui.MainHUD`; **Workspace is intentionally not mapped**.

## Approved architecture

Decisions approved on 2026-12-26:

- **Development:** Roblox Studio + OpenCode, with ChatGPT optional.
- **Map style:** real Lahore geographic layout with simplified Roblox terrain.
- **Ownership:** the owner's personal Roblox account.
- **Devices:** PC + Mobile for Milestone 1.
- **World loading:** one Roblox experience with a separate place per UC. Each server loads
  only one UC map; players can travel independently to any UC place that exists.

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the regional plan, service boundaries, profile evolution and streaming rules.

## Milestone 1 baseline

| System | Location | Behaviour |
| --- | --- | --- |
| Shared rules | `src/shared/GameConfig.lua` | `Pakistan Life` / `Lahore`, starting cash `PKR 5,000`, 12-player capacity target, delivery reward `PKR 500`, 30-second cooldown, UC 1 local map footprint around `2.9 km` |
| Player data | `src/server/PlayerDataService.lua` | Server-only schema v2 profiles in `PakistanLife_Profiles_v1` (migrates v1 data in place), creates `leaderstats.PKR`, retries saves, never overwrites data after a failed or invalid load |
| Delivery mission | `src/server/MissionService.server.lua` | Neon green `LahoreDeliveryOffice` part with a `ProximityPrompt` in `Workspace.World.MissionPoints`; server validates distance, profile and 30-second cooldown before awarding `PKR 500` |
| Prototype vehicles | `src/server/VehicleService.server.lua` + `src/client/VehicleControls.client.lua` | Free server-owned prototype car and motorcycle spawning, capped throttle/steering input, and PC/mobile controls |
| UC 1 map data | `src/server/UC1MapData.lua`, `src/server/UC1WorldGenerator.lua` | One-time Studio import of the provisional 2017 Shahdara boundary and clipped OSM geometry: roads, mapped amenity/shop points, park/water outlines, 16 building-footprint outlines and spawn |
| Server bootstrap | `src/server/Main.server.lua` | Starts `PlayerDataService` and creates missing gameplay folders without replacing existing content; it does not build or replace maps |
| HUD | `src/client/HUD.client.lua` | Top-right dark-green card showing `PKR` from `leaderstats.PKR`, `LAHORE | UC 1: SHAHDARA`, and delivery notifications; hides the overlapping default player list and scales down on narrow phone screens |

The first map uses a public polygon labeled **Shahdara** as a provisional UC 1 area; its
2017 source has no verified UC number and explicitly says it is unsuitable for legal,
engineering or surveying use. OSM geometry is clipped to that polygon. Map detail is
incomplete: only mapped features appear, the 16 building footprints have no height data
and render as outlines, and park/water features are outlines. No building heights are
invented. The target Studio place contains this UC only. Players share ordinary Roblox
servers there and can travel independently to other UC places once those places exist.
Player profiles remain shared through the experience DataStore.

The delivery is a **physical terminal prototype** near the mapped Shahdara Lari Ada bus station: walk to the green office, hold the prompt (E on PC, touch prompt on mobile), and the server validates and awards PKR 500, then enforces the 30-second cooldown stored in the profile. It can later be upgraded to pickup/drop-off checkpoints when their Lahore map coordinates are defined.

The prototype car and motorcycle spawn with the bottom-left vehicle controls. Use W/S and
A/D on PC, or the ContextActionService buttons on mobile. The VehicleSeat must be occupied;
the server owns movement state and rejects unknown vehicle types or out-of-range input.

## Toolchain

- Roblox Studio (installed)
- OpenCode `2.6.6` (run `opencode.cmd` in PowerShell while the `opencode.ps1` wrapper is blocked by execution policy)
- Rokit `1.2.0` with Rojo `7.8.1` (see `rokit.toml`)
- Luau, Blender, Git and GitHub

## Common commands

Run these from `C:\RobloxProjects\PakistanLife` in a **new** PowerShell window:

```powershell
rokit install
rojo --version
rojo build default.project.json -o "$env:TEMP\PakistanLife-check.rbxl"
rojo serve
```

In Roblox Studio, open the Rojo plugin and click **Connect** while `rojo serve` is running. The expected tree is:

```text
ReplicatedStorage
├── Shared
│   └── GameConfig (ModuleScript)
└── Remotes
    ├── EconomyUpdate (RemoteEvent)
    └── VehicleRequest (RemoteEvent)

ServerScriptService
└── Server
    ├── Main (Script)
    ├── MissionService (Script)
    ├── VehicleService (Script)
    └── PlayerDataService (ModuleScript)

StarterGui
└── MainHUD (ScreenGui)
    ├── HUD (LocalScript)
    └── VehicleControls (LocalScript)
```

## Setup and testing

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — approved regional architecture and phased service plan.
- [`docs/SETUP.md`](docs/SETUP.md) — what is configured and the remaining manual Studio/GitHub steps.
- [`tests/TESTING.md`](tests/TESTING.md) — multiplayer, economy, cooldown, mobile and security test checklist.

Never publish this experience or push credentials without the project owner's explicit approval.