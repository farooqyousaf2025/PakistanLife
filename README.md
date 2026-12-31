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
├── .github/workflows/
│   ├── build-lahore-central.yml
│   └── lahore-central-validation.yml
├── src/
│   ├── server/
│   │   ├── Main.server.lua
│   │   ├── PlayerDataService.lua
│   │   ├── MissionService.server.lua
│   │   ├── LahoreCentralImporter.lua
│   │   ├── LahoreLandmarkImporter.lua
│   │   └── LahoreOSMLandmarkImporter.lua
│   ├── client/
│   │   └── HUD.client.lua
│   └── shared/
│       ├── GameConfig.lua
│       ├── GeneratedLahoreCentral/       (Index, Roads, Places + generation.json)
│       ├── GeneratedLahoreCentralBuildings/Buildings.lua (+ buildings-generation.json)
│       ├── GeneratedLahoreLandmarks/Landmarks.lua
│       └── GeneratedLahoreOSM/           (Boundary, MajorLandmarks, Places, Roads, Water, Index + generation.json)
├── studio-tools/
│   ├── ImportLahoreCentralCityPreview.lua
│   ├── ImportLahoreCentralLandmarksPreview.lua
│   ├── ImportLahoreCentralPreview.lua
│   └── ImportLahoreOSMLandmarksPreview.lua
├── tools/
│   ├── geospatial/
│   └── elevation/
├── data/ (geospatial/lahore-osm-manifest.json)
├── docs/
│   ├── LAHORE_CENTRAL_PREVIEW.md, ARCHITECTURE.md, SETUP.md, ...
│   └── preview-evidence/
├── tests/
│   ├── TESTING.md
│   ├── test_validate_lahore_central.py
│   ├── test_lahore_location_config.py
│   └── test_lahore_osm.py
└── assets/
```

The standalone preview place is `PakistanLife-LahorePreview.rbxl`; offline builder scripts live in `tools/roblox/`. The Lahore map stays inside Roblox Studio. Rojo only manages the script tree in `ReplicatedStorage.Shared`, `ReplicatedStorage.Remotes`, `ServerScriptService.Server` and `StarterGui.MainHUD`; **Workspace is intentionally not mapped**.

## Current phase: Central Lahore map preview (release gate)

The legacy procedural `LahoreWorldGenerator` was removed. The active map pipeline is the
Central Lahore preview built from Overture Maps data (roads, places, building massing
proxies), the 50-landmark preview and an OpenStreetMap Lahore layer (boundaries, major
roads, water, named places and 20 curated 3D major landmarks at real OSM coordinates):

- `docs/LAHORE_CENTRAL_PREVIEW.md` — full pipeline, limits, Studio commands and review notes.
- `studio-tools/ImportLahoreCentralCityPreview.lua` — creates/replaces only `Workspace.LahoreCentralPreview`.
- `studio-tools/ImportLahoreCentralLandmarksPreview.lua` — creates/replaces only `Workspace.LahoreCentralLandmarksPreview`.
- `studio-tools/ImportLahoreOSMLandmarksPreview.lua` — creates/replaces only `Workspace.LahoreOSMLandmarksPreview` (20 curated OpenStreetMap major landmarks).
- OpenStreetMap Lahore pipeline: `tools/geospatial/fetch_lahore_osm.py` (Overpass API; raw data outside Git in `C:\PakistanLifeData\osm`), `tools/geospatial/osm_lahore_to_luau.py` (generates `src/shared/GeneratedLahoreOSM/`), `tools/geospatial/render_lahore_osm_map.py` (evidence map) and `src/server/LahoreOSMLandmarkImporter.lua`. Data (c) OpenStreetMap contributors, ODbL 1.0.
- Gameplay issues #10–#15 on GitHub stay blocked until the preview is validated in Roblox Studio and explicitly approved by the project owner. Never modify `Workspace.World` while previewing.

### Initial Lahore location setup

The placeholder coordinates from the retired blockout have been replaced with real
Central Lahore preview positions (0.5 studs per metre, preview ground top at Y = 0):

| Location | Coordinates (studs) | Where it is |
| --- | --- | --- |
| Player spawn pad | `(-2685.05, 3, 1747.29)` | On Multan Road (primary), about 39 studs west of the Chauburji landmark; pad faces east along the road |
| Delivery office terminal | `(-2615.38, 3, 1796.45)` | On Multan Road about 46 studs east of Chauburji, about 85 studs from the spawn pad |
| Ground bounds | X `-4480..3480`, Z `-3920..4580` | Extent of the generated preview ground tiles |

`GameConfig.Map` holds the map scale, bounds, spawn name/position/yaw and pad size;
`GameConfig.Missions.Delivery.TerminalPosition` holds the delivery office position.
When `Workspace.LahoreCentralPreview` with its `Ground` folder exists, `Main` creates
(or reuses) `Workspace.PlayerSpawns.LahoreSpawn` at runtime so Play starts at the real
Chauburji location. If the preview has not been imported, no spawn pad is created and a
diagnostic is printed. The delivery terminal still requires a Studio-owned
`Workspace.World`, so it is not created in the preview-only place while the release gate
is active. `tests/test_lahore_location_config.py` verifies the coordinates against the
generated roads, building proxies and landmark footprints.

A ready-to-open standalone preview place is checked in as
**`PakistanLife-LahorePreview.rbxl`**. It was built offline from the same importer modules
and generated Lahore data, contains the full preview, the 20 OpenStreetMap major
landmarks and the real Chauburji/Multan Road spawn pad, keeps the script tree and
`GeneratedLahoreOSM` modules embedded, and has no `Workspace.World`. Open it directly
in Roblox Studio and press **Play**; the existing `PakistanLife.rbxl` and any Studio-owned
place are left untouched. To rebuild and verify it:

```powershell
rojo build default.project.json -o "$env:TEMP\PakistanLife-base.rbxl"
lune run tools/roblox/build_lahore_place.luau "$env:TEMP\PakistanLife-base.rbxl" "PakistanLife-LahorePreview.rbxl" .
lune run tools/roblox/verify_lahore_place.luau "PakistanLife-LahorePreview.rbxl"
```

See `tools/roblox/README.md`. The offline map overviews are
`docs/preview-evidence/09-offline-location-setup-2026-12-30.png` and the OpenStreetMap
Lahore map `docs/preview-evidence/10-osm-lahore-map-2026-12-31.png`; they are not a
substitute for Roblox Studio visual validation or owner approval (#16/#17).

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
| Shared rules | `src/shared/GameConfig.lua` | `Pakistan Life` / `Lahore`, starting cash `PKR 5,000`, 12-player capacity target, delivery reward `PKR 500`, 30-second cooldown, Central Lahore ground bounds `X -4480..3480`, `Z -3920..4580`, `0.5` studs per metre, spawn/delivery positions near Chauburji on Multan Road |
| Player data | `src/server/PlayerDataService.lua` | Server-only schema v2 profiles in `PakistanLife_Profiles_v1` (migrates v1 data in place), creates `leaderstats.PKR`, retries saves, never overwrites data after a failed or invalid load |
| Delivery mission | `src/server/MissionService.server.lua` | Neon green `LahoreDeliveryOffice` part with a `ProximityPrompt` in `Workspace.World.MissionPoints` at `(-2615.38, 3, 1796.45)`; server validates distance, profile and 30-second cooldown before awarding `PKR 500` |
| City preview | `src/server/LahoreCentralImporter.lua` | Builds `Workspace.LahoreCentralPreview` from generated roads (13,578 features), places (1,500) and building proxies (5,912). Road budget (4,500 segments) is spread over an 8×8 grid and prioritised by road class so the whole city extent is covered; ground uses 4×5 tiles. Only preview limits apply (`MaxInstances = 13000`, `MaxPlaces = 500`, `MaxBuildings = 6000`) |
| Landmark preview | `src/server/LahoreLandmarkImporter.lua` | Builds `Workspace.LahoreCentralLandmarksPreview` with 50 medium-detail landmark archetypes (mosque, tomb, gate, church, civic, historic); heights are visual estimates |
| OSM landmark preview | `src/server/LahoreOSMLandmarkImporter.lua` | Builds `Workspace.LahoreOSMLandmarksPreview` with 20 curated OpenStreetMap major landmarks at real OSM footprint coordinates (Lahore Fort, Minar-e-Pakistan, Shalimar Gardens, Chauburji, Lahore Zoo, Allama Iqbal International Airport and others); stylised models, heights are visual estimates, all parts non-colliding. Wider OSM Lahore data (2 boundaries, 1,964 places, 3,752 major roads, 170 water features) lives in `ReplicatedStorage.Shared.GeneratedLahoreOSM`; data (c) OpenStreetMap contributors, ODbL 1.0 |
| Server bootstrap | `src/server/Main.server.lua` | Starts `PlayerDataService`, ensures missing `Workspace.Vehicles` / `Workspace.PlayerSpawns` folders, and creates the runtime `Workspace.PlayerSpawns.LahoreSpawn` pad at the real Multan Road/Chauburji location when the preview ground exists. The legacy world generator is removed; it never creates or modifies `Workspace.World` |
| HUD | `src/client/HUD.client.lua` | Top-right dark-green card showing `PKR` from `leaderstats.PKR`, `LAHORE | PAKISTAN`, and delivery notifications; hides the overlapping default player list and scales down on narrow phone screens |

The delivery is a **physical terminal prototype**: when a Studio-owned `Workspace.World` exists, `MissionService` places the green `LahoreDeliveryOffice` terminal inside `Workspace.World.MissionPoints`; the server validates distance, profile and the 30-second cooldown, then awards PKR 500. Without `Workspace.World` (current preview-only place) the terminal is not created and the service logs a warning. In that preview place, Play still spawns the player on `Workspace.PlayerSpawns.LahoreSpawn` at Chauburji once the city preview has been imported; the checked-in `PakistanLife-LahorePreview.rbxl` already includes that pad. The car and motorcycle prototypes are parked on a separate local branch (`feature/milestone1-vehicles`) until the map is approved.

Generated modules are committed for the current preview snapshot; raw Overture downloads, intermediate GeoJSON and raw OpenStreetMap JSON (`C:\PakistanLifeData\osm`) stay outside Git, with only compact generated modules and `data/geospatial/lahore-osm-manifest.json` committed. See `docs/LAHORE_CENTRAL_PREVIEW.md`.

## Toolchain

- Roblox Studio `0.751.0` and the Rojo `7.8.1` plugin are installed on this machine; map preview import, Studio screenshots and the project owner's visual approval are still required (#16/#17)
- OpenCode `2.6.6` (run `opencode.cmd` in PowerShell while the `opencode.ps1` wrapper is blocked by execution policy)
- Rokit `1.2.0` with Rojo `7.8.1`, Luau `0.751.0`, luau-lsp `1.71.0` and Lune `0.11.2` (see `rokit.toml`)
- Python 3 for the GIS/validation tools and tests
- Git and GitHub

## Common commands

Run these from `C:\Users\Administrator\PakistanLife` in a **new** PowerShell window:

```powershell
rokit install
rojo --version
rojo build default.project.json -o "$env:TEMP\PakistanLife-check.rbxl"
python -m unittest discover -s tests -p "test_*.py" -v
lune run tools/roblox/verify_lahore_place.luau "PakistanLife-LahorePreview.rbxl"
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