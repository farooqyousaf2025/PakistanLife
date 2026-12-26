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
│   │   ├── LahoreWorldGenerator.lua
│   │   ├── PlayerDataService.lua
│   │   └── MissionService.server.lua
│   ├── client/
│   │   └── HUD.client.lua
│   └── shared/
│       └── GameConfig.lua
├── assets/
│   ├── maps/
│   ├── vehicles/
│   └── buildings/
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
- **Regions:** one Roblox experience with separate regional places; Lahore is Phase 1.

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the regional plan, service boundaries, profile evolution and streaming rules.

## Milestone 1 baseline

| System | Location | Behaviour |
| --- | --- | --- |
| Shared rules | `src/shared/GameConfig.lua` | `Pakistan Life` / `Lahore`, starting cash `PKR 5,000`, 12-player capacity target, delivery reward `PKR 500`, 30-second cooldown, map size `1200` and road width `36` |
| Player data | `src/server/PlayerDataService.lua` | Server-only schema v2 profiles in `PakistanLife_Profiles_v1` (migrates v1 data in place), creates `leaderstats.PKR`, retries saves, never overwrites data after a failed or invalid load |
| Delivery mission | `src/server/MissionService.server.lua` | Neon green `LahoreDeliveryOffice` part with a `ProximityPrompt` in `Workspace.World.MissionPoints`; server validates distance, profile and 30-second cooldown before awarding `PKR 500` |
| World generator | `src/server/LahoreWorldGenerator.lua` | Opt-in Lahore blockout (ground, main roads, side streets, buildings, three landmark placeholders, spawn pad, clear delivery plot). Runs only when `Workspace.World` is missing; never deletes a Studio-owned world |
| Server bootstrap | `src/server/Main.server.lua` | Starts `PlayerDataService`, creates missing `Workspace.Vehicles` / `Workspace.PlayerSpawns` folders without touching existing content, and calls the generator only when `Workspace.World` is missing |
| HUD | `src/client/HUD.client.lua` | Top-right dark-green card showing `PKR` from `leaderstats.PKR`, `LAHORE | PAKISTAN`, and delivery notifications; hides the overlapping default player list and scales down on narrow phone screens |

The delivery is a **physical terminal prototype**: walk to the green office beside the central road, hold the prompt (E on PC, touch prompt on mobile), and the server validates and awards PKR 500, then enforces the 30-second cooldown stored in the profile. It can later be upgraded to pickup/drop-off checkpoints when their Lahore map coordinates are defined. The car and motorcycle prototypes are not implemented yet.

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
    └── EconomyUpdate (RemoteEvent)

ServerScriptService
└── Server
    ├── Main (Script)
    ├── LahoreWorldGenerator (ModuleScript)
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

## Lahore terrain setup

The first terrain pass is a Studio-only script at [`studio/LahoreTerrainSetup.lua`](studio/LahoreTerrainSetup.lua). It adds grass outskirts, a Ravi-inspired water corridor, a canal-inspired water corridor and low green mounds outside the existing 1200 x 1200 city blockout. It does not alter existing roads, buildings, landmarks or spawn points. See [`docs/LAHORE_TERRAIN.md`](docs/LAHORE_TERRAIN.md) for backup and Command Bar instructions.

The river and canal are stylized placeholders, not surveyed geographic alignments. The script has not been executed in the owner's Roblox Studio session; visual inspection is still required.
