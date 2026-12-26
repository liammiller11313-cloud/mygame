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
	file = "FilmVoices-3",
	length = 61.29,
	lines = table.freeze({
		advert = { 0.38, 3.51 },
		["news Zombieville"] = { 4.46, 7.14 },
		["news Clinton"] = { 8.09, 10.56 },
		["news Crossroads"] = { 11.51, 14.1 },
		news = { 15.05, 17.49 },
		inside = { 18.44, 23.48 },
		sick = { 24.43, 28.76 },
		back = { 29.71, 32.4 },
		dana = { 33.35, 33.84 },
		danaAgain = { 34.79, 35.23 },
		outside = { 36.18, 39.38 },
		newsWayOut = { 40.33, 42.52 },
		insideWayOut = { 43.47, 48.06 },
		sickWayOut = { 49.01, 53.46 },
		backWayOut = { 54.41, 56.21 },
		outsideWayOut = { 57.16, 60.32 },
	}),
}

return table.freeze(IntroReel)
