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
	  4. BLIND     a teammate has bile in the eyes, for the seconds that lasts
	  5. B&W       one more down kills them
	  6. AFK       nobody is at their controls
	  7. and on a teammate with nothing wrong, RELOADING, or NO AMMO or LOW AMMO
	     when their first gun is out or on its last magazine, or what is in their
	     hands, by name. Never on your own panel, which has the whole of the
	     ammo counter for that, and never for the infected of a Versus match, who
	     see these panels too: when to pounce is not for a panel to tell them.

	Beside a teammate's panel, under their kills, are three small marks: a medkit or
	a defibrillator, pills, something to throw. Lit for what they carry and faint for
	what they do not, so that you can see who needs what you have two of. Not on a
	phone, where the panels are slim and a mark that small is a speck.

	The panel's record is HudController's, and it says which panel to ask about.
	In EVERY MAN FOR THEMSELVES there is one panel, your own, and where the word would be are
	your lives (UI/RivalsKit). Who else is in is RivalsController's list over it.

	What is written is what BarFx puts back when its UP has had its second, so the
	word goes through record.statusText and never straight onto the label.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GunBuild = require(Shared.Util.GunBuild)
local Registry = require(Shared.Util.Registry)
local Rivals = require(Shared.Util.Rivals)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local HelpClock = require(script.Parent.HelpClock)
local KillTally = require(script.Parent.KillTally)
local PadGlyph = require(script.Parent.PadGlyph)
local RivalsKit = require(script.Parent.RivalsKit)
local TouchLayout = require(script.Parent.TouchLayout)
local Widgets = require(script.Parent.Widgets)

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
     panel never says what you are holding. Their rounds are not in it, which change
     with every shot: see noteShort. ]]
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
	-- When the bile on them is gone, on the server's clock, while the word is BLIND.
	blindUntil: number?,
	-- NO AMMO, LOW AMMO or "", and whether that has changed since the panel was written.
	short: string?,
	stale: boolean?,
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

--[[ NO AMMO or LOW AMMO for the first gun they carry, whatever is in their hands: a friend
     with a pistol out may be one who has nothing else left. The last magazine is low. "" with
     enough, with no such gun, or with one that has no spare rounds to run out of. How many a
     magazine is, is theirs to say: it may be a longer one. ]]
local function shortOf(target: Player): string
	local id = Attributes.get(target, LA.PrimaryId, "")
	local gun = GunBuild.definition(id, GunBuild.of(target, id))
	if not gun or gun.reserveMax <= 0 then
		return ""
	end
	local left = Attributes.get(target, LA.PrimaryAmmo, 0) + Attributes.get(target, LA.PrimaryReserve, 0)
	return if left <= 0 then "NO AMMO" elseif left <= gun.magSize then "LOW AMMO" else ""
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
	record.blindUntil = nil
	record.stale = false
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
	end
	local biledUntil = Attributes.get(target, PA.BiledUntil, 0)
	if biledUntil > Workspace:GetServerTimeNow() and isTeammate(target) then
		record.blindUntil = biledUntil
		return "BLIND", COLOR.Bile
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
	local short = shortOf(target)
	if short ~= "" then
		return short, COLOR.AccentBright
	end
	return heldBy(target), COLOR.TextSecondary
end

--[[ Whether a countdown on this panel has moved on since it was written. Asked
     every frame, and answered from three comparisons for a panel with no countdown
     on it. Or whether they have run short, or the bile is off them. ]]
function TeamPanel.isStale(record: Panel): boolean
	return record.stale == true
		or (record.blindUntil ~= nil and Workspace:GetServerTimeNow() >= record.blindUntil)
		or (record.seconds ~= nil and HelpClock.seconds(record.player) ~= record.seconds)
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

--[[ The three marks, and where they stand: beside the panel, on the line of its bar, on a
     plate of their own because behind them is the street. The kills are over them, as far
     up as leaves both room. ]]
local MARKS: { { attribute: string, glyph: string } } = {
	{ attribute = LA.HealthItemId, glyph = "Heal" },
	{ attribute = LA.PillItemId, glyph = "Pills" },
	{ attribute = LA.ThrowableId, glyph = "Throw" },
}
local MARK = 11
local MARK_GAP = 4
local PLATE = Vector2.new(MARK * 3 + MARK_GAP * 4, MARK + 4)
-- From the panel's right edge, which is where the kills start, and up from its foot.
local PLATE_IN = 10
local PLATE_UP = 1
local TALLY_Y = 0.27
-- How see-through a mark is for something they do not have.
local MARK_OFF = 0.78

