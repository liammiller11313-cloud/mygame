--[[
	cost_phone — what a second costs somebody's machine: in the menu with the strip about Beta up, in a round with the
	trigger down, and with a Tool of BRICKBATTLER'S PACK in the hand. The processor's time of the engine, how many
	instances there are, what is sent, and the share of it that is spent in what alpha 80d has added. Runs on an older tree
	as well, to compare: one after the other, more than once. `for=` seconds of each. A measuring, no test.
]]
local X = CFG.extra
local long = tonumber(X["for"]) or 20
local function cpu(): number
	local fields =
		string.split(string.match(readfile("/proc/self/stat") :: string, "%) (.*)$") :: string, " ")
	return (tonumber(fields[12]) + tonumber(fields[13])) / 100
end
local sent = 0
P.onSend = function()
	sent += 1
end
-- What is new in 80d and runs by itself, by the name the stack has for it.
local NEW = { "UI/LastCall", "guardNativeTool", "UI/Bouncer", "isHandsNext" }
local function measure(what: string, during: (() -> ())?)
	collectgarbage()
	collectgarbage()
	sent = 0
	local from = cpu()
	stacks(true)
	for _ = 1, long do
		if during then
			during()
		end
		run(1)
	end
	local book, looks = stacks()
	local spent = cpu() - from
	local shares = {}
	for _, new in NEW do
		local most = 0
		for name, n in book do
			if string.find(name, new, 1, true) then
				most = math.max(most, n[2])
			end
		end
		table.insert(shares, string.format("%s %.2f%%", new, most / looks * 100))
	end
	collectgarbage()
	collectgarbage()
	print(
		string.format(
			"COST %-22s %6.1f ms a second, %d on the screens, %d in all, %d KB, %d sent; %s",
			what,
			spent / long * 1000,
			#playerGui:GetDescendants(),
			#game:GetDescendants(),
			gcinfo(),
			sent,
			table.concat(shares, ", ")
		)
	)
end

menu({ rounds = 40, extra = { badges = { AlphaSurvivor = true } } })
run(2)
measure("menu")
round({ secondary = "ClassicSlingshot", slot = "Primary", mates = 3 })
Registry = require(moduleAt("shared/Util/Registry"))
local Input = Registry.find("InputController")
run(3)
Input:raise(Input.Action.Fire, true)
measure("round, trigger down")
Input:raise(Input.Action.Fire, false)
local LA = require(moduleAt("shared/Net/Attributes")).Loadout
local Weapons = require(moduleAt("shared/Config/WeaponConfig"))
me:SetAttribute(LA.ActiveSlot, "Secondary")
local tool = newInstance("Tool", Weapons.get("ClassicSlingshot").modelName, nil)
newInstance("Part", "Handle", tool)
tool.Parent = me.Character
run(1)
measure("round, a Classic Tool")
