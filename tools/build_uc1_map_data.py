#!/usr/bin/env python3
"""Generate the Luau map module from the checked-in UC 1 GeoJSON and OSM snapshot."""

import json
import math
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
BOUNDARY_PATH = ROOT / "assets/maps/uc1-shahdara-boundary.geojson"
OSM_PATH = ROOT / "assets/maps/uc1-shahdara-osm.json"
OUTPUT_PATH = ROOT / "src/server/UC1MapData.lua"


def lua_string(value: Any) -> str:
    text = str(value)
    escaped = (
        text.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\n", "\\n")
        .replace("\r", "\\r")
        .replace("\t", "\\t")
    )
    return f'"{escaped}"'


def lua_number(value: float) -> str:
    rounded = round(value, 2)
    if abs(rounded) < 0.005:
        rounded = 0
    return f"{rounded:.2f}".rstrip("0").rstrip(".")


def lua_points(points: list[tuple[float, float]]) -> str:
    return "{" + ",".join(
        "{" + lua_number(x) + "," + lua_number(z) + "}" for x, z in points
    ) + "}"


def point_in_ring(point: tuple[float, float], ring: list[tuple[float, float]]) -> bool:
    x, y = point
    inside = False
    for (x1, y1), (x2, y2) in zip(ring, ring[1:] + ring[:1]):
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            inside = not inside
    return inside


def point_in_boundary(
    point: tuple[float, float],
    polygons: list[list[list[tuple[float, float]]]],
) -> bool:
    for polygon in polygons:
        if polygon and point_in_ring(point, polygon[0]):
            if not any(point_in_ring(point, hole) for hole in polygon[1:]):
                return True
    return False


def segment_intersection_parameter(
    start: tuple[float, float],
    end: tuple[float, float],
    edge_start: tuple[float, float],
    edge_end: tuple[float, float],
) -> float | None:
    rx, ry = end[0] - start[0], end[1] - start[1]
    sx, sy = edge_end[0] - edge_start[0], edge_end[1] - edge_start[1]
    denominator = rx * sy - ry * sx
    if abs(denominator) < 1e-12:
        return None

    qx, qy = edge_start[0] - start[0], edge_start[1] - start[1]
    t = (qx * sy - qy * sx) / denominator
    u = (qx * ry - qy * rx) / denominator
    if -1e-9 <= t <= 1 + 1e-9 and -1e-9 <= u <= 1 + 1e-9:
        return min(1.0, max(0.0, t))
    return None


def clip_line(
    coordinates: list[tuple[float, float]],
    polygons: list[list[list[tuple[float, float]]]],
) -> list[list[tuple[float, float]]]:
    boundary_edges = [
        (start, end)
        for polygon in polygons
        for ring in polygon
        for start, end in zip(ring, ring[1:] + ring[:1])
    ]
    clipped_paths: list[list[tuple[float, float]]] = []
    current_path: list[tuple[float, float]] = []

    for start, end in zip(coordinates, coordinates[1:]):
        parameters = [0.0, 1.0]
        for edge_start, edge_end in boundary_edges:
            parameter = segment_intersection_parameter(
                start, end, edge_start, edge_end
            )
            if parameter is not None:
                parameters.append(parameter)

        parameters.sort()
        unique_parameters = [
            value
            for index, value in enumerate(parameters)
            if index == 0 or value - parameters[index - 1] > 1e-8
        ]

        for low, high in zip(unique_parameters, unique_parameters[1:]):
            if high - low < 1e-9:
                continue
            midpoint = (
                start[0] + (end[0] - start[0]) * (low + high) * 0.5,
                start[1] + (end[1] - start[1]) * (low + high) * 0.5,
            )
            if point_in_boundary(midpoint, polygons):
                clipped_start = (
                    start[0] + (end[0] - start[0]) * low,
                    start[1] + (end[1] - start[1]) * low,
                )
                clipped_end = (
                    start[0] + (end[0] - start[0]) * high,
                    start[1] + (end[1] - start[1]) * high,
                )
                if not current_path or math.dist(current_path[-1], clipped_start) > 0.05:
                    if len(current_path) > 1:
                        clipped_paths.append(current_path)
                    current_path = [clipped_start]
                current_path.append(clipped_end)
            elif len(current_path) > 1:
                clipped_paths.append(current_path)
                current_path = []

    if len(current_path) > 1:
        clipped_paths.append(current_path)
    return clipped_paths


