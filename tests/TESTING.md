# Pakistan Life — Milestone 1 Test Checklist

Run these tests in Roblox Studio after Rojo connects to the Lahore place. Report the
Studio Output window contents with each test result.

## 1. Static checks (already run locally)

- [x] `rojo build default.project.json` completes without errors.
- [x] Rojo tree maps `GameConfig` to `ModuleScript`, `PlayerDataService` to `ModuleScript`, `Main` and `MissionService` to `Script`, and `HUD` to `LocalScript`.
- [x] `Workspace` is absent from `default.project.json`.
- [x] All five Luau files parse with the official Luau `0.751` compiler (`luau-compile --only-parse`).
- [x] `luau-lsp analyze` with current Roblox global type definitions reports zero type or lint diagnostics.

## 2. Server startup and spawning

1. Open the place in Studio, start `rojo serve`, and connect Rojo.
2. Press **Play** (F5).
3. Confirm Output contains:
   - `[PakistanLife] Server bootstrap complete (v0.1.0).`
   - `[PakistanLife] MissionService ready: Lahore Express Delivery (PKR 500, 60s cooldown).`
4. Confirm the character spawns at the Lahore map spawn point. Rojo must not modify `Workspace`.

## 3. Starting balance and HUD

- [ ] HUD appears in the top-right corner and shows `PKR 5,000` for a new profile.
- [ ] With DataStore access enabled, stop and restart the test; balance persists.
- [ ] Without DataStore access, Output reports load failures and the HUD shows `Account data unavailable` rather than overwriting saved data.

## 4. Delivery mission and cooldown

1. Click **Start Delivery**.
2. Confirm status changes to `Delivery in progress` and the button is disabled.
3. Confirm the countdown reaches zero after about 20 seconds.
4. Confirm balance becomes `PKR 5,500` exactly once.
5. Confirm status shows `Delivery complete! Cooldown active` with a 60-second countdown and the button is disabled.
6. Confirm `Start Delivery` becomes available again after 60 seconds.
7. Complete a second delivery and confirm the balance becomes `PKR 6,000`.
8. Confirm double-clicking the button does not start two deliveries or pay twice.

## 5. Independent multiplayer balances

Use **Test → Local Server** with 2 players.

- [ ] Player A starts with `PKR 5,000`; Player B starts with `PKR 5,000`.
- [ ] Player A completes a delivery: A shows `PKR 5,500`, B still shows `PKR 5,000`.
- [ ] Player B can start a delivery while A is on cooldown.
- [ ] A leaving does not change B's balance or mission state.

## 6. Security and abuse checks

- [ ] Leaving or respawning during an active delivery does not grant PKR 500.
- [ ] Leaving during cooldown and rejoining (with DataStore enabled) keeps the remaining cooldown.
- [ ] Firing unknown RemoteEvent actions does nothing.
- [ ] Firing `StartDelivery` repeatedly cannot create parallel missions or duplicate rewards.
- [ ] Cash and rewards are never read from client arguments; only `RequestState` and `StartDelivery` strings are accepted.
- [ ] The server module `PlayerDataService` is not present in `ReplicatedStorage` or any client-visible service.

## 7. PC and mobile interaction

- [ ] PC: mouse click and touch-style tap both trigger the button.
- [ ] Mobile emulator (for example a 360×640 or 375×667 device): HUD fits on screen, text is readable, and the button is easy to tap.
- [ ] Respawn: HUD stays visible and re-syncs with the server.
- [ ] A narrow viewport scales the card down instead of clipping it.

## 8. Regression checks after future edits

- [ ] `Workspace` still absent from `default.project.json`.
- [ ] No duplicate `PlayerDataService`, `MissionService` or `Main` instances in Studio.
- [ ] Starting balance remains `5000`, delivery reward remains `500`, cooldown remains `60` unless a design change is approved.
