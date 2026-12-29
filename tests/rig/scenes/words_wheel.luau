--[[
	words_wheel — the message wheel as a hand has it (UI/CalloutWheel, UI/CalloutController), with a thumb, a mouse or a
	controller: its eight lines without end marks, one chosen and said; ten seconds in which it opens dimmed, counts and
	says nothing, and is ready with the button still held; pings in between as quick as ever; a line Roblox did not let
	through, which costs no wait; and what the others see of a line. With a mouse there is a cursor, as behind a turret;
	locked=1 is the mouse of a fight.
]]

local eyes = loadchunk(readfile(CFG.here .. "/att_hud_eyes.luau"), "=eyes")()
menu()
guns()
round({ wave = 6, throwable = "Molotov", health = "Medkit", pills = "PainPills" })

local W = game:GetService("Workspace")
local KEY = Enum.KeyCode
local CalloutConfig = require(moduleAt("shared/Config/CalloutConfig"))
local WHEEL = require(moduleAt("shared/Config/UITheme")).Wheel
local root = me.Character.HumanoidRootPart
local eye = root.Position + V(0, 1.5, 0)
local mates = {}
for _, each in game:GetService("Players"):GetPlayers() do
	if each ~= me and each.Character then
		table.insert(mates, each)
		each.Character:PivotTo(CFrame.new(eye + V(#mates * 5 - 5, -1.5, -16)))
	end
end
eyes.look(eye, eye + V(0, 0, -20))
eyes.hold(7)

local screen = gui("FL_Wheel")
local middle = screen:FindFirstChild("Hub", true).Words
local function plate(index: number)
	return screen:FindFirstChild("Line" .. index, true)
end
local function hub(): string
	return (string.gsub(middle.Text, "\n", " "))
end
local function linesSent(): { any }
	local out = {}
	for _, one in sent do
		if one.name == "SendCallout" then
			table.insert(out, one)
		end
	end
	return out
end
local function pings(): number
	local count = 0
	for _, one in sent do
		count += if one.name == "PingLocation" then 1 else 0
	end
	return count
end
local function lit(index: number): boolean
	return plate(index):FindFirstChildOfClass("UIStroke").Thickness > 2.5
end
local function anyLit(): number
	for index = 1, 8 do
		if lit(index) then
			return index
		end
	end
	return 0
end

-- ── the button, and the hand that points ────────────────────────────────────

local mouse = game:GetService("UserInputService")
if CFG.extra.locked then
	mouse.MouseBehavior = Enum.MouseBehavior.LockCenter
end
local downX, downY = 0, 0
local function press()
	if DEVICE.touch then
		local button = nil
		for _, each in buttons(playerGui.FL_Touch) do
			if each.object.Name == "Ping" then
				button = each.object
			end
		end
		button = button or playerGui.FL_Touch:FindFirstChild("Interact", true)
		local ok, x, y = reaches(button, "PING")
		expect(ok, "PING cannot be pressed")
		downX, downY = x or 0, y or 0
		input.down(downX, downY)
	else
		input.keyDown(if DEVICE.pad then KEY.DPadLeft else KEY.Q)
	end
	step()
end
-- Toward a line, or 0 for the middle: where the thumb slides, how far the mouse goes, how the stick is pushed.
local function point(index: number)
	local around = (index - 1) / 8 * 2 * math.pi
	local x = if index == 0 then 0 else math.sin(around) * WHEEL.RadiusX
	local y = if index == 0 then 0 else -math.cos(around) * WHEEL.RadiusY
	local long = math.max(math.sqrt(x * x + y * y), 1)
	x, y = x / long, y / long
	if DEVICE.touch then
		input.move(downX + x * 60, downY + y * 60)
	elseif DEVICE.pad then
		input.stick(KEY.Thumbstick2, x, -y)
	else
		-- Where there is a cursor it is what points. A locked mouse only says how far it went, for one frame.
		local at = input.mouse
		if mouse.MouseBehavior == Enum.MouseBehavior.Default then
			local left, top, w, h = absolute(screen:FindFirstChild("Hub", true))
			input.move(ui.real(left + w / 2 + x * 170, top + h / 2 + y * 170))
		else
			input.move(at.X + x * 170, at.Y + y * 170)
		end
		step()
		input.moved = Vector2.zero
	end
	run(0.1)
end
local function letGo()
	if DEVICE.touch then
		input.up()
	else
		input.keyUp(if DEVICE.pad then KEY.DPadLeft else KEY.Q)
	end
	step(2)
	if DEVICE.pad then
		input.stick(KEY.Thumbstick2, 0, 0)
	elseif not DEVICE.touch and mouse.MouseBehavior == Enum.MouseBehavior.Default then
		-- Off the wheel again: a cursor that is already on a line when it opens has chosen nothing.
		input.move(ui.real(DEVICE.w / 2, DEVICE.h / 2))
	end
end

-- Every plate and the middle: on the glass, its words in it, and none over another.
local function whole(tag: string)
	local boxes = {}
	for index = 1, 8 do
		table.insert(boxes, plate(index))
	end
	table.insert(boxes, screen:FindFirstChild("Hub", true))
	for a, one in boxes do
		local x, y, w, h = absolute(one)
		-- A window that is higher than wide has no room for it beside the pad, and never had.
		if DEVICE.w > DEVICE.h then
			expect(
				x >= 0 and y >= 0 and x + w <= DEVICE.w and y + h <= DEVICE.h,
				"%s: %s is off the glass",
				tag,
				one.Name
			)
		end
		for b = a + 1, #boxes do
			local x2, y2, w2, h2 = absolute(boxes[b])
			expect(
				x + w <= x2 or x2 + w2 <= x or y + h <= y2 or y2 + h2 <= y,
				"%s: %s lies on %s",
				tag,
				one.Name,
				boxes[b].Name
			)
		end
	end
	for _, each in spills(screen) do
		expect(false, "%s: '%s' runs over its box", tag, tostring((each.object or each).Text))
	end
end

-- ── one line ────────────────────────────────────────────────────────────────

press()
run(0.5)
expect(screen.Enabled, "holding PING opens no wheel")
whole("ready")
for index, phrase in CalloutConfig.Phrases do
	expect(plate(index).Words.Text == phrase.label, "plate %d says %s", index, plate(index).Words.Text)
	expect(not string.find(plate(index).Words.Text, "[!%?%.]"), "plate %d has an end mark", index)
	expect(plate(index).BackgroundTransparency < 0.2, "plate %d is dim, and it is ready", index)
end
expect(string.find(hub(), "LET GO TO CANCEL", 1, true) ~= nil, "the middle says %s", hub())
SHOT("1_ready")
point(1)
expect(anyLit() == 1, "HELP is not lit, but %d", anyLit())
expect(hub() == "LET GO TO SAY IT", "the middle says %s", hub())
SHOT("2_lit")
local before, said = pings(), os.clock()
letGo()
run(0.1)
expect(#linesSent() == 1 and linesSent()[1].args[1] == 1, "%d lines were sent", #linesSent())
expect(pings() == before, "saying a line made a ping")
hear("Callout", { player = me, phrase = 1 })
run(0.3)
local caption = false
for _, each in eyes.all() do
	caption = caption or string.find(string.upper(each.text), "HELP$") ~= nil
	expect(
		not string.find(each.text, "HELP!", 1, true) and not string.find(each.text, "Help!", 1, true),
		"the old words"
	)
end
expect(caption, "my own line is not in the captions")
SHOT("3_said")

-- ── the ten seconds ─────────────────────────────────────────────────────────

-- A tap is a ping, within the clock the two have always shared.
press()
run(0.08)
letGo()
run(2)
expect(pings() == before + 1, "a tap after a line made %d pings", pings() - before)

press()
run(0.5)
whole("waiting")
local left = tonumber(string.match(hub(), "^NEXT LINE IN (%d+) SECONDS?$"))
expect(left ~= nil, "the middle says %s", hub())
expect(
	left and math.abs(left - (10 - (os.clock() - said))) <= 1.2,
	"it says %s, %.1f s after",
	tostring(left),
	os.clock() - said
)
SHOT("4_waiting")
point(3)
expect(anyLit() == 0, "line %d lights while none is ready", anyLit())
expect(plate(3).BackgroundTransparency > 0.5, "the plates look as if they were ready")
SHOT("5_waiting_pointed")
letGo()
run(0.5)
expect(#linesSent() == 1, "a line went out too soon")
expect(pings() == before + 1, "letting go of a wheel that waits made a ping")
expect(not screen.Enabled, "the wheel stays up")

-- And again, held until it is through: 1 SECOND, and then the line that is pointed at.
while os.clock() - said < 8.2 do
	run(0.1)
end
press()
run(0.3)
point(3)
local seen = {}
while string.find(hub(), "NEXT LINE", 1, true) and os.clock() - said < 14 do
	seen[hub()] = true
	run(0.05)
end
expect(seen["NEXT LINE IN 1 SECOND"], "it never said 1 SECOND")
expect(os.clock() - said >= 10 and os.clock() - said < 10.7, "it was ready after %.2f s", os.clock() - said)
run(0.25)
expect(anyLit() == 3, "AMMO HERE is not lit once it is ready, but %d", anyLit())
expect(plate(1).BackgroundTransparency < 0.2, "the plates did not come up")
SHOT("6_ready_again")
letGo()
run(0.1)
expect(#linesSent() == 2 and linesSent()[2].args[1] == 3, "%d lines were sent", #linesSent())
local apart = linesSent()[2].at - linesSent()[1].at
expect(apart >= 10.1, "%.2f s between two lines", apart)

-- ── Roblox did not let it through: it costs nothing ─────────────────────────

hear("Callout", { player = me, phrase = 3, refused = true })
hear("Notice", { text = CalloutConfig.NotSent, tone = "Warn", no = true })
run(0.4)
SHOT("7_not_sent")
local told = false
for _, each in eyes.all() do
	told = told or string.find(each.text, "NOT SENT", 1, true) ~= nil
	expect(not string.find(each.text, "Ammo here", 1, true), "a line that was not said is in the captions")
end
expect(told, "the player does not read that it was not sent")
run(1.6)
press()
run(0.5)
expect(
	not string.find(hub(), "NEXT LINE", 1, true),
	"the line that was not said has to be waited for: %s",
	hub()
)
point(7)
SHOT("8_after_not_sent")
letGo()
run(0.3)
expect(#linesSent() == 3 and linesSent()[3].args[1] == 7, "the next line does not go out")
hear("Notice", { text = CalloutConfig.NotAllowed, tone = "Warn", no = true })
run(0.4)
SHOT("9_not_allowed")
run(4)

-- An answer that is long on its way: the ten seconds are the server's.
hear("Callout", { player = me, phrase = 7 })
press()
run(0.4)
expect(hub() == "NEXT LINE IN 10 SECONDS", "after a late answer it says %s", hub())
letGo()
run(1)

-- ── what the others see ─────────────────────────────────────────────────────

hear("Callout", { player = mates[1], phrase = 7 })
hear("Callout", {
	player = mates[2],
	kind = "Item",
	label = "MEDKIT",
	glyph = "Heal",
	position = eye + V(-7, -1, -18),
})
run(0.5)
local chip, ping = false, false
for _, each in eyes.all() do
	chip = chip or each.text == "I NEED HEALING"
	ping = ping or string.find(each.text, "MEDKIT here$") ~= nil
	expect(not string.find(each.text, "here!", 1, true), "%s", each.text)
end
expect(chip, "no plate over the friend who said it")
SHOT("10_others")
-- The captions come one after the other.
for _ = 1, 40 do
	if ping then
		break
	end
	run(0.2)
	for _, each in eyes.all() do
		ping = ping or string.find(each.text, "MEDKIT here$") ~= nil
	end
end
SHOT("11_others_after")
expect(ping, "the ping's caption is not MEDKIT here")
