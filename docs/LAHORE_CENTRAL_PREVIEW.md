# Central Lahore roads-and-places preview

This is the sole active Lahore map-preview pipeline for Pakistan Life's current
map-first phase. It intentionally imports only major roads and named important
places. It does not alter `Workspace.World` or publish changes to the live game.

## Scope

- Initial WGS84 extent: west 74.280, south 31.460, east 74.420, north 31.600.
- Road classes: motorway, trunk, primary, secondary and tertiary (including links).
- Places: named OSM POIs with a supported place tag (amenity, historic, tourism,
  leisure, shop, railway, public transport, office, healthcare, university,
  building or man-made).
- Local projection: Lahore-centred azimuthal equidistant, metres.
- Roblox scale: 0.5 studs per metre.
- Generated preview name: `Workspace.LahoreCentralPreview`.

The bbox is an initial gameplay scope, not an official administrative boundary.
Review the output and adjust the bbox if a required landmark lies outside it.

## Cloud build (works from Android)

The GitHub Actions workflow `.github/workflows/build-lahore-central.yml`
downloads the current Geofabrik Pakistan OSM extract, builds the Central Lahore
roads-and-places GeoJSON, runs the standard-library validator, and generates
the Luau modules. It does not commit generated map data or modify the Roblox
place.

The workflow runs when its pipeline files change on
`feature/lahore-central-roads-places`, and it can also be started manually:

1. Open the repository on GitHub.
2. Open **Actions**.
3. Select **Build Central Lahore map data**.
4. Choose **Run workflow** and branch
   `feature/lahore-central-roads-places`.
5. Open the completed run and download the
   `pakistan-life-central-lahore-map` artifact.

The artifact contains roads.geojson, places.geojson, the extraction manifest,
OSM attribution, the validation report, and the generated Luau modules. It is
retained for 14 days. A failed extraction or validation stops the workflow
before Luau generation and artifact upload.

This cloud build can be initiated and downloaded from Android. Roblox Studio
preview inspection, Rojo project integration, and approval of changes to the
live world still require the development PC.

## Windows PowerShell

Run from `C:\RobloxProjects\PakistanLife`:

```powershell
$P = "C:\PakistanLifeData\source\osm\pakistan-latest.osm.pbf"
$OUT = "C:\PakistanLifeData\lahore_central"
& "C:\PakistanLifeData\gis-venv\Scripts\python.exe" tools\geospatial\build_lahore_central.py --pbf $P --output $OUT
if ($LASTEXITCODE -ne 0) { throw "Central Lahore extraction failed. Do not continue." }
& "C:\PakistanLifeData\gis-venv\Scripts\python.exe" tools\geospatial\validate_lahore_central.py --input $OUT --report "$OUT\validation-report.json"
if ($LASTEXITCODE -ne 0) { throw "Central Lahore GIS validation failed. Do not generate Luau modules." }
& "C:\PakistanLifeData\gis-venv\Scripts\python.exe" tools\geospatial\central_geojson_to_luau.py --input $OUT --output "src\shared\GeneratedLahoreCentral"
if ($LASTEXITCODE -ne 0) { throw "Central Lahore Luau generation failed." }
rojo build default.project.json --output "C:\PakistanLifeData\PakistanLife-central-validation.rbxl"
```

The converter writes generated Luau modules to src\shared\GeneratedLahoreCentral,
which is part of the Rojo project tree. Run the converter only after extraction
and validation succeed. Inspect the generated files before running the Rojo
build. Keep the source PBF and intermediate GeoJSON outside Git; only the
scripts and documentation belong in Git.

## Studio preview

After Rojo syncs the generated folder and the ModuleScript importer:

```lua
local data = require(game:GetService("ReplicatedStorage").Shared.GeneratedLahoreCentral.Index)
local importer = require(game:GetService("ServerScriptService").Server.LahoreCentralImporter)
local model, stats = importer.Preview(data)
print("Road segments:", stats.Roads)
print("Important places:", stats.Places)
print("Generated instances:", stats.Instances)
print("Existing World preserved:", workspace:FindFirstChild("World") ~= nil)
```

This script replaces only `Workspace.LahoreCentralPreview`. It does not replace
`Workspace.World`, publish the experience, or modify DataStores.

## Attribution

© OpenStreetMap contributors. OSM data is available under the Open Database
License (ODbL). Display attribution in the game and comply with ODbL terms:
https://www.openstreetmap.org/copyright

## Known limitations

- The POI output depends on names and tags present in the downloaded OSM extract.
  A landmark can be missing if it is not mapped as a named POI.
- Roads are rendered as simple segment Parts, not a junction mesh or terrain-draped
  road surface.
- Place markers and labels are temporary preview representations, not final 3D
  landmark assets.
- The PBF extraction, Luau generation, Rojo build and visual Studio test must be
  run on the development PC. They have not been executed by this GitHub-only
  change.
