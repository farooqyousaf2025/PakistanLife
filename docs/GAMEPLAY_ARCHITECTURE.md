# Pakistan Life — Gameplay Architecture (Planning Only)

## Status and scope

This document defines the proposed gameplay architecture for Pakistan Life. It is a planning/specification artifact only: it does **not** implement gameplay systems, change Roblox place files, or modify the map.

**Development gate:** Central Lahore map preview must first be imported into Roblox Studio, visually inspected, validated for scale/orientation/coverage/performance, and explicitly approved by the project owner. Until that approval, gameplay implementation remains on hold.

**Map safety rule:** Never replace, clear, rename, or otherwise mutate `Workspace.World` as part of preview or gameplay work. The Central Lahore preview remains isolated under its own preview model until approval.

## Product direction

Pakistan Life is a multiplayer, open-world life simulation set in a recognizable Pakistani urban environment. The first playable release should prioritize a stable core loop over a large collection of unfinished features:

1. Join the experience and spawn safely.
2. Explore the city and discover useful places.
3. Earn and spend in-game currency through simple activities.
4. Acquire and use a basic vehicle.
5. Save progress and return without losing legitimate progress.

Initial gameplay should be modular so that jobs, housing, services, and social systems can be added without rewriting the player-data or economy foundations.

## Architecture principles

- **Server authoritative:** the server validates money, inventory, ownership, job rewards, vehicle spawning, and persistent state. The client requests actions; it never decides trusted outcomes.
- **Data-driven configuration:** prices, reward amounts, vehicle definitions, job settings, and progression thresholds live in shared configuration modules, not scattered through scripts.
- **Service boundaries:** each major domain has a server service with a narrow public API.
- **Client presentation only:** UI, input, camera, local effects, and non-authoritative previews run on the client.
- **Persistence resilience:** use versioned player data, safe defaults, bounded retries, and controlled saving. Never overwrite valid stored data with an unvalidated default after a load failure.
- **Map independence:** gameplay services refer to stable world interaction tags/IDs and configured spawn locations, not fragile assumptions about generated map instance names.
- **Mobile-first controls:** essential actions must work on touch screens as well as keyboard/controller.
- **Incremental delivery:** ship and test one vertical slice at a time.

## Proposed Roblox project layout

```text
src/
  client/
    Controllers/
      PlayerController.client.lua
      InteractionController.client.lua
      VehicleController.client.lua
    UI/
      HUD/
      Menus/
      Screens/
  server/
    Main.server.lua
    Services/
      PlayerDataService.lua
      CharacterService.lua
      EconomyService.lua
      InventoryService.lua
      InteractionService.lua
      VehicleService.lua
      JobService.lua
      HousingService.lua
      ModerationService.lua
  shared/
    Config/
      GameConfig.lua
      EconomyConfig.lua
      VehicleConfig.lua
      JobConfig.lua
    Types/
    Utilities/
  remotes/
    (created/validated by a dedicated remote bootstrapper)
studio-tools/
  (manual Studio validation and setup utilities)
docs/
  GAMEPLAY_ARCHITECTURE.md
```

This is a target layout, not a request to create these scripts now. Keep the existing repository conventions where they are sound; do not perform a broad folder migration just to match this diagram.

## Service responsibilities

| Domain | Server responsibility | Client responsibility |
|---|---|---|
| Player / character | Validate character lifecycle, spawn eligibility, and safe respawn | Character presentation, input, camera |
| Player data | Load, validate, migrate, and save profile data | Display permitted profile fields |
| Economy | Validate balances and execute atomic transactions | Wallet and transaction UI |
| Inventory | Validate item grants, use, and capacity | Inventory UI and item selection |
| Interaction | Validate distance, target, cooldown, and permissions | Nearby prompts and interaction feedback |
| Vehicles | Validate ownership, spawn points, seat access, and despawn rules | Driving input, camera, vehicle HUD |
| Jobs | Validate job state, objectives, cooldowns, and rewards | Job selection and objective display |
| Housing | Validate ownership, access, purchases, and furnishing limits | Property and furnishing UI |
| Moderation | Enforce server-side rate limits and report workflows | Report interface and user feedback |

Each service should expose a small, documented API. Avoid circular service dependencies. A bootstrap script should initialize services in a deterministic order and fail clearly if a required dependency is unavailable.

## Player profile — proposed version 1

Persist only data required for the first release. A proposed logical schema:

```lua
{
    schemaVersion = 1,
    cash = 500,
    bank = 0,
    inventory = {},
    ownedVehicles = {},
    selectedVehicleId = nil,
    ownedProperties = {},
    activeJob = nil,
    statistics = {
        playTimeSeconds = 0,
        jobsCompleted = 0
    },
    settings = {
        musicEnabled = true,
        effectsEnabled = true
    }
}
```

