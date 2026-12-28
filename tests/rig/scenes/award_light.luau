--[[
	award_light — one's own flashlight in another color: the beam and the light on the hands take it at once, as bright on
	a wall as the plain one, through a round, with an id nobody knows, and off again. And it is chosen on the shelf of
	INVENTORY, where only somebody who has one sees a shelf at all.
]]
local K = loadchunk(readfile(CFG.here .. "/award_kit.luau"), "=award_kit")()
local Torch = require(moduleAt("shared/Util/TorchColor"))
local Look = require(moduleAt("shared/Config/LookConfig"))
local PLAIN = require(moduleAt("shared/Config/GameConfig")).Flashlight
local Menu = menu()
workspace:SetAttribute(K.GA.CurrentMap, "Zombieville")
workspace:SetAttribute(K.GA.RoundState, "InProgress")
Menu:close()
round({ seconds = 2 })
run(1)
local camera = workspace.CurrentCamera
local function lamp()
	return camera:FindFirstChild("FL_Torch")
end
expect(lamp() ~= nil, "the flashlight is on")
local beam, soft = lamp().Beam, lamp():FindFirstChild("Hands", true)
expect(beam.Color == PLAIN.Color, "plain with nothing worn")
local plain = Torch.seen(beam.Color) * beam.Brightness
local plainSoft = Torch.seen(soft.Color) * soft.Brightness
local writes = 0
beam:GetPropertyChangedSignal("Color"):Connect(function()
	writes += 1
end)
for _, look in Look.byKind("Light") do
	me:SetAttribute(PA.WornLight, look.id)
	run(0.2)
	expect(beam.Color == look.color and soft.Color == look.color, "%s: both have it", look.id)
	local same = Torch.seen(beam.Color) * beam.Brightness / plain
	local hands = Torch.seen(soft.Color) * soft.Brightness / plainSoft
	expect(same > 0.97 and same < 1.01, "%s: a wall is %.3f times as bright", look.id, same)
	expect(hands > 0.97 and hands < 1.01, "%s: the hands are %.3f times as bright", look.id, hands)
	SHOT(look.id)
end
expect(
	writes == #Look.byKind("Light"),
	"the color is written when it changes and not every frame (%d)",
	writes
)
me:SetAttribute(PA.WornLight, "LightNobodyHas")
run(0.2)
expect(beam.Color == PLAIN.Color, "an unknown one is the plain light")
me:SetAttribute(PA.WornLight, "LightMoon")
run(0.1)
-- Down, up again, and the lamp is the one that was chosen.
me:SetAttribute(PA.State, "Dead")
run(0.5)
me:SetAttribute(PA.State, "Healthy")
run(0.5)
expect(beam.Color == Look.get("LightMoon").color, "after a death it is still the moon")
me:SetAttribute(PA.WornLight, "")
run(0.2)
expect(beam.Color == PLAIN.Color, "off again it is plain")
expect(math.abs(Torch.seen(beam.Color) * beam.Brightness / plain - 1) < 0.02, "and as bright as it was")
