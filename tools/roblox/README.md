# Roblox offline place builder (Central Lahore preview)

These scripts build a standalone, ready-to-open Roblox place containing the Central
Lahore preview without needing Roblox Studio on the build machine. They run the real
preview importer modules from `src/server/` against the generated map data in
`src/shared/` and save a binary `.rbxl` with [Lune](https://github.com/lune-org/lune).

The output is a **preview place**, not the live experience:

- It contains the script tree from `default.project.json` plus the preview models under
  `Workspace`.
- It never creates `Workspace.World` or `Workspace.World.MissionPoints`.
- It does not overwrite `PakistanLife.rbxl` or any existing Studio place.
- It does not publish anything to Roblox and does not replace Roblox Studio visual
  validation or owner approval (issues #16/#17).

## Build and verify

From the repository root in PowerShell:

```powershell
rokit install
rojo build default.project.json -o "$env:TEMP\PakistanLife-base.rbxl"
lune run tools/roblox/build_lahore_place.luau "$env:TEMP\PakistanLife-base.rbxl" "PakistanLife-LahorePreview.rbxl" .
lune run tools/roblox/verify_lahore_place.luau "PakistanLife-LahorePreview.rbxl"
```

The checked-in `PakistanLife-LahorePreview.rbxl` was last rebuilt with these commands on
2026-12-31.

Expected output:

```text
City preview: 4500 road segments, 500 places, 5912 buildings, 11932 instances
Landmark preview: 50 landmarks, 1036 instances
OSM landmark preview: 20 landmarks, 932 instances
Workspace.World present: false
Saved PakistanLife-LahorePreview.rbxl (3218560 bytes)
Verified PakistanLife-LahorePreview.rbxl: 4500 roads, 500 places, 5912 buildings, 50 landmarks, 20 OSM landmarks, 20 colliding ground tiles, 1 LahoreSpawn at (-2685.05, 0.25, 1747.29), no Workspace.World.
```

Byte counts can change slightly across Lune or Roblox reflection database versions; the
counts and verification assertions are the important checks.

## What the built place contains

- `Workspace.LahoreCentralPreview`
  - `Ground`: 20 colliding 4×5 tiles covering X `-4480..3480`, Z `-3920..4580` (1-stud
    overlap between tiles, outer edges 0.5 studs beyond the configured bounds).
  - `MajorRoads`: 4,500 non-colliding road parts.
  - `ImportantPlaces`: 500 place markers with compact billboard labels.
  - `Buildings`: 5,912 non-colliding building massing proxies.
- `Workspace.LahoreCentralLandmarksPreview`: 50 landmark models.
- `Workspace.LahoreOSMLandmarksPreview`: 20 curated OpenStreetMap major landmarks at real
  OSM footprint coordinates (Lahore Fort, Minar-e-Pakistan, Shalimar Gardens, Chauburji,
  Lahore Zoo, Allama Iqbal International Airport and others; 932 instances, all parts
  non-colliding, heights are visual estimates). Built by `LahoreOSMLandmarkImporter.lua`
  from `GeneratedLahoreOSM/MajorLandmarks.lua`; data (c) OpenStreetMap contributors,
  ODbL 1.0.
- `Workspace.PlayerSpawns.LahoreSpawn`: pre-placed green 8×0.5×8 `SpawnLocation` on
  Multan Road near Chauburji at `(-2685.05, 0.25, 1747.29)`, facing east along the road.
  `Main.server.lua` reuses this instance and re-applies the config at runtime; when a
  preview is imported into a Studio place with the Command Bar tools, `Main` creates the
  same pad at runtime instead.
- `ReplicatedStorage`, `ServerScriptService` and `StarterGui` script tree built by Rojo.

The delivery terminal is intentionally absent because the release gate requires a
Studio-owned `Workspace.World`; `MissionService` prints its expected warning in the
preview-only place.

## Open in Roblox Studio

On the Studio PC:

1. Back up any existing Studio place first.
2. Open `PakistanLife-LahorePreview.rbxl` in Roblox Studio. The preview and scripts are
   already embedded, so Rojo does not need to be connected just to review or Play it.
3. Press **Play (F5)**. The character should spawn on `LahoreSpawn` near Chauburji and
   Output should include
   `[PakistanLife] Lahore spawn pad ready on Multan Road near Chauburji at (-2685.05, 0.50, 1747.29).`
4. Capture screenshots and Output logs for issues #16/#17. The owner must explicitly
   approve or reject the preview before gameplay work (#10–#15) starts.

See `docs/preview-evidence/09-offline-location-setup-2026-12-30.png` for the 2D location
overview generated from the same place data, and
`docs/preview-evidence/10-osm-lahore-map-2026-12-31.png` for the OpenStreetMap overview
map (major OSM roads, water, 20 numbered curated landmarks, spawn marker and a Lahore
City Tehsil/District boundary inset). Both are static generation evidence, not Roblox
Studio screenshots.

## Why Lune needs the loader wrapper

`build_lahore_place.luau` injects Roblox engine globals (`Instance`, `CFrame`, `Vector3`,
`Color3`, `Font`, `Enum`, `UDim2`, `UDim`, `warn`) into the unmodified importer modules
(including `LahoreOSMLandmarkImporter`) and
replaces their single `game:GetService("Workspace")` lookup with the Lune Workspace
instance. That keeps one source of truth: the builder uses the same `Preview` functions as
the Studio Command Bar tools. `LahoreCentralImporter` uses the modern `FontFace` API for
place labels so the file serializes correctly in both Studio and Lune.
