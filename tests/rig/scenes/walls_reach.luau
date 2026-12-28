--[[
	walls_reach — what the prompt offers and what it does not (Util/ReachClear), and what it says when a press or a hold
	came to nothing. A medkit in the next room, on a table, in a shelf with a solid hull, under a low ceiling; a friend
	behind a wall, a car, a railing, up the stairs and on a ledge; each beside the crosshair and under it. Then the used
	crate, the book with no weapon in hand, the hold that broke off, an empty place in the hotbar, and the server's word.

	In a copy of the tree with the switches of GameConfig.Interaction off it asks for the game as it was before.
]]

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local LA, PICKUP, CRATE = Attributes.Loadout, Attributes.Pickup, Attributes.Crate
local rule = require(moduleAt("shared/Config/GameConfig")).Interaction
local AudioConfig = require(moduleAt("shared/Config/AudioConfig"))
local walls, words = rule.WallsClient == true, rule.SayWhy == true
local STARE = rule.WallStare or 2
local refusedId = AudioConfig.pickId(AudioConfig.UI.Refused or AudioConfig.UI.MenuBack)
print("walls " .. (if walls then "on" else "off") .. ", words " .. (if words then "on" else "off"))

menu()
round({ wave = 3, mates = 1 })
me:SetAttribute(PA.State, "Healthy")
local Prompt, Input = Registry.find("PromptController"), Registry.find("InputController")
local mate
for _, each in game:GetService("Players"):GetPlayers() do
	mate = if each ~= me then each else mate
end
local root = me.Character.HumanoidRootPart
local camera = Workspace.CurrentCamera
local EYES = V(0, 4.6, 0)
local prompt = playerGui.FL_Prompt.Scaled.Prompt

local built = {}
local function build(name, size, at)
	local part = P.part(name, size, at)
	table.insert(built, part)
	return part
end
local function clear()
	for _, each in built do
		each:Destroy()
	end
	table.clear(built)
end
local function thing(itemId, slot, at)
	local part = build(itemId, V(1, 0.6, 1), at)
	part.CanCollide = false
	part:SetAttribute(PICKUP.Slot, slot)
	part:SetAttribute(PICKUP.ItemId, itemId)
	return part
end
local aim = V(1, 0, 0)
local function look(seconds, at)
	aim = at or aim
	for _ = 1, math.ceil(seconds * 30) do
		camera.CFrame = CFrame.lookAt(EYES, aim)
		step(1)
	end
end
local function offers(): string
	return if prompt.Visible then prompt.Text.ContentText or prompt.Text.Text else ""
end
local function verb(): string
	return Prompt:getVerb()
