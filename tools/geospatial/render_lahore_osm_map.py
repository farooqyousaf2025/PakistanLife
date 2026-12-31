#!/usr/bin/env python3
"""Render a static 2D overview map of the OpenStreetMap Lahore extract.

Reads the raw Overpass JSON files written by ``fetch_lahore_osm.py`` and uses
the same Vincenty/AEQD projection as ``osm_lahore_to_luau.py`` to draw:

- the Lahore City Tehsil and Lahore District boundary inset;
- major OSM roads and water features inside the Central Lahore preview extent;
- the 20 curated major landmarks at their real projected OSM coordinates;
- the preview spawn pad and ground bounds for orientation.

The output is a deterministic PNG generated with only the Python standard
library. It is review evidence only and does not replace Roblox Studio visual
validation or project-owner approval.
"""

from __future__ import annotations

import argparse
import json
import math
import pathlib
import struct
import sys
import zlib

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import osm_lahore_to_luau as geo  # noqa: E402

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
DEFAULT_INPUT = pathlib.Path(r"C:\PakistanLifeData\osm")
DEFAULT_OUTPUT = REPO_ROOT / "docs" / "preview-evidence" / "10-osm-lahore-map-2026-12-31.png"

WIDTH, HEIGHT = 1600, 1000
BACKGROUND = (16, 23, 31)
PANEL = (19, 28, 29)
PANEL_BORDER = (43, 58, 61)
GROUND = (27, 38, 31)
TEXT = (235, 238, 232)
MUTED = (145, 160, 166)
ACCENT = (245, 172, 66)
SPAWN = (54, 190, 121)
WATER = (54, 132, 178)
ROAD_COLORS = {
    "motorway": ((255, 206, 120), 2),
    "motorway_link": ((255, 206, 120), 1),
    "trunk": ((231, 183, 108), 2),
    "trunk_link": ((231, 183, 108), 1),
    "primary": ((199, 162, 107), 1),
    "primary_link": ((199, 162, 107), 1),
    "secondary": ((154, 169, 180), 1),
    "secondary_link": ((154, 169, 180), 1),
    "tertiary": ((103, 121, 132), 1),
    "tertiary_link": ((103, 121, 132), 1),
}
FONT = {
    "A": ("010", "101", "111", "101", "101"),
    "B": ("110", "101", "110", "101", "110"),
    "C": ("011", "100", "100", "100", "011"),
    "D": ("110", "101", "101", "101", "110"),
    "E": ("111", "100", "110", "100", "111"),
    "F": ("111", "100", "110", "100", "100"),
    "G": ("011", "100", "101", "101", "011"),
    "H": ("101", "101", "111", "101", "101"),
    "I": ("111", "010", "010", "010", "111"),
    "J": ("001", "001", "001", "101", "010"),
    "K": ("101", "101", "110", "101", "101"),
    "L": ("100", "100", "100", "100", "111"),
    "M": ("101", "111", "111", "101", "101"),
    "N": ("110", "101", "101", "101", "101"),
    "O": ("010", "101", "101", "101", "010"),
    "P": ("110", "101", "110", "100", "100"),
    "Q": ("010", "101", "101", "111", "011"),
    "R": ("110", "101", "110", "101", "101"),
    "S": ("011", "100", "010", "001", "110"),
    "T": ("111", "010", "010", "010", "010"),
    "U": ("101", "101", "101", "101", "010"),
    "V": ("101", "101", "101", "101", "010"),
    "W": ("101", "101", "111", "111", "101"),
    "X": ("101", "101", "010", "101", "101"),
    "Y": ("101", "101", "010", "010", "010"),
    "Z": ("111", "001", "010", "100", "111"),
    "0": ("111", "101", "101", "101", "111"),
    "1": ("010", "110", "010", "010", "111"),
    "2": ("111", "001", "111", "100", "111"),
    "3": ("111", "001", "011", "001", "111"),
    "4": ("101", "101", "111", "001", "001"),
    "5": ("111", "100", "111", "001", "111"),
    "6": ("111", "100", "111", "101", "111"),
    "7": ("111", "001", "001", "001", "001"),
    "8": ("111", "101", "111", "101", "111"),
    "9": ("111", "101", "111", "001", "111"),
    "-": ("000", "000", "111", "000", "000"),
    ".": ("000", "000", "000", "000", "010"),
    ",": ("000", "000", "000", "010", "100"),
    ":": ("000", "010", "000", "010", "000"),
    "(": ("001", "010", "010", "010", "001"),
    ")": ("100", "010", "010", "010", "100"),
    "/": ("001", "001", "010", "100", "100"),
    "&": ("010", "101", "010", "101", "011"),
    "'": ("010", "010", "000", "000", "000"),
    "+": ("000", "010", "111", "010", "000"),
    "|": ("010", "010", "010", "010", "010"),
    "=": ("000", "111", "000", "111", "000"),
    " ": ("000", "000", "000", "000", "000"),
}


