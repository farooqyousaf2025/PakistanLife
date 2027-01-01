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
| Experience model | **One Roblox experience, one UC per place** | Lahore UC 1 is the first playable place. Each later UC is a separate place, so one map is loaded per server. |
| Workspace management | **Roblox Studio only** | Rojo does not map Workspace. Terrain, buildings, roads and streaming settings are never overwritten by a Rojo sync. |

## 2. Regional architecture

```text
Pakistan Life (one Roblox experience)
│
├── Lahore
│   ├── UC 1                  Phase 1 — first playable place
│   ├── UC 2                  Added when its map/place is ready
│   └── ...
├── Islamabad / Rawalpindi    Later region; each UC gets its own place
├── Karachi                   Later region; each UC gets its own place
├── Peshawar                  Later region; each UC gets its own place
├── Quetta                    Later region; each UC gets its own place
├── Northern Pakistan         Hunza, Skardu, Swat and AJK
└── Remaining regions         Multan, Faisalabad and others
```

Each place runs normal Roblox servers for that single UC. Players in a server can meet and
play together; a player who travels does not replace the map for players who stay behind.

Shared across all UC and regional places:

- Player profiles and virtual PKR through the experience's DataStores.
- Server-side validation, reward rules and ownership records.
- TeleportService for per-player UC and intercity travel.
- Shared Luau modules and configuration.

### Regional travel rules

- Each region is a separate place inside the same Roblox experience; DataStores are
  scoped to the experience, not to an individual place.
- UC travel is implemented once at least two UC places exist. Intercity travel is added
  once the target regional place exists and the owner approves publishing it.
- Destination place IDs are selected by server code, never by an arbitrary value sent
  from a client.
- Before a teleport, the source server saves the profile. The destination server reloads
  it from DataStore. Cash, inventory, owned properties, businesses, jobs and rewards are
  never trusted from `TeleportData`.
- Travel implementation must handle failed teleports, player leaving mid-travel and
  duplicate-session protection.

### Union Council locations

- Each UC is its own Roblox place, and each server loads only that UC's map.
- Players travel independently to any existing UC place; normal destination-place servers
  allow them to meet and play with other users in that UC.
- Destination place IDs come from a server-owned allowlist, never arbitrary client input.
  Reload the player's profile from DataStore at the destination; TeleportData may identify
  a requested location but never carries economy or ownership state.
- The current place contains UC 1 only. Add travel destinations after their UC maps and
  places exist; do not create empty placeholders or guess place IDs.
- The initial Shahdara UC 1 selection uses the clearly provisional 2017 boundary included
  under `assets/maps/`; its published source has no verified UC number.

## 3. Service boundaries

### Current implementation

| File | Rojo path | Role |
| --- | --- | --- |
| `src/shared/GameConfig.lua` | `ReplicatedStorage/Shared/GameConfig` | Shared city, economy, mission and map rules |
| `src/server/PlayerDataService.lua` | `ServerScriptService/Server/PlayerDataService` | Server-only profile persistence (schema v2), migration/sanitising and the `leaderstats.PKR` wallet display |
| `src/server/MissionService.server.lua` | `ServerScriptService/Server/MissionService` | Neon green `LahoreDeliveryOffice` terminal with `ProximityPrompt`; server checks distance, profile and 30-second cooldown, then credits `PKR 500` |
| `src/server/Main.server.lua` | `ServerScriptService/Server/Main` | Starts player data and creates missing `Workspace.Vehicles` / `Workspace.PlayerSpawns` folders without replacing existing instances; it does not generate maps |
| `src/server/UC1MapData.lua` | `ServerScriptService/Server/UC1MapData` | OSM-derived road, place and outline geometry plus the provisional Shahdara boundary; not used to generate maps at runtime |
| `src/server/UC1WorldGenerator.lua` | `ServerScriptService/Server/UC1WorldGenerator` | One-time Studio Command Bar importer for the source-grounded UC 1 map; not called at runtime |
| `src/server/VehicleService.server.lua` | `ServerScriptService/Server/VehicleService` | Free prototype car and motorcycle spawning with server-validated, capped driving input |
| `src/client/HUD.client.lua` | `StarterGui/MainHUD/HUD` | Reads `leaderstats.PKR`, shows `LAHORE | UC 1: SHAHDARA`, delivery notifications, hides the overlapping default player list and scales for phone screens |
| `src/client/VehicleControls.client.lua` | `StarterGui/MainHUD/VehicleControls` | Spawn/despawn buttons and PC/mobile drive controls |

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
│   ├── Locations/
│   │   └── UC1/                 # The only location generated in the current place
│   │       ├── Terrain/
│   │       ├── Roads/
│   │       ├── BuildingFootprints/
│   │       ├── GreenAreas/
│   │       ├── Water/
│   │       ├── Places/
│   │       ├── Boundary/
│   │       └── SpawnPoints/
│   ├── MissionPoints/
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
| DHA | Houses and property |
| Lahore Railway Station | Public transport |
| Allama Iqbal International Airport | Flights and airport missions |
| Police Station | Police jobs |
| Hospital | Emergency services |

Current UC 1 state:

- UC 1 is the only target location for the current place. Its current import uses a 2017
  polygon labeled Shahdara, with the UC number still unverified and the boundary marked
  provisional. The source warns against legal, engineering or surveying use.
- `UC1WorldGenerator.Build()` is run manually in Studio to import clipped OSM geometry.
  The map contains road geometry, mapped place markers, green/water outlines and 16 mapped
  building footprints. Fresh imports use readable labels and highlighted outlines
  directly; upgrading an existing version-1 map adds an idempotent `FeatureVisuals`
  overlay. Footprints without OSM `height` or `building:levels` tags remain height-unknown
  and are not turned into fabricated building volumes.
- The in-game map sign credits OpenStreetMap contributors under ODbL 1.0 and identifies
  the provisional boundary source. Full source and license notes are in `assets/maps/README.md`.
- The resulting map is Studio-owned and saved in the UC 1 place; server startup does not
  generate maps. Rojo still excludes `Workspace`.
- The map generator uses a simplified local projection at approximately one stud per
  meter. Roads, boundary and feature outlines follow source geometry; the terrain is a
  flat prototype surface, not surveyed elevation data.
- No UC 2 map/place or UC travel destination exists yet. UC travel will be available once
  at least one other UC place has been created and its place ID is configured.
- Roblox Studio place settings that Rojo does not manage: `Workspace.StreamingEnabled = true`,
  `Gravity = 196.2`, `FallenPartsDestroyHeight = -500`, R15 avatars, Computer + Mobile
  devices, private development place and 12-player server size.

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
| Project structure and Rojo mapping | Local baseline complete; `Workspace` remains outside Rojo |
| Shared config, schema v2 player data, PKR economy, delivery terminal, HUD | Implemented locally; Studio runtime tests pending |
| UC 1 Lahore map and road network | Provisional Shahdara boundary and OSM import helper ready; Studio insertion and play test pending |
| UC 1 mapped locations | OSM amenities and shop points imported; coverage incomplete and placement is only as accurate as source data |
| UC 1 player spawn | Spawn point in helper; Studio runtime tests pending |
| Basic driveable car | Prototype implemented locally; Studio occupancy and movement testing pending |
| Basic motorcycle | Prototype implemented locally; Studio occupancy and movement testing pending |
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

Not started until their phase: additional regional/UC places and `TeleportService` travel,
empty service folders, remote renames and multi-checkpoint delivery routes.
