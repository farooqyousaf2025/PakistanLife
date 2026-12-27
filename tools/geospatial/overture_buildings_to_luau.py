#!/usr/bin/env python3
"""Convert Overture building footprints into a capped, spatially distributed Luau module.

Footprints are projected into the same Lahore-centred AEQD coordinate system used
by the Central Lahore roads. Each polygon is represented in Roblox as a
minimum-rotated-rectangle massing Part; this is an optimized preview proxy, not
an exact polygon mesh.
"""
import argparse
import hashlib
import json
import math
from collections import defaultdict
from pathlib import Path

from pyproj import Transformer
from shapely.geometry import box, shape
from shapely.affinity import scale as scale_geometry
from shapely.ops import transform

SCALE = 0.5
CRS = "+proj=aeqd +lat_0=31.5204 +lon_0=74.3587 +datum=WGS84 +units=m +no_defs"
WEST, SOUTH, EAST, NORTH = 74.28, 31.46, 74.42, 31.60
TRANSFORMER = Transformer.from_crs("EPSG:4326", CRS, always_xy=True)


def lua_string(value):
    return json.dumps(str(value), ensure_ascii=False)


def stable_variation(value):
    digest = hashlib.sha1(str(value).encode("utf-8")).digest()
    return int.from_bytes(digest[:4], "big") / 0xFFFFFFFF


def estimate_height(props, key, footprint_area):
    raw = props.get("height")
    if isinstance(raw, (int, float)) and math.isfinite(raw) and 2.5 <= raw <= 250:
        return float(raw), "source_height"
    floors = props.get("num_floors")
    if isinstance(floors, (int, float)) and math.isfinite(floors) and 1 <= floors <= 80:
        return float(floors) * 3.2, "estimated_from_floors"

    kind = str(props.get("subtype") or props.get("class") or "").lower()
    variation = stable_variation(key)
    if kind in {"house", "residential"}:
        floors_est = 1 + int(variation * 3)
    elif kind in {"commercial", "office", "apartments"}:
        floors_est = 2 + int(variation * 5)
    elif kind in {"university", "school", "college", "hospital"}:
        floors_est = 2 + int(variation * 4)
    elif kind in {"mosque", "religious"}:
        floors_est = 1 + int(variation * 3)
    else:
        # Most Overture records in this area have no class or height metadata.
        # Use footprint area to vary plausible low-rise massing, not one shared height.
        if footprint_area < 30:
            floors_est = 1 + int(variation * 2)
        elif footprint_area < 100:
            floors_est = 1 + int(variation * 3)
        elif footprint_area < 300:
            floors_est = 2 + int(variation * 4)
        elif footprint_area < 800:
            floors_est = 2 + int(variation * 6)
        else:
            floors_est = 3 + int(variation * 7)
    return floors_est * 3.2, "estimated_area_and_class"


def rectangle_record(feature, clip_geometry, grid_bounds, grid_size):
    geometry = feature.get("geometry")
    if not geometry:
        return None
    try:
        geom = transform(TRANSFORMER.transform, shape(geometry))
        geom = geom.intersection(clip_geometry)
        if geom.is_empty or geom.area < 10:
            return None
        if geom.geom_type == "MultiPolygon":
            geom = max(geom.geoms, key=lambda g: g.area)
        if geom.geom_type != "Polygon":
            return None
        rect = geom.minimum_rotated_rectangle
        coords = list(rect.exterior.coords)
        edges = []
        for a, b in zip(coords, coords[1:]):
            dx, dz = b[0] - a[0], b[1] - a[1]
            length = math.hypot(dx, dz)
            if length > 0:
                edges.append((length, dx, dz))
        if not edges:
            return None
        edges.sort(reverse=True)
        length_m, dx, dz = edges[0]
        width_m = edges[1][0] if len(edges) > 1 else 0
        if width_m < 2 or length_m < 2:
            return None
        cx, cz = rect.centroid.x, rect.centroid.y
        # Shrink the oriented proxy slightly inside its source envelope to create
        # visible separation between adjacent buildings in this low-poly preview.
        proxy_rect = scale_geometry(rect, xfact=0.90, yfact=0.90, origin="centroid")
        minx, minz, maxx, maxz = grid_bounds
        gx = min(grid_size - 1, max(0, int((cx - minx) / max(maxx - minx, 1) * grid_size)))
        gz = min(grid_size - 1, max(0, int((cz - minz) / max(maxz - minz, 1) * grid_size)))
        props = feature.get("properties") or {}
        sources = props.get("sources") or []
        source_id = next((s.get("record_id") for s in sources if s.get("record_id")), None)
        key = source_id or f"{cx:.2f}:{cz:.2f}"
        area = geom.area
        height_m, height_source = estimate_height(props, key, area)
        importance = 0
        subtype = str(props.get("subtype") or "").lower()
        klass = str(props.get("class") or "").lower()
        if subtype in {"medical", "education", "religious", "civic", "transportation"}:
            importance += 3
        if klass in {"hospital", "university", "school", "college", "mosque", "library"}:
            importance += 4
        floors = props.get("num_floors") or 0
        score = math.log1p(area) + min(float(floors), 20) * 0.18 + importance
        return {
            "cell": (gx, gz), "score": score, "id": key,
            "x": cx * SCALE, "z": cz * SCALE,
            "length": length_m * 0.90 * SCALE, "width": width_m * 0.90 * SCALE,
            "height": height_m * SCALE, "yaw": -math.atan2(dz, dx), "height_source": height_source,
            "_proxy_polygon": proxy_rect,
            "class": klass or subtype or "unclassified",
            "area": area, "license": "ODbL-1.0",
        }
    except Exception:
        return None


