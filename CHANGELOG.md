# Changelog

All notable changes to Pakistan Life are recorded in this file.

## [Unreleased] - 2026-12-26

Milestone 1 implementation pass (Lahore prototype scripts):

### Added

- Central Lahore GIS preview pipeline (active map pipeline): Overture Maps extraction,
  GeoJSON/manifest validator with unit tests, CI workflows
  (`build-lahore-central.yml`, `lahore-central-validation.yml`), and generated Luau
  modules for roads, places, building massing proxies and landmarks.
- `LahoreCentralImporter.lua`: creates/replaces only `Workspace.LahoreCentralPreview`
  (ground 4x5 tiles, major roads, important places and building proxies). The 4,500-segment
  road budget is distributed over an 8x8 grid and prioritised by road class
  (motorway, trunk, primary, secondary, tertiary) so the full Central Lahore extent is
  covered instead of truncating at the start of the source order. Ground bounds were
  expanded to cover the entire generated road extent. Place labels were reduced to
  compact 130x26 px billboards with depth occlusion and a 350-stud range so 500 names
  no longer cover landmarks and the city view during Studio review.
- `LahoreLandmarkImporter.lua`: creates/replaces only `Workspace.LahoreCentralLandmarksPreview`
  with 50 landmark archetype models (footprint outlines, domes, minarets, gates, towers and
  civic blocks); heights are visual estimates, not surveys.
- `studio-tools/ImportLahoreCentralCityPreview.lua`,
  `studio-tools/ImportLahoreCentralLandmarksPreview.lua` and
  `studio-tools/ImportLahoreCentralPreview.lua` Studio Command Bar preview scripts.
- `tools/geospatial/overture_landmarks_to_luau.py`, building conversion tools, and
  `tools/elevation/prepare_lahore_heightmap.py` with its metadata schema.
- `.gitignore` now ignores `*.rbxl.lock` and Python `__pycache__`/`*.pyc`; the previously
  tracked `PakistanLife.rbxl.lock` was removed from the repository.
- Studio validation evidence for the Central Lahore preview in `docs/preview-evidence/`
  (screenshots and result notes from a clean Rojo-built place, 2026-12-27). Owner visual
  approval is still pending.

### Removed

- Legacy procedural `src/server/LahoreWorldGenerator.lua` and the world-generation call in
  `Main.server.lua`. `Workspace.World` is never created or modified by the current code;
  the preview importers only write their own preview models.

### Initial Milestone 1 pass (historical; the map generator below was later removed)

- `LahoreWorldGenerator` ModuleScript: opt-in procedural Lahore blockout (ground, main
  roads, side streets, placeholder buildings, landmark blocks, spawn pad and a clear plot
  for the delivery terminal). It only runs when `Workspace.World` is missing and never
  deletes a Studio-owned world.
- Neon green `LahoreDeliveryOffice` terminal with a PC/mobile `ProximityPrompt` in
  `Workspace.World.MissionPoints`.
- Schema v2 player profile with `Bank`, `Level`, `Experience`, `OwnedVehicles`,
  `OwnedProperties`, `Businesses`, `Job`, `Inventory`, `MissionsCompleted`,
  `LastDeliveryCompletedAt` and `SchemaVersion`; schema v1 data is migrated in place and
  every field is validated. Studio-only session fallback when DataStore is unavailable.

### Changed

- `GameConfig` now carries the Milestone 1 spec settings: `GameName`, `StartingCity`,
  `Currency`, `StartingCash`, `MaxPlayers`, delivery reward `500`, cooldown `30`, map
  size `1200`, road width `36` and spawn position, plus terminal and prompt settings.
- `MissionService` no longer accepts `RequestState` / `StartDelivery` from clients. The
  delivery is triggered at the physical terminal; the server checks distance, profile and
  the persisted 30-second cooldown before crediting `PKR 500`. `EconomyUpdate` is now
  strictly server-to-client.
- `PlayerDataService` publishes cash through `leaderstats.PKR` and applies delivery
  rewards with `ApplyDeliveryReward`.
- `HUD` reads cash from `leaderstats.PKR`, shows `LAHORE | PAKISTAN`, displays delivery
  notifications, hides the default Roblox player list (which overlapped the card in Studio
  Play testing) and scales down on narrow phone screens. It sends no requests to the server.
- `PlayerDataService` now acquires its DataStore lazily inside `pcall`. Previously
  `GetDataStore` threw at module load on an unpublished local place, which stopped
  `Main` and `MissionService` from loading; the Studio session-only fallback now works
  as documented.
- `Main` starts `PlayerDataService`, creates missing `Workspace.Vehicles` and
  `Workspace.PlayerSpawns` folders without replacing existing instances, and generates the
  blockout only when `Workspace.World` is absent; existing World content is preserved.
- Updated `README.md`, `docs/ARCHITECTURE.md`, `docs/SETUP.md` and `tests/TESTING.md`,
  including the manual Studio place settings (streaming, gravity, R15, private place).

### Not included yet

- Driveable car and motorcycle prototypes.
- Roblox Studio visual approval of the Central Lahore preview (release gate; gameplay
  issues #10–#15 stay blocked until the owner approves the preview).
- Terrain, detailed landmark assets, and gameplay integration with the preview map.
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
