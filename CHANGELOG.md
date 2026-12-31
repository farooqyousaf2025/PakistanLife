# Changelog

All notable changes to Pakistan Life are recorded in this file.

## [Unreleased] - 2026-12-26

### OpenStreetMap Lahore map and 3D major landmarks (2026-12-31)

#### Added

- OpenStreetMap Lahore extract pipeline using only the Python standard library and the
  public Overpass API (because the full Geofabrik PBF and third-party GIS packages are
  unavailable on this machine):
  - `tools/geospatial/fetch_lahore_osm.py` fetches Lahore City Tehsil and Lahore District
    boundaries, 1,964 named major places across Lahore City, 3,752 major road ways
    (motorway through tertiary and links) and 170 water features in the Central Lahore
    preview extent, plus 20 curated major landmarks with full footprint geometry. Raw
    JSON stays outside Git under `C:\PakistanLifeData\osm` with `fetch-metadata.json`
    recording endpoint, timestamps, element counts, attribution and ODbL licence.
  - `tools/geospatial/osm_lahore_to_luau.py` projects WGS84 coordinates with a pure-Python
    Vincenty inverse geodesic and Central Lahore azimuthal-equidistant frame at
    0.5 studs per metre, then generates compact modules under
    `src/shared/GeneratedLahoreOSM/`: `Boundary.lua` (Lahore City Tehsil 434 points,
    Lahore District 1,624 points), `MajorLandmarks.lua` (20 curated landmarks with
    simplified footprint rings), `Places.lua` (1,964 named places), `Roads.lua` (3,752
    major ways), `Water.lua` (170 features), `Index.lua` and `generation.json`.
  - `data/geospatial/lahore-osm-manifest.json` records source-file hashes, counts,
    projection, attribution and licence without committing raw OSM extracts.
  - `tools/geospatial/render_lahore_osm_map.py` renders a deterministic PNG overview
    `docs/preview-evidence/10-osm-lahore-map-2026-12-31.png` (1,600 x 1,000) with Lahore
    City Tehsil/District boundary inset, major OSM roads, water, numbered curated
    landmarks, preview bounds and spawn.
