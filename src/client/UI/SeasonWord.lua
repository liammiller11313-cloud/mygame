--!nonstrict
--[[
	SeasonWord — what THE LONG NIGHT has to do with a thing, for every screen that was there before it.

	A paint, a charm, a color, a card or a name that lies under a lamp of the street is not to be had for a level and a
	price while the season goes on, so INVENTORY and the workbench must not promise it for one. They say LAMP 12
	there, and lead to THE STREET. Both ask here, so that they cannot come to say it in two ways, and so that the one
	rule is kept in one place: without a season there is nothing about lamps on any screen, and a thing nobody can get
	is on no shelf. What somebody has is theirs, with a season and without.

	Which lamp a thing lies under is read out of SeasonConfig, and how far the street is lit out of the mirror
	(ProgressionController:getSeason). The page itself is UI/SeasonController; where that is missing or switched off,
	the words stand and there is no way there.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local SeasonConfig = require(Shared.Config.SeasonConfig)

local SIGN = ProgressionConfig.CurrencySymbol

export type Place = {
	lamp: number,
	-- It lies in the second row, beside the lamp's gift, for this much Scrip once the lamp is lit.
	price: number?,
}

local SeasonWord = {}

-- "Paint:RainPaint" and where it lies. The street does not change while the game runs.
local places: { [string]: Place } = {}
for index, lamp in SeasonConfig.Lamps do
	for _, gift in { lamp.gift, lamp.also } do
		if gift and gift.id then
			places[gift.kind .. ":" .. gift.id] = table.freeze({ lamp = index })
		end
	end
	local more = lamp.more
	if more and more.id then
		places[more.kind .. ":" .. more.id] = table.freeze({ lamp = index, price = more.price })
	end
end

-- The player's season as the server last told it, or nil: there is none, it is over, or nothing has been heard yet.
function SeasonWord.now(): any
	local mirror = Registry.find("ProgressionController")
	local season = if mirror and typeof(mirror.getSeason) == "function" then mirror:getSeason() else nil
	if typeof(season) ~= "table" or not SeasonConfig.Enabled then
		return nil
	end
	local ends = tonumber(season.endsAt) or 0
	return if ends > 0 and Workspace:GetServerTimeNow() >= ends then nil else season
end

-- `kind` is "Paint", "Charm" or "Look", as SeasonConfig has it.
function SeasonWord.placeOf(kind: string, id: string): Place?
	return places[kind .. ":" .. id]
end

--[[ Whether a thing belongs on a shelf: `definition` is its row in GunsmithConfig or LookConfig. Everything does that
     has nothing to do with the season, and everything one has. ]]
function SeasonWord.shown(definition: any, have: boolean): boolean
	return have or definition.season ~= true or SeasonWord.now() ~= nil
end

function SeasonWord.isLit(place: Place): boolean
	local season = SeasonWord.now()
	return season ~= nil and place.lamp <= SeasonConfig.litBy(tonumber(season.watts) or 0)
end

-- For a tile or a tape: LAMP 12, and LAMP 12 IS LIT once there is something to be fetched.
function SeasonWord.short(place: Place): string
	return string.format(if SeasonWord.isLit(place) then "LAMP %d IS LIT" else "LAMP %d", place.lamp)
end

-- For the strip under them: how one comes by it, in a sentence.
function SeasonWord.how(place: Place): string
	local lit = SeasonWord.isLit(place)
	if place.price then
		return string.format(
			if lit
				then "LAMP %d IS LIT. YOU CAN GET IT ON THE STREET FOR %s %d."
				else "IT LIES BESIDE LAMP %d OF THE LONG NIGHT. LIGHT THAT, AND IT IS %s %d.",
			place.lamp,
			SIGN,
			place.price
		)
	end
	return string.format(
		if lit
			then "LAMP %d IS LIT, AND THIS IS YOURS. TAKE IT ON THE STREET."
			else "IT LIES UNDER LAMP %d OF THE LONG NIGHT. LIGHT THAT, AND IT IS YOURS.",
		place.lamp
	)
end

-- Whether there is a page to go to.
function SeasonWord.canOpen(): boolean
	local street = Registry.find("SeasonController")
	return SeasonWord.now() ~= nil and street ~= nil and typeof(street.open) == "function"
end

function SeasonWord.open(place: Place)
	if SeasonWord.canOpen() then
		local street: any = Registry.find("SeasonController")
		street:open(place.lamp)
	end
end

return SeasonWord
