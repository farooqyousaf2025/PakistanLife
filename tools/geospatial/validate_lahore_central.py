#!/usr/bin/env python3
"""Validate Central Lahore GeoJSON output before generating Roblox Luau modules.

Uses only the Python standard library. Coordinates are expected to be local
Lahore-centred AEQD metres, not longitude/latitude.
"""
import argparse
import json
import math
import sys
from pathlib import Path

ALLOWED_HIGHWAYS = {
    "motorway", "motorway_link", "trunk", "trunk_link",
    "primary", "primary_link", "secondary", "secondary_link",
    "tertiary", "tertiary_link",
}
EXPECTED_SCALE = 0.5


class Validation:
    def __init__(self, max_abs_coordinate):
        self.max_abs_coordinate = max_abs_coordinate
        self.errors = []
        self.warnings = []
        self.stats = {"roads": 0, "places": 0, "road_vertices": 0}

    def error(self, message):
        self.errors.append(message)

    def warning(self, message):
        self.warnings.append(message)

    def coordinate(self, value, context):
        if not isinstance(value, list) or len(value) < 2:
            self.error(f"{context}: coordinate must contain x and y")
            return None
        xy = value[:2]
        if any(isinstance(v, bool) or not isinstance(v, (int, float)) for v in xy):
            self.error(f"{context}: coordinate values must be numeric")
            return None
        x, y = float(xy[0]), float(xy[1])
        if not math.isfinite(x) or not math.isfinite(y):
            self.error(f"{context}: coordinate contains NaN or infinity")
            return None
        if abs(x) > self.max_abs_coordinate or abs(y) > self.max_abs_coordinate:
            self.error(
                f"{context}: ({x:.2f}, {y:.2f}) exceeds the "
                f"+/-{self.max_abs_coordinate:.0f} m local-coordinate safety bound"
            )
        return x, y

    def load_collection(self, path, layer):
        try:
            document = json.loads(path.read_text(encoding="utf-8"))
        except FileNotFoundError:
            self.error(f"Missing required file: {path}")
            return []
        except (OSError, json.JSONDecodeError) as exc:
            self.error(f"Cannot read {path}: {exc}")
            return []
        if not isinstance(document, dict) or document.get("type") != "FeatureCollection":
            self.error(f"{path.name}: expected GeoJSON FeatureCollection object")
            return []
        features = document.get("features")
        if not isinstance(features, list):
            self.error(f"{path.name}: features must be an array")
            return []
        return features

    @staticmethod
    def source_id(props):
        return props.get("source_id", props.get("osm_id"))

    def validate_roads(self, features):
        seen = set()
        for index, feature in enumerate(features):
            ctx = f"roads feature[{index}]"
            if not isinstance(feature, dict) or feature.get("type") != "Feature":
                self.error(f"{ctx}: invalid GeoJSON Feature")
                continue
            props = feature.get("properties")
            if not isinstance(props, dict):
                self.error(f"{ctx}: properties must be an object")
                continue
            source_id = self.source_id(props)
            if source_id is None:
                self.error(f"{ctx}: missing source feature id")
            elif str(source_id) in seen:
                self.warning(f"{ctx}: duplicate source feature id {source_id}")
            else:
                seen.add(str(source_id))
            highway = props.get("highway")
            if highway not in ALLOWED_HIGHWAYS:
                self.error(f"{ctx}: unsupported road class {highway!r}")
            geometry = feature.get("geometry")
            if not isinstance(geometry, dict):
                self.error(f"{ctx}: geometry must be an object")
                continue
            kind = geometry.get("type")
            coords = geometry.get("coordinates")
            paths = [coords] if kind == "LineString" else coords if kind == "MultiLineString" else None
            if not isinstance(paths, list) or not paths:
                self.error(f"{ctx}: expected LineString or MultiLineString geometry")
                continue
            valid_vertices = 0
            for path_index, path in enumerate(paths):
                if not isinstance(path, list) or len(path) < 2:
                    self.error(f"{ctx}: path[{path_index}] must have at least two points")
                    continue
                for point_index, point in enumerate(path):
                    if self.coordinate(point, f"{ctx} path[{path_index}] point[{point_index}]") is not None:
                        valid_vertices += 1
            if valid_vertices < 2:
                self.error(f"{ctx}: fewer than two valid vertices")
            self.stats["road_vertices"] += valid_vertices
        self.stats["roads"] = len(features)

    def validate_places(self, features):
        seen = set()
        for index, feature in enumerate(features):
            ctx = f"places feature[{index}]"
            if not isinstance(feature, dict) or feature.get("type") != "Feature":
                self.error(f"{ctx}: invalid GeoJSON Feature")
                continue
            props = feature.get("properties")
            if not isinstance(props, dict):
                self.error(f"{ctx}: properties must be an object")
                continue
            name = props.get("name")
            source_id = self.source_id(props)
            if not isinstance(name, str) or not name.strip():
                self.error(f"{ctx}: missing or blank place name")
            if source_id is None:
                self.error(f"{ctx}: missing source feature id")
            key = (str(source_id), str(name).casefold())
            if key in seen:
                self.warning(f"{ctx}: duplicate source id/name pair {key}")
            seen.add(key)
            if not props.get("category_key") or not props.get("category"):
                self.error(f"{ctx}: missing place category metadata")
            geometry = feature.get("geometry")
            if not isinstance(geometry, dict):
                self.error(f"{ctx}: geometry must be an object")
                continue
            if geometry.get("type") != "Point":
                self.error(f"{ctx}: expected Point geometry")
                continue
            self.coordinate(geometry.get("coordinates"), ctx)
        self.stats["places"] = len(features)

    def validate_manifest(self, path):
        try:
            manifest = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as exc:
            self.error(f"Cannot read manifest {path}: {exc}")
            return
        if not isinstance(manifest, dict):
            self.error("Manifest must be a JSON object")
            return
        scale = manifest.get("scale_studs_per_metre")
        if isinstance(scale, bool) or scale != EXPECTED_SCALE:
            self.error(f"Manifest scale must remain {EXPECTED_SCALE}, found {scale!r}")
        crs = str(manifest.get("local_crs", ""))
        if "+proj=aeqd" not in crs or "+units=m" not in crs:
            self.error("Manifest local_crs must be Lahore-centred AEQD in metres")
        bbox = manifest.get("bbox_wgs84")
        try:
            if not isinstance(bbox, dict):
                raise TypeError("bbox_wgs84 must be an object")
            west, south = float(bbox["west"]), float(bbox["south"])
            east, north = float(bbox["east"]), float(bbox["north"])
            if not all(math.isfinite(v) for v in (west, south, east, north)):
                self.error("Manifest WGS84 bbox must contain finite numbers")
            elif not (-180 <= west < east <= 180 and -90 <= south < north <= 90):
                self.error("Manifest WGS84 bbox is outside valid longitude/latitude bounds")
        except (KeyError, TypeError, ValueError):
            self.error("Manifest is missing a valid bbox_wgs84")
        layers = manifest.get("layers") or {}
        for layer in ("roads", "places"):
            if layer in layers and layers[layer] != self.stats[layer]:
                self.error(
                    f"Manifest {layer} count {layers[layer]} does not match "
                    f"GeoJSON count {self.stats[layer]}"
                )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, help="Folder containing roads.geojson, places.geojson and manifest.json")
    parser.add_argument("--max-abs-coordinate", type=float, default=20000.0,
                        help="Reject local coordinates outside this +/- metre bound (default: 20000)")
    parser.add_argument("--report", help="Optional path for a JSON validation report")
    args = parser.parse_args()
    if args.max_abs_coordinate <= 0:
        parser.error("--max-abs-coordinate must be positive")

    folder = Path(args.input).expanduser().resolve()
    check = Validation(args.max_abs_coordinate)
    roads = check.load_collection(folder / "roads.geojson", "roads")
    places = check.load_collection(folder / "places.geojson", "places")
    check.validate_roads(roads)
    check.validate_places(places)
    check.validate_manifest(folder / "manifest.json")

    report = {
        "valid": not check.errors,
        "scale_studs_per_metre": EXPECTED_SCALE,
        "coordinate_units": "Lahore-centred AEQD metres",
        "statistics": check.stats,
        "errors": check.errors,
        "warnings": check.warnings,
    }
    rendered = json.dumps(report, indent=2, ensure_ascii=False)
    print(rendered)
    if args.report:
        report_path = Path(args.report).expanduser().resolve()
        report_path.parent.mkdir(parents=True, exist_ok=True)
        report_path.write_text(rendered + "\n", encoding="utf-8")
        print(f"Validation report written: {report_path}")
    return 0 if not check.errors else 1


if __name__ == "__main__":
    sys.exit(main())