def filter_overlapping_proxies(records, max_buildings, overlap_threshold=0.20):
    """Reject proxy rectangles that substantially overlap already selected proxies."""
    accepted = []
    spatial = defaultdict(list)
    cell_size = 40.0

    for record in records:
        polygon = record["_proxy_polygon"]
        minx, minz, maxx, maxz = polygon.bounds
        keys = [
            (gx, gz)
            for gx in range(math.floor(minx / cell_size), math.floor(maxx / cell_size) + 1)
            for gz in range(math.floor(minz / cell_size), math.floor(maxz / cell_size) + 1)
        ]
        nearby_ids = set()
        for key in keys:
            nearby_ids.update(spatial.get(key, []))

        overlaps = False
        for index in nearby_ids:
            other = accepted[index]["_proxy_polygon"]
            if not polygon.intersects(other):
                continue
            intersection_area = polygon.intersection(other).area
            denominator = min(polygon.area, other.area)
            if denominator > 0 and intersection_area / denominator > overlap_threshold:
                overlaps = True
                break
        if overlaps:
            continue

        accepted_index = len(accepted)
        accepted.append(record)
        for key in keys:
            spatial[key].append(accepted_index)
        if len(accepted) >= max_buildings:
            break

    for record in accepted:
        record.pop("_proxy_polygon", None)
    return accepted


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--max-buildings", type=int, default=6000)
    parser.add_argument("--grid", type=int, default=55)
    parser.add_argument("--per-cell", type=int, default=2)
    args = parser.parse_args()

    source = Path(args.input)
    output = Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)

    clip_ll = box(WEST, SOUTH, EAST, NORTH)
    clip_xy = transform(TRANSFORMER.transform, clip_ll)
    minx, minz, maxx, maxz = clip_xy.bounds
    buckets = defaultdict(list)
    counts = {"read": 0, "kept_geometry": 0, "underground_skipped": 0}

    with source.open("r", encoding="utf-8") as handle:
        collection = json.load(handle)

    for feature in collection.get("features", []):
        counts["read"] += 1
        props = feature.get("properties") or {}
        if props.get("is_underground"):
            counts["underground_skipped"] += 1
            continue
        record = rectangle_record(feature, clip_xy, (minx, minz, maxx, maxz), args.grid)
        if not record:
            continue
        counts["kept_geometry"] += 1
        bucket = buckets[record["cell"]]
        bucket.append(record)
        bucket.sort(key=lambda item: (item["score"], item["area"]), reverse=True)
        del bucket[args.per_cell:]

    selected = []
    for cell in sorted(buckets):
        selected.extend(buckets[cell])
    selected.sort(key=lambda item: (item["score"], item["area"]), reverse=True)
    selected = filter_overlapping_proxies(selected, args.max_buildings)

    rows = []
    for item in selected:
        rows.append(
            "{id = " + lua_string(item["id"])
            + ", x = " + repr(round(item["x"], 2))
            + ", z = " + repr(round(item["z"], 2))
            + ", length = " + repr(round(item["length"], 2))
            + ", width = " + repr(round(item["width"], 2))
            + ", yaw = " + repr(round(item["yaw"], 5))
            + ", height = " + repr(round(item["height"], 2))
            + ", heightSource = " + lua_string(item["height_source"])
            + ", class = " + lua_string(item["class"])
            + ", area = " + repr(round(item["area"], 1))
            + ", license = " + lua_string(item["license"]) + "}"
        )

    output.write_text(
        "-- Generated by overture_buildings_to_luau.py; do not edit manually.\n"
        "return {\n" + ",\n".join(rows) + "\n}\n",
        encoding="utf-8",
    )
    metadata = {
        "schema_version": 1,
        "source": "Overture Maps building theme; OpenStreetMap source records where indicated",
        "license": "ODbL-1.0 for OSM-sourced features; inspect per-feature source metadata before redistribution",
        "projection": CRS,
        "scale_studs_per_metre": SCALE,
        "representation": "minimum rotated rectangle massing proxy from clipped polygon footprint",
        "height_policy": "source height, else num_floors*3.2m, else deterministic class/footprint-area-based low-rise estimate",
        "proxy_spacing": "oriented rectangles reduced to 90% and screened for substantial overlap",
        "limits": {"max_buildings": args.max_buildings, "grid": args.grid, "per_cell": args.per_cell},
        "counts": {**counts, "generated": len(selected)},
    }
    output.with_name("buildings-generation.json").write_text(
        json.dumps(metadata, indent=2), encoding="utf-8"
    )
    print("Features read:", counts["read"])
    print("Usable footprints:", counts["kept_geometry"])
    print("Underground skipped:", counts["underground_skipped"])
    print("Buildings generated:", len(selected))
    print("Output:", output)
    print("Metadata:", output.with_name("buildings-generation.json"))


if __name__ == "__main__":
    main()
