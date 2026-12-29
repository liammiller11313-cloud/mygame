--[[
	screens_strip — the strip about Beta (UI/LastCall) beside everything else the menu has up at the same time: the money of
	somebody rich, a long name, a party of four, a round that is counted down, and a controller on a screen
	that is touched, which goes to it, unfolds it and never stands on nothing.
]]

local GuiService = game:GetService("GuiService")
local WHO = { badges = { AlphaSurvivor = true } }
me.DisplayName = "WWWWWWWWWWWWWWWWWWWW"
local Menu = menu({ rounds = 400, level = 100, dollars = 1234567, scrip = 98765, extra = WHO })
run(2)
local screen = gui("FL_MainMenu")
local strip, rest = screen:FindFirstChild("LastCall", true), screen:FindFirstChild("LastCallRest", true)
local Config = require(moduleAt("shared/Config/BetaConfig"))

local function shown(object): boolean
	return ui.shown(object)
end
local function rect(object)
	local x, y, w, h = absolute(object)
	return { x, y, x + w, y + h }
end
local function mine(object): boolean
	return object == strip or object == rest or object:IsDescendantOf(strip) or object:IsDescendantOf(rest)
end
-- Every word and every button on every screen that is on, against the strip.
local function clear(tag: string)
	if not shown(strip) then
		return
	end
	local at = rect(strip.Paper)
	for _, each in playerGui:GetChildren() do
		if each:IsA("ScreenGui") and each.Enabled then
			for _, list in { words(each), buttons(each) } do
				for _, entry in list do
					local r, set = entry.rect, entry.set
					if mine(entry.object) or not r then
						continue
					end
					if set then
						local wide = r[3] - r[1]
						local over = wide - set.width
						local ax = entry.object.TextXAlignment.Name
						if over > 0 then
							local from = r[1]
								+ (if ax == "Left" then 0 elseif ax == "Right" then over else over / 2)
							r = { from, r[2], from + set.width, r[4] }
						end
					end
					local w = math.min(at[3], r[3]) - math.max(at[1], r[1])
					local h = math.min(at[4], r[4]) - math.max(at[2], r[2])
					expect(
						not (w > 1 and h > 3),
						"%s: the strip lies on %s '%s' by %.0f x %.0f",
						tag,
						entry.object:GetFullName(),
						entry.text or "",
						w,
						h
					)
				end
			end
		end
	end
end

for _, left in { false, 13.5, 0.4 } do
	Config.At = if left then workspace:GetServerTimeNow() + left * 86400 else nil
	run(0.5)
	expect(shown(strip), "it is there for somebody rich")
	clear("rich, " .. tostring(left))
	if left == 13.5 then
		SHOT("rich")
	end
end
who({ dollars = 999999999 })
run(0.5)
clear("as rich as can be")
SHOT("richest")
who({ dollars = 1234567 })

-- ── a party ─────────────────────────────────────────────────────────────────
for i, name in { "NightOwl_77", "LampLighter_XL_and_more", "Moth" } do
	E.addPlayer(name, 3000 + i, name)
end
hear("PartyState", {
	inParty = true,
	host = "NightOwl_77",
	members = { "NightOwl_77", me.Name, "LampLighter_XL_and_more", "Moth" },
	ready = { "Moth" },
	invited = {},
	mode = "Campaign",
	code = "ABCD",
	invitedBy = "",
})
run(1)
clear("in a party")
SHOT("party")

-- ── a round is on its way ───────────────────────────────────────────────────
local function lobby(armed: boolean)
	hear("LobbyStateChanged", {
		mode = "Classic",
		countdown = if armed then 19 else 0,
		endsAt = if armed then workspace:GetServerTimeNow() + 19 else 0,
		players = 4,
		starring = {},
		maxPlayers = 8,
		canStart = armed,
		awaitingChoice = not armed,
		joined = armed,
		inProgress = false,
		waveIndex = 0,
		joinable = true,
		pickedBy = "",
	})
end
lobby(true)
run(1.5)
clear("counted down")
SHOT("countdown")
run(16)
clear("the last seconds")
SHOT("last_seconds")
lobby(false)
run(1)

-- ── a search, and its last word, which stands a while longer ────────────────
for _, said in
	{
		{ state = "Looking", text = "Anybody who is free." },
		{ state = "Found", players = 4 },
		{ state = "Looking", text = "Anybody who is free." },
		{ state = "Off", text = "Nobody is playing that now." },
	}
do
	said.since = workspace:GetServerTimeNow()
	hear("QuickMatchState", said)
	for _ = 1, 4 do
		run(0.25)
		expect(playerGui.FL_QuickMatch.Enabled, "QUICK MATCH says something: %s", said.state)
		expect(not shown(strip), "%s: the strip has made way for QUICK MATCH", said.state)
	end
	if said.state == "Found" then
		SHOT("found")
	end
end
run(4)
expect(shown(strip), "and is back after its last word")

