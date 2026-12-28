--!nonstrict
--[[
	Card — a name card in INVENTORY, with one's own name on it: the big one at the avatar's feet, and the small one on
	every tile of the page NAME CARDS.

	What a card looks like is UI/NameCard, which everybody else's screen draws as well. This only fills it in: the
	player's own name and level, what they wear, and in its place what they are trying on.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LookConfig = require(Shared.Config.LookConfig)

local NameCard = require(script.Parent.Parent.NameCard)
local Own = require(script.Parent.Own)

local player = Players.LocalPlayer

local Card = {}
Card.__index = Card

function Card.new(parent: Instance, width: number)
	return setmetatable({ card = NameCard.new(parent, width), wide = width }, Card)
end

--[[ `trying` is what is looked at and not worn: { Card = id } or { Color = id }, "" for none. ]]
function Card.show(self: any, trying: { [string]: string }?)
	local info: any = table.clone(NameCard.of(player))
	-- Both by what is worn here and now, which a press has just changed.
	local card = if trying and trying.Card then trying.Card else Own.worn("Card")
	local color = if trying and trying.Color then trying.Color else Own.worn("Color")
	local look = LookConfig.get(color)
	info.card = if card ~= "" and LookConfig.Enabled then card else nil
	info.color = if look and LookConfig.Enabled then look.color else nil
	self.card:show(info)
end

function Card.resize(self: any, width: number)
	if self.wide ~= width then
		self.wide = width
		self.card:resize(width)
	end
end

-- Whether anybody is looking: one of them has a bad contact, and flickers.
function Card.live(self: any, on: boolean)
	self.card:live(on)
end

function Card.root(self: any): GuiObject
	return self.card.root
end

function Card.destroy(self: any)
	self.card:destroy()
end

return Card
