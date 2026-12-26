# Lahore Terrain — Studio Implementation

Status: first non-destructive terrain pass for the Lahore blockout.

## What this adds

Run `studio/LahoreTerrainSetup.lua` manually in Roblox Studio's Command Bar. It creates:
- Grass terrain strips around the four outer edges of the existing 1200 x 1200 Lahore blockout.
- A wide, Ravi-inspired water corridor outside the west edge.
- A narrower canal-inspired water corridor outside the east edge.
- Four low grass mounds in the north and south outskirts.
- Ground-material shoulders beside the water corridors.

This is a stylized terrain foundation, not an accurate surveyed model of the Ravi River or Lahore Canal. Their final paths should follow the approved geographic road/map layout when that data is integrated.

## Safety and coordinate assumptions

- Requires `Workspace.World.LahoreGround`.
- Checks that the ground part is approximately 1200 x 1200 studs and centred at the origin.
- The city blockout occupies approximately X/Z = -600..600.
- Terrain is added only in the outer 600..800 stud bands; the existing city footprint is left untouched.
- The script does not delete, rename, move or resize roads, buildings, landmarks, spawn points or mission objects.
- The script is not included in `default.project.json`; Rojo will not sync it into Workspace.
- Re-running writes the same terrain shapes and does not create duplicate Parts or Models. It replaces terrain voxels in the same outer strips, so inspect and back up any pre-existing terrain in those strips first.

## How to run

1. Open `PakistanLife.rbxl` in Roblox Studio.
2. Use **File → Save to File As…** to create a backup copy before editing.
3. Confirm Explorer contains `Workspace > World > LahoreGround`.
4. Open **View → Command Bar**.
5. Open `studio/LahoreTerrainSetup.lua` in a text editor and copy its complete contents.
6. Paste the code into the Command Bar and press Enter.
7. Wait for Output to print `[PakistanLife Terrain] Complete`.
8. Inspect the west river corridor, east canal corridor and grass outskirts from the city edge.
9. Save the place as a new version. Do not publish it until it has been reviewed and tested.

## Current limitations

- The water corridors are straight, simplified visual placeholders.
- No terrain is generated inside city blocks, beneath roads or beneath buildings.
- No real elevation raster or licensed GIS dataset has been imported.
- This repository change has not been executed in the owner's Roblox Studio session; visual verification remains a manual Studio step.
