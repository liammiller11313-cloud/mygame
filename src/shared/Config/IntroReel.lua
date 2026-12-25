--!strict
--[[
	IntroReel: where each line of THE LAST QUIET NIGHT is in the one recording of all of them.

	The recording is sounds/<file>.ogg. Uploaded, it is found by itself as a Sound called <name>
	in ReplicatedStorage > Assets, or by its number in `id`. With neither there is no recording,
	and Roblox's own speech says the lines (docs/CAMPAIGN.md, "The voices").

	`lines` has { from, to } in seconds of the file, by the id of the line in IntroConfig:

	  "news Clinton"   a line with the map's name in it, by that name as it is said
	  news             the same line without one, for a map that is not among them
	  newsWayOut       what the line is on the Backrooms

	The numbers belong to this one file, and are written along with it.
]]

local IntroReel = {
	id = "",
	name = "News Voices",
	file = "FilmVoices-1",
	lines = table.freeze({
		advert = { 0.38, 3.45 },
		["news Zombieville"] = { 4.02, 6.69 },
		["news Clinton"] = { 7.26, 9.93 },
		["news Crossroads"] = { 10.5, 13.17 },
		news = { 13.74, 15.85 },
		inside = { 16.42, 21.42 },
		sick = { 21.99, 26.04 },
		back = { 26.61, 28.6 },
		dana = { 29.17, 29.79 },
		danaAgain = { 30.36, 30.87 },
		outside = { 31.44, 34.66 },
		newsWayOut = { 35.23, 37.66 },
		insideWayOut = { 38.23, 43.23 },
		sickWayOut = { 43.8, 48.27 },
		backWayOut = { 48.84, 50.65 },
		outsideWayOut = { 51.22, 54.42 },
	}),
}

return table.freeze(IntroReel)
