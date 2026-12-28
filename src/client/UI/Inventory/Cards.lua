--!nonstrict
--[[
	Cards — NAME CARDS in INVENTORY: YOURS, and STILL TO GET.

	Every card is drawn with the player's own name on it, as everybody else would see it, and the one that is picked
	lies at the avatar's feet for as long as it is: nobody has to buy one to know what it looks like with their name.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local InventoryConfig = require(Shared.Config.InventoryConfig)
local UITheme = require(Shared.Config.UITheme)

local Card = require(script.Parent.Card)
local Leaf = require(script.Parent.Leaf)
local Own = require(script.Parent.Own)
local ShopTag = require(script.Parent.Parent.ShopTag)
local Store = require(script.Parent.Store)
local UiSound = require(script.Parent.Parent.UiSound)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith

local PAGE = "Cards"
local FOOT = 40

local function isWorn(thing: any): boolean
	return thing.have and Own.worn("Card") == thing.id
end

local function lineOf(thing: any): string
	if isWorn(thing) then
		return "WORN"
	elseif thing.have then
		return if thing.id == "" then "EVERYBODY HAS IT" else "YOURS"
	elseif thing.of then
		return Store.progress(thing)
	elseif thing.place then
		return Store.lamp(thing)
	end
	return Store.priceShort(thing)
end

local MAKER = {
	size = function(_wide: number, compact: boolean): (number, number)
		return if compact then 176 else 200, 100
	end,
	tall = function(across: number, _compact: boolean): number
		return math.floor((across - 18) / 4) + FOOT + 16
	end,
	-- A card says who it is and which level.
	words = function(_thing: any): boolean
		return true
	end,
	build = function(tile: any)
		tile.name = Widgets.label(tile.face, "Name", FONT.Heading, 16, SMITH.Ink)
		tile.name.TextTruncate = Enum.TextTruncate.AtEnd
		tile.line = Widgets.label(tile.face, "Line", FONT.Body, 13, SMITH.InkSoft)
		tile.line.TextTruncate = Enum.TextTruncate.AtEnd
	end,
	paint = function(tile: any, thing: any, across: number, tall: number, _compact: boolean)
		local wide = across - 12
		if not tile.card then
			tile.card = Card.new(tile.face, wide)
			tile.card:root().Position = UDim2.fromOffset(6, 6)
			tile.card:live(false)
			tile.trove:add(function()
				tile.card:destroy()
			end)
		end
		tile.card:resize(wide)
		tile.card:show({ Card = thing.id })
		tile.name.Text = thing.name
		tile.name.Position = UDim2.fromOffset(8, tall - FOOT + 2)
		tile.name.Size = UDim2.fromOffset(wide - 4, 20)
		ShopTag.fit(tile.name, wide - 4, 17, 12)
		tile.line.Text = lineOf(thing)
		tile.line.Position = UDim2.fromOffset(8, tall - FOOT + 21)
		tile.line.Size = UDim2.fromOffset(wide - 4, 16)
		tile.line.TextColor3 = if isWorn(thing) then SMITH.Better:Lerp(SMITH.Ink, 0.3) else SMITH.InkSoft
	end,
	-- A stamp that lies crooked on a card would go on being drawn over the edge of the list.
	cut = function(tile: any, on: boolean)
		if not on then
			for _, piece in tile.hidden or {} do
				piece.Visible = true
			end
			tile.hidden = nil
			return
		end
		tile.hidden = {}
		for _, piece in if tile.card then tile.card:root():GetDescendants() else {} do
			if piece:IsA("GuiObject") and piece.Rotation ~= 0 and piece.Visible then
				piece.Visible = false
				table.insert(tile.hidden, piece)
			end
		end
	end,
	picture = function(tile: any, on: boolean)
		if tile.card then
			tile.card:live(on)
		end
	end,
}

local Cards = {}

function Cards.new(host: Instance, trove: any, context: any)
	local leaf: any
	leaf = Leaf.new(PAGE, host, trove, {
		sections = function(): { any }
			local mine, others = {}, {}
			for _, thing in Own.cards() do
				table.insert(if thing.have then mine else others, thing)
			end
			local sections = {
				{
					id = "Mine",
					title = "YOURS",
					note = if #mine == 1 then InventoryConfig.Empty.Cards else nil,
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
		start = function(): string?
			return Own.worn("Card")
		end,
		picked = function(thing: any?)
			context.try(if thing then { Card = thing.id } else nil)
		end,
		about = function(thing: any): any
			if thing.have then
				local worn = isWorn(thing)
				local plain = thing.id == ""
				return {
					name = thing.name,
					line = if worn
						then (if plain
							then "YOU HAVE THIS ONE ON. EVERYBODY SEES IT BY YOUR NAME."
							else "YOU ARE WEARING IT. EVERYBODY SEES IT BY YOUR NAME.")
						else "EVERYBODY SEES IT BY YOUR NAME, IN THE PLAYER LIST.",
					acts = {
						{
							word = if worn then "WORN" else "WEAR IT",
							line = if worn and not plain then "press to take off" else nil,
							look = if worn then (if plain then "far" else "plain") else "open",
							press = function()
								if worn and plain then
									leaf:say(
										"THIS IS WHAT YOU WEAR WITHOUT ANY OTHER. PICK ONE TO CHANGE IT."
									)
									return
								end
								UiSound.play(
									if worn then AudioConfig.UI.MenuBack else AudioConfig.UI.MenuConfirm
								)
								Own.wear("Card", if worn then "" else thing.id)
							end,
						},
					},
				}
			elseif thing.of then
				return {
					name = thing.name,
					line = string.format("%s. SO FAR: %s.", thing.how or "", Store.progress(thing)),
					acts = {},
				}
			elseif thing.place then
				return Store.street(leaf, thing, context.leave)
			end
			return { name = thing.name, line = Store.price(thing), acts = { Store.act(leaf, thing) } }
		end,
	})
	return leaf
end

return Cards
