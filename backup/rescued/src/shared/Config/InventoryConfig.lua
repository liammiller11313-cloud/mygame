--!strict
--[[
	InventoryConfig — INVENTORY, the screen for everything that belongs to a player: what is on which page,
	in which order, and what the page says while there is nothing on it yet.

	The first page is the three kits, which had this place in the menu's row to themselves. Off, they have it
	again: the row says LOADOUTS and opens them, and nothing else is seen of any of this.
]]

local InventoryConfig = {}

InventoryConfig.Enabled = true

export type Page = {
	id: string,
	word: string,
	-- On the sheet, over what is there.
	title: string,
}

InventoryConfig.Pages = table.freeze({
	table.freeze({ id = "Loadout", word = "LOADOUT", title = "WHAT YOU START WITH" }),
	table.freeze({ id = "Weapons", word = "WEAPONS", title = "YOUR WEAPONS" }),
	table.freeze({ id = "Cosmetics", word = "COSMETICS", title = "YOUR COSMETICS" }),
	table.freeze({ id = "Cards", word = "NAME CARDS", title = "YOUR NAME CARDS" }),
	table.freeze({ id = "Badges", word = "BADGES", title = "YOUR BADGES" }),
	table.freeze({ id = "Records", word = "RECORDS", title = "YOUR RECORDS" }),
}) :: { Page }

-- So many of the badges can be put on a name card.
InventoryConfig.BadgesWorn = 3

--[[ What comes first, for somebody who has nothing on a page. ]]
InventoryConfig.Empty = table.freeze({
	Weapons = "EVERYBODY STARTS WITH THESE. KILLS PAY DOLLARS, AND DOLLARS BUY THE NEXT GUN.",
	Cosmetics = "NOTHING HERE YET. EVERY LEVEL PAYS SCRIP, AND SCRIP BUYS PAINT, CHARMS AND NAMES.",
	Cards = "EVERYBODY HAS THE PLAIN ONE. THE FIRST SIGN COMES AT LEVEL 5.",
	Badges = "THE FIRST ONE IS EASY: STAY UNTIL THE END OF A ROUND, WIN OR LOSE.",
	Records = "NO ROUNDS YET. PLAY ONE, AND IT IS WRITTEN DOWN HERE.",
})

--[[ How something that is never sold is come by, where neither a lamp nor a badge says it. By its id, else by
     what the id begins with. ]]
InventoryConfig.HowEarned = table.freeze({
	PaintAlpha = "FOR PLAYING BEFORE BETA",
	CardAlpha = "FOR PLAYING BEFORE BETA",
	Card = "5 STAMPS ON THAT MAP",
	Spray = "3 STAMPS ON THAT MAP",
}) :: { [string]: string }

InventoryConfig.OfAll = "%d of %d. The rest is in the SHOP."
InventoryConfig.AllOfThem = "All %d of them. There is nothing left to buy."

return table.freeze(InventoryConfig)