The values above are design defaults for discussion, not finalized balancing decisions. The implementation must validate types, ranges, table sizes, and identifiers on load and before save. Add migrations when the schema changes. Keep session-only state (temporary job progress, current vehicle instance, interaction cooldowns) out of persistent profile data unless there is a clear recovery requirement.

## Economy and transaction rules

- All currency changes go through one server-side EconomyService transaction API.
- A transaction must validate the player profile, amount, reason, and relevant ownership/state before changing balances.
- Reject negative, non-finite, excessively large, or malformed amounts.
- Use integer currency units.
- Do not trust a client-provided reward, price, balance, item identifier, or completion flag.
- Record a bounded transaction history for debugging and abuse investigation; do not store an unbounded event log in the player profile.
- Purchases must be all-or-nothing: validate, debit, grant, and persist safely with clear failure handling.
- Define starting cash, prices, wages, and rewards only after a first playable economy test.

## Remote communication and security

Use a small, documented set of RemoteEvents/RemoteFunctions grouped by domain. Validate every client request on the server:

1. Is the requested action allowed in the current game state?
2. Is the target a valid server-known object or identifier?
3. Is the player close enough to interact?
4. Is the player eligible and does the player own the required item/vehicle/property?
5. Is the request within rate and cooldown limits?
6. Are all numeric and string inputs within strict bounds?

Never expose a remote that lets clients set cash, award themselves items, declare a job complete, claim vehicle ownership, or write arbitrary profile fields. Add server-side rate limiting and structured rejection reasons. Do not treat client-side UI hiding as security.

## Player experience and progression

### First-session flow
1. Load profile and show a clear loading state.
2. Spawn at a configured safe spawn.
3. Show a concise mobile-friendly HUD with cash, interaction prompt, and map/navigation entry point.
4. Teach one basic interaction.
5. Offer one short introductory earning activity.
6. Save and confirm progress without interrupting play.

### Initial HUD
- Cash balance
- Contextual interaction prompt
- Job/objective indicator when active
- Vehicle speed/fuel panel only while using a vehicle
- Menu entry points for inventory, map, settings, and profile

Keep the screen uncluttered on small Android displays. Provide large touch targets, safe-area spacing, and a way to dismiss menus.

## Proposed implementation sequence (after map approval)

| Stage | Deliverable | Acceptance criteria |
|---|---|---|
| 0 | Map preview approval | Correct Central Lahore placement, 0.5 studs/metre scale, acceptable visual quality and performance; owner explicitly approves |
| 1 | Character lifecycle and safe spawn | Join, spawn, death/respawn, and leave work without breaking existing world content |
| 2 | Versioned player data | New and returning profiles load; validation and migration tests pass; failed loads never overwrite good data |
| 3 | HUD and interaction framework | Touch and keyboard interaction; server validates range, target, and cooldown |
| 4 | Economy and one simple activity | Server-authoritative rewards and purchases; invalid remote requests rejected |
| 5 | One owned vehicle | Server validates ownership and spawn; mobile driving controls are usable |
| 6 | One starter job | Job lifecycle, objectives, payout, cooldown, and reconnect behavior tested |
| 7 | Basic housing | One property purchase/access loop with server-side ownership checks |
| 8 | Additional jobs, services, and social play | Add only after core loops are stable and monitored |

Do not start Stage 1 until Stage 0 has passed and the map is explicitly approved.

## Testing and release gates

For each vertical slice, test:
- Studio solo and multi-client sessions.
- Mobile touch input and small-screen UI.
- Player join/leave, death, respawn, and reconnect.
- Invalid, repeated, out-of-range, and spoofed remote requests.
- DataStore unavailable, throttled, or returning malformed data.
- Server shutdown and save failure handling.
- Performance with a realistic number of players and active world objects.

Use test profiles or a separate test place for destructive persistence tests. Never test wipe/reset behavior against live player data.

## Decisions still open

These are intentionally not assumed:
- Final game modes and role-play rules.
- Starting cash, currency name, prices, salaries, and reward balance.
- Vehicle roster, fuel/repair mechanics, and ownership model.
- Job roster and whether emergency-service roles are public or whitelist-based.
- Property acquisition, rent, and furnishing limits.
- Voice/chat policy and moderation requirements.
- DataStore retention, analytics, and monetization approach.

## Immediate next action

Complete the Central Lahore preview review first. Once the owner approves the preview, convert Stage 1 into a small implementation task and proceed sequentially. This document alone does not authorize gameplay code changes or map replacement.
