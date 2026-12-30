# Lahore elevation / heightmap preparation

This stage converts a user-supplied georeferenced DEM GeoTIFF into a Lahore-centred projected heightmap image and metadata. It does not download source elevation data, generate Roblox Terrain, or modify the current Roblox place.

## Source data

Use a Copernicus DEM GLO-30 GeoTIFF or another DEM you are licensed to use. Copernicus DEM GLO-30 is a digital surface model (DSM), so trees and buildings may affect elevations; it is not a bare-earth terrain model. Check the provider's current access and attribution terms before downloading.

Save the GeoTIFF outside Git, for example:

`C:\PakistanLifeData\copernicus_lahore_dem.tif`

Do not commit the raw raster to Git.

## Install

```powershell
cd "C:\Users\Administrator\PakistanLife"
py -3.11 -m venv .venv-elevation
.\.venv-elevation\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r tools\elevation\requirements.txt
```

## Generate heightmap

```powershell
python tools\elevation\prepare_lahore_heightmap.py --dem "C:\PakistanLifeData\copernicus_lahore_dem.tif" --output "C:\PakistanLifeData\lahore_heightmap"
```

Default extraction bounds: west 74.00, south 31.25, east 74.52, north 31.78. This is an initial working rectangle, not an official Lahore boundary.

Default output pixel size is 15 metres to keep each side within Roblox's documented heightmap size limit for this extent. If the script reports dimensions over 4096, increase resolution (for example `--resolution 20`).

## Outputs

- `lahore_heightmap_16bit.png`: normalized 16-bit grayscale elevation image.
- `lahore_heightmap_preview_8bit.png`: easy-to-view preview.
- `heightmap_metadata.json`: projection, bounds, dimensions, elevation percentiles, valid-data coverage and import notes.

The grayscale range maps the 1st to 99th elevation percentiles to 0–65535. This avoids extreme outliers dominating the terrain contrast. Review the preview and metadata before importing.

## Roblox Studio validation procedure

1. Make a separate test place or duplicate the current place file.
2. Open Terrain Editor and use its Import heightmap workflow.
3. Select the generated 16-bit PNG and inspect the preview/orientation.
4. Set vertical range using the metadata's p1/p99 elevation values; do not assume Roblox's default vertical scale equals metres.
5. Confirm north/south orientation and horizontal scale against a known Lahore landmark or road.
6. Test terrain appearance, water boundaries, spawn, vehicle handling, and mobile performance.
7. Only after successful review should this terrain be considered for a new region tile. Never overwrite the current Workspace.World as part of this preparation step.

## Limitations

- A DEM is not a canal/river water surface. Water bodies and waterways must be built from OSM vector data and validated separately.
- GLO-30 is a DSM and may contain buildings/vegetation.
- The output is normalized for import; it does not preserve absolute elevations directly in grayscale. Use metadata to configure the vertical range.
- Missing source pixels are encoded as zero and reported in valid pixel coverage. Inspect edges for NoData gaps.
- No Roblox place is edited by this script.