end
--[[ Beside the crosshair: over the thing's head and to the side, and still inside the cone of what is near. ]]
local function beside(at)
	look(0.6, at + V(0, 3.4, 2.6))
end
local function stand(player, at)
	player.Character:PivotTo(CFrame.new(at))
end
stand(me, V(0, 3, 0))
stand(mate, V(-100, 3, 0))

-- ── things ──
local near = V(5, 0.4, 0)
thing("Medkit", "Health", near)
beside(near)
expect(verb() == "TAKE", "a medkit in the open, beside the crosshair (%s)", verb())
build("Wall", V(1, 12, 30), V(3, 6, 0))
look(0.4)
expect((verb() == "TAKE") ~= walls, "through a wall it is %s", if walls then "not offered" else "offered")
SHOT("wall")
look(0.6, near)
expect((verb() == "TAKE") ~= walls, "nor when the crosshair is on the wall before it (%s)", verb())
look(STARE + 0.4, near)
expect(verb() == "TAKE", "whoever looks straight at it for %d seconds is offered it", STARE)
beside(near)
expect((verb() == "TAKE") ~= walls, "and not any more once they look away")
clear()

for _, case in
	{
		{ "on a table", V(4, 3.3, 0), { V(4, 3, 4), V(4, 1.5, 0) } },
		{ "in a shelf with a solid hull", V(4, 2, 0), { V(3, 7, 4), V(4, 3.5, 0) } },
		{
			"in an open box",
			V(4, 0.6, 0),
			{ V(0.2, 1.6, 3), V(2.6, 0.8, 0) },
			{ V(0.2, 1.6, 3), V(5.4, 0.8, 0) },
		},
		{ "under a low ceiling", V(4, 0.4, 0), { V(12, 1, 12), V(4, 6.3, 0) } },
		{
			"on the lower board of a rack",
			V(5, 1, 0),
			{ V(2, 0.3, 4), V(5, 0.5, 0) },
			{ V(2, 0.3, 4), V(5, 2.4, 0) },
		},
	}
do
	thing("Medkit", "Health", case[2])
	for i = 3, #case do
		build("Solid", case[i][1], case[i][2])
	end
	beside(case[2])
	expect(verb() == "TAKE", "%s, beside the crosshair", case[1])
	look(0.5, case[2])
	expect(verb() == "TAKE", "%s, looked at", case[1])
	clear()
end

-- Two at once: the nearer one behind the wall does not hide the one that is there.
thing("Medkit", "Health", V(4.5, 0.4, -2))
local there = thing("PainPills", "Pills", V(4, 0.4, 3))
build("Wall", V(1, 12, 4), V(3, 6, -2))
look(0.6, V(5, 3.4, 1))
expect(Prompt:getTarget() == there or not walls, "the one that can be reached is offered")
clear()

-- A lamp's box in the next room says nothing either, but under the crosshair a thing is always there.
thing("Medkit", "Health", V(4, 3, 0))
build("Wall", V(1, 12, 30), V(3, 6, 15.6))
look(0.5, V(4, 3, -0.2))
expect(verb() == "TAKE", "with one corner in sight and the crosshair on it")
clear()

-- ── people ──
mate:SetAttribute(PA.State, "Incapacitated")
local function lies(at)
	mate.Character:PivotTo(CFrame.new(at) * CFrame.Angles(math.rad(90), 0, 0))
end
for _, case in
	{
		{ "in the open", V(7, 0.8, 0), true },
		{ "behind a wall", V(7, 0.8, 0), not walls, { V(1, 14, 30), V(4, 7, 0) } },
		{ "behind a car", V(8, 0.8, 0), true, { V(4, 5, 12), V(4, 2.5, 0) } },
		{ "behind a railing", V(7, 0.8, 0), true, { V(0.4, 4, 30), V(3.5, 2, 0) } },
		{
			"up the stairs",
			V(10, 6.8, 0),
			true,
			{ V(3, 2, 8), V(3.5, 1, 0) },
			{ V(3, 4, 8), V(6.5, 2, 0) },
			{ V(6, 6, 8), V(11, 3, 0) },
		},
	}
do
	lies(case[2])
	for i = 4, #case do
		build("Solid", case[i][1], case[i][2])
	end
	look(0.6, case[2] + V(0, 1, 5))
	expect((verb() == "REVIVE") == case[3], "a friend %s: '%s'", case[1], verb())
	clear()
end
lies(V(7, -2, 0))
mate:SetAttribute(PA.State, "LedgeHanging")
build("Ledge", V(1, 14, 30), V(4, 7, 0))
look(0.6, V(7, 1, 4))
expect(verb() == "PULL UP", "one who hangs from a ledge is behind it, and is got up (%s)", verb())
clear()

-- ── words ──
local played = {}
local UiSound = require(moduleAt("client/UI/UiSound"))
local function heard(): number
	local count = 0
	for _, each in game:GetService("SoundService"):GetDescendants() do
		if each:IsA("Sound") and each.SoundId == refusedId and each.IsPlaying then
			if each.PlaybackSpeed < 0.9 then
				count += 1
			end
		end
	end
	return count
end
expect(UiSound ~= nil and #played == 0, "there is a voice for it")

-- A crate that was used.
mate:SetAttribute(PA.State, "Healthy")
stand(mate, V(-100, 3, 0))
local crate = build("Ammo Crate 1", V(3, 2, 2), V(5, 1, 0))
crate.CanCollide = false
crate:SetAttribute(CRATE.Spent, true)
crate:SetAttribute(CRATE.RespawnAt, Workspace:GetServerTimeNow() + 94.6)
CollectionService:AddTag(crate, require(moduleAt("shared/Config/MapConfig")).AmmoCrates.Tag)
look(0.6, V(5, 1, 0))
local function text(): string
	return string.gsub(if prompt.Visible then prompt.Text.Text else "", "<[^>]+>", "")
end
if words then
	expect(
		string.match(text(), "^EMPTY · BACK IN 9%d$") ~= nil,
		"a used crate says when it is one again ('%s')",
		text()
	)
	expect(not prompt.Tap.Visible and verb() == "", "and there is nothing to press")
	SHOT("crate")
	crate:SetAttribute(CRATE.RespawnAt, 0)
	look(0.4)
	expect(text() == "EMPTY", "without a time it is only empty ('%s')", text())
	-- Something else to do there comes first.
	thing("Medkit", "Health", V(4, 0.4, 2))
	look(0.6, V(5, 3, 1.4))
	expect(verb() == "TAKE", "and a medkit beside it comes before that")
else
	expect(text() == "", "a used crate says nothing ('%s')", text())
end
clear()

-- A boss's book, with a medkit in hand.
local id = require(moduleAt("shared/Enums")).Enchant.Ember
local book = build("Book", V(1, 1, 1), V(5, 3, 0))
book.CanCollide = false
book:SetAttribute(Attributes.EnchantBook.Id, id)
CollectionService:AddTag(book, Attributes.EnchantBookTag)
me:SetAttribute(LA.HealthItemId, "Medkit")
me:SetAttribute(LA.ActiveSlot, "Health")
look(0.6, V(5, 3, 0))
local function asked(remote: string): number
	local count = 0
	for _, each in sent do
		count += if each.name == remote then 1 else 0
	end
	return count
end
local function use()
	if DEVICE.touch then
		tap(prompt.Tap)
	elseif DEVICE.pad then
		pad(Enum.KeyCode.ButtonX)
	else
		key(Enum.KeyCode.E)
	end
end
if verb() == "TAKE" then
	local before = asked("BeginInteract")
	Input:raise(Input.Action.Interact, true)
	step(2)
	local turned = prompt.Loses.Rotation ~= 0
	Input:raise(Input.Action.Interact, false)
	expect((asked("BeginInteract") == before) == words, "with a medkit in hand nothing is asked")
	if words then
		expect(turned, "the small line jolts")
		expect(heard() == 1, "with one sound")
		look(0.6)
		expect(prompt.Loses.Rotation == 0, "and is straight again")
		SHOT("book")
	end
	me:SetAttribute(LA.ActiveSlot, "Primary")
	look(0.4)
	Input:raise(Input.Action.Interact, true)
	step(1)
	Input:raise(Input.Action.Interact, false)
	expect(asked("BeginInteract") > before, "with a gun it is")
else
	expect(false, "the book is offered (%s, %s)", tostring(id), text())
end
clear()
look(1)

-- A hold that broke off, and the next press that takes its place at once.
mate:SetAttribute(PA.State, "Incapacitated")
lies(V(7, 0.8, 0))
look(0.6, V(7, 0.8, 0))
expect(verb() == "REVIVE", "a friend to get up (%s)", verb())
local function begin()
	hear("InteractPromptChanged", {
		visible = true,
		verb = "Revive",
		subject = mate.Name,
		duration = 5,
		player = mate,
		elapsed = 0,
	})
	look(1)
end
for _, why in { "Far", "Hit" } do
	begin()
	expect(string.find(text(), "REVIVING", 1, true) ~= nil, "it runs ('%s')", text())
	hear("InteractPromptChanged", { visible = false, why = if words then why else nil })
	look(0.2)
	if words then
		local said = if why == "Far" then "TOO FAR AWAY" else "STOPPED BY A HIT"
		expect(text() == said, "'%s' where the words were ('%s')", said, text())
		expect(prompt.Progress.Visible, "with its bar")
		SHOT("broke_" .. why)
		if why == "Hit" then
			local before = asked("BeginInteract")
			if DEVICE.touch then
				expect(prompt.Tap.Visible, "and it can be pressed again at once")
			end
			use()
			look(0.1)
			expect(asked("BeginInteract") > before, "the press goes up")
			expect(text() ~= said, "and the words are gone ('%s')", text())
		else
			look(1.2)
		end
	end
	expect(string.find(text(), "REVIVE", 1, true) ~= nil, "then it is a prompt again ('%s')", text())
end
begin()
expect(
	prompt.Progress.Fill.BackgroundColor3 ~= require(moduleAt("shared/Config/UITheme")).Color.Danger,
	"a new one is not red"
)
hear("InteractPromptChanged", { visible = false })
look(0.2)
expect(
	string.find(text(), "REVIVE", 1, true) ~= nil,
	"let go of by hand there is no word about it ('%s')",
	text()
)
-- What broke off with nothing left to press is no button: a thumb there turns the view.
begin()
mate:SetAttribute(PA.State, "Healthy")
stand(mate, V(-100, 3, 0))
hear("InteractPromptChanged", { visible = false, why = if words then "Far" else nil })
look(0.3)
if words then
	expect(not (prompt.Visible and prompt.Tap.Visible), "and with nobody there any more it is no button")
end
begin()
me:SetAttribute(PA.State, "Incapacitated")
hear("InteractPromptChanged", { visible = false, why = if words then "Hit" else nil })
look(0.3)
expect(
	string.find(text(), "STOPPED", 1, true) == nil,
	"nobody on the floor is told what they know ('%s')",
	text()
)
me:SetAttribute(PA.State, "Healthy")
look(1.5)

-- The hotbar's empty place, and the server's no.
me:SetAttribute(LA.PillItemId, "")
local tile
for _, each in playerGui.FL_Hud:GetDescendants() do
	if each.Name == "Pills" and each:IsA("Frame") and each:FindFirstChild("Tap") then
		tile = each
	end
end
expect(tile ~= nil, "the tile is found")
if tile then
	if DEVICE.touch then
		tap(tile.Tap)
	else
		key(Enum.KeyCode.Five)
	end
	step(1)
	expect((tile.Rotation ~= 0 or heard() == 1) == words, "an empty place jolts")
	SHOT("tile")
	look(1)
	expect(tile.Rotation == 0, "and is straight again")
end
hear("Notice", { text = "THERE IS A WALL IN BETWEEN", tone = "Warn", no = true })
look(0.1)
expect((heard() == 1) == words, "the server's no has its sound")
SHOT("no")

-- With REDUCE MOTION on nothing turns: only the edge goes red.
if tile and words then
	local Motion = require(moduleAt("client/UI/UiMotion"))
	local red = require(moduleAt("shared/Config/UITheme")).Color.Danger
	look(1)
	Motion.setReduced(true)
	if DEVICE.touch then
		tap(tile.Tap)
	else
		key(Enum.KeyCode.Five)
	end
	step(1)
	local edge = tile:FindFirstChildWhichIsA("UIStroke", true)
	expect(tile.Rotation == 0, "nothing turns with less motion (%.1f)", tile.Rotation)
	expect(edge ~= nil and edge.Color == red, "but the edge is red")
	look(1)
	expect(edge ~= nil and edge.Color ~= red, "and as it was a moment later")
	Motion.setReduced(false)
end
