--!nonstrict
--[[
	SpectateController — watching the people who are still alive.

	── WHAT THERE WAS BEFORE ───────────────────────────────────────────────────
	Dying unlocked the camera: CameraController drops a dead survivor out of
	locked first person and lets them zoom out to 128 studs, with a comment
	saying that is "most of what makes death bearable". It is not, because the
	camera is still pointed at YOUR OWN BODY. A player who dies at the start of a
	fifteen-minute round spends the rest of it looking at the spot they died in
	while the fight walks away from them.

	This is the other half: pick a teammate and follow them.

	── IT IS A CAMERA CHOICE AND NOTHING ELSE ──────────────────────────────────
	No remote, no server state, no permission. Every character in the round is
	already replicated to every client, so following one is a local decision
	about where to point a camera — and a dead player has nothing to gain from
	the server that they do not already have. Which also means it cannot break
	anything: the worst failure available here is looking at the wrong person.

	── FIRE AND AIM CYCLE ──────────────────────────────────────────────────────
	Rather than new bindings. Both exist on all three schemes already — mouse
	buttons, both triggers, the FIRE and AIM buttons on the touch pad — and both
	are meaningless while you are dead, so nothing is taken from anybody and a
	console or a phone gets this for free the moment it ships. WeaponController
	independently refuses to fire while dead, so there is no double meaning.
	The pad's two buttons are pictures, so while you watch they show a forward
	and a back arrow (TouchController asks isWatching), and the touch hint
	names the arrows.

	── AND IT RE-ASSERTS ───────────────────────────────────────────────────────
	Roblox owns CameraSubject and puts it back on your own Humanoid whenever it
	feels like it — a respawn, a character rebuild, its own camera scripts. So the
	subject is compared on the frame loop rather than set once. One property read
	per frame while dead, and none at all while alive.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local UITheme = require(Shared.Config.UITheme)

local DeathNotice = require(script.Parent.DeathNotice)
local FreeCursor = require(script.Parent.FreeCursor)
local Glyph = require(script.Parent.Glyph)
local Identity = require(script.Parent.Identity)
local RivalsKit = require(script.Parent.RivalsKit)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local TEXT = UITheme.TextSize
local LAYOUT = UITheme.Layout

local GA = Attributes.Game
local PA = Attributes.Player
local STATE = Enums.SurvivorState

local player = Players.LocalPlayer
local trove = Trove.new()

--[[ The states with no game left to play. The same two CameraController unlocks
     the camera for, and deliberately not Incapacitated: a downed survivor is
     still in the round, still shooting a pistol, and still worth reviving. ]]
local WATCHING_STATES: { [string]: boolean } = {
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
}

local CARD_WIDTH = 320
local CARD_HEIGHT = 44
--[[ Taller by one line for somebody who died: when they are back, and on how many
     lives. The death card says it first and then clears off the picture
     (OverlayController), and this is where it stays. ]]
local BACK_LINE = 16
-- What is left under the last line, whichever it is, so that no word stands on the card's edge.
local CARD_FOOT = 5

--[[
	How far back the camera sits while following somebody else.

	Not the dead-player band CameraController hands out, which starts at 0.5 —
	and 0.5 is exactly where the camera already is when you die, because
	survivors are locked to first person. Left alone, the first frame of
	spectating puts you inside a teammate's skull with nothing to say so, and the
	only way out is a scroll wheel that a console and a phone do not have.

	So the floor is well clear of the head. The ceiling stays generous: watching
	the whole room a fight is happening in is a fair thing to want when there is
	nothing else left to do.
]]
local SPECTATE_ZOOM_MIN = 9
local SPECTATE_ZOOM_MAX = 70

--[[ A right mouse button let go inside this many seconds was a press, and means
     BACK; held longer it was turning the camera. ]]
local BACK_TAP = 0.25

-- How often the name on the card is looked at again, for its colour and its number.
local NAME_EVERY = 1

local gui: ScreenGui
local card: Frame
local nameLabel: TextLabel
local leaveButton: TextButton
local leaveLabel: TextLabel

--[[ The way-out button's own height. Outside the card rather than inside it,
     because the card is sized for two lines of text and a late joiner should not
     make a dead survivor's card taller.

     Sized from the touch standard rather than by eye. It was 26, which on a
     phone — where the interface is drawn at ScaleLayer's 0.75 floor — is 19.5
     REAL pixels against this project's 42. It is the only control on the screen
     and it is offered to somebody who has just been told they cannot play for
     fifteen minutes; being unable to press it is the worst version of that. ]]
local LEAVE_HEIGHT = UITheme.Panel.RowHeightTouch
-- Not as wide as the card: on the narrowest phone that reached under the thumb on AIM.
local LEAVE_WIDTH = 240
local hintLabel: TextLabel
local backLabel: TextLabel

local state = {
	watching = false,
	--[[ Who we are following. Held as the PLAYER rather than the Humanoid: a
	     character is rebuilt on every respawn and a stale Humanoid would leave
	     the camera watching a body that no longer exists. ]]
	target = nil :: Player?,
	nameAt = 0, -- when their name on the card is looked at again
	shownName = "",
	shownHint = "",
	shownBack = "",
	--[[
		Set when this player joined a server whose round had already started.

		They are spectating for a different reason from everybody else on this
		screen — not dead, just late, or back after their connection dropped —
		and the difference is worth saying, because "WAVE 7 IN PROGRESS · YOU
		JOIN IN 0:42" is the whole answer to the question they are actually
		asking, which is whether the game is broken.

		It is also the only state in which the way out is offered. A dead
		survivor has teammates who can defib them; a late joiner has nothing to
		wait for except the clock.
	]]
	late = false,
	lateWave = 0,
	--[[ Late, and joining the team in this round, as Classic and Campaign let
	     anybody do who is not out of it (the server says so:
	     RoundInProgress.dropIn), so the promise is the next breather, or the
	     finale's next wave, rather than the next round. ]]
	dropIn = false,
	countAt = 0, -- when the late card's seconds, or a dead player's way back, are looked at again
	repickAt = 0,
	--[[ EVERY MAN FOR THEMSELVES, dead with a life left: the camera stays over their own
	     body, and not over the shoulder of whoever they will be fighting in six seconds. No card
	     either: the death card says when they are back. ]]
	fallen = false,
	-- And out of it, with that mode's own card up (RivalsController): this one waits.
	covered = false,
	-- The death card is up and says when they are back, so this one does not say it as well.
	told = false,
	--[[ A cutscene owns the camera (setCinematic). Nothing here writes to it,
	     and the watching label stays down, until the cutscene lets go. ]]
	cinematic = false,
}

--[[ Everyone worth watching, in a stable order.

     Stable because the cycle has to be predictable: UserId sorts the same way on
     every frame and for every player, so pressing next twice always lands two
     people along rather than wherever the table happened to be walked. ]]
local function candidates(): { Player }
	local found = {}
	if state.fallen then
		return found
	end
	for _, other in Players:GetPlayers() do
		if other == player then
			continue
		end
		if WATCHING_STATES[Attributes.get(other, PA.State, STATE.Spectating)] then
			continue
		end
		local character = other.Character
		if character and character:FindFirstChildOfClass("Humanoid") then
			table.insert(found, other)
		end
	end
	table.sort(found, function(a, b)
		return a.UserId < b.UserId
	end)
	return found
end

local function step(list: { Player }, direction: number)
	if #list == 0 then
		state.target = nil
		return
	end
	local index = table.find(list, state.target)
	if not index then
		--[[ Nothing selected yet. The wrap below is written for a real index and
		     answers a zero one two places off, which is a fiddly thing to notice
		     and a silly thing to ship: from nowhere, forward means the first and
		     back means the last. ]]
		state.target = if direction > 0 then list[1] else list[#list]
		return
	end
	state.target = list[(index - 1 + direction) % #list + 1]
end

--[[ The camera actually follows a HUMANOID, so this is where the player we are
     tracking turns back into one. Nil at every step it cannot: no target, no
     character yet, or a character mid-rebuild. ]]
local function subjectOf(target: Player?): Humanoid?
	if not target then
		return nil
	end
	local character = target.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid:IsA("Humanoid") then humanoid else nil
end

local function ownHumanoid(): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid:IsA("Humanoid") then humanoid else nil
end

--[[
	The late card's second line: when this player is in.

	It is a promise, and the load-bearing half of the card. Somebody who has just
	been told they are not playing needs to know they will be, and when.

	Whoever joins the team in this round is told how long that is: the breather
	starts when the wave on the clock ends. Without a number in a breather, where
	one waits who dropped out and came back between the same two waves (it is the
	NEXT breather they join at, a whole wave away), and in Campaign's finale, which
	has no breathers and takes them as its next wave starts. A wave that ends when
	the round does has nothing after it, so there the promise is over. So it is
	with nobody of the team left standing: the round is lost in a moment.

	Whoever does not (out of lives, or back from LEAVE MATCH, or too late) is in
	the next round, in Classic and in Versus, won or lost: they have asked for it,
	and the server keeps their pick. Nobody goes from a Campaign round into the
	next one without picking again, though. Its whole team goes back to the main
	menu after the poster, watchers too, so there they are told to pick again.
]]
local function lateHint(): string
	local fighting = Attributes.get(Workspace, GA.WavePhase, "") == "Active"
	local endsAt = Attributes.get(Workspace, GA.WaveEndsAt, 0)
	local lastWave = fighting and endsAt >= Attributes.get(Workspace, GA.RoundEndsAt, 0) - 0.5
	if state.dropIn and not lastWave and DeathNotice.othersStand(player) then
		if Attributes.get(Workspace, GA.CampaignPowered, false) == true then
			return "YOU JOIN AT THE NEXT WAVE"
		end
		local left = math.ceil(endsAt - Workspace:GetServerTimeNow())
		if fighting and left > 0 then
			return string.format("YOU JOIN IN %d:%02d", left // 60, left % 60)
		end
		return CampaignConfig.Copy.DropInHint
	end
	return if Attributes.get(Workspace, GA.Mode, "") == CampaignConfig.Mode
		then "PICK A MODE AGAIN WHEN THE ROUND ENDS"
		else "YOU ARE IN THE NEXT ROUND"
end

local function hintText(): string
	local input = Registry.find("InputController")
	local scheme = if input and typeof(input.getScheme) == "function"
		then select(2, pcall(input.getScheme, input))
		else nil
	local nextGlyph = Glyph.forAction("Fire", scheme, input)
	local backGlyph = Glyph.forAction("Aim", scheme, input)
	--[[ A phone has no key names to print, and the words FIRE and AIM are not
	     on its screen either: the pad draws pictures, and while you watch,
	     those two buttons are a forward and a back arrow. So the line names
	     the arrows. In words, not arrow characters: a glyph the font does not
	     carry draws as an empty box. ]]
	if scheme == "Touch" then
		return "TAP THE ARROWS TO CHANGE"
	end
	if nextGlyph == "" or backGlyph == "" then
		return ""
	end
	return string.format("%s NEXT   %s BACK", nextGlyph, backGlyph)
end

-- Whether this player's own card (OverlayController) is up, which names the lives and the way back first.
local function deathCardUp(): boolean
	local overlay = Registry.find("OverlayController")
	return overlay ~= nil and typeof(overlay.getCardBox) == "function" and overlay:getCardBox() ~= nil
end

-- Below, with the rest of the card's height, which redraw can change.
local claimTop: () -> ()

local function redraw()
	state.told = deathCardUp()
	local target = state.target
	--[[ Which of the two ways there is no way back matters to the player reading
	     it: waiting for a rescue is something a teammate can still fix, and being
	     out of lives is not. The card says which without them having to work it
	     out from the fact that nobody has come. ]]
	local out = Attributes.get(player, PA.Eliminated, false) == true
	local text
	if state.late then
		--[[ A late joiner is not waiting on a defib — they are waiting on the
		     next breather, or the next round. Saying THAT is the whole point of
		     the flag: it answers the question they are actually asking, which
		     is whether the game failed to spawn them. ]]
		-- The live wave, not the one quoted at join: a late joiner can sit
		-- through several of them.
		-- Campaign's count of waves fought where there is one: its wave index
		-- is the stage, which stops at 14. Read in a Campaign round only: the
		-- count is zeroed on the way back to the lobby, and a round started
		-- before that (the command bar, a Versus half's restart) would keep it.
		local live = if Attributes.get(Workspace, GA.Mode, "") == CampaignConfig.Mode
			then Attributes.get(Workspace, GA.CampaignWave, 0)
			else 0
		if live <= 0 then
			live = Attributes.get(Workspace, GA.WaveIndex, 0)
		end
		local wave = math.max(live, state.lateWave)
		-- As the wave box beside it has it: a breather is no wave in progress, and nor is the finale.
		local between = Attributes.get(Workspace, GA.WavePhase, "") == "Breather"
		text = if Attributes.get(Workspace, GA.CampaignPowered, false) == true
			then "FINALE IN PROGRESS"
			elseif Rivals.isOn() then "ROUND IN PROGRESS"
			elseif wave <= 0 then "ROUND IN PROGRESS"
			else string.format(if between then "WAVE %d CLEARED" else "WAVE %d IN PROGRESS", wave)
	elseif target then
		-- Who, in their own colour, which is how you find them on the panels. The words step back for it.
		text = Identity.tint(if out then "OUT — SPECTATING  " else "SPECTATING  ", COLOR.TextSecondary)
			.. Identity.rich(target)
	else
		text = "NOBODY LEFT TO WATCH"
	end
	if text ~= state.shownName then
		state.shownName = text
		nameLabel.Text = text
	end
	local hint = if state.late then lateHint() elseif target then hintText() else ""
	if hint ~= state.shownHint then
		state.shownHint = hint
		hintLabel.Text = hint
	end

	-- Only for a death: somebody late or only watching has no lives to count.
	local back = ""
	if
		not state.late
		and not state.told
		and Attributes.get(player, PA.State, STATE.Spectating) == STATE.Dead
	then
		local way = DeathNotice.wayBack(player)
		if way ~= "" then
			back = way .. " \194\183 " .. DeathNotice.lives(player)
		end
	end
	if back ~= state.shownBack then
		state.shownBack = back
		backLabel.Text = back
		backLabel.Visible = back ~= ""
		card.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT + if back ~= "" then BACK_LINE else 0)
		claimTop()
	end
end

local function place()
	if card then
		card.Position = UDim2.new(0.5, 0, 0, TopStack.top("Spectate"))
	end
end

--[[ Turns the whole thing on and off, and puts the camera back on the way out.

     Restoring the subject matters more than it looks: a player who is defibbed
     or rescued out of a closet gets their own body back, and a camera still
     bolted to whoever they were watching would follow that person around while
     the revived player walked blind. ]]
--[[ The card, plus the late joiner's button while it hangs under it. Claiming
     only the card let the objective line and event banner land on the button. ]]
function claimTop()
	local height = 0
	if state.watching and not state.fallen and not state.covered then
		height = CARD_HEIGHT + if state.shownBack ~= "" then BACK_LINE else 0
		if leaveButton and leaveButton.Visible then
			height += LAYOUT.ElementGap + LEAVE_HEIGHT
		end
	end
	TopStack.set("Spectate", height)
end

local function setWatching(on: boolean)
	if state.watching == on then
		return
	end
	state.watching = on
	gui.Enabled = on and not state.fallen and not state.covered
	claimTop()

	if on then
		step(candidates(), 1)
		place()
		redraw()
		return
	end

	state.target = nil
	local camera = Workspace.CurrentCamera
	local own = ownHumanoid()
	if camera and own then
		camera.CameraSubject = own
	end
	--[[ And the zoom band goes back to whoever owns it now. Asked rather than
	     restored from a snapshot: what the band should be depends on the state
	     the player is in on the way out, which is exactly the question
	     applyCameraMode exists to answer, and a remembered value would be the one
	     from before they died. ]]
	local cameras = Registry.find("CameraController")
	if cameras and typeof(cameras.refreshCameraMode) == "function" then
		pcall(cameras.refreshCameraMode, cameras)
	end
end

local function cycle(direction: number)
	if not state.watching then
		return
	end
	--[[ Not while a screen owns the mouse. The results card comes up over a wipe
	     and its buttons are clicked with the same button this cycles on. ]]
	if FreeCursor.isHeld() then
		return
	end
	step(candidates(), direction)
	redraw()
end

--[[
	Whether there is anything left to play, asked every frame.

	On the frame loop rather than on the state attribute, and that is not
	laziness. The two facts this needs — the survivor state and whether the body
	is still alive — are written by different systems and arrive in whichever
	order they arrive. Hung off the attribute alone, a state that flips to Dead
	one frame before the Humanoid does would test a living body, refuse, and never
	be asked again; the player would sit looking at their own corpse for the rest
	of the round with no way to say otherwise.

	Two property reads and a FindFirstChild, on a loop that is already running.
]]
local function refreshWatching()
	if not WATCHING_STATES[Attributes.get(player, PA.State, STATE.Spectating)] then
		--[[ A body again, so whatever this player was late for is over: Classic
		     and Campaign drop a mid-round joiner in at a breather, and a death
		     later in the same round has to read as one (SPECTATING, the rescue
		     hint), not as the late card with FIND ANOTHER SERVER under it.
		     So does a Versus survivor slot filled mid-match, where
		     VersusService gives the body before RoundInProgress arrives. ]]
		if state.late then
			state.late = false
			state.lateWave = 0
			state.dropIn = false
			if leaveButton then
				leaveButton.Visible = false
			end
		end
		setWatching(false)
		return
	end
	--[[
		AND ONLY WITH NOTHING LEFT TO PLAY.

		In Versus a player whose survivor died comes back as an infected body, and
		their survivor state stays in this set while they do — so the state alone
		would hand somebody driving a Boomer a camera bolted to the other team. A
		living Humanoid means there is a game to play, whatever the survivor state
		says about it.

		Mode-agnostic on purpose: it asks about the body rather than about Versus,
		so it stays right for anything else that ever puts a player back in one
		without making them a survivor again.
	]]
	local own = ownHumanoid()
	setWatching(own == nil or own.Health <= 0)
end

-- What RivalsController says about a player who is out of EVERY MAN FOR THEMSELVES.
local function askRivals(question: string): boolean
	local rivals = if Rivals.isOn() then Registry.find("RivalsController") else nil
	return rivals ~= nil and typeof(rivals[question]) == "function" and rivals[question](rivals) == true
end

local function update()
	if state.cinematic then
		return
	end
	local fallen = RivalsKit.isWaiting(player) or askRivals("isFalling")
	local covered = askRivals("isOutCardUp")
	if fallen ~= state.fallen or covered ~= state.covered then
		state.fallen, state.covered = fallen, covered
		state.target = nil
		if state.watching then
			step(candidates(), 1)
			gui.Enabled = not fallen and not covered
			claimTop()
			place()
			redraw()
		end
	end
	refreshWatching()
	if not state.watching then
		return
	end
	-- The results come up over a body that is gone already, and the card shone through their first lines.
	local menu = Registry.find("MainMenuController")
	gui.Enabled = not state.fallen and not state.covered and not (menu ~= nil and menu:isOpen())

	--[[ Their name is on the card in the colour, and with the number, they had when
	     it was drawn, and both can change under it: this player can pick the other
	     PLAYER COLORS while they watch, and the server can give the one being
	     watched another colour. ]]
	if state.target and not state.late and os.clock() >= state.nameAt then
		state.nameAt = os.clock() + NAME_EVERY
		redraw()
	end

	--[[ The person being watched can leave, die, or be swallowed by a respawn.
	     Re-picking is one list walk on a frame where the target became invalid,
	     and nothing at all on every other frame. ]]
	local humanoid = subjectOf(state.target)
	if not humanoid or WATCHING_STATES[Attributes.get(state.target, PA.State, STATE.Spectating)] then
		--[[ With nobody to watch this branch is every frame, and a list, a sort
		     and a redraw at frame rate buys nothing a quarter-second retry does
		     not. A target that just went invalid is still re-picked at once. ]]
		local now = os.clock()
		if state.target ~= nil or now >= state.repickAt then
			state.repickAt = now + 0.25
			step(candidates(), 1)
			humanoid = subjectOf(state.target)
			redraw()
		end
	end

	-- The death card has gone, or is back for somebody who helps: what it says is said once.
	if state.told ~= deathCardUp() then
		redraw()
	end

	--[[ The seconds on the late card, and what a dead player is waiting for, which is
	     over the moment the last of the others goes down. Nothing else on it
	     moves by itself. ]]
	if (state.late or state.shownBack ~= "") and os.clock() >= state.countAt then
		state.countAt = os.clock() + 0.25
		redraw()
	end

	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	--[[ Falls back to the player's own body rather than leaving the camera on a
	     destroyed Humanoid, which Roblox answers by putting the view at the world
	     origin — a black screen that reads as the game having crashed. ]]
	local wanted = humanoid or ownHumanoid()
	if wanted and camera.CameraSubject ~= wanted then
		camera.CameraSubject = wanted
	end

	--[[ And able to follow them. Somebody who joins in the middle of a round has
	     never had a body here, and the camera the engine starts with is Fixed: it
	     turns, but it stays where it is. The engine only frees it at a first body
	     if nobody had been watched before that, so their own body would not have
	     moved it either, and they could not have played. The escape's film is the
	     one other writer, and this has returned long before now while it runs. ]]
	if wanted and camera.CameraType ~= Enum.CameraType.Custom then
		camera.CameraType = Enum.CameraType.Custom
	end

	--[[ Re-asserted for the same reason the subject is: CameraController owns
	     these two and re-applies its own dead-player band whenever a screen hands
	     the cursor back — closing the pause menu while dead, say. Comparing first
	     means the common frame writes nothing. ]]
	if player.CameraMinZoomDistance ~= SPECTATE_ZOOM_MIN then
		player.CameraMinZoomDistance = SPECTATE_ZOOM_MIN
	end
	if player.CameraMaxZoomDistance ~= SPECTATE_ZOOM_MAX then
		player.CameraMaxZoomDistance = SPECTATE_ZOOM_MAX
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Spectate"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Hud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")

	card = Widgets.frame(layer, "Spectate", COLOR.Panel, 0.25)
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, TopStack.top("Spectate"))
	card.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	Widgets.edge(card, UITheme.Shape.Tile)

	nameLabel = Widgets.label(card, "Name", FONT.Heading, TEXT.Body, COLOR.AccentBright)
	nameLabel.Position = UDim2.fromOffset(0, 6)
	nameLabel.Size = UDim2.new(1, 0, 0, TEXT.Body + 2)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Center
	nameLabel.RichText = true

	-- The size and place of these two are sizeHint's.
	hintLabel = Widgets.label(card, "Hint", FONT.Body, TEXT.Tiny, COLOR.TextSecondary)
	hintLabel.TextXAlignment = Enum.TextXAlignment.Center

	backLabel = Widgets.label(card, "Back", FONT.Body, TEXT.Tiny, COLOR.TextPrimary)
	backLabel.TextXAlignment = Enum.TextXAlignment.Center
	backLabel.Visible = false

	--[[ Under the card and only for a late joiner. Hidden rather than absent, so
	     the ordinary spectate view — a dead survivor waiting on a defib — is
	     exactly the card it has always been, with nothing new on it. ]]
	leaveButton = Widgets.button(card, "Leave")
	leaveButton.AnchorPoint = Vector2.new(0.5, 0)
	leaveButton.Position = UDim2.new(0.5, 0, 1, LAYOUT.ElementGap)
	leaveButton.Size = UDim2.fromOffset(LEAVE_WIDTH, LEAVE_HEIGHT)
	leaveButton.BackgroundColor3 = COLOR.PanelRaised
	leaveButton.BackgroundTransparency = 0.15
	leaveButton.Visible = false
	local stroke = Widgets.edge(leaveButton, UITheme.Shape.Tile)
	leaveLabel = Widgets.label(leaveButton, "Label", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	leaveLabel.Size = UDim2.fromScale(1, 1)
	leaveLabel.TextXAlignment = Enum.TextXAlignment.Center
	leaveLabel.Text = "FIND ANOTHER SERVER"
	Widgets.outlineHover(trove, leaveButton, stroke)
	trove:connect(leaveButton.Activated, function()
		--[[ Says so immediately. A teleport takes a moment and gives no feedback
		     of its own, so without this the button reads as broken and gets
		     pressed again — which the server throttles, which makes it read as
		     more broken. ]]
		leaveLabel.Text = "LOOKING\226\128\166"
		Widgets.heard(AudioConfig.UI.MenuConfirm)
		Remotes.Event.FindAnotherServer:FireServer()
	end)
end

--[[ The hint, and the line about coming back under it, at the size this screen
     reads its small type at (UI/TouchLayout). The hint's foot is CARD_FOOT over the
     card's while there is only the one, and the other line stands one BACK_LINE
     lower. ]]
local function sizeHint()
	local size = TouchLayout.smallText(TouchLayout.now())
	for _, line in { { hintLabel, 0 }, { backLabel, BACK_LINE } } do
		local label, drop = line[1], line[2]
		label.TextSize = size
		label.Position = UDim2.fromOffset(0, CARD_HEIGHT - CARD_FOOT - size + drop)
		label.Size = UDim2.new(1, 0, 0, size + 2)
	end
end

local SpectateController = {}

function SpectateController:init()
	build()
	sizeHint()
	trove:add(TopStack.onChanged(place))
end

function SpectateController:start()
	trove:add(TouchLayout.onChanged(sizeHint))
	sizeHint()

	local input = Registry.find("InputController")
	if input then
		trove:add(input:onBegan(input.Action.Fire):connect(function()
			cycle(1)
		end))
		--[[ With a mouse, BACK is a short press and it goes on the release: the
		     same button held is what turns the camera (InputController lets it
		     through while the view is not first person), and looking round must
		     not also change who is being watched. A pad's trigger and the touch
		     button turn nothing, so theirs answers the press. ]]
		local pressedAt = 0
		trove:add(input:onBegan(input.Action.Aim):connect(function()
			if input:getScheme() == input.Scheme.Desktop then
				pressedAt = os.clock()
			else
				cycle(-1)
			end
		end))
		trove:add(input:onEnded(input.Action.Aim):connect(function()
			if pressedAt > 0 and os.clock() - pressedAt < BACK_TAP then
				cycle(-1)
			end
			pressedAt = 0
		end))
		--[[ The hint names buttons, so it is redrawn when the buttons change —
		     a controller picked up mid-round relabels it without a state change
		     ever happening. ]]
		if input.schemeChanged then
			trove:add(input.schemeChanged:connect(function()
				state.shownHint = ""
				redraw()
			end))
		end
	end

	--[[ The server saying why this player is watching. It arrives once, when
	     they press PLAY into a running round, and it is the difference between a
	     spectate camera that explains itself and one that looks like a failed
	     spawn. ]]
	trove:connect(Remotes.Event.RoundInProgress.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		state.late = true
		state.lateWave = tonumber(payload.wave) or 0
		state.dropIn = payload.dropIn == true
		state.shownHint = ""
		if leaveButton then
			-- Not out of a party's own server: the friends are in this one.
			leaveButton.Visible = payload.private ~= true
			leaveLabel.Text = "FIND ANOTHER SERVER"
		end
		claimTop()
		redraw()
	end)

	--[[ And the teleport not working. Put back rather than left saying LOOKING,
	     because a button stuck on its own progress text is the same dead button
	     it was pressed to escape. ]]
	trove:connect(Remotes.Event.TeleportFailed.OnClientEvent, function(payload: any)
		if not leaveButton then
			return
		end
		leaveLabel.Text = "NO SERVER FOUND \226\128\148 RETRY"
		if typeof(payload) == "table" and typeof(payload.reason) == "string" then
			hintLabel.Text = string.upper(payload.reason)
			state.shownHint = hintLabel.Text
			-- Long enough to read, before the seconds take the line back.
			state.countAt = os.clock() + 4
		end
	end)

	--[[ A round ending takes the notice down with it: whatever this player was
	     late for is over, and the next thing that happens to them is being
	     spawned into the new one. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if Attributes.get(Workspace, GA.RoundState, "") ~= Enums.RoundState.InProgress then
			state.late = false
			state.lateWave = 0
			state.dropIn = false
			if leaveButton then
				leaveButton.Visible = false
			end
			claimTop()
			if state.watching then
				redraw()
			end
		end
	end)
	-- Out of lives can arrive a frame after the death that caused it, and so can
	-- the count of them.
	for _, key in { PA.Eliminated, PA.Deaths, PA.State } do
		trove:connect(player:GetAttributeChangedSignal(key), function()
			if state.watching then
				redraw()
			end
		end)
	end
	-- Campaign's count moves on past the stage's 14, so it is heard too, a wave is
	-- over as its breather starts, and the finale starting takes back the promise
	-- of a breather, a late joiner's and a dead survivor's alike.
	for _, key in { GA.WaveIndex, GA.WavePhase, GA.CampaignWave, GA.CampaignPowered } do
		trove:connect(Workspace:GetAttributeChangedSignal(key), function()
			if state.watching then
				redraw()
			end
		end)
	end

	trove:connect(RunService.RenderStepped, update)
end

--[[ Whether the camera is on the team right now, which is exactly when FIRE
     and AIM mean next and back. TouchController asks, so the pad's two
     buttons can show the arrows the touch hint names. ]]
function SpectateController:isWatching(): boolean
	return state.watching and not state.fallen
end

--[[ Whether there is a teammate on the screen to watch. OverlayController clears
     the death look off the picture only when there is. ]]
function SpectateController:hasTarget(): boolean
	return state.watching and state.target ~= nil
end

-- Where the watch card is while it is up, in reference px, for whoever has to keep off it on a phone.
function SpectateController:getCardBox(): { left: number, right: number, bottom: number }?
	if not gui.Enabled then
		return nil
	end
	local middle = TouchLayout.now().width / 2
	return {
		left = middle - CARD_WIDTH / 2,
		right = middle + CARD_WIDTH / 2,
		bottom = card.Position.Y.Offset + card.Size.Y.Offset,
	}
end

--[[ The next frame after the cutscene lets go picks the watching state up
     again from scratch, so a dead player is put back on a teammate without
     anything here remembering who they were on before. ]]
function SpectateController:setCinematic(value: boolean)
	state.cinematic = value == true
	if state.cinematic then
		setWatching(false)
	end
end

function SpectateController:destroy()
	setWatching(false)
	trove:destroy()
end

Registry.register("SpectateController", SpectateController)

return SpectateController