-- ── a controller ────────────────────────────────────────────────────────────
local KEY = Enum.KeyCode
if strip.Active and shown(strip) then
	pad(KEY.DPadDown)
	pad(KEY.DPadUp)
	run(0.3)
	expect(GuiService.SelectedObject ~= nil, "a controller stands somewhere in the menu")
	local way = walk(strip)
	expect(way ~= nil, "the D-pad leads to the strip")
	GuiService.SelectedObject = strip
	pad(KEY.ButtonA)
	run(0.5)
	expect(shown(rest), "A unfolds it")
	expect(GuiService.SelectedObject == rest, "and the ring is on the paper")
	pad(KEY.ButtonB)
	run(0.5)
	expect(not shown(rest), "B folds it")
	expect(
		GuiService.SelectedObject == strip,
		"and the ring is back (%s)",
		tostring(GuiService.SelectedObject)
	)
	pad(KEY.ButtonA)
	run(0.5)
	pad(KEY.ButtonA)
	run(0.5)
	expect(not shown(rest) and GuiService.SelectedObject == strip, "A on it folds it as well")
	-- It goes under the ring.
	GuiService.SelectedObject = strip
	hear("BadgeEarned", { ids = { "BigGame" }, before = false })
	run(3)
	expect(not shown(strip), "a badge's card comes and it is gone")
	expect(
		GuiService.SelectedObject ~= nil and shown(GuiService.SelectedObject),
		"the ring is still on something"
	)
	run(14)
	GuiService.SelectedObject = strip
	pad(KEY.ButtonA)
	run(0.5)
	expect(shown(rest), "unfolded once more")
	hear("BadgeEarned", { ids = { "LootRoom" }, before = false })
	run(3)
	expect(not shown(rest), "a card folds the paper")
	expect(
		GuiService.SelectedObject ~= nil and shown(GuiService.SelectedObject),
		"and the ring is on something"
	)
	SHOT("ring")
end

-- ── under a page ────────────────────────────────────────────────────────────
run(15)
if strip.Active then
	for _, name in
		{
			"ShopController",
			"InventoryController",
			"GunsmithController",
			"AbilityPanelController",
			"CareerController",
			"LeaderboardController",
			"CodesController",
			"SettingsController",
			"PlayerListController",
			"PlayController",
			"LoadoutController",
			"FeedbackController",
		}
	do
		local page = Registry.find(name)
		if name == "FeedbackController" then
			page:tell()
		else
			page:open()
		end
		run(1)
		if not expect(page:isOpen(), "%s is open", name) then
			continue
		end
		if ui.shown(strip) then
			local x, y, w, h = absolute(strip)
			-- (The head of some pages lets a press through.)
			for _, at in { { 0.1, 0.5 }, { 0.5, 0.9 }, { 0.9, 0.7 } } do
				local rx, ry = ui.real(x + w * at[1], y + h * at[2])
				if input.owner(rx, ry, if DEVICE.touch then "touch" else "mouse") == strip then
					input.down(rx, ry)
					run(0.1)
					input.up()
					run(0.3)
					expect(not shown(rest), "%s: a press on it unfolds the paper behind it", name)
				end
			end
			local on = GuiService.SelectedObject
			if on then
				local play = Menu:spot("Play")[1]
				expect(
					walk(strip) == nil or walk(play) ~= nil,
					"%s: a controller walks to the strip behind",
					name
				)
			end
		end
		page:close()
		run(0.6)
		expect(shown(strip) and strip.Visible, "%s: the strip is there again after it", name)
		expect(not shown(rest), "%s: folded", name)
	end
	-- Unfolded, and then a page is opened by a controller, which folds nothing by itself.
	GuiService.SelectedObject = strip
	pad(KEY.ButtonA)
	run(0.4)
	Registry.find("ShopController"):open()
	run(1)
	expect(not shown(rest), "a page that comes over it folds the paper")
	pad(KEY.ButtonB)
	run(0.6)
	expect(not Registry.find("ShopController"):isOpen(), "B leaves the shop and not the paper under it")
end

-- ── the glass is turned, or the window drawn to another size, with the paper unfolded ──
local glasses = loadchunk(readfile(CFG.rig .. "/client/devices.luau"), "=devices")()
local TURNED = { iphone14 = "up17", e17 = "up17", up17 = "iphone14", ipad10 = "half", half = "ipad10" }
run(1)
if shown(strip) and strip.Active then
	if shown(rest) then
		tap(rest)
		run(0.4)
	end
	tap(strip)
	run(0.4)
	expect(shown(rest), "unfolded before it is turned")
end
setDevice(glasses[TURNED[CFG.device] or "small"], true)
run(1.2)
clear("turned")
checkGlass(screen, "turned")
if DEVICE.w > DEVICE.h then
	-- (A corner of the paper is behind the lower edge of Roblox's buttons. It is pressed in its middle.)
	checkFingers(screen, "turned", { LastCallRest = true })
end
if shown(rest) then
	local x, y, w, h = absolute(rest)
	expect(x >= 0 and y >= 0 and x + w <= DEVICE.w and y + h <= DEVICE.h, "the paper is on the other glass")
end
SHOT("turned")
