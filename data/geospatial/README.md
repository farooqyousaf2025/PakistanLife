# Geospatial source data workspace

This folder is reserved for generated, region-scoped map data.

Do not commit raw country extracts, large DEM rasters, generated terrain images, or large per-building exports to the Roblox source tree. Store reproducible source URLs, source dates, checksums, processing settings, attribution and compact region manifests here. Keep raw downloads and intermediate GIS files in a local data workspace or an appropriate external artifact store.

## Initial Lahore pipeline

1. Download the public Pakistan OSM PBF extract from https://download.geofabrik.de/asia/pakistan/.
2. Clip to the Lahore project boundary before conversion.
3. Download/clip Copernicus DEM GLO-30 for the same boundary.
4. Convert source layers to projected metric geometry and elevation tiles.
5. Generate terrain heightmap/colormap pairs and simplified vector tile JSON.
6. Review the result in a non-destructive Studio preview.
7. Import Lahore tiles into a fresh map only after backup and acceptance.

The current repository does not yet contain the actual OSM extract, DEM raster, or generated Lahore tiles. Do not mistake the design specification for an imported real-world map.