def simplify(
    points: list[tuple[float, float]], tolerance: float
) -> list[tuple[float, float]]:
    if len(points) <= 2:
        return points

    start, end = points[0], points[-1]
    dx, dy = end[0] - start[0], end[1] - start[1]
    denominator = dx * dx + dy * dy
    maximum_distance = -1.0
    maximum_index = 0
    for index, point in enumerate(points[1:-1], start=1):
        fraction = (
            0.0
            if denominator == 0
            else max(
                0.0,
                min(
                    1.0,
                    ((point[0] - start[0]) * dx + (point[1] - start[1]) * dy)
                    / denominator,
                ),
            )
        )
        distance = math.hypot(
            point[0] - (start[0] + fraction * dx),
            point[1] - (start[1] + fraction * dy),
        )
        if distance > maximum_distance:
            maximum_distance, maximum_index = distance, index

    if maximum_distance > tolerance:
        left = simplify(points[: maximum_index + 1], tolerance)
        right = simplify(points[maximum_index:], tolerance)
        return left[:-1] + right
    return [start, end]


def classify(tags: dict[str, str]) -> tuple[str, str] | None:
    if "highway" in tags:
        return "Road", tags["highway"]
    if "building" in tags:
        return "BuildingFootprint", tags["building"]
    if (
        "waterway" in tags
        or tags.get("natural") == "water"
        or tags.get("water") == "river"
    ):
        return "Water", tags.get("waterway") or tags.get("natural") or "river"
    if tags.get("natural") == "tree":
        return "Tree", "tree"
    if (
        tags.get("leisure")
        in ("park", "garden", "playground", "sports_centre", "stadium")
        or tags.get("landuse")
        in ("grass", "forest", "recreation_ground", "village_green", "residential", "commercial")
        or tags.get("natural") == "wood"
    ):
        return "GreenArea", tags.get("leisure") or tags.get("landuse") or tags.get("natural", "")
    if any(key in tags for key in ("amenity", "shop", "public_transport", "railway")):
        return "Place", tags.get("amenity") or tags.get("shop") or tags.get("railway", "")
    return None


