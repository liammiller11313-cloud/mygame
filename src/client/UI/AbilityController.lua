--!nonstrict
--[[
	AbilityController — the two cards in the corner, and the ask.

	See Shared/Config/AbilityConfig for what an ability is. This file owns three
	things and deliberately no more:

	  1. what the cards say — the name, and READY or a countdown
	  2. what a press means — fire it now, or start choosing a spot
	  3. the spot, for the abilities that need one

	── NO CARDS UNDER A THUMB ──────────────────────────────────────────────────
	On touch the cards are not drawn. The pad has a button for each ability
	(TouchController), with its picture, its seconds and its light, and a card
	saying the same thing again stood in the one corner of a phone that already
	holds the health bars. The cards were the buttons once, before the pad had
	any; they are only the readout now, for a scheme with a key to press, and the
	pad's readout asks this file (getReadout), so the two count the same clock and
	round it the same way. Whether a slot can be pressed is whether it holds an
	ability, and never whether its card is on screen.

	It decides NOTHING about whether an ability may fire. The press goes to the
	server, the server checks alive, round, slot, ownership and cooldown, and the
	server answers. The greying-out here is a courtesy so the player is not
	pressing a key that will be refused — it is not a gate, and a client that
	skipped it would be refused exactly the same.

	── EVERYTHING IT DRAWS IS AN ATTRIBUTE ─────────────────────────────────────
	What is equipped and when each slot is next usable ride Attributes.Player,
	written by AbilityService. The cooldown is an ABSOLUTE server-time stamp, so
	the countdown here is arithmetic against the clock rather than a number being
	streamed down: a cooldown costs one attribute write, the text is smooth, and
	it cannot drift. Nothing here polls the server and nothing here asks it a
	question it has already answered.

	── AND THE HUD IS NOT REDESIGNED ───────────────────────────────────────────
	Its own ScreenGui on the HUD layer, in UITheme's own colours and fonts, sat
	above the hotbar. HudController is not touched: a second surface that obeys
	the same theme is a smaller change than a new section inside a 2,000-line
	file, and it can be switched off independently.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityAssets = require(Shared.Util.AbilityAssets)
local AbilityConfig = require(Shared.Config.AbilityConfig)
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local BenchRoom = require(Shared.Util.BenchRoom)
local Enums = require(Shared.Enums)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local PadGlyph = require(script.Parent.PadGlyph)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local GA = Attributes.Game
local PA = Attributes.Player
local STATE = Enums.SurvivorState

--[[ The states in which a placement cannot be finished. Aiming is cancelled the
     moment the player enters one — see `start`. ]]
local CANNOT_PLACE: { [string]: boolean } = {
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
	[STATE.Pinned] = true,
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
}

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
-- The touch pad's picture size, for the X on the touch CANCEL. See `build`.
local PAD_ICON = UITheme.PadIcon
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local player = Players.LocalPlayer

--[[ The card. Two lines — what it is with its key across from it, and whether you
     can use it — because under pressure a player reads the second one and nothing
     else. CARD_TOP is what is over the first, and as much is left under the
     second. Fifty-six tall since it was a phone's button as well. ]]
local CARD_WIDTH = 138
local CARD_HEIGHT = PANEL.RowHeightTouch
local CARD_GAP = 6
local CARD_TOP = 9
-- Where the words start, clear of the colour down the side as on a survivor panel.
local CARD_LEFT = SHAPE.StripeInset + SHAPE.StripeWidth + 8

--[[ Where the stack sits: bottom-left, above the health block, opposite the
     hotbar. How far up is TouchLayout.abilityFoot's: over a full team's health
     bars, whichever size this screen draws those at. ]]
local STACK_X = LAYOUT.ScreenMargin

--[[ The placement's bar on touch and on any phone: on touch the X at its left
     end, where the left thumb is and the camera thumb is not, and the words
     beside it. Wide enough for the hint on one line, or as wide as a narrow phone
     leaves it, on two. ]]
local BAR_WIDTH = 320

--[[ How far a target ray may travel before it gives up. Longer than any
     ability's range, because the SERVER clamps to the range — the client's job
     is to find the ground under the crosshair, not to enforce a rule. ]]
local AIM_DISTANCE = 900

--[[ The placement ghost: how see-through it is, and the two colours that say
     whether the spot will be accepted. Green and red rather than the interface's
     own orange, because this is the one moment the game is answering yes or no
     rather than presenting an option. ]]
local GHOST_TRANSPARENCY = 0.55
local GHOST_OK = Color3.fromRGB(88, 200, 108)
local GHOST_BAD = Color3.fromRGB(206, 46, 32)

--[[ What the prompt under the ability's name says. The two refusals are the
     ONLY two the client can honestly diagnose — the server's remaining checks
     are about ownership and cooldown, which the card has already greyed out —
     so a red ghost always has one of these next to it rather than a shrug. ]]
local HINT_PLACE = "AIM AND FIRE TO PLACE IT"
--[[ Touch says something different because it CONFIRMS differently. On every
     other scheme the confirm is the fire control, which is why it is sunk; on a
     phone it is the pad's button you tapped to get here, lit while it waits, and
     the fire button goes on being the fire button. ]]
local HINT_PLACE_TOUCH = "TAP THE ABILITY BUTTON AGAIN TO PLACE IT"
local HINT_NO_GROUND = "NO SOLID GROUND THERE"
local HINT_TOO_FAR = "TOO FAR AWAY"
local HINT_BENCH = "NOT ON THE WORKBENCH"

--[[ The confirm binding, above InputController's own so the shot that would
     otherwise accompany a placement is sunk before the weapon ever sees it. ]]
local AIM_ACTION = "FL_AbilityAim"
local AIM_PRIORITY = Enum.ContextActionPriority.High.Value + 500

local AbilityController = {}

local trove = Trove.new()
local aimTrove = Trove.new()

local gui: ScreenGui
local stack: Frame
local reticle: Frame
local reticleLabel: TextLabel
local reticleHint: TextLabel
--[[ The way out of a placement on a phone, where Backspace and B do not exist.
     Shown on touch only — see `build`. ]]
local reticleCancel: TextButton

type Card = {
	frame: Frame,
	name: TextLabel,
	status: TextLabel,
	stroke: UIStroke,
	key: TextLabel,
	id: string,
	readyAt: number,
	shownWhole: number,
}
local cards: { Card } = {}

local state = {
	--[[ The slot waiting for a click, or 0. Only ever set for an ability whose
	     definition is `targeted`; everything else fires on the press. ]]
	aiming = 0,
	--[[ The placement preview, for abilities that declare one. Nil for a cryo
	     field or an airstrike, whose target is a patch of floor rather than an
	     object that has to fit somewhere. ]]
	ghost = nil :: Model?,
	-- What the ghost was last coloured for, and nil while it has not been yet.
	ghostOk = nil :: boolean?,
	--[[ What the prompt currently says. Compared against rather than written
	     blindly: stepGhost runs every frame, and re-setting a TextLabel to the
	     string it already holds is a layout pass sixty times a second. ]]
	hint = "",
	--[[ Somebody is being got up, or a crate opened, and the interact prompt has
	     the bar's place. See layoutReticle. ]]
	held = false,
	--[[ A cutscene or an end-of-round card has the screen. No press does
	     anything while it is set. See setCinematic. ]]
	cinematic = false,
}

-- ── helpers ─────────────────────────────────────────────────────────────────

local function now(): number
	return Workspace:GetServerTimeNow()
end

--[[ The face buttons the gamepad ability layer puts each slot on, in the same
     order InputController binds them. See the ABILITY LAYER note there. ]]
local LAYER_FACE = { "X", "Y", "A", "B" }

--[[
	What opens this slot, for the corner of the card — and it is a different
	answer on every scheme.

	Keyboard gets the bound key, asked of InputController rather than assumed
	because these are rebindable. A gamepad gets the LAYER prompt, because there
	is no single button to name: abilities live behind holding the view button,
	and a card that said "Z" to a controller player would be actively lying to
	them. Touch gets nothing, because it has no card: see the header.
]]
-- The scheme the player is driving with, or "" when InputController has not registered yet.
local function schemeName(): string
	local input = Registry.find("InputController")
	if not input or typeof(input.getScheme) ~= "function" then
		return ""
	end
	local ok, scheme = pcall(input.getScheme, input)
	return if ok and typeof(scheme) == "string" then scheme else ""
end

local function isTouch(): boolean
	return schemeName() == "Touch"
end

--[[ Whether the placement's words are a bar in the interact prompt's place,
     rather than two lines over the crosshair: under a thumb, and on any phone,
     where over the crosshair is the countdown's place and the crosshair's own top
     tick. See layoutReticle. ]]
local function isBarred(): boolean
	local screen = TouchLayout.now()
	return screen.touch or screen.short
end

--[[ Whether USE is being held for something, which keeps the interact prompt in
     the place the bar would have. Never where the two are apart. ]]
local function promptHeld(): boolean
	local prompt = if isBarred() then Registry.find("PromptController") else nil
	if not prompt or typeof(prompt.isHolding) ~= "function" then
		return false
	end
	local ok, held = pcall(prompt.isHolding, prompt)
	return ok and held == true
end

-- What the placement says while the spot is good, for the way this scheme confirms one.
local function placeHint(): string
	return if isTouch() then HINT_PLACE_TOUCH else HINT_PLACE
end

local function keyLabelFor(slot: number): string
	local input = Registry.find("InputController")
	if not input then
		return ""
	end

	local scheme = schemeName()
	if scheme == "Touch" then
		return ""
	end
	if scheme == "Gamepad" then
		local face = LAYER_FACE[slot]
		--[[ "VIEW" rather than a glyph. A Roblox game cannot know whether it is
		     on an Xbox or a PlayStation pad, so any symbol drawn here would be
		     wrong on one of them — the same reason InputController's D-pad
		     prompts use arrows and its face buttons keep their letters. ]]
		return if face then "VIEW+" .. face else ""
	end

	if typeof(input.getBindings) ~= "function" then
		return ""
	end
	local ok, bindings = pcall(input.getBindings, input)
	if not ok or typeof(bindings) ~= "table" then
		return ""
	end
	for _, binding in bindings do
		if binding.action ~= "Ability" .. slot then
			continue
		end
		for _, key in binding.keys do
			if typeof(key) == "EnumItem" and key.EnumType == Enum.KeyCode then
				return string.upper(key.Name)
			end
		end
	end
	return ""
end

--[[ The point under the crosshair, dropped to the floor. The server re-derives
     and clamps this — see AbilityService — so a client that lies about it gets
     the edge of its own range and nothing more. ]]
local function aimPoint(): Vector3?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local origin = camera.CFrame.Position
	local direction = camera.CFrame.LookVector * AIM_DISTANCE

	local ignore = { player.Character }
	local infected = Workspace:FindFirstChild("Infected")
	if infected then
		--[[ Bodies are not ground. Aiming a cryo field at the horde should put it
		     on the floor under them rather than on the shoulder of whichever one
		     the crosshair happened to cross. ]]
		table.insert(ignore, infected)
	end

	local result = Workspace:Raycast(origin, direction, RaycastUtil.excluding(ignore))
	return if result then result.Position else nil
end

-- ── drawing ─────────────────────────────────────────────────────────────────

local function refreshSlots()
	for index, card in cards do
		local idAttribute = AbilityConfig.attributesFor(index)
		local id = if idAttribute then tostring(Attributes.get(player, idAttribute, "") or "") else ""
		card.id = id

		local definition = AbilityConfig.get(id)
		card.frame.Visible = definition ~= nil
		if definition then
			card.name.Text = definition.displayName
			local key = keyLabelFor(index)
			card.key.Text = key
			card.key.Visible = key ~= ""
			-- The name has what the key leaves of their line: "VIEW+X" is a good part of it.
			local size = card.name.TextSize
			local taken = if key ~= ""
				then math.ceil(TouchLayout.textWidth(key, size, FONT.Body)) + LAYOUT.ElementGap
				else 0
			card.name.Size = UDim2.new(1, -(CARD_LEFT + LAYOUT.PanelPadding + taken), 0, size + 2)
		end
	end
end

--[[ Whole seconds until a slot may be used again, 0 when it may be: the one
     rounding for the cards here and the button on the pad. Up, so a slot with
     half a second left says 1 and never says ready early. ]]
local function secondsLeft(card: Card): number
	return math.max(math.ceil(card.readyAt - now()), 0)
end

local function refreshCooldowns()
	for index, card in cards do
		local _, readyAttribute = AbilityConfig.attributesFor(index)
		card.readyAt = if readyAttribute then tonumber(Attributes.get(player, readyAttribute, 0)) or 0 else 0
	end
end

--[[ The states an ability may be used in, matching AbilityService's own rule —
     see roundIsRunning there for why prep counts. Written once here because two
     places in this file ask it and they must not drift: one deciding whether a
     placement may START and the other whether one may CONTINUE. ]]
local function roundAllowsAbilities(): boolean
	local round = Workspace:GetAttribute(GA.RoundState)
	return round == Enums.RoundState.InProgress or round == Enums.RoundState.Starting
end

--[[
	Says why a press did nothing, where the player was looking when it did.

	This is the bug that made every other one in this file undiagnosable. The
	server answers every refusal with a REASON — "Still cooling down", "Not right
	now", "Could not deploy that here" — and the client received all of them,
	dropped the aim, played a small click and threw the string away. From the
	player's side, pressing fire to place a turret did nothing at all, with no
	message, no turret and no way to tell a refused placement from a broken one.

	Shown on the reticle rather than in a subtitle: the reticle is already at the
	spot they were aiming at, and a placement refusal is about that spot. It
	outlives the aim by design — the whole point is that it is still there after
	the ghost has gone.

	Not where the reticle is a bar (isBarred), which has the interact prompt's
	place only while a spot is being picked. There the HUD's notice says it: the
	line that already tells a player what they just did would not work.
]]
local REFUSAL_SECONDS = 2.2
local refusalUntil = 0

local function showRefusal(reason: string?)
	local text = if typeof(reason) == "string" and reason ~= "" then reason else "Not right now."
	local hud = if isBarred() then Registry.find("HudController") else nil
	if hud and typeof(hud.showNotice) == "function" then
		pcall(hud.showNotice, hud, text)
		return
	end
	reticleLabel.Text = text
	reticleLabel.TextColor3 = GHOST_BAD
	reticleHint.Text = ""
	reticle.Visible = true
	refusalUntil = os.clock() + REFUSAL_SECONDS
	--[[ Cleared so the hint comparison in stepGhost cannot decide the next
	     placement's opening hint is already on screen and skip writing it. ]]
	state.hint = ""
end

--[[ Takes the refusal down once it has been read. Driven from the same frame
     loop the ghost is, so there is no timer to cancel when a new placement
     starts on top of one — beginAim clears the deadline and the reticle is its
     again. ]]
local function stepRefusal()
	if refusalUntil > 0 and os.clock() >= refusalUntil then
		refusalUntil = 0
		reticleLabel.TextColor3 = COLOR.AccentBright
		--[[ A refusal for ANOTHER slot can land mid-placement (pressing a slot
		     that is cooling down). Hiding the reticle then took the aim's own
		     lines with it while the aim carried on, so they come back. ]]
		local card = if state.aiming ~= 0 then cards[state.aiming] else nil
		if card then
			local definition = AbilityConfig.get(card.id)
			reticleLabel.Text = if definition then definition.displayName else ""
			state.hint = placeHint()
			reticleHint.Text = state.hint
			reticleHint.TextColor3 = COLOR.TextSecondary
		else
			reticle.Visible = false
		end
	end
end

--[[
	Moves the placement preview to wherever the crosshair is, and colours it.

	Green or red, and the red is a real answer rather than decoration: the server
	refuses a turret with no floor under it, so a ghost that stayed green
	everywhere would be promising placements that get rejected. The test here is
	deliberately the CHEAP half of the server's — is there ground, and is it
	inside the ability's range — because the client cannot be authoritative about
	it anyway and running the expensive half twice would buy nothing.

	Recoloured only when the answer CHANGES. This runs every frame and a model
	can be a hundred parts; rewriting all of them sixty times a second to the
	colour they already were is the kind of thing that only shows up on a phone.
]]
local function stepGhost()
	local ghost = state.ghost
	if not ghost then
		return
	end
	--[[ A ghost only ever exists inside an aim, so `state.aiming` is a real slot
	     here rather than the 0 it rests at. ]]
	local card = cards[state.aiming]
	local definition = if card then AbilityConfig.get(card.id) else nil
	local character = player.Character
	local root = if character then RigUtil.getRoot(character) else nil
	local point = aimPoint()

	local ok = point ~= nil and definition ~= nil and root ~= nil
	local placing = placeHint()
	local hint = placing
	local resting: Vector3? = point
	if ok then
		local aimed = point :: Vector3
		--[[ Range is checked here so a spot the server will refuse turns red
		     BEFORE the click, rather than the press being sent and quietly doing
		     nothing. The ghost keeps following the crosshair past the limit on
		     purpose — a preview that stopped moving reads as the game freezing,
		     where a red one reads as an answer. ]]
		if (aimed - (root :: BasePart).Position).Magnitude > (definition :: any).range then
			ok = false
			hint = HINT_TOO_FAR
		end
		--[[ The same floor search the server runs, so the preview stands where
		     the real one will. Without it a turret aimed at a railing previews
		     floating at railing height and then deploys on the floor below. ]]
		-- The same list the server places with, so the preview sits where the
		-- turret will: on the floor, never on a body standing on it.
		local ignore: { Instance } = { character }
		local infectedFolder = Workspace:FindFirstChild("Infected")
		if infectedFolder then
			table.insert(ignore, infectedFolder)
		end
		for _, other in Players:GetPlayers() do
			if other.Character then
				table.insert(ignore, other.Character)
			end
		end
		local ground = RaycastUtil.groundAt(aimed, 12, ignore)
		if ground then
			resting = ground
			-- Neither on the workbench nor into the side of it: the server's rule (Turret.activate).
			if ok and BenchRoom.gap(ground) < MapConfig.GunBench.Room then
				ok = false
				hint = HINT_BENCH
			end
		else
			ok = false
			--[[ Named second on purpose: with no floor at all there is nothing to
			     be too far from, so this is the more useful of the two. ]]
			hint = HINT_NO_GROUND
		end
	elseif point == nil then
		--[[ The crosshair is on the skybox. Same message as bad footing, because
		     to the player it is the same problem: there is nowhere to put it. ]]
		hint = HINT_NO_GROUND
	end

	if hint ~= state.hint then
		state.hint = hint
		reticleHint.Text = hint
		reticleHint.TextColor3 = if hint == placing then COLOR.TextSecondary else GHOST_BAD
	end

	if resting then
		--[[ Faced away from the player, which is what deploy does — a turret
		     model has a barrel, and previewing it pointed back at you would be
		     showing the wrong thing every time. Seated through the same shared
		     helper deploy uses, so the two cannot disagree about where the
		     model's feet are. ]]
		local at = resting :: Vector3
		local heading = if root
			then Vector3.new(at.X - root.Position.X, 0, at.Z - root.Position.Z)
			else Vector3.zero
		AbilityAssets.seat(ghost, at, heading)
	end

	--[[ Parented only on the frame it changes. This runs every frame and a
	     reparent is not a free property write. ]]
	local wantedParent = if resting then Workspace else nil
	if ghost.Parent ~= wantedParent then
		ghost.Parent = wantedParent
	end

	if ok ~= state.ghostOk then
		state.ghostOk = ok
		local colour = if ok then GHOST_OK else GHOST_BAD
		for _, part in ghost:GetDescendants() do
			if part:IsA("BasePart") then
				part.Color = colour
			end
		end
	end
end

--[[ Per-frame, and it writes nothing unless the WHOLE second changed. A
     countdown redrawn sixty times a second to show the same two characters is
     sixty property writes for nothing. ]]
--[[ The cards follow the HUD rather than keeping their own flags: the main menu
     and the end-of-round card both already tell HudController, and a separate
     list here would be one more thing each of them had to remember. Without it
     the cards sat over the round card reading READY. ]]
local endAim: () -> ()
local layoutReticle: () -> ()

local function hudShown(): boolean
	local hud = Registry.find("HudController")
	if hud and typeof(hud.isVisible) == "function" then
		local ok, shown = pcall(hud.isVisible, hud)
		return not ok or shown ~= false
	end
	return true
end

local function step()
	local shown = hudShown()
	if gui.Enabled ~= shown then
		gui.Enabled = shown
	end
	if not shown and state.aiming ~= 0 then
		endAim()
	end
	-- A revive begun with a spot being picked, or finished: the bar gives way, and comes back.
	if state.aiming ~= 0 and promptHeld() ~= state.held then
		state.held = not state.held
		layoutReticle()
	end
	stepGhost()
	stepRefusal()
	-- On touch there is nothing here to redraw: the pad's own buttons say it.
	if not stack.Visible then
		return
	end
	for index, card in cards do
		if not card.frame.Visible then
			continue
		end
		local whole = secondsLeft(card)
		if whole == card.shownWhole then
			continue
		end
		card.shownWhole = whole

		if whole <= 0 then
			card.status.Text = if state.aiming == index then "PICK A SPOT" else "READY"
			card.status.TextColor3 = if state.aiming == index then COLOR.AccentBright else COLOR.TextPrimary
			card.stroke.Color = COLOR.BorderBright
			card.frame.BackgroundTransparency = 0.3
		else
			card.status.Text = string.format("%ds", whole)
			card.status.TextColor3 = COLOR.TextDim
			card.stroke.Color = COLOR.Border
			card.frame.BackgroundTransparency = 0.62
		end
	end
end

-- ── aiming ──────────────────────────────────────────────────────────────────

function endAim()
	if state.aiming == 0 then
		return
	end
	local slot = state.aiming
	state.aiming = 0
	--[[ Cleans the confirm binding, the cancel listener AND the ghost, which is
	     in the trove. The nil-out below is bookkeeping, not the destruction. ]]
	aimTrove:clean()
	state.ghost = nil
	reticle.Visible = false
	--[[ Forces the card back off its cached second, so "PICK A SPOT" is replaced
	     on the next frame rather than whenever the clock happens to tick. ]]
	local card = cards[slot]
	if card then
		card.shownWhole = -1
	end
end

local function send(slot: number, target: Vector3?)
	Remotes.Event.RequestAbility:FireServer({ slot = slot, target = target })
end

--[[
	Takes the spot under the crosshair, if it is one the server would accept.

	A RED ghost is refused here and the player stays in placement mode. The
	server would refuse it too and charge no cooldown, so nothing is lost either
	way — but being dropped out of placement with no turret and no explanation
	reads as a bug, and being left aiming with the preview still red reads as
	"not there". Only previewed abilities get this: without a ghost there is
	nothing the client has actually judged, so the press goes through and the
	server answers.
]]
local function confirmAim(slot: number)
	if state.ghost and not state.ghostOk then
		UiSound.play(AudioConfig.UI.MenuBack)
		-- The bar that says why is waiting for a hold to end (layoutReticle).
		if not reticle.Visible then
			showRefusal(state.hint)
		end
		return
	end
	local point = aimPoint()
	if point then
		send(slot, point)
	end
	endAim()
end

--[[
	Puts the player into "choose a spot" for one slot.

	A mode rather than a hold, because it has to work identically on a mouse, a
	thumbstick and a thumb — all three of them can point a camera and press a
	button, and only one of them can hold a key while doing something else. The
	crosshair IS the cursor on every scheme, which is why there is no separate
	touch path here.
]]
local function beginAim(slot: number)
	--[[ A new placement owns the reticle, so any refusal still sitting on it is
	     dropped rather than left to expire over the top of the new one. ]]
	refusalUntil = 0
	reticleLabel.TextColor3 = COLOR.AccentBright

	if state.aiming == slot then
		--[[ Pressing the same key again confirms, rather than doing nothing. On a
		     phone the pad's ability button is the only confirm there is, so it has
		     to be both halves of the gesture. ]]
		confirmAim(slot)
		return
	end

	endAim()
	state.aiming = slot
	state.held = promptHeld()
	reticle.Visible = true
	-- The X with it, on the one scheme that has no key to back out with.
	layoutReticle()

	--[[ A ghost for anything that declares one. Cheap to fail: an ability with
	     no `preview`, or a preview whose model nobody has uploaded, simply aims
	     with the reticle alone — which is exactly what the cryo field and the
	     airstrike do by design. ]]
	local definition = AbilityConfig.get(cards[slot] and cards[slot].id or "")
	if definition and definition.preview then
		local ghost = AbilityAssets.ghost(definition.preview, GHOST_TRANSPARENCY, GHOST_OK)
		state.ghost = ghost
		--[[ Owned by the aim trove as well as by endAim. endAim covers the normal
		     path; the trove covers the ones that skip it — a controller torn down
		     mid-placement would otherwise leave the model in Workspace with
		     nothing left alive to destroy it. ]]
		if ghost then
			aimTrove:add(ghost)
		end
		--[[ Neither yes nor no, so the first stepGhost paints it whichever it
		     actually is. It said no here, which is also the answer to a spot too
		     far off: that was no change, and the ghost stood there in the green it
		     is made in with TOO FAR AWAY written over it. ]]
		state.ghostOk = nil
	end
	--[[ Back to the plain instruction on every entry. Without a ghost nothing
	     ever rewrites it, so an airstrike opened right after a refused turret
	     placement would still be showing that turret's complaint. ]]
	state.hint = placeHint()
	reticleHint.Text = state.hint
	reticleHint.TextColor3 = COLOR.TextSecondary
	reticleLabel.Text = if definition then definition.displayName else ""
	local card = cards[slot]
	if card then
		card.shownWhole = -1
	end

	--[[
		Bound through ContextActionService and SUNK, rather than watched.

		The confirm is the fire control on a mouse and on a pad — which is also
		what shoots the gun in your hands. A raw InputBegan listener sees the
		press but cannot stop it, so placing an airstrike also emptied a magazine
		into the floor in front of you. Bound above InputController's own priority
		and returning Sink, the shot never happens.

		── AND NOT TOUCH ───────────────────────────────────────────────────────
		UserInputType.Touch is deliberately NOT in this list, and it used to be.
		On a phone the camera is aimed by dragging, and a drag opens with a touch
		Begin — so a binding that confirmed on one placed the turret at whatever
		the camera happened to be pointing at the instant the player reached up to
		aim, and sinking it stopped them turning at all. It was harmless only for
		as long as touch had no way to reach placement in the first place.

		A phone confirms with the pad's button it started from, which is a control
		that exists, is already under a thumb, and is not the one being dragged.
		The pad comes in through press, below, like every other key.

		Torn down with aimTrove the moment the mode ends, so nothing here can
		outlive the aim and eat a trigger pull afterwards.
	]]
	ContextActionService:BindActionAtPriority(
		AIM_ACTION,
		function(_name: string, inputState: Enum.UserInputState): Enum.ContextActionResult
			if inputState ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Sink
			end
			confirmAim(slot)
			return Enum.ContextActionResult.Sink
		end,
		false,
		AIM_PRIORITY,
		Enum.UserInputType.MouseButton1,
		Enum.KeyCode.ButtonR2
	)
	aimTrove:add(function()
		ContextActionService:UnbindAction(AIM_ACTION)
	end)

	--[[ Backed out of like a screen (UI/WayBack), with whatever is over the round
	     going first. On a pad B is crouch as well, and crouching as you back out
	     is harmless. Roblox's own menu, which is what Escape opens, is as good a
	     reason to drop the aim as any. ]]
	aimTrove:add(WayBack.on(gui, function()
		endAim()
		UiSound.play(AudioConfig.UI.MenuBack)
	end))
	aimTrove:connect(GuiService.MenuOpened, endAim)
end

-- ── public ──────────────────────────────────────────────────────────────────

--[[ A slot's key was pressed. The single entry point InputController uses; it
     knows a slot number and nothing else about abilities. ]]
function AbilityController:press(slot: number)
	--[[ Nothing starts under a cutscene or the end-of-round card, aimed or
	     not, and nothing is said about it: the reticle a refusal is written
	     on is not on screen. See setCinematic. ]]
	if state.cinematic then
		return
	end
	--[[ By what is in the slot, and not by whether its card is up: on touch it
	     never is. ]]
	local card = cards[slot]
	local definition = if card then AbilityConfig.get(card.id) else nil
	if not definition then
		return
	end

	--[[ Refused here as a courtesy, not as a gate — the server checks the same
	     thing and is the one that decides. Firing anyway would just spend a
	     round trip to be told no, and would make the card a liar. ]]
	if now() < card.readyAt then
		UiSound.play(AudioConfig.UI.MenuBack)
		showRefusal("Still cooling down.")
		return
	end

	--[[
		And not before the round is running.

		AbilityService requires RoundState == InProgress and refuses everything
		else, but nothing here stopped a placement STARTING during prep — so the
		card said READY, the ghost worked, the spot went green, and the confirm
		came back refused every time. The one state where the whole placement
		system looks like it works and cannot possibly succeed.

		The listener further down already ends an aim when the round leaves
		InProgress, so this file always meant placement to be in-round only. It
		just never said so at the front door.
	]]
	if not roundAllowsAbilities() then
		UiSound.play(AudioConfig.UI.MenuBack)
		showRefusal("Not right now.")
		return
	end

	--[[ Nor down, hanging or held, where the server refuses every one of them. A
	     placement opened there took the trigger from the pistol, and on a tablet
	     its bar lay across the YOU ARE DOWN card. ]]
	if CANNOT_PLACE[tostring(Attributes.get(player, PA.State, STATE.Spectating))] then
		UiSound.play(AudioConfig.UI.MenuBack)
		showRefusal("Not while you are down.")
		return
	end

	if definition.targeted then
		beginAim(slot)
		return
	end
	send(slot, nil)
end

-- Whether a spot is being picked. PromptController asks: the placement's bar, where it is one, has its place.
function AbilityController:isAiming(): boolean
	return state.aiming ~= 0
end

--[[ What a slot has to say, for whatever is saying it: the ability in it ("" for
     none), the whole seconds until it may be used (0 for ready), and whether
     its placement is open. TouchController's button is a phone's only readout
     of any of the three, and it is this card's own answer. ]]
function AbilityController:getReadout(slot: number): (string, number, boolean)
	local card = cards[slot]
	if not card then
		return "", 0, false
	end
	return card.id, secondsLeft(card), state.aiming == slot
end

--[[ How far down the screen the top of the cards is, border included, in
     ScaleLayer pixels, or nil while none is drawn. The clue counter over them
     asks, through TouchLayout.columnFloor. ]]
function AbilityController:getCardTop(): number?
	if not (gui and gui.Enabled and stack.Visible) then
		return nil
	end
	for _, card in cards do
		if card.frame.Visible then
			local screen = TouchLayout.now()
			return screen.height
				- TouchLayout.abilityFoot(screen)
				- stack.Size.Y.Offset
				- LAYOUT.BorderThickness
		end
	end
	return nil
end

--[[
	True while a cutscene or an end-of-round card has the screen, pushed by
	OverlayController's cinematic switch as it is to the HUD.

	A placement in progress ends on the spot, and none can start until it lets
	go (see press). The ghost is a model in Workspace, posed every frame where
	the camera's centre ray lands, and in a cutscene that is wherever the lens
	is pointing. The confirm is bound above InputController's own priority, so
	the cutscene holding InputController off never reaches it: a click in the
	flight would place the ability under the lens. The HUD going dark ended
	the aim too, but only on step's next frame, and it never stopped a new one
	starting.
]]
function AbilityController:setCinematic(value: boolean)
	state.cinematic = value == true
	if state.cinematic then
		endAim()
	end
end

-- ── build ───────────────────────────────────────────────────────────────────

local function buildCard(index: number)
	local frame = Widgets.frame(stack, "Slot" .. index, COLOR.PanelRaised, 0.3)
	frame.LayoutOrder = index
	frame.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	frame.Visible = false
	local stroke = Widgets.edge(frame, SHAPE.Tile, COLOR.BorderBright)

	local stripe = Widgets.frame(frame, "Stripe", COLOR.Accent, 0)
	stripe.Position = UDim2.fromOffset(SHAPE.StripeInset, CARD_TOP)
	stripe.Size = UDim2.new(0, SHAPE.StripeWidth, 1, -CARD_TOP * 2)
	Widgets.round(stripe)

	-- The size of the name and the key, and where the status falls under them, are layoutCards'.
	local name = Widgets.label(frame, "Name", FONT.Heading, TEXT.Tiny, COLOR.TextSecondary)
	name.Position = UDim2.fromOffset(CARD_LEFT, CARD_TOP)
	name.TextTruncate = Enum.TextTruncate.AtEnd

	local status = Widgets.label(frame, "Status", FONT.Numeric, TEXT.Body, COLOR.TextPrimary)
	status.Size = UDim2.new(1, -(CARD_LEFT + LAYOUT.PanelPadding), 0, TEXT.Body + 2)

	--[[ The key, across from the name, dim. It is the thing a new player needs once
	     and never again, so it is present and quiet rather than absent or loud. ]]
	local key = Widgets.label(frame, "Key", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	key.AnchorPoint = Vector2.new(1, 0)
	key.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, CARD_TOP)
	key.TextXAlignment = Enum.TextXAlignment.Right

	cards[index] = {
		frame = frame,
		name = name,
		status = status,
		stroke = stroke,
		key = key,
		id = "",
		readyAt = 0,
		shownWhole = -1,
	}
end

--[[ The cards for this screen and this scheme: put away on touch, over the
     health bars otherwise, their small type a size up on a phone somebody has
     clipped a controller to. Each redraws its second on the next frame, so a
     card that has just come back is not showing the one it left with. ]]
local function layoutCards()
	local screen = TouchLayout.now()
	local small = TouchLayout.smallText(screen)
	stack.Visible = not screen.touch
	stack.Position = UDim2.new(0, STACK_X, 1, -TouchLayout.abilityFoot(screen))
	for _, card in cards do
		-- How wide the name may be is refreshSlots', which knows the key beside it.
		card.name.TextSize = small
		card.status.Position = UDim2.fromOffset(CARD_LEFT, CARD_TOP + small + 3)
		card.key.TextSize = small
		--[[ Wide enough for "VIEW+X", which is the longest thing this ever says. A
		     28-pixel box sized for "Z" truncated the gamepad prompt to nothing. ]]
		card.key.Size = UDim2.fromOffset(56, small + 2)
		card.shownWhole = -1
	end
end

--[[
	The placement's words, and on touch its way out.

	With a mouse or a pad it is two lines of text over the crosshair. On a phone
	that is where the countdown and the crosshair's own top tick are, so it is a
	bar under the crosshair instead, in the interact prompt's place, and it is one
	on a tablet too, for the X at its left end: the prompt steps aside while a spot
	is being picked (PromptController), and TouchLayout keeps the bar off the pad
	and the left column as it keeps the prompt. A phone with a controller clipped
	to it has the bar without the X, because B is the way out.

	A hold is the one thing the prompt does not step aside for: a thumb may be on
	it, and its seconds are what everybody is waiting for. So for as long as one
	runs the bar is under the prompt on a tablet, and on a phone, where the
	subtitles are under it, the bar waits. The ghost and the lit button say the
	placement is still open, and a tap on a spot that will not do says why on the
	HUD's own line (confirmAim).
]]
function layoutReticle()
	local screen = TouchLayout.now()
	local touch, barred = screen.touch, isBarred()
	reticleCancel.Visible = touch and state.aiming ~= 0
	local align = if touch then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	reticleLabel.TextXAlignment = align
	reticleHint.TextXAlignment = align
	reticleHint.TextWrapped = barred
	reticleHint.TextYAlignment = if barred then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
	reticleHint.TextSize = TouchLayout.smallText(screen)
	if not barred then
		local lines = TEXT.Small + 6 + reticleHint.TextSize + 2
		local foot = TouchLayout.overCrosshair(screen.height, screen.height * 0.42 - 20 + lines)
		reticle.Visible = reticle.Visible or state.aiming ~= 0
		reticle.BackgroundTransparency = 1
		reticle.AnchorPoint = Vector2.new(0.5, 1)
		reticle.Position = UDim2.new(0.5, 0, 0, foot)
		reticle.Size = UDim2.fromOffset(320, lines)
		reticleLabel.Position = UDim2.fromOffset(0, 0)
		reticleLabel.Size = UDim2.new(1, 0, 0, TEXT.Small + 2)
		reticleHint.Position = UDim2.fromOffset(0, TEXT.Small + 6)
		reticleHint.Size = UDim2.new(1, 0, 0, reticleHint.TextSize + 2)
		return
	end

	local left, right, top = TouchLayout.promptRoom(screen)
	local under = if state.held then TouchLayout.underPrompt(screen) else top
	local height = TouchLayout.PromptHeight
	local width = math.min(BAR_WIDTH, right - left)
	reticle.Visible = state.aiming ~= 0 and under ~= nil
	reticle.BackgroundTransparency = 0.25
	reticle.AnchorPoint = Vector2.new(0.5, 0)
	reticle.Position = UDim2.fromOffset(TouchLayout.middle(screen, left, right, width), under or top)
	reticle.Size = UDim2.fromOffset(width, height)
	reticleCancel.Size = UDim2.fromOffset(height, height)
	-- The words fill what the X leaves: the name, and the hint on the two lines under it.
	local inset = LAYOUT.PanelPadding + (if touch then height else 0)
	local room = -inset - (if touch then LAYOUT.ElementGap else LAYOUT.PanelPadding)
	reticleLabel.Position = UDim2.fromOffset(inset, 4)
	reticleLabel.Size = UDim2.new(1, room, 0, TEXT.Small + 2)
	reticleHint.Position = UDim2.fromOffset(inset, 4 + TEXT.Small + 2)
	reticleHint.Size = UDim2.new(1, room, 0, height - 8 - TEXT.Small - 2)
end

--[[ The screen changed, or the player picked up another input. In the middle of
     a placement as much as outside one: a tablet's pad set down with a turret's
     ghost up gets its X, and the words that go with it, at once. ]]
local function onScreen()
	layoutCards()
	layoutReticle()
	refreshSlots()
	if state.aiming ~= 0 and (state.hint == HINT_PLACE or state.hint == HINT_PLACE_TOUCH) then
		state.hint = placeHint()
		reticleHint.Text = state.hint
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Abilities"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Hud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")

	stack = Widgets.frame(layer, "Abilities", COLOR.Panel, 1)
	stack.AnchorPoint = Vector2.new(0, 1)
	stack.Size = UDim2.fromOffset(CARD_WIDTH, AbilityConfig.MaxSlots * (CARD_HEIGHT + CARD_GAP) - CARD_GAP)
	Widgets.list(stack, CARD_GAP)

	for index = 1, AbilityConfig.MaxSlots do
		buildCard(index)
	end

	--[[ The targeting prompt, by the crosshair (layoutReticle says where).
	     Deliberately text rather than a world marker: the ground marker is the
	     SERVER's, drawn when the strike is actually called, and a client-side
	     one would promise something the server has not agreed to yet. ]]
	reticle = Widgets.frame(layer, "Reticle", COLOR.Panel, 1)
	reticle.Visible = false
	Widgets.round(reticle, SHAPE.Tile)
	reticleLabel = Widgets.label(reticle, "Label", FONT.Heading, TEXT.Small, COLOR.AccentBright)
	reticleHint = Widgets.label(reticle, "Hint", FONT.Body, TEXT.Tiny, COLOR.TextSecondary)
	-- Over the crosshair there is no bar behind them.
	Widgets.outlined(reticleLabel)
	Widgets.outlined(reticleHint)
	--[[ "FIRE" rather than a named button: it is the left mouse and the right
	     trigger, and the one word covers both. Touch is the exception and gets
	     its own line — see HINT_PLACE_TOUCH — because on a phone the confirm is
	     the pad's ability button rather than the fire control. Rewritten on every
	     beginAim, so this is only what it says before the first one. ]]
	reticleHint.Text = HINT_PLACE

	--[[
		A real way out, for the one scheme with no cancel key.

		Backspace is the keyboard's and B is the pad's, and a phone has neither. A
		touch player who opened a placement and changed their mind could not back
		out of it: a second tap on the ability confirms, and confirming is REFUSED
		on a red spot — so aiming at the sky and thinking better of it left them
		holding a mode they could not leave without dying.

		At the left end of the placement's bar, a thumb's square. The right half
		of the screen is where a thumb drags to aim, and a cancel over there would
		be pressed by accident every time the player looked around.
	]]
	reticleCancel = Widgets.button(reticle, "Cancel")
	reticleCancel.BackgroundColor3 = COLOR.PanelRaised
	reticleCancel.BackgroundTransparency = 0.15
	reticleCancel.Text = "CANCEL"
	reticleCancel.Font = FONT.Heading
	reticleCancel.TextSize = TEXT.Small
	reticleCancel.TextColor3 = COLOR.TextPrimary
	reticleCancel.Visible = false
	-- Its corners at the bar's left end are the bar's own.
	Widgets.edge(reticleCancel, SHAPE.Tile, COLOR.BorderBright)
	--[[ An X rather than the word: everything else a phone presses mid-fight
	     is a picture now, and this is the pad's own X (UI/PadGlyph), sized the
	     share of the button's height that a pad picture takes of its circle.
	     The box is not Active, so a tap on the X still lands on the button.
	     The word is the fallback, kept for a build with no UITheme.PadIcon or
	     a drawing that cannot be made. ]]
	if PAD_ICON then
		local size = PANEL.RowHeightTouch * PAD_ICON.Scale
		local box = Instance.new("Frame")
		box.Name = "Icon"
		box.BackgroundTransparency = 1
		box.BorderSizePixel = 0
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromScale(0.5, 0.5)
		box.Size = UDim2.fromOffset(size, size)
		box.Parent = reticleCancel
		local cross = PadGlyph.build(box, "Cancel", size)
		if cross then
			cross:setColor(COLOR.TextPrimary)
			cross:setVisible(true)
			reticleCancel.Text = ""
		end
	end
	trove:connect(reticleCancel.Activated, function()
		endAim()
		UiSound.play(AudioConfig.UI.MenuBack)
	end)

	layoutCards()
	layoutReticle()
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function AbilityController:init()
	build()
end

function AbilityController:start()
	for index = 1, AbilityConfig.MaxSlots do
		local idAttribute, readyAttribute = AbilityConfig.attributesFor(index)
		if idAttribute then
			trove:connect(player:GetAttributeChangedSignal(idAttribute), refreshSlots)
		end
		if readyAttribute then
			trove:connect(player:GetAttributeChangedSignal(readyAttribute), refreshCooldowns)
		end
	end
	refreshSlots()
	refreshCooldowns()

	--[[ A refusal cancels any aim in progress and says so. A success needs no
	     handling at all: the cooldown attribute is what changes, and the card is
	     already watching it. ]]
	trove:connect(Remotes.Event.AbilityResult.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" or payload.ok ~= false then
			return
		end
		endAim()
		UiSound.play(AudioConfig.UI.MenuBack)
		--[[ AFTER endAim, which hides the reticle this then puts back up. The
		     other order shows the reason for one frame and hides it. ]]
		showRefusal(payload.reason)
	end)

	--[[
		Anything that makes a placement impossible cancels it.

		Without this, being pounced mid-placement left the ghost following a
		spectator camera around the map, the prompt on screen, and — worst — the
		confirm still bound at High + 500, so the first shot fired after a respawn
		was swallowed and spent as a placement instead.

		Both halves matter and neither implies the other: a player can die
		without the round ending, and a round can end with everyone alive.
	]]
	local function cancelIfUnplaceable()
		if CANNOT_PLACE[tostring(Attributes.get(player, PA.State, STATE.Spectating))] then
			endAim()
		end
	end
	trove:connect(player:GetAttributeChangedSignal(PA.State), cancelIfUnplaceable)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if not roundAllowsAbilities() then
			endAim()
		end
	end)

	--[[ Rebinding changes what the corner of a card says, and so does picking up
	     a controller — the prompt is per-scheme, so both have to redraw it. The
	     second also decides whether there are cards at all, and with a change of
	     screen it moves everything here (onScreen).

	     Only the second half used to be wired. The rebind listener asked for
	     `input.created`, which is not a field of InputController at all — the
	     only `created` in that file is a local inside signalIn — so the guard was
	     nil, the branch never connected, and a rebound ability key kept showing
	     the old letter until something else happened to redraw the card.
	     SettingsController.changed is the signal a rebind actually fires. ]]
	local settings = Registry.find("SettingsController")
	if settings and settings.changed then
		trove:add(settings.changed:connect(refreshSlots))
	end
	trove:add(TouchLayout.onChanged(onScreen))
	onScreen()

	trove:connect(RunService.RenderStepped, step)
end

function AbilityController:destroy()
	aimTrove:destroy()
	trove:destroy()
	table.clear(cards)
end

Registry.register("AbilityController", AbilityController)

return AbilityController
