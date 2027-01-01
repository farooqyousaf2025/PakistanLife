# UC 1 map sources

The first UC 1 geographic import uses two public datasets:

- `uc1-shahdara-boundary.geojson` is the Shahdara polygon extracted from the
  **Pakistan Union Council Boundaries along with other admin boundaries dataset**
  ([HDX dataset page](https://data.humdata.org/dataset/pakistan-union-council-boundaries-along-with-other-admin-boundaries-dataset))
  published by ALHASAN Systems. The dataset date is 2017-08-14. HDX metadata
  lists **Public Domain / No restrictions (CC0)** and the source `Alhasan Systems`.
  Its publisher says the boundary was compiled from public data and is not suitable
  for legal, engineering or surveying use. The polygon has a `Shahdara` label but
  no verified UC number; treating it as UC 1 is provisional, not an official
  boundary assertion.
- `uc1-shahdara-osm.json` is the raw Overpass API snapshot for the selected Shahdara
  extent from [Overpass API](https://overpass-api.de/api/interpreter), filtered by the
  boundary bounding box (31.6130407, 74.2870842, 31.6361961, 74.3138124) for roads,
  buildings, amenities, shops, leisure/natural/landuse features and waterways.
  `src/server/UC1MapData.lua` contains the clipped, Roblox-local geometry. The snapshot
  response reports an OSM data timestamp of `2027-01-01T04:05:00Z`; the API timestamp
  was a few minutes ahead of the session clock when the download completed.

OpenStreetMap data is © OpenStreetMap contributors and is available under the
[Open Database License 1.0 (ODbL)](https://opendatacommons.org/licenses/odbl/).
Attribution is placed on the in-game map sign. For further distribution, include
the attribution and follow the ODbL share-alike requirements for adapted databases.
See [OpenStreetMap's copyright and attribution guidance](https://www.openstreetmap.org/copyright).

The OSM snapshot contains roads, a limited set of building footprints, mapped
amenities/shops, green-area outlines and water features. The 16 mapped building
footprints inside the selected boundary have no `height` or `building:levels` tags.
They are shown as highlighted footprints with labels; their 3D heights and unseen
buildings are unknown, not estimated. Park and water geometries are highlighted outlines
in this prototype, not filled surfaces. Do not treat the snapshot or boundary as a
complete or surveyed map.

When refreshing data, keep the source URL, download date, OSM attribution and license
notes with the new snapshot. Verify a replacement boundary and its UC number before
removing the provisional status.

Regenerate the Roblox-local module from the checked-in snapshots using the Python
standard library only:

```powershell
python tools\build_uc1_map_data.py
```
