import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "geospatial"))
from validate_lahore_central import Validation
from build_lahore_central_overture import confidence_passes


class CentralLahoreValidatorTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.folder = Path(self.temp.name)
        self.check = Validation(20000)

    def tearDown(self):
        self.temp.cleanup()

    def write_json(self, name, value):
        path = self.folder / name
        path.write_text(json.dumps(value), encoding="utf-8")
        return path

    def valid_inputs(self):
        roads = {"type": "FeatureCollection", "features": [{
            "type": "Feature",
            "properties": {"osm_id": 101, "highway": "primary"},
            "geometry": {"type": "LineString", "coordinates": [[0, 0], [100, 100]]},
        }]}
        places = {"type": "FeatureCollection", "features": [{
            "type": "Feature",
            "properties": {"osm_id": 202, "name": "Test Hospital",
                           "category_key": "amenity", "category": "hospital"},
            "geometry": {"type": "Point", "coordinates": [25, 30]},
        }]}
        manifest = {
            "scale_studs_per_metre": 0.5,
            "local_crs": "+proj=aeqd +lat_0=31.5204 +lon_0=74.3587 +datum=WGS84 +units=m",
            "bbox_wgs84": {"west": 74.28, "south": 31.46, "east": 74.42, "north": 31.60},
            "layers": {"roads": 1, "places": 1},
        }
        return roads, places, manifest

    def test_accepts_valid_central_lahore_dataset(self):
        roads, places, manifest = self.valid_inputs()
        self.check.validate_roads(roads["features"])
        self.check.validate_places(places["features"])
        self.write_json("manifest.json", manifest)
        self.check.validate_manifest(self.folder / "manifest.json")
        self.assertEqual(self.check.errors, [])
        self.assertEqual(self.check.stats, {"roads": 1, "places": 1, "road_vertices": 2})

    def test_accepts_overture_source_ids(self):
        self.check.validate_roads([{
            "type": "Feature",
            "properties": {"source_id": "overture-road-1", "highway": "primary"},
            "geometry": {"type": "LineString", "coordinates": [[0, 0], [10, 10]]},
        }])
        self.check.validate_places([{
            "type": "Feature",
            "properties": {"source_id": "overture-place-1", "name": "Lahore Museum",
                           "category_key": "overture_taxonomy", "category": "museum"},
            "geometry": {"type": "Point", "coordinates": [5, 5]},
        }])
        self.assertEqual(self.check.errors, [])

    def test_rejects_wrong_scale(self):
        _, _, manifest = self.valid_inputs()
        manifest["scale_studs_per_metre"] = 1.0
        self.write_json("manifest.json", manifest)
        self.check.validate_manifest(self.folder / "manifest.json")
        self.assertTrue(any("scale must remain 0.5" in e for e in self.check.errors))

    def test_rejects_non_object_properties_without_crashing(self):
        self.check.validate_roads([{"type": "Feature", "properties": [], "geometry": {}}])
        self.check.validate_places([{"type": "Feature", "properties": None, "geometry": {}}])
        self.assertTrue(any("properties must be an object" in e for e in self.check.errors))

    def test_rejects_out_of_range_coordinates(self):
        self.check.validate_places([{
            "type": "Feature",
            "properties": {"osm_id": 1, "name": "Place",
                           "category_key": "amenity", "category": "school"},
            "geometry": {"type": "Point", "coordinates": [25000, 0]},
        }])
        self.assertTrue(any("safety bound" in e for e in self.check.errors))

    def test_rejects_invalid_wgs84_bbox(self):
        _, _, manifest = self.valid_inputs()
        manifest["bbox_wgs84"] = {"west": 200, "south": 0, "east": 210, "north": 1}
        self.write_json("manifest.json", manifest)
        self.check.validate_manifest(self.folder / "manifest.json")
        self.assertTrue(any("valid longitude/latitude bounds" in e for e in self.check.errors))


class OvertureConfidenceFilterTests(unittest.TestCase):
    def test_accepts_finite_numeric_confidence_at_or_above_threshold(self):
        self.assertTrue(confidence_passes(0.55, 0.55))
        self.assertTrue(confidence_passes(0.91, 0.55))

    def test_rejects_low_missing_nonnumeric_and_nonfinite_confidence(self):
        for value in (0.54, None, "0.99", float("nan"), float("inf"), True):
            with self.subTest(confidence=value):
                self.assertFalse(confidence_passes(value, 0.55))


if __name__ == "__main__":
    unittest.main()
