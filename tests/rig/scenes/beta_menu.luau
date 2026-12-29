--[[
	beta_menu — the strip at the top of the menu that says Beta is coming (UI/LastCall): what it says on which day, that
	it lies on nothing and nothing on it on this screen, that a press unfolds the rest and any other folds it again, who
	does not see it, and that it is gone while anything else has something to say.

	Run on every device. pictures='{"rbxthumb://type=BadgeIcon&id=2263056331576456&w=150&h=150":"/a.png"}' draws the
	badge as it is on Roblox.
]]

local Config = require(moduleAt("shared/Config/BetaConfig"))
local WHO = { badges = { AlphaSurvivor = true } }
local DAY = 86400

local Menu = menu({ rounds = 40, extra = WHO })
run(2)
local screen = gui("FL_MainMenu")
local strip, rest = screen:FindFirstChild("LastCall", true), screen:FindFirstChild("LastCallRest", true)
if not expect(strip ~= nil and rest ~= nil, "the strip is made") then
	return
end
local title = strip:FindFirstChild("Title", true)
local kicker = screen:FindFirstChild("Kicker", true)

local function rect(object)
	local x, y, w, h = absolute(object)
	return { x, y, x + w, y + h }
end
local function over(a, b): boolean
	return a[1] < b[3] - 1 and b[1] < a[3] - 1 and a[2] < b[4] - 1 and b[2] < a[4] - 1
end
local function shown(object): boolean
	local at = object
	while at and at ~= screen do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		end
		at = at.Parent
	end
	return screen.Enabled
end
local function till(what: () -> boolean, most: number): boolean
	for _ = 1, math.ceil(most * 10) do
		if what() then
			return true
		end
		run(0.1)
	end
	return what()
end

-- The paper of it, not what a thumb may hit beside that, against all that is read or pressed on the menu.
local function clear(tag: string)
	local mine = rect(strip.Paper)
	for _, name in { "FL_MainMenu", "FL_PeopleButton" } do
		local other = playerGui:FindFirstChild(name)
		if not other or not other.Enabled then
			continue
		end
		for _, list in { buttons(other), words(other) } do
			for _, entry in list do
				local object = entry.object
				if object == strip or object:IsDescendantOf(strip) or object:IsDescendantOf(rest) then
					continue
				end
				-- Where its letters are, and not all of its box: the credit's is half the screen wide.
				local at = table.clone(entry.rect)
				if object:IsA("TextLabel") and object.TextXAlignment == Enum.TextXAlignment.Left then
					at[3] = math.min(at[3], at[1] + object.TextBounds.X)
				elseif object:IsA("TextLabel") and object.TextXAlignment == Enum.TextXAlignment.Right then
					at[1] = math.max(at[1], at[3] - object.TextBounds.X)
				end
				expect(not over(mine, at), "%s: the strip lies on %s", tag, object:GetFullName())
			end
		end
	end
	expect(
		mine[1] >= 0 and mine[2] >= 0 and mine[3] <= DEVICE.w and mine[4] <= DEVICE.h,
		"%s: it is on the glass",
		tag
	)
	-- Its words are inside it.
	for _, entry in spills(screen) do
		if entry.object:IsDescendantOf(strip) or entry.object:IsDescendantOf(rest) then
			expect(false, "%s: %q runs over its box", tag, entry.object.Text)
		end
	end
end
local function days(left: number?)
	Config.At = if left then workspace:GetServerTimeNow() + left * DAY else nil
	run(0.4)
end

-- ── what it says ────────────────────────────────────────────────────────────

expect(shown(strip), "it is there")
expect(title.Text == "BETA IS COMING", "without a day (%s)", title.Text)
clear("no day")
SHOT("no_day")
for _, each in
	{
		{ 20, "BETA IS COMING" },
		{ 14, "BETA IN 14 DAYS" },
		{ 4.5, "BETA IN 5 DAYS" },
		{ 1.01, "BETA IN 2 DAYS" },
		{ 0.4, "LAST DAY OF ALPHA" },
		{ -0.1, "BETA IS COMING" },
	}
do
	days(each[1])
	expect(title.Text == each[2], "%s days before it says %s (%s)", tostring(each[1]), each[2], title.Text)
	clear(each[2])
	if each[1] == 0.4 then
		SHOT("last_day")
	end
end
days(4.5)
SHOT("days")
checkGlass(screen, "menu")
if DEVICE.w > DEVICE.h then
	checkFingers(screen, "menu")
end
print(
	string.format(
		"%s, the credit %s",
		if strip.Active then "short" else "whole",
		if kicker.Visible then "stays" else "is away"
	)
)

-- ── the rest of it ──────────────────────────────────────────────────────────

if not strip.Active then
	expect(shown(strip:FindFirstChild("What", true)), "all of it is on the strip")
	expect(shown(strip:FindFirstChild("Stamp", true)), "with YOU HAVE IT")
	-- Somebody who has not got it, which on this day is nobody but a profile that could not be read.
	who({ extra = {} })
	run(0.5)
	expect(not shown(strip:FindFirstChild("Stamp", true)), "and without, for whoever has not")
	clear("without the stamp")
	SHOT("without")
	who({ extra = WHO })
	run(0.5)
