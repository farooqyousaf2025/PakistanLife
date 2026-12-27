#!/usr/bin/env python3
"""Extract and normalize Overture roads and places for Central Lahore.

Uses the official Overture Maps Python CLI for bbox-limited GeoJSON downloads.
Output is projected to Lahore-centred AEQD metres for Roblox conversion.
"""
import argparse
import json
import math
import shutil
import subprocess
import sys
from pathlib import Path


DEFAULT_BBOX = (74.280, 31.460, 74.420, 31.600)
CENTER_LON, CENTER_LAT = 74.3587, 31.5204
LOCAL_CRS = (
    f"+proj=aeqd +lat_0={CENTER_LAT} +lon_0={CENTER_LON} "
    "+datum=WGS84 +units=m +no_defs"
)
SCALE = 0.5
ALLOWED_ROADS = {
    "motorway", "motorway_link", "trunk", "trunk_link", "primary",
    "primary_link", "secondary", "secondary_link", "tertiary", "tertiary_link",
}


def primary_name(value):
    if isinstance(value, dict):
        return value.get("primary")
    return value if isinstance(value, str) else None


def transform_coordinates(value, transformer):
    if not isinstance(value, list):
        raise ValueError("Invalid GeoJSON coordinates")
    if value and isinstance(value[0], (int, float)):
        if len(value) < 2:
            raise ValueError("Coordinate must contain longitude and latitude")
        x, y = transformer.transform(float(value[0]), float(value[1]))
        if not math.isfinite(x) or not math.isfinite(y):
            raise ValueError("Projection produced a non-finite coordinate")
        return [round(x, 3), round(y, 3)]
    return [transform_coordinates(item, transformer) for item in value]


def load_collection(path):
    document = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(document, dict) or document.get("type") != "FeatureCollection":
        raise RuntimeError(f"Expected GeoJSON FeatureCollection: {path}")
    return document.get("features", [])


def download(kind, bbox, destination):
    executable = shutil.which("overturemaps")
    if not executable:
        raise SystemExit("overturemaps CLI not found; install the overturemaps package.")
    bbox_arg = ",".join(str(value) for value in bbox)
    command = [
        executable, "download", f"--bbox={bbox_arg}",
        f"--type={kind}", "-f", "geojson", "-o", str(destination),
    ]
    print("Running:", " ".join(command), flush=True)
    subprocess.run(command, check=True)


def source_audit(props):
    sources = props.get("sources")
    if not isinstance(sources, list):
        return [], []
    datasets = sorted({str(item.get("dataset")) for item in sources
                       if isinstance(item, dict) and item.get("dataset")})
    licenses = sorted({str(item.get("license")) for item in sources
                       if isinstance(item, dict) and item.get("license")})
    return datasets, licenses


def normalize_roads(features, transformer, limit):
    output, seen = [], set()
    for feature in features:
        if not isinstance(feature, dict):
            continue
        props = feature.get("properties") or {}
        geometry = feature.get("geometry") or {}
        if props.get("subtype") != "road":
            continue
        road_class = props.get("class")
        if road_class not in ALLOWED_ROADS:
            continue
        if geometry.get("type") not in ("LineString", "MultiLineString"):
            continue
        source_id = props.get("id") or feature.get("id")
        if source_id is None:
            continue
        key = str(source_id)
        if key in seen:
            continue
        seen.add(key)
        name = primary_name(props.get("names"))
        try:
            projected = transform_coordinates(geometry.get("coordinates"), transformer)
        except (TypeError, ValueError, OverflowError):
            continue
        if not projected:
            continue
        datasets, licenses = source_audit(props)
        output.append({
            "type": "Feature",
            "geometry": {"type": geometry["type"], "coordinates": projected},
            "properties": {
                "source_id": key,
                "name": name,
                "highway": road_class,
                "source": "Overture Maps transportation",
                "source_datasets": datasets,
                "source_licenses": licenses,
            },
        })
        if len(output) >= limit:
            break
    return output


def confidence_passes(confidence, min_confidence):
    """Return true only for finite numeric confidence meeting the threshold."""
    return (
        not isinstance(confidence, bool)
        and isinstance(confidence, (int, float))
        and math.isfinite(confidence)
        and confidence >= min_confidence
    )


