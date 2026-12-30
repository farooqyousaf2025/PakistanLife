# Pakistan Life — Setup Status

Last updated: 2026-12-30

## Completed on this machine

- `C:\Users\Administrator\PakistanLife` is the active workspace. No other project was modified.
- `AGENTS.md`, `default.project.json`, `.gitignore`, `README.md`, `CHANGELOG.md` and the required source/asset/test folders exist.
- OpenCode `2.6.6` verified through `opencode.cmd --version`.
- Rokit `1.2.0` installed with `winget`; `rokit self-install` added `C:\Users\Administrator\.rokit\bin` to the user PATH. Open a new terminal to use `rokit`, `rojo`, `luau` and `luau-lsp` directly.
- `rokit.toml` pins Rojo `7.8.1`, Luau `0.751.0`, luau-lsp `1.71.0` and Lune `0.11.2`; Python 3 runs the geospatial tools and unit tests.
- Real Central Lahore location setup is configured in `GameConfig.lua` and `Main.server.lua`: spawn pad near Chauburji on Multan Road at `(-2685.05, 3, 1747.29)` and delivery terminal position `(-2615.38, 3, 1796.45)` (see section 1a).
- A standalone ready-to-open preview place, `PakistanLife-LahorePreview.rbxl`, was built offline on 2026-12-30 with the real Central Lahore preview models and spawn pad embedded (see section 1a and `tools/roblox/README.md`). It does not replace `PakistanLife.rbxl` or any existing Studio place, and it contains no `Workspace.World`.

## Roblox Studio on the Studio PC

Roblox Studio is **not installed** on this build machine (`C:\Users\Administrator` has no
`AppData\Local\Roblox\Versions` or Roblox plugin folder), so the preview importers and
visual approval must be run on the owner's Studio PC.

On the Studio PC:

1. Install Roblox Studio and sign in with the project owner's account.
2. To review the prepared map immediately, open `PakistanLife-LahorePreview.rbxl` from
   this repository. It already contains the scripts, preview models and Chauburji spawn
   pad; no Rojo connection or Command Bar import is needed just to press Play.
3. For live script development, install the Rojo plugin: run `rojo plugin install`, or
   download the official `Rojo.rbxm` from the `rojo-rbx/rojo` `v7.8.1` GitHub release into
   `%LOCALAPPDATA%\Roblox\Plugins\Rojo.rbxm`.
4. Restart Roblox Studio and check the Plugins tab for **Rojo**.

## OpenCode command note

`opencode --version` may fail in Windows PowerShell because the generated `opencode.ps1` script is blocked by the current execution policy:

```text
opencode.ps1 cannot be loaded because running scripts is disabled on this system.
```

Use the command shim instead, which works now:

```powershell
opencode.cmd --version
opencode.cmd
```

Changing the execution policy is optional and should only be done deliberately by the machine owner.

## Manual steps still required

### 1. Back up the existing Lahore place

Back up the current Studio place before connecting Rojo or running any preview importer.
Keep backups outside the Rojo-managed folders.

1. Open the existing Pakistan Life experience in Roblox Studio.
2. Choose **File → Save to File As…** and save a backup outside the repo (or under a
   clearly named backup location).
3. Confirm the backup opens correctly before connecting Rojo.

The legacy procedural `LahoreWorldGenerator` was removed. `Main` no longer creates
`Workspace.World`; it starts `PlayerDataService`, ensures the top-level
`Workspace.Vehicles` and `Workspace.PlayerSpawns` folders exist, and creates the runtime
spawn pad described in section 1a. The active map pipeline is the Central Lahore preview
(`docs/LAHORE_CENTRAL_PREVIEW.md`), which writes only to `Workspace.LahoreCentralPreview`
and `Workspace.LahoreCentralLandmarksPreview`. An existing `Workspace.World` is left
untouched.

