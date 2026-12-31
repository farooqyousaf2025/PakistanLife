#!/usr/bin/env python3
"""Fetch Lahore OpenStreetMap data from the Overpass API.

This script downloads bounded OpenStreetMap extracts for Lahore, Pakistan
under the Open Database License (ODbL):

- Lahore City Tehsil and Lahore District administrative boundaries
  (OSM relations 16117507 and 16117666).
- Major named places/landmarks across the Lahore City Tehsil bounding box
  (historic, tourism, public amenities, leisure, transport, government).
- Major roads (motorway, trunk, primary, secondary, tertiary and links)
  inside the Central Lahore preview bounding box.
- Waterways and water bodies inside the Central Lahore preview bounding box.

The raw JSON extracts are written outside the repository (default
``C:\\PakistanLifeData\\osm``) together with ``fetch-metadata.json`` recording
the endpoint, source timestamps, query text, feature counts and attribution.
Run ``tools/geospatial/osm_lahore_to_luau.py`` afterwards to project the data
and generate compact Luau modules.

Only Python's standard library is required.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import pathlib
import time
import urllib.error
import urllib.parse
import urllib.request

DEFAULT_ENDPOINT = "https://overpass-api.de/api/interpreter"
DEFAULT_OUTPUT = r"C:\PakistanLifeData\osm"
DEFAULT_PREVIEW_BBOX = "31.4496,74.2644,31.6031,74.4320"
CITY_TEHSIL_BBOX = "31.44004,74.17369,31.66988,74.39038"
CITY_TEHSIL_RELATION = 16117507
LAHORE_DISTRICT_RELATION = 16117666
USER_AGENT = "PakistanLife-LahoreMap/0.1 (local development; OpenStreetMap data)"
ATTRIBUTION = "\u00a9 OpenStreetMap contributors"
LICENSE = "ODbL-1.0"

MAJOR_PLACE_FILTERS = [
    'nwr["historic"]',
    'nwr["tourism"~"attraction|museum|gallery|monument|viewpoint|zoo|theme_park|aquarium|artwork"]',
    'nwr["amenity"~"place_of_worship|university|college|hospital|library|theatre|arts_centre|townhall|police|fire_station|bus_station|courthouse|prison|marketplace|cinema|planetarium|ferry_terminal"]',
    'nwr["leisure"~"park|garden|stadium|sports_centre|golf_course|nature_reserve"]',
    'nwr["railway"~"station|halt|tram_stop"]',
    'nwr["aeroway"~"aerodrome|helipad|terminal"]',
    'nwr["office"="government"]',
]

ROAD_HIGHWAY_REGEX = "^(motorway|trunk|primary|secondary|tertiary)(_link)?$"

# Curated major landmarks (all inside the Central Lahore preview ground bounds)
# fetched with full geometry so the Roblox importer can build footprint-based 3D
# placeholder models at their true OpenStreetMap locations.
CURATED_LANDMARK_IDS = {
    "nodes": [99021896, 2953146416, 5757363339],
    "ways": [
        105841051,  # Lahore Fort
        232344024,  # Shalimar Gardens
        232401426,  # Minar-e-Pakistan
        232401428,  # Iqbal Park
        246128683,  # Race Course Park
        290937634,  # Lahore Zoo
        290937635,  # Jinnah Gardens
        291782544,  # Hazuri Bagh
        475247487,  # Hazuri Bagh Pavilion
        611326939,  # Punjab Assembly
        611902502,  # Tomb of Ali Mardan Khan
        611950744,  # Islamic Summit Minar
        618368056,  # Tomb of Jan Muhammad Hazoori
        621947799,  # Tomb of Mian Mir
        781643992,  # Emporium Market
        822652039,  # Allama Iqbal International Airport
        1079889276, # Sher Singh's Baradari
    ],
    "relations": [],
}


def build_queries(preview_bbox: str) -> dict[str, str]:
    bbox = preview_bbox
    curated_parts = []
    for element_type, ids in CURATED_LANDMARK_IDS.items():
        for element_id in ids:
            curated_parts.append(f"  {element_type[:-1]}({element_id});")
    return {
        "boundaries": (
            "[out:json][timeout:120];\n"
            "(\n"
            f"  relation({CITY_TEHSIL_RELATION});\n"
            f"  relation({LAHORE_DISTRICT_RELATION});\n"
            ");\n"
            "out geom;\n"
        ),
        "curated": (
            "[out:json][timeout:120];\n"
            "(\n"
            + "\n".join(curated_parts)
            + "\n);\n"
            "out geom;\n"
        ),
        "places": (
            "[out:json][timeout:240];\n"
            "(\n"
            + "\n".join(f"  {item}({CITY_TEHSIL_BBOX});" for item in MAJOR_PLACE_FILTERS)
            + "\n);\nout center tags;\n"
        ),
        "roads": (
            "[out:json][timeout:300];\n"
            "(\n"
            f'  way["highway"~"{ROAD_HIGHWAY_REGEX}"]({bbox});\n'
            ");\n"
            "out geom;\n"
        ),
        "water": (
            "[out:json][timeout:300];\n"
            "(\n"
            f'  way["waterway"~"river|canal|stream|drain"]({bbox});\n'
            f'  nwr["natural"="water"]({bbox});\n'
            f'  nwr["landuse"="reservoir"]({bbox});\n'
            ");\n"
            "out geom;\n"
        ),
    }


def overpass_request(
    endpoint: str,
    query: str,
    *,
    timeout: int = 300,
    attempts: int = 3,
) -> tuple[bytes, dict]:
    data = urllib.parse.urlencode({"data": query}).encode("utf-8")
    headers = {"User-Agent": USER_AGENT}
    last_error: Exception | None = None
    for attempt in range(1, attempts + 1):
        request = urllib.request.Request(endpoint, data=data, headers=headers)
        try:
            with urllib.request.urlopen(request, timeout=timeout) as response:
                return response.read(), dict(response.headers)
        except (urllib.error.URLError, TimeoutError, OSError) as error:
            last_error = error
            print(f"  attempt {attempt}/{attempts} failed: {error}")
            if attempt < attempts:
                time.sleep(5 * attempt)
    raise SystemExit(f"Overpass request failed: {last_error}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", default=DEFAULT_OUTPUT, help="Directory for raw OSM JSON")
    parser.add_argument("--endpoint", default=DEFAULT_ENDPOINT, help="Overpass API interpreter URL")
    parser.add_argument(
        "--preview-bbox",
        default=DEFAULT_PREVIEW_BBOX,
        help="Central Lahore preview bbox: south,west,north,east",
    )
    parser.add_argument("--refresh", action="store_true", help="Re-download files that already exist")
    args = parser.parse_args()

    output = pathlib.Path(args.output).expanduser().resolve()
    output.mkdir(parents=True, exist_ok=True)
    queries = build_queries(args.preview_bbox)
    filenames = {
        "boundaries": "lahore_boundaries.json",
        "curated": "lahore_curated_landmarks.json",
        "places": "lahore_major_places.json",
        "roads": "lahore_major_roads.json",
        "water": "lahore_water.json",
    }

    metadata_path = output / "fetch-metadata.json"
    metadata: dict = {}
    if metadata_path.is_file() and not args.refresh:
        try:
            metadata = json.loads(metadata_path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            metadata = {}

    files_meta: dict[str, dict] = dict(metadata.get("files", {}))
    for name, query in queries.items():
        filename = filenames[name]
        target = output / filename
        doc = None
        if target.is_file() and not args.refresh:
            try:
                doc = json.loads(target.read_text(encoding="utf-8"))
                print(f"{filename}: reusing existing file ({target.stat().st_size} bytes)")
            except (OSError, json.JSONDecodeError):
                doc = None
        if doc is None:
            print(f"{filename}: querying {args.endpoint} ...", flush=True)
            raw, _headers = overpass_request(args.endpoint, query)
            target.write_bytes(raw)
            doc = json.loads(raw)
            print(f"{filename}: {len(raw)} bytes, {len(doc.get('elements', []))} elements")
        elements = doc.get("elements", [])
        files_meta[filename] = {
            "query": query,
            "element_count": len(elements),
            "bytes": target.stat().st_size,
            "osm_base_timestamp": doc.get("osm3s", {}).get("timestamp_osm_base"),
            "areas_base_timestamp": doc.get("osm3s", {}).get("timestamp_areas_base"),
            "copyright": doc.get("osm3s", {}).get("copyright"),
        }

    metadata = {
        "schema_version": 1,
        "source": "OpenStreetMap via Overpass API",
        "endpoint": args.endpoint,
        "fetched_at_utc": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "license": LICENSE,
        "attribution": ATTRIBUTION,
        "boundaries": {
            "LahoreCityTehsil": CITY_TEHSIL_RELATION,
            "LahoreDistrict": LAHORE_DISTRICT_RELATION,
        },
        "curated_landmark_osm_ids": CURATED_LANDMARK_IDS,
        "city_bbox": [float(v) for v in CITY_TEHSIL_BBOX.split(",")],
        "preview_bbox": [float(v) for v in args.preview_bbox.split(",")],
        "files": files_meta,
    }
    metadata_path.write_text(json.dumps(metadata, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote {metadata_path}")


if __name__ == "__main__":
    main()
