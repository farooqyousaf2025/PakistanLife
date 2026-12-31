# Pakistan Life — Geospatial World Plan

## Product direction

Build one Pakistan-wide open-world experience as a set of connected, streamable geographic regions. Lahore is the first production-quality region. The project must use geographic source data rather than the current random blockout as the authoritative map.

## Map source strategy

### OpenStreetMap (OSM)

**Implemented Lahore path (2026-12-31):** the current machine has no Geofabrik PBF or
third-party GIS packages, so the working pipeline fetches OpenStreetMap through the
public Overpass API (`tools/geospatial/fetch_lahore_osm.py`), keeps raw JSON outside Git
under `C:\PakistanLifeData\osm`, and generates `src/shared/GeneratedLahoreOSM/` via
`tools/geospatial/osm_lahore_to_luau.py`. It currently covers the Lahore City Tehsil and
Lahore District boundaries, 1,964 named major places, 3,752 major road ways and 170
water features in the Central Lahore preview extent, plus 20 curated major landmarks
with footprint geometry rendered as non-colliding 3D preview models in
`Workspace.LahoreOSMLandmarksPreview` (`LahoreOSMLandmarkImporter.lua`). See
`docs/LAHORE_CENTRAL_PREVIEW.md` for the full pipeline and counts. The Geofabrik PBF
route below remains the plan for denser, city-wide tile extraction (all road classes,
buildings, land use and transport) once the larger source file and GIS tooling are
available.

For the wider city-wide extract, use the public Geofabrik Pakistan extract as the
reproducible base dataset:

- Download page: https://download.geofabrik.de/asia/pakistan/
- Expected source format: `.osm.pbf`
- Process a Lahore-area clip first; do not import the entire country into Roblox in one operation.
- Relevant feature families:
  - Roads: `highway=*`, including motorway, trunk, primary, secondary, tertiary, residential, service, unclassified, track, pedestrian, footway and path.
  - Water: `waterway=*`, `natural=water`, `water=*`, canals, drains, rivers, streams, ponds and reservoirs.
  - Buildings: `building=*`, `building:levels`, `height`, `name`, `amenity`, `shop`, `office`, `tourism`, `historic`.
  - Land use and green space: `landuse=*`, `leisure=park`, gardens, playgrounds, forests, grass and farmland.
  - Transport: railways, stations, airports, bridges, tunnels, bus stops and terminals.
  - Public services / POIs: hospitals, clinics, schools, universities, police, fire stations, government offices, places of worship, markets, fuel stations and parking.
- OSM completeness varies by neighbourhood and feature type. Missing footprints and tags must be handled with procedural fallback assets and later manual correction.

### Elevation and terrain

Use Copernicus DEM GLO-30 as the initial 30 m global elevation source:
- Dataset information: https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM
- Treat it as a Digital Surface Model, not a bare-earth survey. It may include vegetation and built structures.
- Clip and resample the DEM for each region. Convert elevations into Roblox height values with a documented vertical exaggeration/scale.
- Add manually designed local details (embankments, canal banks, road cuts, parks, river edges) where 30 m elevation pixels are too coarse.

## Lahore first-region scope

Lahore is the first playable region, not a small generic city blockout. Initial geographic coverage should include the urban core and a practical surrounding belt; split it into independently loadable tiles.

### Required map layers

1. Natural geography: Ravi River corridor, canals and drains, ponds, green belts, floodplain/low-lying areas and local ground elevation.
2. Road network: Lahore Ring Road, major radial roads, GT Road/N-5 connections, arterial roads, neighbourhood streets, service roads, bridges, underpasses and junctions. Preserve OSM road class and one-way/access tags where present.
3. Public transport: railway corridors and stations, bus terminals/stops, Metrobus corridor/stations and Orange Line corridor/stations where mapped.
4. Parks and recreation: major parks, neighbourhood parks, sports grounds, playgrounds and green belts.
5. Buildings: building footprints where available; classify public buildings, commercial buildings, residential blocks, industrial buildings and landmarks.
6. POIs: shops, markets, malls, restaurants, fuel stations, hospitals, clinics, schools, colleges, universities, police stations, fire stations, government offices, mosques and other mapped public facilities.
7. Landmark set for manual high-detail modelling: Badshahi Mosque, Lahore Fort, Minar-e-Pakistan, Wazir Khan Mosque, Shalimar Gardens, Lahore Museum, Lahore Railway Station, Liberty Market, Emporium Mall, airport and other verified landmarks.
8. Gameplay layer: spawn locations, safe zones, job depots, delivery destinations, parking, vehicle dealerships, garages, emergency response stations and mission triggers.

Named landmarks and transport features must be checked against current geographic source data before being placed. OSM is a base map, not a guarantee of exact building geometry or operational status.

