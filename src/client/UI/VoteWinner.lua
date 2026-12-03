--!strict
--[[
	VoteWinner — LAST TEN: the winning map lights up.

	A vote's result used to be a change of stroke and a line of text: the
	winner's border went bright, the header said NEXT: and a sting played, all
	on one frame. MapVoteController's own header says why that was not enough —
	a vote whose result arrives without ceremony reads as a vote that was never
	really counted — and this is the ceremony. It is the house gesture rather
	than a new one: the winning map's art switches on like a tube, and the maps
	that lost go dark around it.

	── THE BEATS ───────────────────────────────────────────────────────────────
	From UITheme.LastTen. t = 0 is MapVoteResult arriving:

	    0.00   the losing cards shrink to LoserScale over LoserTime, and their
	           art dims LoserDim of the way to the background
	    0.06   the winner springs to WinnerScale (WinnerSpeed, WinnerDamping),
	           and its art LIGHTS UP: it strikes between the dim and full
	           brightness on Feel.StrikeSafe — a card is far wider than the 200
	           pixels StrikeFast is allowed — with UI.TubeStrike on each on-edge
	    0.10   the header becomes NEXT: <MAP> and slams HeaderPunch -> 1 over
	           HeaderTime, with the WaveCleared sting on the same frame, and a
	           BandHeight hazard tape grows out from under it over BandDraw. A
	           player who voted for the winner sees YOUR VOTE become YOU PICKED
	           IT, in AccentBright, punching YouPickedPunch -> 1
	    0.20   the winner's art starts a slow push, growing to PushScale and
	           drifting PushDrift of the card over the result's hold, until the
	           card closes

	Nothing is rotated, so the push stays inside the card: the art sits in a
	clip of its own (MapVoteController's buildCard), and the card's other
	children — the hit button among them, whose pad highlight hangs a few
	pixels outside it — are left unclipped.

	The cards scale about their centres (MapVoteController's layoutPanel places
	them by centre), so a shrinking card gives its gaps back evenly and the
	winner grows into its own gaps rather than over a neighbour.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	No scale, no spring, no strike, no slam, no punch and no push. The winner's
	art simply brightens over Feel.ReducedFade and the losers' dims; the header
	still changes, the tape is simply there, YOU PICKED IT still appears, and
	the sting is still heard. Switched on mid-way, everything goes to its end
	on that frame and the push stops where it is.

	── PURE ────────────────────────────────────────────────────────────────────
	No ScreenGui and no loop: MapVoteController steps update() from its one
	RenderStepped while the vote is on screen. Everything here is made in new()
	or by buildCard, once a vote; a beat writes a property only when it moves,
	and colours come off ramps built once rather than being lerped per frame.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Spring = require(Shared.Util.Spring)
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local TEN = UITheme.LastTen

local CUE = AudioConfig.UI

local ease = UiMotion.ease
local lerp = UiMotion.lerp
local alpha = UiMotion.alpha

-- ── tuning that is this module's own ────────────────────────────────────────

--[[ The push is written in this many steps across the hold. It moves about
     three pixels a second, and a write every frame for a change nobody can see
     is the cost the rest of the interface is written to avoid. ]]
local PUSH_STEPS = 200

--[[ The tape under the header: two and a half of the header's rule, so it
     reads as a mark under the winner's name rather than as a line across the
     whole screen. ]]
local HEADER_TAPE = 240

-- The colour ramps' resolution: a fade over 0.14 s is eight frames.
local RAMP_STEPS = 16

-- The winner's spring and the header's slam are long still by then.
local SETTLE_LENGTH = 1.5

local YOU_PICKED_IT = "YOU PICKED IT"

--[[ The art's own resting tint, which buildCard puts on every picture. Kept
     here because the dim and the light below are measured from it. ]]
local PICTURE_TINT = Color3.fromRGB(168, 162, 152)
-- A loser, LoserDim of the way to the background, and the strike's dark.
local DIM = PICTURE_TINT:Lerp(COLOR.Background, TEN.LoserDim)
-- Full brightness: the art as it was photographed.
local FULL = Color3.new(1, 1, 1)

local function ramp(from: Color3, to: Color3): { Color3 }
	local colors = {}
	for step = 0, RAMP_STEPS do
		colors[step + 1] = from:Lerp(to, step / RAMP_STEPS)
	end
	return table.freeze(colors)
end

-- A losing card's art, dimming; the winner's under Reduce Motion, brightening.
local DIM_RAMP = ramp(PICTURE_TINT, DIM)
local LIGHT_RAMP = ramp(PICTURE_TINT, FULL)

local function onRamp(colors: { Color3 }, t: number): Color3
	return colors[math.floor(math.clamp(t, 0, 1) * RAMP_STEPS + 0.5) + 1]
end

-- ── types ───────────────────────────────────────────────────────────────────

--[[ A vote card as MapVoteController.buildCard makes it: the fields read here. ]]
export type Card = {
	id: string,
	frame: Frame,
	name: TextLabel,
	yours: TextLabel,
	-- The card's own scale, about its centre.
	scale: UIScale,
	-- YOUR VOTE's, for YOU PICKED IT's punch.
	yoursScale: UIScale,
	-- The art and the scale its push drives; nil on a map that has no art.
	picture: ImageLabel?,
	push: UIScale?,
}

export type Refs = {
	-- MapVoteController's card list. The same table for every vote; read at resolve.
	cards: { any },
	-- The header, anchored at its centre so its slam grows from the middle.
	title: TextLabel,
	-- What the tape is built in, and where in it: the middle of the rule row.
	root: GuiObject,
	tapeY: number,
	-- How long the result stays up when nothing closes it: the push runs over it.
	hold: number,
}

type Slot = {
	card: Card,
	winner: boolean,
	-- What is on screen, so nothing is written twice.
	scaleShown: number,
	tintShown: Color3?,
}

local NO_SLOTS: { Slot } = table.freeze({})

local VoteWinner = {}
VoteWinner.__index = VoteWinner

VoteWinner.PictureTint = PICTURE_TINT

export type VoteWinner = typeof(setmetatable(
	{} :: {
		cards: { any },
		title: TextLabel,
		slam: UiMotion.Punch,
		tape: Frame,
		hold: number,

		phase: "idle" | "play",
		-- The Reduce Motion fade rather than the beats. Decided at resolve.
		calm: boolean,
		-- A result is up, and for which map. A repeat of it is ignored.
		resolved: boolean,
		winnerId: string,
		t: number,
		length: number,
		slots: { Slot },
		winner: Slot?,
		yoursPunch: UiMotion.Punch?,
		spring: Spring.Spring<number>,
		sprung: boolean,
		heard: number,
		headed: boolean,
		tapeShown: number,
		pushShown: number,
	},
	VoteWinner
))

-- ── drawing ─────────────────────────────────────────────────────────────────

-- To a ten-thousandth: finer than that is not a pixel on any card.
local function writeScale(slot: Slot, value: number)
	local scale = math.floor(value * 10000 + 0.5) / 10000
	if slot.scaleShown ~= scale then
		slot.scaleShown = scale
		slot.card.scale.Scale = scale
	end
end

local function writeTint(slot: Slot, color: Color3)
	local picture = slot.card.picture
	if picture and slot.tintShown ~= color then
		slot.tintShown = color
		picture.ImageColor3 = color
	end
end

local function writeTape(self: VoteWinner, width: number)
	if self.tapeShown ~= width then
		self.tapeShown = width
		self.tape.Size = UDim2.fromOffset(width, TEN.BandHeight)
	end
end

--[[ The winner's art at `t`: resting until WinnerAt, then the strike — on at
     full, off at the dim, on for good — or, calm, one fade to full. ]]
local function winnerTint(self: VoteWinner, t: number): Color3
	local since = t - TEN.WinnerAt
	if since < 0 then
		return PICTURE_TINT
	end
	if self.calm then
		return onRamp(LIGHT_RAMP, alpha(since, FEEL.ReducedFade))
	end
	local lit = UiMotion.strikeAt(since, FEEL.StrikeSafe)
	return if lit >= 1 then FULL else DIM
end

--[[ The 0.10 beat: the header's words, its slam and the sting on one frame,
     the tape starting to grow, and YOU PICKED IT for a player who did. ]]
local function header(self: VoteWinner)
	self.headed = true
	local winner = self.winner
	if winner then
		self.title.Text = "NEXT: " .. winner.card.name.Text
		self.slam:kick(TEN.HeaderPunch, TEN.HeaderTime)
		self.tape.Visible = true
		local punch = self.yoursPunch
		if punch then
			local yours = winner.card.yours
			yours.Text = YOU_PICKED_IT
			yours.TextColor3 = COLOR.AccentBright
			punch:kick(TEN.YouPickedPunch)
		end
	end
	UiSound.play(CUE.WaveCleared)
end

--[[ The push: from LastTen.PushAt — after the header has landed, so the art
     starts to move once everything else has stopped — across the hold, in
     PUSH_STEPS. The art grows about its centre and drifts left, and it is
     never smaller than the card it fills, so the clip never shows an edge —
     the drift is less than half the growth at every step. ]]
local function drawPush(self: VoteWinner, slot: Slot, t: number)
	local picture, push = slot.card.picture, slot.card.push
	if not picture or not push or t < TEN.PushAt then
		return
	end
	local step = math.floor(alpha(t - TEN.PushAt, self.hold) * PUSH_STEPS + 0.5)
	if step == self.pushShown then
		return
	end
	self.pushShown = step
	local a = step / PUSH_STEPS
	push.Scale = lerp(1, TEN.PushScale, a)
	picture.Position = UDim2.fromScale(0.5 - TEN.PushDrift * a, 0.5)
end

local function drawCards(self: VoteWinner, t: number, dt: number)
	local shrink = ease.outQuad(alpha(t, TEN.LoserTime))
	local loserScale = if self.calm then 1 else lerp(1, TEN.LoserScale, shrink)
	local loserTint = onRamp(DIM_RAMP, shrink)

	local winnerScale = 1
	if not self.calm and t >= TEN.WinnerAt then
		local spring = self.spring
		if not self.sprung then
			self.sprung = true
			spring.target = TEN.WinnerScale
			-- Only the part of this frame that came after the beat.
			UiMotion.springStep(spring, math.min(t - TEN.WinnerAt, dt))
		else
			UiMotion.springStep(spring, dt)
		end
		winnerScale = spring.position
	end

	for _, slot in self.slots do
		if slot.winner then
			writeScale(slot, winnerScale)
			writeTint(slot, winnerTint(self, t))
			if not self.calm then
				if slot.card.picture and t >= TEN.WinnerAt then
					self.heard =
						UiMotion.strikeTicks(t - TEN.WinnerAt, FEEL.StrikeSafe, CUE.TubeStrike, self.heard)
				end
				drawPush(self, slot, t)
			end
		else
			writeScale(slot, loserScale)
			writeTint(slot, loserTint)
		end
	end
end

--[[ Everything at its end, on this frame: the natural end of the beats, and
     Reduce Motion arriving mid-way. A header beat not yet reached is played
     now — its words and its sting are the result. The push is left where it
     is: still is what it should be from here. ]]
local function finish(self: VoteWinner)
	if not self.headed then
		header(self)
	end
	self.slam:settle()
	local punch = self.yoursPunch
	if punch then
		punch:settle()
	end
	for _, slot in self.slots do
		if slot.winner then
			writeScale(slot, if self.calm then 1 else TEN.WinnerScale)
			writeTint(slot, FULL)
		else
			writeScale(slot, if self.calm then 1 else TEN.LoserScale)
			writeTint(slot, DIM)
		end
	end
	if self.winner then
		writeTape(self, HEADER_TAPE)
	end
	self.phase = "idle"
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[ Takes the vote screen's pieces as MapVoteController built them, and makes
     the two things that live as long as the screen does: the header's UIScale
     and the tape under it, built hidden. Writes nothing else until resolve. ]]
function VoteWinner.new(refs: Refs): VoteWinner
	local scale = Instance.new("UIScale")
	scale.Name = "Slam"
	scale.Parent = refs.title

	--[[ A clip that grows from the middle, holding a tape of its full length:
	     a gradient stretched as its frame widens squeezes its stripes like an
	     accordion, so the tape never changes size — only how much of it shows. ]]
	local clip = Widgets.frame(refs.root, "WinnerTape", COLOR.Background, 1)
	clip.AnchorPoint = Vector2.new(0.5, 0.5)
	clip.Position = UDim2.new(0.5, 0, 0, refs.tapeY)
	clip.Size = UDim2.fromOffset(0, TEN.BandHeight)
	clip.ClipsDescendants = true
	clip.Visible = false
	local band = Widgets.hazardBand(clip, "Tape", TEN.BandHeight)
	band.AnchorPoint = Vector2.new(0.5, 0)
	band.Position = UDim2.fromScale(0.5, 0)
	band.Size = UDim2.fromOffset(HEADER_TAPE, TEN.BandHeight)

	return setmetatable({
		cards = refs.cards,
		title = refs.title,
		slam = UiMotion.Punch.new(scale),
		tape = clip,
		hold = refs.hold,
		phase = "idle",
		calm = false,
		resolved = false,
		winnerId = "",
		t = 0,
		length = 0,
		slots = NO_SLOTS,
		winner = nil,
		yoursPunch = nil,
		spring = UiMotion.spring(1, TEN.WinnerSpeed, TEN.WinnerDamping),
		sprung = false,
		heard = 0,
		headed = false,
		tapeShown = 0,
		pushShown = -1,
	}, VoteWinner) :: any
end

--[[ Puts everything this has touched back as built: the header at rest, the
     tape down, no cards. MapVoteController calls it as it throws a vote's
     cards away; the header's words are the controller's to set. ]]
function VoteWinner.clear(self: VoteWinner)
	self.phase = "idle"
	self.resolved = false
	self.winnerId = ""
	self.slots = NO_SLOTS
	self.winner = nil
	self.yoursPunch = nil
	self.slam:settle()
	self.tape.Visible = false
	writeTape(self, 0)
	self.spring:reset(1)
end

--[[
	The result. `winnerId` is the map that won and `myVoteId` this player's own
	pick ("" for none). Starts the beats on this frame; MapVoteController has
	already redrawn the cards' strokes and fills for the result by then.

	A map the cards do not show still gets its sting; there is only no card to
	light, no name to put in the header, and nothing to slam.
]]
function VoteWinner.resolve(self: VoteWinner, winnerId: string, myVoteId: string)
	if self.resolved and self.winnerId == winnerId then
		return
	end
	VoteWinner.clear(self)
	self.resolved = true
	self.winnerId = winnerId
	self.calm = UiMotion.isReduced()
	self.phase = "play"
	self.t = 0
	self.sprung = false
	self.heard = 0
	self.headed = false
	self.pushShown = -1

	local slots: { Slot } = {}
	for _, card in self.cards do
		--[[ Nothing counts as drawn yet, so the first frame writes every card
		     whatever an earlier result left on it. ]]
		local slot: Slot = {
			card = card :: Card,
			winner = card.id == winnerId,
			scaleShown = -1,
			tintShown = nil,
		}
		table.insert(slots, slot)
		if slot.winner then
			self.winner = slot
		end
	end
	self.slots = slots

	local winner = self.winner
	if winner and myVoteId ~= "" and myVoteId == winnerId then
		self.yoursPunch = UiMotion.Punch.new(winner.card.yoursScale)
	end
	local pushing = winner ~= nil and winner.card.picture ~= nil and not self.calm
	self.length = if pushing then TEN.PushAt + self.hold else SETTLE_LENGTH
end

--[[ One frame, from the vote's RenderStepped while it is on screen. Returns at
     once with nothing to do. ]]
function VoteWinner.update(self: VoteWinner, dt: number)
	if self.phase ~= "play" then
		return
	end
	if not self.calm and UiMotion.isReduced() then
		finish(self)
		return
	end

	self.t += dt
	local t = self.t
	drawCards(self, t, dt)
	if not self.headed and t >= TEN.HeaderAt then
		header(self)
	end
	self.slam:step(dt)
	local punch = self.yoursPunch
	if punch then
		punch:step(dt)
	end
	if self.headed and self.winner then
		local width = HEADER_TAPE
		if not self.calm then
			width = math.floor(HEADER_TAPE * ease.outQuad(alpha(t - TEN.HeaderAt, TEN.BandDraw)) + 0.5)
		end
		writeTape(self, width)
	end

	if t >= self.length then
		finish(self)
	end
end

-- While the beats or the push are still running.
function VoteWinner.isPlaying(self: VoteWinner): boolean
	return self.phase == "play"
end

return VoteWinner
