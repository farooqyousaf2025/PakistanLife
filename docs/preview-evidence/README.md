# Central Lahore preview — Studio validation evidence

Captured **2026-12-27** on Windows PC in **Roblox Studio** from a clean
`rojo build default.project.json` place (no Studio-owned `Workspace.World`).
Branch: `feature/lahore-central-buildings-preview` (draft PR #18).

These are **technical validation results**. They are not the project owner's visual
approval; issues #16/#17 stay open and gameplay issues #10–#15 stay blocked until the
owner explicitly approves the preview.

## What was run

1. `studio-tools/ImportLahoreCentralCityPreview.lua` in the Studio Command Bar.
2. `studio-tools/ImportLahoreCentralLandmarksPreview.lua` in the Studio Command Bar.
3. Both scripts a second time (replacement / duplicate check).
4. Play (F5) in the clean preview-only place (existing startup behaviour check).

## Results

| Check | Result |
| --- | --- |
| City preview `Workspace.LahoreCentralPreview` | Created: `Ground`, `MajorRoads`, `ImportantPlaces`, `Buildings` |
| Ground tiles | 20 (4×5 tiles covering `x -4480..3480`, `z -3920..4580`) |
| Road segments | 4,500 actual parts; measured bounds `x -4455..3442`, `z -3894..4536` |
| Important places | 500 markers + 500 compact billboard labels |
| Building proxies | 5,912, `CanCollide = false` on all of them (0 colliding) |
| Generated city instances | 11,932 parts/labels (+4 folders = 11,936 descendants) |
| Landmark preview `Workspace.LahoreCentralLandmarksPreview` | 50 landmark models, 1,087 descendants |
| Place labels | 500 labels, 130×26 px, not always-on-top, 350-stud range (0 oversized) |
| `Workspace.World` | Absent before, after, and during the test; never created or modified |
| Second run of both importers | Only the 2 named preview models exist; counts unchanged; no duplicates |
| Play test output | `[PakistanLife] Server bootstrap complete (v0.1.0).` and session-only profile loaded |
| Play test mission service | `[PakistanLife] MissionService could not find Workspace.World; delivery terminal was not created.` (expected in preview-only place) |

## Screenshots

- `01-overview.png` — whole-city top-down overview showing the full ground extent,
  building proxies and road network across the whole map.
- `02-center.png` — central Lahore top-down view (roads and building massing).
- `03-east.png` — eastern extent; roads and buildings reach the ground edge.
- `04-south.png` — southern extent; roads and buildings reach the ground edge.
- `05-west.png` — western extent; roads and buildings reach the ground edge.
- `06-badshahi-landmark.png` — Badshahi Mosque landmark archetype with compact place
  labels (after the label readability fix).
- `07-studio-bootstrap-play.png` — Play mode: HUD, spawn, bootstrap profile line and
  the expected `MissionService` warning with no `Workspace.World`.
- `08-second-run-checks.png` - Output after the second run of both importers.
- `09-offline-location-setup-2026-12-30.png` - 2D location overview drawn from the
  offline-built preview place geometry: whole Central Lahore extent plus a Chauburji /
  Multan Road zoom showing the spawn pad, delivery-office position and facing arrow.
  This is a generated data diagram, not a Roblox Studio screenshot.

## Observations for owner review

- The road budget renders a spatially distributed subset of the 30,061 generated
  segments (4,500 parts across 62 of 64 grid cells, weighted to
  motorway/trunk/primary/secondary/tertiary). Tertiary streets are therefore sparse, and
  roads are simple Parts without junction meshes or terrain draping.
- At far zoom the 4×5 ground ends in the default sky/void at the map edges. This is
  expected for a finite preview ground; the dataset itself sits fully on the tiles.
- Landmark models are simplified archetype massings with visual-estimate heights, not
  surveyed replicas. For example, Badshahi Mosque is an inset red-sandstone prayer hall
  with a dome and two minarets sitting on a generic 96×96 building proxy slab; the
  current landmark pass is recognisably stylised rather than architecturally detailed.
- Place labels now stay compact and do not cover landmarks, but in dense areas several
  labels can still appear close together at street level.
- Existing HUD copy still says `Delivery office ready: earn PKR 500.` during the Play
  test even though no terminal is created without `Workspace.World`. This is pre-existing
  gameplay/HUD copy, intentionally not changed during the preview gate; it should be
  revisited with the gameplay work after the preview is approved.
- `luau-lsp analyze` was re-run on 2026-12-30 after the location-setup changes with the
  Roblox global type definitions and a fresh Rojo sourcemap: 0 diagnostics (see the
  follow-up section below). The original 2026-12-27 preview pass used tests,
  `luau-compile --only-parse` and `rojo build`.

## Follow-up static re-check (2026-12-30)

The real Lahore location configuration was added without any Studio access on the build
machine (`C:\Users\Administrator`):

- Spawn pad `Workspace.PlayerSpawns.LahoreSpawn` at `(-2685.05, 3, 1747.29)` on Multan
  Road about 39 studs west of Chauburji; delivery terminal position
  `(-2615.38, 3, 1796.45)` about 46 studs east of Chauburji.
- `Main.server.lua` creates the spawn pad at runtime only when
  `Workspace.LahoreCentralPreview.Ground` exists; it never touches `Workspace.World`.
- `python -m unittest discover -s tests -p "test_*.py" -v`: 11/11 pass (8 validator tests
  and 3 location configuration tests checking road placement, building/landmark
  clearance, ground bounds, scale and spawn facing).
- `luau-compile --only-parse`: 14/14 active Luau files (12 in `src` + 2 in
  `tools/roblox`) parse; `rojo build` succeeds; `luau-lsp analyze --platform=roblox`:
  0 diagnostics.
- Studio Play verification of the new spawn pad (test checklist section 3 step 9 / 3b)
  and the owner's visual approval remain open because Roblox Studio is not installed on
  this build machine.

### Standalone preview place built offline (2026-12-30)

Because Studio cannot run on this machine, the same importers were executed headlessly
with Lune to produce the ready-to-open `PakistanLife-LahorePreview.rbxl` at the repository
root:

- `rojo build default.project.json` + `lune run tools/roblox/build_lahore_place.luau`
  produced 4,500 road segments, 500 places, 5,912 building proxies, 50 landmarks, 20
  colliding ground tiles and a pre-placed `Workspace.PlayerSpawns.LahoreSpawn` pad at
  `(-2685.05, 0.25, 1747.29)` (top at Y = 0.50). `Workspace.World` is absent.
- `lune run tools/roblox/verify_lahore_place.luau "PakistanLife-LahorePreview.rbxl"`
  passed all static assertions and confirmed the embedded `Main` spawn logic and script
  tree. The checkout's existing `PakistanLife.rbxl` and any Studio-owned place were not
  modified.
- The 2D location overview `09-offline-location-setup-2026-12-30.png` was generated from
  the place geometry and records the real Chauburji/Multan Road coordinates, clearances
  and spawn facing.
- The work is on branch `feature/lahore-map-setup` (pushed to `origin`, draft PR #19
  targeting `feature/lahore-central-buildings-preview`); nothing was merged or published
  to Roblox.
- This does not replace opening the place in Roblox Studio, Play-testing the spawn pad,
  capturing Studio screenshots, or the owner's explicit approval (#16/#17).

## Owner approval

- [ ] Owner has reviewed the Studio preview and screenshots.
- [ ] Owner explicitly approves the Central Lahore preview (then gameplay issues
      #10–#15 may be planned; PR #8/#18 still must not be merged without approval).
