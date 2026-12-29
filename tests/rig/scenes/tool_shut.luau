--[[
	tool_shut — a Tool of Roblox's own in the hand (the four of BRICKBATTLER'S PACK). Roblox sets such a Tool off by itself
	too: with a tap on the world, and with R2 whenever nothing else has the button. It may, as long as a press of FIRE
	would have done the same; with an empty magazine, in a reload, behind the pause list or any page, and on the floor only
	WeaponController's own Tool:Activate() can. The sword has no magazine and is never empty.
]]

round({ secondary = "ClassicSlingshot", melee = "ClassicSword", slot = "Secondary", mates = 0 })
Registry = require(moduleAt("shared/Util/Registry"))
local LA = require(moduleAt("shared/Net/Attributes")).Loadout
local PA = require(moduleAt("shared/Net/Attributes")).Player
local Weapons = require(moduleAt("shared/Config/WeaponConfig"))
local Input = Registry.find("InputController")

local tool: any
local fired = 0
local function hold(id: string)
	if tool then
		tool:Destroy()
	end
	tool = newInstance("Tool", Weapons.get(id).modelName, nil)
	newInstance("Part", "Handle", tool)
	tool.Parent = me.Character
	fired = 0
	tool.Activated:Connect(function()
		fired += 1
	end)
	run(0.5)
end
local function is(shut: boolean, when: string)
	run(0.3)
	expect(
		tool.ManualActivationOnly == shut,
		"%s: Roblox %s set it off by itself",
		when,
		if shut then "may not" else "may"
	)
end
local function press()
	Input:raise(Input.Action.Fire, true)
	run(0.1)
	Input:raise(Input.Action.Fire, false)
	run(0.4)
end

hold("ClassicSlingshot")
is(false, "loaded")
press()
expect(fired == 1, "FIRE sets it off once (%d)", fired)

me:SetAttribute(LA.SecondaryAmmo, 0)
run(1.5)
is(true, "empty")
fired = 0
press()
expect(fired == 0, "FIRE does nothing with an empty one (%d)", fired)
me:SetAttribute(LA.SecondaryAmmo, 8)
me:SetAttribute(LA.IsReloading, false)
run(3)
is(false, "loaded again")

local pause = Registry.find("PauseController")
pause:open()
is(true, "behind the pause list")
pause:close()
run(1)
is(false, "after RESUME")

local people = Registry.find("PlayerListController")
if people then
	people:toggle()
	is(not Input:isEnabled(), "over WHO IS HERE, by what the controls say")
	people:toggle()
	run(1)
	is(false, "after WHO IS HERE")
end

Input:setMuted({ Input.Action.Fire })
is(true, "while the trigger is refused (REQUISITIONS)")
Input:setMuted(nil)
is(false, "when it is not any more")

me:SetAttribute(PA.State, "Incapacitated")
is(true, "on the floor")
me:SetAttribute(PA.State, "Healthy")
is(false, "on their feet again")

-- The sword: its count of rounds is 0, always.
me:SetAttribute(LA.ActiveSlot, "Melee")
run(1)
hold("ClassicSword")
run(0.5)
is(false, "a sword")
press()
expect(fired == 1, "and it swings (%d)", fired)

-- Any other gun: nothing of this is looked at.
tool:Destroy()
me:SetAttribute(LA.ActiveSlot, "Primary")
run(1)
press()
