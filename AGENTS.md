# Pakistan Life - OpenCode Project Instructions

## 1. Project Identity

Project Name: Pakistan Life
Platform: Roblox
Game Engine: Roblox Studio
Programming Language: Luau
3D Modelling: Blender
AI Development: OpenCode + ChatGPT
Development Approach: Roblox Studio + OpenCode (+ ChatGPT as optional second opinion)
Game Ownership: User's personal Roblox account
Version: 0.1.0

## 2. Game Concept

Build a multiplayer Pakistani open-world game.

The player can:
- Explore Pakistan.
- Drive cars and motorcycles.
- Own houses and properties.
- Work jobs and complete missions.
- Become a police officer.
- Use emergency services.
- Travel using buses, trains and aircraft.
- Own and operate businesses.
- Earn virtual Pakistani Rupees (PKR).

## 3. World Design

Starting city: Lahore, Pakistan.

Future regions:
- Islamabad
- Rawalpindi
- Karachi
- Peshawar
- Quetta
- Multan
- Faisalabad
- Hunza
- Skardu
- Swat
- Azad Jammu and Kashmir

Regional architecture:
- Build Pakistan as one Roblox experience with regions grouped logically; do not load the
  whole country into one place/server.
- Each gameplay place contains exactly one Union Council (UC) map. Lahore is the first
  region, and its UC maps are separate places inside the experience.
- Normal Roblox servers for a UC place host multiple players in that UC. A player can
  travel independently to any other UC place that has been created.
- Initial playable location: Lahore UC 1.
- Planned regional places: Islamabad/Rawalpindi, Karachi, Peshawar, Quetta, and Northern Pakistan (Hunza, Skardu, Swat and Azad Jammu and Kashmir).
- Regional expansion order: Lahore, Islamabad/Rawalpindi, Karachi, Peshawar, Quetta, Northern Pakistan, then remaining regions.
- Share player profiles and economy across places through the experience's DataStores.
- Use TeleportService for travel between UC places and regional places. Never trust
  TeleportData for cash, ownership, inventory or rewards; the destination server must load
  and validate the player's profile.

Map creation approach (approved): real geographic layout, simplified Roblox terrain.

Map requirements:
- Use real geographic references and public geographic datasets subject to their licences.
- Create simplified, stylized Roblox terrain with recognizable city layouts.
- Do not attempt highly detailed or exact architectural replicas for Milestone 1.
- Include roads, landmarks, buildings and transport networks.
- Enable instance streaming in each regional place and test performance on PC and mobile.
- Expand region by region. Workspace and map settings remain owned by Roblox Studio and are not managed by Rojo.

## 4. Technology

- Roblox Studio
- Luau
- Blender
- Rojo
- Git
- GitHub
- DataStoreService for persistent player profiles shared across places in the experience
- TeleportService for travel between regional places
- Roblox instance streaming
- ScreenGui for user interfaces
- OpenStreetMap / public geographic datasets, used according to their licences

## 5. Target Platforms

- Windows PC
- Android phones and tablets
- iOS phones and tablets

Milestone 1 target: PC + Mobile. All gameplay systems must support PC and mobile controls, including touch-friendly UI and readable layouts on phone screens.

## 6. Coding Standards

- Use clean, modular Luau.
- Separate server and client scripts.
- Use ModuleScripts for reusable systems.
- Use meaningful variable and function names.
- Add comments to complex code.
- Avoid unnecessary duplicate scripts.
- Handle errors properly.
- Validate all important requests on the server.
- Never trust client-side money or ownership values.

## 7. Security

- Server controls player cash.
- Server controls property ownership.
- Server validates mission rewards.
- Never expose private credentials.
- Never store account passwords or security cookies.
- Protect persistent player data.
- Prevent duplicate rewards and exploit abuse.

## 8. Development Rules

- Work only inside this project folder.
- Do not modify unrelated projects.
- Do not delete existing working code without approval.
- Inspect existing files before editing.
- Explain changes before major refactoring.
- Test scripts and report errors.
- Maintain a changelog.
- Use Git checkpoints before major changes.
- Never publish to Roblox without explicit approval.

## 9. Current Milestone

Milestone 1: Lahore Playable Prototype.

Required systems:
1. Lahore city blockout.
2. Road network.
3. Landmark prototypes.
4. Player spawning and character.
5. Player data.
6. PKR economy.
7. Delivery mission.
8. Player HUD.
9. Basic driveable car prototype.
10. Basic motorcycle prototype.
11. Multiplayer testing.
12. PC and mobile performance and gameplay checks.

## 10. Development Priorities

Priority 1: Fix and verify existing systems.
Priority 2: Build a driveable car.
Priority 3: Build a motorcycle.
Priority 4: Improve Lahore geographic accuracy.
Priority 5: Add jobs and property systems.
Priority 6: Expand to other Pakistani cities.

## 11. Project Ownership

The Roblox experience belongs to the user's personal Roblox account.

The project source code and GitHub repository must remain under the user's control.

## 12. Architecture Decisions (Approved 2026-12-26)

- Development approach: Roblox Studio + OpenCode, with ChatGPT as an optional second opinion.
- Map creation: real geographic layout with simplified Roblox terrain.
- Game ownership: the user's personal Roblox account.
- Target devices: PC + Mobile (Windows PC, Android and iOS phones and tablets).
- Build regions inside one Roblox experience, with each UC as its own place. Each
  place/server loads only that UC; players travel independently to any existing UC place
  and can join its other players. Lahore comes first.
- Implement UC travel when at least two UC places exist. Add destinations only after their
  maps and place IDs exist; never guess IDs or generate empty placeholder UCs.
- Keep money, inventory, property ownership, businesses and rewards server-authoritative.
- Grow the codebase in phases. Do not create empty placeholder services or remotes.
- `PlayerDataService` owns profile persistence. A future `EconomyService` should own server-side wallet transactions and use `PlayerDataService` for saving; never let two modules write the same wallet independently.
- Extend the player profile (Bank, Level, Experience, owned vehicles/properties/businesses, Job, Inventory) through versioned schema migrations. Validate every loaded and saved field.
- Workspace, terrain, streaming settings and map assets stay in Roblox Studio and outside Rojo management. Test server interactions without assuming Workspace parts are streamed to the client.
- Creating, publishing or transferring ownership of the Roblox experience requires the owner's explicit approval.
- See `docs/ARCHITECTURE.md` for the approved regional and service plan.
