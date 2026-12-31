# Central Lahore roads-and-places preview

This is the sole active Lahore map-preview pipeline for Pakistan Life's current
map-first phase. It imports major roads, named important places, building massing
proxies and a separate landmark preview. It does not alter `Workspace.World` or
publish changes to the live game.

**Release gate:** the preview must be visually validated in Roblox Studio and explicitly
approved by the project owner before gameplay work (issues #10–#15) starts. Keep PR #8
open and unmerged, and never modify `Workspace.World`, while the preview is under review.

Technical Studio validation evidence (import counts, replacement check, screenshots and
observations from 2026-12-27) is recorded in
[`docs/preview-evidence/README.md`](preview-evidence/README.md). Owner approval is still
pending.

## Scope

- Initial WGS84 extent: west 74.280, south 31.460, east 74.420, north 31.600.
- Road classes: motorway, trunk, primary, secondary and tertiary (including links).
- Places: named Overture place records, filtered by confidence and spatial deduplication.
- Buildings: minimum rotated rectangle massing proxies from clipped Overture/OSM
  footprints. Heights use source height, else floors × 3.2 m, else a labelled estimate
  (most current records are estimates). Proxies have `CanCollide = false`.
- Landmarks: 50 curated Central Lahore landmark records with footprint outlines, interior
  rings and archetype-based visual models. Heights are visual estimates, not surveys.
- OpenStreetMap Lahore layer: real Overpass API extracts for Lahore City Tehsil and Lahore
  District boundaries, 1,964 named places, 3,752 major road ways and 170 water features,
  plus 20 curated major landmarks with footprint geometry. Generated Luau modules live in
  `src/shared/GeneratedLahoreOSM/`; the curated 3D preview is
  `Workspace.LahoreOSMLandmarksPreview` (20 landmark models, 932 instances, all
  non-colliding). Data (c) OpenStreetMap contributors, ODbL 1.0.
- Local projection: Lahore-centred azimuthal equidistant, metres.
- Roblox scale: 0.5 studs per metre.
- City preview name: `Workspace.LahoreCentralPreview`.
- Landmark preview name: `Workspace.LahoreCentralLandmarksPreview`.
- OSM landmark preview name: `Workspace.LahoreOSMLandmarksPreview`.

The bbox is an initial gameplay scope, not an official administrative boundary.
Review the output and adjust the bbox if a required landmark lies outside it.

## Preview budgets

`LahoreCentralImporter.Preview` uses explicit caps so Studio stays responsive:

| Setting | Default | Notes |
| --- | --- | --- |
| `MaxInstances` | 13000 | Total Parts created (current full preview: ~11,900) |
| `MaxRoadSegments` | 4500 | Selected from 30,061 generated segments |
| `MaxPlaces` | 500 | Selected from 1,500 generated places (3 instances each) |
| `MaxBuildings` | 6000 | Selected from 5,912 generated building proxies |

Road segments are not taken from the start of the source order. Every candidate segment
is bucketed into an 8×8 grid over the full dataset extent; the 4,500-segment budget is then
spent round-robin across occupied cells, choosing motorway/trunk/primary first and longer
segments before shorter ones inside each cell. This keeps coverage across the whole city
(roughly 60–75 segments per occupied cell) instead of only the western strip.

Ground is built from 4×5 tiles covering `x -4480..3480`, `z -3920..4580` studs so the whole
road, place and building extent sits on ground while every tile stays under Roblox's
2048-stud part limit.

## Primary source: Overture Maps

The GitHub Actions workflow `.github/workflows/build-lahore-central.yml`
uses the official Overture Maps Python CLI to download only the Central Lahore
bounding box for transportation segments and places. It normalizes both layers
to local AEQD metres, validates the GeoJSON, generates Luau modules, and uploads
a 14-day artifact. It does not download the full Pakistan OSM PBF and does not
commit generated map data.

Overture is a unified multi-source map dataset, not a completely OSM-independent
replacement. Overture's transportation theme includes OpenStreetMap, TomTom,
and other regional sources, and its transportation layer is published under
ODbL. Overture's Places theme is globally available, but its documentation
notes duplicate records, junk records, and incomplete properties. The extractor
therefore applies a default confidence threshold of 0.55 and a simple
name-and-distance deduplication pass. These filters reduce, but do not eliminate,
incorrect records. See:
- https://docs.overturemaps.org/guides/transportation/
- https://docs.overturemaps.org/guides/places/
- https://docs.overturemaps.org/attribution/

The raw Overture GeoJSON downloads are retained temporarily in the workflow
workspace under `_overture_raw`; they are not included in the published
artifact. The normalized GeoJSON preserves Overture source IDs and source
metadata where available. Check per-feature source/license metadata and the
current Overture licensing guidance before redistribution of derived datasets.

## Cloud build (works from Android)

The workflow runs when its pipeline files change on
`feature/lahore-central-roads-places`, and it can also be started manually:

1. Open the repository on GitHub.
2. Open **Actions**.
3. Select **Build Central Lahore map data (Overture)**.
4. Choose **Run workflow** and branch `feature/lahore-central-roads-places`.
5. Open the completed run and download the
   `pakistan-life-central-lahore-overture` artifact.

The artifact contains roads.geojson, places.geojson, the extraction manifest,
Overture attribution, the validation report, and generated Luau modules. It is
retained for 14 days. A failed extraction or validation stops Luau generation
and artifact upload.

The cloud build can be initiated and downloaded from Android. Roblox Studio
preview inspection, Rojo project integration, and approval of changes to the
live world still require the development PC.

## Windows PowerShell

Install the Overture client and projection dependency in your GIS virtual
environment, then run from `C:\Users\Administrator\PakistanLife` (adjust the
`C:\PakistanLifeData\gis-venv` path to your own GIS virtual environment):

```powershell
& "C:\PakistanLifeData\gis-venv\Scripts\python.exe" -m pip install overturemaps pyproj
$OUT = "C:\PakistanLifeData\lahore_central_overture"
& "C:\PakistanLifeData\gis-venv\Scripts\python.exe" tools\geospatial\build_lahore_central_overture.py --output $OUT --max-roads 30000 --max-places 1500 --min-place-confidence 0.55
if ($LASTEXITCODE -ne 0) { throw "Overture extraction failed. Do not continue." }
& "C:\PakistanLifeData\gis-venv\Scripts\python.exe" tools\geospatial\validate_lahore_central.py --input $OUT --report "$OUT\validation-report.json"
if ($LASTEXITCODE -ne 0) { throw "Central Lahore GIS validation failed. Do not generate Luau modules." }
& "C:\PakistanLifeData\gis-venv\Scripts\python.exe" tools\geospatial\central_geojson_to_luau.py --input $OUT --output "src\shared\GeneratedLahoreCentral"
if ($LASTEXITCODE -ne 0) { throw "Central Lahore Luau generation failed." }
rojo build default.project.json --output "C:\PakistanLifeData\PakistanLife-central-validation.rbxl"
```

Run the converter only after extraction and validation succeed. Inspect the
generated files before the Rojo build. Keep raw source and intermediate data
outside Git unless a deliberate Git LFS data-storage decision is made.

## Studio preview

After Rojo syncs the generated folders and importer modules, run either command-bar
script from `studio-tools/`:

1. `ImportLahoreCentralCityPreview.lua` — roads, places, buildings and ground into
   `Workspace.LahoreCentralPreview`. Expected counters: 4,500 road segments, 500 places,
   5,912 building proxies, 20 ground tiles.
2. `ImportLahoreCentralLandmarksPreview.lua` — 50 landmarks into
   `Workspace.LahoreCentralLandmarksPreview`.
3. `ImportLahoreOSMLandmarksPreview.lua` — 20 curated OpenStreetMap major landmarks into
   `Workspace.LahoreOSMLandmarksPreview` (Lahore Fort, Minar-e-Pakistan, Shalimar Gardens,
   Chauburji, Lahore Zoo, Allama Iqbal International Airport and others at real OSM
   coordinates).

Or call the importers directly:

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server

local data = table.clone(require(ReplicatedStorage.Shared.GeneratedLahoreCentral.Index))
for _, building in ipairs(require(ReplicatedStorage.Shared.GeneratedLahoreCentralBuildings.Buildings)) do
    local feature = table.clone(building)
    feature.layer = "buildings"
    table.insert(data, feature)
end

local model, stats = require(Server.LahoreCentralImporter).Preview(data)
print("Road segments:", stats.Roads, "Places:", stats.Places, "Buildings:", stats.Buildings, "Instances:", stats.Instances)

local landmarks = require(ReplicatedStorage.Shared.GeneratedLahoreLandmarks.Landmarks)
local landmarkModel, landmarkStats = require(Server.LahoreLandmarkImporter).Preview(landmarks)
print("Landmarks:", landmarkStats.Landmarks, "Instances:", landmarkStats.Instances)

local osmLandmarks = require(ReplicatedStorage.Shared.GeneratedLahoreOSM.MajorLandmarks)
local osmModel, osmStats = require(Server.LahoreOSMLandmarkImporter).Preview(osmLandmarks)
print("OSM landmarks:", osmStats.Landmarks, "Instances:", osmStats.Instances)
```

The city importer replaces only `Workspace.LahoreCentralPreview`; the landmark importer
replaces only `Workspace.LahoreCentralLandmarksPreview`; the OSM landmark importer
replaces only `Workspace.LahoreOSMLandmarksPreview`. None of them replaces
`Workspace.World`, publishes the experience, or modifies DataStores.

## Standalone preview place (offline build)

A ready-to-open preview place can be built and statically verified without Studio and is
checked in at the repository root as **`PakistanLife-LahorePreview.rbxl`**. It is
generated with Lune by running the same importer modules used by the Studio Command Bar
tools against the generated roads, places, buildings, landmarks and curated OSM
landmarks, and adding only `Workspace` preview content to the script tree from
`default.project.json`.

It contains:

- `Workspace.LahoreCentralPreview` — 20 colliding ground tiles, 4,500 road parts, 500
  place markers/labels, 5,912 non-colliding building proxies.
- `Workspace.LahoreCentralLandmarksPreview` — 50 landmarks.
- `Workspace.LahoreOSMLandmarksPreview` — 20 curated OpenStreetMap major landmarks with
  footprint geometry at real OSM coordinates (932 instances; all non-colliding).
- `Workspace.PlayerSpawns.LahoreSpawn` — the real Chauburji/Multan Road spawn pad.
- No `Workspace.World`, no terrain replacement, and no delivery terminal.

The checked-in `PakistanLife.rbxl` and any existing Studio-owned place are not modified.
To rebuild and statically verify the standalone place:

```powershell
rojo build default.project.json -o "$env:TEMP\PakistanLife-base.rbxl"
lune run tools/roblox/build_lahore_place.luau "$env:TEMP\PakistanLife-base.rbxl" "PakistanLife-LahorePreview.rbxl" .
lune run tools/roblox/verify_lahore_place.luau "PakistanLife-LahorePreview.rbxl"
```

See `tools/roblox/README.md` for contents, checks and Studio steps. The 2D location
overview `docs/preview-evidence/09-offline-location-setup-2026-12-30.png` is drawn from
the same place geometry, and `docs/preview-evidence/10-osm-lahore-map-2026-12-31.png` is
an OpenStreetMap overview map with Lahore City Tehsil boundary inset, major OSM roads,
water and numbered curated landmarks; both are static evidence only and do not replace
Studio visual validation or owner approval.

## OpenStreetMap Lahore pipeline (2026-12-31)

OpenStreetMap data is fetched through the public Overpass API
(`https://overpass-api.de/api/interpreter`) using only the Python standard library, so the
pipeline works on the current Python 3.14 machine without requests, pyproj, shapely or the
full Geofabrik Pakistan PBF. Raw JSON extracts are stored outside Git under
`C:\PakistanLifeData\osm` (override with `--output`/`--input`):

```powershell
python tools\geospatial\fetch_lahore_osm.py
python tools\geospatial\osm_lahore_to_luau.py
python tools\geospatial\render_lahore_osm_map.py
```

`fetch_lahore_osm.py` downloads:

| File | Contents |
| --- | --- |
| `lahore_boundaries.json` | Lahore City Tehsil (relation 16117507) and Lahore District (relation 16117666) geometry |
| `lahore_major_places.json` | 1,964 named major places across Lahore City (1,753 inside preview bounds) |
| `lahore_major_roads.json` | 3,752 major road ways in the preview extent (motorway, trunk, primary, secondary, tertiary and links) |
| `lahore_water.json` | 170 waterway / water features in the preview extent |
| `lahore_curated_landmarks.json` | 20 curated major landmarks with full footprint geometry |
| `fetch-metadata.json` | Endpoint, timestamps, element counts, query text, attribution and ODbL 1.0 licence |

`osm_lahore_to_luau.py` projects WGS84 coordinates with the same Central Lahore AEQD
frame and 0.5 studs/metre scale as the Overture preview (pure-Python Vincenty inverse
geodesic, validated against existing Overture Chauburji / Baradari coordinates) and
writes `Boundary.lua`, `MajorLandmarks.lua`, `Places.lua`, `Roads.lua`, `Water.lua`,
`Index.lua` and `generation.json` under `src/shared/GeneratedLahoreOSM/`. It also writes
the compact provenance manifest `data/geospatial/lahore-osm-manifest.json` (file hashes,
counts and attribution) while raw OSM JSON stays out of Git.

The 20 curated 3D landmarks are placed at their real OSM footprint centroids by
`LahoreOSMLandmarkImporter.lua` and built by `ImportLahoreOSMLandmarksPreview.lua` or the
offline Lune builder. They are stylised placeholder models (fort walls and bastions,
minaret tiers, garden water channels and trees, domes, pavilions, airport runways and
terminal, etc.) with visual-estimate heights, not architectural surveys. The separate
`Places.lua` / `Roads.lua` / `Water.lua` / `Boundary.lua` modules provide the wider
OpenStreetMap Lahore dataset for future tile and gameplay layers without altering the
existing Overture city preview. Attribution: Data (c) OpenStreetMap contributors, ODbL
1.0, https://www.openstreetmap.org/copyright.

## Preview location setup

The placeholder blockout spawn/terminal coordinates were replaced with verified Central
Lahore positions on the preview road network (see `README.md` and `GameConfig.lua`):

| Location | Coordinates (studs) | Verified against generated preview data |
| --- | --- | --- |
| Spawn pad `Workspace.PlayerSpawns.LahoreSpawn` | `(-2685.05, 3, 1747.29)` | Centred on a rendered Multan Road segment about 39 studs west of Chauburji; 7.6 studs from the nearest building proxy, 11.5 studs from the Chauburji footprint |
| Delivery office terminal | `(-2615.38, 3, 1796.45)` | Centred on a rendered Multan Road segment about 46 studs east of Chauburji; 11.1 studs from the nearest building proxy, 17.2 studs from the Chauburji footprint; about 85 studs from spawn |

`Main.server.lua` creates or reuses the `LahoreSpawn` `SpawnLocation` in
`Workspace.PlayerSpawns` only when the preview's `Ground` folder is present. If the
preview has not been imported it logs a diagnostic and leaves the default spawn alone.
Nothing is written to `Workspace.World`, and the Studio tools still only replace their own
preview models. The standalone `PakistanLife-LahorePreview.rbxl` already contains this
spawn pad; the runtime code applies the same configuration to it on Play. The delivery
terminal remains gated on a Studio-owned `Workspace.World` until gameplay work is
approved.

`tests/test_lahore_location_config.py` checks the configured points against the
generated roads, building proxies, landmark footprints, ground bounds and the importer's
`GROUND_BOUNDS`/`generation.json` scale.

## Attribution and licensing

Attribute Overture Maps Foundation and OpenStreetMap contributors where
required by the source licenses. The transportation layer is ODbL; comply with
ODbL attribution and applicable database-share-alike obligations. Overture
provides current attribution guidance at
https://docs.overturemaps.org/attribution/ and transportation licensing at
https://docs.overturemaps.org/guides/transportation/.

## Known limitations

- Overture places coverage and property completeness vary by location. The
  confidence score measures existence confidence, not positional accuracy.
- Confidence filtering and spatial deduplication do not guarantee every POI is
  correct; important landmarks should be checked against local authoritative
  sources before final game placement.
- Buildings are simplified massing proxies, not detailed architecture, and most
  heights are estimates rather than surveyed values.
- Roads are rendered as simple segment Parts, not junction meshes or
  terrain-draped road surfaces. The 4,500-segment budget renders a spatially spread
  subset of the 30,061 generated segments; the road class mix is weighted toward
  motorway/trunk/primary/secondary, so many tertiary streets are omitted from the preview.
- A few generated road records extend outside the initial bbox; the expanded ground
  covers them, but the bbox itself has not been widened yet.
- Place markers and labels, and the landmark models, are temporary preview
  representations, not final assets. Place labels are compact (130x26 px), respect
  depth (not always-on-top) and only show within 350 studs so they do not cover
  landmarks and roads during review.
- The original `docs/SETUP.md` delivery-terminal flow requires a Studio-owned
  `Workspace.World`; the preview-only place has no `World`, so `MissionService` logs a
  warning and does not create the terminal until gameplay is approved. Its configured
  position is now the real Multan Road location near Chauburji
  (`(-2615.38, 3, 1796.45)`), and Play on the preview spawns players on the configured
  `Workspace.PlayerSpawns.LahoreSpawn` pad near Chauburji (pre-placed in
  `PakistanLife-LahorePreview.rbxl`, or created at runtime after a manual Studio import).
- OpenStreetMap `out center` / geometry extracts have varying tag completeness and
  simplification; the 20 curated landmarks are a reviewable subset, not a complete
  heritage inventory. `Places.lua` covers the Lahore City Tehsil bounding box while
  `Roads.lua` and `Water.lua` cover the Central Lahore preview bounding box only.
- OSM landmark models use simplified footprints (0.5 stud simplification tolerance) and
  visual-estimate heights; they are preview placeholders, not surveyed architecture.
- The GitHub cloud build does not modify the Roblox place or the user's PC.
  Visual Studio testing and approval are still required.
