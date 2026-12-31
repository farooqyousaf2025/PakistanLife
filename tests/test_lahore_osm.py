import json
import pathlib
import re
import struct
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
SHARED = ROOT / "src" / "shared"
OSM_DIR = SHARED / "GeneratedLahoreOSM"
MANIFEST = ROOT / "data" / "geospatial" / "lahore-osm-manifest.json"
IMPORTER = ROOT / "src" / "server" / "LahoreOSMLandmarkImporter.lua"
BUILDER = ROOT / "tools" / "roblox" / "build_lahore_place.luau"
VERIFIER = ROOT / "tools" / "roblox" / "verify_lahore_place.luau"
STUDIO_TOOL = ROOT / "studio-tools" / "ImportLahoreOSMLandmarksPreview.lua"
MAP_IMAGE = ROOT / "docs" / "preview-evidence" / "10-osm-lahore-map-2026-12-31.png"

sys.path.insert(0, str(ROOT / "tools" / "geospatial"))
import osm_lahore_to_luau as geo  # noqa: E402


def count_lua_rows(path: pathlib.Path) -> int:
    return sum(1 for line in path.read_text(encoding="utf-8").splitlines() if line.startswith("{"))


def read_major_landmarks() -> list[dict]:
    entries = []
    text = (OSM_DIR / "MajorLandmarks.lua").read_text(encoding="utf-8")
    for line in text.splitlines():
        if not line.startswith('{id = "'):
            continue

        def field(pattern: str) -> str:
            match = re.search(pattern, line)
            if match is None:
                raise AssertionError(f"Missing {pattern} in landmark row: {line[:120]}")
            return match.group(1)

        outer_text = line.split("outer = {", 1)[1].split("}, holes = ", 1)[0]
        entries.append(
            {
                "id": field(r'^\{id = "([^"]+)"'),
                "osmType": field(r'osmType = "([^"]+)"'),
                "osmId": int(field(r"osmId = (\d+)")),
                "name": field(r'name = "([^"]+)"'),
                "archetype": field(r'archetype = "([^"]+)"'),
                "lat": float(field(r"lat = (-?[\d.]+)")),
                "lon": float(field(r"lon = (-?[\d.]+)")),
                "x": float(field(r"x = (-?[\d.]+)")),
                "z": float(field(r"z = (-?[\d.]+)")),
                "inPreview": field(r"inPreview = (true|false)") == "true",
                "sourcePointCount": int(field(r"sourcePointCount = (\d+)")),
                "pointCount": int(field(r"pointCount = (\d+)")),
                "areaSquareMetres": int(field(r"areaSquareMetres = (\d+)")),
                "outer": [
                    (float(x), float(z))
                    for x, z in re.findall(r"\{(-?[\d.]+),(-?[\d.]+)\}", outer_text)
                ],
            }
        )
    return entries


