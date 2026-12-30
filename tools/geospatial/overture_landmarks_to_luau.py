
import json
from pathlib import Path
from pyproj import Transformer
from shapely.geometry import shape
from shapely.ops import transform

SOURCE = Path(
    r"C:\PakistanLifeData\CentralLahoreBuildings\buildings.geojson"
)

OUTPUT = (
    Path(__file__).resolve().parents[2]
    / "src"
    / "shared"
    / "GeneratedLahoreLandmarks"
    / "Landmarks.lua"
)

SCALE = 0.5

CRS = (
    "+proj=aeqd +lat_0=31.5204 +lon_0=74.3587 "
    "+datum=WGS84 +units=m +no_defs"
)

PROJECT = Transformer.from_crs(
    "EPSG:4326", CRS, always_xy=True
).transform

LANDMARK_IDS = set("""
r12271286@7 r12281064@4 r8420214@11 r8430689@6
r8443363@5 r8443399@4 r8447249@7 r8610585@1
w1000032160@5 w105841052@11 w1078951946@1
w230990310@2 w234077335@8 w288125849@4
w290912172@8 w316466012@7 w316864409@4
w316867818@2 w319651875@4 w319651877@2
w467892438@8 w468148454@7 w604159939@12
w604416172@2 w604481265@6 w604910479@4
w605420150@12 w605803675@11 w605805877@8
w606845244@1 w607173287@6 w607180736@5
w611906752@2 w611906754@1 w611906755@2
w611906758@2 w611906760@1 w611907248@1
w611926128@9 w611950733@2 w611951407@2
w611953501@4 w611958748@3 w618633379@2
w618635250@1 w792447292@5 w903463528@5
w903587787@2 w905722998@1 w905737740@1
""".split())

def lua_string(value):
    return json.dumps(str(value), ensure_ascii=False)

def lua_number(value):
    return f"{value:.3f}"

def ring_to_lua(ring, cx, cy):
    points = []
    for x, y in list(ring.coords)[:-1]:
        points.append(
            "{"
            + lua_number((x - cx) * SCALE)
            + ","
            + lua_number((y - cy) * SCALE)
            + "}"
        )
    return "{" + ",".join(points) + "}"

def main():
    print("Reading Overture GeoJSON...")
    with SOURCE.open(encoding="utf-8") as file:
        data = json.load(file)

    found = {}

    for feature in data["features"]:
        props = feature.get("properties", {})
        sources = props.get("sources") or []

        record_id = next(
            (
                source.get("record_id")
                for source in sources
                if source.get("record_id") in LANDMARK_IDS
            ),
            None,
        )

        if record_id is None:
            continue

        if record_id in found:
            raise RuntimeError(
                f"Duplicate source record: {record_id}"
            )

        geometry = shape(feature["geometry"])

        if geometry.geom_type != "Polygon":
            raise RuntimeError(
                f"Unexpected geometry for {record_id}: "
                f"{geometry.geom_type}"
            )

        projected = transform(PROJECT, geometry)

        if not projected.is_valid:
            raise RuntimeError(
                f"Invalid projected geometry: {record_id}"
            )

        centroid = projected.centroid
        cx, cy = centroid.x, centroid.y

        outer = ring_to_lua(
            projected.exterior, cx, cy
        )

        holes = [
            ring_to_lua(ring, cx, cy)
            for ring in projected.interiors
        ]

        name = (props.get("names") or {}).get("primary")
        height = props.get("height")

        if height is not None:
            height_source = "overture_reported_unverified"
        else:
            height_source = "visual_estimate_required"

        found[record_id] = {
            "name": name or record_id,
            "x": cx * SCALE,
            "z": cy * SCALE,
            "area": projected.area,
            "outer": outer,
            "holes": holes,
            "height": height,
            "height_source": height_source,
        }

    missing = LANDMARK_IDS - set(found)

    if missing:
        raise RuntimeError(
            "Missing landmark records: "
            + ", ".join(sorted(missing))
        )

    lines = [
        "-- Generated Central Lahore landmark registry.",
        "-- Coordinates use 0.5 Roblox studs per metre.",
        "-- Footprints preserve outer boundaries and interior rings.",
        "-- Heights are not architectural measurements.",
        "return {",
    ]

    for record_id in sorted(found):
        item = found[record_id]

        hole_data = (
            "{"
            + ",".join(item["holes"])
            + "}"
        )

        height_value = (
            lua_number(item["height"])
            if item["height"] is not None
            else "nil"
        )

        lines.append("    {")
        lines.append(
            f"        id = {lua_string(record_id)},"
        )
        lines.append(
            f"        name = {lua_string(item['name'])},"
        )
        lines.append(
            f"        x = {lua_number(item['x'])},"
        )
        lines.append(
            f"        z = {lua_number(item['z'])},"
        )
        lines.append(
            f"        area = {lua_number(item['area'])},"
        )
        lines.append(
            f"        outer = {item['outer']},"
        )
        lines.append(
            f"        holes = {hole_data},"
        )
        lines.append(
            f"        sourceHeight = {height_value},"
        )
        lines.append(
            "        heightSource = "
            + lua_string(item["height_source"]) + ","
        )
        lines.append("    },")

    lines.append("}")

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(
        "\n".join(lines) + "\n",
        encoding="utf-8",
    )

    print("Landmarks generated:", len(found))
    print("Missing records:", len(missing))
    print("Output:", OUTPUT)
    print("Scale:", SCALE, "studs per metre")
    print("Geometry: polygon boundaries and interior rings")

if __name__ == "__main__":
    main()
