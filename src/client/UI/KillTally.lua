--!strict
--[[
	KillTally — how many each of the team has killed this round, beside their health.

	A number at the end of every survivor's panel, so the four of them read down as one
	column: yours with a skull before it and larger, a teammate's small and in their own
	colour. HudController owns the panels and TeamPanel hands them here.

	── IT COUNTS NOTHING ───────────────────────────────────────────────────────
	The number is Attributes.Player.RoundKills, which is the `kills` of the row the
	results are drawn from (StatsService). A count kept here off the kill feed would be
	a second answer, and the one time the two differed would be the end of the round,
	with both on the screen inside a second.

	── ONE BEAT, HOWEVER MANY ──────────────────────────────────────────────────
	Forty dead in one blast arrive as one number or as forty. Hearing it only notes it;
	step writes the last one once a frame, and beats once. The beat is small, because it
	happens three hundred times a round, and larger at 25, 50, 100, 150 and every
	hundred after that. A teammate's number never moves: it is there to be looked at,
	not to call for it. No sound in either: a kill has its own (KillConfirm, KillRun).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local TEXT = UITheme.TextSize
local PA = Attributes.Player

-- Between a panel and its number, and room for four figures and the skull.
local GAP = 10
local WIDTH = 84
local SKULL = 17
local SKULL_GAP = 6
-- How wide a figure is, as a share of how high.
local FIGURE = 0.44

local BEAT, BEAT_TIME = 1.14, 0.16
local MARK, MARK_TIME = 1.5, 0.5
-- How long the number stays bright at one of the marks.
local MARK_LIT = 1.2

type Tally = {
	holder: Frame,
	label: TextLabel,
	mine: boolean,
	skull: Skull?,
	punch: UiMotion.Punch,
	-- What it says, and what it is to say from the next frame.
	shown: number,
	want: number,
	lit: number,
}

export type Skull = {
	frame: Frame,
	paint: (color: Color3) -> (),
	fade: (transparency: number) -> (),
}

local KillTally = {}

local enabled = true
local tallies: { [any]: Tally } = {}

--[[ A skull `size` high and as wide, drawn from round pieces: the head, the teeth under
     it, and two eyes in `ground`, which is whatever it stands on. ]]
function KillTally.skull(parent: Instance, size: number, color: Color3, ground: Color3?): Skull
	local frame = Widgets.frame(parent, "Skull", color, 1)
	frame.Size = UDim2.fromOffset(size, size)
	local bone: { Frame } = {}
	local hollow: { Frame } = {}
	local function piece(
		into: { Frame },
		tone: Color3,
		x: number,
		y: number,
		w: number,
		h: number,
		round: number?
	)
		local part = Widgets.frame(frame, "Piece", tone, 0)
		part.AnchorPoint = Vector2.new(0.5, 0)
		part.Position = UDim2.fromScale(x, y)
		part.Size = UDim2.fromScale(w, h)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(round or 0.5, 0)
		corner.Parent = part
		table.insert(into, part)
	end
	local dark = ground or COLOR.Background
	piece(bone, color, 0.5, 0, 0.92, 0.76, 0.48)
	piece(bone, color, 0.5, 0.6, 0.52, 0.4, 0.22)
	piece(hollow, dark, 0.31, 0.32, 0.23, 0.25)
	piece(hollow, dark, 0.69, 0.32, 0.23, 0.25)
	piece(hollow, dark, 0.5, 0.8, 0.07, 0.2, 0)

	return {
		frame = frame,
		paint = function(tone: Color3)
			for _, part in bone do
				part.BackgroundColor3 = tone
			end
		end,
		fade = function(transparency: number)
			for _, part in bone do
				part.BackgroundTransparency = transparency
			end
			for _, part in hollow do
				part.BackgroundTransparency = transparency
			end
		end,
	}
end

--[[ Which mark a count has passed: 25, 50, 100, 150, 200, 300 and on. Two counts with
     the same answer have no mark between them. ]]
function KillTally.mark(count: number): number
	if count >= 200 then
		return 3 + math.floor(count / 100)
	end
	return if count >= 150
		then 4
		elseif count >= 100 then 3
		elseif count >= 50 then 2
		elseif count >= 25 then 1
		else 0
end

-- The server's number, or nil before there has been a round to have one in.
local function countOf(target: Player): number?
	return tonumber(target:GetAttribute(PA.RoundKills))
end

--[[ Whether there is anything to say. Somebody who is only watching has no count to
     speak of, and "0" beside AWAY is a thing to be sorry about. ]]
local function refresh(record: any, tally: Tally)
	local count = countOf(record.player)
	local away = Attributes.get(record.player, PA.State, "") == Enums.SurvivorState.Spectating
	tally.holder.Visible = enabled and count ~= nil and not (away and count == 0)
end

--[[ Gives a panel its number. The record is HudController's; its trove takes the
     listeners and its frame takes the rest. ]]
function KillTally.attach(record: any)
	local mine = record.player == game:GetService("Players").LocalPlayer
	local holder = Widgets.frame(record.frame, "Kills", COLOR.Panel, 1)
	holder.AnchorPoint = Vector2.new(0, 0.5)
	holder.Position = UDim2.new(1, GAP, 0.5, 0)
	holder.Size = UDim2.fromOffset(WIDTH, TEXT.Large + 4)
	local scale = Instance.new("UIScale")
	scale.Parent = holder

	local label = Widgets.label(
		holder,
		"Count",
		FONT.Numeric,
		if mine then TEXT.Large else TEXT.Small,
		if mine then COLOR.TextPrimary else record.identity
	)
	local skull: Skull? = nil
	if mine then
		local drawn = KillTally.skull(holder, SKULL, COLOR.TextPrimary)
		drawn.frame.AnchorPoint = Vector2.new(0, 0.5)
		drawn.frame.Position = UDim2.fromScale(0, 0.5)
		skull = drawn
		label.Position = UDim2.fromOffset(SKULL + SKULL_GAP, 0)
	end
	label.Size = UDim2.fromScale(1, 1)
	-- It stands on the world, with no plate of its own.
	Widgets.outlined(label)

	local count = countOf(record.player) or 0
	label.Text = tostring(count)
	local tally: Tally = {
		holder = holder,
		label = label,
		mine = mine,
		skull = skull,
		punch = UiMotion.Punch.new(scale),
		shown = count,
		want = count,
		lit = 0,
	}
	tallies[record] = tally
	record.trove:add(function()
		tallies[record] = nil
	end)
	record.trove:connect(record.player:GetAttributeChangedSignal(PA.RoundKills), function()
		tally.want = countOf(record.player) or 0
		refresh(record, tally)
	end)
	record.trove:connect(record.player:GetAttributeChangedSignal(PA.State), function()
		refresh(record, tally)
	end)
	refresh(record, tally)
end

-- A teammate's number is their name's colour, whatever that is by now: grey for the dead.
function KillTally.paint(record: any)
	local tally = tallies[record]
	if tally and not tally.mine then
		tally.label.TextColor3 = record.name.TextColor3
	end
end

-- One frame of one panel: two comparisons, for as long as nobody has killed anything.
function KillTally.step(record: any, dt: number)
	local tally = tallies[record]
	if not tally then
		return
	end
	if tally.want ~= tally.shown then
		local before = tally.shown
		tally.shown = tally.want
		tally.label.Text = tostring(tally.want)
		-- Fewer is a new round, and nothing to beat about.
		if tally.mine and tally.want > before then
			if KillTally.mark(tally.want) > KillTally.mark(before) then
				tally.punch:kick(MARK, MARK_TIME)
				tally.lit = MARK_LIT
			elseif not (tally.punch.moving and tally.punch.peak == MARK) then
				-- A kill right behind a mark does not cut its beat short.
				tally.punch:kick(BEAT, BEAT_TIME)
			end
		end
	end
	tally.punch:step(dt)
	if tally.lit > 0 then
		tally.lit = math.max(tally.lit - dt, 0)
		local tone = COLOR.TextPrimary:Lerp(COLOR.AccentBright, math.min(tally.lit / 0.4, 1))
		tally.label.TextColor3 = tone
		if tally.skull then
			tally.skull.paint(tone)
		end
	end
end

--[[ How far past the end of the panels a teammate's number reaches just now, in reference px,
     and 0 with none to see. Yours is left out: it is at the foot of the column, where nothing
     else comes. ]]
function KillTally.reach(): number
	local far = 0
	for _, tally in tallies do
		if not tally.mine and tally.holder.Visible then
			far = math.max(far, GAP + #tally.label.Text * TEXT.Small * FIGURE)
		end
	end
	return far
end

-- The player's own switch, KILL COUNTER in SETTINGS.
function KillTally.setEnabled(value: boolean)
	enabled = value
	for record, tally in tallies do
		refresh(record, tally)
	end
end

return KillTally