def main() -> None:
    boundary_data = json.loads(BOUNDARY_PATH.read_text(encoding="utf-8"))
    osm_data = json.loads(OSM_PATH.read_text(encoding="utf-8"))

    raw_polygons: list[list[list[list[float]]]] = []
    for feature in boundary_data["features"]:
        geometry = feature["geometry"]
        if geometry["type"] == "Polygon":
            raw_polygons.extend([geometry["coordinates"]])
        elif geometry["type"] == "MultiPolygon":
            raw_polygons.extend(geometry["coordinates"])

    all_coordinates = [
        coordinate
        for polygon in raw_polygons
        for ring in polygon
        for coordinate in ring
    ]
    origin_lon = (
        min(point[0] for point in all_coordinates)
        + max(point[0] for point in all_coordinates)
    ) / 2
    origin_lat = (
        min(point[1] for point in all_coordinates)
        + max(point[1] for point in all_coordinates)
    ) / 2
    meters_per_lon = 111320 * math.cos(math.radians(origin_lat))
    meters_per_lat = 110574

    def project(longitude: float, latitude: float) -> tuple[float, float]:
        return (
            (longitude - origin_lon) * meters_per_lon,
            (origin_lat - latitude) * meters_per_lat,
        )

    polygons = [
        [
            [project(point[0], point[1]) for point in ring]
            for ring in polygon
        ]
        for polygon in raw_polygons
    ]
    features: list[dict[str, Any]] = []

    def add_feature(
        osm_id: str,
        kind: str,
        subtype: str,
        tags: dict[str, str],
        coordinates: list[tuple[float, float]],
        geometry: str,
    ) -> None:
        name = tags.get("name:en") or tags.get("name") or ""
        selected_tags = {
            key: tags[key]
            for key in (
                "height",
                "building:levels",
                "building:part",
                "natural",
                "amenity",
                "shop",
                "landuse",
                "leisure",
                "waterway",
                "highway",
                "religion",
                "denomination",
                "operator",
                "brand",
            )
            if key in tags
        }
        features.append(
            {
                "kind": kind,
                "subtype": subtype,
                "name": name,
                "osm": osm_id,
                "geometry": geometry,
                "tags": selected_tags,
                "points": coordinates,
            }
        )

    for element in osm_data["elements"]:
        tags = element.get("tags", {})
        classification = classify(tags)
        if classification is None:
            continue
        kind, subtype = classification
        osm_id = f"{element['type']}/{element['id']}"

        if element["type"] == "node":
            if "lon" not in element or "lat" not in element:
                continue
            point = project(float(element["lon"]), float(element["lat"]))
            if point_in_boundary(point, polygons):
                add_feature(osm_id, kind, subtype, tags, [point], "point")
            continue

        if element["type"] == "way":
            source_geometry = element.get("geometry") or []
        elif element["type"] == "relation":
            if not any(key in tags for key in ("waterway", "natural", "landuse", "leisure", "building")):
                continue
            for member in element.get("members", []):
                if member.get("role") not in ("outer", "main_stream", ""):
                    continue
                coordinates = member.get("geometry") or []
                if len(coordinates) < 2:
                    continue
                path = [(float(point["lon"]), float(point["lat"])) for point in coordinates]
                projected = [project(lon, lat) for lon, lat in path]
                for clipped in clip_line(projected, polygons):
                    add_feature(osm_id, kind, subtype, tags, simplify(clipped, 2.5), "line")
            continue
        else:
            continue

        if len(source_geometry) < 2:
            continue
        projected = [
            project(float(point["lon"]), float(point["lat"]))
            for point in source_geometry
        ]
        if kind == "Road":
            paths = clip_line(projected, polygons)
        else:
            center = element.get("center")
            if center is not None:
                center_point = project(float(center["lon"]), float(center["lat"]))
            else:
                center_point = (
                    sum(point[0] for point in projected) / len(projected),
                    sum(point[1] for point in projected) / len(projected),
                )
            if not point_in_boundary(center_point, polygons):
                continue
            paths = clip_line(projected, polygons)

        for path in paths:
            tolerance = 2.5 if kind == "Road" else 1.5
            clipped = simplify(path, tolerance)
            if len(clipped) > 1:
                add_feature(osm_id, kind, subtype, tags, clipped, "line")

    boundary_rings = []
    for polygon in polygons:
        for ring in polygon:
            closed_ring = ring if ring[0] == ring[-1] else ring + [ring[0]]
            boundary_rings.append(closed_ring)

    output = [
        "-- Generated from assets/maps/README.md and the checked-in source snapshots.",
        "return {",
        f"\tOriginLat = {lua_number(origin_lat)},",
        f"\tOriginLon = {lua_number(origin_lon)},",
        f"\tOsmDataTimestamp = {lua_string(osm_data['osm3s']['timestamp_osm_base'])},",
        "\tBoundary = {"
        + ",".join(lua_points(ring) for ring in boundary_rings)
        + "},",
        "\tFeatures = {",
    ]

    for feature in features:
        tags = feature["tags"]
        lua_tags = "{" + ",".join(
            f"[{lua_string(key)}]={lua_string(value)}"
            for key, value in tags.items()
        ) + "}"
        output.append(
            "\t\t{"
            f"kind={lua_string(feature['kind'])},"
            f"subtype={lua_string(feature['subtype'])},"
            f"name={lua_string(feature['name'])},"
            f"osm={lua_string(feature['osm'])},"
            f"geometry={lua_string(feature['geometry'])},"
            f"tags={lua_tags},"
            f"points={lua_points(feature['points'])}"
            "},"
        )
    output.extend(["\t},", "}", ""])
    OUTPUT_PATH.write_text("\n".join(output), encoding="utf-8")

    from collections import Counter

    counts = Counter(feature["kind"] for feature in features)
    heights = sum(
        1
        for feature in features
        if feature["kind"] == "BuildingFootprint"
        and (feature["tags"].get("height") or feature["tags"].get("building:levels"))
    )
    print(
        f"Generated {len(features)} features ({dict(counts)}), "
        f"{heights} tagged building heights/levels, "
        f"{OUTPUT_PATH.stat().st_size} bytes."
    )


if __name__ == "__main__":
    main()
