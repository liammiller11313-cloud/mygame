--[[
	weld_tool — every way a Classic Tool leaves the hand and comes back: a walrus and back, a hang, the floor and up again, a
	new body, a reload, the menu of a page, another gun and back, a new round. The server puts a new Tool there each time
	(NativeToolService); it has to go off with the first press, with a tap of Roblox's own as well, and in no moment in
	between may Roblox set it off by itself behind a page. pc1080, iphone14, pcpad.
]]

round({ secondary = "ClassicSlingshot", primary = "M4", slot = "Secondary", mates = 0 })
Registry = require(moduleAt("shared/Util/Registry"))
local LA = require(moduleAt("shared/Net/Attributes")).Loadout
local PA = require(moduleAt("shared/Net/Attributes")).Player
local Weapons = require(moduleAt("shared/Config/WeaponConfig"))
local Input = Registry.find("InputController")
local FULL = Weapons.get("ClassicSlingshot").magSize

local tool: any
local fired = 0
-- As the server does it: the old one is destroyed, and a new one is put into the hand.
local function put()
	if tool then
		tool:Destroy()
	end
	tool = newInstance("Tool", Weapons.get("ClassicSlingshot").modelName, nil)
	newInstance("Part", "Handle", tool)
	tool.Activated:Connect(function()
		fired += 1
	end)
	tool.Parent = me.Character
end
local function take()
	tool:Destroy()
	tool = nil
end
local function press(): number
	fired = 0
	Input:raise(Input.Action.Fire, true)
	run(0.05)
	Input:raise(Input.Action.Fire, false)
	run(0.3)
	return fired
end
-- A new Tool in the hand: the first press sets it off, in the frame it is there, and Roblox may do so by itself.
local function back(when: string)
	put()
	expect(press() == 1, "%s: the first press fires %d times", when, fired)
	expect(tool.ManualActivationOnly == false, "%s: a tap on the world is still refused", when)
end

run(1)
back("at the start")

me:SetAttribute(PA.IsWalrus, true)
take()
run(1)
me:SetAttribute(PA.IsWalrus, false)
back("a walrus who is a survivor again")

for _, state in { "LedgeHanging", "Pinned", "Incapacitated" } do
	me:SetAttribute(PA.State, state)
	if state == "LedgeHanging" then
		take()
	end
	run(0.5)
	expect(state == "LedgeHanging" or tool.ManualActivationOnly == true, "%s: a tap sets it off", state)
	me:SetAttribute(PA.State, "Hurt")
	back(state .. ", and on their feet again")
end

-- Dead, and a new body with a new Tool.
me:SetAttribute(PA.State, "Dead")
run(1)
me:SetAttribute(PA.State, "Healthy")
back("a new body")

-- Empty, loaded by hand, and the first press after it.
me:SetAttribute(LA.SecondaryAmmo, 0)
run(1.5)
expect(tool.ManualActivationOnly == true and press() == 0, "empty")
me:SetAttribute(LA.IsReloading, true)
run(Weapons.get("ClassicSlingshot").reloadTime + 0.2)
me:SetAttribute(LA.SecondaryAmmo, FULL)
me:SetAttribute(LA.IsReloading, false)
run(0.05)
expect(press() == 1, "the first press after a reload fires %d times", fired)
expect(tool.ManualActivationOnly == false, "after a reload a tap is refused")

-- A walrus who pauses, and comes back out of the pause as a survivor.
local pause = Registry.find("PauseController")
me:SetAttribute(PA.IsWalrus, true)
take()
run(0.5)
pause:open()
run(1)
me:SetAttribute(PA.IsWalrus, false)
put()
run(0.3)
expect(tool.ManualActivationOnly == true, "behind the list Roblox may set the new one off")
pause:close()
run(0.1)
expect(press() == 1, "after RESUME the first press fires %d times", fired)
expect(tool.ManualActivationOnly == false, "after RESUME a tap is refused")

-- Another gun and back.
take()
me:SetAttribute(LA.ActiveSlot, "Primary")
run(0.6)
me:SetAttribute(LA.ActiveSlot, "Secondary")
run(0.1)
back("from another gun")

-- The round is over with it in the hand, and the next one begins.
workspace:SetAttribute("FL_RoundState", "Lobby")
me:SetAttribute(PA.State, "Spectating")
take()
run(2)
workspace:SetAttribute("FL_RoundState", "InProgress")
me:SetAttribute(PA.State, "Healthy")
run(0.5)
if Input:isEnabled() then
	back("the next round")
end
