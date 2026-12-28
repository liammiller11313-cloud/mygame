--!nonstrict
--[[
	Kits — LOADOUT in INVENTORY: the three kits, which are the first thing on this screen because this is where they
	have always been.

	It is LoadoutController's own editor, taken out of its panel and hung in this page as it is: the cards, the rows,
	the lists, the turning gun and what every one of them does. So there is one editor, and what is mended in it is
	mended in both places. At the start of a round it goes on opening by itself, with none of this around it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local LoadoutController = require(script.Parent.Parent.LoadoutController)
local Widgets = require(script.Parent.Parent.Widgets)

local Kits = {}
Kits.__index = Kits

function Kits.new(host: Instance, trove: any, context: any)
	local root = Widgets.frame(host, "Loadout", UITheme.Gunsmith.Paper, 1)
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	trove:add(root)
	return setmetatable({
		root = root,
		context = context,
		-- Its letters are the ones of the dark panels, so the sheet under them is dark.
		slate = true,
		wide = 0,
		tall = 0,
	}, Kits)
end

function Kits.show(self: any)
	self.root.Visible = true
	LoadoutController:hang(self.root, self.context.leave)
	LoadoutController:hangAt(self.wide, self.tall)
end

function Kits.hide(self: any)
	self.root.Visible = false
	LoadoutController:takeDown()
end

function Kits.layout(self: any, wide: number, tall: number, _touch: boolean)
	self.wide, self.tall = wide, tall
	if self.root.Visible then
		LoadoutController:hangAt(wide, tall)
	end
end

-- (It hears of every change by itself.)
function Kits.refresh(_self: any) end

function Kits.arrive(_self: any, _keys: { string }) end

function Kits.landing(_self: any): GuiObject?
	return LoadoutController:hangsOn()
end

function Kits.back(_self: any): boolean
	return LoadoutController:hangBack()
end

return Kits
