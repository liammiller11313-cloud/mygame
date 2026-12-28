--[[
	fix_rivals — EVERY MAN counts how often a player killed another, and everybody has three lives: that number is
	called what it is, on the card of somebody who is out and on the poster, and is never BEAT 4 PLAYERS under 2ND OF 4.
]]
local W = game:GetService("Workspace")
local GA = Attributes.Game

menu()
round({ wave = 3, mode = "EveryMan", mates = 3 })
W:SetAttribute(GA.RivalsLeft, 4)

local function said(tag: string, want: string)
	local found = false
	for _, screen in playerGui:GetChildren() do
		if not (screen:IsA("ScreenGui") and screen.Enabled) then
			continue
		end
		for _, word in words(screen) do
			local text = string.gsub(word.text, "<[^>]+>", "")
			expect(not string.find(text, "BEAT"), "%s: %s", tag, text)
			found = found or string.find(text, want, 1, true) ~= nil
		end
	end
	expect(found, "%s: %s is there", tag, want)
end

local function out(kills: number, want: string)
	me:SetAttribute(PA.Place, 2)
	me:SetAttribute(PA.Beaten, kills)
	me:SetAttribute(PA.RoundKills, 38)
	me:SetAttribute(PA.Eliminated, true)
	me:SetAttribute(PA.Health, 0)
	me:SetAttribute(PA.State, "Spectating")
	run(7)
	said("out card", want)
	SHOT("out_" .. kills)
	me:SetAttribute(PA.Eliminated, false)
	me:SetAttribute(PA.Place, 0)
	me:SetAttribute(PA.Health, 100)
	me:SetAttribute(PA.State, "Healthy")
	run(1)
end
out(4, "4 PLAYER KILLS")
out(1, "1 PLAYER KILL")

local NAMES = { "NightOwl_77", me.Name, "BrickLayer", "LampLighter_XL" }
for _, kills in { 4, 1, 0 } do
	W:SetAttribute(GA.RoundState, "InProgress")
	hear("RoundStateChanged", { state = "InProgress", payload = {} })
	run(1)
	local places, scores = {}, {}
	for index, name in NAMES do
		table.insert(places, {
			userId = if name == me.Name then me.UserId else 2000 + index,
			name = name,
			display = name,
			place = index,
			beaten = if index == 2 then kills else 5 - index,
			kills = 40 - index,
			left = false,
		})
		scores[name] = {
			kills = 40 - index,
			headshots = 7,
			revives = 0,
			damageTaken = 300,
			alive = index == 1,
			state = if index == 1 then "Healthy" else "Dead",
		}
	end
	W:SetAttribute(GA.RoundState, "Victory")
	hear(
		"RoundPayout",
		{ kills = 240, bonus = 300, waves = 6, victory = false, total = 540, balance = 16500 }
	)
	hear("RoundEnded", {
		outcome = "Victory",
		waveReached = 6,
		elapsed = 431,
		extracted = {},
		scores = scores,
		everyman = { winner = 2001, winnerName = "NightOwl_77", elapsed = 431, places = places },
	})
	run(6)
	said("poster", if kills == 1 then "1 PLAYER KILL" else kills .. " PLAYER KILLS")
	said("poster", "2ND OF 4")
	local gui = playerGui.FL_MainMenu
	local column = gui:FindFirstChild("Header", true)
	for _, each in words(gui) do
		if each.object.Name == "revives" and each.object.Parent == column then
			expect(each.object.Text == "PLAYER KILLS", "the column: %s", each.object.Text)
		end
	end
	for _, each in spills(gui) do
		expect(false, "'%s' runs over its box: %.0f in %.0f", each.text, each.wide, each.room)
	end
	SHOT("poster_" .. kills)
end
