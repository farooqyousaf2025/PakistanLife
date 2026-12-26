#!/usr/bin/env python3
"""Download Geofabrik Pakistan OSM and Copernicus DEM GLO-30 tiles."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import sys
import time
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

OSM_URL = "https://download.geofabrik.de/asia/pakistan-latest.osm.pbf"
DEM_BASE = "https://copernicus-dem-30m.s3.amazonaws.com"
USER_AGENT = "PakistanLife-SourceDataDownloader/1.0 (https://github.com/farooqyousaf2025/PakistanLife)"


def tile_name(lat: int, lon: int) -> str:
    ns = "N" if lat >= 0 else "S"
    ew = "E" if lon >= 0 else "W"
    return f"Copernicus_DSM_COG_10_{ns}{abs(lat):02d}_00_{ew}{abs(lon):03d}_00_DEM"


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def download(url: str, destination: Path, retries: int = 3) -> dict:
    destination.parent.mkdir(parents=True, exist_ok=True)
    if destination.exists() and destination.stat().st_size > 0:
        return {"url": url, "path": str(destination), "status": "already_present",
                "bytes": destination.stat().st_size, "sha256": sha256(destination)}
    partial = destination.with_suffix(destination.suffix + ".part")
    last_error = None
    for attempt in range(1, retries + 1):
        try:
            digest = hashlib.sha256()
            total = 0
            request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(request, timeout=90) as response, partial.open("wb") as output:
                length = response.headers.get("Content-Length")
                expected = int(length) if length and length.isdigit() else None
                while True:
                    chunk = response.read(1024 * 1024)
                    if not chunk:
                        break
                    output.write(chunk)
                    digest.update(chunk)
                    total += len(chunk)
                output.flush()
            if total == 0:
                raise RuntimeError("The server returned an empty file.")
            if expected is not None and total != expected:
                raise RuntimeError(f"Incomplete download: received {total} of {expected} bytes.")
            partial.replace(destination)
            return {"url": url, "path": str(destination), "status": "downloaded",
                    "bytes": total, "sha256": digest.hexdigest()}
        except Exception as exc:
            last_error = exc
            partial.unlink(missing_ok=True)
            if attempt < retries:
                time.sleep(2 * attempt)
    raise RuntimeError(f"Failed to download {url}: {last_error}") from last_error


def dem_tiles(west: float, south: float, east: float, north: float):
    # Each tile is named by its south-west integer-degree corner.
    for lat in range(math.floor(south), math.ceil(north)):
        for lon in range(math.floor(west), math.ceil(east)):
            name = tile_name(lat, lon)
            yield name, f"{DEM_BASE}/{name}/{name}.tif"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True,
                        help="External folder for raw source files, e.g. C:\\PakistanLifeData\\source")
    parser.add_argument("--west", type=float, default=74.00)
    parser.add_argument("--south", type=float, default=31.25)
    parser.add_argument("--east", type=float, default=74.52)
    parser.add_argument("--north", type=float, default=31.78)
    parser.add_argument("--osm-only", action="store_true")
    parser.add_argument("--dem-only", action="store_true")
    args = parser.parse_args()
    if args.west >= args.east or args.south >= args.north:
        parser.error("Bounds must satisfy west < east and south < north.")
    if args.osm_only and args.dem_only:
        parser.error("Choose at most one of --osm-only or --dem-only.")

    root = args.output.expanduser().resolve()
    root.mkdir(parents=True, exist_ok=True)
    records, failures = [], []

    if not args.dem_only:
        print("Downloading Geofabrik Pakistan OSM extract...")
        try:
            records.append(download(OSM_URL, root / "osm" / "pakistan-latest.osm.pbf"))
        except Exception as exc:
            failures.append(str(exc))
            print(f"ERROR: {exc}", file=sys.stderr)

    if not args.osm_only:
        for name, url in dem_tiles(args.west, args.south, args.east, args.north):
            print(f"Downloading Copernicus DEM tile {name}...")
            try:
                records.append(download(url, root / "dem" / f"{name}.tif"))
            except Exception as exc:
                failures.append(str(exc))
                print(f"ERROR: {exc}", file=sys.stderr)

    manifest = {
        "project": "Pakistan Life",
        "created_utc": datetime.now(timezone.utc).isoformat(),
        "bounds_wgs84": {"west": args.west, "south": args.south,
                         "east": args.east, "north": args.north},
        "sources": records,
        "failures": failures,
        "attribution": [
            "© OpenStreetMap contributors — https://www.openstreetmap.org/copyright",
            "Copernicus DEM GLO-30 — Copernicus; see source-data documentation."
        ]
    }
    manifest_path = root / "source-data-manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"Manifest: {manifest_path}")
    print(f"Successful files: {len(records)} | Failures: {len(failures)}")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
