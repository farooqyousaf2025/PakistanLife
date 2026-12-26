# Lahore Terrain Preview (Studio Tool)

This is a **manual, non-destructive Studio preview** for the Pakistan Life Lahore blockout.

## What it adds

- Green fringe belts outside the existing 1,200 x 1,200 city blockout.
- A canal-inspired water feature along the northern fringe, with a centre gap reserved for a future road connection.
- Four low rolling hill forms on the outer fringe.
- Small tree clusters around the perimeter.

## Safety and scope

- The script creates `Workspace.LahoreTerrainPreview` only.
- Re-running it replaces only that named preview folder.
- It does not modify `Workspace.World`, existing roads, buildings, landmarks, spawn points, or the existing ground part.
- It does not publish the game or change DataStores.
- The waterway and hills are artistic placeholders, not a geographically accurate survey of Lahore.
- This is a Part-based blockout preview, not a final voxel Terrain implementation.

## Run in Roblox Studio

1. Pull the branch `feature/lahore-terrain-preview` or download this file from GitHub.
2. Open the Pakistan Life place in Roblox Studio.
3. Save a backup copy of the place file before testing.
4. Open **View > Command Bar**.
5. Open `studio-tools/LahoreTerrainPreview.lua`, copy its complete contents, and paste them into the Command Bar.
6. Press Enter once and wait for the Output message.
7. In Explorer, inspect `Workspace > LahoreTerrainPreview`.
8. Check the preview from ground level and from an elevated camera. Confirm it does not interfere with the existing Lahore roads or spawn.
9. To undo the preview, delete only `Workspace.LahoreTerrainPreview` in Explorer.

## Next iteration

After the preview is visually approved, replace the placeholder shapes with designed parks, canal-side paths, bridges, and terrain sculpting. Keep final terrain changes separate from the server startup generator so every server does not unexpectedly overwrite Studio-authored map content.
