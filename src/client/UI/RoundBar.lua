--!strict
--[[
	RoundBar — what fills a bar with round ends.

	A round corner does not clip what is inside the box (Widgets.round), so a fill
	that is a share of the bar's width and all of its height draws its own square
	corners over the bar's round end. Rounding the fill is not enough either: a corner
	is never more than half the shorter side, so a fill three pixels long in a bar nine
	tall is a thin upright post, and its ends stand out of the curve.

	So a fill here is round, starts at the bar's left end, and while it is shorter than
	the bar is tall it is only as tall as it is long: a dot, lying inside the round end.
	Every length from nothing to full is then inside the bar, with nothing clipped and
	nothing drawn by the frame.

	── TWO IN ONE BAR ──────────────────────────────────────────────────────────
	Health and the pills on top of it, a boss's health and the piece just shot off it.
	Both start at the left end and the longer one lies underneath, so the end of the
	shorter one is a round end on the other's colour. Laid end to end instead, two round
	ends leave a notch above and below the seam.

	── NEVER EMPTY WHILE THERE IS SOMETHING IN IT ──────────────────────────────
	One point of health is under two pixels, and a bar that looks empty says dead. The
	shortest a fill gets is a dot half as tall as its bar.
]]

local Widgets = require(script.Parent.Widgets)

local RoundBar = {}

-- The shortest a fill is while it is not nothing, as a share of its bar's height.
local LEAST = 0.5

local MIDDLE_LEFT = Vector2.new(0, 0.5)
local AT_LEFT = UDim2.fromScale(0, 0.5)
local NOTHING = UDim2.new()

--[[ Hangs `fill` on the left end of the bar it is in and rounds it. Its size is
     RoundBar.size's from then on; until the first one it is nothing. ]]
function RoundBar.hang(fill: Frame): Frame
	fill.AnchorPoint = MIDDLE_LEFT
	fill.Position = AT_LEFT
	fill.Size = NOTHING
	Widgets.round(fill)
	return fill
end

-- Rounds `bar` and puts a fill in it.
function RoundBar.fill(bar: Frame, name: string, color: Color3, zIndex: number?): Frame
	Widgets.round(bar)
	local fill = Widgets.frame(bar, name, color)
	if zIndex then
		fill.ZIndex = zIndex
	end
	return RoundBar.hang(fill)
end

--[[ How large a fill is at `share` of its bar, 0 to 1. `aspect` is how many times as
     long as it is tall the bar is, which whoever sized the bar knows. ]]
function RoundBar.size(share: number, aspect: number): UDim2
	if share <= 0 or aspect <= 0 then
		return NOTHING
	end
	local length = math.min(math.max(share, LEAST / aspect), 1)
	return UDim2.fromScale(length, math.min(length * aspect, 1))
end

return RoundBar
