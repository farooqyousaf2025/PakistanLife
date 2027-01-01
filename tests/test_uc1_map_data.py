import unittest

from tools.build_uc1_map_data import clip_line, point_in_boundary


class MapClippingTests(unittest.TestCase):
    def setUp(self):
        self.boundary = [
            [
                [
                    (0, 0),
                    (10, 0),
                    (10, 10),
                    (0, 10),
                    (0, 0),
                ],
                [
                    (4, 4),
                    (6, 4),
                    (6, 6),
                    (4, 6),
                    (4, 4),
                ],
            ]
        ]

    def test_clips_exterior_and_hole_segments(self):
        paths = clip_line([(-1, 5), (11, 5)], self.boundary)

        self.assertEqual(paths, [[(0.0, 5.0), (4.0, 5.0)], [(6.0, 5.0), (10.0, 5.0)]])
        for path in paths:
            for start, end in zip(path, path[1:]):
                midpoint = ((start[0] + end[0]) / 2, (start[1] + end[1]) / 2)
                self.assertTrue(point_in_boundary(midpoint, self.boundary))
        self.assertFalse(point_in_boundary((5, 5), self.boundary))
        self.assertFalse(point_in_boundary((-1, 5), self.boundary))


if __name__ == "__main__":
    unittest.main()
