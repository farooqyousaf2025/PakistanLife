#!/usr/bin/env python3
"""Prepare a Copernicus/other DEM GeoTIFF as a Roblox heightmap preview.

The output is a normalized 16-bit grayscale PNG plus metadata. The source DEM
must be downloaded separately. This tool does not create or edit a Roblox place.
"""
import argparse
import json
from pathlib import Path

import numpy as np
import rasterio
from rasterio.warp import calculate_default_transform, reproject, Resampling, transform_bounds
from PIL import Image

CENTER_LON, CENTER_LAT = 74.3587, 31.5204
LOCAL_CRS = (f"+proj=aeqd +lat_0={CENTER_LAT} +lon_0={CENTER_LON} "
             "+datum=WGS84 +units=m +no_defs")
DEFAULT_BBOX = (74.00, 31.25, 74.52, 31.78)

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--dem", required=True, help="Input DEM GeoTIFF")
    p.add_argument("--output", default="build/lahore_heightmap")
    p.add_argument("--bbox", nargs=4, type=float, default=DEFAULT_BBOX,
                   metavar=("WEST", "SOUTH", "EAST", "NORTH"))
    p.add_argument("--resolution", type=float, default=15.0,
                   help="Output pixel size in metres; 15 m keeps Lahore below 4096 pixels per side")
    p.add_argument("--vertical-exaggeration", type=float, default=1.0)
    a = p.parse_args()
    src_path = Path(a.dem).expanduser().resolve()
    if not src_path.is_file():
        raise SystemExit(f"DEM file not found: {src_path}")
    if a.resolution <= 0 or a.vertical_exaggeration <= 0:
        raise SystemExit("Resolution and vertical exaggeration must be positive.")
    out = Path(a.output); out.mkdir(parents=True, exist_ok=True)
    west, south, east, north = a.bbox

    with rasterio.open(src_path) as src:
        if src.crs is None:
            raise SystemExit("DEM has no CRS metadata. Supply a georeferenced GeoTIFF.")
        left, bottom, right, top = transform_bounds(
            "EPSG:4326", LOCAL_CRS, west, south, east, north, densify_pts=41
        )
        width = max(1, int(np.ceil((right-left)/a.resolution)))
        height = max(1, int(np.ceil((top-bottom)/a.resolution)))
        if width > 4096 or height > 4096:
            raise SystemExit(
                f"Output is {width}x{height}, exceeding 4096. Increase --resolution."
            )
        dst_transform = rasterio.transform.from_origin(
            left, top, a.resolution, a.resolution
        )
        dst = np.full((height, width), np.nan, dtype=np.float32)
        reproject(
            source=rasterio.band(src, 1),
            destination=dst,
            src_transform=src.transform,
            src_crs=src.crs,
            src_nodata=src.nodata,
            dst_transform=dst_transform,
            dst_crs=LOCAL_CRS,
            dst_nodata=np.nan,
            resampling=Resampling.bilinear,
        )

    valid = np.isfinite(dst)
    if not valid.any():
        raise SystemExit("No DEM pixels intersect the requested Lahore bounding box.")
    low = float(np.nanpercentile(dst, 1))
    high = float(np.nanpercentile(dst, 99))
    if high <= low:
        raise SystemExit("DEM elevation range is invalid.")
    # Clip outliers to robust percentiles and encode normalized elevation.
    clipped = np.clip(dst, low, high)
    normalized = np.zeros(dst.shape, dtype=np.uint16)
    normalized[valid] = np.round(
        (clipped[valid]-low)/(high-low)*65535
    ).astype(np.uint16)
    # Missing cells are encoded as zero and called out in metadata; inspect edges.
    heightmap_path = out/"lahore_heightmap_16bit.png"
    Image.fromarray(normalized, mode="I;16").save(heightmap_path)
    preview = (normalized / 257).astype(np.uint8)
    Image.fromarray(preview, mode="L").save(out/"lahore_heightmap_preview_8bit.png")

    meta = {
        "schema_version": 1,
        "region": "Lahore",
        "source_file": src_path.name,
        "source_crs": "reprojected from source GeoTIFF",
        "target_crs": LOCAL_CRS,
        "bbox_wgs84": {"west":west,"south":south,"east":east,"north":north},
        "center_wgs84": {"longitude":CENTER_LON,"latitude":CENTER_LAT},
        "raster_width_px": width,
        "raster_height_px": height,
        "pixel_size_m": a.resolution,
        "elevation_min_percentile_1_m": low,
        "elevation_max_percentile_99_m": high,
        "vertical_exaggeration_recommendation": a.vertical_exaggeration,
        "valid_pixel_fraction": float(valid.mean()),
        "heightmap_png": heightmap_path.name,
        "preview_png": "lahore_heightmap_preview_8bit.png",
        "encoding": "16-bit grayscale normalized; 0 maps to low elevation and 65535 to high elevation",
        "roblox_import_note": "Test this PNG in a separate empty/baseplate place first. Set terrain vertical range using the recorded elevation range. Do not import over Workspace.World before validation."
    }
    (out/"heightmap_metadata.json").write_text(json.dumps(meta,indent=2),encoding="utf-8")
    print(f"Heightmap prepared: {heightmap_path}")
    print(f"Dimensions: {width} x {height}; elevation range p1-p99: {low:.2f}–{high:.2f} m")
    print(f"Valid DEM coverage: {valid.mean():.1%}")
    print("This is a preparation output, not a validated Roblox Terrain import.")

if __name__ == "__main__":
    main()
