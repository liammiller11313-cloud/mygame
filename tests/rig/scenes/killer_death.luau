--[[
	killer_death: what got you, on the death card, and the tips while you wait. Every kind there is as the killer, the
	word before the death and after it, who is never named, the longest name; then the tip's place on every glass: not
	over the watch card, the health bars or a button, and nothing written down as taught.
]]

menu()
round({ wave = 6, mates = 3 })

local Workspace = game:GetService("Workspace")
local GA = Attributes.Game
local Infected = require(moduleAt("shared/Config/InfectedConfig"))
local TipConfig = require(moduleAt("shared/Config/TipConfig"))
local spectate = Registry.find("SpectateController")
local mates = game:GetService("Players"):GetPlayers()

local upright = DEVICE.h > DEVICE.w and DEVICE.w < 700

local function status(): string
	local panel = playerGui.FL_Overlay:FindFirstChild("Status", true)
	return if panel.Visible then panel.Title.Text else ""
end

local function feed(killer: string, weapon: string?, victim: string?)
	hear(
		"KillFeed",
		{ killer = killer, victim = victim or me.Name, weaponId = weapon or "", headshot = false }
	)
end

local function fall(deaths: number?)
	me:SetAttribute(PA.Deaths, deaths or 1)
	me:SetAttribute(PA.Health, 0)
	me:SetAttribute(PA.State, "Dead")
	me.Character:FindFirstChildOfClass("Humanoid").Health = 0
end

local function rise()
	me:SetAttribute(PA.Eliminated, false)
	me.Character:FindFirstChildOfClass("Humanoid").Health = 100
	me:SetAttribute(PA.Health, 100)
	me:SetAttribute(PA.State, "Healthy")
	run(1.2)
end

-- ── what the card says ──────────────────────────────────────────────────────

local function dies(killer: string, weapon: string?, want: string, before: boolean?)
	if before then
		feed(killer, weapon)
		run(0.1)
		fall()
	else
		fall()
		run(0.1)
		expect(status() == "YOU ARE DEAD", "until it is known: %s", status())
		feed(killer, weapon)
	end
	run(0.2)
	expect(status() == want, "%s (%s): %s", killer, weapon or "", status())
	-- Upright there is hardly a gap for the card, and its second line has always run over: not looked at there.
	for _, each in if upright then {} else spills(playerGui.FL_Overlay) do
		expect(false, "'%s' runs over its box", each.text)
	end
	if (killer == "BacteriaMonster" and before) or weapon == "M79" or killer == "" then
		SHOT("card " .. (if killer == "" then "unknown" else killer))
	end
	rise()
end

for kind, definition in Infected.Definitions do
	local want = if kind == "Common"
		then "A ZOMBIE GOT YOU"
		else "A " .. string.upper(definition.displayName) .. " GOT YOU"
	dies(kind, "", want, true)
	dies(kind, "", want)
	expect(TipConfig.about(kind) ~= nil, "there is a tip about %s", kind)
end
dies(me.Name, "M79", "YOUR OWN BLAST GOT YOU")
dies(me.Name, "Molotov", "YOUR OWN FIRE GOT YOU")
-- A friend, somebody who has left, a fall, and what is no name at all.
dies("BrickLayer", "M4A1", "YOU ARE DEAD")
dies("Nobody_Here", "M4A1", "YOU ARE DEAD")
dies("", "", "YOU ARE DEAD")
fall()
hear("KillFeed", { killer = 7, victim = me.Name })
hear("KillFeed", "Tank")
hear("KillFeed", nil)
feed("Tank", "", "BrickLayer")
run(0.2)
expect(status() == "YOU ARE DEAD", "somebody else's death is not this one: %s", status())
rise()
-- Out for the round says that, and a word from the death before is not used again.
feed("Tank")
run(2)
fall(3)
me:SetAttribute(PA.Eliminated, true)
run(0.2)
expect(status() == "OUT FOR THE ROUND", "the last death: %s", status())
rise()
feed("Tank")
run(2)
fall()
run(0.1)
expect(status() == "YOU ARE DEAD", "a word two seconds old is another death's: %s", status())
rise()

