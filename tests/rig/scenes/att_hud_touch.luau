--[[
	att_hud_touch — thumbs, a mouse or a controller in a round of Classic while things come and go on the screen: every
	button of the pad is still under the thumb, USE does what the prompt says and at the right thing, a hold runs until
	it is let go of, a press that comes to nothing fires no shot, and no card takes a press from what is under it.
]]

local eyes = loadchunk(readfile(CFG.here .. "/att_hud_eyes.luau"), "=eyes")()
menu(CFG.extra.new and { rounds = 0 } or nil)
guns()
round({ wave = 6, throwable = "Molotov", health = "Medkit", pills = "PainPills" })

local W = game:GetService("Workspace")
local tags = game:GetService("CollectionService")
local GA, PICKUP = Attributes.Game, Attributes.Pickup
local KEY = Enum.KeyCode
local prompt, hands = Registry.find("PromptController"), Registry.find("InputController")
local character = me.Character
local root = character.HumanoidRootPart
local eye = root.Position + V(0, 1.5, 0)
W:SetAttribute(GA.Mode, "Classic")
W:SetAttribute(GA.Stage, 2)
local mates = {}
for _, each in game:GetService("Players"):GetPlayers() do
	if each ~= me then
		table.insert(mates, each)
	end
end
for index, mate in mates do
	mate.Character:PivotTo(CFrame.new(-200 - index * 5, 3, 0))
end
eyes.look(eye, eye + V(0, -1, -8))
eyes.hold(6)

local function since(mark: number): { [string]: number }
	local out = {}
	for index = mark + 1, #sent do
		local name = sent[index].name
		out[name] = (out[name] or 0) + 1
	end
	return out
end
local function tell(mark: number): string
	local out = {}
	for name, count in since(mark) do
		table.insert(out, name .. " " .. count)
	end
	table.sort(out)
	return table.concat(out, ", ")
end
local function firstOf(mark: number, name: string): any
	for index = mark + 1, #sent do
		if sent[index].name == name then
			return sent[index][1] or (sent[index].args and sent[index].args[1])
		end
	end
	return nil
end

local function padButton(name: string): any
	local gui = playerGui:FindFirstChild("FL_Touch")
	for _, each in if gui then buttons(gui) else {} do
		if each.object.Name == name then
			return each.object
		end
	end
	return nil
end
local USE = nil
local function useButton(): any
	local gui = playerGui:FindFirstChild("FL_Touch")
	local verb = prompt:getVerb()
	for _, each in if gui then buttons(gui) else {} do
		for _, word in each.object:GetDescendants() do
			if word:IsA("TextLabel") and string.upper(word.Text) == verb and verb ~= "" then
				return each.object
			end
		end
	end
	return nil
end
-- USE as this device has it, for so long.
local function use(seconds: number, during: any?)
	if DEVICE.touch then
		local button = useButton()
		expect(button ~= nil, "no button of the pad says %s", prompt:getVerb())
		if not button then
			return
		end
		local ok, x, y = reaches(button, "USE")
		if ok then
			input.down(x, y)
			eyes.hold(seconds, during)
			input.up()
			step(3)
		end
	else
		local key = if DEVICE.pad then USE or KEY.ButtonB else KEY.E
		input.keyDown(key)
		eyes.hold(seconds, during)
		input.keyUp(key)
		step(3)
	end
end
if DEVICE.pad then
	for _, binding in hands:getBindings() do
		if binding.action == hands.Action.Interact then
			for _, key in binding.keys do
				if string.find(tostring(key), "Button") or string.find(tostring(key), "DPad") then
					USE = key
				end
			end
		end
	end
	print("USE on a controller: " .. tostring(USE))
end
local FIRES = { Fire = true, FireWeapon = true, WeaponFire = true, Shoot = true }
local function noShot(mark: number, what: string)
	for name, count in since(mark) do
		expect(not FIRES[name], "%s fires the gun (%s %d)", what, name, count)
	end
end

-- ── the pad, while everything comes up ──────────────────────────────────────

