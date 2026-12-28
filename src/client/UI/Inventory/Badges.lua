--!nonstrict
--[[
	Badges — BADGES in INVENTORY: what has been EARNED, and what is STILL TO GET, each with the sentence that says how.

	The strip pins one to the name card, at the first, second or third place on it. There are only as many places to
	press as there would be badges: with one on the card, another goes beside it, and nobody is offered a third place
	with nothing at the second.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local BadgeConfig = require(Shared.Config.BadgeConfig)
local InventoryConfig = require(Shared.Config.InventoryConfig)
local UITheme = require(Shared.Config.UITheme)

local BadgePlate = require(script.Parent.Parent.BadgePlate)
local Leaf = require(script.Parent.Leaf)
local Own = require(script.Parent.Own)
local ShopTag = require(script.Parent.Parent.ShopTag)
local UiSound = require(script.Parent.Parent.UiSound)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith

local PAGE = "Badges"
local PLACES = table.freeze({ "FIRST", "SECOND", "THIRD" })

local MAKER = {
	size = function(_wide: number, compact: boolean): (number, number)
		return if compact then 246 else 264, if compact then 80 else 88
	end,
	build = function(tile: any)
		tile.plate = BadgePlate.new(tile.face)
		tile.name = Widgets.label(tile.face, "Name", FONT.Heading, 16, SMITH.Ink)
		tile.name.TextTruncate = Enum.TextTruncate.AtEnd
		tile.line = Widgets.label(tile.face, "Line", FONT.Body, 13, SMITH.InkSoft)
		tile.line.TextWrapped = true
		tile.line.TextYAlignment = Enum.TextYAlignment.Top
		tile.trove:add(function()
			tile.plate:destroy()
		end)
	end,
	paint = function(tile: any, thing: any, across: number, tall: number, _compact: boolean)
		local size = tall - 18
		tile.plate:resize(size)
		tile.plate.frame.Position = UDim2.fromOffset(8, (tall - size) * 0.5)
		tile.plate:set(thing.id, thing.have)
		local left = size + 18
		local room = across - left - 8
		tile.name.Text = thing.name
		tile.name.TextColor3 = if thing.have then SMITH.Ink else SMITH.InkSoft
		tile.name.Position = UDim2.fromOffset(left, 7)
		-- (The flag is in that corner while it is new.)
		local free = room - (if Own.isNew(PAGE, thing.id) then 36 else 0)
		tile.name.Size = UDim2.fromOffset(free, 20)
		ShopTag.fit(tile.name, free, 17, 12)
		tile.line.Text = thing.how
		tile.line.Position = UDim2.fromOffset(left, 27)
		tile.line.Size = UDim2.fromOffset(room, tall - 30)
		-- Three lines at the most, and whole.
		local most = 14
		while most > 12 and ShopTag.width(thing.how, most, FONT.Body) * 1.12 > room * 2 do
			most -= 1
		end
		tile.line.TextSize = most
	end,
}

--[[ What is on the card with `id` at `place`. What was there moves to where `id` was, or comes off. ]]
local function pinned(worn: { string }, id: string, place: number): string
	local out = table.clone(worn)
	local from = table.find(out, id)
	if from then
		out[from] = out[place]
		out[place] = id
	else
		out[math.min(place, #out + 1)] = id
	end
	return table.concat(out, ",")
end

local function without(worn: { string }, id: string): string
	local out = table.clone(worn)
	local at = table.find(out, id)
	if at then
		table.remove(out, at)
	end
	return table.concat(out, ",")
end

local Badges = {}

function Badges.new(host: Instance, trove: any, _context: any)
	local leaf: any
	leaf = Leaf.new(PAGE, host, trove, {
		sections = function(): { any }
			local has, mine, others = Own.badges(), {}, {}
			for _, badge in BadgeConfig.List do
				local thing = {
					key = badge.id,
					id = badge.id,
					name = badge.name,
					how = badge.how,
					have = has[badge.id] == true,
				}
				table.insert(if thing.have then mine else others, thing)
			end
			local sections = {
				{
					id = "Mine",
					title = string.format("EARNED %d OF %d", #mine, #mine + #others),
					note = if #mine == 0 then InventoryConfig.Empty.Badges else nil,
					things = mine,
					maker = MAKER,
				} :: any,
			}
			if #others > 0 then
				table.insert(
					sections,
					{ id = "Others", title = "STILL TO GET", things = others, maker = MAKER }
				)
			end
			return sections
		end,
		about = function(thing: any): any
			if not thing.have then
				return { name = thing.name, line = "STILL TO GET. " .. string.upper(thing.how), acts = {} }
			end
			local worn = Own.wornBadges()
			local at = table.find(worn, thing.id)
			local acts = {}
			for place = 1, math.min(if at then #worn else #worn + 1, BadgeConfig.Worn) do
				local there = worn[place]
				local badge = if there then BadgeConfig.get(there) else nil
				local mine = place == at
				table.insert(acts, {
					word = PLACES[place],
					line = if mine then "take it off" elseif badge then "swap" else "pin it here",
					look = if mine then "open" else "plain",
					press = function()
						UiSound.play(if mine then AudioConfig.UI.MenuBack else AudioConfig.UI.MenuConfirm)
						Own.wear(
							"Badges",
							if mine then without(worn, thing.id) else pinned(worn, thing.id, place)
						)
					end,
				})
			end
			return {
				name = thing.name,
				line = if at
					then "ON YOUR NAME CARD, " .. PLACES[at] .. " PLACE."
					else string.format("PIN IT TO YOUR NAME CARD. IT HAS ROOM FOR %d.", BadgeConfig.Worn),
				acts = acts,
			}
		end,
	})
	return leaf
end

return Badges
