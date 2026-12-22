--!strict
--[[
	TeamPanel — what a survivor panel says: the one word on its right, and the
	colours that say whose panel it is.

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
	What is written is what BarFx puts back when its UP has had its second, so the
	word goes through record.statusText and never straight onto the label.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local HelpClock = require(script.Parent.HelpClock)

local COLOR = UITheme.Color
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
	local target = record.player
	local survivorState = record.state
	local floored = survivorState == STATE.Incapacitated or survivorState == STATE.LedgeHanging
	record.seconds = if floored or survivorState == STATE.Dead then HelpClock.seconds(target) else nil
	if record.seconds then
		return string.format("UP IN %d", record.seconds), COLOR.AccentBright
	elseif survivorState == STATE.Dead then
		return "DEAD", COLOR.Danger
	elseif survivorState == STATE.Incapacitated then
		return "HELP!", COLOR.HealthIncap
	elseif survivorState == STATE.LedgeHanging then
		return "HANGING", COLOR.HealthIncap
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

--[[
	Whose panel it is: the stripe and the name, in the survivor's own colour.

	Black and white takes the colour out of both, and so does being dead or away,
	so that the word is the one coloured thing left on the panel. `stripeRest` is
	what BarFx ends a stripe flash on.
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
end

return TeamPanel
