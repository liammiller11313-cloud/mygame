--!nonstrict
--[[
	ClueLine — what comes next about the loot room, in words, on the counter's card.

	An arrow that turns to it, what to do and how far it is, and under that what it is:
	FIND CLUE 2  45m, ROOM SIGN. UI/ClueGuide's answer, which the sign over the thing says as
	well. VaultController owns the card, says where on it this stands, and steps it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local Arrow = require(script.Parent.Arrow)
local CampaignGuide = require(script.Parent.CampaignGuide)
local TouchLayout = require(script.Parent.TouchLayout)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font

local NEEDLE = 15
local GAP = 6
local SAY = 18
local SAY_LEAST = 11
local FAR = 14
local ROW = 21

local ClueLine = {}

-- How tall the sentence's own line is.
ClueLine.Row = ROW

local ui: any = nil
-- Where the lines stand and how wide they may be, and what was last written on them.
local place = { left = 0, wide = 0 }
local said = { say = "", far = "", pointing = false, wide = -1 }

function ClueLine.build(card: Instance)
	local needle = Arrow.new(card, "Needle", NEEDLE, COLOR.AccentBright)
	local say = Widgets.label(card, "Say", FONT.Heading, SAY, COLOR.TextPrimary)
	say.TextXAlignment = Enum.TextXAlignment.Left
	local far = Widgets.label(card, "Far", FONT.Numeric, FAR, COLOR.AccentBright)
	far.TextXAlignment = Enum.TextXAlignment.Right
	local sub = Widgets.label(card, "Sub", FONT.Body, UITheme.TextSize.Tiny, COLOR.TextSecondary)
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextTruncate = Enum.TextTruncate.AtEnd
	ui = { needle = needle, say = say, far = far, sub = sub }
	ClueLine.hide()
end

function ClueLine.hide()
	for _, piece in ui do
		piece.Visible = false
	end
	said.wide = -1
end

--[[ Stands them on the card: the sentence at `top`, `wide` across from `left`, and what it is
     under it in type of `size`, where there is room for `both`. ]]
function ClueLine.layout(left: number, top: number, wide: number, size: number, both: boolean)
	place.left, place.wide = left, wide
	ui.needle.Position = UDim2.fromOffset(left + NEEDLE / 2, top + ROW / 2)
	ui.far.Position = UDim2.fromOffset(left, top)
	ui.far.Size = UDim2.fromOffset(wide, ROW)
	ui.sub.Position = UDim2.fromOffset(left, top + ROW)
	ui.sub.Size = UDim2.fromOffset(wide, size + 2)
	ui.sub.TextSize = size
	ui.sub.Visible = both
	ui.say.Visible = true
	said.wide = -1
end

-- One frame of it: the arrow turns, the studs count, and the words change when the step does.
function ClueLine.step(step: CampaignGuide.Step)
	local turn, away, far = CampaignGuide.wayTo(step)
	local pointing = far ~= "" and away > step.reach
	-- On a card with one row there is no line under it: where to go, until they are there.
	local words = if step.alone and pointing and not ui.sub.Visible then step.alone else step.say
	if pointing then
		ui.needle.Rotation = turn
	end
	-- Three figures whatever it says, so the sentence stands still while they count.
	local widest = if pointing then "888m" else far
	if
		words ~= said.say
		or pointing ~= said.pointing
		or place.wide ~= said.wide
		or (not pointing and far ~= said.far)
	then
		said.say, said.pointing, said.wide = words, pointing, place.wide
		local before = if pointing then NEEDLE + GAP else 0
		local after = if widest == "" then 0 else TouchLayout.textWidth(widest, FAR, FONT.Numeric) + GAP
		local room = place.wide - before
		-- How far goes before the sentence is cut into: the sign over the thing says it too.
		local fits = TouchLayout.textWidth(words, SAY_LEAST, FONT.Heading) <= room - after
		local size =
			TouchLayout.fitText(words, FONT.Heading, if fits then room - after else room, SAY, SAY_LEAST)
		ui.needle.Visible = pointing
		ui.far.Visible = fits and widest ~= ""
		ui.say.Text = words
		ui.say.TextSize = size
		ui.say.Position = UDim2.fromOffset(place.left + before, ui.far.Position.Y.Offset)
		ui.say.Size = UDim2.fromOffset(room, ROW)
	end
	if far ~= said.far then
		said.far = far
		ui.far.Text = far
	end
	if ui.sub.Text ~= step.sub then
		ui.sub.Text = step.sub
	end
	ui.sub.TextColor3 = if step.warn then COLOR.Danger else COLOR.TextSecondary
end

return ClueLine
