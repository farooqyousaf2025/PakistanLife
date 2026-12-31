# Pakistan Life — Approved Architecture

Status: **Approved 2026-12-26**. This document records the agreed design. It is not a
claim that every proposed system is already implemented.

## 1. Approved project settings

| Setting | Decision | Implication |
| --- | --- | --- |
| Development approach | **Roblox Studio + OpenCode** (ChatGPT optional second opinion) | Studio owns maps, terrain, GUI layout and playtesting; OpenCode owns Luau, Rojo, Git and docs. |
| Map creation | **Real geographic layout, simplified Roblox terrain** | Major roads and landmarks follow Lahore's real layout, using OpenStreetMap or public datasets under their licences, converted into stylized low-detail geometry. No exact architectural replicas in Milestone 1. |
| Game ownership | **User's personal Roblox account** | The experience, assets and GitHub repository remain under the owner's control. |
| Target devices | **PC + Mobile** | Windows PC, Android and iOS phones and tablets. Milestone 1 acceptance is tested on PC and mobile, including touch controls and responsive UI. |
| Experience model | **One Roblox experience, multiple regional places** | Lahore is the first playable place. Other regions are added as separate places later. |
| Workspace management | **Roblox Studio only** | Rojo does not map Workspace. Terrain, buildings, roads and streaming settings are never overwritten by a Rojo sync. |

## 2. Regional architecture

```text
Pakistan Life (one Roblox experience)
│
├── Lahore                    Phase 1 — first playable region
├── Islamabad / Rawalpindi    Phase 2
├── Karachi                   Phase 3
├── Peshawar                  Phase 4
├── Quetta                    Phase 5
├── Northern Pakistan         Phase 6 — Hunza, Skardu, Swat, AJK
└── Remaining regions         Phase 7 — Multan, Faisalabad and others
```

Shared across all regional places:

- Player profiles and virtual PKR through the experience's DataStores.
- Server-side validation, reward rules and ownership records.
- TeleportService for intercity travel.
- Shared Luau modules and configuration.

### Regional travel rules

- Each region is a separate place inside the same Roblox experience; DataStores are
  scoped to the experience, not to an individual place.
- Regional travel is **not part of Milestone 1**. It is implemented only after at least
  two regional places exist and the owner approves publishing them.
- Destination place IDs are selected by server code, never by an arbitrary value sent
  from a client.
- Before a teleport, the source server saves the profile. The destination server reloads
  it from DataStore. Cash, inventory, owned properties, businesses, jobs and rewards are
  never trusted from `TeleportData`.
- Travel implementation must handle failed teleports, player leaving mid-travel and
  duplicate-session protection.

## 3. Service boundaries

### Current implementation

| File | Rojo path | Role |
| --- | --- | --- |
| `src/shared/GameConfig.lua` | `ReplicatedStorage/Shared/GameConfig` | Shared city, economy, mission and map rules |
| `src/server/PlayerDataService.lua` | `ServerScriptService/Server/PlayerDataService` | Server-only profile persistence (schema v2), migration/sanitising and the `leaderstats.PKR` wallet display |
| `src/server/MissionService.server.lua` | `ServerScriptService/Server/MissionService` | Neon green `LahoreDeliveryOffice` terminal with `ProximityPrompt` inside a Studio-owned `Workspace.World.MissionPoints`; server checks distance, profile and 30-second cooldown, then credits `PKR 500`. Logs a warning and creates nothing when `Workspace.World` is absent (current preview-only place) |
| `src/server/LahoreCentralImporter.lua` | `ServerScriptService/Server/LahoreCentralImporter` | Builds `Workspace.LahoreCentralPreview` only: ground tiles, roads (budget spread over an 8×8 grid and prioritised by road class), important places and building massing proxies |
| `src/server/LahoreLandmarkImporter.lua` | `ServerScriptService/Server/LahoreLandmarkImporter` | Builds `Workspace.LahoreCentralLandmarksPreview` only: 50 landmark archetype models; heights are visual estimates |
| `src/server/Main.server.lua` | `ServerScriptService/Server/Main` | Starts player data, creates missing `Workspace.Vehicles` / `Workspace.PlayerSpawns` folders without replacing existing instances, and creates the runtime `Workspace.PlayerSpawns.LahoreSpawn` pad at the configured Chauburji/Multan Road position when `Workspace.LahoreCentralPreview.Ground` exists; never creates or modifies `Workspace.World` |
| `src/client/HUD.client.lua` | `StarterGui/MainHUD/HUD` | Reads `leaderstats.PKR`, shows `LAHORE | PAKISTAN`, delivery notifications, hides the overlapping default player list and scales for phone screens |

