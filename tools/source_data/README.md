# Pakistan Life — Source Data Downloads

This folder contains reproducible download tooling. It does not contain raw OSM or DEM datasets. Downloaded source files should remain outside the Git working tree because they are large and updated by their providers.

## Supported datasets

| Dataset | Provider | Use | Source |
|---|---|---|---|
| Pakistan OSM PBF | Geofabrik / OpenStreetMap | Roads, buildings, waterways, land use, POIs | https://download.geofabrik.de/asia/pakistan-latest.osm.pbf |
| Copernicus DEM GLO-30 | Copernicus / public AWS object storage | Elevation surface | https://dataspace.copernicus.eu/ |

The downloader retrieves the Geofabrik Pakistan extract and the 1-degree Copernicus DEM GLO-30 COG tiles intersecting the selected WGS84 bounding box. Default bounds are the project's current Lahore working rectangle: 74.00–74.52 E, 31.25–31.78 N. These are not an official administrative boundary.

## Windows setup

Open PowerShell at the repository root and run:

    cd C:\RobloxProjects\PakistanLife
    py -3 --version
    py -3 tools\source_data\download_pakistan_sources.py --output C:\PakistanLifeData\source

Download only one source:

    py -3 tools\source_data\download_pakistan_sources.py --output C:\PakistanLifeData\source --osm-only
    py -3 tools\source_data\download_pakistan_sources.py --output C:\PakistanLifeData\source --dem-only

To change the requested region:

    py -3 tools\source_data\download_pakistan_sources.py --output C:\PakistanLifeData\source --west 73.8 --south 31.1 --east 74.8 --north 32.0

The script retries failed downloads, writes to a temporary .part file until complete, calculates SHA-256, skips existing files, and creates source-data-manifest.json. It exits with a non-zero status if any source download fails.

## Downloaded folder structure

    C:\PakistanLifeData\source\
      osm\pakistan-latest.osm.pbf
      dem\Copernicus_DSM_COG_10_....tif
      source-data-manifest.json

## Processing workflow

1. Run this downloader and confirm the files exist.
2. Run tools/geospatial/build_lahore_tiles.py using the downloaded Pakistan PBF.
3. Mosaic the intersecting DEM tiles if the elevation preparation tool requires one raster, then run tools/elevation/prepare_lahore_heightmap.py.
4. Convert generated GeoJSON with tools/geospatial/geojson_to_luau.py.
5. Sync Rojo and run studio-tools/ImportLahoreGISPreview.lua in Roblox Studio.

The downloader only obtains source files. It does not generate Roblox Terrain, change Workspace.World, or publish the map.

## Licensing and attribution

### OpenStreetMap

OpenStreetMap data is © OpenStreetMap contributors and available under the Open Database License (ODbL). Provide attribution and comply with applicable ODbL share-alike requirements for derived databases. Retain attribution in exported data and show suitable in-game attribution.

https://www.openstreetmap.org/copyright

### Copernicus DEM

Copernicus DEM is a Copernicus programme dataset. Review the current product documentation and applicable terms before redistributing source files or derived data. Retain source metadata and attribution.

https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM

## Important limitations

- Geofabrik Pakistan is a country-wide snapshot and changes over time.
- Copernicus GLO-30 is a digital surface model; vegetation and structures may affect elevations.
- The downloader relies on the published Copernicus DEM GLO-30 public AWS tile naming convention. If an object is unavailable or the provider changes its layout, the exact failed URL is reported in the manifest.
- Do not commit raw PBF, GeoTIFF, generated heightmaps, or tile collections to normal Git history. Keep large working datasets local or use approved object storage / release artifacts.

## Source links

- Geofabrik Pakistan: https://download.geofabrik.de/asia/pakistan/
- OpenStreetMap attribution: https://www.openstreetmap.org/copyright
- Copernicus DEM product: https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM
- Copernicus Data Space: https://dataspace.copernicus.eu/