local PAD = { "Fire", "Jump", "Aim", "Reload", "Melee", "Crouch", "Shove" }
local function thumbs(tag: string)
	if not DEVICE.touch then
		return
	end
	for _, name in PAD do
		local button = padButton(name)
		expect(button ~= nil, "%s: %s is not on the pad", tag, name)
		if button then
			reaches(button, tag .. " " .. name)
		end
	end
	-- The stick is Roblox's own: what we lay there takes the thumb from it. And the free glass is for looking round.
	local stick = require(moduleAt("client/UI/TouchLayout")).now()
	local scale = DEVICE.w / stick.width
	local spots = {
		{ "the stick", stick.stickRight * scale * 0.55, DEVICE.h - stick.stickTop * scale * 0.5 },
		{ "the glass right of the crosshair", DEVICE.w * 0.56, DEVICE.h * 0.6 },
		{ "the crosshair", DEVICE.w * 0.5, DEVICE.h * 0.5 },
	}
	for _, spot in spots do
		local x, y = ui.real(spot[2], spot[3])
		local taker = input.owner(x, y, "touch")
		expect(taker == nil, "%s: %s belongs to %s", tag, spot[1], if taker then pathOf(taker) else "")
	end
end
eyes.hold(1)
thumbs("nothing up")
hear("BadgeEarned", { ids = { "Lifeline", "LootRoom" }, before = false })
hear("Notice", { text = "NightOwl_77 FOUND THE GOLD M4A1", tone = "Good" })
eyes.hold(1.2)
SHOT("badge")
thumbs("a badge")
if DEVICE.touch then
	-- FIRE goes down, the card comes under way, and the gun stops when the thumb goes up.
	local ok, x, y = reaches(padButton("Fire"), "FIRE")
	if ok then
		input.down(x, y)
		eyes.hold(0.3)
		expect(hands:isDown(hands.Action.Fire), "FIRE is not down")
		eyes.job("Nest", "NEST", "INFECTED", 6, 1, 60, root.Position + V(0, 0, -60))
		local tank = eyes.boss("Tank", 0.5, V(10, 3, -70))
		hear("Notice", { text = "WARREN", tone = "Good" })
		eyes.wave(7)
		eyes.hold(0.8)
		thumbs("a wave's card")
		expect(hands:isDown(hands.Action.Fire), "FIRE is let go of by a card")
		input.up()
		step(3)
		expect(not hands:isDown(hands.Action.Fire), "FIRE stays down after the thumb")
		eyes.hold(3)
		thumbs("a job and a boss")
		SHOT("jobboss")
		tank:Destroy()
		eyes.jobOver()
	end
end
eyes.hold(8)

-- ── the generator's cord ────────────────────────────────────────────────────

local ahead = CFrame.new(eye + V(0, -1.6, -5))
local station = P.part("Generator Station", V(5.2, 3.4, 3.2), ahead, W)
tags:AddTag(station, Attributes.JobStationTag)
station:SetAttribute(Attributes.Work.Verb, "PULL")
station:SetAttribute(Attributes.Work.Subject, "THE GENERATOR CORD")
station:SetAttribute(Attributes.Work.Note, "TWO PEOPLE ARE FASTER")
eyes.hold(0.5)
expect(prompt:getVerb() == "PULL", "the cord is not offered: '%s'", prompt:getVerb())
local mark, answered = #sent, false
use(1.5, function()
	if firstOf(mark, "BeginInteract") and not answered then
		answered = true
		hear(
			"InteractPromptChanged",
			{ visible = true, verb = "PULL", subject = "THE GENERATOR CORD", duration = 8, elapsed = 0 }
		)
	end
end)
SHOT("cord")
print("the cord: " .. tell(mark))
expect(since(mark).BeginInteract == 1, "a hold at the cord is asked for %s times", since(mark).BeginInteract)
expect(firstOf(mark, "BeginInteract") == station, "and not at the generator")
expect((since(mark).CancelInteract or 0) >= 1, "let go of, and the server does not hear it")
noShot(mark, "the cord")
hear("InteractPromptChanged", { visible = false })
-- A card that comes while it is held does not let go of it.
eyes.hold(1)
mark, answered = #sent, false
use(1.5, function()
	if firstOf(mark, "BeginInteract") and not answered then
		answered = true
		hear(
			"InteractPromptChanged",
			{ visible = true, verb = "PULL", subject = "THE GENERATOR CORD", duration = 8, elapsed = 0 }
		)
		hear("BadgeEarned", { ids = { "PowerBack" }, before = false })
		hear("Subtitle", {
			speaker = "RADIO",
			text = "You lost your lights. Get to the generator and pull the cord.",
			duration = 4,
		})
		eyes.wave(8)
	end
	if hands:isDown(hands.Action.Interact) then
		expect((since(mark).CancelInteract or 0) == 0, "a card lets go of the cord")
	end
end)
print("the cord under a card: " .. tell(mark))
hear("InteractPromptChanged", { visible = false })

