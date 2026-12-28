--!nonstrict
--[[
	Note — IN YOUR INVENTORY: the strip of tape that says something new is theirs, over whatever else is open, with the
	way to it.

	Somebody who has just bought a gun in the shop asks where it is now. This says it at that moment and in that
	place, and a press on it goes there. It asks for nothing: it goes by itself, takes no highlight from a controller,
	and only its own strip can be pressed. It hangs under the place of the lobby's clock, and on a screen that is
	touched where it covers nothing that is pressed there (UI/FreeSpot).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local UITheme = require(Shared.Config.UITheme)

local FreeSpot = require(script.Parent.Parent.FreeSpot)
local Paper = require(script.Parent.Parent.Gunsmith.Paper)
local SafeArea = require(script.Parent.Parent.SafeArea)
local ScaleLayer = require(script.Parent.Parent.ScaleLayer)
local ShopTag = require(script.Parent.Parent.ShopTag)
local TouchLayout = require(script.Parent.Parent.TouchLayout)
local UiMotion = require(script.Parent.Parent.UiMotion)
local UiSound = require(script.Parent.Parent.UiSound)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith

-- Two lines to read and one press: no longer than that, because it lies on a page that is being used.
local STAYS = 4
local TALL = 60
local WIDEST = 430
local COMES = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local Note = {}
Note.__index = Note

function Note.new(trove: any, onGo: (page: string) -> ())
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_InventoryNote"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	-- With the lobby's clock, which has to be readable over the same screens.
	gui.DisplayOrder = UITheme.DisplayOrder.LobbyClock
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	trove:add(gui)
	local layer = ScaleLayer.new(gui, "Scaled")

	local self
	local button = Widgets.button(layer, "Go")
	-- It is not somewhere a controller has to walk past.
	button.Selectable = false
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Size = UDim2.fromOffset(WIDEST, TALL)
	Widgets.round(Paper.shadow(button, 0, 5), 4)
	local strip = Widgets.frame(button, "Strip", SMITH.TapeOpen, 0)
	strip.Size = UDim2.fromScale(1, 1)
	Widgets.round(strip, 4)
	Paper.aged(strip, SMITH.TapeFoot)
	local title = Widgets.label(strip, "Title", FONT.Body, 14, SMITH.Ink)
	title.Text = "IN YOUR INVENTORY"
	local word = Widgets.label(strip, "Word", FONT.Stencil, 21, SMITH.Ink)
	word.TextTruncate = Enum.TextTruncate.AtEnd
	local way = Widgets.label(strip, "Way", FONT.Heading, 16, SMITH.Ink)
	way.TextXAlignment = Enum.TextXAlignment.Right
	way.Text = "SEE IT >"

	self = setmetatable({
		gui = gui,
		button = button,
		strip = strip,
		title = title,
		word = word,
		way = way,
		page = "",
		shown = 0,
		tween = nil :: Tween?,
	}, Note)
	trove:connect(button.Activated, function()
		if gui.Enabled then
			UiSound.play(AudioConfig.UI.MenuConfirm)
			self:hide()
			onGo(self.page)
		end
	end)
	Widgets.press(trove, button, function(down: boolean)
		strip.BackgroundTransparency = if down then 0.2 else 0
	end)
	trove:add(SafeArea.changed:connect(function()
		if gui.Enabled then
			self:place()
		end
	end))
	return self
end

function Note.place(self: any)
	local wide = SafeArea.usable(self.gui)
	local insets = SafeArea.read()
	local words = ShopTag.width(self.word.Text, 21, FONT.Stencil)
	local across = math.clamp(words + 124, 250, math.min(WIDEST, wide - 20))
	self.button.Size = UDim2.fromOffset(across, TALL)
	-- Under the clock, and under Roblox's own bar where the screen stands upright.
	local top = math.max(insets.titleSafeY, SMITH.ClockTall + 4, insets.top + 4)
	local x = math.floor(wide * 0.5 + 0.5)
	if UITheme.Panel.StepAside and TouchLayout.now().touch then
		-- Where it takes nothing away that is pressed, and as few words as can be.
		x, top = FreeSpot.find(self.gui, across, TALL, top)
	end
	self.home = UDim2.new(0, x, 0, top)
	self.button.Position = self.home
	self.title.Position = UDim2.fromOffset(14, 7)
	self.title.Size = UDim2.fromOffset(across - 104, 18)
	self.word.Position = UDim2.fromOffset(14, 26)
	self.word.Size = UDim2.fromOffset(across - 104, 28)
	ShopTag.fit(self.word, across - 106, 21, 13)
	self.way.Position = UDim2.fromOffset(across - 90, 0)
	self.way.Size = UDim2.fromOffset(78, TALL)
end

function Note.show(self: any, page: string, words: string)
	self.page = page
	self.word.Text = words
	self.shown += 1
	local mine = self.shown
	self.gui.Enabled = true
	self:place()
	if self.tween then
		self.tween:Cancel()
		self.tween = nil
	end
	if not UiMotion.isReduced() then
		self.button.Position = self.home - UDim2.fromOffset(0, 26)
		self.tween = TweenService:Create(self.button, COMES, { Position = self.home })
		self.tween:Play()
	end
	UiSound.play(AudioConfig.UI.Pickup)
	task.delay(STAYS, function()
		if self.shown == mine then
			self:hide()
		end
	end)
end

function Note.hide(self: any)
	self.shown += 1
	self.gui.Enabled = false
end

return Note
