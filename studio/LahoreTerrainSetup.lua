--!strict
local Workspace = game:GetService("Workspace")
local terrain = Workspace.Terrain
local WORLD = Workspace:FindFirstChild("World")
if not WORLD then error("[PakistanLife Terrain] Workspace.World not found.") end
local ground = WORLD:FindFirstChild("LahoreGround")
if not ground or not ground:IsA("BasePart") then error("[PakistanLife Terrain] World.LahoreGround not found.") end
local CITY = 1200
if math.abs(ground.Size.X - CITY) > 8 or math.abs(ground.Size.Z - CITY) > 8 then
 error("[PakistanLife Terrain] Expected LahoreGround to be approximately 1200 x 1200 studs; no terrain was written.")
end
local EDGE = CITY / 2
local OUTER = 800
local WIDTH = OUTER - EDGE
local HEIGHT = 24
local function fill(name: string, center: Vector3, size: Vector3, material: Enum.Material)
 terrain:FillBlock(CFrame.new(center), size, material)
 print("[PakistanLife Terrain] Created " .. name)
end
-- Four grass strips outside the existing city footprint.
fill("North grass outskirts", Vector3.new(0, -12, EDGE + WIDTH / 2), Vector3.new(OUTER * 2, HEIGHT, WIDTH), Enum.Material.Grass)
fill("South grass outskirts", Vector3.new(0, -12, -(EDGE + WIDTH / 2)), Vector3.new(OUTER * 2, HEIGHT, WIDTH), Enum.Material.Grass)
fill("West grass outskirts", Vector3.new(-(EDGE + WIDTH / 2), -12, 0), Vector3.new(WIDTH, HEIGHT, CITY), Enum.Material.Grass)
fill("East grass outskirts", Vector3.new(EDGE + WIDTH / 2, -12, 0), Vector3.new(WIDTH, HEIGHT, CITY), Enum.Material.Grass)
-- Stylized water placeholders outside the city edge; not surveyed geographic alignments.
fill("Ravi-inspired water corridor", Vector3.new(-700, -2, 0), Vector3.new(72, 8, OUTER * 2), Enum.Material.Water)
fill("Canal-inspired water corridor", Vector3.new(700, -2, 0), Vector3.new(28, 8, OUTER * 2), Enum.Material.Water)
local hills = {
 { position = Vector3.new(-360, 8, 700), radius = 58 },
 { position = Vector3.new(360, 8, 700), radius = 72 },
 { position = Vector3.new(-360, 8, -700), radius = 68 },
 { position = Vector3.new(360, 8, -700), radius = 54 },
}
for index, hill in ipairs(hills) do
 terrain:FillBall(hill.position, hill.radius, Enum.Material.Grass)
 print("[PakistanLife Terrain] Created outskirts mound " .. tostring(index))
end
fill("West riverbank soil shoulder", Vector3.new(-645, -1, 0), Vector3.new(18, 4, OUTER * 2), Enum.Material.Ground)
fill("East canal soil shoulder", Vector3.new(678, -1, 0), Vector3.new(12, 4, OUTER * 2), Enum.Material.Ground)
print("[PakistanLife Terrain] Complete. Existing city parts were not edited.")