The first implemented OpenStreetMap-derived 3D landmark layer (2026-12-31) renders 20
curated major landmarks at their real OSM footprint coordinates: Lahore Fort,
Minar-e-Pakistan, Shalimar Gardens, Hazuri Bagh and Pavilion, Iqbal Park, Race Course
Park, Jinnah Gardens, Lahore Zoo, Punjab Assembly, Lahore High Court, Chauburji, Islamic
Summit Minar, tombs of Ali Mardan Khan, Jan Muhammad Hazoori and Mian Mir, Emporium
Market, Liberty Market, Sher Singh's Baradari and Allama Iqbal International Airport.
Badshahi Mosque, Wazir Khan Mosque, Lahore Museum and Lahore Railway Station remain in
the existing 50-landmark Overture preview and can be promoted to OSM footprints in a
later pass.

## Pakistan-wide expansion

After Lahore, create region packs for:
- Islamabad–Rawalpindi
- Karachi
- Peshawar
- Quetta
- Faisalabad, Multan, Gujranwala, Sialkot and other major cities
- Northern regions: Gilgit, Hunza, Skardu and mountain valleys
- Intercity motorway / national highway corridors and rural towns

Represent the country as a regional atlas with a travel/route layer. Avoid loading the entire country as one Workspace hierarchy.

## Coordinate and scale rules

- Keep source geometry in WGS84 longitude/latitude until the processing stage.
- Project each region into a local metric coordinate system before converting to Roblox coordinates; do not use raw latitude/longitude as studs.
- Use one documented scale constant for horizontal and vertical conversion. Initial design target: 1 real-world metre = 0.5 Roblox studs, adjustable after a driving prototype.
- Preserve feature IDs and source tags in the generated intermediate dataset so assets can be updated without rebuilding unrelated features.
- Simplify long polylines and split roads/waterways into bounded segments.
- Partition Lahore into grid tiles (initial target 1 km × 1 km) with a stable tile ID and a small overlap margin for roads crossing tile boundaries.

## Roblox architecture

- Keep geographic source data and generated map assets outside the live Workspace until validated.
- Workspace should contain only the active region and nearby tiles.
- Use Roblox instance streaming; configure it in Studio, not from a runtime script.
- Separate map layers into folders/models: Terrain, Roads, Water, Buildings, Parks, Transport, POI, Landmarks and Gameplay.
- Use low-detail procedural buildings for ordinary footprints; reserve custom meshes and interiors for selected landmarks and interactive venues.
- Use terrain heightmaps/colormaps for regional elevation, then add voxel Terrain and meshes for detailed riverbanks, canals, slopes and local features.
- Add collision and navigation selectively; decorative clutter should not create unnecessary physics work.
- Build a data-driven import pipeline that can regenerate one tile without replacing the entire country.

## Replacement and backup policy

The current place file and current Workspace map are the rollback source. Do not permanently delete the old map during data preparation.

When the Lahore replacement tile set is ready:
1. Save a separate Roblox place backup.
2. Move the existing `Workspace.World` into a clearly named legacy backup container (do not destroy it).
3. Import the new Lahore tile set into a fresh `Workspace.World`.
4. Validate spawn, road connectivity, water collisions, vehicle handling, performance and PC/mobile behaviour.
5. Delete the legacy backup only after the new map is approved and a separate backup has been verified.

The current `LahoreTerrainPreview` is only an artistic fringe preview. It is not the authoritative map and should not be merged into the final geospatial map without review.

## Licensing and attribution

OpenStreetMap data is licensed under ODbL. Public distribution must include visible OpenStreetMap attribution and make the ODbL availability clear. The implemented Overpass pipeline records attribution in `data/geospatial/lahore-osm-manifest.json`, `src/shared/GeneratedLahoreOSM/Index.lua`, imported landmark model attributes and the evidence map `docs/preview-evidence/10-osm-lahore-map-2026-12-31.png`. If distributing adapted OSM databases, comply with ODbL share-alike requirements. Do not copy Google Maps, proprietary map tiles, or copyrighted map content into this project.

Add an in-game credits panel and repository attribution file before public release. Keep the DEM source and its applicable terms/attribution recorded separately.

## Acceptance criteria for Lahore milestone

- Real source-based road/water/building/POI layers are visible in the correct relative locations.
- Elevation is driven by DEM data, with no obvious tile seams.
- Major roads connect across tile boundaries.
- Canal/river geometry has banks, bridges and collision suitable for vehicles.
- Major parks and public buildings are recognisable and tagged.
- Players spawn in a safe, connected location.
- The old map remains recoverable until acceptance.
- Test on PC and a lower-end mobile device with instance streaming enabled.
- No claim of exact 1:1 completeness until source coverage and field validation support it.
