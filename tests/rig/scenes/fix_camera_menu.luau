--[[
	fix_camera_menu — the camera keeps a place and a turn while there is nobody to look out of: the menu after a round. The
	controller takes its shake off before Roblox's camera and puts it on again after it; without straightening, what one
	frame rounds the next has three times, and half a second later the camera was nowhere (0/0) until the game was left.
]]
menu()
round({ wave = 3 })
local camera = workspace.CurrentCamera
local Camera = Registry.find("CameraController")

local function crooked(): number
	local cf = camera.CFrame
	local worst = 0
	for _, side in { cf.RightVector, cf.UpVector, cf.LookVector } do
		worst = math.max(worst, math.abs(side.Magnitude - 1))
		if side.Magnitude ~= side.Magnitude then
			return math.huge
		end
	end
	return if cf.Position ~= cf.Position then math.huge else worst
end

-- Looking somewhere that is no round number, as after any round.
camera.CFrame = CFrame.new(150.47, 4.5, -5.203)
	* CFrame.Angles(0, math.rad(-91.37), 0)
	* CFrame.Angles(math.rad(-7.7), 0, 0)
run(1)
expect(crooked() < 1e-4, "in the round it is straight (%g)", crooked())
local body = me.Character
me:SetAttribute(PA.State, "Spectating")
me.Character = nil
if body then
	body:Destroy()
end
camera.CFrame = CFrame.new(150.47, 4.5, -5.203)
	* CFrame.Angles(0, math.rad(-91.37), 0)
	* CFrame.Angles(math.rad(-7.7), 0, 0)
local was = camera.CFrame
for second = 1, 20 do
	run(1)
	if
		not expect(
			crooked() < 1e-4,
			"%d s without a body: the camera's own size is off by %g",
			second,
			crooked()
		)
	then
		break
	end
end
expect((camera.CFrame.Position - was.Position).Magnitude < 0.05, "and it stays where it was left")
expect(camera.CFrame.LookVector:Dot(was.LookVector) > 0.9999, "looking where it looked")
Camera:addTrauma(0.6)
run(4)
expect(
	crooked() < 1e-4 and camera.CFrame.LookVector:Dot(was.LookVector) > 0.9999,
	"and a shake comes and goes"
)
