#!/usr/bin/env python3
"""Build Central Lahore roads and named point POIs using GDAL's OSM PBF driver.

Requires the GDAL command-line utility ogr2ogr. Output coordinates are Lahore-
centred azimuthal equidistant metres, ready for the existing Luau converter.
"""
import argparse
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

DEFAULT_BBOX = (74.280, 31.460, 74.420, 31.600)
CENTER_LON, CENTER_LAT = 74.3587, 31.5204
LOCAL_CRS = (
    f"+proj=aeqd +lat_0={CENTER_LAT} +lon_0={CENTER_LON} "
    "+datum=WGS84 +units=m +no_defs"
)
SCALE = 0.5
HIGHWAYS = (
    "motorway", "motorway_link", "trunk", "trunk_link", "primary",
    "primary_link", "secondary", "secondary_link", "tertiary", "tertiary_link",
)
PLACE_TAGS = (
    "amenity", "historic", "tourism", "leisure", "shop", "railway",
    "public_transport", "office", "healthcare", "university", "building", "man_made",
)


def run_ogr2ogr(pbf, layer, destination, bbox, where):
    west, south, east, north = bbox
    command = [
        "ogr2ogr", "-f", "GeoJSON", str(destination), str(pbf), layer,
        "-spat", str(west), str(south), str(east), str(north),
        "-t_srs", LOCAL_CRS, "-where", where,
        "-lco", "RFC7946=NO",
    ]
    subprocess.run(command, check=True)


def read_features(path):
    if not path.exists():
        return []
    with path.open(encoding="utf-8") as handle:
        document = json.load(handle)
    if document.get("type") != "FeatureCollection":
        raise RuntimeError(f"GDAL did not produce a FeatureCollection: {path}")
    return document.get("features", [])


def priority(properties):
    for key in ("historic", "tourism", "healthcare", "university"):
        if properties.get(key) not in (None, "", "no", "yes"):
            return 0
    amenity = str(properties.get("amenity") or "").lower()
    if amenity in {
        "hospital", "clinic", "doctors", "school", "college", "university",
        "place_of_worship", "police", "fire_station", "townhall", "library",
        "courthouse", "bus_station", "marketplace", "community_centre",
    }:
        return 1
    if properties.get("railway") or properties.get("public_transport"):
        return 2
    if properties.get("leisure"):
        return 3
    if properties.get("amenity"):
        return 4
    if properties.get("shop"):
        return 5
    if properties.get("office"):
        return 6
    return 7


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pbf", required=True)
    parser.add_argument("--output", default="build/lahore_central")
    parser.add_argument("--bbox", nargs=4, type=float, default=DEFAULT_BBOX)
    parser.add_argument("--max-roads", type=int, default=30000)
    parser.add_argument("--max-places", type=int, default=1500)
    args = parser.parse_args()

    pbf = Path(args.pbf).resolve()
    if not pbf.is_file():
        raise SystemExit(f"OSM PBF not found: {pbf}")
    if not shutil.which("ogr2ogr"):
        raise SystemExit("ogr2ogr not found; install GDAL (gdal-bin).")
    west, south, east, north = args.bbox
    if not (-180 <= west < east <= 180 and -90 <= south < north <= 90):
        raise SystemExit("Invalid WGS84 bbox.")
    if args.max_roads < 1 or args.max_places < 1:
        raise SystemExit("Feature caps must be positive.")

    output = Path(args.output).resolve()
    output.mkdir(parents=True, exist_ok=True)
    highway_sql = ", ".join("'" + value + "'" for value in HIGHWAYS)
    tag_sql = " OR ".join(f"{tag} IS NOT NULL" for tag in PLACE_TAGS)
    with tempfile.TemporaryDirectory(prefix="lahore-gdal-") as temp:
        temp = Path(temp)
        roads_path, places_path = temp / "roads.geojson", temp / "places.geojson"
        print("GDAL: extracting major road lines...", flush=True)
        run_ogr2ogr(
            pbf, "lines", roads_path, args.bbox,
            f"highway IN ({highway_sql})",
        )
        print("GDAL: extracting named point places...", flush=True)
        run_ogr2ogr(
            pbf, "points", places_path, args.bbox,
            f"name IS NOT NULL AND ({tag_sql})",
        )
        roads = read_features(roads_path)
        places = read_features(places_path)

    road_features = []
    for feature in roads:
        props = feature.get("properties") or {}
        geom = feature.get("geometry") or {}
        if geom.get("type") not in ("LineString", "MultiLineString"):
            continue
        if not props.get("highway") or props.get("highway") not in HIGHWAYS:
            continue
        props = {
            key: props.get(key)
            for key in ("osm_id", "osm_way_id", "name", "highway", "lanes", "width")
            if props.get(key) is not None
        }
        if "osm_id" not in props and "osm_way_id" in props:
            props["osm_id"] = props.pop("osm_way_id")
        road_features.append({"type": "Feature", "geometry": geom, "properties": props})
        if len(road_features) >= args.max_roads:
            break

    candidates = []
    seen = set()
    for feature in places:
        props = feature.get("properties") or {}
        geom = feature.get("geometry") or {}
        name = props.get("name")
        if not isinstance(name, str) or not name.strip() or geom.get("type") != "Point":
            continue
        tag = next(
            ((key, props.get(key)) for key in PLACE_TAGS
             if props.get(key) not in (None, "", "yes", "no")),
            (None, None),
        )
        if not tag[0]:
            continue
        osm_id = props.get("osm_id", props.get("osm_way_id"))
        key = (str(osm_id), name)
        if key in seen:
            continue
        seen.add(key)
        clean_props = {
            "osm_id": osm_id, "name": name,
            "category_key": tag[0], "category": str(tag[1]),
        }
        candidates.append((priority(props), name.casefold(), str(osm_id or ""),
                           {"type": "Feature", "geometry": geom, "properties": clean_props}))
    candidates.sort(key=lambda item: item[:3])
    place_features = [item[3] for item in candidates[:args.max_places]]

    (output / "roads.geojson").write_text(
        json.dumps({"type": "FeatureCollection", "features": road_features},
                   ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    (output / "places.geojson").write_text(
        json.dumps({"type": "FeatureCollection", "features": place_features},
                   ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    manifest = {
        "schema_version": 1, "project": "Pakistan Life", "region": "Central Lahore",
        "bbox_wgs84": {"west": west, "south": south, "east": east, "north": north},
        "center_wgs84": {"longitude": CENTER_LON, "latitude": CENTER_LAT},
        "local_crs": LOCAL_CRS,
        "coordinate_units": "metres from Lahore-centred AEQD origin",
        "scale_studs_per_metre": SCALE,
        "layers": {"roads": len(road_features), "places": len(place_features)},
        "road_filter": list(HIGHWAYS),
        "places_filter": "named OSM point features with at least one supported place tag",
        "source": "OpenStreetMap contributors / Geofabrik Pakistan PBF",
        "license": "ODbL; attribution required",
        "extractor": "GDAL OSM PBF driver",
        "limitations": ["Named places represented only in OSM points layer are included; polygon-only POIs may be absent."],
    }
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    (output / "ATTRIBUTION.txt").write_text(
        "© OpenStreetMap contributors. Data available under the Open Database License (ODbL).\n"
        "https://www.openstreetmap.org/copyright\n"
        "Source extract: https://download.geofabrik.de/asia/pakistan/\n",
        encoding="utf-8")
    print(f"Central Lahore extraction complete: {output}")
    print(f"Road features: {len(road_features)}; named point places: {len(place_features)}")
    print(f"Scale retained: {SCALE} studs/metre")


if __name__ == "__main__":
    main()
