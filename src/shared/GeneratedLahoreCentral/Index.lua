-- Central Lahore generated data registry.
local roads = require(script.Parent:WaitForChild("Roads"))
local places = require(script.Parent:WaitForChild("Places"))
local all = {}
for _, feature in ipairs(roads) do table.insert(all, feature) end
for _, feature in ipairs(places) do table.insert(all, feature) end
return all