-- ── a friend down beside a medkit and the cord ──────────────────────────────

mates[1].Character:PivotTo(CFrame.new(root.Position + V(2.2, -1.5, -3.6)))
mates[1]:SetAttribute(PA.State, "Incapacitated")
mates[1]:SetAttribute(PA.Health, 0)
mates[1]:SetAttribute(PA.IncapLeft, 0.7)
station:Destroy()
local kit = P.part("Medkit", V(1, 0.6, 1), root.Position + V(-2, -2.6, -3.4), W)
kit.CanCollide = false
kit:SetAttribute(PICKUP.Slot, "Health")
kit:SetAttribute(PICKUP.ItemId, "Medkit")
eyes.look(eye, eye + V(0, -0.6, -8))
eyes.hold(6)
expect(prompt:getVerb() == "REVIVE", "a friend down beside a medkit: '%s'", prompt:getVerb())
SHOT("friend")
mark = #sent
use(1)
print("the friend: " .. tell(mark))
expect(firstOf(mark, "BeginInteract") == mates[1].Character, "USE is not for the friend")
noShot(mark, "the friend")
mates[1]:SetAttribute(PA.State, "Healthy")
mates[1]:SetAttribute(PA.Health, 90)
mates[1].Character:PivotTo(CFrame.new(-200, 3, 0))
eyes.hold(0.5)

-- ── picking up ──────────────────────────────────────────────────────────────

kit:Destroy()
local gun = P.part("AK47", V(3, 0.6, 1), root.Position + V(1, -2.6, -3.4), W)
gun.CanCollide = false
gun:SetAttribute(PICKUP.Slot, "Primary")
gun:SetAttribute(PICKUP.ItemId, "AK47")
eyes.hold(0.6)
print("a gun: " .. prompt:getVerb())
SHOT("gun")
mark = #sent
use(0.2)
print("the gun: " .. tell(mark))
expect(firstOf(mark, "BeginInteract") == gun, "USE does not pick up the gun")
noShot(mark, "the gun")
gun:Destroy()
eyes.hold(0.5)

-- ── nothing there ───────────────────────────────────────────────────────────

mark = #sent
if DEVICE.touch then
	expect(useButton() == nil, "with nothing there the pad still says %s", prompt:getVerb())
	local ping = padButton("Ping") or padButton("Interact")
	if not ping then
		for _, each in buttons(playerGui.FL_Touch) do
			print("on the pad: " .. pathOf(each.object))
		end
	end
	expect(ping ~= nil, "PING is not back")
	if ping then
		tap(ping)
	end
else
	use(0.2)
end
eyes.hold(0.3)
print("nothing there: " .. tell(mark))
expect(not since(mark).BeginInteract, "it asks for something that is not there")
noShot(mark, "USE at nothing")

-- ── B on a controller leaves what is open and nothing else ──────────────────

local pause = Registry.find("PauseController")
if DEVICE.pad and pause then
	pad(KEY.ButtonSelect)
	eyes.hold(0.6)
	print("pause: " .. tostring(pause:isOpen()))
	SHOT("pause")
	expect(pause:isOpen(), "the pause sheet does not open with VIEW")
	mark = #sent
	pad(KEY.ButtonB)
	eyes.hold(0.8)
	expect(not pause:isOpen(), "B does not leave the pause sheet")
	expect(not since(mark).BeginInteract, "B leaves the sheet and uses something as well")
	print("B: " .. tell(mark))
end
if DEVICE.touch and pause then
	pause:open()
	eyes.hold(0.6)
	pause:close()
	eyes.hold(0.6)
	thumbs("after the pause sheet")
end
