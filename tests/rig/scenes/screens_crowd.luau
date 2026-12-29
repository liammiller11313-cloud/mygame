--[[
	screens_crowd — an evening on the menu's first page with everything that can come up there by itself, in any order and at
	any moment, and the strip about Beta in the middle of it (UI/LastCall): four times a second nothing that is
	read or pressed has the strip over or under it, the paper it unfolds is gone with it, and the credit in the bar is
	there whenever the strip is not. seed= and steps= for another evening.
]]

local seed, steps = tonumber(CFG.extra.seed) or 1, tonumber(CFG.extra.steps) or 60
local dice = Random.new(seed)
guns()
local Menu = menu({ rounds = 5, extra = { badges = { AlphaSurvivor = true } } })
run(2)
local screen = gui("FL_MainMenu")
local strip, rest = screen:FindFirstChild("LastCall", true), screen:FindFirstChild("LastCallRest", true)
local kicker = screen:FindFirstChild("Kicker", true)
local kickerRests = kicker.Visible or DEVICE.h > 500
local Config = require(moduleAt("shared/Config/BetaConfig"))
local rounds, seen, told = 5, 0, {}

local function mine(object): boolean
	return object == strip or object == rest or object:IsDescendantOf(strip) or object:IsDescendantOf(rest)
end
-- A full page, or a vote, lies over all of it with a sheet of its own: what is under that is the page's affair.
local function covered(): boolean
	local Covering = require(moduleAt("client/UI/Covering"))
	return Covering.anyOpen() or Covering.voteUp()
end
local function once(ok: any, text: string, ...)
	text = string.format(text, ...)
	if not ok and not told[text] then
		told[text] = true
		expect(false, "%s", text)
	end
	return ok
end
local function clear(tag: string)
	if covered() then
		return
	end
	if not ui.shown(strip) then
		once(not ui.shown(rest), "%s: the strip is gone and its paper is not", tag)
		once(kicker.Visible or not kickerRests, "%s: neither the strip nor the credit", tag)
		return
	end
	seen += 1
	local x, y, w, h = absolute(strip.Paper)
	local at = { x, y, x + w, y + h }
	for _, each in playerGui:GetChildren() do
		if each:IsA("ScreenGui") and each.Enabled then
			for _, list in { words(each), buttons(each) } do
				for _, entry in list do
					local r, set = entry.rect, entry.set
					if mine(entry.object) or not r then
						continue
					end
					if set then
						local over = (r[3] - r[1]) - set.width
						local ax = entry.object.TextXAlignment.Name
						if over > 0 then
							local from = r[1]
								+ (if ax == "Left" then 0 elseif ax == "Right" then over else over / 2)
							r = { from, r[2], from + set.width, r[4] }
						end
					end
					local wide = math.min(at[3], r[3]) - math.max(at[1], r[1])
					local high = math.min(at[4], r[4]) - math.max(at[2], r[2])
					once(
						not (wide > 2 and high > 3),
						"%s: the strip and %s '%s'",
						tag,
						pathOf(entry.object),
						entry.text or ""
					)
				end
			end
		end
	end
end

local function party(by: string, inParty: boolean?)
	hear("PartyState", {
		inParty = inParty == true,
		host = if inParty then "Moth" else "",
		members = if inParty then { "Moth", me.Name } else {},
		ready = {},
		invited = {},
		mode = if by ~= "" or inParty then "Classic" else "",
		code = "",
		invitedBy = by,
	})
end
E.addPlayer("Moth", 3001, "Moth")
local function lobby(on: boolean, joined: boolean)
	hear("LobbyStateChanged", {
		mode = "Classic",
		countdown = if on then 19 else 0,
		endsAt = if on then workspace:GetServerTimeNow() + 19 else 0,
		players = 2,
		starring = {},
		maxPlayers = 8,
		canStart = on,
		awaitingChoice = not on,
		joined = joined,
		inProgress = false,
		waveIndex = 0,
		joinable = true,
		pickedBy = if on then "Moth" else "",
	})
end
local BADGES = { "FirstLight", "BigGame", "LootRoom", "CloseWork", "Lifeline", "AllAlone", "FoundWally" }
local PAGES =
	{ "ShopController", "SettingsController", "PlayerListController", "PlayController", "CareerController" }
local things = {
	invited = function()
		party("Moth")
	end,
	invitedNoMore = function()
		party("")
	end,
	party = function()
		party("", true)
	end,
	refused = function()
		hear("LobbyResult", { action = "Invite", ok = false, reason = "often" })
	end,
	badge = function()
		hear("BadgeEarned", { ids = { BADGES[dice:NextInteger(1, #BADGES)] }, before = false })
	end,
	login = function()
		hear("ProgressionAwarded", { kind = "Login", streak = 12, scrip = 15, dollars = 300 })
	end,
	round = function()
		rounds += 1
		who({ rounds = rounds })
	end,
	countdown = function()
		lobby(true, dice:NextNumber() < 0.5)
	end,
	noCountdown = function()
		lobby(false, false)
	end,
	day = function()
		Config.At = if dice:NextNumber() < 0.3
			then nil
			else workspace:GetServerTimeNow() + dice:NextNumber(0, 15) * 86400
	end,
	rich = function()
		who({ dollars = 10 ^ dice:NextInteger(1, 8) })
	end,
	modes = function()
		Menu:showModes()
	end,
	root = function()
		Menu:showRoot()
	end,
	unfold = function()
		if strip.Active and ui.shown(strip) and not covered() then
			tap(strip)
		end
	end,
	page = function()
		if not covered() then
			Registry.find(PAGES[dice:NextInteger(1, #PAGES)]):open()
		end
	end,
	unpage = function()
		for _, name in PAGES do
			local page = Registry.find(name)
			if page:isOpen() then
				page:close()
			end
		end
	end,
	reopen = function()
		Menu:close()
		run(0.3)
		Menu:open()
	end,
	search = function()
		hear(
			"QuickMatchState",
			{ state = "Looking", since = workspace:GetServerTimeNow(), text = "Anybody who is free." }
		)
	end,
	found = function()
		hear("QuickMatchState", { state = "Found", since = workspace:GetServerTimeNow(), players = 3 })
	end,
	searchOver = function()
		hear("QuickMatchState", { state = "Off", text = "Nobody is playing that now." })
	end,
	vote = function()
		votes(8)
	end,
}
local names = {}
for name in things do
	table.insert(names, name)
end
table.sort(names)
local last = {}
for _ = 1, steps do
	local name = names[dice:NextInteger(1, #names)]
	table.insert(last, name)
	things[name]()
	-- (It looks round ten times a second, and what comes takes a moment to come.)
	for _ = 1, dice:NextInteger(1, 16) do
		run(0.25)
		if playerGui.FL_Feedback.Enabled and ui.shown(strip) then
			-- (It looks round ten times a second: a card that has come in this very moment.)
			run(0.12)
		end
		clear(table.concat(last, ">", math.max(#last - 2, 1)))
	end
end
print(string.format("the strip was there at %d looks", seen))
SHOT("after")
