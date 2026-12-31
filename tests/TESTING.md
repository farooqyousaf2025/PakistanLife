# Pakistan Life — Milestone 1 Test Checklist

Run these tests in Roblox Studio after Rojo connects to the Lahore place. Report the
Studio Output window contents with each test result.

> **Current release gate:** Central Lahore map preview validation comes first (GitHub
> issues #16/#17). Gameplay implementation and the runtime gameplay tests below remain
> blocked until the preview is visually validated in Roblox Studio and explicitly
> approved by the project owner. Never modify `Workspace.World` during preview work.

## 1. Static checks (run locally, no Studio needed)

- [x] `rojo build default.project.json` completes without errors.
- [x] Rojo tree maps `GameConfig`, `PlayerDataService`, `LahoreCentralImporter` and
      `LahoreLandmarkImporter` to `ModuleScript`, `Main` and `MissionService` to `Script`,
      `HUD` to `LocalScript`, and the generated preview data to `ReplicatedStorage.Shared`.
- [x] `Workspace` is absent from `default.project.json`.
- [x] Active Luau scripts parse with `luau-compile --only-parse` (14/14 non-generated
      files: 8 in `src`, 4 in `studio-tools`, 2 in `tools/roblox`; the generated
      `GeneratedLahoreOSM` modules are covered by `luau-lsp`).
- [x] `python -m unittest discover -s tests -p "test_*.py" -v` passes (16 tests:
  8 geospatial validator tests + 3 Lahore location config tests + 5 OpenStreetMap
  Lahore tests in `tests/test_lahore_osm.py`).
- [x] `luau-lsp analyze --platform=roblox` with the Roblox global type definitions and
      a fresh Rojo sourcemap reports 0 diagnostics for `src` and `tools/roblox`
      (re-run 2026-12-31 including the OSM modules/tools).
- [x] `rojo build default.project.json` + `lune run tools/roblox/build_lahore_place.luau`
      builds `PakistanLife-LahorePreview.rbxl`.
- [x] `lune run tools/roblox/verify_lahore_place.luau "PakistanLife-LahorePreview.rbxl"`
      passes: 4,500 road parts, 500 place markers, 5,912 non-colliding building proxies,
      50 landmarks, 20 curated OSM landmarks (`Workspace.LahoreOSMLandmarksPreview`, all
      non-colliding), 20 colliding ground tiles, one `LahoreSpawn` pad, embedded scripts
      and `GeneratedLahoreOSM` modules, and no `Workspace.World`. This is a static file
      check, not a Studio Play test.

## 2. Studio place settings and backup (manual, before Play)

- [ ] Current Studio place backed up outside the Rojo-managed tree.
- [ ] Experience name `Pakistan Life`, **private**, server player count `12`.
- [ ] Avatars: **R15**; devices: **Computer** and **Mobile** enabled.
- [ ] `Workspace.StreamingEnabled = true`, `Workspace.Gravity = 196.2`,
      `Workspace.FallenPartsDestroyHeight = -500`.
- [ ] Explorer has `StarterGui/MainHUD` with `HUD` inside (the HUD script sets
      `ResetOnSpawn = false` at runtime; verify after Play).
- [ ] Old loose copies of the scripts at other Explorer paths were removed so only the
      Rojo-managed instances exist.
- [ ] `Workspace.World` (if present) was recorded before preview work: same instance,
      parent and child count afterwards.

## 3. Central Lahore preview validation (release gate)

**Fast path:** open the checked-in `PakistanLife-LahorePreview.rbxl` in Roblox Studio.
It already contains the script tree, all three preview models (city, 50 landmarks and
20 OSM landmarks), the 20 ground tiles and a pre-placed
`Workspace.PlayerSpawns.LahoreSpawn` pad, so steps 1–7 can be checked in the
Explorer/Properties immediately and Play can be pressed without a Command Bar import.
Use the manual path below if testing the Studio importers or a Rojo-connected place.

Manual import path: run from the Studio Command Bar after Rojo syncs. See
`docs/LAHORE_CENTRAL_PREVIEW.md`.

1. Run `studio-tools/ImportLahoreCentralCityPreview.lua`.
2. Confirm Output counters: 4,500 road segments, 500 important places, 5,912 building
   proxies and 20 ground tiles; no errors or missing modules
   (`Generated instances` should be about 11,932).
3. Confirm `Workspace.LahoreCentralPreview` contains `Ground`, `MajorRoads`,
   `ImportantPlaces` and `Buildings`.
4. Inspect coverage: roads should reach all sides of the ground (north, south, east and
   west), not only the western strip. Check road continuity at close and distant zoom.
5. Confirm place labels are readable and building massing proxies create no collision
   walls (`CanCollide = false`).
6. Run `studio-tools/ImportLahoreCentralLandmarksPreview.lua`. Confirm Output reports
   50 landmarks and `Workspace.LahoreCentralLandmarksPreview.Landmarks` exists.
6b. Run `studio-tools/ImportLahoreOSMLandmarksPreview.lua`. Confirm Output reports
    `OSM landmarks: 20, generated instances: 932` and
    `Workspace.LahoreOSMLandmarksPreview.Landmarks` exists with stylised models at real
    OpenStreetMap coordinates (Lahore Fort, Minar-e-Pakistan, Shalimar Gardens,
    Chauburji, Lahore Zoo, Allama Iqbal International Airport, etc.), all non-colliding
    and carrying OSM id/lat/lon/archetype/ODbL source attributes. Review the OSM
    overview map `docs/preview-evidence/10-osm-lahore-map-2026-12-31.png` for expected
    landmark positions.
7. Run all three importers a second time: only the three named preview models are
   replaced and no duplicate preview models remain.
8. Confirm `Workspace.World` is unchanged (or still absent) and no `Workspace.World` was
   created.
9. Press **Play** (F5) with the preview imported:
   - Output includes `[PakistanLife] Lahore spawn pad ready on Multan Road near Chauburji at (-2685.05, 0.50, 1747.29).`
   - `Workspace.PlayerSpawns.LahoreSpawn` exists as an 8×0.5×8 `SpawnLocation` centred
     on Multan Road about 39 studs west of the Chauburji landmark, facing east toward
     the delivery office position `(-2615.38, 3, 1796.45)`.
   - The character spawns on that pad; visually check that the pad is on the road and
     does not overlap the Chauburji landmark or nearby building proxies.
   - In the standalone preview file the pad was pre-placed and simply reused by `Main`;
     in a manually imported Studio place created at runtime, it is not saved into the
     place file until the Studio owner saves it.
10. Record screenshots, Output logs and defects in issue #16/#17. Add them to
    `docs/preview-evidence/` if useful. The owner explicitly approves or rejects the
    preview.

## 3b. Server startup and delivery terminal (after map approval)

1. Open the place in Studio (for the standalone preview file, scripts are already
   embedded; otherwise start `rojo serve` and connect Rojo).
2. Press **Play** (F5).
3. Confirm Output contains:
   - `[PakistanLife] Server bootstrap complete (v0.1.0).`
4. Spawn and world checks:
   - **Preview imported (`Workspace.LahoreCentralPreview.Ground` exists):** Output includes
     the `Lahore spawn pad ready on Multan Road near Chauburji` line and
     `Workspace.PlayerSpawns.LahoreSpawn` is present. If a Studio-owned `Workspace.World`
     also exists, Output prints `[PakistanLife] Existing Workspace.World preserved.` and
     the MissionService ready line below.
   - **No preview imported:** Output prints
     `Workspace.LahoreCentralPreview ground not found; configured Lahore spawn pad skipped`
     and Play uses Roblox's default spawn. No pad is created over empty space.
   - **No `Workspace.World` (preview-only place):** Output prints the
     `Workspace.World is empty` message and MissionService warns that the delivery
     terminal was not created. This is expected until gameplay is approved.
   - **Studio-owned `Workspace.World` present:** Output prints
     `[PakistanLife] Existing Workspace.World preserved.` and
     `[PakistanLife] MissionService ready: Lahore Delivery (PKR 500, 30s cooldown) at the green terminal.`
5. Confirm `Workspace.Vehicles` exists.
6. Stop and press Play again: top-level folders must not be duplicated, exactly one
   `Workspace.PlayerSpawns.LahoreSpawn` exists, and existing world content must be
   unchanged.
7. Confirm Rojo never lists `Workspace` in its instances.

## 4. Starting balance and HUD

- [ ] HUD card appears in the top-right corner showing `PAKISTAN LIFE`, `PKR 5,000`,
      `LAHORE | PAKISTAN`, and `Delivery office ready: earn PKR 500.`
- [ ] Roblox's default player list (top-right) is hidden so it does not cover the HUD card.
- [ ] `player.leaderstats.PKR` exists on the server and equals `5000` for a new profile.
- [ ] With DataStore access enabled: complete a delivery, stop, restart, and confirm the
      higher balance is loaded.
- [ ] Without DataStore access in Studio: Output warns that a session-only profile is used
      and progress will not be saved; HUD still works for the session; restarting returns
      to `PKR 5,000`.
- [ ] On a live server with a failed load, no profile or `leaderstats` is created, the HUD
      shows `Account data unavailable` (within about 20 seconds), and existing cloud data
      is not overwritten.

## 5. Delivery terminal and cooldown

*Requires a Studio-owned `Workspace.World`; the delivery terminal is not created in the
preview-only place.*

1. Walk to the neon green `LahoreDeliveryOffice` terminal at about
   `(-2615.38, 3, 1796.45)` on Multan Road near Chauburji (about 46 studs east of the
   landmark and about 85 studs from the spawn pad) inside `Workspace.World.MissionPoints`.
   (If the Studio map already has something at that spot, adjust
   `GameConfig.Missions.Delivery.TerminalPosition` instead of moving the part in Studio;
   keep the location tests passing.)
2. On PC, hold **E**; on mobile, long-press the on-screen prompt button for
   `Complete Delivery — Lahore Delivery Office` (1 second hold, 12 stud range).
3. Confirm balance changes from `PKR 5,000` to `PKR 5,500` exactly once, the HUD briefly
   shows `Delivery complete! +PKR 500`, and Output prints the delivery line for the player.
4. Trigger the prompt again immediately: no cash is added and the HUD shows
   `Delivery cooldown: Ns remaining.`
5. After 30 seconds, trigger again and confirm the balance becomes `PKR 6,000`.
6. Leaving during cooldown and rejoining (with DataStore enabled) keeps the remaining
   cooldown.
7. Confirm two players can each use the terminal independently.

## 6. Independent multiplayer balances

Use **Test → Local Server** with 2 players.

- [ ] Player A starts with `PKR 5,000`; Player B starts with `PKR 5,000`.
- [ ] Player A completes a delivery: A shows `PKR 5,500`, B still shows `PKR 5,000`.
- [ ] Player B can complete a delivery while A is on cooldown.
- [ ] A leaving does not change B's balance or cooldown.

## 7. Security and abuse checks

- [ ] `EconomyUpdate` has no server handler: firing it from a client with any payload does nothing.
- [ ] Spamming prompt triggers (or firing a fake prompt) during cooldown never pays twice.
- [ ] Triggering the prompt from far away is rejected by the server distance check
      (`Rejected far-away delivery prompt`).
- [ ] Cash, reward, cooldown and city are never read from client arguments.
- [ ] `PlayerDataService` and the preview importers exist only under `ServerScriptService.Server`
      and are not present in `ReplicatedStorage` or any client-visible service.
- [ ] Old schema v1 data (`cash`, `missionsCompleted`, `lastDeliveryCompletedAt`,
      `schemaVersion = 1`) loads with its cash and mission count intact and is saved as schema v2.
- [ ] Unexpected non-table cloud data for a player is never overwritten with a fresh profile.

## 8. PC and mobile interaction

- [ ] PC: walking up to the terminal shows the ProximityPrompt and holding E completes it.
- [ ] Mobile emulator (for example a 360×640 or 375×667 device): the prompt is reachable
      and tappable, the HUD fits on screen without clipping, and text is readable.
- [ ] Respawn: HUD stays visible, keeps showing the correct balance, and the prompt still works.
- [ ] A narrow viewport scales the HUD card down instead of clipping it.

## 9. Regression checks after future edits

- [ ] `Workspace` still absent from `default.project.json`.
- [ ] `Workspace.PlayerSpawns` contains at most one runtime `LahoreSpawn` pad at the
      configured Chauburji/Multan Road coordinates; a missing preview still skips it
      safely with a diagnostic.
- [ ] `python -m unittest discover -s tests -p "test_*.py" -v` passes (16 tests,
      including `tests/test_lahore_location_config.py` and `tests/test_lahore_osm.py`).
- [ ] `lune run tools/roblox/verify_lahore_place.luau "PakistanLife-LahorePreview.rbxl"`
      passes after rebuilding the standalone preview place.
- [ ] No duplicate `PlayerDataService`, `MissionService`, `LahoreCentralImporter`, `LahoreLandmarkImporter`, `LahoreOSMLandmarkImporter` or `Main` instances in Studio.
- [ ] `Workspace.LahoreOSMLandmarksPreview` keeps 20 curated OSM landmarks at their real OSM coordinates, all non-colliding, and Rojo still never lists `Workspace`.
- [ ] Starting balance remains `5000`, delivery reward remains `500`, cooldown remains `30` unless a design change is approved.
- [ ] Re-running Play with an existing `Workspace.World` never deletes the map.
