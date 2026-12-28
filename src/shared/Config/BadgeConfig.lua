--!strict
--[[
	BadgeConfig — the badges: what each is called, what it is for, and which of Roblox's badges it is.

	A badge is earned in the game first and kept in the player's profile (ProfileService, `badges`). The one on
	Roblox is a second thing that follows it: with `badgeId` 0 there is none yet, the game's own is shown all the
	same, and whoever has it gets Roblox's at their next join after the id has been put in here. So the owner can
	upload them a few a day (five are free) and nobody misses one.

	THE ORDER IS THE ORDER ON THE PAGE. A new one goes where it belongs in it; the ids are what is stored, so an id
	is never changed or used again for something else.

	Where they are earned is Economy/BadgeService. `how` is the sentence a player reads, so what the service asks has
	to be exactly that.
]]

local BadgeConfig = {}

-- Off, nobody earns one, nothing is shown and nothing is stored.
BadgeConfig.Enabled = true

export type Badge = {
	id: string,
	name: string,
	how: string,
	-- The badge's id on Roblox, 0 while it has none.
	badgeId: number,
	-- One letter or figure, drawn on the badge until its picture is there.
	letter: string,
}

local function badge(id: string, name: string, letter: string, how: string, badgeId: number?): Badge
	return table.freeze({ id = id, name = name, letter = letter, how = how, badgeId = badgeId or 0 })
end

BadgeConfig.List = table.freeze({
	badge(
		"FirstNight",
		"FIRST NIGHT",
		"1",
		"Stay until the end of a round of Campaign, Classic or Versus, win or lose.",
		1992207145760223
	),
	badge("FirstLight", "FIRST LIGHT", "L", "Win a round."),
	badge("EscapedZombieville", "ESCAPED ZOMBIEVILLE", "Z", "Escape Zombieville in Campaign."),
	badge("EscapedClinton", "ESCAPED CLINTON", "C", "Escape Clinton in Campaign.", 3274350649891594),
	badge("EscapedCrossroads", "ESCAPED CROSSROADS", "X", "Escape Crossroads in Campaign.", 3436652096546898),
	badge(
		"EscapedBackrooms",
		"ESCAPED THE BACKROOMS",
		"B",
		"Escape the Backrooms in Campaign.",
		284668734480713
	),
	badge("AlphaSurvivor", "ALPHA SURVIVOR", "A", "Play before Beta.", 2263056331576456),
	badge("LightsOn", "LIGHTS ON", "T", "Turn a tower's light on."),
	badge("LootRoom", "LOOT ROOM", "R", "Open a loot room in Classic."),
	badge("FoundWally", "FOUND WALLY", "W", "Pick up Wally."),
	badge("Lifeline", "LIFELINE", "+", "Get 25 teammates back up."),
	badge("CloseWork", "CLOSE WORK", "K", "500 kills with a blade or a club."),
	badge("BigGame", "BIG GAME", "G", "Bring down 10 bosses."),
	badge("MyOwnGun", "MY OWN GUN", "M", "Name a gun, paint it and hang a charm on it."),
	badge("SevenNights", "SEVEN NIGHTS", "7", "Finish a week's three orders."),
	badge("LastOneStanding", "LAST ONE STANDING", "E", "Win EVERY MAN FOR THEMSELVES."),
	badge("AllAlone", "ALL ALONE", "O", "Win a round alone."),
	badge("SurvivedHard", "SURVIVED HARD", "H", "Win on HARD and be alive at the end."),
	badge("SurvivedDevil", "SURVIVED DEVIL", "D", "Win on DEVIL and be alive at the end."),
}) :: { Badge }

local byId: { [string]: Badge } = {}
local order: { string } = {}
for index, entry in BadgeConfig.List do
	byId[entry.id] = entry
	order[index] = entry.id
end

BadgeConfig.Order = table.freeze(order)

function BadgeConfig.get(id: any): Badge?
	return if typeof(id) == "string" then byId[id] else nil
end

-- So many can be pinned to a name card.
BadgeConfig.Worn = 3

--[[ What is worn as it is stored and put on the player (Attributes.Player.WornBadges): the ids, with commas between
     them. Unknown ones, a second time the same and more than fit are left out. ]]
function BadgeConfig.split(worn: any): { string }
	local out: { string } = {}
	if typeof(worn) ~= "string" or #worn > 200 then
		return out
	end
	for id in string.gmatch(worn, "[^,]+") do
		if #out < BadgeConfig.Worn and byId[id] and not table.find(out, id) then
			table.insert(out, id)
		end
	end
	return out
end

-- The badge's own picture on Roblox, or "" while it has none.
function BadgeConfig.picture(id: any): string
	local entry = BadgeConfig.get(id)
	return if entry and entry.badgeId > 0
		then string.format("rbxthumb://type=BadgeIcon&id=%d&w=150&h=150", entry.badgeId)
		else ""
end

return table.freeze(BadgeConfig)