def normalize_places(features, transformer, limit, min_confidence):
    candidates, seen = [], set()
    for feature in features:
        if not isinstance(feature, dict):
            continue
        props = feature.get("properties") or {}
        geometry = feature.get("geometry") or {}
        if geometry.get("type") != "Point":
            continue
        name = primary_name(props.get("names"))
        if not isinstance(name, str) or not name.strip():
            continue
        confidence = props.get("confidence")
        if not confidence_passes(confidence, min_confidence):
            continue
        taxonomy = props.get("taxonomy") or {}
        category = props.get("basic_category") or (
            taxonomy.get("primary") if isinstance(taxonomy, dict) else None
        ) or "place"
        source_id = props.get("id") or feature.get("id")
        if source_id is None:
            continue
        try:
            point = transform_coordinates(geometry.get("coordinates"), transformer)
        except (TypeError, ValueError, OverflowError):
            continue
        dedupe_key = (name.casefold(), round(point[0] / 20), round(point[1] / 20))
        if dedupe_key in seen:
            continue
        seen.add(dedupe_key)
        score = float(confidence) if isinstance(confidence, (int, float)) else -1.0
        datasets, licenses = source_audit(props)
        candidates.append((score, name.casefold(), {
            "type": "Feature",
            "geometry": {"type": "Point", "coordinates": point},
            "properties": {
                "source_id": str(source_id),
                "name": name.strip(),
                "category_key": "overture_taxonomy",
                "category": str(category),
                "confidence": confidence,
                "source": "Overture Maps places",
                "source_datasets": datasets,
                "source_licenses": licenses,
            },
        }))
    candidates.sort(key=lambda item: (-item[0], item[1]))
    return [item[2] for item in candidates[:limit]]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", default="build/lahore_central")
    parser.add_argument("--bbox", nargs=4, type=float, default=DEFAULT_BBOX)
    parser.add_argument("--max-roads", type=int, default=30000)
    parser.add_argument("--max-places", type=int, default=1500)
    parser.add_argument("--min-place-confidence", type=float, default=0.55)
    args = parser.parse_args()
    west, south, east, north = args.bbox
    if not (-180 <= west < east <= 180 and -90 <= south < north <= 90):
        parser.error("Invalid WGS84 bbox")
    if args.max_roads < 1 or args.max_places < 1:
        parser.error("Feature caps must be positive")
    if not (0 <= args.min_place_confidence <= 1):
        parser.error("--min-place-confidence must be between 0 and 1")

    output = Path(args.output).expanduser().resolve()
    output.mkdir(parents=True, exist_ok=True)
    raw = output / "_overture_raw"
    raw.mkdir(exist_ok=True)
    roads_raw, places_raw = raw / "segments.geojson", raw / "places.geojson"

    download("segment", args.bbox, roads_raw)
    download("place", args.bbox, places_raw)

    from pyproj import Transformer

    transformer = Transformer.from_crs("EPSG:4326", LOCAL_CRS, always_xy=True)
    roads = normalize_roads(load_collection(roads_raw), transformer, args.max_roads)
    places = normalize_places(
        load_collection(places_raw), transformer, args.max_places,
        args.min_place_confidence,
    )
    if not roads:
        raise SystemExit("No eligible Overture road segments found in the requested bbox.")
    if not places:
        print("WARNING: no named Overture places passed the confidence filter.", file=sys.stderr)

    for name, features in (("roads", roads), ("places", places)):
        (output / f"{name}.geojson").write_text(
            json.dumps({"type": "FeatureCollection", "features": features},
                       ensure_ascii=False, separators=(",", ":")),
            encoding="utf-8",
        )

    manifest = {
        "schema_version": 1,
        "project": "Pakistan Life",
        "region": "Central Lahore",
        "bbox_wgs84": {"west": west, "south": south, "east": east, "north": north},
        "center_wgs84": {"longitude": CENTER_LON, "latitude": CENTER_LAT},
        "local_crs": LOCAL_CRS,
        "coordinate_units": "metres from Lahore-centred AEQD origin",
        "scale_studs_per_metre": SCALE,
        "layers": {"roads": len(roads), "places": len(places)},
        "source": "Overture Maps monthly GeoParquet release via official overturemaps CLI",
        "transportation_source_note": "Overture transportation includes OpenStreetMap and TomTom/other regional sources; transportation theme is ODbL.",
        "places_confidence_threshold": args.min_place_confidence,
        "places_deduplication": "case-insensitive name and 20 metre projected grid cell",
        "license_note": "Per-feature source dataset and license metadata are retained in normalized GeoJSON. Road layer is ODbL; review current Overture terms before redistribution.",
        "extractor": "Overture Maps Python CLI + pyproj",
        "limitations": [
            "Overture places documentation reports duplicates, junk records and incomplete properties; confidence filtering and spatial deduplication reduce but do not eliminate these issues.",
            "Overture transportation is not independent of OSM; it combines OSM with TomTom and other sources.",
            "This preview includes named road segments and point places only; building footprints and terrain are separate layers.",
        ],
    }
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    (output / "ATTRIBUTION.txt").write_text(
        "Data: Overture Maps Foundation, overturemaps.org.\n"
        "Transportation data includes © OpenStreetMap contributors and is published under ODbL.\n"
        "Attribution guidance: https://docs.overturemaps.org/attribution/\n"
        "Transportation licensing: https://docs.overturemaps.org/guides/transportation/\n",
        encoding="utf-8",
    )
    print(f"Overture Central Lahore extraction complete: {output}")
    print(f"Major roads: {len(roads)}; named places after confidence filter: {len(places)}")
    print(f"Place confidence threshold: {args.min_place_confidence}")
    print(f"Scale retained: {SCALE} studs/metre")


if __name__ == "__main__":
    main()
