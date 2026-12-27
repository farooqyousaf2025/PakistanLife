#!/usr/bin/env python3
"""Extract a compact Central Lahore roads-and-places dataset from OSM PBF.

This is a separate v1 pipeline. It does not alter the existing full Lahore
pipeline, generated modules, Roblox place, or Workspace.World.
"""
import argparse
import json
from pathlib import Path

import geopandas as gpd
from pyproj import Transformer
from pyrosm import OSM
from shapely.geometry import Point, box, mapping
from shapely.ops import transform

# Initial gameplay-focused Central Lahore extent (WGS84).
DEFAULT_BBOX = (74.280, 31.460, 74.420, 31.600)  # west, south, east, north
CENTER_LON, CENTER_LAT = 74.3587, 31.5204
LOCAL_CRS = (
    f"+proj=aeqd +lat_0={CENTER_LAT} +lon_0={CENTER_LON} "
    "+datum=WGS84 +units=m +no_defs"
)
SCALE_STUDS_PER_METRE = 0.5
MAJOR_HIGHWAYS = {
    "motorway", "motorway_link", "trunk", "trunk_link",
    "primary", "primary_link", "secondary", "secondary_link",
    "tertiary", "tertiary_link",
}
PLACE_TAGS = (
    "amenity", "historic", "tourism", "leisure", "shop",
    "railway", "public_transport", "office", "healthcare",
    "university", "building", "man_made",
)


def clean(value):
    if value is None:
        return None
    try:
        if value != value:
            return None
    except Exception:
        pass
    return value if isinstance(value, (str, int, float, bool)) else str(value)


