guns()
local Menu = menu()
local W = game:GetService("Workspace")
local GA = require(moduleAt("shared/Net/Attributes")).Game
local NewGuns = require(moduleAt("shared/Util/NewGuns"))
W:SetAttribute(GA.NewGuns, table.concat(NewGuns.Ids, ","))
for index = 1, 5 do
	run(1.7)
	SHOT("root" .. index)
end
local Shop = Registry.find("ShopController")
Shop:open("PRIMARY", "Crossbow")
for index = 1, 5 do
	run(1.7)
	SHOT("shop" .. index)
end
