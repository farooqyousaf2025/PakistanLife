# Pakistan Life — Setup Status

Last updated: 2026-12-26

## Completed on this machine

- `C:\RobloxProjects\PakistanLife-central-clean` is the active workspace. No other project was modified.
- `AGENTS.md`, `default.project.json`, `.gitignore`, `README.md`, `CHANGELOG.md` and the required source/asset/test folders created.
- OpenCode `2.6.6` verified through `opencode.cmd --version`.
- Rokit `1.2.0` installed with `winget`; `rokit self-install` added `C:\Users\Chauhan\.rokit\bin` to the user PATH. Open a new terminal to use `rokit` and `rojo` directly.
- Rojo `7.8.1` added to `rokit.toml` and installed with Rokit.
- Rojo plugin `Rojo.rbxm` downloaded from the official `rojo-rbx/rojo` `v7.8.1` GitHub release into `C:\Users\Chauhan\AppData\Local\Roblox\Plugins\Rojo.rbxm`.

`rojo plugin install` failed because it could not find the Roblox installation registry keys on this machine. The official plugin file was placed in the Studio plugins folder instead. Restart Roblox Studio and check the Plugins tab for **Rojo**.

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
`Workspace.World`; it only starts `PlayerDataService` and ensures the top-level
`Workspace.Vehicles` and `Workspace.PlayerSpawns` folders exist. The active map pipeline
is the Central Lahore preview (`docs/LAHORE_CENTRAL_PREVIEW.md`), which writes only to
`Workspace.LahoreCentralPreview` and `Workspace.LahoreCentralLandmarksPreview`. An
existing `Workspace.World` is left untouched.

**Current release gate:** do not start gameplay implementation (GitHub issues #10–#15)
until the Central Lahore preview has been visually tested in Roblox Studio and explicitly
approved by the project owner. Keep PR #8 open and unmerged until then.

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
from `studio-tools/`:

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
├── PlayerSpawns                    (created by Main at runtime)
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
cd C:\RobloxProjects\PakistanLife-central-clean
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
requests. The current preview branch is `feature/lahore-central-buildings-preview`, which
builds on the Central Lahore roads/places branch from PR #8.

Open pull requests, the preview release gate (#16/#17) and the blocked gameplay stages
(#10–#15) are tracked in GitHub Issues. Do not merge PR #8, start gameplay work, publish
the experience, or push credentials without the project owner's explicit approval.

Never commit Roblox cookies, passwords, API keys or `.env` files.