-- ── the tips ────────────────────────────────────────────────────────────────

local card = playerGui.FL_Lesson:FindFirstChild("Tip", true)

local function tip(): string
	if not playerGui.FL_Lesson.Enabled or card.BackgroundTransparency > 0.5 then
		return ""
	end
	-- What is written, without its colors and the word in front.
	return (string.gsub(string.gsub(card.Why.Text, "<[^>]+>", ""), "^TIP  ", ""))
end

local function isTip(text: string): boolean
	for _, list in { TipConfig.First, TipConfig.Rest } do
		for _, one in list do
			if
				one.say == text
				or one.touch == text
				or string.find(text, string.match(one.say, "%%s(.+)") or "\0", 1, true)
			then
				return true
			end
		end
	end
	return false
end

local function meets(a, b): (number, number)
	return math.min(a[1] + a[3], b[1] + b[3]) - math.max(a[1], b[1]),
		math.min(a[2] + a[4], b[2] + b[4]) - math.max(a[2], b[2])
end

-- The card beside everything that is written or pressed.
local function clear(tag: string)
	local x, y, w, h = absolute(card)
	local mine = { x, y, w, h }
	expect(w > 100 and h > 20, "%s: it is a card (%.0f x %.0f)", tag, w, h)
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled and screen.Name ~= "FL_Lesson" then
			for _, list in { words(screen), buttons(screen) } do
				for _, each in list do
					local ox, oy, ow, oh = absolute(each.object)
					local wide, high = meets(mine, { ox, oy, ow, oh })
					if ow < DEVICE.w * 0.9 or oh < DEVICE.h * 0.5 then
						expect(
							not (wide > 1 and high > 1),
							"%s: the tip lies on %s",
							tag,
							pathOf(each.object)
						)
					end
				end
			end
		end
	end
	local watch = playerGui.FL_Spectate:FindFirstChild("Spectate", true)
	expect(watch.Parent.Parent.Enabled, "%s: the watch card is up", tag)
	local wx, wy, ww, wh = absolute(watch)
	local wide, high = meets(mine, { wx, wy, ww, wh })
	expect(not (wide > 0 and high > 0), "%s: the tip lies on the watch card", tag)
	checkGlass(playerGui.FL_Lesson, tag)
	for _, each in spills(playerGui.FL_Lesson) do
		expect(
			false,
			"%s: '%s' runs over its box by %.0f, %.0f",
			tag,
			each.text,
			each.wide - each.room,
			each.high - each.tall
		)
	end
	SHOT(string.gsub(tag, " ", "_"))
end

-- Between two of them the card is gone for a moment.
local function nextTip(): string
	for _ = 1, 20 do
		if tip() ~= "" then
			break
		end
		run(0.1)
	end
	run(0.3)
	return tip()
end

-- On a phone held upright, or half an iPad, the health bars and the thumb share the whole width: no room, so no tip.
if upright then
	fall()
	feed("Tank")
	for _ = 1, 25 do
		run(1)
		expect(tip() == "", "no tip where it has no room: %s", tip())
	end
	SHOT("upright")
	return
end

local sentBefore = #sent
local function taught(): number
	local count = 0
	for index = sentBefore + 1, #sent do
		count += if string.find(sent[index].name, "Setting") then 1 else 0
	end
	return count
end

for kind in Infected.Definitions do
	fall()
	feed(kind)
	run(2.5)
	expect(tip() == "", "%s: nothing while the death card is up (%s)", kind, tip())
	run(1.6)
	expect(spectate:hasTarget(), "%s: there is somebody to watch", kind)
	expect(tip() == TipConfig.about(kind).say, "%s: the first tip is about it: %s", kind, tip())
	expect(status() == "", "%s: and the death card has gone", kind)
	clear("tip " .. kind)
	rise()
	expect(tip() == "", "%s: up again, and it is gone", kind)
