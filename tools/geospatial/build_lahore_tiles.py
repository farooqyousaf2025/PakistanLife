#!/usr/bin/env python3
"""Build compact local-metre GeoJSON tiles from a Geofabrik OSM PBF.

Vector preparation only: no DEM/elevation or Roblox Terrain generation.
"""
import argparse, json, math
from collections import defaultdict
from pathlib import Path

import geopandas as gpd
from pyproj import Transformer
from pyrosm import OSM
from shapely.geometry import box, mapping
from shapely.ops import transform

DEFAULT_BBOX = (74.00, 31.25, 74.52, 31.78)
CENTER_LON, CENTER_LAT = 74.3587, 31.5204
LOCAL_CRS = (f"+proj=aeqd +lat_0={CENTER_LAT} +lon_0={CENTER_LON} "
             "+datum=WGS84 +units=m +no_defs")
TILE_SIZE_M = 1000
ORIGIN_X_M, ORIGIN_Y_M = -26000, -29000
SIMPLIFY_M = 1.5

def clean(v):
    if v is None:
        return None
    try:
        if v != v:
            return None
    except Exception:
        pass
    return v if isinstance(v, (str, int, float, bool)) else str(v)

def kind(layer, row):
    if layer == "roads": return str(row.get("highway") or "road")
    if layer == "buildings": return str(row.get("building") or "yes")
    if layer == "landuse":
        return str(row.get("landuse") or row.get("leisure") or row.get("natural") or "area")
    if layer == "water":
        return str(row.get("waterway") or row.get("natural") or row.get("water") or "water")
    for key in ("amenity", "shop", "tourism", "leisure", "office", "railway", "public_transport"):
        if clean(row.get(key)):
            return f"{key}:{row.get(key)}"
    return "poi"

