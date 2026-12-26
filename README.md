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

The Lahore map stays inside Roblox Studio. Rojo only manages the script tree in
`ReplicatedStorage.Shared`, `ReplicatedStorage.Remotes`, `ServerScriptService.Server`
and `StarterGui.MainHUD`; **Workspace is intentionally not mapped**.

## Approved architecture

Decisions approved on 2026-12-26:

- **Development:** Roblox Studio + OpenCode, with ChatGPT optional.
- **Map style:** real Lahore geographic layout with simplified Roblox terrain.
- **Ownership:** the owner's personal Roblox account.
- **Devices:** PC + Mobile for Milestone 1.
- **Regions:** one Roblox experience with separate regional places; Lahore is Phase 1.

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the regional plan, service
boundaries, profile evolution and streaming rules.

## Milestone 1 baseline

| System | Location | Behaviour |
| --- | --- | --- |
| Shared rules | `src/shared/GameConfig.lua` | Starting balance `PKR 5,000`, delivery reward `PKR 500`, 20-second delivery, 60-second cooldown |
| Player data | `src/server/PlayerDataService.lua` | Server-only profile loading/saving with DataStore, retries and safe defaults |
| Delivery mission | `src/server/MissionService.server.lua` | Server-controlled timer, reward and cooldown; accepts only `RequestState` and `StartDelivery` from clients |
| Server bootstrap | `src/server/Main.server.lua` | Starts `PlayerDataService`; never touches Workspace |
| HUD | `src/client/HUD.client.lua` | Dark green card showing PKR balance, delivery status, countdown and a 44 px touch-friendly button for PC and mobile |

The delivery is currently a **server-timed prototype**: once started, the server
completes it after 20 seconds and awards PKR 500. It can later be upgraded to physical
pickup/drop-off checkpoints when their Lahore map coordinates are defined.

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

In Roblox Studio, open the Rojo plugin and click **Connect** while `rojo serve` is
running. The expected tree is:

```text
ReplicatedStorage
├── Shared
│   └── GameConfig (ModuleScript)
└── Remotes
    └── EconomyUpdate (RemoteEvent)

ServerScriptService
└── Server
    ├── Main (Script)
    ├── PlayerDataService (ModuleScript)
    └── MissionService (Script)

StarterGui
└── MainHUD (ScreenGui)
    └── HUD (LocalScript)
```

## Setup and testing

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — approved regional architecture and phased service plan.
- [`docs/SETUP.md`](docs/SETUP.md) — what is configured and the remaining manual Studio/GitHub steps.
- [`tests/TESTING.md`](tests/TESTING.md) — multiplayer, economy, cooldown, mobile and security test checklist.

Never publish this experience or push credentials without the project owner's explicit approval.
