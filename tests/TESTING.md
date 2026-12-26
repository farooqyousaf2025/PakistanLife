# Pakistan Life — Milestone 1 Test Checklist

Run these tests in Roblox Studio after Rojo connects to the Lahore place. Report the
Studio Output window contents with each test result.

## 1. Static checks (run locally, no Studio needed)

- [x] `rojo build default.project.json` completes without errors.
- [x] Rojo tree maps `GameConfig` and `PlayerDataService` and `LahoreWorldGenerator` to
      `ModuleScript`, `Main` and `MissionService` to `Script`, and `HUD` to `LocalScript`.
- [x] `Workspace` is absent from `default.project.json`.
- [x] All six Luau files parse with the official Luau `0.751` compiler (`luau-compile --only-parse`).
- [x] `luau-lsp analyze` with current Roblox global type definitions reports zero diagnostics.

## 2. Server startup, world generation and spawning

1. Open the place in Studio, start `rojo serve`, and connect Rojo.
2. Press **Play** (F5).
3. Confirm Output contains:
   - `[PakistanLife] Server bootstrap complete (v0.1.0).`
   - `[PakistanLife] MissionService ready: Lahore Delivery (PKR 500, 30s cooldown) at the green terminal.`
4. World check — exactly one of these must appear:
   - **Empty place (no `Workspace.World`):** `[PakistanLife] Lahore prototype generated.` Explorer shows `Workspace.World` with `Roads`, `Buildings`, `Landmarks`, `MissionPoints`, and `Workspace.PlayerSpawns.LahoreSpawn`. Landmarks visible: `BadshahiMosque`, `MinarEPakistan`, `LibertyMarket`.
   - **Existing Studio map (`Workspace.World` already present):** `[PakistanLife] Existing Workspace.World preserved (Rojo does not manage Workspace).` The existing map must be unchanged.
5. Stop and press Play again. The existing `Workspace.World` must be preserved (the
   generator must not delete or rebuild a map it did not create in this session).
6. Confirm the character spawns on the spawn pad and can walk onto the main road.
7. Confirm Rojo never lists `Workspace` in its managed instances.

## 3. Starting balance and HUD

- [ ] HUD card appears in the top-right corner showing `PAKISTAN LIFE`, `PKR 5,000`,
      `LAHORE, PAKISTAN`, and `Delivery office ready: earn PKR 500.`
- [ ] `player.leaderstats.PKR` exists on the server and equals `5000` for a new profile.
- [ ] With DataStore access enabled: complete a delivery, stop, restart, and confirm the
      higher balance is loaded.
- [ ] Without DataStore access in Studio: Output warns that a session-only profile is used
      and progress will not be saved; HUD still works for the session; restarting returns
      to `PKR 5,000`.
- [ ] On a live server with a failed load, no profile or `leaderstats` is created, the HUD
      shows `Account data unavailable` (within about 20 seconds), and existing cloud data
      is not overwritten.

## 4. Delivery terminal and cooldown

1. Walk to the green terminal at about `(25, 3, -70)` beside the central north-south road.
   In the generated blockout its plot is kept clear of buildings.
   (If your own Studio map already has something at that spot, adjust
   `GameConfig.Missions.Delivery.TerminalPosition` instead of moving the part in Studio.)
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

## 5. Independent multiplayer balances

Use **Test → Local Server** with 2 players.

- [ ] Player A starts with `PKR 5,000`; Player B starts with `PKR 5,000`.
- [ ] Player A completes a delivery: A shows `PKR 5,500`, B still shows `PKR 5,000`.
- [ ] Player B can complete a delivery while A is on cooldown.
- [ ] A leaving does not change B's balance or cooldown.

## 6. Security and abuse checks

- [ ] `EconomyUpdate` has no server handler: firing it from a client with any payload does nothing.
- [ ] Spamming prompt triggers (or firing a fake prompt) during cooldown never pays twice.
- [ ] Triggering the prompt from far away is rejected by the server distance check
      (`Rejected far-away delivery prompt`).
- [ ] Cash, reward, cooldown and city are never read from client arguments.
- [ ] `PlayerDataService` and `LahoreWorldGenerator` exist only under `ServerScriptService.Server`
      and are not present in `ReplicatedStorage` or any client-visible service.
- [ ] Old schema v1 data (`cash`, `missionsCompleted`, `lastDeliveryCompletedAt`,
      `schemaVersion = 1`) loads with its cash and mission count intact and is saved as schema v2.
- [ ] Unexpected non-table cloud data for a player is never overwritten with a fresh profile.

## 7. PC and mobile interaction

- [ ] PC: walking up to the terminal shows the ProximityPrompt and holding E completes it.
- [ ] Mobile emulator (for example a 360×640 or 375×667 device): the prompt is reachable
      and tappable, the HUD fits on screen without clipping, and text is readable.
- [ ] Respawn: HUD stays visible, keeps showing the correct balance, and the prompt still works.
- [ ] A narrow viewport scales the HUD card down instead of clipping it.

## 8. Regression checks after future edits

- [ ] `Workspace` still absent from `default.project.json`.
- [ ] No duplicate `PlayerDataService`, `MissionService`, `LahoreWorldGenerator` or `Main` instances in Studio.
- [ ] Starting balance remains `5000`, delivery reward remains `500`, cooldown remains `30` unless a design change is approved.
- [ ] Re-running Play with an existing `Workspace.World` never deletes the map.