else
	local function unfold(tag: string)
		tap(strip)
		run(0.4)
		expect(shown(rest), "%s: a press unfolds the rest", tag)
	end
	unfold("once")
	expect(rest:FindFirstChild("Title", true).Text == "BETA IN 5 DAYS", "the day is on it")
	expect(shown(rest:FindFirstChild("Stamp", true)), "and YOU HAVE IT")
	checkGlass(screen, "unfolded")
	clear("unfolded")
	for _, entry in buttons(playerGui.FL_PeopleButton) do
		expect(not over(rect(rest.Paper), entry.rect), "it is clear of the button for who is here")
	end
	SHOT("unfolded")
	tap(rest)
	run(0.3)
	expect(not shown(rest) and shown(strip), "a press on it folds it")
	unfold("twice")
	tap(strip)
	run(0.3)
	expect(not shown(rest), "and one on the strip")
	unfold("three times")
	key(Enum.KeyCode.Backspace)
	run(0.3)
	expect(not shown(rest) and Menu:page() == "Root", "and BACKSPACE")
	unfold("and again")
	run(13)
	expect(not shown(rest) and shown(strip), "and by itself after a while")
	-- A press somewhere else does what it does anyway.
	unfold("before PLAY")
	tap(Menu:spot("Play")[1])
	run(0.6)
	expect(
		Menu:page() == "Modes" and not shown(rest) and not shown(strip),
		"PLAY under it is PLAY, and it is away"
	)
	Menu:showRoot()
	run(0.6)
	who({ extra = {} })
	run(0.5)
	unfold("without the badge")
	expect(not shown(rest:FindFirstChild("Stamp", true)), "no YOU HAVE IT for whoever has not")
	tap(rest)
	run(0.3)
	who({ extra = WHO })
	run(0.5)
end

-- ── what it gives way to ────────────────────────────────────────────────────

-- (What came with the badge just now is said first: IN YOUR INVENTORY.)
expect(
	till(function()
		return shown(strip)
	end, 8),
	"on the first page"
)
Menu:showModes()
run(0.2)
expect(not shown(strip), "not over the modes")
SHOT("modes")
Menu:showRoot()
expect(
	till(function()
		return shown(strip)
	end, 2),
	"and back with PLAY"
)

local function invite(by: string?)
	hear("PartyState", {
		inParty = false,
		host = "",
		members = {},
		ready = {},
		invited = {},
		mode = if by then "Classic" else "",
		code = "",
		invitedBy = by or "",
	})
end
invite("Moth")
run(1.2)
expect(playerGui.FL_PartyInvite.Enabled, "somebody invites them")
expect(not shown(strip), "an invitation has the place to itself")
expect(kicker.Visible or DEVICE.h < 500, "and the credit is where it was")
SHOT("invited")
invite(nil)
expect(
	till(function()
		return shown(strip)
	end, 6),
	"it is back when that is gone"
)

hear("BadgeEarned", { ids = { "FirstLight" }, before = false })
local Card = Registry.find("BadgeController")
expect(
	till(function()
		return Card:isUp()
	end, 8),
	"a badge comes"
)
run(0.3)
expect(not shown(strip), "and has the place to itself")
SHOT("badge")
expect(
	till(function()
		return shown(strip)
	end, 14),
	"and it is back after that"
)

local Vote = Registry.find("MapVoteController")
votes()
run(1)
expect(Vote:isOpen() and (not screen.Enabled or not shown(strip)), "not under the vote")
Vote:dismiss()
run(1)

Menu:close()
run(0.5)
Menu:open()
expect(not shown(strip), "the menu that opens again is dark first, without it")
run(0.1)
expect(not shown(strip), "nor a moment later")
expect(
	till(function()
		return shown(strip)
	end, 12),
	"it comes when the lights are on"
)

-- ── for a tester ────────────────────────────────────────────────────────────

if CFG.extra.studio then
	Config.At = nil
	workspace:SetAttribute("FL_DebugBeta", 3)
	run(0.4)
	expect(title.Text == "BETA IN 3 DAYS", "Beta:3")
	workspace:SetAttribute("FL_DebugBeta", 0)
	run(0.4)
	expect(title.Text == "BETA IS COMING", "Beta:0")
	workspace:SetAttribute("FL_DebugBeta", nil)
else
	workspace:SetAttribute("FL_DebugBeta", 3)
	run(0.4)
	expect(title.Text == "BETA IN 5 DAYS", "and outside a Studio nobody is shown another day")
	workspace:SetAttribute("FL_DebugBeta", nil)
end

-- ── somebody new ────────────────────────────────────────────────────────────

-- (So late in a visit nobody is shown around any more.)
who({ rounds = 0 })
run(1)
expect(not shown(strip), "not for somebody who has never finished a round")
expect(kicker.Visible or DEVICE.h < 500, "who has the credit there as ever")
SHOT("newcomer")
who({ rounds = 1 })
expect(
	till(function()
		return shown(strip)
	end, 8),
	"after the first one it is there"
)
