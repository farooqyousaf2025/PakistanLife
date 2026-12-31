-- Central Lahore OpenStreetMap generated data registry.
-- Data (c) OpenStreetMap contributors, licensed under ODbL 1.0.
local boundary = require(script.Parent:WaitForChild("Boundary"))
local majorLandmarks = require(script.Parent:WaitForChild("MajorLandmarks"))
local places = require(script.Parent:WaitForChild("Places"))
local roads = require(script.Parent:WaitForChild("Roads"))
local water = require(script.Parent:WaitForChild("Water"))
return {
	attribution = "© OpenStreetMap contributors (ODbL 1.0)",
	boundary = boundary,
	majorLandmarks = majorLandmarks,
	places = places,
	roads = roads,
	water = water,
}
