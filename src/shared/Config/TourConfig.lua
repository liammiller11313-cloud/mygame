--!strict
--[[
	TourConfig: WALLY SHOWS YOU AROUND, in words and in order.

	What there is to do INSIDE a round is taught there, by tips (LessonConfig) and by the page at
	the first ready gate. This is the rest of the game: that a round pays, that the money buys guns
	for good, that a bought gun has to go into the loadout, where the daily orders are, how a friend
	gets in, and which mode to press first. UI/TourController walks it, UI/TourSpot draws it.

	── THE WORDS ───────────────────────────────────────────────────────────────
	In capitals like the rest of the game. At most four on the first line, and at most ten under it,
	in one sentence or two short ones. The first line says WHAT, the second WHY. Whatever name the lit thing has on the
	screen need not be said again. Buying is never pushed: no hurry, no "only now", and nothing that costs
	Robux is pointed at.

	── A STEP ──────────────────────────────────────────────────────────────────
	`at` is where the player has to be for it: a page of the menu, or the shop. `of` and `spot` say
	which screen hands out the thing that is lit, and under what name. With `press`, pressing that thing
	is the way on. Without it there is a button on the card, and `go` is what that says; with both, the
	button is the way past it for somebody who would rather not.

	`way` is that screen's own way out, which the card keeps off.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameModeConfig = require(Shared.Config.GameModeConfig)
local InventoryConfig = require(Shared.Config.InventoryConfig)

local TourConfig = {}

export type Place = "Root" | "Modes" | "Shop"

export type Step = {
	id: string,
	at: Place,
	of: string,
	spot: string,
	-- What the line goes round, where all of it is lit and one part is meant.
	first: string?,
	press: boolean?,
	--[[ Pressing it spends money. With a controller the highlight then starts on the card's own button and not on it:
	     whoever presses twice at the card before must not have bought a gun by it. ]]
	costs: boolean?,
	go: string?,
	say: string,
	why: string,
	-- Another first or second line, for when that one would not be true.
	otherSay: string?,
	other: string?,
	-- And for somebody whose own pick costs more than they have: the tour has laid another one there.
	dear: string?,
	way: string?,
	-- A few short lines under it: a name, and what it is.
	list: { { string } }?,
}

local STEPS: { Step } = {
	{
		id = "Money",
		at = "Root",
		of = "MenuNameplate",
		spot = "Money",
		go = "NEXT",
		say = "THIS IS YOUR MONEY",
		why = "KILLS, WAVES AND WINS ALL PAY YOU.",
	},
	{
		id = "Shop",
		at = "Root",
		of = "MainMenuController",
		spot = "Shop",
		press = true,
		say = "OPEN THE SHOP",
		why = "THIS IS WHERE YOUR MONEY BUYS BETTER GUNS.",
	},
	-- ── in the shop ─────────────────────────────────────────────────────────
	{
		id = "Rack",
		at = "Shop",
		of = "ShopController",
		spot = "Rack",
		way = "Close",
		press = true,
		say = "PICK A GUN",
		why = "PRESS ANY ONE TO SEE IT UP CLOSE.",
	},
	{
		id = "Shells",
		at = "Shop",
		of = "ShopController",
		spot = "Shells",
		way = "Close",
		go = "NEXT",
		say = "MORE SHELLS, BETTER GUN",
		why = "BRIGHT IS BETTER THAN YOUR GUN. HOLLOW IS WORSE.",
		other = "A FULLER ROW MEANS THE GUN IS BETTER AT IT.",
	},
	{
		id = "Buy",
		at = "Shop",
		of = "ShopController",
		spot = "Counter",
		first = "Buy",
		way = "Close",
		press = true,
		costs = true,
		go = "KEEP MY MONEY",
		say = "BUY IT, OR DON'T",
		why = "IT STAYS YOURS FOREVER. SAVING UP IS FINE TOO.",
		other = "YOU CAN AFFORD THIS ONE. IT STAYS YOURS FOREVER.",
		dear = "YOUR PICK COSTS TOO MUCH FOR NOW. YOU CAN AFFORD THIS ONE.",
	},
	-- In its place, for somebody who can afford nothing that is left.
	{
		id = "Save",
		at = "Shop",
		of = "ShopController",
		spot = "Counter",
		first = "Buy",
		way = "Close",
		press = true,
		go = "NOT NOW",
		say = "SAVE UP FOR IT",
		why = "THE MENU WILL SHOW HOW MUCH YOU STILL NEED.",
	},
	{
		id = "Carry",
		at = "Shop",
		of = "ShopController",
		spot = "Counter",
		first = "Buy",
		way = "Close",
		press = true,
		go = "LATER",
		say = "TAKE IT WITH YOU",
		why = "PRESS THIS TO START EVERY ROUND WITH IT.",
	},
	{
		id = "Close",
		at = "Shop",
		of = "ShopController",
		spot = "Close",
		press = true,
		say = "BACK TO THE MENU",
		why = "COME BACK ANY TIME BETWEEN ROUNDS.",
	},
	-- ── along the row at the foot ───────────────────────────────────────────
	-- One place in the row, by whichever of the two is in it (InventoryConfig).
	if InventoryConfig.Enabled
		then {
			id = "Inventory",
			at = "Root",
			of = "MainMenuController",
			spot = "Inventory",
			go = "NEXT",
			say = "EVERYTHING YOU OWN",
			why = "PICK WHICH OF YOUR GUNS YOU START A ROUND WITH.",
		}
		else {
			id = "Loadouts",
			at = "Root",
			of = "MainMenuController",
			spot = "Loadouts",
			go = "NEXT",
			say = "WHAT YOU START WITH",
			why = "PICK WHICH OF YOUR GUNS YOU TAKE INTO A ROUND.",
		},
	{
		id = "Abilities",
		at = "Root",
		of = "MainMenuController",
		spot = "Abilities",
		go = "NEXT",
		say = "SPECIAL POWERS",
		why = "YOUR MONEY BUYS THESE TOO. TAKE TWO INTO EVERY ROUND.",
	},
	{
		id = "Career",
		at = "Root",
		of = "MainMenuController",
		spot = "Career",
		go = "NEXT",
		-- The money is the daily reward's. An order pays in levels and Scrip, so it is not said to pay money.
		say = "FREE MONEY EVERY DAY",
		why = "PICK IT UP HERE. SMALL JOBS GIVE YOU MORE REWARDS.",
	},
	{
		id = "Friends",
		at = "Root",
		of = "MenuParty",
		spot = "Friends",
		go = "NEXT",
		say = "PLAY WITH FRIENDS",
		why = "PRESS A CIRCLE TO INVITE THEM OR GET A CODE.",
	},
	{
		id = "Play",
		at = "Root",
		of = "MainMenuController",
		spot = "Play",
		press = true,
		say = "NOW PRESS PLAY",
		why = "THEN YOU CHOOSE WHAT KIND OF ROUND.",
	},
	{
		id = "Modes",
		at = "Modes",
		of = "MainMenuController",
		spot = "Modes",
		first = GameModeConfig.Modes.Campaign,
		way = "Back",
		press = true,
		go = "DONE",
		say = "START WITH CAMPAIGN",
		why = "PRESS IT TO PLAY. IT TELLS YOU WHERE TO GO.",
		-- With Campaign switched off (CampaignConfig.Enabled) there is no card to start with.
		otherSay = "PICK ANY ONE",
		other = "EACH IS ANOTHER KIND OF ROUND.",
		-- The cards' own lines (MainMenuController's MODE_ENTRIES), shorter.
		list = {
			{ "CLASSIC", string.format("%d WAVES AND LOOT ROOMS", GameModeConfig.getWaveCount()) },
			{ "VERSUS", "HALF OF YOU ARE THE ZOMBIES" },
			{ "EVERY MAN", "SURVIVE ZOMBIES AND PLAYERS" },
		},
	},
}
for _, step in STEPS do
	table.freeze(step)
end
TourConfig.Steps = table.freeze(STEPS)
-- Where it goes on for somebody who comes out of the shop.
TourConfig.AfterShop = if InventoryConfig.Enabled then "Inventory" else "Loadouts"

--[[ The card it begins with. `pays` is said only to somebody the server would pay: once in a
     profile's life, and not while saving is down. ]]
TourConfig.Offer = table.freeze({
	-- He says who he is: nobody new has met him yet.
	say = "HI, I'M WALLY",
	asked = "TAKE THE TOUR",
	why = "LET ME SHOW YOU AROUND.",
	pays = "LET ME SHOW YOU AROUND. IT PAYS %s.",
	go = "SHOW ME",
	no = "NOT NOW",
	-- How the game goes round. A PadGlyph's name, "$" for a banknote, or "Zombie".
	ring = table.freeze({
		table.freeze({ picture = "Zombie", word = "FIGHT A ROUND" }),
		table.freeze({ picture = "$", word = "GET PAID" }),
		table.freeze({ picture = "Gun", word = "BUY BETTER GUNS" }),
	}),
	again = "AND ROUND AGAIN",
})

--[[ PLAY NOW: for somebody who has never finished a round, PLAY is one press into one (UI/PlayNow), and his
     first card has it as well, loud, with the way round as the quiet one. Nobody loses the way round by it:
     it is offered again on the card after that round (Paid.whole). And whoever is alone at it is not asked
     how hard it is to be (Round/DifficultyVoteService): it is EASY.
     Off, PLAY is PLAY for everybody, and the card and the vote are as they were. ]]
TourConfig.PlayNow = true
TourConfig.Now = table.freeze({
	word = "PLAY NOW",
	line = "STRAIGHT INTO A ROUND",
	-- Asked for, and not there yet. A press then goes to the modes, to change it.
	coming = "GET READY",
	comingLine = "YOUR ROUND IS COMING  ·  PRESS TO CHANGE IT",
	all = "ALL MODES",
	-- At the foot of tonight's poster, for as long as nobody has picked.
	caption = "PRESS PLAY NOW TO START",
	captionComing = "FINDING YOUR ROUND",
	-- On his card, in the place of Offer's why, go and no.
	why = "PLAY RIGHT AWAY, OR LET ME SHOW YOU AROUND.",
	tour = "SHOW ME AROUND FIRST",
})

TourConfig.Skip = "SKIP TOUR"

-- What a step that waits for a press says in the place of its button.
TourConfig.Press = table.freeze({ Desktop = "CLICK IT", Touch = "TAP IT", Gamepad = "PRESS %s" })

--[[ The last word. Not in anybody's way: nothing is dim any more, it goes by itself, and with a
     mode picked the menu is already looking for the round. ]]
TourConfig.End = table.freeze({
	paid = "%s IS YOURS",
	unpaid = "THAT IS ALL",
	why = "GOOD LUCK, AND STAY IN THE LIGHT.",
	go = "GOT IT",
})

--[[ And once more, back in the menu after their first finished round: what that round paid, which is
     the moment the money means something. ]]
TourConfig.Paid = table.freeze({
	say = "YOU GOT PAID %s",
	why = "SPEND IT, OR SAVE FOR A BIG ONE.",
	-- When some of it was for the first match there has been (EconomyConfig.FirstMatchPay).
	first = "%s FOR YOUR FIRST MATCH. SPEND IT, OR SAVE IT.",
	go = "GOT IT",
	-- For somebody a round took out of the middle of the tour, or before they had begun it.
	rest = "SHOW ME THE REST",
	whole = "SHOW ME AROUND",
	no = "NO THANKS",
	ready = "A REWARD IS READY",
	readyWhy = "PICK IT UP HERE WHENEVER YOU LIKE.",
})

return table.freeze(TourConfig)
