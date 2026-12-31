#!/usr/bin/env python3
"""Convert fetched Lahore OpenStreetMap JSON into game-coordinate Luau modules.

Inputs (from ``tools/geospatial/fetch_lahore_osm.py``):

- ``lahore_boundaries.json``        \u2014 Lahore City Tehsil / District boundary geometry
- ``lahore_curated_landmarks.json`` \u2014 curated major landmarks with footprint geometry
- ``lahore_major_places.json``      \u2014 major named places and landmarks in Lahore City
- ``lahore_major_roads.json``       \u2014 major roads in the Central Lahore preview extent
- ``lahore_water.json``             \u2014 waterways and water bodies in the preview extent
- ``fetch-metadata.json``           \u2014 endpoint, timestamps, attribution

Outputs under ``src/shared/GeneratedLahoreOSM/``:

- ``Boundary.lua``       \u2014 administrative boundary rings in Roblox coordinates
- ``MajorLandmarks.lua`` \u2014 curated 3D landmark records (coordinates + footprint rings)
- ``Places.lua``         \u2014 major places with names, category, lat/lon and Roblox x/z
- ``Roads.lua``          \u2014 major OSM roads (same schema as GeneratedLahoreCentral/Roads.lua)
- ``Water.lua``          \u2014 waterways / water polygons in the preview extent
- ``Index.lua``          \u2014 convenience registry module
- ``generation.json``    \u2014 source and processing metadata

Projection matches the existing Central Lahore dataset: WGS84 azimuthal
equidistant centred on (31.5204 N, 74.3587 E), implemented with Vincenty's
geodesic inverse (verified against existing Overture-derived landmark
coordinates), scaled at 0.5 Roblox studs per metre with +X east and +Z north.

Also writes a compact provenance manifest to
``data/geospatial/lahore-osm-manifest.json`` (no raw OSM data in Git).
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import pathlib
from collections import Counter

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
DEFAULT_INPUT = pathlib.Path(r"C:\PakistanLifeData\osm")
DEFAULT_OUTPUT = REPO_ROOT / "src" / "shared" / "GeneratedLahoreOSM"
DEFAULT_MANIFEST = REPO_ROOT / "data" / "geospatial" / "lahore-osm-manifest.json"

CENTER_LAT = 31.5204
CENTER_LON = 74.3587
SCALE = 0.5

# Central Lahore preview ground bounds in Roblox studs (see GameConfig.Map and
# LahoreCentralImporter.lua).
PREVIEW_MIN_X = -4480.0
PREVIEW_MAX_X = 3480.0
PREVIEW_MIN_Z = -3920.0
PREVIEW_MAX_Z = 4580.0

WGS84_A = 6378137.0
WGS84_F = 1.0 / 298.257223563
WGS84_B = (1.0 - WGS84_F) * WGS84_A

# Curated OpenStreetMap landmarks that receive footprint-based 3D placeholder models
# in the standalone preview. Each entry maps the OSM element id to a Roblox archetype
# and an English display name. Keeping this whitelist explicit makes the 3D set
# reviewable and deterministic while the wider Places.lua layer remains data-driven.
CURATED_LANDMARKS = {
    "way/105841051": ("fort", "Lahore Fort"),
    "node/5757363339": ("gate", "Chauburji"),
    "way/232401426": ("minaret", "Minar-e-Pakistan"),
    "way/232344024": ("garden", "Shalimar Gardens"),
    "way/291782544": ("garden", "Hazuri Bagh"),
    "way/475247487": ("pavilion", "Hazuri Bagh Pavilion"),
    "way/246128683": ("garden", "Race Course Park"),
    "way/290937634": ("zoo", "Lahore Zoo"),
    "way/290937635": ("garden", "Jinnah Gardens"),
    "way/232401428": ("park", "Iqbal Park"),
    "way/611326939": ("assembly", "Punjab Assembly"),
    "way/611902502": ("tomb", "Tomb of Ali Mardan Khan"),
    "way/611950744": ("monument", "Islamic Summit Minar"),
    "way/618368056": ("tomb", "Tomb of Jan Muhammad Hazoori"),
    "way/621947799": ("tomb", "Tomb of Mian Mir"),
    "way/781643992": ("market", "Emporium Market"),
    "way/822652039": ("airport", "Allama Iqbal International Airport"),
    "way/1079889276": ("pavilion", "Sher Singh's Baradari"),
    "node/2953146416": ("civic", "Lahore High Court"),
    "node/99021896": ("market", "Liberty Market"),
}
SIMPLIFY_TOLERANCE_STUDS = 0.5


def vincenty_inverse(lat1: float, lon1: float, lat2: float, lon2: float) -> tuple[float, float]:
    """Return geodesic distance (metres) and forward azimuth (degrees from north)."""
    phi1, lam1 = math.radians(lat1), math.radians(lon1)
    phi2, lam2 = math.radians(lat2), math.radians(lon2)
    u1 = math.atan((1.0 - WGS84_F) * math.tan(phi1))
    u2 = math.atan((1.0 - WGS84_F) * math.tan(phi2))
    lon_delta = lam2 - lam1
    lam = lon_delta
    sin_u1, cos_u1 = math.sin(u1), math.cos(u1)
    sin_u2, cos_u2 = math.sin(u2), math.cos(u2)
    sin_sigma = cos_sigma = sigma = cos_sq_alpha = cos_2sigma_m = 0.0
    for _ in range(200):
        sin_lam, cos_lam = math.sin(lam), math.cos(lam)
        sin_sigma = math.hypot(
            cos_u2 * sin_lam,
            cos_u1 * sin_u2 - sin_u1 * cos_u2 * cos_lam,
        )
        if sin_sigma == 0.0:
            return 0.0, 0.0
        cos_sigma = sin_u1 * sin_u2 + cos_u1 * cos_u2 * cos_lam
        sigma = math.atan2(sin_sigma, cos_sigma)
        sin_alpha = cos_u1 * cos_u2 * sin_lam / sin_sigma
        cos_sq_alpha = 1.0 - sin_alpha * sin_alpha
        cos_2sigma_m = (
            cos_sigma - 2.0 * sin_u1 * sin_u2 / cos_sq_alpha
            if cos_sq_alpha != 0.0
            else 0.0
        )
        c = WGS84_F / 16.0 * cos_sq_alpha * (4.0 + WGS84_F * (4.0 - 3.0 * cos_sq_alpha))
        previous = lam
        lam = lon_delta + (1.0 - c) * WGS84_F * sin_alpha * (
            sigma
            + c
            * sin_sigma
            * (cos_2sigma_m + c * cos_sigma * (-1.0 + 2.0 * cos_2sigma_m * cos_2sigma_m))
        )
        if abs(lam - previous) < 1e-12:
            break
    u_sq = cos_sq_alpha * (WGS84_A * WGS84_A - WGS84_B * WGS84_B) / (WGS84_B * WGS84_B)
    a_coef = 1.0 + u_sq / 16384.0 * (4096.0 + u_sq * (-768.0 + u_sq * (320.0 - 175.0 * u_sq)))
    b_coef = u_sq / 1024.0 * (256.0 + u_sq * (-128.0 + u_sq * (74.0 - 47.0 * u_sq)))
    delta_sigma = b_coef * sin_sigma * (
        cos_2sigma_m
        + b_coef
        / 4.0
        * (
            cos_sigma * (-1.0 + 2.0 * cos_2sigma_m * cos_2sigma_m)
            - b_coef
            / 6.0
            * cos_2sigma_m
            * (-3.0 + 4.0 * sin_sigma * sin_sigma)
            * (-3.0 + 4.0 * cos_2sigma_m * cos_2sigma_m)
        )
    )
    distance = WGS84_B * a_coef * (sigma - delta_sigma)
    azimuth = math.degrees(math.atan2(cos_u2 * math.sin(lam), cos_u1 * sin_u2 - sin_u1 * cos_u2 * math.cos(lam)))
    return distance, azimuth % 360.0


def project(lat: float, lon: float) -> tuple[float, float]:
    """Project WGS84 lat/lon to Roblox studs in the Central Lahore coordinate frame."""
    distance, azimuth = vincenty_inverse(CENTER_LAT, CENTER_LON, lat, lon)
    azimuth_rad = math.radians(azimuth)
    x = distance * math.sin(azimuth_rad) * SCALE
    z = distance * math.cos(azimuth_rad) * SCALE
    return x, z


def in_preview(x: float, z: float) -> bool:
    return PREVIEW_MIN_X <= x <= PREVIEW_MAX_X and PREVIEW_MIN_Z <= z <= PREVIEW_MAX_Z


def lua_string(value: str) -> str:
    return json.dumps(str(value), ensure_ascii=False)


def lua_number(value: float, digits: int = 3) -> str:
    text = f"{value:.{digits}f}"
    if "." in text:
        text = text.rstrip("0").rstrip(".")
    return text if text not in ("-0", "") else "0"


def lua_optional_string(value: str | None) -> str:
    return "nil" if value is None else lua_string(value)


def sha256_file(path: pathlib.Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_json(path: pathlib.Path) -> dict:
    if not path.is_file():
        raise SystemExit(f"Missing input file: {path}. Run fetch_lahore_osm.py first.")
    return json.loads(path.read_text(encoding="utf-8"))


def stitch_rings(segments: list[list[tuple[float, float]]]) -> tuple[list[list[tuple[float, float]]], int]:
    """Join boundary way segments end-to-end into closed rings.

    Returns (rings, unclosed_count).  Coordinates are rounded to 7 decimals
    for endpoint matching.
    """
    remaining = []
    for segment in segments:
        cleaned = [(round(lat, 7), round(lon, 7)) for lat, lon in segment]
        if len(cleaned) >= 2:
            remaining.append(cleaned)
    rings: list[list[tuple[float, float]]] = []
    unclosed = 0
    while remaining:
        current = remaining.pop(0)
        extended = True
        while extended and current[0] != current[-1]:
            extended = False
            for index, segment in enumerate(remaining):
                if segment[0] == current[-1]:
                    current = current + segment[1:]
                elif segment[-1] == current[-1]:
                    current = current + list(reversed(segment))[1:]
                elif segment[-1] == current[0]:
                    current = segment + current[1:]
                elif segment[0] == current[0]:
                    current = list(reversed(segment)) + current[1:]
                else:
                    continue
                remaining.pop(index)
                extended = True
                break
        if current[0] != current[-1]:
            unclosed += 1
            if current[0] != current[-1]:
                current = current + [current[0]]
        rings.append(current)
    return rings, unclosed


def convert_boundaries(doc: dict) -> list[dict]:
    entries = []
    for relation in sorted(doc.get("elements", []), key=lambda item: item.get("id", 0)):
        if relation.get("type") != "relation":
            continue
        tags = relation.get("tags", {})
        outer_segments = []
        inner_segments = []
        for member in relation.get("members", []):
            if member.get("type") != "way":
                continue
            geometry = member.get("geometry") or []
            segment = [(point["lat"], point["lon"]) for point in geometry if "lat" in point and "lon" in point]
            if len(segment) < 2:
                continue
            role = member.get("role", "outer")
            (inner_segments if role == "inner" else outer_segments).append(segment)
        outer_rings, outer_unclosed = stitch_rings(outer_segments)
        inner_rings, inner_unclosed = stitch_rings(inner_segments)
        rings = []
        for ring in outer_rings:
            rings.append({"role": "outer", "points": [project(lat, lon) for lat, lon in ring]})
        for ring in inner_rings:
            rings.append({"role": "inner", "points": [project(lat, lon) for lat, lon in ring]})
        entries.append(
            {
                "id": f"relation/{relation['id']}",
                "name": tags.get("name:en") or tags.get("name") or str(relation["id"]),
                "localName": tags.get("name"),
                "nameEn": tags.get("name:en"),
                "adminLevel": tags.get("admin_level"),
                "boundary": tags.get("boundary"),
                "place": tags.get("place"),
                "pointCount": sum(len(ring["points"]) for ring in rings),
                "unclosedRings": outer_unclosed + inner_unclosed,
                "rings": rings,
            }
        )
    return entries


def pick_category(tags: dict) -> tuple[str | None, str | None]:
    for key in ("historic", "tourism", "amenity", "leisure", "railway", "aeroway", "office"):
        value = tags.get(key)
        if value:
            return key, value
    return None, None


def convert_places(doc: dict) -> list[dict]:
    entries = []
    seen = set()
    for element in doc.get("elements", []):
        tags = element.get("tags", {})
        name = tags.get("name:en") or tags.get("name")
        if not name:
            continue
        element_type = element.get("type")
        element_id = element.get("id")
        key = f"{element_type}/{element_id}"
        if key in seen:
            continue
        seen.add(key)
        center = element.get("center") or element
        lat, lon = center.get("lat"), center.get("lon")
        if lat is None or lon is None:
            continue
        x, z = project(float(lat), float(lon))
        category, value = pick_category(tags)
        entries.append(
            {
                "id": key,
                "osmType": element_type,
                "osmId": int(element_id),
                "name": tags.get("name:en") or tags.get("name"),
                "localName": tags.get("name"),
                "nameEn": tags.get("name:en"),
                "category": category,
                "type": value,
                "religion": tags.get("religion"),
                "lat": round(float(lat), 7),
                "lon": round(float(lon), 7),
                "x": round(x, 3),
                "z": round(z, 3),
                "inPreview": in_preview(x, z),
            }
        )

    category_order = {"historic": 0, "tourism": 1, "amenity": 2, "leisure": 3, "railway": 4, "aeroway": 5, "office": 6}
    entries.sort(key=lambda item: (category_order.get(item["category"], 9), (item["name"] or "").casefold(), item["id"]))
    return entries


def way_points(element: dict) -> list[tuple[float, float]]:
    points = []
    for node in element.get("geometry") or []:
        if "lat" in node and "lon" in node:
            points.append(project(float(node["lat"]), float(node["lon"])))
    return points


def convert_roads(doc: dict) -> list[dict]:
    entries = []
    for element in doc.get("elements", []):
        if element.get("type") != "way":
            continue
        tags = element.get("tags", {})
        points = way_points(element)
        if len(points) < 2:
            continue
        entries.append(
            {
                "id": f"way/{element['id']}",
                "name": tags.get("name"),
                "layer": "roads",
                "geometry": "LineString",
                "points": [(round(x, 2), round(z, 2)) for x, z in points],
                "highway": tags.get("highway"),
                "lanes": tags.get("lanes"),
                "oneway": tags.get("oneway"),
                "bridge": tags.get("bridge"),
                "tunnel": tags.get("tunnel"),
            }
        )
    entries.sort(key=lambda item: (item["highway"] or "", item["id"]))
    return entries


def convert_water(doc: dict) -> list[dict]:
    entries = []
    for element in doc.get("elements", []):
        element_type = element.get("type")
        tags = element.get("tags", {})
        if element_type == "node":
            lat, lon = element.get("lat"), element.get("lon")
            if lat is None or lon is None:
                continue
            x, z = project(float(lat), float(lon))
            entries.append(
                {
                    "id": f"node/{element['id']}",
                    "name": tags.get("name"),
                    "kind": tags.get("natural") or tags.get("waterway") or tags.get("landuse") or "water",
                    "geometry": "Point",
                    "points": [(round(x, 2), round(z, 2))],
                }
            )
            continue
        if element_type != "way":
            continue
        points = way_points(element)
        if len(points) < 2:
            continue
        closed = points[0] == points[-1] and len(points) >= 4
        kind = tags.get("waterway") or tags.get("natural") or tags.get("landuse") or "water"
        entries.append(
            {
                "id": f"way/{element['id']}",
                "name": tags.get("name"),
                "kind": kind,
                "geometry": "Polygon" if closed else "LineString",
                "points": [(round(x, 2), round(z, 2)) for x, z in points],
            }
        )
    entries.sort(key=lambda item: (item["kind"] or "", item["id"]))
    return entries


def segment_distance(point: tuple[float, float], a: tuple[float, float], b: tuple[float, float]) -> float:
    dx, dz = b[0] - a[0], b[1] - a[1]
    if dx == 0.0 and dz == 0.0:
        return math.hypot(point[0] - a[0], point[1] - a[1])
    t = ((point[0] - a[0]) * dx + (point[1] - a[1]) * dz) / (dx * dx + dz * dz)
    t = max(0.0, min(1.0, t))
    return math.hypot(point[0] - (a[0] + t * dx), point[1] - (a[1] + t * dz))


def douglas_peucker(points: list[tuple[float, float]], tolerance: float) -> list[tuple[float, float]]:
    if len(points) <= 2:
        return list(points)
    keep = {0, len(points) - 1}
    stack = [(0, len(points) - 1)]
    while stack:
        start, end = stack.pop()
        a, b = points[start], points[end]
        max_distance = -1.0
        index = -1
        for candidate in range(start + 1, end):
            distance = segment_distance(points[candidate], a, b)
            if distance > max_distance:
                max_distance = distance
                index = candidate
        if index != -1 and max_distance > tolerance:
            keep.add(index)
            stack.append((start, index))
            stack.append((index, end))
    return [points[index] for index in sorted(keep)]


def simplify_ring(points: list[tuple[float, float]], tolerance: float) -> list[tuple[float, float]]:
    """Simplify a closed ring without repeating the first point at the end."""
    if len(points) <= 3:
        return list(points)
    ring = list(points)
    if ring[0] == ring[-1]:
        ring.pop()
    if len(ring) <= 3:
        return ring
    midpoint = len(ring) // 2
    first_half = douglas_peucker(ring[: midpoint + 1], tolerance)
    second_half = douglas_peucker(ring[midpoint:] + [ring[0]], tolerance)
    simplified = first_half[:-1] + second_half[:-1]
    if len(simplified) < 3:
        return ring
    return simplified


def polygon_centroid_and_area(points: list[tuple[float, float]]) -> tuple[float, float, float]:
    """Return (centroid_x, centroid_z, area_studs2) for a closed-ish polygon."""
    if len(points) < 3:
        if not points:
            return 0.0, 0.0, 0.0
        return (
            sum(point[0] for point in points) / len(points),
            sum(point[1] for point in points) / len(points),
            0.0,
        )
    area2 = 0.0
    cx = 0.0
    cz = 0.0
    count = len(points)
    for index in range(count):
        x0, z0 = points[index]
        x1, z1 = points[(index + 1) % count]
        cross = x0 * z1 - x1 * z0
        area2 += cross
        cx += (x0 + x1) * cross
        cz += (z0 + z1) * cross
    if abs(area2) < 1e-9:
        return (
            sum(point[0] for point in points) / count,
            sum(point[1] for point in points) / count,
            0.0,
        )
    return cx / (3.0 * area2), cz / (3.0 * area2), abs(area2) / 2.0


def convert_major_landmarks(doc: dict) -> list[dict]:
    by_key = {}
    for element in doc.get("elements", []):
        key = f"{element.get('type')}/{element.get('id')}"
        by_key[key] = element

    entries = []
    for key, (archetype, display_name) in CURATED_LANDMARKS.items():
        element = by_key.get(key)
        if element is None:
            raise SystemExit(f"Curated landmark {key} missing from lahore_curated_landmarks.json")
        tags = element.get("tags", {})
        local_name = tags.get("name")
        if element.get("type") == "node":
            lat = float(element["lat"])
            lon = float(element["lon"])
            x, z = project(lat, lon)
            x, z = round(x, 3), round(z, 3)
            outer: list[tuple[float, float]] = []
            source_point_count = 1
            area_studs2 = 0.0
        elif element.get("type") == "way":
            geometry = element.get("geometry") or []
            latlon = [(float(point["lat"]), float(point["lon"])) for point in geometry if "lat" in point and "lon" in point]
            if len(latlon) < 2:
                raise SystemExit(f"Curated landmark {key} has no geometry")
            projected = [project(lat, lon) for lat, lon in latlon]
            closed = len(projected) >= 4 and math.hypot(
                projected[0][0] - projected[-1][0], projected[0][1] - projected[-1][1]
            ) < 0.5
            source_point_count = len(projected)
            if closed:
                ring = simplify_ring(projected, SIMPLIFY_TOLERANCE_STUDS)
                outer = [(round(px, 2), round(pz, 2)) for px, pz in ring]
                _, _, area_studs2 = polygon_centroid_and_area(outer)
                lon_c, lat_c, _ = polygon_centroid_and_area([(lon, lat) for lat, lon in latlon])
                lat = round(lat_c, 7)
                lon = round(lon_c, 7)
                x, z = project(lat, lon)
                x, z = round(x, 3), round(z, 3)
            else:
                outer = []
                lon_c, lat_c, _ = polygon_centroid_and_area([(lon, lat) for lat, lon in latlon])
                lat = round(lat_c, 7)
                lon = round(lon_c, 7)
                x, z = project(lat, lon)
                x, z = round(x, 3), round(z, 3)
                area_studs2 = 0.0
        else:
            raise SystemExit(f"Unsupported curated landmark type for {key}")
        in_preview = all(in_preview_point(px, pz) for px, pz in outer) if outer else in_preview_point(x, z)
        entries.append(
            {
                "id": key,
                "osmType": element.get("type"),
                "osmId": int(element["id"]),
                "name": display_name,
                "localName": local_name,
                "archetype": archetype,
                "lat": lat,
                "lon": lon,
                "x": x,
                "z": z,
                "inPreview": in_preview,
                "sourcePointCount": source_point_count,
                "pointCount": len(outer),
                "areaSquareMetres": round(area_studs2 * 4.0),
                "outer": outer,
                "holes": [],
            }
        )
    return entries


def in_preview_point(x: float, z: float) -> bool:
    return PREVIEW_MIN_X <= x <= PREVIEW_MAX_X and PREVIEW_MIN_Z <= z <= PREVIEW_MAX_Z


def major_landmarks_lua(entries: list[dict]) -> tuple[str, list[str]]:
    rows = []
    for item in entries:
        outer = ", ".join(f"{{{lua_number(x, 2)},{lua_number(z, 2)}}}" for x, z in item["outer"])
        rows.append(
            "{"
            + f'id = {lua_string(item["id"])}, '
            + f'osmType = {lua_string(item["osmType"])}, '
            + f'osmId = {item["osmId"]}, '
            + f'name = {lua_string(item["name"])}, '
            + f'localName = {lua_optional_string(item["localName"])}, '
            + f'archetype = {lua_string(item["archetype"])}, '
            + f'lat = {item["lat"]}, '
            + f'lon = {item["lon"]}, '
            + f'x = {lua_number(item["x"], 3)}, '
            + f'z = {lua_number(item["z"], 3)}, '
            + f'inPreview = {"true" if item["inPreview"] else "false"}, '
            + f'sourcePointCount = {item["sourcePointCount"]}, '
            + f'pointCount = {item["pointCount"]}, '
            + f'areaSquareMetres = {item["areaSquareMetres"]}, '
            + f"outer = {{{outer}}}, holes = {{}}"
            + "}"
        )
    header = (
        "-- Generated from curated OpenStreetMap major landmarks via fetch_lahore_osm.py /\n"
        "-- osm_lahore_to_luau.py. Data (c) OpenStreetMap contributors, ODbL 1.0.\n"
        "-- x/z are Roblox studs (0.5 studs per metre) in the Central Lahore AEQD frame;\n"
        "-- outer is an absolute {x, z} footprint ring (empty for point landmarks).\n"
        "-- Footprint rings are simplified to 0.5 stud tolerance."
    )
    return header, rows


def write_lua_table(path: pathlib.Path, header: str, rows: list[str]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(header + "\nreturn {\n" + ",\n".join(rows) + "\n}\n", encoding="utf-8")


def boundary_lua(entries: list[dict]) -> tuple[str, list[str]]:
    rows = []
    for entry in entries:
        ring_rows = []
        for ring in entry["rings"]:
            points = ",".join(f"{{{lua_number(x, 2)},{lua_number(z, 2)}}}" for x, z in ring["points"])
            ring_rows.append(f'{{role = {lua_string(ring["role"])}, points = {{{points}}}}}')
        admin_level = int(entry["adminLevel"]) if (entry["adminLevel"] or "").isdigit() else "nil"
        rows.append(
            "{"
            + f'id = {lua_string(entry["id"])}, '
            + f'name = {lua_string(entry["name"])}, '
            + f'localName = {lua_optional_string(entry["localName"])}, '
            + f'adminLevel = {admin_level}, '
            + f'pointCount = {entry["pointCount"]}, '
            + "rings = {" + ", ".join(ring_rows) + "}"
            + "}"
        )
    header = (
        "-- Generated from OpenStreetMap boundary relations via fetch_lahore_osm.py / osm_lahore_to_luau.py.\n"
        "-- Data (c) OpenStreetMap contributors, ODbL 1.0. Coordinates are Roblox studs\n"
        "-- (0.5 studs per metre) in the Central Lahore AEQD frame."
    )
    return header, rows


def places_lua(entries: list[dict]) -> tuple[str, list[str]]:
    rows = []
    for item in entries:
        rows.append(
            "{"
            + f'id = {lua_string(item["id"])}, '
            + f'osmType = {lua_string(item["osmType"])}, '
            + f'osmId = {item["osmId"]}, '
            + f'name = {lua_string(item["name"])}, '
            + f'localName = {lua_optional_string(item["localName"])}, '
            + f'nameEn = {lua_optional_string(item["nameEn"])}, '
            + f'category = {lua_optional_string(item["category"])}, '
            + f'type = {lua_optional_string(item["type"])}, '
            + f'religion = {lua_optional_string(item["religion"])}, '
            + f'lat = {item["lat"]}, '
            + f'lon = {item["lon"]}, '
            + f'x = {lua_number(item["x"], 3)}, '
            + f'z = {lua_number(item["z"], 3)}, '
            + f'inPreview = {"true" if item["inPreview"] else "false"}'
            + "}"
        )
    header = (
        "-- Generated from OpenStreetMap major places via fetch_lahore_osm.py / osm_lahore_to_luau.py.\n"
        "-- Data (c) OpenStreetMap contributors, ODbL 1.0. Coordinates are Roblox studs\n"
        "-- (0.5 studs per metre) in the Central Lahore AEQD frame; inPreview uses the\n"
        "-- Central Lahore preview ground bounds."
    )
    return header, rows


def features_lua(entries: list[dict], header: str) -> tuple[str, list[str]]:
    rows = []
    for item in entries:
        points = ",".join(f"{{{lua_number(x, 2)},{lua_number(z, 2)}}}" for x, z in item["points"])
        fields = [
            f'id = {lua_string(item["id"])}',
            f'name = {lua_optional_string(item.get("name"))}',
        ]
        if "layer" in item:
            fields.append(f'layer = {lua_string(item["layer"])}')
        fields.append(f'geometry = {lua_string(item["geometry"])}')
        fields.append(f'points = {{{points}}}')
        if "highway" in item:
            fields.append(f'highway = {lua_optional_string(item.get("highway"))}')
            fields.append(f'lanes = {lua_optional_string(item.get("lanes"))}')
            fields.append(f'oneway = {lua_optional_string(item.get("oneway"))}')
            fields.append(f'bridge = {lua_optional_string(item.get("bridge"))}')
            fields.append(f'tunnel = {lua_optional_string(item.get("tunnel"))}')
        if "kind" in item:
            fields.append(f'kind = {lua_string(item["kind"])}')
        rows.append("{" + ", ".join(fields) + "}")
    return header, rows


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", default=str(DEFAULT_INPUT), help="Directory with fetched OSM JSON")
    parser.add_argument("--output", default=str(DEFAULT_OUTPUT), help="Output GeneratedLahoreOSM folder")
    parser.add_argument("--manifest", default=str(DEFAULT_MANIFEST), help="Manifest JSON path")
    args = parser.parse_args()

    input_dir = pathlib.Path(args.input).expanduser().resolve()
    output_dir = pathlib.Path(args.output).expanduser().resolve()
    manifest_path = pathlib.Path(args.manifest).expanduser().resolve()

    fetch_meta = load_json(input_dir / "fetch-metadata.json")
    boundaries = convert_boundaries(load_json(input_dir / "lahore_boundaries.json"))
    major_landmarks = convert_major_landmarks(load_json(input_dir / "lahore_curated_landmarks.json"))
    places = convert_places(load_json(input_dir / "lahore_major_places.json"))
    roads = convert_roads(load_json(input_dir / "lahore_major_roads.json"))
    water = convert_water(load_json(input_dir / "lahore_water.json"))

    output_dir.mkdir(parents=True, exist_ok=True)

    header, rows = boundary_lua(boundaries)
    write_lua_table(output_dir / "Boundary.lua", header, rows)
    header, rows = major_landmarks_lua(major_landmarks)
    write_lua_table(output_dir / "MajorLandmarks.lua", header, rows)
    header, rows = places_lua(places)
    write_lua_table(output_dir / "Places.lua", header, rows)
    header, rows = features_lua(
        roads,
        "-- Generated from OpenStreetMap major roads via fetch_lahore_osm.py / osm_lahore_to_luau.py.\n"
        "-- Data (c) OpenStreetMap contributors, ODbL 1.0. Coordinates are Roblox studs\n"
        "-- (0.5 studs per metre) in the Central Lahore AEQD frame.",
    )
    write_lua_table(output_dir / "Roads.lua", header, rows)
    header, rows = features_lua(
        water,
        "-- Generated from OpenStreetMap waterways/water via fetch_lahore_osm.py / osm_lahore_to_luau.py.\n"
        "-- Data (c) OpenStreetMap contributors, ODbL 1.0. Coordinates are Roblox studs\n"
        "-- (0.5 studs per metre) in the Central Lahore AEQD frame.",
    )
    write_lua_table(output_dir / "Water.lua", header, rows)

    index_source = (
        "-- Central Lahore OpenStreetMap generated data registry.\n"
        "-- Data (c) OpenStreetMap contributors, licensed under ODbL 1.0.\n"
        "local boundary = require(script.Parent:WaitForChild(\"Boundary\"))\n"
        "local majorLandmarks = require(script.Parent:WaitForChild(\"MajorLandmarks\"))\n"
        "local places = require(script.Parent:WaitForChild(\"Places\"))\n"
        "local roads = require(script.Parent:WaitForChild(\"Roads\"))\n"
        "local water = require(script.Parent:WaitForChild(\"Water\"))\n"
        "return {\n"
        "\tattribution = \"\u00a9 OpenStreetMap contributors (ODbL 1.0)\",\n"
        "\tboundary = boundary,\n"
        "\tmajorLandmarks = majorLandmarks,\n"
        "\tplaces = places,\n"
        "\troads = roads,\n"
        "\twater = water,\n"
        "}\n"
    )
    (output_dir / "Index.lua").write_text(index_source, encoding="utf-8")

    in_preview_count = sum(1 for item in places if item["inPreview"])
    major_landmarks_in_preview = sum(1 for item in major_landmarks if item["inPreview"])
    files = {}
    for filename in (
        "lahore_boundaries.json",
        "lahore_curated_landmarks.json",
        "lahore_major_places.json",
        "lahore_major_roads.json",
        "lahore_water.json",
        "fetch-metadata.json",
    ):
        path = input_dir / filename
        if path.is_file():
            files[filename] = {
                "bytes": path.stat().st_size,
                "sha256": sha256_file(path),
            }

    counts = {
        "boundaries": len(boundaries),
        "majorLandmarks": len(major_landmarks),
        "majorLandmarksInPreview": major_landmarks_in_preview,
        "places": len(places),
        "placesInPreview": in_preview_count,
        "majorRoads": len(roads),
        "waterFeatures": len(water),
    }
    categories = Counter(
        f"{item['category']}={item['type']}" for item in places if item["category"]
    )

    generation = {
        "schema_version": 1,
        "source": "OpenStreetMap via Overpass API",
        "license": "ODbL-1.0",
        "attribution": "\u00a9 OpenStreetMap contributors",
        "fetched_at_utc": fetch_meta.get("fetched_at_utc"),
        "projection": "+proj=aeqd +lat_0=31.5204 +lon_0=74.3587 +datum=WGS84 +units=m +no_defs (Vincenty geodesic implementation)",
        "scale_studs_per_metre": SCALE,
        "coordinate_note": "local AEQD metres multiplied by 0.5; points are {RobloxX, RobloxZ}; +Z is north",
        "preview_bounds": {"minX": PREVIEW_MIN_X, "maxX": PREVIEW_MAX_X, "minZ": PREVIEW_MIN_Z, "maxZ": PREVIEW_MAX_Z},
        "counts": counts,
        "topCategories": dict(categories.most_common(24)),
    }
    (output_dir / "generation.json").write_text(json.dumps(generation, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest = {
        **generation,
        "endpoint": fetch_meta.get("endpoint"),
        "boundaries": fetch_meta.get("boundaries"),
        "city_bbox": fetch_meta.get("city_bbox"),
        "preview_bbox": fetch_meta.get("preview_bbox"),
        "source_files": files,
        "generated_modules": sorted(path.name for path in output_dir.glob("*.lua")),
    }
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(f"Boundaries: {len(boundaries)} ({[(item['name'], item['pointCount'], item['unclosedRings']) for item in boundaries]})")
    print(f"Major landmarks: {len(major_landmarks)} curated, {major_landmarks_in_preview} inside preview bounds")
    print(f"Places: {len(places)} total, {in_preview_count} inside preview bounds")
    print(f"Major roads: {len(roads)}")
    print(f"Water features: {len(water)}")
    print(f"Generated Luau modules in {output_dir}")
    print(f"Manifest: {manifest_path}")


if __name__ == "__main__":
    main()