class LahoreOsmTests(unittest.TestCase):
    def test_projection_matches_known_osm_landmarks(self):
        # Chauburji monument node 5757363339 and Lahore Fort way 105841051.
        chauburji = geo.project(31.5539332, 74.3045935)
        self.assertAlmostEqual(chauburji[0], -2568.645, delta=0.01)
        self.assertAlmostEqual(chauburji[1], 1859.694, delta=0.01)
        # The same projection still matches the existing Overture Chauburji metro footprint.
        metro = geo.project(31.55235, 74.30278)
        self.assertAlmostEqual(metro[0], -2654.5, delta=0.5)
        self.assertAlmostEqual(metro[1], 1772.1, delta=0.5)
        for item in read_major_landmarks():
            projected = geo.project(item["lat"], item["lon"])
            self.assertAlmostEqual(projected[0], item["x"], delta=0.01, msg=item["id"])
            self.assertAlmostEqual(projected[1], item["z"], delta=0.01, msg=item["id"])

    def test_generated_modules_have_expected_counts_and_attribution(self):
        expected_counts = {
            "Boundary.lua": 2,
            "MajorLandmarks.lua": 20,
            "Places.lua": 1964,
            "Roads.lua": 3752,
            "Water.lua": 170,
        }
        for filename, expected in expected_counts.items():
            path = OSM_DIR / filename
            self.assertTrue(path.is_file(), f"Missing generated module {filename}")
            text = path.read_text(encoding="utf-8")
            self.assertIn("OpenStreetMap contributors", text, filename)
            self.assertIn("ODbL", text, filename)
            self.assertEqual(count_lua_rows(path), expected, filename)

        index_text = (OSM_DIR / "Index.lua").read_text(encoding="utf-8")
        for required in ("attribution", "majorLandmarks", "boundary", "places", "roads", "water"):
            self.assertIn(required, index_text)
        self.assertIn("OpenStreetMap contributors (ODbL 1.0)", index_text)

        generation = json.loads((OSM_DIR / "generation.json").read_text(encoding="utf-8"))
        manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
        expected_generation = {
            "boundaries": 2,
            "majorLandmarks": 20,
            "majorLandmarksInPreview": 20,
            "places": 1964,
            "placesInPreview": 1753,
            "majorRoads": 3752,
            "waterFeatures": 170,
        }
        self.assertEqual(generation["counts"], expected_generation)
        self.assertEqual(manifest["counts"], expected_generation)
        self.assertEqual(generation["license"], "ODbL-1.0")
        self.assertEqual(manifest["license"], "ODbL-1.0")
        self.assertIn("OpenStreetMap contributors", manifest["attribution"])
        for filename in (
            "lahore_boundaries.json",
            "lahore_curated_landmarks.json",
            "lahore_major_places.json",
            "lahore_major_roads.json",
            "lahore_water.json",
            "fetch-metadata.json",
        ):
            self.assertIn(filename, manifest["source_files"])
            self.assertRegex(manifest["source_files"][filename]["sha256"], r"^[0-9a-f]{64}$")

    def test_curated_major_landmarks_cover_required_places(self):
        landmarks = read_major_landmarks()
        self.assertEqual(len(landmarks), 20)
        by_id = {item["id"]: item for item in landmarks}
        required = {
            "way/105841051": ("Lahore Fort", "fort"),
            "way/232401426": ("Minar-e-Pakistan", "minaret"),
            "way/232344024": ("Shalimar Gardens", "garden"),
            "node/5757363339": ("Chauburji", "gate"),
            "way/290937634": ("Lahore Zoo", "zoo"),
            "way/822652039": ("Allama Iqbal International Airport", "airport"),
            "node/2953146416": ("Lahore High Court", "civic"),
            "node/99021896": ("Liberty Market", "market"),
        }
        for landmark_id, (name, archetype) in required.items():
            self.assertIn(landmark_id, by_id)
            self.assertEqual(by_id[landmark_id]["name"], name)
            self.assertEqual(by_id[landmark_id]["archetype"], archetype)
        self.assertEqual(len({item["osmId"] for item in landmarks}), 20)
        for item in landmarks:
            self.assertTrue(item["inPreview"], item["id"])
            self.assertGreaterEqual(item["x"], -4480.0)
            self.assertLessEqual(item["x"], 3480.0)
            self.assertGreaterEqual(item["z"], -3920.0)
            self.assertLessEqual(item["z"], 4580.0)
            if item["osmType"] == "node":
                self.assertEqual(item["pointCount"], 0)
                self.assertEqual(item["outer"], [])
            else:
                self.assertGreaterEqual(item["pointCount"], 3)
                self.assertEqual(len(item["outer"]), item["pointCount"])
        self.assertGreater(by_id["way/105841051"]["pointCount"], 50)
        self.assertGreater(by_id["way/232344024"]["pointCount"], 30)
        self.assertAlmostEqual(by_id["node/5757363339"]["x"], -2568.645, delta=0.01)
        self.assertAlmostEqual(by_id["node/5757363339"]["z"], 1859.694, delta=0.01)

    def test_osm_importer_and_preview_wiring(self):
        importer_text = IMPORTER.read_text(encoding="utf-8")
        self.assertIn('local Workspace = game:GetService("Workspace")', importer_text)
        self.assertIn("function Importer.Preview", importer_text)
        self.assertIn("LahoreOSMLandmarksPreview", importer_text)
        self.assertIn("ODbL-1.0", importer_text)
        self.assertIn("CanCollide = false", importer_text)
        for archetype in ("fort", "minaret", "garden", "airport", "gate", "tomb", "market"):
            self.assertIn(archetype, importer_text)

        builder_text = BUILDER.read_text(encoding="utf-8")
        self.assertIn("GeneratedLahoreOSM/MajorLandmarks.lua", builder_text)
        self.assertIn("LahoreOSMLandmarkImporter.lua", builder_text)
        self.assertIn("LahoreOSMLandmarksPreview", builder_text)

        verifier_text = VERIFIER.read_text(encoding="utf-8")
        self.assertIn("LahoreOSMLandmarksPreview", verifier_text)
        self.assertIn("expected 20 curated OSM landmark models", verifier_text)
        self.assertIn("LahoreOSMLandmarkImporter", verifier_text)
        self.assertIn("GeneratedLahoreOSM", verifier_text)

        studio_tool_text = STUDIO_TOOL.read_text(encoding="utf-8")
        self.assertIn("LahoreOSMLandmarksPreview", studio_tool_text)
        self.assertIn("LahoreOSMLandmarkImporter", studio_tool_text)

    def test_osm_evidence_map_and_no_raw_data_in_repo(self):
        self.assertTrue(MAP_IMAGE.is_file(), "OSM evidence map PNG is missing")
        header = MAP_IMAGE.read_bytes()[:24]
        self.assertEqual(header[:8], b"\x89PNG\r\n\x1a\n")
        width, height = struct.unpack(">II", header[16:24])
        self.assertEqual((width, height), (1600, 1000))
        # Raw OSM extracts live outside Git; only the compact manifest is tracked.
        raw_in_repo = list(ROOT.glob("**/lahore_major_places.json")) + list(
            ROOT.glob("**/lahore_curated_landmarks.json")
        )
        self.assertEqual(raw_in_repo, [])
        manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
        self.assertEqual(manifest["source"], "OpenStreetMap via Overpass API")
        self.assertIn("overpass-api.de", manifest["endpoint"])


if __name__ == "__main__":
    unittest.main()
