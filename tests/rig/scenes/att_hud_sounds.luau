--[[
	att_hud_sounds — how many sounds of the client start in one second when all of it comes at once (a wave with a new
	part, a badge, a notice, a job, a boss, a friend down, twelve kills, the radio), and whether anything of it plays on.
]]

local eyes = loadchunk(readfile(CFG.here .. "/att_hud_eyes.luau"), "=eyes")()
menu()
guns()
round({ wave = 3 })
local W = game:GetService("Workspace")
local root = me.Character.HumanoidRootPart
eyes.look(root.Position + V(0, 1.5, 0), root.Position + V(0, 1.5, -80))
eyes.hold(6)
local mate
for _, each in game:GetService("Players"):GetPlayers() do
	mate = if each ~= me then mate or each else mate
end

local function busiest(from: number): (number, string)
	local most, names = 0, ""
	for index = from, #E.heard do
		local count, all = 0, {}
		for other = index, #E.heard do
			if E.heard[other].at - E.heard[index].at <= 1 then
				count += 1
				all[E.heard[other].name] = (all[E.heard[other].name] or 0) + 1
			end
		end
		if count > most then
			local list = {}
			for name, times in all do
				table.insert(list, name .. " " .. times)
			end
			table.sort(list)
			most, names = count, table.concat(list, ", ")
		end
	end
	return most, names
end

local from = #E.heard + 1
W:SetAttribute(Attributes.Game.Stage, 2)
eyes.wave(4)
hear("BadgeEarned", { ids = { "Lifeline", "LootRoom" }, before = false })
hear("Notice", { text = "NightOwl_77 FOUND THE GOLD M4A1", tone = "Good" })
eyes.job("Nest", "NEST", "INFECTED", 6, 2, 9, root.Position + V(-30, 0, -60))
local tank = eyes.boss("Tank", 1, V(10, 3, -70))
hear(
	"Subtitle",
	{ speaker = "RADIO", text = "There is a nest close to you. Clear it before it wakes.", duration = 5 }
)
mate:SetAttribute(PA.State, "Incapacitated")
mate:SetAttribute(PA.Health, 0)
for index = 1, 12 do
	hear("HitConfirmed", {
		region = "Head",
		damage = 90,
		killed = true,
		isHeadshot = true,
		position = V(0, 3, -30),
		damageType = "Bullet",
		isBoss = false,
		kind = "Common",
	})
	if index % 4 == 0 then
		W:SetAttribute(Attributes.Game.JobCount, 2 + index / 4)
	end
	eyes.hold(0.1)
end
eyes.hold(10)
local most, names = busiest(from)
print(string.format("the busiest second: %d sounds: %s", most, names))
-- Twelve of them are the hits.
expect(most <= 30, "%d sounds in one second", most)
eyes.jobOver()
tank:Destroy()
mate:SetAttribute(PA.State, "Healthy")
eyes.hold(6)
from = #E.heard + 1
eyes.hold(6)
most, names = busiest(from)
print(string.format("when it is over: %d a second: %s", most, names))
expect(most <= 4, "%d sounds a second go on: %s", most, names)
for _, one in game:GetDescendants() do
	if one:IsA("Sound") and one.Looped and one.Playing and one.Volume > 0.001 then
		expect(false, "a loop plays on: %s", one:GetFullName())
	end
end