class Canvas:
    def __init__(self, width: int, height: int, background: tuple[int, int, int]):
        self.width = width
        self.height = height
        self.pixels = bytearray(bytes(background) * (width * height))

    def put(self, x: int, y: int, color: tuple[int, int, int]) -> None:
        if 0 <= x < self.width and 0 <= y < self.height:
            index = (y * self.width + x) * 3
            self.pixels[index : index + 3] = bytes(color)

    def rect(self, x0: int, y0: int, x1: int, y1: int, color: tuple[int, int, int]) -> None:
        x0, x1 = max(0, min(x0, x1)), min(self.width - 1, max(x0, x1))
        y0, y1 = max(0, min(y0, y1)), min(self.height - 1, max(y0, y1))
        row = bytes(color) * (x1 - x0 + 1)
        for y in range(y0, y1 + 1):
            start = (y * self.width + x0) * 3
            self.pixels[start : start + len(row)] = row

    def outline(self, x0: int, y0: int, x1: int, y1: int, color: tuple[int, int, int], thickness: int = 1) -> None:
        for offset in range(thickness):
            self.rect(x0 + offset, y0 + offset, x1 - offset, y0 + offset, color)
            self.rect(x0 + offset, y1 - offset, x1 - offset, y1 - offset, color)
            self.rect(x0 + offset, y0 + offset, x0 + offset, y1 - offset, color)
            self.rect(x1 - offset, y0 + offset, x1 - offset, y1 - offset, color)

    def dot(self, cx: int, cy: int, radius: int, color: tuple[int, int, int]) -> None:
        if radius <= 0:
            self.put(cx, cy, color)
            return
        r2 = radius * radius
        for dy in range(-radius, radius + 1):
            span = int(math.sqrt(max(r2 - dy * dy, 0)))
            self.rect(cx - span, cy + dy, cx + span, cy + dy, color)

    def line(
        self,
        x0: int,
        y0: int,
        x1: int,
        y1: int,
        color: tuple[int, int, int],
        thickness: int = 1,
    ) -> None:
        dx, dy = abs(x1 - x0), abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        error = dx - dy
        radius = max(0, thickness - 1)
        while True:
            if radius == 0:
                self.put(x0, y0, color)
            else:
                self.dot(x0, y0, radius, color)
            if x0 == x1 and y0 == y1:
                break
            doubled = error * 2
            if doubled > -dy:
                error -= dy
                x0 += sx
            if doubled < dx:
                error += dx
                y0 += sy

    def text(
        self,
        x: int,
        y: int,
        message: str,
        color: tuple[int, int, int] = TEXT,
        scale: int = 2,
    ) -> int:
        cursor = x
        for character in message.upper():
            glyph = FONT.get(character, FONT[" "])
            for row_index, row in enumerate(glyph):
                for column_index, bit in enumerate(row):
                    if bit == "1":
                        self.rect(
                            cursor + column_index * scale,
                            y + row_index * scale,
                            cursor + (column_index + 1) * scale - 1,
                            y + (row_index + 1) * scale - 1,
                            color,
                        )
            cursor += 4 * scale
        return cursor


def write_png(path: pathlib.Path, canvas: Canvas) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    raw = bytearray()
    stride = canvas.width * 3
    for y in range(canvas.height):
        raw.append(0)
        raw.extend(canvas.pixels[y * stride : (y + 1) * stride])
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", canvas.width, canvas.height, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(bytes(raw), 6))
        + chunk(b"IEND", b"")
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def load_json(input_dir: pathlib.Path, name: str) -> dict:
    path = input_dir / name
    if not path.is_file():
        raise SystemExit(f"Missing {path}. Run fetch_lahore_osm.py first.")
    return json.loads(path.read_text(encoding="utf-8"))