**Current release gate:** do not start gameplay implementation (GitHub issues #10–#15)
until the Central Lahore preview has been visually tested in Roblox Studio and explicitly
approved by the project owner. Keep PR #8 open and unmerged until then.

### 1a. Map / location setup (configured, runtime spawn pad, standalone preview place)

The retired blockout coordinates were replaced with real Central Lahore preview
positions (0.5 studs per metre, preview ground top at Y = 0):

| Item | Config | Value |
| --- | --- | --- |
| Spawn pad position | `GameConfig.Map.SpawnPosition` | `(-2685.05, 3, 1747.29)` — Multan Road, about 39 studs west of Chauburji |
| Spawn pad facing | `GameConfig.Map.SpawnYaw` | `-2.1854` rad — faces east along Multan Road toward the delivery office |
| Spawn pad size/name | `GameConfig.Map.SpawnPadSize` / `SpawnName` | `8 × 0.5 × 8` studs / `LahoreSpawn` |
| Delivery terminal position | `GameConfig.Missions.Delivery.TerminalPosition` | `(-2615.38, 3, 1796.45)` — Multan Road, about 46 studs east of Chauburji, about 85 studs from spawn |
| Ground bounds | `GameConfig.Map.GroundBounds` | X `-4480..3480`, Z `-3920..4580` |
| Map scale | `GameConfig.Map.StudsPerMetre` | `0.5` |

Expected runtime behaviour:

- When `Workspace.LahoreCentralPreview` exists with its `Ground` folder, `Main` creates
  or reuses `Workspace.PlayerSpawns.LahoreSpawn` (`SpawnLocation`, neutral, enabled) on
  Play and logs `[PakistanLife] Lahore spawn pad ready on Multan Road near Chauburji at
  ...`. Save the place in Studio if you want a manually imported preview to persist
  between sessions.
- The standalone `PakistanLife-LahorePreview.rbxl` already contains the preview models and
  the pre-placed `Workspace.PlayerSpawns.LahoreSpawn` pad. `Main` reuses that pad and
  re-applies the same configuration on Play.
- When the preview has not been imported, `Main` logs that the configured spawn pad was
  skipped and Play uses Roblox's default spawn; it does not place a pad over empty space.
- The delivery terminal is still only created by `MissionService` when a Studio-owned
  `Workspace.World` exists. In the preview-only place, Output shows the expected
  `MissionService could not find Workspace.World` warning while the release gate is active.
- `python -m unittest discover -s tests -p "test_*.py" -v` checks the location constants
  against the generated roads, building proxies and landmark footprints (11 tests).

The standalone preview place and its static verification can be rebuilt without Roblox
Studio:

```powershell
cd C:\Users\Administrator\PakistanLife
rojo build default.project.json -o "$env:TEMP\PakistanLife-base.rbxl"
lune run tools/roblox/build_lahore_place.luau "$env:TEMP\PakistanLife-base.rbxl" "PakistanLife-LahorePreview.rbxl" .
lune run tools/roblox/verify_lahore_place.luau "PakistanLife-LahorePreview.rbxl"
```

The verifier checks 4,500 road segments, 500 places, 5,912 building proxies, 50 landmarks,
20 colliding ground tiles, exactly one `LahoreSpawn` at the configured position, the
embedded script modules, and the absence of `Workspace.World`. It is a file check, not a
Studio Play test or owner visual approval.

### 1b. Studio place settings (manual — Rojo does not manage these)

Rojo never maps `Workspace` or place-level settings, so set them in Roblox Studio:

| Where | Setting | Value |
| --- | --- | --- |
| Experience settings | Name / visibility / player limit | `Pakistan Life`, **private**, `12` players |
| Avatar settings | Rig type | `R15` |
| Experience settings → Devices | Supported devices | Computer + Mobile |
| `Workspace` properties | `StreamingEnabled` | `true` |
| `Workspace` properties | `Gravity` | `196.2` |
| `Workspace` properties | `FallenPartsDestroyHeight` | `-500` |
| `StarterGui/MainHUD` (Rojo-managed) | `ResetOnSpawn` / `IgnoreGuiInset` / `DisplayOrder` | `false` / `false` / `10` — applied by the `HUD` LocalScript at runtime; verify after Play |

Expected Explorer hierarchy after connecting Rojo and running the two preview importers
from `studio-tools/` (or after opening the standalone `PakistanLife-LahorePreview.rbxl`,
which already has the preview models and `PlayerSpawns/LahoreSpawn` embedded):

```text
Workspace
├── LahoreCentralPreview            (preview only; created by ImportLahoreCentralCityPreview.lua)
│   ├── Ground
│   ├── MajorRoads
│   ├── ImportantPlaces
│   └── Buildings
├── LahoreCentralLandmarksPreview   (preview only; created by ImportLahoreCentralLandmarksPreview.lua)
│   └── Landmarks
├── Vehicles                        (created by Main at runtime)
├── PlayerSpawns                    (created by Main at runtime; already present in the standalone preview file)
│   └── LahoreSpawn (SpawnLocation) (created by Main when preview Ground exists, or reused from the standalone preview file)
└── World                           (only if the Studio place already owns one; never created by code)

ReplicatedStorage
├── Remotes
│   └── EconomyUpdate (RemoteEvent)
└── Shared
    ├── GameConfig (ModuleScript)
    ├── GeneratedLahoreCentral (Index, Roads, Places)
    ├── GeneratedLahoreCentralBuildings (Buildings)
    └── GeneratedLahoreLandmarks (Landmarks)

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

Do not paste the scripts manually into Studio if Rojo is connected: duplicate copies under
other paths would run twice. The Rojo-managed `ServerScriptService/Server` folder is the
single location expected by this project.

### 2. Review existing Studio scripts before the first sync

The Rojo mapping creates or replaces these instances when connected:

- `ReplicatedStorage/Shared/GameConfig`
- `ReplicatedStorage/Remotes/EconomyUpdate`
- `ServerScriptService/Server` (and its children `Main`, `PlayerDataService`, `MissionService`, `LahoreCentralImporter`, `LahoreLandmarkImporter`)
- `ReplicatedStorage/Shared` and its generated preview data folders
- `StarterGui/MainHUD` (and its child `HUD`)

The local Luau files in this repository are the single source of truth. If the Studio
place already contains older scripts with these exact paths, copy their code into the
matching local files or move the old Studio copies to a backup folder before connecting.
Do not keep two competing copies of the same service.

**Workspace is not part of `default.project.json`**, so connecting Rojo will not delete or
replace Lahore terrain, roads, buildings, props or spawn locations.

### 3. Connect Rojo in Roblox Studio

```powershell
cd C:\Users\Administrator\PakistanLife
rojo serve
```

Expected: `Rojo server listening on localhost:34872` (or similar).

1. Restart Roblox Studio if the Rojo plugin was installed during this setup.
2. Open the Lahore place.
3. Open the **Rojo** plugin, ensure the address is `localhost:34872`, and click **Connect**.
4. Compare the Explorer tree with the expected tree in `README.md`.
5. Check the Output window for Luau errors before pressing Play.

### 4. DataStore access for persistence

`PlayerDataService` saves profiles in the DataStore `PakistanLife_Profiles_v1`. Roblox
Studio requires API access for DataStore calls:

- Enable **Game Settings → Security → Enable Studio Access to API Services** on a published test place, or publish a private development place for persistence testing.
- Without DataStore access in Studio, loads fail after three retries and the player gets a **session-only** profile: everything works for playtesting, Output warns that progress will not be saved, and nothing is written to DataStore.
- On a live server a failed load creates no profile and the HUD shows **Account data unavailable**. This is intentional: the service refuses to overwrite cloud data after a failed load.

### 5. GitHub

The GitHub repository is `https://github.com/farooqyousaf2025/PakistanLife` (remote
`origin`). `main` holds the baseline; work happens on feature branches and draft pull
requests. The remote preview branch is `feature/lahore-central-buildings-preview` (PR
#18), built on the Central Lahore roads/places branch from PR #8. Branch
`feature/lahore-map-setup` adds the real Lahore location configuration and standalone
offline-built preview place on top of that preview branch; it is pushed to `origin` with
draft PR #19 targeting the preview branch. Both PRs remain open and unmerged.

Open pull requests, the preview release gate (#16/#17) and the blocked gameplay stages
(#10–#15) are tracked in GitHub Issues. Do not merge PR #8/#18/#19, start gameplay work,
publish the experience, or push credentials without the project owner's explicit
approval.

Never commit Roblox cookies, passwords, API keys or `.env` files.
