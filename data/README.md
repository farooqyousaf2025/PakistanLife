# Pakistan Life geospatial data

This directory is reserved for versioned source and processed GIS datasets.
Large files are tracked using Git Large File Storage (Git LFS), not ordinary
Git blobs. Install Git LFS before adding or cloning these assets.

## Repository layout

```text
data/
├── source/
│   ├── osm/          # Original Geofabrik Pakistan OSM PBF
│   └── dem/          # Copernicus DEM source raster(s)
├── processed/
│   ├── geojson/      # Clipped/projected Lahore GIS GeoJSON tiles
│   └── roblox/       # Generated Roblox GIS data archives, if retained
└── archives/         # Reproducible packaged GIS snapshots
```

Do not commit GIS source files or generated data as ordinary Git objects.
The repository uses `.gitattributes` to route files under these directories
through Git LFS.

## Known local source files (not uploaded yet)

The following files were previously downloaded to the developer's Windows PC.
Their hashes are recorded here so the upload can be verified after transfer.

| Dataset | Local filename | Bytes | SHA-256 |
|---|---|---:|---|
| OpenStreetMap Pakistan extract | `pakistan-latest.osm.pbf` | 159,733,217 | `5A35D5FD03C2F035F1EE86833D60EAFA9AF012757A207CED83520CD3E5A917CA` |
| Copernicus DEM GLO-30 DSM tile | `Copernicus_DSM_COG_10_N31_00_E074_00_DEM.tif` | 40,249,585 | `903911BCEED638D14AFBFB0283428DD9775EC611B3AF9BBFAA2947658830B426` |

The DEM is a digital surface model (DSM), not a bare-earth terrain model.
Only the listed tile is currently confirmed in the local source inventory.

## Existing processed GIS data

The developer previously generated a water-fixed Lahore GeoJSON tile set:
- 2,220 GeoJSON tiles.
- Unique clipped source feature counts in its manifest: 49,924 roads,
  441 water features, 2,112 landuse features, 29,974 buildings and 7,200 POIs.
- The separately generated Roblox Luau output contained 2,220 tile modules
  and occupied approximately 22.22 MB.
- The exact size and SHA-256 of the GeoJSON tile directory still need to be
  calculated on the development PC before upload.

These are existing local assets; this repository commit does not contain their
binary contents.

## Upload procedure (Windows)

From the project root, after pulling this branch:

```powershell
git lfs install
New-Item -ItemType Directory -Force data\source\osm,data\source\dem,data\processed\geojson,data\processed\roblox | Out-Null
Copy-Item "C:\PakistanLifeData\source\osm\pakistan-latest.osm.pbf" "data\source\osm\"
Copy-Item "C:\PakistanLifeData\source\dem\Copernicus_DSM_COG_10_N31_00_E074_00_DEM.tif" "data\source\dem\"
Copy-Item "C:\PakistanLifeData\lahore_tiles_waterfix\*" "data\processed\geojson\" -Recurse -Force
git lfs ls-files
git status --short
```

Before committing, calculate and compare hashes for the two source files:

```powershell
Get-FileHash "data\source\osm\pakistan-latest.osm.pbf" -Algorithm SHA256
Get-FileHash "data\source\dem\Copernicus_DSM_COG_10_N31_00_E074_00_DEM.tif" -Algorithm SHA256
```

Then commit and push the data as a separate dataset commit. Do not use
`git add .`; stage only the intended `data/` paths and this documentation.
A successful ordinary Git push is not proof that LFS content was uploaded:
verify with `git lfs ls-files` and `git lfs status`.

## Licensing and attribution

OpenStreetMap data is © OpenStreetMap contributors and is available under
the Open Database License (ODbL). Provide attribution and comply with ODbL:
https://www.openstreetmap.org/copyright

Copernicus DEM data is subject to the applicable Copernicus data terms.
Retain source metadata and attribution with the raster.

## Storage and bandwidth

GitHub blocks ordinary Git files larger than 100 MiB. Git LFS supports larger
objects, subject to plan-specific per-file limits and storage/bandwidth quotas.
GitHub Free currently includes 10 GiB of LFS storage and 10 GiB of monthly
download bandwidth; monitor usage before distributing large datasets widely.
See:
- https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-large-files-on-github
- https://docs.github.com/en/billing/concepts/product-billing/git-lfs
