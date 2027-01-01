# Pakistan Life — Milestone 1 Test Checklist

Run these tests in Roblox Studio after Rojo connects to the Lahore place. Report the
Studio Output window contents with each test result.

## 1. Static checks (run locally, no Studio needed)

- [x] `python -m unittest discover -s tests` validates UC 1 boundary clipping.
- [x] `rojo build default.project.json` completes without errors.
- [x] Rojo tree maps `GameConfig` and `PlayerDataService` to `ModuleScript`,
      `Main` and `MissionService` to `Script`, and `HUD` to `LocalScript`.
- [x] `Workspace` is absent from `default.project.json`.
- [x] All Luau files parse with the official Luau `0.751` compiler (`luau-compile --only-parse`).
- [ ] Re-run `luau-lsp analyze` with Roblox globals; `luau-lsp` is not available through
      this workspace's current Rokit manifest.

## 2. Studio place settings (manual, before Play)

- [ ] Place saved at `C:\RobloxProjects\PakistanLife\PakistanLife.rbxl`.
- [ ] Experience name `Pakistan Life`, **private**, server player count `12`.
- [ ] Avatars: **R15**; devices: **Computer** and **Mobile** enabled.
- [ ] `Workspace.StreamingEnabled = true`, `Workspace.Gravity = 196.2`,
      `Workspace.FallenPartsDestroyHeight = -500`.
- [ ] Explorer has `Workspace/Vehicles`, `Workspace/PlayerSpawns`, and
      `StarterGui/MainHUD` with `HUD` inside
      (the HUD script sets `ResetOnSpawn = false` at runtime; verify after Play).
- [ ] Old loose copies of the five scripts at other Explorer paths were removed so only the
      Rojo-managed instances exist.

## 3. Server startup and clean reset

1. Open the place in Studio, start `rojo serve`, and connect Rojo.
2. Press **Play** (F5).
3. Confirm Output contains:
   - `[PakistanLife] Server bootstrap complete (v0.1.0).`
   - MissionService startup message appears for the Studio-authored map.
4. Confirm `Workspace.World.Locations.UC1` remains present and no other UC is created.
   After the manual import, confirm its `MapSource` and provisional `BoundaryStatus`
   attributes, real road network, readable mapped place/footprint labels, highlighted
   park and water outlines, and OSM attribution sign.
5. For a map imported before the visibility update, run `UC1WorldGenerator.Build()` once
   from the Studio Command Bar. Confirm `UC1.FeatureVisuals` has `VisualVersion = 1`,
   contains the highlighted feature labels/outlines, and marks building height as unknown
   when OSM has no height/level tags. Run `Build()` again and confirm the layer is not
   duplicated.
6. Confirm `Workspace.Vehicles` / `Workspace.PlayerSpawns` exist without duplication.
7. Stop and press Play again; top-level folders must not be duplicated.
8. Confirm Rojo never lists `Workspace` in its managed instances.
9. Confirm server startup never creates or replaces UC 1 map geometry.

## 4. Starting balance and HUD

- [ ] HUD card appears in the top-right corner showing `PAKISTAN LIFE`, `PKR 5,000`,
      `LAHORE | UC 1: SHAHDARA`, and `Delivery office ready: earn PKR 500.`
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

1. Walk to the neon green `LahoreDeliveryOffice` terminal near `(-98, 3, 646)` beside the
   mapped Shahdara Lari Ada bus station. If another Studio-authored part occupies that
   coordinate, adjust `GameConfig.Missions.Delivery.TerminalPosition`.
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
- [ ] `PlayerDataService` exists only under `ServerScriptService.Server`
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
- [ ] Server startup does not create or replace any map instances.
- [ ] No UC 2 is shown or generated in this place. UC-to-UC travel remains unavailable
      until another UC place exists and its server-owned destination ID is configured.
- [ ] HUD identifies the active location as `LAHORE | UC 1: SHAHDARA`.
- [ ] The UC 1 boundary remains marked provisional and the in-game map sign includes OSM attribution.
- [ ] Building footprints with no OSM height/level tags remain outlines; no exact building
      heights are inferred.
- [ ] No duplicate `PlayerDataService`, `MissionService` or `Main` instances in Studio.
- [ ] Starting balance remains `5000`, delivery reward remains `500`, cooldown remains `30` unless a design change is approved.

## 10. Prototype vehicle checks

- [ ] Spawn a car and motorcycle with the bottom-left vehicle panel.
- [ ] Sitting in the `DriverSeat` enables W/S and A/D movement on PC.
- [ ] Mobile ContextAction buttons provide forward, reverse, left and right controls.
- [ ] The server rejects unknown vehicle types and input values outside `-1` to `1`.
- [ ] Despawn removes only the player's active prototype vehicle.
- [ ] Leaving the server removes the player's active vehicle and spawn/input cooldown entries.
