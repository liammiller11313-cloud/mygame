--!nonstrict
--[[
	Leaf — a page of things in INVENTORY: the tiles (Grid) and the strip under them (Tray).

	WEAPONS, COSMETICS, NAME CARDS and BADGES are each one of these. A page says two things: what there is
	(`sections`), and what the strip says of the picked one (`about`). The rest is the same on all four: one thing is
	always picked, a press picks another, whatever has just come is shown and lit, and a controller goes from the
	tile to what can be done with it with A and back with B.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.Parent.GamepadFocus)
local Grid = require(script.Parent.Grid)
local Own = require(script.Parent.Own)
local Tray = require(script.Parent.Tray)
local UiSound = require(script.Parent.Parent.UiSound)
local Widgets = require(script.Parent.Parent.Widgets)

local SMITH = UITheme.Gunsmith

-- Under this height it is a phone lying down.
local COMPACT = 440

export type Way = {
	sections: () -> { Grid.Section },
	about: (thing: any) -> Tray.About,
	-- Which one is picked when the page is opened, or nil for the first.
	start: (() -> string?)?,
	-- Heard when another one is picked, and with nil when the page goes.
	picked: ((thing: any?) -> ())?,
}

local Leaf = {}
Leaf.__index = Leaf

function Leaf.new(id: string, host: Instance, trove: any, way: Way)
	local root = Widgets.frame(host, id, SMITH.Paper, 1)
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	local self
	self = setmetatable({
		id = id,
		root = root,
		way = way,
		picked = nil :: string?,
		awake = false,
		grid = Grid.new(root, trove, function(key: string, again: boolean)
			if again then
				-- A, or a second press: on to what can be done.
				if Own.ask("InputController", "getScheme") == "Gamepad" then
					GamepadFocus.capture(self.tray:button())
				end
				return
			end
			UiSound.play(AudioConfig.UI.MenuHover)
			self:pick(key)
		end),
		tray = Tray.new(root, trove),
	}, Leaf)
	self.grid.isNew = function(key: string): boolean
		return Own.isNew(id, key)
	end
	return self
end

local function tell(self: any)
	local thing = self.grid:thing(self.picked)
	self.tray:set(if thing then self.way.about(thing) else nil)
end

function Leaf.pick(self: any, key: string)
	self.picked = key
	self.grid:pick(key)
	tell(self)
	if self.way.picked then
		self.way.picked(self.grid:thing(key))
	end
end

function Leaf.refresh(self: any)
	if not self.awake then
		return
	end
	self.grid:set(self.way.sections())
	if not self.grid:thing(self.picked) then
		local first = self.grid:first()
		if first then
			self:pick(first.key)
		else
			self.picked = nil
		end
	end
	tell(self)
end

function Leaf.show(self: any)
	self.awake = true
	self.root.Visible = true
	local wanted = if self.way.start then self.way.start() else nil
	self.grid:set(self.way.sections())
	-- Not when it would have to be scrolled to: what is on top of a page is what is seen first.
	if wanted and not self.grid:onTop(wanted) then
		wanted = nil
	end
	-- What is new is what somebody has come for.
	for _, tile in self.grid.order do
		if Own.isNew(self.id, tile.key) then
			wanted = tile.key
			break
		end
	end
	local thing = self.grid:thing(wanted) or self.grid:first()
	self.grid:top()
	if thing then
		self:pick(thing.key)
		if wanted then
			self.grid:reveal(thing.key)
		end
	end
	tell(self)
	self.grid:wake()
end

function Leaf.hide(self: any)
	self.awake = false
	self.root.Visible = false
	self.grid:rest()
	if self.way.picked then
		self.way.picked(nil)
	end
end

function Leaf.layout(self: any, wide: number, tall: number, _touch: boolean)
	local compact = tall < COMPACT
	local foot = Tray.height(wide, compact)
	self.tray:layout(0, tall - foot, wide, foot, compact)
	self.grid:layout(wide, tall - foot - (if compact then 6 else 10), compact)
end

-- What has just come, with the page open: it is shown, picked and lit.
function Leaf.arrive(self: any, keys: { string })
	if not self.awake or not self.grid:thing(keys[1]) then
		return
	end
	self:pick(keys[1])
	self.grid:reveal(keys[1])
	self.grid:glow(keys)
end

function Leaf.landing(self: any): GuiObject?
	return self.grid:button(self.picked)
end

function Leaf.back(self: any): boolean
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(self.tray.root) then
		self.grid:focus(self.picked)
		return true
	end
	return false
end

-- `good` for something that worked; else it is why something did not, and sounds like it.
function Leaf.say(self: any, text: string, good: boolean?)
	if not good then
		UiSound.play(AudioConfig.UI.MenuBack)
	end
	self.tray:say(text, good)
end

return Leaf