def first_tag(row):
    for key in PLACE_TAGS:
        value = clean(row.get(key))
        if value and value not in ("yes", "no"):
            return key, str(value)
    return None, None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pbf", required=True, help="Path to Geofabrik Pakistan OSM PBF")
    parser.add_argument("--output", default="build/lahore_central")
    parser.add_argument(
        "--bbox", nargs=4, type=float, default=DEFAULT_BBOX,
        metavar=("WEST", "SOUTH", "EAST", "NORTH"),
    )
    parser.add_argument("--max-roads", type=int, default=30000)
    parser.add_argument("--max-places", type=int, default=1500)
    args = parser.parse_args()

    pbf = Path(args.pbf).expanduser().resolve()
    if not pbf.is_file():
        raise SystemExit(f"OSM PBF not found: {pbf}")
    west, south, east, north = args.bbox
    if west >= east or south >= north:
        raise SystemExit("Invalid bbox: require west < east and south < north")

    output = Path(args.output).expanduser().resolve()
    output.mkdir(parents=True, exist_ok=True)
    clip = box(west, south, east, north)
    osm = OSM(str(pbf), bounding_box=[west, south, east, north])
    project = Transformer.from_crs("EPSG:4326", LOCAL_CRS, always_xy=True)

    print("Extracting major roads...", flush=True)
    roads = osm.get_network(network_type="driving")
    road_features = []
    if roads is not None and not roads.empty:
        roads = roads.to_crs("EPSG:4326") if roads.crs else roads.set_crs("EPSG:4326")
        roads = roads[roads.geometry.notna()]
        roads = roads[roads.geometry.intersects(clip)]
        for _, row in roads.iterrows():
            highway = str(clean(row.get("highway")) or "")
            if highway not in MAJOR_HIGHWAYS:
                continue
            geom = row.geometry.intersection(clip)
            if geom.is_empty:
                continue
            projected = transform(project.transform, geom)
            if projected.geom_type in ("LineString", "MultiLineString"):
                projected = projected.simplify(2.0, preserve_topology=True)
            if projected.is_empty or projected.geom_type not in ("LineString", "MultiLineString"):
                continue
            props = {
                "osm_id": clean(row.get("id")),
                "name": clean(row.get("name")),
                "highway": highway,
                "lanes": clean(row.get("lanes")),
                "width": clean(row.get("width")),
            }
            road_features.append({
                "type": "Feature", "geometry": mapping(projected),
                "properties": {k: v for k, v in props.items() if v is not None},
            })
            if len(road_features) >= args.max_roads:
                print("WARNING: reached --max-roads cap", flush=True)
                break

    print("Extracting named important places...", flush=True)
    pois = osm.get_pois()
    place_features = []
    if pois is not None and not pois.empty:
        pois = pois.to_crs("EPSG:4326") if pois.crs else pois.set_crs("EPSG:4326")
        pois = pois[pois.geometry.notna()]
        pois = pois[pois.geometry.intersects(clip)]

        # Rank civic, educational, healthcare and cultural destinations ahead
        # of generic commercial/office/building POIs when the output is capped.
        def place_priority(tag, category):
            category = str(category or "").lower()
            if tag in {"historic", "tourism", "healthcare", "university"}:
                return 0
            if tag == "amenity" and category in {
                "hospital", "clinic", "doctors", "school", "college",
                "university", "place_of_worship", "police", "fire_station",
                "townhall", "library", "courthouse", "bus_station",
                "marketplace", "community_centre",
            }:
                return 1
            if tag in {"railway", "public_transport"}:
                return 2
            if tag == "leisure":
                return 3
            if tag == "amenity":
                return 4
            if tag == "shop":
                return 5
            if tag == "office":
                return 6
            return 7

        candidates = []
        seen = set()
        for _, row in pois.iterrows():
            name = clean(row.get("name"))
            tag, category = first_tag(row)
            if not name or not tag:
                continue
            geom = row.geometry
            if not isinstance(geom, Point):
                geom = geom.representative_point()
            if geom.is_empty or not clip.covers(geom):
                continue
            osm_id = clean(row.get("id"))
            dedupe_key = (str(osm_id), str(name))
            if dedupe_key in seen:
                continue
            seen.add(dedupe_key)
            candidates.append((
                place_priority(tag, category),
                str(name).casefold(),
                str(osm_id or ""),
                geom,
                osm_id,
                str(name),
                tag,
                category,
            ))

        candidates.sort(key=lambda item: (item[0], item[1], item[2]))
        for _, _, _, geom, osm_id, name, tag, category in candidates[:args.max_places]:
            projected = transform(project.transform, geom)
            props = {
                "osm_id": osm_id, "name": name,
                "category_key": tag, "category": category,
            }
            place_features.append({
                "type": "Feature", "geometry": mapping(projected),
                "properties": {k: v for k, v in props.items() if v is not None},
            })
        if len(candidates) > args.max_places:
            print(
                f"WARNING: retained {args.max_places} of {len(candidates)} named places "
                "using importance priority",
                flush=True,
            )

    roads_doc = {"type": "FeatureCollection", "features": road_features}
    places_doc = {"type": "FeatureCollection", "features": place_features}
    (output / "roads.geojson").write_text(
        json.dumps(roads_doc, ensure_ascii=False, separators=(",", ":")), encoding="utf-8"
    )
    (output / "places.geojson").write_text(
        json.dumps(places_doc, ensure_ascii=False, separators=(",", ":")), encoding="utf-8"
    )
    manifest = {
        "schema_version": 1,
        "project": "Pakistan Life",
        "region": "Central Lahore",
        "bbox_wgs84": {"west": west, "south": south, "east": east, "north": north},
        "center_wgs84": {"longitude": CENTER_LON, "latitude": CENTER_LAT},
        "local_crs": LOCAL_CRS,
        "coordinate_units": "metres from Lahore-centred AEQD origin",
        "scale_studs_per_metre": SCALE_STUDS_PER_METRE,
        "layers": {"roads": len(road_features), "places": len(place_features)},
        "road_filter": sorted(MAJOR_HIGHWAYS),
        "places_filter": "named OSM POIs with at least one supported place tag",
        "source": "OpenStreetMap contributors / Geofabrik Pakistan PBF",
        "license": "ODbL; attribution required",
    }
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    (output / "ATTRIBUTION.txt").write_text(
        "© OpenStreetMap contributors. Data available under the Open Database License (ODbL).\n"
        "https://www.openstreetmap.org/copyright\n"
        "Source extract: https://download.geofabrik.de/asia/pakistan/\n",
        encoding="utf-8",
    )
    print(f"Central Lahore extraction complete: {output}")
    print(f"Major road features: {len(road_features)}")
    print(f"Named places: {len(place_features)}")
    print(f"Scale retained: {SCALE_STUDS_PER_METRE} studs/metre")


if __name__ == "__main__":
    main()
