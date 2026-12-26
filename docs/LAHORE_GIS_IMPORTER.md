# Roblox Lahore GIS importer

This is a bounded, non-destructive first-pass importer. It converts generated OSM GeoJSON into Rojo ModuleScripts, then creates a preview model in Roblox Studio. It is not the final production map.

## Pipeline order

1. Run `tools/geospatial/build_lahore_tiles.py` to create GeoJSON tiles.
2. Run `tools/geospatial/geojson_to_luau.py` to create Luau modules.
3. Sync the repository with Rojo.
4. Run the Studio Command Bar snippet in `studio-tools/ImportLahoreGISPreview.lua`.
5. Inspect the generated `Workspace.LahoreGISPreview`.

## Convert GeoJSON to Luau

From the repository root:

```powershell
python tools\geospatial\geojson_to_luau.py --tiles "C:\PakistanLifeData\lahore_tiles" --output "src\shared\GeneratedLahore"
```

The converter writes one ModuleScript per tile plus `Index.lua`. Generated modules are data artifacts; do not hand-edit them. Keep raw PBF, GeoJSON and DEM files outside Git. Generated Luau modules may be large; use a small test extent first.

## Sync and preview

With Rojo serving the project, confirm the generated folder appears at:

`ReplicatedStorage.Shared.GeneratedLahore`

The importer module appears at:

`ServerScriptService.Server.LahoreGISImporter`

Open `studio-tools/ImportLahoreGISPreview.lua`, copy its contents into Roblox Studio's Command Bar, and run it. This is a Studio-only manual action.

## What the preview creates

- Road centreline segments represented by anchored asphalt Parts.
- Simplified rectangular building footprint placeholders.
- Water and green-area bounding-box placeholders.

This is deliberately approximate. It does not yet produce polygon-accurate buildings, intersections, sidewalks, road markings, bridge decks, terrain voxels, realistic building heights, or detailed landmarks. Large polygons are skipped. OSM feature tags and geometry may be incomplete.

## Safety and performance

- The script creates only `Workspace.LahoreGISPreview`; it never deletes or changes `Workspace.World`.
- Running again replaces only the previous `LahoreGISPreview`.
- Default caps: 7,000 road segments, 2,500 building placeholders, 1,200 area parts, and 12,000 total generated instances.
- Start with a small sample extract. If Studio performance degrades, lower caps and reduce the extraction area.
- The first implementation uses bounding boxes for building/area previews; it is not a cadastral-accurate rendering.
- Verify X/Z orientation and scale with known Lahore roads/landmarks before any production import.
- Do not merge generated map geometry into the live world until the preview is reviewed and backed up.

## Next refinement

Replace bounding-box footprints with triangulated polygon meshes or merged terrain/mesh assets; build road junctions and intersections; add elevation-aware placement; clip/deduplicate tile edges; then implement region streaming and landmark models.
