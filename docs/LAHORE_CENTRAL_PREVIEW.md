# Central Lahore roads-and-places preview

This is the sole active Lahore map-preview pipeline for Pakistan Life's current
map-first phase. It imports major roads and named important places only. It
does not alter `Workspace.World` or publish changes to the live game.

## Scope

- Initial WGS84 extent: west 74.280, south 31.460, east 74.420, north 31.600.
- Road classes: motorway, trunk, primary, secondary and tertiary (including links).
- Places: named Overture place records, filtered by confidence and spatial deduplication.
- Local projection: Lahore-centred azimuthal equidistant, metres.
- Roblox scale: 0.5 studs per metre.
- Generated preview name: `Workspace.LahoreCentralPreview`.

The bbox is an initial gameplay scope, not an official administrative boundary.
Review the output and adjust the bbox if a required landmark lies outside it.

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
environment, then run from `C:\RobloxProjects\PakistanLife`:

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
- The preview includes named road segments and point places only; it does not
  yet include building footprints, detailed road meshes, or terrain.
- Roads are rendered as simple segment Parts, not junction meshes or
  terrain-draped road surfaces.
- Place markers and labels are temporary preview representations, not final 3D
  landmark assets.
- The GitHub cloud build does not modify the Roblox place or the user's PC.
  Visual Studio testing and approval are still required.
