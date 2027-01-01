# Changelog

All notable changes to Pakistan Life are recorded in this file.

## [Unreleased] - 2026-12-26

Milestone 1 implementation pass (Lahore prototype scripts):

### Geographic UC 1 map update (2027-01-01)

- Added a Shahdara boundary GeoJSON extracted from the 2017 ALHASAN Systems UC dataset and
  labeled it provisional: its source does not identify an official UC number.
- Added a dated OpenStreetMap/Overpass snapshot and a server-side data module containing
  boundary-clipped roads, place features, park/water outlines and building footprints.
- Replaced the schematic road-grid seeder with a manual Studio importer. It preserves any
  existing UC 1 map, creates a map-data attribution sign and does not run at server startup.
- Added a repeatable visible-feature layer for existing UC 1 imports, with stronger
  height-unknown building-footprint outlines and longer-range labels for mapped places,
  parks and water features. Fresh imports use the same improved labels and outlines
  directly, without duplicate overlay geometry.
- Added real map coordinates for the spawn and delivery terminal near Shahdara Lari Ada.
- Building footprints with no mapped height/floor data remain outlines with unknown height;
  no exact building volumes are invented.
- Documented source data and ODbL attribution in `assets/maps/README.md`.

### Added

- Initial Studio map seeder used a schematic Shahdara / Ravi Town blockout; it has since
  been replaced by the source-grounded importer documented above.
- Server-authoritative prototype car and motorcycle spawning with capped throttle and
  steering input, 2-second spawn cooldown and PC/mobile controls.
- Neon green `LahoreDeliveryOffice` terminal with a PC/mobile `ProximityPrompt` in
  `Workspace.World.MissionPoints`.
- Schema v2 player profile with `Bank`, `Level`, `Experience`, `OwnedVehicles`,
  `OwnedProperties`, `Businesses`, `Job`, `Inventory`, `MissionsCompleted`,
  `LastDeliveryCompletedAt` and `SchemaVersion`; schema v1 data is migrated in place and
  every field is validated. Studio-only session fallback when DataStore is unavailable.

### Changed

- `GameConfig` now carries the Milestone 1 spec settings: `GameName`, `StartingCity`,
  `Currency`, `StartingCash`, `MaxPlayers`, delivery reward `500`, cooldown `30`, UC 1
  map footprint `2,900`, default road width `7`, spawn position and location display data.
- `MissionService` no longer accepts `RequestState` / `StartDelivery` from clients. The
  delivery is triggered at the physical terminal; the server checks distance, profile and
  the persisted 30-second cooldown before crediting `PKR 500`. `EconomyUpdate` is now
  strictly server-to-client.
- `PlayerDataService` publishes cash through `leaderstats.PKR` and applies delivery
  rewards with `ApplyDeliveryReward`.
- `HUD` reads cash from `leaderstats.PKR`, shows `LAHORE | UC 1: SHAHDARA`, displays delivery
  notifications, hides the default Roblox player list (which overlapped the card in Studio
  Play testing) and scales down on narrow phone screens. It sends no requests to the server.
- `PlayerDataService` now acquires its DataStore lazily inside `pcall`. Previously
  `GetDataStore` threw at module load on an unpublished local place, which stopped
  `Main` and `MissionService` from loading; the Studio session-only fallback now works
  as documented.
- `Main` starts `PlayerDataService` and creates missing `Workspace.Vehicles` and
  `Workspace.PlayerSpawns` folders without replacing existing instances. Map generation
  stays a manual Studio operation.
- Updated `README.md`, `docs/ARCHITECTURE.md`, `docs/SETUP.md` and `tests/TESTING.md`,
  including the manual Studio place settings (streaming, gravity, R15, private place).

### Remaining

- Official UC 1 number/boundary verification and surveyed height data.
- Individual UC travel; it will be enabled when another UC-specific destination place and
  map exist. No other UC or placeholder destination is generated.
- Paid vehicle ownership and garage systems.
- Full 3D building models and complete map-feature coverage.
- Session locking and other production-hardening beyond the current retry/sanitise layer.

## [0.1.0] - 2026-12-26

### Added

- Initial OpenCode and Rojo workspace structure.
- `AGENTS.md` project instructions.
- `default.project.json` Rojo mapping for shared, server and client scripts.
- Initial Luau baseline for player data, PKR economy, delivery missions and HUD.
- Rokit `1.2.0` toolchain with Rojo `7.8.1`, and the official Rojo `7.8.1` Studio plugin.
- Setup, testing and security checklists in `docs/SETUP.md` and `tests/TESTING.md`.
- Approved architecture decisions recorded in `AGENTS.md`, `README.md` and `docs/ARCHITECTURE.md`:
  regional places in one experience, simplified real-layout Lahore, personal-account ownership, PC + Mobile target, and phased service growth.
- Milestone 1 scope updated to include basic car and motorcycle prototypes plus PC/mobile performance checks.
