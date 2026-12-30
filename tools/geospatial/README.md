# Lahore OSM vector tile builder

This is the first executable stage of the Pakistan Life geospatial pipeline. It converts a downloaded Geofabrik Pakistan OpenStreetMap PBF into compact 1 km GeoJSON tiles in a local metre-based coordinate system.

**This stage does not generate elevation, Roblox Terrain voxels, drivable roads, or detailed landmark models.** It prepares vector data only. Keep the current Studio map until a replacement is imported and tested.

## 1. Download OpenStreetMap source data

Download the Pakistan .osm.pbf extract from:

https://download.geofabrik.de/asia/pakistan/

Save it outside Git, for example: C:\PakistanLifeData\pakistan-latest.osm.pbf

Do not commit the PBF to this repository. It is a large source dataset and is updated regularly.

## 2. Install dependencies

Use Python 3.10 or 3.11 in a dedicated virtual environment:

```powershell
cd "C:\Users\Administrator\PakistanLife"
py -3.11 -m venv .venv-geospatial
.\.venv-geospatial\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r tools\geospatial\requirements.txt
```

If Python 3.11 is unavailable, install it first. Geospatial packages can have platform-specific wheel requirements.

## 3. Build Lahore tiles

```powershell
python tools\geospatial\build_lahore_tiles.py --pbf "C:\PakistanLifeData\pakistan-latest.osm.pbf" --output "C:\PakistanLifeData\lahore_tiles"
```

The initial extraction window covers Lahore and its immediate outskirts. It is a configurable bounding box, not an official administrative boundary.

Optional custom window (west, south, east, north):

```powershell
python tools\geospatial\build_lahore_tiles.py --pbf "C:\PakistanLifeData\pakistan-latest.osm.pbf" --output "C:\PakistanLifeData\lahore_tiles" --bbox 74.00 31.25 74.52 31.78
```

## 4. Output structure

```text
lahore_tiles/
  manifest.json
  ATTRIBUTION.txt
  lahore_<tile-x>_<tile-y>/
    roads.geojson
    water.geojson
    landuse.geojson
    buildings.geojson
    pois.geojson
```

Features retain selected OSM tags and geometry in local projected metres. The manifest records tile origins, tile size, source attribution, extraction bounds, feature counts, and coordinate convention.

## 5. Roblox conversion rules

- Local projection is centred on Lahore (31.5204 N, 74.3587 E).
- Planned scale: 1 metre = 0.5 Roblox studs.
- Roblox X maps to projected X; Roblox Z maps to projected Y. Confirm orientation in a small Studio test tile before importing a full region.
- Convert roads into a simplified road network, not one Part per source vertex.
- Simplify building footprints, merge small adjacent features where appropriate, and use instancing/low-detail meshes.
- Import one small test tile first. Do not import the entire region in one operation.
- Keep Workspace.World backed up until spawn, collision, road connectivity, streaming, and mobile performance pass review.

## 6. Known limitations and next stages

1. Vector tiles only. No DEM is downloaded or resampled.
2. Water extraction is best-effort and should be checked against source coverage.
3. Features may be written to more than one intersecting tile; the eventual Studio importer must clip or deduplicate at tile boundaries.
4. OSM coverage and tags vary. Missing mapped features do not prove that a real-world feature does not exist.
5. This stage does not create Workspace.World. A Roblox Studio importer and preview/validation pass are still required.
6. The current map has not been deleted. Replace it only after a successful import and a verified backup.

## Attribution

© OpenStreetMap contributors. Data available under the Open Database License (ODbL). https://www.openstreetmap.org/copyright

Pakistan extract: https://download.geofabrik.de/asia/pakistan/
