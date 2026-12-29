--[[
	stairs_whose — with IntroConfig.FirstRound = "BigSkip" the large SKIP is for whoever has never finished a round, and
	everybody else has the usual one, in the same round; also somebody whose profile could not be read. boot=0.

		rounds=0        how many they have finished
		degraded=1      and it is not known
]]

if DEVICE.pad then
	return -- it is pressed with B there, large or not
end
E.env.patch = function(path: string, source: string): string?
	return if string.find(path, "IntroConfig.lua", 1, true)
		then (string.gsub(source, 'IntroConfig%.FirstRound = "%a+"', 'IntroConfig.FirstRound = "BigSkip"'))
		else nil
end
expect(E.boot() ~= nil, "the client came up")
Registry = require(moduleAt("shared/Util/Registry"))
PA = require(moduleAt("shared/Net/Attributes")).Player
local GA = require(moduleAt("shared/Net/Attributes")).Game
local Film = Registry.find("IntroController")

for _, case in { { 0, false, true }, { 5, false, false }, { 0, true, false } } do
	local rounds, degraded, big = case[1], case[2], case[3]
	local tag = string.format("%d rounds%s", rounds, if degraded then ", not known" else "")
	hear("ProgressionSynced", {
		xp = 0,
		level = 1,
		into = 0,
		cost = 100,
		scrip = 0,
		passTier = 0,
		degraded = degraded,
		quests = {},
		weekly = {},
		login = { day = 1, streak = 1, pending = false, dollars = 0, scrip = 0 },
		day = 20000,
		week = 2850,
		lifetime = { rounds = rounds, kills = 0, victories = 0, headshots = 0, revives = 0, bestWave = 0 },
	})
	-- As the server says it: the time, the word, and then that the round is starting.
	workspace:SetAttribute(GA.Mode, "Campaign")
	workspace:SetAttribute(GA.CurrentMap, "Clinton")
	workspace:SetAttribute(GA.IntroAt, workspace:GetServerTimeNow())
	me:SetAttribute(PA.State, "Healthy")
	me:SetAttribute(PA.Intro, "Round")
	workspace:SetAttribute(GA.RoundState, "Starting")
	hear("RoundStateChanged", { state = "Starting" })
	for _ = 1, 30 do
		run(0.2)
		if Film:isRunning() then
			break
		end
	end
	if expect(Film:isRunning(), "%s: the film is on", tag) then
		run(4)
		local skip = playerGui.FL_Intro.Scaled.Skip
		expect((skip.AnchorPoint.Y == 0) == big, "%s: SKIP is %s", tag, if big then "not large" else "large")
		tap(skip)
		run(0.3)
		expect(not Film:isRunning(), "%s: one touch ends it", tag)
	end
	me:SetAttribute(PA.Intro, nil)
	workspace:SetAttribute(GA.RoundState, "Lobby")
	run(2)
end
