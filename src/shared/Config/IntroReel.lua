--!strict
--[[
	IntroReel: where each line of THE LAST QUIET NIGHT is in the one recording of all of them.

	The recording is sounds/<file>.ogg. Uploaded, it is found by itself as a Sound called <name>
	in ReplicatedStorage > Assets, or by its number in `id`. With neither there is no recording,
	and Roblox's own speech says the lines (docs/CAMPAIGN.md, "The voices").

	`length` is how long the whole file is, in seconds. That is how the game knows it: an older one
	has the same name and other words in these places, and is not played (Intro/Voice).
	`lines` has { from, to } in seconds of the file, by the id of the line in IntroConfig:

	  "news Clinton"   a line with the map's name in it, by that name as it is said
	  news             the same line without one, for a map that is not among them
	  newsWayOut       what the line is on the Backrooms

	The numbers belong to this one file, and are written along with it.
]]

local IntroReel = {
	id = "",
	name = "News Voices",
	file = "FilmVoices-2",
	length = 58.27,
	lines = table.freeze({
		advert = { 0.38, 3.51 },
		["news Zombieville"] = { 4.26, 6.94 },
		["news Clinton"] = { 7.69, 10.37 },
		["news Crossroads"] = { 11.12, 13.77 },
		news = { 14.52, 16.6 },
		inside = { 17.35, 22.29 },
		sick = { 23.04, 27.53 },
		back = { 28.28, 30.13 },
		dana = { 30.88, 31.44 },
		danaAgain = { 32.19, 32.69 },
		outside = { 33.44, 36.65 },
		newsWayOut = { 37.4, 40.05 },
		insideWayOut = { 40.8, 45.71 },
		sickWayOut = { 46.46, 50.9 },
		backWayOut = { 51.65, 53.47 },
		outsideWayOut = { 54.22, 57.5 },
	}),
}

return table.freeze(IntroReel)
