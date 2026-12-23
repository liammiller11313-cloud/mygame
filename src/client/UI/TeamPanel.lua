--!strict
--[[
	TeamPanel — what a survivor panel says: the one word on its right, how much of
	the name there is room for beside it, and the colours that say whose panel it is.

	HudController builds the panels, sizes them and moves their bars, and BarFx is
	what they do when somebody is hit. There is room for one word, so which one it
	is has to be decided in one place, and this is it. The first that is true:

	  1. UP IN 3   somebody is getting them up. It outranks what is wrong with
	               them, because it is the answer to it.
	  2. trouble   DEAD, HELP!, HANGING, or the name of what is holding them
	  3. AWAY      not in the round
	  4. B&W       one more down kills them
	  5. AFK       nobody is at their controls
	  6. and on a teammate with nothing wrong, what is in their hands: the name of
	     it, or RELOADING. Never on your own panel, which has the whole of the
	     ammo counter for that, and never for the infected of a Versus match, who
	     see these panels too: when to pounce is not for a panel to tell them.

	The panel's record is HudController's, and it says which panel to ask about.
	In EVERY MAN FOR THEMSELVES there is one panel, your own, and where the word would be are
	your lives (UI/RivalsKit). Who else is in is RivalsController's list over it.

	What is written is what BarFx puts back when its UP has had its second, so the
	word goes through record.statusText and never straight onto the label.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)
local Rivals = require(Shared.Util.Rivals)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local HelpClock = require(script.Parent.HelpClock)
local KillTally = require(script.Parent.KillTally)
local RivalsKit = require(script.Parent.RivalsKit)
local TouchLayout = require(script.Parent.TouchLayout)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LA = Attributes.Loadout
local PA = Attributes.Player
local SLOT = Enums.Slot
local STATE = Enums.SurvivorState

--[[ Which attribute names what is in each slot. The server publishes all of them
     for everybody, for the ammo counter's sake; nothing new crosses the wire. ]]
local HELD: { [string]: string } = table.freeze({
	[SLOT.Primary] = LA.PrimaryId,
	[SLOT.Secondary] = LA.SecondaryId,
	[SLOT.Melee] = LA.MeleeId,
	[SLOT.Throwable] = LA.ThrowableId,
	[SLOT.Health] = LA.HealthItemId,
	[SLOT.Pills] = LA.PillItemId,
})

--[[ The attributes that change the word on a panel or the length of its bar, for
     whoever listens for them. The second list is a teammate's alone: your own
     panel never says what you are holding. ]]
local TeamPanel = {
	Watched = table.freeze({
		PA.State,
		PA.Health,
		PA.TempHealth,
		PA.IsBlackAndWhite,
		PA.ReviveProgress,
		PA.PinnedBy,
		PA.IncapLeft,
		PA.HelpEndsAt,
		PA.Idle,
	}),
	WatchedOnTeammates = table.freeze({
		LA.ActiveSlot,
		LA.IsReloading,
		LA.PrimaryId,
		LA.SecondaryId,
		LA.MeleeId,
		LA.ThrowableId,
		LA.HealthItemId,
		LA.PillItemId,
	}),
}

--[[ The fields of HudController's panel record this reads and writes. The record
     has more. ]]
export type Panel = {
	player: Player,
	state: string,
	identity: Color3,
	stripe: Frame,
	stripeRest: Color3,
	name: TextLabel,
	strike: Frame,
	status: TextLabel,
	statusText: string,
	bar: Frame,
	-- The seconds the word is counting down, or nil while it is not a countdown.
	seconds: number?,
}

--[[ Rec. 601 luma. A flat channel average turns the violet survivor into paper and
     the gold one into mud, which defeats the point of desaturating. ]]
local function desaturate(color: Color3): Color3
	local luma = color.R * 0.299 + color.G * 0.587 + color.B * 0.114
	return Color3.new(luma, luma, luma)
end

--[[ What is in a teammate's hands, by the name the shop and the hotbar give it,
     or "" for nothing. A consumable has no config to be named in, so its id is
     split into words, the way every other screen does it. ]]
local function heldBy(target: Player): string
	local attribute = HELD[Attributes.get(target, LA.ActiveSlot, "")]
	local itemId = if attribute then Attributes.get(target, attribute, "") else ""
	local definition = WeaponConfig.get(itemId)
	if definition then
		return string.upper(definition.displayName)
	end
	return string.upper((string.gsub(itemId, "(%l)(%u)", "%1 %2")))
end

--[[ Whether they are on my side, by LifelineController's rule, which is the one
     copy of it. Not me, and nobody at all while I am playing the infected. ]]
local function isTeammate(target: Player): boolean
	local lifeline = Registry.find("LifelineController")
	if lifeline and typeof(lifeline.isTeammate) == "function" then
		local ok, answer = pcall(lifeline.isTeammate, lifeline, target)
		return ok and answer == true
	end
	return false
end

--[[ The word on a panel's right and its colour, by the order in the header. Also
     notes the seconds it counted, for isStale. ]]
function TeamPanel.words(record: Panel): (string, Color3)
	if Rivals.isOn() then
		record.seconds = nil
		return "", COLOR.TextSecondary
	end
	local target = record.player
	local survivorState = record.state
	local floored = survivorState == STATE.Incapacitated or survivorState == STATE.LedgeHanging
	record.seconds = if floored or survivorState == STATE.Dead then HelpClock.seconds(target) else nil
	if record.seconds then
		return string.format("UP IN %d", record.seconds), COLOR.AccentBright
	elseif survivorState == STATE.Dead then
		return "DEAD", COLOR.Danger
	elseif survivorState == STATE.Incapacitated then
		-- The red the words use. The bar's, which these were in, is too dark to read letters in.
		return "HELP!", COLOR.Danger
	elseif survivorState == STATE.LedgeHanging then
		return "HANGING", COLOR.Danger
	elseif survivorState == STATE.Pinned then
		local by = Attributes.get(target, PA.PinnedBy, "")
		return if by ~= "" then string.upper(by) else "PINNED", COLOR.Danger
	elseif survivorState == STATE.Spectating then
		return "AWAY", COLOR.TextDim
	elseif Attributes.get(target, PA.IsBlackAndWhite, false) then
		-- One more down is fatal. This is the most important word on the panel.
		return "B&W", COLOR.TextSecondary
	elseif Attributes.get(target, PA.Idle, false) then
		return "AFK", COLOR.TextDim
	elseif not isTeammate(target) then
		return "", COLOR.TextSecondary
	elseif Attributes.get(target, LA.IsReloading, false) then
		return "RELOADING", COLOR.TextSecondary
	end
	return heldBy(target), COLOR.TextSecondary
end

--[[ Whether a countdown on this panel has moved on since it was written. Asked
     every frame, and answered from one comparison for a panel with no countdown
     on it. ]]
function TeamPanel.isStale(record: Panel): boolean
	return record.seconds ~= nil and HelpClock.seconds(record.player) ~= record.seconds
end

--[[ What is kept between the name and the word, and the least that is kept for a
     word while there is none: BarFx writes UP there, and never asks. ]]
local BETWEEN = 8
local LEAST_WORD = 18
-- Your own panel's lives, in EVERY MAN FOR THEMSELVES. See attach.
local lives: RivalsKit.Dots? = nil
-- The line through a dead player's name: how thick, and how far past the letters it goes.
local STRIKE = 2
local STRIKE_PAST = 3
-- The lives' right end from the panel's, and how far down their middle is: on the name's line.
local LIVES_IN = 12
local LIVES_DOWN = 15

--[[
	Fits the name to what the word beside it leaves of the panel, and strikes it out
	when they are dead.

	The name had the same hundred pixels whatever was on its right, so a long one was
	cut short next to nothing, on your own panel most of all. The two of them are as
	wide together as the bar under them. Called when either has changed.

	A panel that is out used to have an X drawn across it from corner to corner, two
	thin lines at eleven degrees through the name and the word that say who it was
	and what happened. One line through the name says the same, as it does for a boss
	and a special that are dead, and the word is left to be read.
]]
function TeamPanel.fit(record: Panel)
	local across = record.bar.Size.X.Offset
	if across <= 0 then
		-- Built and not laid out yet: whoever lays it out asks again.
		return
	end
	local word = 0
	if record.statusText ~= "" then
		word = TouchLayout.textWidth(record.statusText, record.status.TextSize, FONT.Body)
	end
	word = math.clamp(math.ceil(word), LEAST_WORD, record.status.Size.X.Offset)
	if lives and lives.frame.Visible then
		word = RivalsKit.DotsWidth
	end
	local name = record.name
	local room = across - word - BETWEEN
	name.Size = UDim2.fromOffset(room, name.Size.Y.Offset)

	local dead = record.state == STATE.Dead
	record.strike.Visible = dead
	if dead then
		local long = math.min(TouchLayout.textWidth(name.Text, name.TextSize, FONT.Heading), room)
		record.strike.Position = UDim2.new(0, -STRIKE_PAST, 0.5, 1)
		record.strike.Size = UDim2.fromOffset(math.ceil(long) + STRIKE_PAST * 2, STRIKE)
	end
end

--[[
	Whose panel it is: the stripe and the name, in the survivor's own colour.

	Black and white takes the colour out of both, and so does being dead or away,
	so that the word, and the line through a dead player's name, are the one coloured
	thing left on the panel. `stripeRest` is what BarFx ends a stripe flash on.
]]
function TeamPanel.paint(record: Panel)
	local gone = record.state == STATE.Dead or record.state == STATE.Spectating
	local drained = gone or Attributes.get(record.player, PA.IsBlackAndWhite, false) == true
	record.stripeRest = if drained then desaturate(record.identity) else record.identity
	record.stripe.BackgroundColor3 = record.stripeRest
	record.name.TextColor3 = if gone
		then COLOR.TextDim
		elseif drained then COLOR.TextSecondary
		else record.identity
	KillTally.paint(record)
	if lives and record.player == Players.LocalPlayer then
		lives.frame.Visible = Rivals.isOn()
		lives.set(RivalsKit.livesOf(record.player), COLOR.Accent)
	end
end

--[[ The number of kills at a panel's end (UI/KillTally): built with it, and stepped
     with it. From here because it is about whose panel it is, and HudController has
     no room for another require. ]]
function TeamPanel.attach(record: any)
	KillTally.attach(record)
	if record.player == Players.LocalPlayer then
		local dots = RivalsKit.dots(record.frame, "Lives")
		dots.frame.AnchorPoint = Vector2.new(1, 0.5)
		dots.frame.Position = UDim2.new(1, -LIVES_IN, 0, LIVES_DOWN)
		dots.frame.Visible = false
		lives = dots
	end
end
TeamPanel.step = KillTally.step

--[[ Whether this player has a panel on the screen at all: everybody, but where there is no
     team, and then only you. ]]
function TeamPanel.isShown(target: Player): boolean
	return target == Players.LocalPlayer or not Rivals.isOn()
end

--[[ How much is standing on top of the panels that is no panel, in reference px: the list of
     who is still in (RivalsController), or nothing. HudController counts it in, so the cards
     down the left keep off it. ]]
TeamPanel.over = 0

return TeamPanel
