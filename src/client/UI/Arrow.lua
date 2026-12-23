--!strict
--[[
	Arrow — an arrow drawn from three round bars, for whatever has to say "that way".

	The Campaign's card has one beside its sentence, and the sign beside the crosshair a
	larger one (UI/CampaignController, UI/WaypointController). They say the same thing and
	turn together, so they are one drawing. Frames and corners alone: no picture to wait
	for, and round at the ends like every bar on the HUD.

	Rotation on what comes back is what turns it, about its middle: 0 points up.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local Widgets = require(script.Parent.Widgets)

-- Shares of the box it is drawn in: how thick the bars are, how far the stem stops short of
-- the box's top and foot, and how long the two bars of the head are.
local THICK = 0.17
local AIR = 0.06
local HEAD = 0.54
-- How far the dark edge stands out all round one that is drawn straight on the world.
local BACK = 1.5

local Arrow = {}

local function bar(parent: Frame, color: Color3, across: number, tall: number, at: Vector2, turn: number)
	local piece = Widgets.frame(parent, "Bar", color, 0)
	piece.AnchorPoint = Vector2.new(0.5, 0.5)
	piece.Position = UDim2.fromOffset(at.X, at.Y)
	piece.Size = UDim2.fromOffset(across, tall)
	piece.Rotation = turn
	Widgets.round(piece)
end

-- One `size` across in `color`, with a dark edge if it is `backed`.
function Arrow.new(parent: Instance, name: string, size: number, color: Color3, backed: boolean?): Frame
	local holder = Widgets.frame(parent, name, color, 1)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(size, size)
	local thick, head = size * THICK, size * HEAD
	-- Where the three bars meet, and how far down each side the middle of a head bar is.
	local tip = Vector2.new(size / 2, size * AIR + thick / 2)
	local slope = (head - thick) / 2 * math.sqrt(0.5)
	for _, edge in if backed then { BACK, 0 } else { 0 } do
		local ink = if edge > 0 then UITheme.Color.Background else color
		local out = edge * 2
		bar(holder, ink, thick + out, size * (1 - AIR * 2) + out, Vector2.new(size / 2, size / 2), 0)
		bar(holder, ink, head + out, thick + out, tip + Vector2.new(slope, slope), 45)
		bar(holder, ink, head + out, thick + out, tip + Vector2.new(-slope, slope), -45)
	end
	return holder
end

return Arrow
