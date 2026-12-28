--!nonstrict
--[[
	Store — what a name card or a name color costs, and buying it, for the two pages of INVENTORY that have one to sell.

	First the level, then the Scrip, as with everything of that kind. A press on BUY that cannot be one says what is
	missing, and what it says is only what the server would say (Economy/LookService): the price that counts is its own.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)

local Own = require(script.Parent.Own)
local SeasonWord = require(script.Parent.Parent.SeasonWord)
local UiSound = require(script.Parent.Parent.UiSound)

local SCRIP = ProgressionConfig.CurrencyName
local SIGN = ProgressionConfig.CurrencySymbol

local Store = {}

function Store.commas(value: number): string
	local text = tostring(math.max(math.floor(value), 0))
	while true do
		local replaced, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		text = replaced
		if count == 0 then
			return text
		end
	end
end

-- For a tile: the level while that is missing, and then the price.
function Store.priceShort(thing: any): string
	if Own.level() < thing.level then
		return string.format("LEVEL %d  ·  %s %d", thing.level, SIGN, thing.price)
	end
	return string.format("%s %d", SIGN, thing.price)
end

function Store.price(thing: any): string
	return string.format("FROM LEVEL %d, %d %s", thing.level, thing.price, SCRIP)
end

--[[ What the strip says of a thing that lies on the street: under which lamp, and the way there. `leave` closes INVENTORY
     and then goes (InventoryController). ]]
function Store.street(leaf: any, thing: any, leave: (() -> ()) -> ()): any
	local acts = {}
	if SeasonWord.canOpen() then
		table.insert(acts, {
			word = "THE STREET",
			line = string.format("to lamp %d", thing.place.lamp),
			look = "open",
			press = function()
				-- As with the workbench: not in the middle of a vote, and not once the menu has gone.
				if
					Own.ask("MainMenuController", "isOpen") ~= true
					or Own.ask("MapVoteController", "isOpen") == true
				then
					leaf:say("NOT RIGHT NOW. TRY AGAIN IN THE MENU.")
					return
				end
				UiSound.play(AudioConfig.UI.MenuConfirm)
				leave(function()
					SeasonWord.open(thing.place)
				end)
			end,
		})
	end
	return { name = thing.name, line = SeasonWord.how(thing.place), acts = acts }
end

-- For a tile of one of those.
function Store.lamp(thing: any): string
	return SeasonWord.short(thing.place)
end

-- How far one has come with something that is earned.
function Store.progress(thing: any): string
	return string.format("%s OF %s", Store.commas(thing.done or 0), Store.commas(thing.of or 1))
end

function Store.act(leaf: any, thing: any): any
	local level, scrip = Own.level(), Own.scrip()
	local waiting = Own.isPending(thing.id)
	local may = level >= thing.level and scrip >= thing.price
	return {
		word = if waiting then "WAIT" else "BUY",
		line = if waiting then nil else string.format("%s %d", SIGN, thing.price),
		look = if may and not waiting then "open" else "far",
		press = function()
			if waiting then
				return
			elseif level < thing.level then
				leaf:say(string.format("IT OPENS AT LEVEL %d. YOU ARE LEVEL %d.", thing.level, level))
			elseif scrip < thing.price then
				leaf:say(string.format("%d %s SHORT. EVERY LEVEL PAYS SOME.", thing.price - scrip, SCRIP))
			elseif Own.buy(thing.id) then
				UiSound.play(AudioConfig.UI.MenuConfirm)
			else
				leaf:say("ONE MOMENT. SOMETHING ELSE IS STILL BEING PAID FOR.")
			end
		end,
	}
end

return Store