- Curated 3D major landmark layer at real OpenStreetMap coordinates:
  - `src/server/LahoreOSMLandmarkImporter.lua` builds `Workspace.LahoreOSMLandmarksPreview`
    with 20 footprint-based stylised placeholder models (Lahore Fort, Minar-e-Pakistan,
    Shalimar Gardens, Hazuri Bagh and Pavilion, Iqbal Park, Race Course Park, Jinnah
    Gardens, Lahore Zoo, Punjab Assembly, Lahore High Court, Chauburji, Islamic Summit
    Minar, tombs of Ali Mardan Khan, Jan Muhammad Hazoori and Mian Mir, Emporium Market,
    Liberty Market, Sher Singh's Baradari, Allama Iqbal International Airport). All parts
    are non-colliding, labels are compact billboards, and heights are marked as visual
    estimates. Each model records OSM type/id, lat/lon, archetype and ODbL source
    attributes.
  - `studio-tools/ImportLahoreOSMLandmarksPreview.lua` creates/replaces only that named
    preview model in Studio without touching `Workspace.World`.
  - `tools/roblox/build_lahore_place.luau` and `verify_lahore_place.luau` now build and
    statically verify the OSM layer (`Workspace.LahoreOSMLandmarksPreview`: 20 landmarks,
    932 instances) alongside the existing city and 50-landmark previews.
  - Rebuilt `PakistanLife-LahorePreview.rbxl` (3,218,560 bytes) includes the OSM landmark
    layer while preserving the earlier models, spawn pad and absence of
    `Workspace.World`.
- `tests/test_lahore_osm.py` adds 5 tests covering OSM projection against known landmarks,
  generated module counts/attribution/manifest, the 20 curated landmark records,
  importer/builder/verifier/Studio-tool wiring and the evidence PNG/no-raw-data-in-Git
  rule.

#### Changed

- Updated `README.md`, `docs/LAHORE_CENTRAL_PREVIEW.md`, `docs/SETUP.md`,
  `docs/GEOSPATIAL_PAKISTAN_WORLD_PLAN.md`, `docs/preview-evidence/README.md`,
  `tools/geospatial/README.md`, `tools/roblox/README.md` and `tests/TESTING.md` for the
  OpenStreetMap pipeline, curated 3D landmarks, attribution and current Studio/Rojo setup.
- Verified on 2026-12-31: 16/16 Python tests pass (11 existing + 5 OSM), 14/14 active Luau
  files parse with `luau-compile --only-parse`, `luau-lsp analyze --platform=roblox`
  reports 0 diagnostics for `src`, `tools/roblox` and the OSM Studio tool,
  `rojo build` succeeds, and the
  offline-built `PakistanLife-LahorePreview.rbxl` passes
  `tools/roblox/verify_lahore_place.luau` with 4,500 roads, 500 places, 5,912 buildings,
  50 landmarks, 20 OSM landmarks, 20 colliding ground tiles, one `LahoreSpawn` pad and no
  `Workspace.World`.
- Branch `feature/lahore-map-setup` is committed/pushed for draft PR #19. Nothing was
  merged or published to Roblox; Studio visual validation and owner approval (#16/#17)
  remain required.

### Map location setup (2026-12-30)

#### Added

- Real Central Lahore location configuration in `GameConfig`:
  - Spawn pad `Workspace.PlayerSpawns.LahoreSpawn` at `(-2685.05, 3, 1747.29)` on
    Multan Road about 39 studs west of the Chauburji landmark, facing east toward the
    delivery office (`SpawnYaw = -2.1854`, 8×0.5×8 stud pad).
  - Delivery office terminal position moved to `(-2615.38, 3, 1796.45)` on Multan Road
    about 46 studs east of Chauburji, about 85 studs from the spawn pad.
  - Map scale `0.5` studs per metre and `GroundBounds` (`X -4480..3480`,
    `Z -3920..4580`) matching `LahoreCentralImporter.lua` and `generation.json`;
    removed the obsolete blockout `CitySize = 1200` and `RoadWidth = 36` values.
- `Main.server.lua` creates the runtime `LahoreSpawn` `SpawnLocation` inside
  `Workspace.PlayerSpawns` only when `Workspace.LahoreCentralPreview` with its `Ground`
  folder exists. It prints a diagnostic and leaves the default spawn alone when the
  preview has not been imported, never modifies existing non-matching instances, and
  never creates or changes `Workspace.World`.
- `tests/test_lahore_location_config.py` verifies the config against the generated
  preview data: coordinates inside the ground bounds, on a generated road centreline,
  clear of building proxies (≥5 studs) and landmark footprints (≥8 studs), and spawn yaw
  facing the delivery terminal.
- `rokit.toml` now also lists Luau `0.751.0`, luau-lsp `1.71.0` and Lune `0.11.2` so
  `rokit install` provides the static-check and offline place-build tools.
- Offline standalone preview builder and verifier:
  - `tools/roblox/build_lahore_place.luau` runs the real city and landmark importers
    headlessly with Lune and writes a ready-to-open binary place.
  - `PakistanLife-LahorePreview.rbxl` (generated 2026-12-30) contains the embedded
    Rojo-built script tree, `Workspace.LahoreCentralPreview`,
    `Workspace.LahoreCentralLandmarksPreview` and a pre-placed
    `Workspace.PlayerSpawns.LahoreSpawn` pad at Chauburji/Multan Road, with no
    `Workspace.World`. The existing `PakistanLife.rbxl` and any Studio-owned place are
    untouched.
  - `tools/roblox/verify_lahore_place.luau` statically verifies the saved place: 4,500
    road parts, 500 place markers, 5,912 non-colliding building proxies, 50 landmarks, 20
    colliding ground tiles covering the configured bounds, exactly one spawn pad at
    `(-2685.05, 0.25, 1747.29)`, embedded scripts and absence of `Workspace.World`.
  - `tools/roblox/README.md` documents rebuild, verification and Studio opening steps.
- `docs/preview-evidence/09-offline-location-setup-2026-12-30.png`: 2D overview drawn
  from the built place geometry, with whole-city coverage and a Chauburji/Multan Road
  zoom showing the spawn pad, delivery office position and facing arrow. It is static
  evidence, not a Studio screenshot or owner approval.

#### Changed

- `Main.server.lua` now has a `Folder?`-returning `ensureWorkspaceFolder` helper and
  ready-to-test spawn pad log output:
  `[PakistanLife] Lahore spawn pad ready on Multan Road near Chauburji at (x, y, z).`
  It reuses an existing `LahoreSpawn` `SpawnLocation` (such as the one pre-placed in the
  standalone preview place) and creates one only when missing.
- `LahoreCentralImporter.lua` place labels now use the modern
  `FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", SemiBold, Normal)`
  API instead of the legacy `TextLabel.Font` enum property, so the importer works and
  serializes correctly in both Roblox Studio and Lune.
- Updated `README.md`, `docs/LAHORE_CENTRAL_PREVIEW.md`, `docs/ARCHITECTURE.md`,
  `docs/SETUP.md`, `tests/TESTING.md`, `docs/preview-evidence/README.md` and added
  `tools/roblox/README.md` for the real Lahore location setup, standalone preview place,
  current workspace paths/toolchain and static checks.
  `tools/geospatial/overture_landmarks_to_luau.py` now resolves its output path relative
  to the repository, and tool README path examples use the current workspace path.
- Verified on 2026-12-30: `python -m unittest discover -s tests -p "test_*.py" -v`
  passes (11 tests), `rojo build` succeeds, all 14 Luau files (12 in `src`, 2 in
  `tools/roblox`) parse with `luau-compile --only-parse`, `luau-lsp analyze
  --platform=roblox` reports 0 diagnostics, and the offline-built
  `PakistanLife-LahorePreview.rbxl` passes `tools/roblox/verify_lahore_place.luau` with
  no `Workspace.World`.
- Branch `feature/lahore-map-setup` was pushed to `origin` and draft PR #19 opened
  against `feature/lahore-central-buildings-preview`. Nothing was merged or published to
  Roblox; Studio Play validation and owner approval (#16/#17) remain required.

### Milestone 1 implementation pass (Lahore prototype scripts)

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