def project_way(element: dict) -> list[tuple[float, float]]:
    points = []
    for node in element.get("geometry") or []:
        if "lat" in node and "lon" in node:
            points.append(geo.project(float(node["lat"]), float(node["lon"])))
    return points


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", default=str(DEFAULT_INPUT), help="Directory with raw OSM JSON")
    parser.add_argument("--output", default=str(DEFAULT_OUTPUT), help="Output PNG path")
    args = parser.parse_args()

    input_dir = pathlib.Path(args.input).expanduser().resolve()
    output_path = pathlib.Path(args.output).expanduser().resolve()
    boundaries = load_json(input_dir, "lahore_boundaries.json")
    roads_doc = load_json(input_dir, "lahore_major_roads.json")
    water_doc = load_json(input_dir, "lahore_water.json")
    curated_doc = load_json(input_dir, "lahore_curated_landmarks.json")
    places_doc = load_json(input_dir, "lahore_major_places.json")
    curated = geo.convert_major_landmarks(curated_doc)

    canvas = Canvas(WIDTH, HEIGHT, BACKGROUND)

    # Header
    canvas.text(32, 22, "PAKISTAN LIFE - OPENSTREETMAP LAHORE CITY MAP", TEXT, 3)
    canvas.text(
        32,
        66,
        "OSM MAJOR ROADS, WATER AND 20 CURATED MAJOR LANDMARKS AT REAL AEQD COORDINATES (0.5 STUDS/METRE).",
        MUTED,
        2,
    )

    # Map panel (Central Lahore preview extent)
    map_x0, map_y0, map_w, map_h = 32, 104, 960, 860
    canvas.rect(map_x0, map_y0, map_x0 + map_w, map_y0 + map_h, PANEL)
    canvas.outline(map_x0, map_y0, map_x0 + map_w, map_y0 + map_h, PANEL_BORDER, 2)

    preview_width = geo.PREVIEW_MAX_X - geo.PREVIEW_MIN_X
    preview_depth = geo.PREVIEW_MAX_Z - geo.PREVIEW_MIN_Z
    margin = 26
    scale = min((map_w - margin * 2) / preview_width, (map_h - margin * 2 - 26) / preview_depth)
    draw_w = preview_width * scale
    draw_h = preview_depth * scale
    origin_x = map_x0 + (map_w - draw_w) / 2
    origin_y = map_y0 + 14 + (map_h - 14 - 26 - draw_h) / 2
    map_bottom = origin_y + draw_h

    def to_px(point: tuple[float, float]) -> tuple[int, int]:
        px = origin_x + (point[0] - geo.PREVIEW_MIN_X) * scale
        py = origin_y + (geo.PREVIEW_MAX_Z - point[1]) * scale
        return int(round(px)), int(round(py))

    # Ground extent
    gx0, gy0 = to_px((geo.PREVIEW_MIN_X, geo.PREVIEW_MAX_Z))
    gx1, gy1 = to_px((geo.PREVIEW_MAX_X, geo.PREVIEW_MIN_Z))
    canvas.rect(gx0, gy0, gx1, gy1, GROUND)
    canvas.outline(gx0, gy0, gx1, gy1, (70, 94, 80), 1)

    def draw_map_line(points: list[tuple[float, float]], color: tuple[int, int, int], thickness: int) -> None:
        previous = None
        for point in points:
            pixel = to_px(point)
            if previous is not None:
                canvas.line(previous[0], previous[1], pixel[0], pixel[1], color, thickness)
            previous = pixel

    # Water first, then roads by class.
    for element in water_doc.get("elements", []):
        if element.get("type") == "way":
            points = project_way(element)
            if len(points) >= 2:
                draw_map_line(points, WATER, 1)
        elif element.get("type") == "node":
            point = geo.project(float(element["lat"]), float(element["lon"]))
            canvas.dot(*to_px(point), 2, WATER)

    road_order = ["tertiary", "tertiary_link", "secondary", "secondary_link",
                  "primary", "primary_link", "trunk", "trunk_link", "motorway", "motorway_link"]
    for highway_class in road_order:
        color, thickness = ROAD_COLORS[highway_class]
        for element in roads_doc.get("elements", []):
            tags = element.get("tags", {})
            if element.get("type") != "way" or tags.get("highway") != highway_class:
                continue
            points = project_way(element)
            if len(points) >= 2:
                draw_map_line(points, color, thickness)

    # Major landmark numbered markers. Dense Old City / Fort markers are fanned out
    # with a leader line so every number stays readable while its anchor dot remains exact.
    pin_offsets = {
        "way/105841051": (0, 0),          # Lahore Fort
        "node/5757363339": (0, 0),        # Chauburji
        "way/232401426": (16, -16),       # Minar-e-Pakistan
        "way/232344024": (0, 0),          # Shalimar Gardens
        "way/291782544": (-26, -8),       # Hazuri Bagh
        "way/475247487": (20, 10),        # Hazuri Bagh Pavilion
        "way/232401428": (14, -20),       # Iqbal Park
        "way/611326939": (0, 0),          # Punjab Assembly
        "way/611950744": (16, 10),        # Islamic Summit Minar
    }
    for index, item in enumerate(curated, start=1):
        anchor_x, anchor_y = to_px((item["x"], item["z"]))
        offset_x, offset_y = pin_offsets.get(item["id"], (0, 0))
        pin_x, pin_y = anchor_x + offset_x, anchor_y + offset_y
        if offset_x != 0 or offset_y != 0:
            canvas.line(anchor_x, anchor_y, pin_x, pin_y, ACCENT, 1)
        canvas.dot(anchor_x, anchor_y, 2, ACCENT)
        canvas.dot(pin_x, pin_y, 9, (33, 25, 16))
        canvas.dot(pin_x, pin_y, 8, ACCENT)
        label = str(index)
        text_width = (len(label) * 4 - 1) * 2
        canvas.text(pin_x - text_width // 2, pin_y - 5, label, (26, 20, 12), 2)

    # Spawn pad marker for orientation.
    spawn_x, spawn_y = to_px((-2685.05, 1747.29))
    canvas.dot(spawn_x, spawn_y, 5, (12, 54, 35))
    canvas.dot(spawn_x, spawn_y, 4, SPAWN)
    canvas.text(spawn_x + 9, spawn_y - 5, "SPAWN", SPAWN, 1)

    # Map caption and attribution inside the map panel.
    canvas.text(map_x0 + 16, map_y0 + map_h - 22,
                "X -4480..3480 | Z -3920..4580 STUDS | NORTH UP | DATA (C) OPENSTREETMAP CONTRIBUTORS, ODBL 1.0",
                MUTED, 1)

    # Right panel
    panel_x0, panel_y0, panel_x1, panel_y1 = 1016, 104, 1568, 964
    canvas.rect(panel_x0, panel_y0, panel_x1, panel_y1, PANEL)
    canvas.outline(panel_x0, panel_y0, panel_x1, panel_y1, PANEL_BORDER, 2)
    inner_x = panel_x0 + 22
    canvas.text(inner_x, panel_y0 + 18, "OPENSTREETMAP DATA - LAHORE", TEXT, 2)

    # Boundary inset: Lahore City Tehsil outline vs. Central Lahore preview extent.
    inset_x0, inset_y0, inset_w, inset_h = inner_x, panel_y0 + 54, panel_x1 - inner_x - 22, 250
    canvas.rect(inset_x0, inset_y0, inset_x0 + inset_w, inset_y0 + inset_h, (14, 21, 24))
    canvas.outline(inset_x0, inset_y0, inset_x0 + inset_w, inset_y0 + inset_h, PANEL_BORDER, 1)
    canvas.text(inset_x0 + 10, inset_y0 + 8, "LAHORE CITY TEHSIL BOUNDARY + PREVIEW EXTENT", MUTED, 1)

    boundary_entries = geo.convert_boundaries(boundaries)
    city = next((entry for entry in boundary_entries if "16117507" in entry["id"]), boundary_entries[0])
    district = next((entry for entry in boundary_entries if "16117666" in entry["id"]), None)
    inset_points = [point for ring in city["rings"] for point in ring["points"]]
    all_x = [p[0] for p in inset_points]
    all_z = [p[1] for p in inset_points]
    inset_pad = 18
    inset_top = inset_y0 + 26
    inset_scale = min(
        (inset_w - inset_pad * 2) / max(max(all_x) - min(all_x), 1),
        (inset_y0 + inset_h - inset_pad - inset_top) / max(max(all_z) - min(all_z), 1),
    )
    inset_cx = inset_x0 + inset_w / 2
    inset_cy = inset_top + (inset_y0 + inset_h - inset_top) / 2

    def to_inset(point: tuple[float, float]) -> tuple[int, int]:
        px = inset_cx + (point[0] - (min(all_x) + max(all_x)) / 2) * inset_scale
        py = inset_cy - (point[1] - (min(all_z) + max(all_z)) / 2) * inset_scale
        return int(round(px)), int(round(py))

    if district is not None:
        for ring in district["rings"]:
            points = [to_inset(point) for point in ring["points"]]
            for index in range(len(points)):
                a, b = points[index], points[(index + 1) % len(points)]
                canvas.line(a[0], a[1], b[0], b[1], (74, 92, 102), 1)
    for ring in city["rings"]:
        points = [to_inset(point) for point in ring["points"]]
        for index in range(len(points)):
            a, b = points[index], points[(index + 1) % len(points)]
            canvas.line(a[0], a[1], b[0], b[1], (120, 188, 224), 2)
    preview_corners = [
        to_inset((geo.PREVIEW_MIN_X, geo.PREVIEW_MIN_Z)),
        to_inset((geo.PREVIEW_MAX_X, geo.PREVIEW_MIN_Z)),
        to_inset((geo.PREVIEW_MAX_X, geo.PREVIEW_MAX_Z)),
        to_inset((geo.PREVIEW_MIN_X, geo.PREVIEW_MAX_Z)),
    ]
    for index in range(4):
        a, b = preview_corners[index], preview_corners[(index + 1) % 4]
        canvas.line(a[0], a[1], b[0], b[1], ACCENT, 2)

    # Summary lines
    summary_y = inset_y0 + inset_h + 14
    landmark_count_in_preview = sum(
        1 for element in places_doc.get("elements", [])
        if (element.get("center") or element).get("lat") is not None
        and geo.in_preview(*geo.project(
            float((element.get("center") or element)["lat"]),
            float((element.get("center") or element)["lon"]),
        ))
        and (element.get("tags", {}).get("name:en") or element.get("tags", {}).get("name"))
    )
    lines = [
        ("BOUNDARIES: LAHORE CITY TEHSIL + LAHORE DISTRICT", MUTED),
        ("ROADS: %d MAJOR OSM WAYS (MOTORWAY-TERTIARY + LINKS)" % len(roads_doc.get("elements", [])), MUTED),
        ("WATER: %d OSM FEATURES | PLACES: %d NAMED (%d IN PREVIEW)" % (
            len(water_doc.get("elements", [])), len(places_doc.get("elements", [])), landmark_count_in_preview), MUTED),
        ("CURATED 3D LANDMARKS: %d | SPAWN: CHAUBURJI / MULTAN ROAD" % len(curated), MUTED),
    ]
    for line, color in lines:
        canvas.text(inner_x, summary_y, line, color, 1)
        summary_y += 15
    summary_y += 8
    canvas.text(inner_x, summary_y, "CURATED MAJOR LANDMARKS - REAL OSM LOCATIONS", TEXT, 2)
    summary_y += 24
    for index, item in enumerate(curated, start=1):
        name = item["name"].upper()
        label = "%02d  %s  [%s]" % (index, name, item["archetype"].upper())
        canvas.text(inner_x, summary_y, label, TEXT, 1)
        summary_y += 15
        if summary_y > panel_y1 - 42:
            break

    canvas.text(
        inner_x,
        panel_y1 - 26,
        "GENERATED FROM OVERPASS API EXTRACTS - REVIEW EVIDENCE ONLY",
        MUTED,
        1,
    )

    write_png(output_path, canvas)
    print(f"Wrote {output_path} ({output_path.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