type Marks = { plate: Frame, pictures: { any }, tally: GuiObject? }
local marks: { [any]: Marks } = {}

--[[ Lit and faint, by what they carry now. Gone for whoever is dead or away, on a slim
     panel, and for anybody who is not on my side. ]]
local function paintMarks(record: any)
	local row = marks[record]
	if not row then
		return
	end
	local on = record.state ~= STATE.Dead
		and record.state ~= STATE.Spectating
		and record.frame.Size.Y.Offset >= UITheme.Layout.SurvivorPanelHeight
		and isTeammate(record.player)
	row.plate.Visible = on
	if row.tally then
		row.tally.Position = UDim2.new(1, row.tally.Position.X.Offset, if on then TALLY_Y else 0.5, 0)
	end
	for index, mark in MARKS do
		local has = Attributes.get(record.player, mark.attribute, "") ~= ""
		row.pictures[index]:setFade(if has then 0 else MARK_OFF)
	end
end

local function attachMarks(record: any)
	local plate = Widgets.frame(record.frame, "Carries", COLOR.Panel, 0.12)
	plate.AnchorPoint = Vector2.new(0, 1)
	plate.Position = UDim2.new(1, PLATE_IN, 1, -PLATE_UP)
	plate.Size = UDim2.fromOffset(PLATE.X, PLATE.Y)
	plate.Visible = false
	Widgets.round(plate, UITheme.Shape.Piece)
	local pictures = {}
	for index, mark in MARKS do
		local box = Widgets.frame(plate, mark.glyph, COLOR.Panel, 1)
		box.Position = UDim2.fromOffset(MARK_GAP + (index - 1) * (MARK + MARK_GAP), 2)
		box.Size = UDim2.fromOffset(MARK, MARK)
		pictures[index] = PadGlyph.build(box, mark.glyph, MARK) :: any
		pictures[index]:setColor(COLOR.TextPrimary)
		pictures[index]:setVisible(true)
	end
	local tally = record.frame:FindFirstChild("Kills")
	marks[record] = {
		plate = plate,
		pictures = pictures,
		tally = if tally and tally:IsA("GuiObject") then tally else nil,
	}
	record.trove:add(function()
		marks[record] = nil
	end)
end

--[[ A teammate's rounds and bile, listened to here because the panel is not written again for
     every shot somebody fires: only when what it says of them would be another word. ]]
local function noteShort(record: any)
	local short = shortOf(record.player)
	if record.short ~= short then
		record.short = short
		record.stale = true
	end
end

local function watchShort(record: any)
	for _, attribute in { LA.PrimaryAmmo, LA.PrimaryReserve, LA.PrimaryBuild } do
		record.trove:connect(record.player:GetAttributeChangedSignal(attribute), function()
			noteShort(record)
		end)
	end
	record.trove:connect(record.player:GetAttributeChangedSignal(PA.BiledUntil), function()
		record.stale = true
	end)
end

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
	paintMarks(record)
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
	paintMarks(record)
	if lives and record.player == Players.LocalPlayer then
		lives.frame.Visible = Rivals.isOn()
		lives.set(RivalsKit.livesOf(record.player), COLOR.Accent)
	end
end

--[[ The number of kills at a panel's end (UI/KillTally) and, on a teammate's, what they
     carry: built with it, and stepped with it. From here because it is about whose panel it is, and HudController has
     no room for another require. ]]
function TeamPanel.attach(record: any)
	KillTally.attach(record)
	if record.player == Players.LocalPlayer then
		local dots = RivalsKit.dots(record.frame, "Lives")
		dots.frame.AnchorPoint = Vector2.new(1, 0.5)
		dots.frame.Position = UDim2.new(1, -LIVES_IN, 0, LIVES_DOWN)
		dots.frame.Visible = false
		lives = dots
	else
		attachMarks(record)
		watchShort(record)
	end
end
TeamPanel.step = KillTally.step

--[[ Whether this player has a panel on the screen at all: everybody, but where there is no
     team, and then only you. ]]
function TeamPanel.isShown(target: Player): boolean
	if target == Players.LocalPlayer then
		-- A zombie player's own is a panel of its own, under these (PlayedInfected).
		return TeamPanel.under == 0
	end
	return not Rivals.isOn()
end

--[[ How much is standing on top of the panels that is no panel, in reference px: the list of
     who is still in (RivalsController), or nothing. HudController counts it in, so the cards
     down the left keep off it. ]]
TeamPanel.over = 0

-- And how much stands under them: a zombie player's own line (PlayedInfected), or nothing.
TeamPanel.under = 0

return TeamPanel
