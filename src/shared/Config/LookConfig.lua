--!strict
--[[
	LookConfig — what a player looks like to the others besides their gun: the card their name is on, and the color it
	is written in.

	Everybody has the plain card. The others are bought with Scrip once the level is there, as everything of that kind
	is: first the level, then the Scrip. A few are never sold and only earned (`earn`). None of it does anything.

	The ids are what is stored, so an id is never changed or used again for something else. What a card looks like is
	UI/NameCard. More kinds come with later versions (lights, sprays), which is why it says kind everywhere.
]]

local LookConfig = {}

-- Off, nothing can be bought or put on, and everybody has the plain card.
LookConfig.Enabled = true

export type Look = {
	id: string,
	-- "Card" or "Color".
	kind: string,
	name: string,
	-- The level it opens at, and its price in Scrip. Both 0 for one that is earned.
	level: number,
	price: number,
	color: Color3?,
	--[[ For one that is earned: a counter of the lifetime record (LeaderboardConfig.blankLifetime) and how far it has to
	     be. "Alpha" is everybody who plays before Beta. ]]
	earn: { stat: string, count: number }?,
	how: string?,
}

LookConfig.Kinds = table.freeze({ "Card", "Color" })

local function card(id: string, name: string, level: number, price: number): Look
	return table.freeze({ id = id, kind = "Card", name = name, level = level, price = price })
end

local function earned(id: string, name: string, stat: string, count: number, how: string): Look
	return table.freeze({
		id = id,
		kind = "Card",
		name = name,
		level = 0,
		price = 0,
		earn = table.freeze({ stat = stat, count = count }),
		how = how,
	})
end

local function color(
	id: string,
	name: string,
	level: number,
	price: number,
	red: number,
	green: number,
	blue: number
): Look
	return table.freeze({
		id = id,
		kind = "Color",
		name = name,
		level = level,
		price = price,
		color = Color3.fromRGB(red, green, blue),
	})
end

LookConfig.List = table.freeze({
	card("CardStreetSign", "STREET SIGN", 5, 60),
	card("CardEvidenceTag", "EVIDENCE TAG", 8, 80),
	card("CardLicensePlate", "LICENSE PLATE", 12, 100),
	card("CardMovieTicket", "MOVIE TICKET", 16, 120),
	card("CardWarningTape", "WARNING TAPE", 20, 150),
	card("CardNeon", "NEON SIGN", 26, 200),
	card("CardNewMorning", "NEW MORNING", 34, 260),
	earned("CardZombieville", "ZOMBIEVILLE", "escZombieville", 3, "ESCAPE ZOMBIEVILLE 3 TIMES"),
	earned("CardClinton", "CLINTON", "escClinton", 3, "ESCAPE CLINTON 3 TIMES"),
	earned("CardCrossroads", "CROSSROADS", "escCrossroads", 3, "ESCAPE CROSSROADS 3 TIMES"),
	earned("CardBackrooms", "THE BACKROOMS", "escBackrooms", 3, "ESCAPE THE BACKROOMS 3 TIMES"),
	earned("CardAlpha", "ALPHA", "Alpha", 1, "FOR PLAYING BEFORE BETA"),

	color("ColorStreetlight", "STREETLIGHT", 3, 30, 250, 206, 104),
	color("ColorMint", "MINT", 6, 40, 128, 214, 170),
	color("ColorTvBlue", "TV BLUE", 9, 50, 112, 176, 234),
	color("ColorEmber", "EMBER", 13, 60, 240, 134, 66),
	color("ColorLilac", "LILAC", 17, 70, 190, 160, 232),
	color("ColorSwamp", "SWAMP", 21, 80, 150, 200, 92),
	color("ColorDawnPink", "DAWN PINK", 25, 90, 242, 154, 166),
	color("ColorBrick", "BRICK", 30, 100, 226, 96, 78),
}) :: { Look }

local byId: { [string]: Look } = {}
for _, look in LookConfig.List do
	byId[look.id] = look
end

function LookConfig.get(id: any): Look?
	return if typeof(id) == "string" then byId[id] else nil
end

function LookConfig.byKind(kind: string): { Look }
	local out: { Look } = {}
	for _, look in LookConfig.List do
		if look.kind == kind then
			table.insert(out, look)
		end
	end
	return out
end

--[[ Whether an earned one is had, by the player's lifetime record. It is asked every time and stored nowhere, so
     whoever had done it before there was a card for it has it at once. ]]
function LookConfig.isEarned(look: Look, lifetime: { [string]: number }): boolean
	local earn = look.earn
	if not earn then
		return false
	elseif earn.stat == "Alpha" then
		return true
	end
	return (lifetime[earn.stat] or 0) >= earn.count
end

--[[ What is worn, as attributes on the player: Attributes.Player.WornCard and WornColor. "" is the plain card, and the
     color the card has of its own. ]]
LookConfig.Attribute = table.freeze({ Card = "FL_WornCard", Color = "FL_WornColor" }) :: { [string]: string }

return table.freeze(LookConfig)