def get_layer(osm, name):
    if name == "roads": return osm.get_network(network_type="all")
    if name == "buildings": return osm.get_buildings()
    if name == "landuse": return osm.get_landuse()
    if name == "pois": return osm.get_pois()
    if name == "water":
        return osm.get_landuse(custom_filter={"natural": ["water"], "landuse": ["reservoir"]})
    raise ValueError(name)

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--pbf", required=True)
    p.add_argument("--output", default="build/lahore_tiles")
    p.add_argument("--tile-size", type=int, default=TILE_SIZE_M)
    p.add_argument("--max-features", type=int, default=50000)
    p.add_argument("--bbox", nargs=4, type=float, default=DEFAULT_BBOX,
                   metavar=("WEST", "SOUTH", "EAST", "NORTH"))
    a = p.parse_args()
    pbf = Path(a.pbf).expanduser().resolve()
    if not pbf.is_file():
        raise SystemExit(f"PBF file not found: {pbf}")
    out = Path(a.output); out.mkdir(parents=True, exist_ok=True)
    west, south, east, north = a.bbox
    osm = OSM(str(pbf), bounding_box=[west, south, east, north])
    project = Transformer.from_crs("EPSG:4326", LOCAL_CRS, always_xy=True)
    clip = box(west, south, east, north)
    tiles = defaultdict(lambda: defaultdict(list))
    counts = {}

    for layer in ("roads", "water", "landuse", "buildings", "pois"):
        print(f"Extracting {layer} ...", flush=True)
        try:
            gdf = get_layer(osm, layer)
        except Exception as exc:
            print(f"WARNING: {layer} skipped: {exc}")
            counts[layer] = 0
            continue
        if gdf is None or gdf.empty:
            counts[layer] = 0
            continue
        if gdf.crs is None: gdf = gdf.set_crs("EPSG:4326")
        gdf = gdf.to_crs("EPSG:4326")
        gdf = gdf[gdf.geometry.intersects(clip)]
        if len(gdf) > a.max_features:
            print(f"WARNING: capping {layer} at {a.max_features}")
            gdf = gdf.head(a.max_features)
        count = 0
        for _, row in gdf.iterrows():
            geom = row.geometry
            if geom is None or geom.is_empty: continue
            projected = transform(project.transform, geom)
            if projected.is_empty: continue
            if projected.geom_type in ("Polygon", "MultiPolygon", "LineString", "MultiLineString"):
                projected = projected.simplify(SIMPLIFY_M, preserve_topology=True)
            if projected.is_empty: continue
            props = {k: clean(row.get(k)) for k in (
                "name", "highway", "building", "landuse", "natural", "waterway",
                "amenity", "shop", "leisure", "surface", "lanes", "width",
                "bridge", "layer", "railway", "tourism", "office", "public_transport"
            )}
            props = {k:v for k,v in props.items() if v is not None}
            props.update({"osm_id": clean(row.get("id")), "kind": kind(layer, row)})
            feature = {"type":"Feature", "geometry":mapping(projected), "properties":props}
            minx,miny,maxx,maxy = projected.bounds
            x0 = math.floor((minx-ORIGIN_X_M)/a.tile_size)
            x1 = math.floor((maxx-ORIGIN_X_M)/a.tile_size)
            y0 = math.floor((miny-ORIGIN_Y_M)/a.tile_size)
            y1 = math.floor((maxy-ORIGIN_Y_M)/a.tile_size)
            if (x1-x0+1)*(y1-y0+1) > 16: continue
            for tx in range(x0,x1+1):
                for ty in range(y0,y1+1):
                    tilebox = box(ORIGIN_X_M+tx*a.tile_size, ORIGIN_Y_M+ty*a.tile_size,
                                  ORIGIN_X_M+(tx+1)*a.tile_size, ORIGIN_Y_M+(ty+1)*a.tile_size)
                    if tilebox.intersects(projected):
                        tiles[(tx,ty)][layer].append(feature)
            count += 1
        counts[layer] = count
        print(f"  {count} source features", flush=True)

    manifest_tiles = []
    for (tx,ty), layers in sorted(tiles.items()):
        tid = f"lahore_{tx}_{ty}"
        folder = out/tid; folder.mkdir(parents=True, exist_ok=True)
        layer_info = {}
        for layer, features in layers.items():
            filename = f"{layer}.geojson"
            (folder/filename).write_text(json.dumps(
                {"type":"FeatureCollection","features":features}, separators=(",",":")), encoding="utf-8")
            layer_info[layer] = {"file":filename,"features":len(features)}
        manifest_tiles.append({
            "id":tid,"tile_x":tx,"tile_y":ty,
            "origin_x_m":ORIGIN_X_M+tx*a.tile_size,
            "origin_y_m":ORIGIN_Y_M+ty*a.tile_size,
            "size_m":a.tile_size,"layers":layer_info
        })
    manifest = {
        "schema_version":1,"project":"Pakistan Life","region":"Lahore",
        "source":"OpenStreetMap via Geofabrik Pakistan PBF",
        "source_license":"Open Database License (ODbL); attribution required",
        "coordinate_system":"local azimuthal equidistant metres centred on Lahore",
        "center_wgs84":{"longitude":CENTER_LON,"latitude":CENTER_LAT},
        "roblox_scale":"1 metre = 0.5 Roblox studs (apply in importer)",
        "tile_size_m":a.tile_size,
        "world_origin_m":{"x":ORIGIN_X_M,"y":ORIGIN_Y_M},
        "bbox_wgs84":{"west":west,"south":south,"east":east,"north":north},
        "layers":counts,"tiles":manifest_tiles,
        "elevation":{"included":False,"note":"DEM/heightmap is a separate processing stage."}
    }
    (out/"manifest.json").write_text(json.dumps(manifest,indent=2),encoding="utf-8")
    (out/"ATTRIBUTION.txt").write_text(
        "© OpenStreetMap contributors. Data available under the Open Database License (ODbL). "
        "https://www.openstreetmap.org/copyright\n"
        "Source extract: https://download.geofabrik.de/asia/pakistan/\n",encoding="utf-8")
    print(f"Done: {len(manifest_tiles)} tiles in {out.resolve()}")
    print("Vector data only. Review output before Roblox import.")

if __name__ == "__main__":
    main()
