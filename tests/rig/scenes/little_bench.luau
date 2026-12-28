--[[
	little_bench — the charms of THE LONG NIGHT on the client: the board of the workbench has its eight and no more, with a
	season and without, and on the gun in somebody's own hands the four that glow do, each no wider than it should.
]]

local Season = require(moduleAt("shared/Config/SeasonConfig"))
local Smith = require(moduleAt("shared/Config/GunsmithConfig"))
local GunParts = require(moduleAt("shared/Util/GunParts"))
local GunPieces = require(moduleAt("shared/Util/GunPieces"))
local Blocks = require(moduleAt("shared/Util/PartBlocks"))
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- What the server lays out when no file is there.
local folder = ReplicatedStorage:FindFirstChild("FL_Gunsmith")
	or newInstance("Folder", "FL_Gunsmith", ReplicatedStorage)
for _, names in { Blocks, require(moduleAt("shared/Util/BenchBlocks")) } do
	for _, name in names.names do
		if not folder:FindFirstChild(name) then
			names.build(name).Parent = folder
		end
	end
end

local Bench = Registry.find("GunsmithController")
menu({ level = 30, owned = { M4A1 = true } })

local function hanging(): number
	local charms = 0
	for _, item in workspace:GetDescendants() do
		if item:IsA("Model") and string.sub(item.Name, 1, 3) == "GC_" then
			charms += 1
		end
	end
	return charms
end

local before = #ERRORS
for _, on in { false, true } do
	Season.StartsAt = if on then workspace:GetServerTimeNow() - 1000 else 0
	Bench:open("M4A1")
	run(3)
	expect(Bench:isOpen(), "the workbench opens")
	-- There are nails for those that are sold there, and the street's are on the street.
	expect(hanging() == 8, "%d charms hang there (season %s)", hanging(), tostring(on))
	Bench:close()
	run(1.5)
end
Season.StartsAt = 0

-- In one's own hands.
for _, id in Smith.CharmOrder do
	local model = newInstance("Model", "M4A1")
	model:SetAttribute(GunPieces.Made, true)
	local host = newInstance("Part", "M4A1_Body", model)
	host.Size = Vector3.new(0.16, 0.4, 2.4)
	host.Anchored = true
	newInstance("Attachment", "Grip", host)
	GunParts.fit(model, "M4A1", "M4A1|Charm=" .. id, nil)
	local light, ball = nil, nil
	for _, item in model:GetDescendants() do
		light = if item:IsA("PointLight") then item else light
		ball = if item.Name == "FL_Glow" then item else ball
	end
	local glows = id == "Bulb"
		or id == "Candle"
		or id == "LittleFlashlight"
		or id == "LittleTv"
		or id == "StreetLamp"
	expect((light ~= nil) == glows, "%s has a light or has none", id)
	if ball then
		-- The bulb's stays what it was, and none of the others is swallowed by its own shine.
		expect(
			ball.Size.X <= (if id == "Bulb" then 0.27 else 0.17),
			"the shine round %s is %.2f wide",
			id,
			ball.Size.X
		)
		expect(ball.Transparency == (if id == "LittleTv" then 1 else 0.5), "and can be seen through")
		expect(light.Shadows == false and light.Range <= 3, "it is a small light")
	end
end
expect(#ERRORS == before, "nothing went wrong")
