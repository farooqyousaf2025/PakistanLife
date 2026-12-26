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
| `src/shared/GameConfig.lua` | `ReplicatedStorage/Shared/GameConfig` | Shared economy and mission rules |
| `src/server/PlayerDataService.lua` | `ServerScriptService/Server/PlayerDataService` | Server-only profile persistence and wallet balance |
| `src/server/MissionService.server.lua` | `ServerScriptService/Server/MissionService` | Delivery mission state, server timer, reward and cooldown |
| `src/server/Main.server.lua` | `ServerScriptService/Server/Main` | Starts server services; never touches Workspace |
| `src/client/HUD.client.lua` | `StarterGui/MainHUD/HUD` | Balance, delivery status, countdown and mobile-friendly button |

The current delivery prototype is **server-timed**: it takes 20 seconds, awards
`PKR 500`, then enforces a 60-second cooldown. Physical pickup/drop-off checkpoints can
replace the timer once their Lahore map coordinates are fixed.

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

The current DataStore profile (`schemaVersion = 1`) stores:

```lua
{
    cash = 5000,
    missionsCompleted = 0,
    lastDeliveryCompletedAt = 0,
    schemaVersion = 1,
}
```

The planned profile fields, added only as their systems are built, are:

| Field | Purpose |
| --- | --- |
| `Cash` | Wallet balance used for daily purchases |
| `Bank` | Money stored in a bank account |
| `Level`, `Experience` | Player progression |
| `OwnedVehicles` | Vehicle ownership and garage data |
| `OwnedProperties` | Houses, shops and rent records |
| `Businesses` | Player-owned businesses |
| `Job` | Current job identifier, default `"Unemployed"` |
| `Inventory` | Server-validated item ownership or counts |

Rules for schema changes:

- Increase `schemaVersion` and add a migration that fills new fields without erasing
  existing balances.
- Sanitize every field loaded from DataStore (types, ranges, unknown identifiers).
- Never accept a whole profile table from a client.
- Reward operations must be idempotent so retries or duplicate requests cannot pay twice.
- Saving keeps retries and must not overwrite cloud data after a failed initial load.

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
| Project structure and Rojo mapping | Local baseline complete |
| Shared config, player data, PKR economy, delivery mission, HUD | Baseline implemented; Studio runtime tests pending |
| Lahore terrain blockout, roads and intersections | Studio-owned map; verification and road work pending |
| Lahore landmark prototypes | Pending Studio work |
| Player spawn and character | Studio-owned; verification pending |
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
folders, remote renames, physical delivery checkpoints and new profile fields.