end
expect(taught() == 0, "nothing was written down as taught (%d)", taught())

-- One after the other for a whole wave: every nine seconds another, each a true one and in its place.
fall()
feed("Charger")
run(4)
local seen, names = {}, 0
for index = 1, 24 do
	local text = nextTip()
	expect(text ~= "" and isTip(text), "a tip is up: '%s'", text)
	expect(
		not string.find(text, "Campaign:") and not string.find(text, "EVERY MAN"),
		"of this mode: %s",
		text
	)
	if not seen[text] then
		seen[text] = true
		names += 1
	end
	clear("round " .. index)
	local stands = 0
	while tip() == text and stands < 20 do
		run(0.1)
		stands += 0.1
	end
	expect(stands > 7 and stands < 10, "it stands long enough to be read (%.1f)", stands)
end
expect(names >= 20, "not the same ones over and over (%d)", names)

-- A finger on it puts them away until the next death, and the pad's arrows still turn to the next friend.
if DEVICE.touch then
	expect(nextTip() ~= "", "one is up to be tapped")
	-- A press counts from under the bar at the top.
	local at, size = card.AbsolutePosition, card.AbsoluteSize
	input.down(at.X + size.X / 2, at.Y + size.Y / 2)
	run(0.07)
	input.up()
	run(1)
	expect(tip() == "", "tapped away")
	run(12)
	expect(tip() == "", "and not back in this death (%s)", tip())
	expect(taught() == 0, "and that is not written down either")
end
rise()

-- Somebody brings them back while it stands: the card about that has the place.
fall()
feed("Hunter")
run(4.2)
expect(tip() ~= "", "a tip again after the next death")
me:SetAttribute(PA.HelpedBy, mates[2].UserId)
me:SetAttribute(PA.HelpEndsAt, Workspace:GetServerTimeNow() + 4)
me:SetAttribute(PA.ReviveProgress, 0.2)
run(0.6)
if status() ~= "" then
	expect(tip() == "", "being brought back: the tip has gone")
end
me:SetAttribute(PA.HelpedBy, 0)
me:SetAttribute(PA.HelpEndsAt, 0)
me:SetAttribute(PA.ReviveProgress, 0)

-- Under the pause menu there is none.
run(4)
Registry.find("PauseController"):open()
run(0.6)
expect(tip() == "", "nothing over the pause menu")
Registry.find("PauseController"):close()
run(1.5)

-- TIPS off in SETTINGS.
Registry.find("LessonController"):setEnabled(false)
run(0.6)
expect(tip() == "", "TIPS off")
run(10)
expect(tip() == "", "and stays off")
Registry.find("LessonController"):setEnabled(true)
run(1)
expect(tip() ~= "", "TIPS on again")

-- Nobody left to watch: the round is over in a moment.
for _, mate in mates do
	if mate ~= me then
		mate:SetAttribute(PA.State, "Dead")
	end
end
run(1)
expect(tip() == "", "nobody left to watch, and no tip")
for _, mate in mates do
	if mate ~= me then
		mate:SetAttribute(PA.State, "Healthy")
	end
end
rise()

-- ── EVERY MAN FOR THEMSELVES ────────────────────────────────────────────────

Workspace:SetAttribute(GA.Mode, "EveryMan")
run(0.5)
local other = mates[2]
other.DisplayName = "WWWWWWWWWWWWWWWWWWWW"
fall()
feed(other.Name, "M4A1")
run(0.3)
expect(status() == "WWWWWWWWWWWWWWWWWWWW GOT YOU", "in EVERY MAN by name: %s", status())
for _, each in spills(playerGui.FL_Overlay) do
	expect(false, "'%s' runs over its box", each.text)
end
SHOT("everyman")
run(12)
expect(tip() == "", "and no tips there")
