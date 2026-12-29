--!strict
--[[
	BouncerConfig — REMOVE and BAN, for the owners of the game and for nobody else.

	Security/BouncerService does it, UI/BouncerButtons are the two buttons on a name in WHO IS HERE, and UI/BouncerPage
	is the page REMOVED AND BANNED. This file is on every machine, so there is nothing in it that would help a cheater:
	how fast is too fast stands on the server.

	── TWO DIFFERENT THINGS ────────────────────────────────────────────────────
	REMOVE is for tonight: out of this server, and not back into it while it runs. Another server is open to them.
	BAN is Roblox's own (Players:BanAsync): out of the whole game for a day, for a week or for good, and Roblox keeps
	it. It works in the published game only, and only while Players.BanningEnabled is on, which is a tick in Studio.
]]

local BouncerConfig = {}

-- False and there is none of it: no button, no page, and the server answers nobody.
BouncerConfig.Enabled = true

--[[ How long a question waits for its answer, in seconds, before the buttons are as they were. The second is longer:
     there is something to choose in it. ]]
BouncerConfig.SureFor = 6
BouncerConfig.SpanFor = 12
--[[ A button that has just changed takes no press for this long. A thumb that taps twice would say SURE to a question
     nobody has read. ]]
BouncerConfig.Settle = 0.6

-- Whoever has left this server is on the page for this long, and so many of them at most.
BouncerConfig.LeftFor = 1800
BouncerConfig.LeftKept = 60

-- The list of bans, so that somebody can be let back in: a UserId, when, until when. Nothing else is kept.
BouncerConfig.Store = "FL_Bans_v1"
BouncerConfig.BansKept = 200

export type Span = {
	id: string,
	word: string,
	-- What stands in the question: BAN MARCUS FOR 7 DAYS?
	long: string,
	-- -1 is for good, as Roblox has it.
	seconds: number,
	--[[ Whether the other accounts Roblox knows of the same person stay out of it. For a day and a week they do:
	     brothers and sisters share an iPad. ]]
	sparesOthers: boolean,
	-- What Roblox shows to whoever is banned, at most 400 letters. It says how long and accuses them of nothing.
	told: string,
}

BouncerConfig.Spans = table.freeze({
	table.freeze({
		id = "Day",
		word = "1 DAY",
		long = "FOR 1 DAY",
		seconds = 86400,
		sparesOthers = true,
		told = "The owner of Fading Light has paused your visits for one day. You can play again after that.",
	}),
	table.freeze({
		id = "Week",
		word = "7 DAYS",
		long = "FOR 7 DAYS",
		seconds = 7 * 86400,
		sparesOthers = true,
		told = "The owner of Fading Light has paused your visits for seven days. You can play again after that.",
	}),
	table.freeze({
		id = "Good",
		word = "FOR GOOD",
		long = "FOR GOOD",
		seconds = -1,
		sparesOthers = false,
		told = "The owner of Fading Light has closed the game to this account.",
	}),
} :: { Span })

function BouncerConfig.span(id: any): Span?
	for _, span in BouncerConfig.Spans do
		if span.id == id then
			return span
		end
	end
	return nil
end

-- What Roblox's window says to whoever is removed, and to whoever comes back to the server they were removed from.
BouncerConfig.Told = "You were removed from this server. You can keep playing on another one."
BouncerConfig.ToldAgain =
	"You were removed from this server a while ago, so it is closed to you. You can play on another one."

--[[
	What the server has noticed (Security/Watchbook), in the owner's words. `times` says that its measure is how many
	times over what is possible, which is only worth a word from a tenth on.
]]
local WORDS: { [string]: { text: string, times: boolean? } } = {
	Fast = { text = "TOO FAST", times = true },
	Far = { text = "JUMPED ACROSS THE MAP" },
	-- Somebody else's client can do that to them, so it says what happened and not who did it.
	Flung = { text = "WAS THROWN ACROSS THE MAP" },
	Air = { text = "FLEW" },
	Wall = { text = "THROUGH A WALL" },
	Shots = { text = "SHOT TOO FAST", times = true },
	Hits = { text = "HITS THAT CANNOT BE" },
	Reach = { text = "USED THINGS FROM TOO FAR" },
	Flood = { text = "FAR TOO MANY MESSAGES" },
	-- Roblox can answer late about somebody who did pay, so this says what is known and nothing more.
	Pass = { text = "A PASS ROBLOX DID NOT CONFIRM" },
}
-- In this order, so that two people with the same against them read the same.
BouncerConfig.Order =
	table.freeze({ "Air", "Far", "Fast", "Wall", "Shots", "Hits", "Reach", "Flung", "Pass", "Flood" })

-- What one kind is called, or nil for one this file has no words for. WHAT PLAYERS SAY counts by the same words.
function BouncerConfig.word(kind: string): string?
	local word = WORDS[kind]
	return word and word.text
end

export type Note = { kind: string, count: number, worst: number }

--[[ "FLEW ×2  ·  TOO FAST ×3, UP TO 3.1 TIMES", or "" for somebody nothing is known of. A kind this file has no words
     for is left out: it would be a word of the program's. ]]
function BouncerConfig.words(notes: any): string
	if typeof(notes) ~= "table" then
		return ""
	end
	local by: { [string]: any } = {}
	for _, note in notes do
		if typeof(note) == "table" and typeof(note.kind) == "string" then
			by[note.kind] = note
		end
	end
	local said = {}
	for _, kind in BouncerConfig.Order do
		local note, word = by[kind], WORDS[kind]
		local count = note and tonumber(note.count) or 0
		if word and count > 0 then
			local text = word.text
			if count > 1 then
				text ..= string.format(" ×%d", count)
			end
			local worst = tonumber(note.worst) or 1
			if word.times and worst >= 1.1 then
				text ..= if worst >= 10
					then string.format(", UP TO %d TIMES", math.floor(worst))
					else string.format(", UP TO %.1f TIMES", worst)
			end
			table.insert(said, text)
		end
	end
	return table.concat(said, "  ·  ")
end

return table.freeze(BouncerConfig)
