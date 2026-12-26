# Pakistan Life — Setup Status

Last updated: 2026-12-26

## Completed on this machine

- `C:\RobloxProjects\PakistanLife` created as an isolated workspace. No other project was modified.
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

No `.rbxl` place file exists in `C:\RobloxProjects\PakistanLife` yet. The existing
Lahore map remains untouched inside Roblox Studio.

1. Open the existing Pakistan Life experience in Roblox Studio.
2. Choose **File → Save to File As…** and save a backup as `C:\RobloxProjects\PakistanLife\PakistanLife.rbxl` (or another backup location outside the Rojo-managed folders).
3. Confirm the backup opens correctly before connecting Rojo.

If the place has no `Workspace.World` at all, `Main` generates a simple procedural Lahore
blockout (roads, placeholder buildings, three landmark blocks, a spawn pad and an open
plot for the delivery terminal). If `Workspace.World` already exists, it is preserved.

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

Expected Explorer hierarchy when testing from an empty place (Rojo creates the
ReplicatedStorage, ServerScriptService and StarterGui script instances; `Main`,
`LahoreWorldGenerator` and `MissionService` create the Workspace folders and terminal at
runtime):

```text
Workspace
├── World
│   ├── Roads
│   ├── Buildings
│   ├── Landmarks
│   └── MissionPoints
├── Vehicles
└── PlayerSpawns

ReplicatedStorage
├── Remotes
│   └── EconomyUpdate (RemoteEvent)
└── Shared
    └── GameConfig (ModuleScript)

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

Do not paste the five scripts manually into Studio if Rojo is connected: duplicate copies
under other paths would run twice. The Rojo-managed `ServerScriptService/Server` folder is
the single location expected by this project.

### 2. Review existing Studio scripts before the first sync

The Rojo mapping creates or replaces these instances when connected:

- `ReplicatedStorage/Shared/GameConfig`
- `ReplicatedStorage/Remotes/EconomyUpdate`
- `ServerScriptService/Server` (and its children `Main`, `PlayerDataService`, `MissionService`, `LahoreWorldGenerator`)
- `StarterGui/MainHUD` (and its child `HUD`)

The local Luau files in this repository are the single source of truth. If the Studio
place already contains older scripts with these exact paths, copy their code into the
matching local files or move the old Studio copies to a backup folder before connecting.
Do not keep two competing copies of the same service.

**Workspace is not part of `default.project.json`**, so connecting Rojo will not delete or
replace Lahore terrain, roads, buildings, props or spawn locations.

### 3. Connect Rojo in Roblox Studio

```powershell
cd C:\RobloxProjects\PakistanLife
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

The repository is initialized locally on branch `main` with the initial commit
`Initial Pakistan Life Roblox project`. The local Git identity was set from the
authenticated GitHub profile (`Farooq Yousaf <217200182+farooqyousaf2025@users.noreply.github.com>`);
change it with `git config user.name` and `git config user.email` if preferred.

No GitHub remote was created or pushed because the owner must approve uploading to a
remote repository. To create a private repository with the GitHub CLI after reviewing
the files:

```powershell
cd C:\RobloxProjects\PakistanLife
gh repo create PakistanLife --private --source . --remote origin --push
```

Never commit Roblox cookies, passwords, API keys or `.env` files.