The legacy procedural `LahoreWorldGenerator` was removed on 2026-12-27. The active map
pipeline is the Central Lahore preview (`docs/LAHORE_CENTRAL_PREVIEW.md`): Overture roads,
places and building proxies plus the 50-landmark preview. Gameplay implementation (issues
#10–#15) remains blocked until the preview passes Studio validation and owner approval.

The current delivery prototype is a **physical green terminal** at
`GameConfig.Missions.Delivery.TerminalPosition` inside `Workspace.World.MissionPoints`.
`EconomyUpdate` is server-to-client only: `MissionService` fires read-only
`DeliveryCompleted` / `DeliveryCooldown` notifications, and clients have no remote action
to request money. Pickup/drop-off checkpoints can replace the single terminal once their
Lahore map coordinates are fixed.

### Planned evolution

Systems are introduced when their feature is built. No empty placeholder scripts or
remotes are created in advance.

| Domain | Planned server code | Planned remote | Introduced when |
| --- | --- | --- | --- |
| Economy | `Services/EconomyService.lua` | `EconomyRemote` | A second transaction type needs a shared, idempotent wallet API. `PlayerDataService` remains the only persistence layer. |
| Vehicles | `Services/VehicleService.lua` | `VehicleRemote` | Basic car and motorcycle ownership, spawning and garages. |
| Jobs & missions | `Services/JobService.lua`, `Systems/MissionSystem.lua` | `JobRemote` | Taxi, bus, emergency and other jobs join delivery. |
| Properties | `Services/PropertyService.lua` | `PropertyRemote` | House/shop purchase, rent and ownership. |
| Police & emergency | `Services/PoliceService.lua` | Existing job remote or a dedicated remote | Police, hospital and emergency gameplay. |
| Transport | `Services/TransportService.lua`, `Systems/TravelSystem.lua` | Server-owned travel requests | Buses, trains, airports and regional travel. |
| Businesses | `Systems/BusinessSystem.lua` | Business/job remote when needed | Player-owned shops, restaurants and income. |

Client growth follows the same rule: `StarterPlayerScripts` scripts such as
`ClientMain`, `Controls`, `MapController` and `UIController`, plus separate `StarterGui`
screens, are added only when a feature needs them.

Rules for every new service and remote:

- The server derives the player from the `RemoteEvent` connection, never from a payload.
- Every action is checked against an allowlist, type-checked, rate-limited and validated
  against server state.
- A single service owns each piece of state. Duplicate services or parallel wallet writes
  are not allowed.
- Moving a file to a new `Services/` path requires updating `default.project.json`,
  `require` paths and tests in the same change.
- UI scripts only present state and send requests; they never grant money or ownership.

## 4. Player profile evolution

The DataStore `PakistanLife_Profiles_v1` stores schema v2 profiles:

```lua
{
    Cash = 5000,
    Bank = 0,
    Level = 1,
    Experience = 0,
    OwnedVehicles = {},
    OwnedProperties = {},
    Businesses = {},
    Job = "Unemployed",
    Inventory = {},
    MissionsCompleted = 0,
    LastDeliveryCompletedAt = 0,
    SchemaVersion = 2,
}
```

Schema v1 used lowerCamelCase keys (`cash`, `missionsCompleted`,
`lastDeliveryCompletedAt`, `schemaVersion`). Loading migrates them in place: v2 key first,
legacy v1 key as fallback. The same store name is kept so existing v1 data is not orphaned.

`Bank`, `Level`, `Experience`, ownership collections, `Job` and `Inventory` are reserved
profile fields only. No gameplay system reads or writes them yet; they are validated and
preserved during load/save so future systems can be added without another data loss.

Rules for schema changes:

- Increase `SchemaVersion` and add a migration that fills new fields without erasing
  existing balances.
- Sanitize every field loaded from DataStore (types, ranges, bounded collection copies).
- Never replace unexpected non-table cloud data with defaults; skip the session instead.
- Never accept a whole profile table from a client.
- Reward operations must be idempotent so retries or duplicate requests cannot pay twice.
- Saving keeps retries and must not overwrite cloud data after a failed initial load.
- In Studio only, a failed DataStore load falls back to a session-only profile that is
  never saved; live servers do not use this fallback.

## 5. Lahore and Workspace

The Studio-side target layout for the first region is:

```text
Workspace/
├── World/
│   ├── Lahore/
│   │   ├── Terrain/
│   │   ├── Roads/
│   │   ├── Buildings/
│   │   ├── Landmarks/
│   │   └── SpawnPoints/
│   └── Transport/
├── Vehicles/
└── Interactables/
```

Planned Lahore areas from the design proposal:

| Area | Gameplay purpose |
| --- | --- |
| Badshahi Mosque | Historical landmark |
| Minar-e-Pakistan | Main tourist attraction |
| Mall Road | City driving |
| Liberty Market | Shopping and businesses |
| Gulberg | Modern residential and commercial area |
| DHA | Houses and property |
| Lahore Railway Station | Public transport |
| Allama Iqbal International Airport | Flights and airport missions |
| Police Station | Police jobs |
| Hospital | Emergency services |

Current local map state (preview phase; the legacy procedural blockout was removed):

- `Main.server.lua` starts `PlayerDataService` and ensures the top-level
  `Workspace/Vehicles` and `Workspace/PlayerSpawns` folders exist (creating them only when
  missing). When `Workspace.LahoreCentralPreview.Ground` exists it creates or reuses the
  `Workspace/PlayerSpawns/LahoreSpawn` `SpawnLocation` at the configured real Lahore
  position on Multan Road near Chauburji `(-2685.05, 3, 1747.29)`; without the preview it
  logs a diagnostic and creates no pad. It never creates, deletes or modifies
  `Workspace.World`.
- Configured real location data: `GameConfig.Map` holds the 0.5 studs/metre scale,
  ground bounds `X -4480..3480`, `Z -3920..4580`, spawn name/position/yaw/pad size and
  `Chauburji` reference landmark; `GameConfig.Missions.Delivery.TerminalPosition` is
  `(-2615.38, 3, 1796.45)` on Multan Road about 46 studs east of Chauburji. Both points
  lie on rendered primary-road segments and are verified against building proxies and
  landmark footprints by `tests/test_lahore_location_config.py`.
- Roblox Studio place settings that Rojo does not manage: `Workspace.StreamingEnabled = true`,
  `Gravity = 196.2`, `FallenPartsDestroyHeight = -500`, R15 avatars, Computer + Mobile
  devices, private development place and 12-player server size.
- Active preview hierarchy (created on demand by the Studio tools/importers, or embedded
  in the standalone preview place):
  `Workspace.LahoreCentralPreview/{Ground, MajorRoads, ImportantPlaces, Buildings}` and
  `Workspace.LahoreCentralLandmarksPreview/Landmarks`.
- `PakistanLife-LahorePreview.rbxl` is a generated standalone preview place built offline
  with `tools/roblox/build_lahore_place.luau` (Lune) and checked statically with
  `tools/roblox/verify_lahore_place.luau`. It contains the Rojo-built script tree, both
  preview models and the pre-placed `PlayerSpawns/LahoreSpawn` pad, but no
  `Workspace.World`. It does not replace `PakistanLife.rbxl` or any Studio-owned place.
  Asset generation stays outside Rojo; `default.project.json` still never maps
  `Workspace`.
- The preview importers touch only their own named preview models. `Workspace.World` is
  preserved untouched, and `MissionService` only creates the delivery terminal when a
  Studio-owned `Workspace.World` already exists.
- Preview data uses real Lahore coordinates from Overture Maps at 0.5 studs per metre.
  Terrain, river/water and final production terrain remain future work; the preview itself
  must be visually approved in Studio before gameplay implementation starts.

Streaming rules:

- Enable `Workspace.StreamingEnabled` in Roblox Studio and test it on low-memory mobile
  devices before expanding the city.
- Use Model streaming settings where needed so landmark and road groups stream cleanly.
- Server interactions are validated by the server using server-side positions. Client
  scripts must handle parts not yet being streamed in.
- Rojo must continue to exclude `Workspace` from `default.project.json`.

## 6. Milestone 1 status

| Task | Status |
| --- | --- |
| Roblox experience | Existing owner-created experience; OpenCode must not create or publish it |
| Project structure and Rojo mapping | Local baseline complete; Central Lahore preview importers and generated modules mapped; legacy `LahoreWorldGenerator` removed |
| Shared config, schema v2 player data, PKR economy, delivery terminal, HUD | Implemented locally; Studio runtime tests pending; delivery terminal requires a Studio-owned `Workspace.World` |
| Central Lahore map preview (release gate) | Overture roads/places, building massing proxies and 50-landmark preview implemented and generated locally; standalone `PakistanLife-LahorePreview.rbxl` built and statically verified offline; Studio visual validation and owner approval pending (issues #16/#17) |
| Lahore terrain and detailed landmarks | Not started; preview models only, terrain pipeline tools present |
| Player spawn and character | Real spawn pad configured on Multan Road near Chauburji, pre-placed in the standalone preview place and created or reused at runtime when the preview ground exists; Studio Play verification, full character lifecycle/respawn handling and owner map approval pending |
| Basic driveable car | Not started — next code priority after verification |
| Basic motorcycle | Not started |
| Multiplayer testing | Pending Studio Local Server test with 2 players |
| Mobile and performance testing | Pending Studio device emulator and streaming checks |

See [`../tests/TESTING.md`](../tests/TESTING.md) for the test checklist and
[`SETUP.md`](SETUP.md) for Studio connection steps.

## 7. Roadmap

1. **Phase 1 — Lahore Prototype:** map, roads, landmarks, multiplayer, vehicles, jobs baseline.
2. **Phase 2 — Player Systems:** accounts, bank, inventory, progression, jobs and missions.
3. **Phase 3 — City Simulation:** property, businesses, police, hospitals and emergency services.
4. **Phase 4 — Transport Network:** buses, trains, airports, flights and intercity travel.
5. **Phase 5 — Pakistan Expansion:** Islamabad/Rawalpindi, Karachi, Peshawar, Quetta and Northern Pakistan.
6. **Phase 6 — Commercial Release:** monetisation, optimisation, testing, marketing and launch.

Not started until their phase: regional places, `TeleportService` travel, empty service
folders, remote renames and multi-checkpoint delivery routes.
