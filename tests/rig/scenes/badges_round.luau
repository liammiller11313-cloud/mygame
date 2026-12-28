--[[
	badges_round — a badge earned in the middle of a round: the card stands where nothing else does, on every screen,
	and keeps off when there is something more pressing.
]]

menu()
round({ wave = 3 })
local Card = Registry.find("BadgeController")
local card = gui("FL_BadgeCard")

local function wait(what: () -> boolean, most: number): number
	local from = E.S.now
	while E.S.now - from < most and not what() do
		step()
	end
	return E.S.now - from
end
local function up(): boolean
	return Card:isUp()
end
local function down(): boolean
	return not Card:isUp()
end

-- What there is to read or press on every other screen, and the crosshair, against the card.
local function alone(tag: string)
	local rect
	for _, piece in pieces(card) do
		if piece.object.Name == "Card" then
			rect = seen(piece)
		end
	end
	expect(rect ~= nil, "%s: the card can be seen", tag)
	if not rect then
		return
	end
	local function off(r, what: string)
		local wide = math.min(rect[3], r[3]) - math.max(rect[1], r[1])
		local high = math.min(rect[4], r[4]) - math.max(rect[2], r[2])
		expect(not (wide > 1 and high > 1), "%s: the card lies on %s by %.0f x %.0f", tag, what, wide, high)
	end
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled and screen ~= card then
			for _, each in words(screen) do
				off(each.rect, pathOf(each.object) .. " '" .. each.object.Text .. "'")
			end
			for _, each in buttons(screen) do
				off(each.rect, pathOf(each.object))
			end
		end
	end
	local x, y = DEVICE.w / 2, DEVICE.h / 2
	off({ x - 20, y - 20, x + 20, y + 20 }, "the crosshair")
end

hear("BadgeEarned", { ids = { "Lifeline" }, before = false })
if DEVICE.w < 700 then
	-- Half a tablet, a phone held upright and the smallest one there is: no room among the bars and the buttons.
	run(8)
	expect(not up() and Card:waiting() == 1, "with no room for it, it waits")
	SHOT("no_room")
	game:GetService("Workspace"):SetAttribute(Attributes.Game.RoundState, "Lobby")
	me:SetAttribute(PA.State, "Spectating")
	Registry.find("MainMenuController"):open()
	wait(up, 12)
	expect(up(), "for the menu")
	return
end
wait(up, 8)
run(0.9)
expect(up(), "it comes up in a round")
alone("wave")
checkGlass(card, "round")
expect(#buttons(card) == 0, "nothing on it takes a press")
SHOT("wave")
wait(down, 8)

-- With something to take in front of them, and the longest sentence.
hear("InteractPromptChanged", { visible = true, verb = "TAKE", subject = "MEDKIT", duration = 0 })
hear("BadgeEarned", { ids = { "FirstNight" }, before = false })
wait(up, 8)
run(0.9)
alone("prompt")
SHOT("prompt")
wait(down, 8)
hear("InteractPromptChanged", { visible = false })

-- Down: it waits, and it is there again once they are up.
me:SetAttribute(PA.State, "Incapacitated")
run(0.3)
hear("BadgeEarned", { ids = { "BigGame" }, before = false })
run(6)
expect(not up(), "nothing while they are down")
me:SetAttribute(PA.State, "Hurt")
me:SetAttribute(PA.Health, 30)
wait(up, 8)
expect(up(), "and then it comes")
-- And somebody who goes down under it has it later.
run(0.6)
me:SetAttribute(PA.State, "Incapacitated")
run(0.4)
expect(not up(), "it gives way when they go down")
me:SetAttribute(PA.State, "Hurt")
wait(up, 8)
expect(up(), "hardly read, it comes again")
wait(down, 8)

-- The big one is for the menu.
hear("BadgeEarned", { ids = { "FirstNight", "FirstLight" }, before = true })
run(8)
expect(not up() and Card:waiting() == 1, "the card of everything before waits for the menu")

-- Reduce Motion: it is simply there.
Registry.find("SettingsController"):set("reduceMotion", true)
hear("BadgeEarned", { ids = { "LootRoom" }, before = false })
run(3)
expect(not up(), "and holds up those behind it")
