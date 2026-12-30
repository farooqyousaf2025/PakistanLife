import json
import math
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SHARED = ROOT / "src" / "shared"
GAME_CONFIG = SHARED / "GameConfig.lua"
IMPORTER = ROOT / "src" / "server" / "LahoreCentralImporter.lua"
GENERATION = SHARED / "GeneratedLahoreCentral" / "generation.json"
ROADS = SHARED / "GeneratedLahoreCentral" / "Roads.lua"
BUILDINGS = SHARED / "GeneratedLahoreCentralBuildings" / "Buildings.lua"
LANDMARKS = SHARED / "GeneratedLahoreLandmarks" / "Landmarks.lua"


def vector3(text, field):
    match = re.search(
        rf"{field}\s*=\s*Vector3\.new\(\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*\)",
        text,
    )
    if match is None:
        raise AssertionError(f"Missing {field} Vector3 in GameConfig.lua")
    return tuple(float(value) for value in match.groups())


def segment_distance(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    length_squared = dx * dx + dz * dz
    if length_squared == 0:
        return math.hypot(px - ax, pz - az)
    t = max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / length_squared))
    return math.hypot(px - (ax + t * dx), pz - (az + t * dz))


def point_in_polygon(px, pz, polygon):
    inside = False
    previous = polygon[-1]
    for current in polygon:
        xi, zi = current
        xj, zj = previous
        if ((zi > pz) != (zj > pz)) and px < (xj - xi) * (pz - zi) / (zj - zi) + xi:
            inside = not inside
        previous = current
    return inside


def polygon_distance(px, pz, polygon):
    if point_in_polygon(px, pz, polygon):
        return 0.0
    return min(
        segment_distance(px, pz, *polygon[i], *polygon[(i + 1) % len(polygon)])
        for i in range(len(polygon))
    )


class LahoreLocationConfigTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.config_text = GAME_CONFIG.read_text(encoding="utf-8")
        cls.spawn = vector3(cls.config_text, "SpawnPosition")
        cls.terminal = vector3(cls.config_text, "TerminalPosition")

        importer_text = IMPORTER.read_text(encoding="utf-8")
        bounds = re.search(
            r"GROUND_BOUNDS\s*=\s*\{\s*minX\s*=\s*(-?[\d.]+),\s*maxX\s*=\s*(-?[\d.]+),"
            r"\s*minZ\s*=\s*(-?[\d.]+),\s*maxZ\s*=\s*(-?[\d.]+)",
            importer_text,
        )
        if bounds is None:
            raise AssertionError("Could not read GROUND_BOUNDS from LahoreCentralImporter.lua")
        cls.bounds = tuple(float(value) for value in bounds.groups())

        cls.roads = []
        for line in ROADS.read_text(encoding="utf-8").splitlines():
            if not line.startswith("{"):
                continue
            points_match = re.search(r"points = \{(.*?)\}, highway", line)
            if points_match is None:
                continue
            points = []
            for token in re.finditer(r"\{(-?[\d.]+),(-?[\d.]+)\}|false", points_match.group(1)):
                if token.group(0) == "false":
                    points.append(None)
                else:
                    points.append((float(token.group(1)), float(token.group(2))))
            cls.roads.append(points)

        cls.buildings = []
        for line in BUILDINGS.read_text(encoding="utf-8").splitlines():
            match = re.search(
                r"x = (-?[\d.]+), z = (-?[\d.]+), length = ([\d.]+), width = ([\d.]+),"
                r" yaw = (-?[\d.]+), height = ([\d.]+)",
                line,
            )
            if match:
                cls.buildings.append(tuple(float(value) for value in match.groups()))

        cls.landmarks = []
        landmark_text = LANDMARKS.read_text(encoding="utf-8")
        for match in re.finditer(
            r"id = \"[^\"]+\",\s*name = \"((?:[^\"\\]|\\.)*)\",\s*x = (-?[\d.]+),\s*z = (-?[\d.]+),"
            r"\s*area = (-?[\d.]+),\s*outer = \{(.*?)\},\s*holes = ",
            landmark_text,
            re.S,
        ):
            center_x, center_z = float(match.group(2)), float(match.group(3))
            outer = [
                (center_x + float(x), center_z + float(z))
                for x, z in re.findall(r"\{(-?[\d.]+),(-?[\d.]+)\}", match.group(5))
            ]
            cls.landmarks.append((match.group(1), outer))

    def road_distance(self, position):
        best = float("inf")
        px, _, pz = position
        for points in self.roads:
            previous = None
            for point in points:
                if point is None:
                    previous = None
                    continue
                if previous is not None:
                    distance = segment_distance(px, pz, previous[0], previous[1], point[0], point[1])
                    if distance < best:
                        best = distance
                previous = point
        return best

    def building_clearance(self, position):
        best = float("inf")
        px, _, pz = position
        for bx, bz, length, width, yaw, _height in self.buildings:
            cos_yaw, sin_yaw = math.cos(yaw), math.sin(yaw)
            local_x = (px - bx) * cos_yaw + (pz - bz) * sin_yaw
            local_z = -(px - bx) * sin_yaw + (pz - bz) * cos_yaw
            dx = max(abs(local_x) - length / 2, 0.0)
            dz = max(abs(local_z) - width / 2, 0.0)
            best = min(best, math.hypot(dx, dz))
        return best

    def landmark_clearance(self, position):
        px, _, pz = position
        return min((polygon_distance(px, pz, polygon) for _, polygon in self.landmarks), default=float("inf"))

    def assert_inside_ground(self, position, name):
        min_x, max_x, min_z, max_z = self.bounds
        x, _, z = position
        self.assertGreater(x, min_x + 10, f"{name} is outside the western ground edge")
        self.assertLess(x, max_x - 10, f"{name} is outside the eastern ground edge")
        self.assertGreater(z, min_z + 10, f"{name} is outside the southern ground edge")
        self.assertLess(z, max_z - 10, f"{name} is outside the northern ground edge")

    def test_map_metadata_matches_preview_pipeline(self):
        self.assertEqual(self.bounds, (-4480.0, 3480.0, -3920.0, 4580.0))
        for key, expected in zip(("MinX", "MaxX", "MinZ", "MaxZ"), self.bounds):
            match = re.search(rf"{key}\s*=\s*(-?[\d.]+)", self.config_text)
            self.assertIsNotNone(match, f"GameConfig.Map.GroundBounds.{key} missing")
            self.assertEqual(float(match.group(1)), expected)

        generation = json.loads(GENERATION.read_text(encoding="utf-8"))
        match = re.search(r"StudsPerMetre\s*=\s*([\d.]+)", self.config_text)
        self.assertIsNotNone(match)
        self.assertEqual(float(match.group(1)), generation["scale_studs_per_metre"])

    def test_spawn_and_terminal_are_on_road_with_clearance(self):
        self.assertEqual(self.spawn[1], 3.0)
        self.assertEqual(self.terminal[1], 3.0)
        for name, position in (("spawn", self.spawn), ("delivery terminal", self.terminal)):
            with self.subTest(location=name):
                self.assert_inside_ground(position, name)
                self.assertEqual(position[1], 3.0)
                self.assertLessEqual(self.road_distance(position), 0.25, f"{name} is not on a generated road")
                self.assertGreaterEqual(self.building_clearance(position), 5.0, f"{name} is too close to a building proxy")
                self.assertGreaterEqual(self.landmark_clearance(position), 8.0, f"{name} overlaps a landmark footprint")

    def test_spawn_faces_terminal_from_a_short_walk(self):
        dx = self.terminal[0] - self.spawn[0]
        dz = self.terminal[2] - self.spawn[2]
        distance = math.hypot(dx, dz)
        self.assertGreaterEqual(distance, 50.0)
        self.assertLessEqual(distance, 150.0)

        match = re.search(r"SpawnYaw\s*=\s*(-?[\d.]+)", self.config_text)
        self.assertIsNotNone(match)
        yaw = float(match.group(1))
        look_x, look_z = -math.sin(yaw), -math.cos(yaw)
        alignment = (look_x * dx + look_z * dz) / distance
        self.assertGreater(alignment, 0.99, "SpawnYaw does not face the delivery terminal")


if __name__ == "__main__":
    unittest.main()
