--!nonstrict
--[[
	GeneratorController — the panel on the front of a generator, whichever of the
	five puzzles is behind it tonight.

	One screen that can draw five different things, because they are five faces
	of one activity: a machine is broken, you are standing in front of it, and
	the horde is not waiting. A panel each would be five copies of the
	suppression, the cursor, the pad focus and the round-end teardown — and five
	places for one of them to be forgotten, which is how a screen ends up
	impossible to close on a console.

	── IT KNOWS NOTHING IT WAS NOT DRAWN ───────────────────────────────────────
	Everything on this screen arrived in a payload: the wire colours, the breaker
	ratings, the bus target, the bands, the dials. It has to — the player solves
	these by LOOKING at them, so anything they can see is on their machine by the
	time they can play at all.

	What this file cannot do is decide anything. It cannot power a generator, it
	cannot power one out of turn, it cannot tell you whether the four terminals
	you pressed were the right four, and it cannot open the gate. It presses
	SUBMIT and waits, exactly like the keypad next door. A player who deleted
	this file entirely would be exactly as far from the loot room as one who kept
	it. See GeneratorConfig's header for the whole of that trade written out.

	── EVERY PUZZLE IS PRESSES ─────────────────────────────────────────────────
	No dragging, no holding, no aiming. Five layouts of buttons, and the answer
	is which ones you pressed and in what order — because a drag is a mouse, and
	a mouse is a third of this game's audience. The one timing puzzle is a single
	button, which is the one interaction every scheme is equally good at.
	(A light tower's radio has a knob to drag, and two arrows and a stick beside it
	for whoever would rather not; its generator has a cord to hold, which is one
	button too.)

	── TWO ROUTES ──────────────────────────────────────────────────────────────
	The generators' route is the one this always had: GeneratorPanel opens it,
	SubmitGenerator sends, GeneratorResult and GeneratorPowered answer and close.
	Campaign's light towers have the other: TowerPuzzleController opens a board
	the server dealt for a tower's junction box with openFor, a spec says where
	an answer goes, and panelResult hears back. Towers 4 and 5 draw one of the
	five above; tower 3 draws a sixth, the switch bank, and tower 1 a seventh,
	the wires behind its fuse (UI/FuseBoard), which only this side knows (no
	generator is ever dealt either). Neither route's answers touch the other's
	panel.

	── A TOWER'S OWN BOARDS ────────────────────────────────────────────────────
	Three more kinds are a tower's alone and draw themselves (BOARDS: UI/EchoBoard,
	UI/DialBoard, UI/CrankBoard). They have the whole of the panel under its title and
	say everything themselves, judge each try on the spot, and hand over one answer when
	they are done (`claimBoard`). Here they are opened, stepped and sent. What somebody
	has got done on one is kept while it is closed (`kept`): a tower's board is opened
	by people who then have to put it down and shoot.

	── HARDER ONES ─────────────────────────────────────────────────────────────
	A tower deals the loom, the cells and the dials by level (challenge.level, 1 to 5).
	Those say at once when a press was wrong, and what was right before it stays: the
	answer goes up as far as it got, the server says FAULT and counts it, and the board
	is drawn again with the rest of it still there (`keep`). A generator's has no level
	and is as it always was.

	── PUT DOWN AND PICKED UP ──────────────────────────────────────────────────
	What is right on one of those, and what is thrown on the switch bank, is still there
	when the same board comes up again (`shelf`), and when a phone turns with it open.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GeneratorConfig = require(Shared.Config.GeneratorConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BoardPieces = require(script.Parent.BoardPieces)
local BoardSigns = require(script.Parent.BoardSigns)
local CrankBoard = require(script.Parent.CrankBoard)
local DialBoard = require(script.Parent.DialBoard)
local EchoBoard = require(script.Parent.EchoBoard)
local FreeCursor = require(script.Parent.FreeCursor)
local FuseBoard = require(script.Parent.FuseBoard)
local GamepadFocus = require(script.Parent.GamepadFocus)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local GA = Attributes.Game
local PA = Attributes.Player

--[[ States a panel cannot survive. The same set WeaponController refuses the
     trigger on, plus being down: a player who is incapacitated has a pistol and
     a crawl, not a puzzle. ]]
local SHUT_STATES: { [string]: boolean } = {
	[Enums.SurvivorState.Incapacitated] = true,
	[Enums.SurvivorState.LedgeHanging] = true,
	[Enums.SurvivorState.Pinned] = true,
	[Enums.SurvivorState.Dead] = true,
	[Enums.SurvivorState.Spectating] = true,
}
local KIND = GeneratorConfig.Kind

-- The boards that draw themselves, and have the whole panel to do it on.
local BOARDS: { [string]: any } = {
	[KIND.Echo] = EchoBoard,
	[KIND.Dial] = DialBoard,
	[KIND.Crank] = CrankBoard,
}

local player = Players.LocalPlayer

--[[ Wide rather than tall. Four of the five layouts are two columns or a row of
     five, and a narrow panel would stack them into a scroll — which is the one
     thing a screen you read while being chased must never be. ]]
local PANEL_WIDTH = 500
local PANEL_HEIGHT = 440
-- And for a light tower's harder ones, with more beside each other.
local WIDE = 640

local INSTRUCTION_HEIGHT = 32
local FOOTER_HEIGHT = 36
-- Under the board: its bed reaches a gap past the tiles (BoardPieces.bed), and stands a gap clear of the footer.
local UNDER_BODY = LAYOUT.ElementGap + BoardPieces.Gap
local CLEAR_WIDTH = 118

--[[ How long the panel sits on ONLINE before it closes itself. Long enough to
     read, short enough that it is not standing between a player and the next
     generator. ]]
local DONE_DWELL = 0.9
--[[ The server refuses an answer from out of reach without replying (PuzzleService
     atMachine, twice the interaction range), and the panel does not stop the
     player walking. So the panel closes at that distance, and an answer that
     gets no reply at all frees the board again after PENDING_TIMEOUT. ]]
local REACH = GameConfig.Interaction.Range * 2
local PENDING_TIMEOUT = 3
-- A lit lamp the server has not taken (a claim lost, or sent from a step too far away) is said again this often.
local CLAIM_AGAIN = 1

-- STOP, in reference pixels.
local STOP_HEIGHT = 62

local GeneratorController = {}

local trove = Trove.new()
--[[ Everything the CURRENT puzzle drew. Cleaned on every open and every close,
     so a wire panel never leaves four rows behind a breaker panel. ]]
local bodyTrove = Trove.new()

local gui: ScreenGui
local panel: Frame
local title: TextLabel
local closeButton: TextButton
local instruction: TextLabel
local body: Frame
local footer: Frame
local statusLabel: TextLabel
local clearButton: TextButton
local clearLabel: TextLabel

--[[ The panel's OWN restore slot. FreeCursor's contract: these screens nest, so
     a shared one would have an inner panel hand back an outer panel's camera. ]]
local restore = {}

local state = {
	open = false,
	suppressed = false,
	--[[ The machine this panel belongs to. Sent back with the answer, so a panel
	     left open while somebody else powered the generator is refused by name
	     rather than applied to whatever is next. ]]
	target = nil :: Instance?,
	order = 0,
	kind = "",
	challenge = nil :: any,
	--[[ Whose panel is up: "generator" (open) or "tower" (openFor), and the
	     tower's spec (title, instruction, done, submit). ]]
	route = "",
	spec = nil :: any,

	--[[ What the player has pressed, in the currency the server checks: a list of
	     small whole numbers. Every one of the five answers this shape. ]]
	answer = {} :: { number },
	--[[ Which cells are lit, for the one puzzle whose presses TOGGLE rather than
	     append. Kept beside `answer` rather than derived from it because a
	     deselect has to be able to find and remove an entry. ]]
	picked = {} :: { [number]: boolean },
	--[[ The phase dials as the player has turned them. A working copy: the dealt
	     board stays in `challenge` so CLEAR has something to go back to. ]]
	dials = {} :: { number },
	--[[ The pressure gauge. `running` is what the Heartbeat step tests, so a
	     panel showing a result is not also animating a needle behind it. ]]
	stage = 1,
	needle = 0,
	sweep = 1,
	running = false,

	--[[ Absolute server-time stamp the panel will take another answer at. Never a
	     countdown: the client subtracts its own clock, so it cannot drift and
	     cannot arrive stale. Same rule as the keypad. ]]
	retryAt = 0,
	--[[ True from the moment an answer goes up until one comes back. Presses do
	     nothing while it is set, which matters on the toggle layout: without it a
	     player who deselects a cell while the reply is in flight can send a
	     second answer for a generator the first one may already have powered. ]]
	pending = false,
	pendingAt = 0,
	--[[ Where a pad's focus lands when the panel opens. Whichever button the
	     current layout considers first — without it these screens are answerable
	     only with a mouse, which on a console is the same as not answerable. ]]
	firstButton = nil :: GuiButton?,
}

-- ── helpers ─────────────────────────────────────────────────────────────────

--[[ Asked of InputController rather than of the device, because the scheme is
     what the player is DRIVING with. Same check every other panel makes. ]]
local function isTouch(): boolean
	local input = Registry.find("InputController")
	if not input or typeof(input.isTouchScheme) ~= "function" then
		return false
	end
	local ok, touch = pcall(input.isTouchScheme, input)
	return ok and touch == true
end

--[[ The needle's per-frame step, set by the gauge layout and nil for the other
     four. A plain upvalue rather than a method on the controller, so tearing the
     body down actually removes it instead of leaving a closure over four
     destroyed instances hanging off the module. ]]
local gaugeStep: ((number) -> ())? = nil

--[[ The switch bank's press by number, for the keyboard's 1 to N; nil on every
     other layout. An upvalue for the same reason as gaugeStep. ]]
local switchKey: ((number) -> ())? = nil

--[[ A light tower's fuse while its board is up (UI/FuseBoard), when it last said
     its lamp is lit, and the server's good news while the lamp is still coming
     on. Upvalues for the same reason. ]]
local fuse: any = nil
local claimedAt = -math.huge
local held: any = nil

--[[ One of BOARDS while it is up. How far somebody got on the last one, by its deal's
     stamp, and how often the server has refused what it says is done. ]]
local board: any = nil
local kept = { stamp = nil :: any, progress = {} :: any }
local refusals = 0
-- What stays of a leveled board's answer when it is drawn again.
local keep: { number }? = nil
--[[ And of a leveled board or a switch bank that was closed half done: which deal that was, for
     which box, and its answer so far. ]]
local shelf = { target = nil :: Instance?, deal = "", answer = {} :: { number } }

-- The keyboard's digits, both rows, as switch numbers.
local SWITCH_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
	[Enum.KeyCode.Nine] = 9,
	[Enum.KeyCode.KeypadOne] = 1,
	[Enum.KeyCode.KeypadTwo] = 2,
	[Enum.KeyCode.KeypadThree] = 3,
	[Enum.KeyCode.KeypadFour] = 4,
	[Enum.KeyCode.KeypadFive] = 5,
	[Enum.KeyCode.KeypadSix] = 6,
	[Enum.KeyCode.KeypadSeven] = 7,
	[Enum.KeyCode.KeypadEight] = 8,
	[Enum.KeyCode.KeypadNine] = 9,
}

--[[
	How tall the puzzle area is, in reference pixels.

	Computed from the constants rather than read off AbsoluteSize, because the
	layouts are built in the same frame the panel is resized and enabled — and on
	that frame AbsoluteSize is still whatever it was before, or zero. A wire loom
	whose four rows were divided out of zero is a wire loom nobody can press.
]]
--[[
	The chrome this panel wears above and below its puzzle, and the smallest body
	worth drawing one into.

	Written as a sum rather than as a round number because it is the FLOOR the
	clamp below is allowed to shrink to, and a floor picked by eye is a floor
	that can be set under the height of the panel's own furniture — at which
	point `bodyHeight` goes negative and the wire loom is divided out of a
	negative number.
]]
local PANEL_CHROME = PANEL.HeaderHeight
	+ INSTRUCTION_HEIGHT
	+ LAYOUT.ElementGap
	+ UNDER_BODY
	+ FOOTER_HEIGHT
	+ LAYOUT.PanelPadding
-- And what one of BOARDS leaves of it: the title, a gap for its bed on either side, and the panel's own edge.
local BOARD_CHROME = PANEL.HeaderHeight + BoardPieces.Gap * 2 + LAYOUT.PanelPadding
-- Round a panel that needs all the height a phone has.
local TIGHT_MARGIN = 12
local PANEL_MIN_BODY = 200
local PANEL_MIN_WIDTH = 320

--[[ What a leveled board says large over its tiles when a try was wrong, in place of the line
     that is there; and `calm` puts that back, at the next press. ]]
local WRONG_SAID: { [string]: string } = {
	[KIND.WireMatch] = "WRONG WIRE. TRY AGAIN",
	[KIND.VoltageMatch] = "WRONG SUM. SWAP ONE",
}
--[[ And what it says to begin with: a tower is read by somebody who has never seen it, so
     five words in large type, and not the technician's line a generator has. ]]
local PLAIN_SAID: { [string]: string } = {
	[KIND.WireMatch] = "PRESS THE MATCHING WIRE",
	[KIND.VoltageMatch] = "PICK %d THAT ADD UP",
	[KIND.PhaseAlign] = "PRESS A DIAL. THE NEXT TURNS TOO",
}
--[[ Whether the board that is up is one of those three as a tower deals them. By its kind as
     well: whatever else a tower sends with a level in it is none of this. ]]
local function leveled(): boolean
	return state.challenge ~= nil and state.challenge.level ~= nil and PLAIN_SAID[state.kind] ~= nil
end
local function sayLarge(text: string, color: Color3)
	instruction.Text = text
	local room = panel.Size.X.Offset - LAYOUT.PanelPadding * 2
	instruction.TextSize = TouchLayout.fitText(text, instruction.Font, room, TEXT.Large, TEXT.Small)
	instruction.TextColor3 = color
end
local function calm()
	if state.kind == "TowerSwitches" then
		-- The order itself: what the whole board is about, so not in a technician's small print.
		sayLarge(state.spec and state.spec.instruction or "", COLOR.TextPrimary)
	elseif leveled() then
		sayLarge(
			string.format(PLAIN_SAID[state.kind], tonumber(state.challenge.pick) or 0),
			COLOR.TextPrimary
		)
	end
end

--[[
	The size this panel can actually have, given the screen it is on.

	It never asked before. Every other modal in this folder clamps itself to the
	viewport, and this one and the vault keypad were the two that did not — they
	set a fixed 500x440 and went off the top and the bottom of anything shorter.

	Which is not a hypothetical screen. Reference pixels are real pixels over the
	scale factor, the factor floors at 0.75, and a phone held sideways is about
	390 real pixels tall — 520 reference — against a panel asking for 496 with
	the touch row added, plus margins. This is a panel a player opens WHILE
	PLAYING, on the platform least able to spare the pixels.
]]
local function panelSize(): (number, number)
	local wantWidth = PANEL_WIDTH
	local wantHeight = PANEL_HEIGHT + (if isTouch() then PANEL.RowHeightTouch else 0)
	if state.kind == "TowerFuse" then
		wantWidth, wantHeight = FuseBoard.Width, FuseBoard.Height
	end
	local own = BOARDS[state.kind]
	if own then
		wantWidth, wantHeight = own.Width, own.Height
	elseif leveled() then
		-- Five dials beside each other, or cells four across.
		local dials, cells = state.challenge.dials or {}, state.challenge.cells or {}
		wantWidth = if #dials > 4 or #cells % 4 == 0 and #cells > 0 then WIDE else PANEL_WIDTH
	elseif state.kind == "TowerSwitches" and #(state.challenge.colours or {}) > 4 then
		wantWidth = WIDE -- or a color's name is no larger than print
	end

	local camera = Workspace.CurrentCamera
	local factor = ScaleLayer.getFactor()
	local viewport = if camera and factor > 0 then camera.ViewportSize / factor else nil
	local tight = own or leveled()
	local room = (if tight then TIGHT_MARGIN else LAYOUT.ScreenMargin) * 2

	local width =
		math.min(wantWidth, math.max((if viewport then viewport.X else wantWidth) - room, PANEL_MIN_WIDTH))
	local height = math.min(
		wantHeight,
		math.max((if viewport then viewport.Y else wantHeight) - room, PANEL_CHROME + PANEL_MIN_BODY)
	)
	return width, height
end

--[[ How much taller the footer is for a thumb. CLEAR is the only way to take a switch of a
     light tower's bank back, and at its height everywhere else it is 27 pixels of a phone. ]]
local function tallerFooter(): number
	return if state.kind == "TowerSwitches" and isTouch() then BoardSigns.Button - FOOTER_HEIGHT else 0
end

local function bodyHeight(): number
	--[[ Off the CLAMPED height, so the rows a puzzle lays out and the panel they
	     are laid out in cannot disagree about how much room there is. Reading
	     AbsoluteSize instead is what the comment above warns against: the layout
	     is built in the same frame the panel is resized, and on that frame
	     AbsoluteSize is still whatever it was before, or zero. ]]
	local _, height = panelSize()
	return height - (if BOARDS[state.kind] then BOARD_CHROME else PANEL_CHROME + tallerFooter())
end

-- And how wide, for the same reason and the same way.
local function bodyWidth(): number
	return (panelSize()) - LAYOUT.PanelPadding * 2
end

--[[ Whether the main menu is up. Same three lines every panel in this folder
     carries, and for the same reason: a panel opened OVER the menu must not
     hand the round back when it closes. ]]
local function menuIsOpen(): boolean
	local menu = Registry.find("MainMenuController")
	if not menu or typeof(menu.isOpen) ~= "function" then
		return false
	end
	local ok, open = pcall(menu.isOpen, menu)
	return ok and open == true
end

--[[ Whether the escape cutscene has the screen, asked as the pause menu asks
     it. A panel the server deals while one plays (an interact pressed just
     before it started, answered a round trip into the flight) is not opened:
     it would draw over the shot, or sit open where nobody can see it once the
     cutscene lifts its screen, holding the cursor and a gamepad's focus. The
     server holds nothing for a panel it dealt, so pressing interact again
     afterwards deals it again. ]]
local function cutsceneRunning(): boolean
	local cutscene = Registry.find("CutsceneController")
	if not cutscene or typeof(cutscene.isRunning) ~= "function" then
		return false
	end
	local ok, running = pcall(cutscene.isRunning, cutscene)
	return ok and running == true
end

--[[ Whether a board the server has just dealt may come up: none is, no cutscene
     has the screen, and its player is still on their feet. The answer to a press
     is a round trip old, and the watch that closes a board when its player goes
     down hears only the going down. ]]
local function mayOpen(): boolean
	return not state.open and not cutsceneRunning() and not SHUT_STATES[Attributes.get(player, PA.State, "")]
end

local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

--[[
	Everything the world takes back while this panel is up.

	The same five calls every other modal in this folder makes, in the same
	order. This one used to make ONE — to a method that does not exist — and
	`callController` is deliberately silent when a name does not resolve, which
	is what let a typo sit here doing nothing at all rather than erroring on the
	first open.

	`setMuted(nil)` is not optional on the way out: setMuted REPLACES the muted
	set, so a panel that closed without clearing it would leave the trigger dead.
]]
local function setSuppressed(value: boolean)
	if state.suppressed == value then
		return
	end
	state.suppressed = value
	callController("InputController", "setMuted", nil)
	callController("InputController", "setEnabled", not value)
	callController("CrosshairController", "setVisible", not value)
	callController("PromptController", "setEnabled", not value)
	callController("TouchController", "setVisible", not value)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function setStatus(text: string, color: Color3)
	statusLabel.Text = text
	statusLabel.TextColor3 = color
end

--[[ Whether presses should do anything right now. False while a wrong answer is
     cooling off, so the panel refuses in one place rather than every handler
     carrying its own check — and so a player mashing a breaker during a fault
     does not queue up an answer that fires the instant it clears. ]]
local function accepting(): boolean
	return state.open and not state.pending and serverNow() >= state.retryAt
end

-- ── the chrome ──────────────────────────────────────────────────────────────

-- What a board is drawn on: the whole of the body, over its bed.
local function newSheet(): BoardPieces.Sheet
	local sheet = BoardPieces.sheet(body, bodyWidth(), bodyHeight())
	sheet:bed()
	return sheet
end

--[[ The one line a board can have over its tiles, in the panel's largest type: what
     everything under it has to add up or turn to. Returns where they start, and the line. ]]
local function readout(sheet: BoardPieces.Sheet, text: string): (number, TextLabel)
	local line = sheet:label(sheet.frame, "Target", FONT.Numeric, TEXT.Heading, COLOR.AccentBright)
	local high = sheet:px(TEXT.Heading + 4)
	line.Size = UDim2.new(1, 0, 0, high)
	line.Text = text
	return high + sheet:px(BoardPieces.Gap), line
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Generator"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Settings
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")
	local chrome = Widgets.panel(layer, trove, "GENERATOR", function()
		GeneratorController:close()
	end, { whole = true })
	panel = chrome.frame
	--[[ Takes the presses that miss a button. Not active, a Frame lets them
	     through to the scrim behind it, and the scrim closes the screen: a thumb
	     between two tiles would shut the board. ]]
	panel.Active = true
	title = chrome.title
	closeButton = chrome.close

	instruction = Widgets.label(panel, "Instruction", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	instruction.Position = UDim2.fromOffset(LAYOUT.PanelPadding, PANEL.HeaderHeight + 2)
	instruction.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, INSTRUCTION_HEIGHT)
	instruction.TextWrapped = true
	instruction.TextXAlignment = Enum.TextXAlignment.Center

	body = Widgets.frame(panel, "Body", COLOR.Panel, 1)
	body.Position =
		UDim2.fromOffset(LAYOUT.PanelPadding, PANEL.HeaderHeight + INSTRUCTION_HEIGHT + LAYOUT.ElementGap)
	body.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 1, -PANEL_CHROME)

	--[[ CLEAR on the left and the status line filling the rest. CLEAR exists on
	     every layout because four of the five are sequences: a player who
	     realises on the third press that they started wrong should be able to
	     start again rather than having to finish a wrong answer to be told it was
	     wrong. ]]
	footer = Widgets.frame(panel, "Footer", COLOR.Panel, 1)
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, LAYOUT.PanelPadding, 1, -LAYOUT.PanelPadding)
	footer.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, FOOTER_HEIGHT)

	local clear = BoardPieces.on(footer):key(trove, "Clear", 0, 0, CLEAR_WIDTH, FOOTER_HEIGHT, SHAPE.Row)
	clearButton, clearLabel = clear.button, clear.label
	clearLabel.Text = "CLEAR"
	clearLabel.TextSize = TEXT.Small
	trove:connect(clearButton.Activated, function()
		GeneratorController:reset()
	end)

	statusLabel = Widgets.label(footer, "Status", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	statusLabel.Position = UDim2.fromOffset(CLEAR_WIDTH + LAYOUT.ElementGap, 0)
	statusLabel.Size = UDim2.new(1, -(CLEAR_WIDTH + LAYOUT.ElementGap), 1, 0)
	statusLabel.TextXAlignment = Enum.TextXAlignment.Right
	statusLabel.TextTruncate = Enum.TextTruncate.AtEnd
end

-- ── sending an answer ───────────────────────────────────────────────────────

local function submit()
	if #state.answer < 1 or not state.target or state.pending then
		return
	end
	state.pending = true
	state.pendingAt = os.clock()
	setStatus("CHECKING\226\128\166", COLOR.TextSecondary)
	--[[ A tower's board goes where its spec says (TowerPuzzleAct), the same
	     copy and the same wait for an answer: PENDING_TIMEOUT frees the board
	     if none comes. ]]
	if state.route == "tower" then
		local spec = state.spec
		if spec and typeof(spec.submit) == "function" then
			spec.submit(table.clone(state.answer))
		end
		return
	end
	Remotes.Event.SubmitGenerator:FireServer({
		generator = state.target,
		--[[ A copy. The table goes onto a wire and then the player keeps pressing
		     — sending the live one would be sending whatever it became by the
		     time it serialised. ]]
		answer = table.clone(state.answer),
	})
end

-- ── 1. the wire loom ────────────────────────────────────────────────────────

--[[
	Four wires down the left, four terminals down the right, and no terminal
	opposite its own wire.

	Presses go in WIRE order: the lit row is the one the panel is waiting on, and
	the terminal you press is the answer for it. Which makes the whole thing a
	sequence of four presses rather than four separate matches, and means the
	answer is a list in exactly the shape every other puzzle here produces.

	Nothing is checked locally. The panel lights the row it has moved on to and
	sends all four at once, because it does not know and must not appear to know
	whether the third one was right. The wire it lays goes wherever it was sent.
]]
-- As shares of the board across: a wire's plate and a terminal's key. And how far a cut end sticks out of either.
local WIRE_PLATE = 0.22
local WIRE_TERMINAL = 0.46
local CUT_END = 22
-- Seconds a spliced loom is looked at before the one behind it comes up.
local NEXT_LOOM = 0.45

--[[ Whose end this is: its color in a round cap and its name beside it, the two of them
     in the middle of a tile `w` by `h`. ]]
local function legend(
	sheet: BoardPieces.Sheet,
	parent: Instance,
	w: number,
	h: number,
	wire: any,
	ink: Color3
): TextLabel
	local cap = sheet:even(22)
	local gap = sheet:px(9)
	-- As wide as the longest of the names, so that the caps stand under each other.
	local words = sheet:px(46)
	local x = (w - cap - gap - words) // 2
	local y = h // 2
	sheet:disc("Dot", x + cap // 2, y, cap, wire.color:Lerp(COLOR.Background, 0.5), parent)
	sheet:disc("Dot", x + cap // 2, y, sheet:even(16), wire.color, parent)
	if wire.stripe then
		local stripe = sheet:even(5)
		sheet:box("Stripe", x, y - stripe // 2, cap, stripe, wire.stripe, nil, parent)
	end
	local name = sheet:label(parent, "Name", FONT.Heading, TEXT.Body, ink)
	name.Position = UDim2.fromOffset(x + cap + gap, 0)
	name.Size = UDim2.new(1, -(x + cap + gap), 1, 0)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Text = wire.name
	if wire.stripe then
		-- And in words, under it.
		name.Size = UDim2.new(1, -(x + cap + gap), 1, -sheet:px(14))
		local under = sheet:label(parent, "Striped", FONT.Heading, TEXT.Tiny, ink)
		under.Position = UDim2.fromOffset(x + cap + gap, y + sheet:px(3))
		under.Size = UDim2.new(1, -(x + cap + gap), 0, sheet:px(14))
		under.TextXAlignment = Enum.TextXAlignment.Left
		under.Text = "STRIPE"
	end
	return name
end

local redrawKeeping: () -> ()

local function buildWireMatch()
	local wires = state.challenge.wires or {}
	local terminals = state.challenge.terminals or {}
	--[[ A tower's may have a second loom behind the first: it is drawn once the first is
	     spliced, and its answers come after that one's. ]]
	local behind = state.challenge.behind
	local before = 0
	if behind and #state.answer >= #wires then
		before = #wires
		wires, terminals = behind.wires or {}, behind.terminals or {}
	end
	local judged = leveled()
	local count = math.min(#wires, #terminals)
	if count < 1 then
		return
	end

	local sheet = newSheet()
	local width = sheet.width
	local rows = sheet:cells(sheet.height, count)
	local plateWidth = math.round(width * WIRE_PLATE)
	local keyWidth = math.round(width * WIRE_TERMINAL)
	local cut = sheet:px(CUT_END)
	-- The tips of the cut ends: what a wire that is laid has to join.
	local left, right = plateWidth + cut, width - keyWidth - cut
	local function middle(index: number): number
		return rows[index].at + rows[index].size // 2
	end

	local plates: { Frame } = {}
	local names: { TextLabel } = {}
	local lines: { UIStroke } = {}
	local lights: { (on: boolean) -> () } = {}

	--[[ Spliced is dim, next is bright, not-yet is normal. Three states rather
	     than two, because "which row am I answering" is the only thing this
	     layout has to communicate — and with a single highlight the finished rows
	     and the future ones look identical. ]]
	local function refresh()
		for index = 1, count do
			local done = index <= #state.answer - before
			local active = index == #state.answer - before + 1
			plates[index].BackgroundColor3 = if done
				then COLOR.PanelRaised:Lerp(COLOR.Background, 0.6)
				else COLOR.PanelRaised
			names[index].TextTransparency = if done then 0.5 else 0
			lines[index].Color = if active then COLOR.AccentBright else COLOR.Border
			lights[index](active)
		end
		local said = string.format("%d / %d SPLICED", #state.answer - before, count)
		if behind then
			said = string.format("LOOM %d OF 2  \194\183  %s", if before > 0 then 2 else 1, said)
		end
		setStatus(said, COLOR.TextSecondary)
	end

	--[[ A laid wire goes across, up or down, and across. Each has an upright of its
	     own to do it in, so no two of them run into one line: one that goes down takes
	     the furthest right that the wires above it leave it, and one that goes up the
	     furthest left, which is where they cross each other least. ]]
	local taken: { [number]: boolean } = {}
	local function laneFor(from: number, to: number): number
		local wanted = if to > from then count - from + 1 else from
		local lane = wanted
		for away = 0, count - 1 do
			local nearer = if wanted - away >= 1 and not taken[wanted - away] then wanted - away else nil
			local further = if wanted + away <= count and not taken[wanted + away] then wanted + away else nil
			local free = nearer or further
			if free then
				lane = free
				break
			end
		end
		taken[lane] = true
		local bend = sheet:px(BoardPieces.Bend)
		local first, last = left + bend, right - bend
		return math.round(first + (last - first) * (lane - 1) / math.max(count - 1, 1))
	end

	--[[ What the player pressed, right or wrong: this wire to that terminal, in this
	     wire's color, and a sleeve where it meets the other end. ]]
	local function lay(wire: number, terminal: number)
		local join = right + cut // 2
		sheet:wire(
			Vector2.new(plateWidth + sheet:px(2), middle(wire)),
			Vector2.new(join, middle(terminal)),
			if wire == terminal then left else laneFor(wire, terminal),
			GeneratorConfig.wire(wires[wire]).color,
			GeneratorConfig.wire(wires[wire]).stripe
		)
		local w, h = sheet:even(14), sheet:even(22)
		local sleeve = sheet:box(
			"Sleeve",
			join - w // 2,
			middle(terminal) - h // 2,
			w,
			h,
			BoardPieces.Metal,
			SHAPE.Piece
		)
		Widgets.stroke(sleeve, COLOR.Background, sheet:px(2))
	end

	for index = 1, count do
		local row, y = rows[index], middle(index)
		--[[ The wire. Its color and its NAME, because a puzzle whose only channel
		     is hue is a puzzle a colourblind player cannot do — and this is
		     optional content in a co-op game, which is the version of
		     "inaccessible" where your team goes and does it without you. ]]
		local wire = GeneratorConfig.wire(wires[index])
		lights[index] = sheet:light(left - sheet:px(4), y, 40, COLOR.AccentBright)
		sheet:cutEnd(plateWidth, y, cut, false, wire.color, wire.stripe)
		local plate =
			sheet:box("Wire" .. index, 0, row.at, plateWidth, row.size, COLOR.PanelRaised, SHAPE.Tile)
		lines[index] = sheet:edge(plate, SHAPE.Tile)
		plates[index] = plate
		names[index] = legend(sheet, plate, plateWidth, row.size, wire, COLOR.TextPrimary)

		--[[ The terminal. A button, and the only half of the row that is
		     pressable — the wires are a legend, not a control. ]]
		local terminal = GeneratorConfig.wire(terminals[index])
		sheet:cutEnd(width - keyWidth, y, cut, true, terminal.color, terminal.stripe)
		local key = sheet:key(bodyTrove, "Terminal" .. index, width - keyWidth, row.at, keyWidth, row.size)
		key.label.Visible = false
		legend(sheet, key.face, keyWidth, row.size, terminal, terminal.color)
		if index == 1 then
			state.firstButton = key.button
		end

		bodyTrove:connect(key.button.Activated, function()
			local wire = #state.answer - before + 1
			if not accepting() or wire > count then
				return
			end
			table.insert(state.answer, index)
			calm()
			UiSound.play(AudioConfig.Generator.Press)
			lay(wire, index)
			refresh()
			if judged then
				--[[ What is right stays, whatever becomes of the board. Not a wrong one, and not the
				     very last: with that one kept there would be nothing left to press if its
				     answer never came. ]]
				local right = terminals[index] == wires[wire]
				local last = wire >= count and (behind == nil or before > 0)
				keep =
					table.move(state.answer, 1, #state.answer - (if right and not last then 0 else 1), 1, {})
				if not right then
					submit()
					return
				end
			end
			if wire >= count then
				if behind and before == 0 then
					local challenge = state.challenge
					task.delay(NEXT_LOOM, function()
						if state.open and state.challenge == challenge and #state.answer == count then
							redrawKeeping()
						end
					end)
				else
					submit()
				end
			end
		end)
	end

	-- What is kept is laid again.
	for wire = 1, #state.answer - before do
		lay(wire, state.answer[before + wire])
	end
	refresh()
end

-- ── 2. the breaker panel ────────────────────────────────────────────────────

--[[
	Five breakers in a row, and one instruction that changes.

	The simplest of the five on purpose: a pack where every puzzle demands a
	moment of standing still is a pack that gets a team killed, and this is the
	one a player can finish while backing away from a doorway.

	What stops it being free is the DIRECTION. Half the deals want the lowest
	first and half want the highest, so a player who has done it before still has
	to read the line — and one who assumes gets a fault rather than a generator.
]]
--[[ Down a tall plate with something to throw on it: where its name starts, where its
     lamp and its slot are, and under the slot the room for the turn it was thrown in.
     Across it, the slot. And how much of the slot a breaker's handle has. ]]
local BANK = table.freeze({ Name = 10, Lamp = 54, Slot = 74, Foot = 46, Across = 52, Grip = 0.4 })

type Bank = {
	button: TextButton,
	name: TextLabel,
	lamp: (on: boolean) -> (),
	mark: (text: string) -> (),
	throw: BoardPieces.Throw,
}

-- One breaker, or (`knob`) one switch of a tower's bank, `color` its light.
local function drawBank(
	sheet: BoardPieces.Sheet,
	name: string,
	column: BoardPieces.Cell,
	color: Color3,
	knob: boolean
): Bank
	local height = sheet.height
	local throw: BoardPieces.Throw
	local button = sheet:plate(bodyTrove, name, column.at, 0, column.size, height, function(down: boolean)
		throw.hold(down and accepting())
	end).button
	local x = column.size // 2
	local label = sheet:label(button, "Label", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	label.Position = UDim2.fromOffset(0, sheet:px(BANK.Name))
	label.Size = UDim2.new(1, 0, 0, sheet:px(TEXT.Large + 6))

	local across = sheet:even(BANK.Across)
	local slot = height - sheet:px(BANK.Slot) - sheet:px(BANK.Foot)
	throw = sheet:throw(
		x,
		sheet:px(BANK.Slot),
		across,
		slot,
		if knob then across - sheet:px(4) * 2 else math.round(slot * BANK.Grip),
		color,
		knob,
		button
	)
	return {
		button = button,
		name = label,
		lamp = sheet:lamp("Lamp", x, sheet:px(BANK.Lamp), 12, color, button),
		mark = sheet:badge("Mark", x, height - sheet:px(BANK.Foot) // 2, 28, button),
		throw = throw,
	}
end

local function buildBreakerOrder()
	local ratings = state.challenge.ratings or {}
	local count = #ratings
	if count < 1 then
		return
	end

	--[[
		The DIRECTION, said out loud on the instruction line.

		This is the whole puzzle. The generic line in GeneratorConfig says to
		throw them in order of rating and stops short of saying which order,
		because half the deals want each — and a direction the player cannot read
		is not a puzzle, it is a coin flip they lose half the time for no reason
		they can see.

		Refined here rather than shipped as two Presentation rows, because the
		direction is a fact about THIS deal and the presentation table is a fact
		about the puzzle.
	]]
	instruction.Text = if state.challenge.ascending == true
		then "THROW THE BREAKERS FROM LOWEST RATING TO HIGHEST"
		else "THROW THE BREAKERS FROM HIGHEST RATING TO LOWEST"

	local sheet = newSheet()
	local columns = sheet:cells(sheet.width, count)
	local banks: { Bank } = {}

	--[[ The order the player put each breaker in, under it. Without it a
	     half-finished sequence is invisible and CLEAR is the only way to be sure
	     what you have already thrown. ]]
	local function refresh()
		for index = 1, count do
			local at = table.find(state.answer, index)
			banks[index].mark(if at then tostring(at) else "")
			banks[index].lamp(at ~= nil)
		end
		setStatus(string.format("%d / %d THROWN", #state.answer, count), COLOR.TextSecondary)
	end

	for index = 1, count do
		local bank = drawBank(sheet, "Breaker" .. index, columns[index], COLOR.Accent, false)
		local button = bank.button
		bank.name.Text = string.format("%dA", ratings[index])
		banks[index] = bank
		if index == 1 then
			state.firstButton = button
		end

		bodyTrove:connect(button.Activated, function()
			if not accepting() or #state.answer >= count then
				return
			end
			--[[ Once each. A breaker you have already thrown is not a breaker you
			     can throw again, and allowing it would let a player build an
			     answer the server can only refuse. ]]
			if table.find(state.answer, index) then
				return
			end
			table.insert(state.answer, index)
			UiSound.play(AudioConfig.Generator.Press)
			bank.throw.up()
			refresh()
			if #state.answer >= count then
				submit()
			end
		end)
	end

	refresh()
end

-- ── 3. the bus voltage ──────────────────────────────────────────────────────

--[[
	Six cells, one target, pick the three that make it.

	The only puzzle here whose presses TOGGLE rather than append: a cell is in or
	out, order does not matter, and pressing a lit one takes it back out. That is
	what an addition problem wants — a player who mis-taps the fourth cell should
	be able to correct it without starting again — and it is why this layout
	keeps a `picked` set beside the answer list.
]]
--[[ A battery on a cell's key, to the left of its volts: the cap, the case, and as much
     charge in it as its volts are of the strongest one's. Returns what lights it. ]]
local function battery(
	sheet: BoardPieces.Sheet,
	key: BoardPieces.Key,
	w: number,
	h: number,
	share: number
): (on: boolean) -> ()
	local across, tall = sheet:even(34), math.min(sheet:px(66), math.round(h * 0.6))
	local cap = sheet:px(5)
	local gap = sheet:px(14)
	local words = sheet:px(48)
	local x = (w - across - gap - words) // 2
	local y = (h - tall + cap) // 2
	local nub = sheet:even(14)
	sheet:box("Cap", x + (across - nub) // 2, y - cap, nub, cap * 3, BoardPieces.MetalDark, 3, key.face)
	local case = sheet:box("Battery", x, y, across, tall, BoardPieces.Hollow, SHAPE.Row, key.face)
	local line = Widgets.stroke(case, BoardPieces.MetalDark, sheet:px(LAYOUT.BorderThickness))
	local inset = sheet:px(4)
	local charge = math.max(math.round((tall - inset * 2) * share), sheet:px(SHAPE.Row))
	local fill = sheet:box(
		"Charge",
		inset,
		tall - inset - charge,
		across - inset * 2,
		charge,
		COLOR.AccentDim,
		SHAPE.Row - 4,
		case
	)
	key.label.Position = UDim2.fromOffset(x + across + gap, 0)
	key.label.Size = UDim2.new(0, words, 1, 0)
	key.label.TextXAlignment = Enum.TextXAlignment.Left
	key.label.TextSize = TEXT.Large * sheet.unit
	return function(on: boolean)
		fill.BackgroundColor3 = if on then COLOR.AccentBright else COLOR.AccentDim
		line.Color = if on then COLOR.Accent else BoardPieces.MetalDark
	end
end

local function buildVoltageMatch()
	local cells = state.challenge.cells or {}
	local target = tonumber(state.challenge.target) or 0
	local pick = tonumber(state.challenge.pick) or 3
	local count = #cells
	if count < 1 then
		return
	end

	--[[ How many, on the line. The generic wording says "cells" and the count is
	     the one thing a player needs before they start adding — three is a
	     different problem from two. ]]
	instruction.Text = string.format("SELECT %d CELLS THAT ADD UP TO THE BUS TARGET", pick)

	local sheet = newSheet()
	local gridTop, targetLine = readout(sheet, string.format("BUS TARGET  %dV", target))
	-- Two rows of four and three of four, for a tower's bigger ones.
	local across = if count % 4 == 0 then 4 else 3
	local columns = sheet:cells(sheet.width, across)
	local rows = sheet:cells(sheet.height - gridTop, math.ceil(count / across))
	-- What a wrong try leaves (`keep`).
	for _, index in state.answer do
		state.picked[index] = true
	end
	local most = math.max(table.unpack(cells))
	local keys: { BoardPieces.Key } = {}
	local charges: { (on: boolean) -> () } = {}

	--[[ The running total beside the target, which is the whole reason this is
	     an addition puzzle rather than a search: a player two cells in can see
	     how much of the bus they have and pick the third one on purpose. ]]
	local function refresh()
		local sum = 0
		for index = 1, count do
			local on = state.picked[index] == true
			keys[index].paint(if on then COLOR.AccentBright else COLOR.Border)
			charges[index](on)
			if on then
				sum += cells[index]
			end
		end
		if leveled() then
			-- How much there is still to find, where it is looked for.
			targetLine.Text = if sum > target
				then string.format("TARGET %dV  \194\183  %dV TOO MUCH", target, sum - target)
				else string.format("TARGET %dV  \194\183  %dV TO GO", target, target - sum)
		end
		setStatus(
			string.format("%d / %d SELECTED  \226\128\148  %dV OF %dV", #state.answer, pick, sum, target),
			COLOR.TextSecondary
		)
	end

	for index = 1, count do
		local column, row = columns[(index - 1) % across + 1], rows[(index - 1) // across + 1]
		local key = sheet:key(bodyTrove, "Cell" .. index, column.at, gridTop + row.at, column.size, row.size)
		local button = key.button
		keys[index] = key
		charges[index] = battery(sheet, key, column.size, row.size, cells[index] / most)
		key.label.Text = string.format("%dV", cells[index])
		if index == 1 then
			state.firstButton = button
		end

		bodyTrove:connect(button.Activated, function()
			if not accepting() then
				return
			end
			if state.picked[index] then
				state.picked[index] = nil
				local at = table.find(state.answer, index)
				if at then
					table.remove(state.answer, at)
				end
			elseif #state.answer < pick then
				state.picked[index] = true
				table.insert(state.answer, index)
			else
				return
			end
			calm()
			UiSound.play(AudioConfig.Generator.Press)
			refresh()
			--[[ Sent the moment the third one lights, rather than behind a
			     CONFIRM. There is nothing to confirm: three cells either make the
			     target or they do not, and a button that says "are you sure"
			     about arithmetic is a button in the way. ]]
			if #state.answer >= pick then
				if leveled() then
					keep = table.move(state.answer, 1, pick - 1, 1, {})
				end
				submit()
			end
		end)
	end

	refresh()
end

-- ── 4. the pressure gauge ───────────────────────────────────────────────────

--[[
	A needle sweeping a gauge, a green band, and one button.

	Three stages with the band narrowing and the needle speeding up, which makes
	it the only puzzle in the pack that gets harder rather than longer. It is
	here because the other four are all about reading a layout, and a phone
	screen is worst at exactly that — this one works identically with a mouse, a
	thumb and a pad face button.

	The needle is animated HERE, and where it stopped is what goes up. A crafted
	client can therefore always stop it perfectly; see this file's header and
	GeneratorConfig's for why that is the correct trade rather than a hole.
]]
-- Degrees the needle travels, from where it starts down on the left, over the top, to down on the right.
local GAUGE_TURN = 270
local GAUGE_START = -GAUGE_TURN / 2
-- The dial from its rim inward, in reference pixels: the rim, the track's middle, and the track across.
local GAUGE_RIM = 4
local GAUGE_TRACK_IN = 18
local GAUGE_TRACK = 18
-- Between two of its lamps, in degrees.
local GAUGE_LAMPS = 18
local GAUGE_FACE = Color3.fromRGB(24, 23, 18)

type Gauge = {
	needle: (at: number) -> (), -- 0 to 1
	band: (low: number, high: number) -> (),
	stage: (stage: number) -> (),
}

--[[
	The gauge, on the pipe it measures, in the upper `room` of the sheet: a round dial, a
	track round it with the green band in it, and the needle. The part of the track the
	needle never reaches, at the bottom, has a lamp for every stage.

	The dial's face is one flat color, because the band's two sides are cut to a curve
	with it (BoardPieces, arc).
]]
local function drawGauge(sheet: BoardPieces.Sheet, room: number, widest: number, stages: number): Gauge
	local gap = sheet:px(BoardPieces.Gap)
	local across = (math.min(room - gap * 2, sheet.width) // 2) * 2
	local x, y = sheet.width // 2, gap + across // 2

	-- The pipe comes up from under STOP on one side and goes down behind it on the other.
	local flange, high = sheet:px(12), sheet:even(50)
	for _, side in { -1, 1 } do
		sheet:pipe(x, y, x + side * (x - sheet:px(34)), room + sheet:px(SHAPE.Tile))
		local out = across // 2 + gap
		local at = if side < 0 then x - out - flange else x + out
		sheet:box("Flange", at, y - high // 2, flange, high, BoardPieces.Metal, SHAPE.Piece)
	end

	local rim = sheet:px(GAUGE_RIM)
	local track = sheet:even(GAUGE_TRACK)
	local radius = across // 2 - sheet:px(GAUGE_TRACK_IN)
	local face = sheet:disc("Gauge", x, y, across - rim * 2, GAUGE_FACE)
	Widgets.stroke(face, BoardPieces.MetalDark, rim)
	local center = across // 2 - rim
	sheet:ring("Track", center, center, radius * 2, track, BoardPieces.Hollow, face)
	local band = sheet:arc(
		center,
		center,
		radius,
		track,
		widest * GAUGE_TURN,
		COLOR.Hazard:Lerp(COLOR.Background, 0.15),
		GAUGE_FACE,
		face
	)
	-- A place on the dial: an angle, and how far out from its middle.
	local function around(degrees: number, out: number): (number, number)
		local angle = math.rad(degrees)
		return math.round(center + math.sin(angle) * out), math.round(center - math.cos(angle) * out)
	end
	for mark = 0, 10 do
		local mx, my = around(GAUGE_START + GAUGE_TURN * mark / 10, radius - track // 2 - sheet:px(10))
		sheet:disc("Mark", mx, my, sheet:even(if mark % 5 == 0 then 7 else 4), COLOR.TextDim, face)
	end

	local lamps: { (on: boolean) -> () } = {}
	for stage = 1, stages do
		local lx, ly = around(180 + ((stages + 1) / 2 - stage) * GAUGE_LAMPS, radius)
		lamps[stage] = sheet:lamp("Stage" .. stage, lx, ly, 10, COLOR.AccentBright, face)
	end
	local label = sheet:label(face, "Stage", FONT.Heading, TEXT.Body, COLOR.TextSecondary)
	label.Position = UDim2.fromOffset(0, center + math.round(radius * 0.44))
	label.Size = UDim2.new(1, 0, 0, sheet:px(TEXT.Body + 4))

	local turn = sheet:needle(
		center,
		center,
		sheet:px(12),
		radius + track // 2 - sheet:px(2),
		sheet:even(7),
		COLOR.TextPrimary,
		face
	)
	sheet:disc("Hub", center, center, sheet:even(34), BoardPieces.MetalDark, face)
	sheet:disc("Hub", center, center, sheet:even(26), BoardPieces.Metal, face)
	sheet:disc("Hub", center, center, sheet:even(8), BoardPieces.Hollow, face)

	local function needle(at: number)
		turn(GAUGE_START + GAUGE_TURN * at)
	end
	needle(0)
	return {
		needle = needle,
		band = function(low: number, high: number)
			band(GAUGE_START + GAUGE_TURN * low, GAUGE_START + GAUGE_TURN * high)
		end,
		stage = function(now: number)
			label.Text = string.format("STAGE %d OF %d", now, stages)
			for stage, lit in lamps do
				lit(stage <= now)
			end
		end,
	}
end

local function buildPressureValve()
	local stages = state.challenge.stages or {}
	local span = tonumber(state.challenge.span) or GeneratorConfig.GaugeSpan
	if #stages < 1 then
		return
	end

	local sheet = newSheet()
	local stopHeight = sheet:px(STOP_HEIGHT)
	local widest = 0
	for _, stage in stages do
		widest = math.max(widest, stage.high - stage.low)
	end
	local gauge = drawGauge(sheet, sheet.height - stopHeight, widest / span, #stages)

	local stop = sheet:key(bodyTrove, "Stop", 0, sheet.height - stopHeight, sheet.width, stopHeight)
	stop.label.Text = "STOP"
	stop.label.TextSize = TEXT.Large * sheet.unit
	-- The wheel and the word in the middle together.
	stop.label.Position = UDim2.fromOffset(sheet:px(21), 0)
	sheet:wheel(sheet.width // 2 - sheet:px(24), sheet:px(STOP_HEIGHT - 3) // 2, 30, COLOR.Danger, stop.face)
	state.firstButton = stop.button

	--[[ Redrawn on every stage rather than tweened between them. The band moves
	     and changes width at the same instant the needle restarts, and a player
	     watching a band slide into place has been given a moment of information
	     they cannot act on. ]]
	local function paintStage()
		local stage = stages[state.stage]
		if not stage then
			return
		end
		gauge.band(stage.low / span, stage.high / span)
		gauge.stage(state.stage)
		setStatus("HOLD STEADY", COLOR.TextSecondary)
	end

	gaugeStep = function(dt: number)
		local stage = stages[state.stage]
		if not state.running or not stage then
			return
		end
		--[[ Sweeps per second across the whole span, reversing at both ends. A
		     wrap instead of a bounce would teleport the needle, and a needle that
		     teleports is a needle a player cannot time. ]]
		state.needle += state.sweep * stage.sweep * span * dt
		if state.needle >= span then
			state.needle = span
			state.sweep = -1
		elseif state.needle <= 0 then
			state.needle = 0
			state.sweep = 1
		end
		gauge.needle(state.needle / span)
	end

	bodyTrove:connect(stop.button.Activated, function()
		if not accepting() or not state.running then
			return
		end
		local stage = stages[state.stage]
		if not stage then
			return
		end
		table.insert(state.answer, math.floor(state.needle + 0.5))
		UiSound.play(AudioConfig.Generator.Press)

		if state.stage >= #stages then
			--[[ Stopped, then sent. The needle freezes on the last reading so the
			     player can see what they submitted while they wait for the
			     answer. ]]
			state.running = false
			submit()
			return
		end

		state.stage += 1
		state.needle = 0
		state.sweep = 1
		paintStage()
	end)

	paintStage()
	state.running = true
end

-- ── 5. the phase dials ──────────────────────────────────────────────────────

--[[
	Four dials, and turning one turns its right-hand neighbour as well.

	Which means the obvious approach — fix the first, then the second, then the
	third — breaks itself as it goes, and the puzzle is noticing that the
	coupling is the mechanism rather than the obstacle.

	The board is dealt BACKWARDS from solved on the server, so every one of them
	can be finished; see the module there. What goes up is the sequence of dials
	pressed, not the values reached — the server replays the presses on its own
	copy, because asking a client what it thinks the answer is and then checking
	its arithmetic against itself is not a check.
]]
-- How much of a dial's plate its window has, and the room for the lamps on either side of its knob.
local DIAL_WINDOW = 0.36
local DIAL_LAMPS = 26

type Dial = {
	plate: BoardPieces.Plate,
	number: TextLabel,
	line: UIStroke, -- round its window
	turn: (step: number, still: boolean?) -> (),
}

--[[ One dial: the number it stands at in a window, and under that its knob, in the middle
     of what is left of the plate. A plate can be a pixel wider than the next, and the
     knobs are all sized for the narrowest. ]]
local function drawDial(
	sheet: BoardPieces.Sheet,
	index: number,
	column: BoardPieces.Cell,
	narrowest: number,
	top: number,
	steps: number,
	target: number
): Dial
	local height = sheet.height - top
	local plate = sheet:plate(bodyTrove, "Dial" .. index, column.at, top, column.size, height)
	local inset = sheet:px(SHAPE.Row)
	local tall = math.round(height * DIAL_WINDOW)
	local window = sheet:box(
		"Window",
		inset,
		inset,
		column.size - inset * 2,
		tall,
		BoardPieces.Hollow,
		SHAPE.Row,
		plate.button
	)
	local room = height - tall - inset
	return {
		plate = plate,
		number = sheet:label(window, "Label", FONT.Heading, TEXT.Display, COLOR.TextPrimary),
		line = sheet:edge(window, SHAPE.Row),
		turn = sheet:knob(
			column.size // 2,
			tall + inset + room // 2,
			math.min(narrowest, room) / sheet.unit - DIAL_LAMPS * 2,
			steps,
			target,
			plate.button
		),
	}
end

--[[ Presses do as much in any order, and `modulus` of one dial do nothing at all: so a
     tower's harder board forgets them as they come together, and nobody who tries for a
     long time is ever told that he has turned too often. ]]
local function forgetRounds(index: number, modulus: number)
	local count = 0
	for _, pressed in state.answer do
		count += if pressed == index then 1 else 0
	end
	if count >= modulus then
		for at = #state.answer, 1, -1 do
			if state.answer[at] == index then
				table.remove(state.answer, at)
			end
		end
	end
end

local function buildPhaseAlign()
	local dealt = state.challenge.dials or {}
	local target = tonumber(state.challenge.target) or 0
	local modulus = tonumber(state.challenge.modulus) or 4
	local count = #dealt
	if count < 1 then
		return
	end

	local sheet = newSheet()
	local top = readout(sheet, string.format("ALIGN EVERY DIAL TO %d", target))
	local columns = sheet:cells(sheet.width, count)
	local narrowest = columns[1].size
	for _, column in columns do
		narrowest = math.min(narrowest, column.size)
	end
	local dials: { Dial } = {}

	--[[ A dial on the target is lit and outlined; everything else is plain.
	     The count under it is what tells a player whether the press they just
	     made helped, which on a coupled board is not obvious from the dials
	     alone. ]]
	local function refresh(still: boolean?)
		local right = 0
		for index = 1, count do
			local value = state.dials[index] or 0
			local on = value == target
			local dial = dials[index]
			dial.number.Text = tostring(value)
			dial.number.TextColor3 = if on then COLOR.AccentBright else COLOR.TextPrimary
			dial.line.Color = if on then COLOR.Accent else COLOR.Border
			dial.turn(value, still)
			dial.plate.paint(if on then COLOR.AccentBright else COLOR.Border)
			if on then
				right += 1
			end
		end
		setStatus(string.format("%d / %d ALIGNED", right, count), COLOR.TextSecondary)
	end

	for index = 1, count do
		local dial = drawDial(sheet, index, columns[index], narrowest, top, modulus, target)
		local button = dial.plate.button
		dials[index] = dial
		if index == 1 then
			state.firstButton = button
		end

		bodyTrove:connect(button.Activated, function()
			if not accepting() then
				return
			end
			--[[ Capped at what a submission is allowed to carry. A player who has
			     pressed twenty-four times has lost the thread rather than found a
			     long route — the worst board this puzzle deals is nine presses
			     from solved — so the panel says so and resets instead of building
			     an answer the server would refuse for a reason nobody could
			     read. ]]
			if #state.answer >= GeneratorConfig.MaxAnswer then
				-- Reset first: the redraw writes its own status line.
				GeneratorController:reset()
				setStatus("TOO MANY TURNS \226\128\148 CLEARED", COLOR.Warning)
				return
			end
			local before = table.clone(state.answer)
			table.insert(state.answer, index)
			--[[ The same rule the server replays, written once on each side
			     because it is the rule the PLAYER is learning: this dial and the
			     one to its right, wrapping, unless the row is an open one. ]]
			state.dials[index] = (state.dials[index] + 1) % modulus
			if index < count or not state.challenge.open then
				local right = (index % count) + 1
				state.dials[right] = (state.dials[right] + 1) % modulus
			end
			if leveled() then
				forgetRounds(index, modulus)
			end
			UiSound.play(AudioConfig.Generator.Press)
			refresh()

			local aligned = true
			for _, value in state.dials do
				if value ~= target then
					aligned = false
					break
				end
			end
			if aligned then
				if leveled() then
					keep = before -- if nobody answers, the last press is all there is to do again
				end
				submit()
			end
		end)
	end

	-- What is kept is turned again.
	for _, index in state.answer do
		state.dials[index] = (state.dials[index] + 1) % modulus
		if index < count or not state.challenge.open then
			local right = (index % count) + 1
			state.dials[right] = (state.dials[right] + 1) % modulus
		end
	end
	if leveled() then
		-- What the line says, between every two of them: this one turns that one.
		for index = 1, if state.challenge.open then count - 1 else count do
			local column = columns[index]
			local sign = Widgets.frame(sheet.frame, "Turns", COLOR.Panel, 1)
			-- No size of its own: a finger is given to what lies on top, and these lie over every dial (docs/LOOK.md).
			sign.Size = UDim2.fromOffset(0, 0)
			sign.ZIndex = 5
			local size = sheet:px(20)
			local x =
				math.min(column.at + column.size + sheet:px(BoardPieces.Gap) // 2, sheet.width - size // 3)
			local y = top + math.round((sheet.height - top) * DIAL_WINDOW / 2) + sheet:px(SHAPE.Row)
			sheet:disc("Under", x, y, sheet:even(26), COLOR.Background, sign)
			BoardSigns.arrow(sheet, x, y, sheet:px(15), 1, COLOR.Accent, sign)
		end
	end
	refresh(true)
end

-- ── 6. a light tower's switch bank ──────────────────────────────────────────

--[[ A switch's wire, by the colour's name as the server sends it (or its
     palette index), else the grey placeholder GeneratorConfig.wire gives. ]]
local function wireNamed(colour: any): any
	if typeof(colour) == "number" then
		return GeneratorConfig.wire(colour)
	end
	for _, wire in GeneratorConfig.Wires do
		if wire.name == colour then
			return wire
		end
	end
	return GeneratorConfig.wire(nil)
end

--[[ Whether the player is on a keyboard (InputController's Desktop scheme),
     the one scheme the switch bank draws its [n] key hints for. ]]
local function onKeyboard(): boolean
	local input = Registry.find("InputController")
	if not input or typeof(input.getScheme) ~= "function" then
		return false
	end
	local ok, scheme = pcall(input.getScheme, input)
	return ok and scheme == (if input.Scheme then input.Scheme.Desktop else "Desktop")
end

--[[
	Campaign's light tower 3: four switches in a row, thrown in the order on a
	tag nearby (Campaign/TowerPuzzles, TowerOrder).

	Never dealt to a generator: this layout is the tower's alone, keyed by the
	literal "TowerSwitches", which is not a GeneratorConfig.Kind, so Pack can
	never deal it. The bank's colours come in the payload, left to right; the
	order never does. The answer is the switches' places in the order thrown,
	the shape every layout here sends.

	Each switch is a tall plate: its NAME large (the colour is never the only
	channel), a knob in its wire's colour in a slot, and under it the place it was
	thrown in, as the breakers show theirs. A small key cap shows the key that
	throws it, on a keyboard only, in the corner, quiet, so nobody takes it
	for the order. Thrown once each; the bank sends itself at the full count,
	and a wrong order snaps them all back (panelResult redraws the board).
]]
local function buildTowerSwitches()
	local colours = state.challenge.colours or {}
	local count = #colours
	if count < 1 then
		return
	end
	local sheet = newSheet()
	local keyboard = onKeyboard()
	local columns = sheet:cells(sheet.width, count)
	local banks: { Bank } = {}

	local function refresh()
		for index = 1, count do
			local at = table.find(state.answer, index)
			banks[index].mark(if at then tostring(at) else "")
			banks[index].lamp(at ~= nil)
		end
		setStatus(string.format("%d / %d THROWN", #state.answer, count), COLOR.TextSecondary)
	end

	local function throw(index: number)
		if not accepting() or #state.answer >= count or index > count or table.find(state.answer, index) then
			return
		end
		if #state.answer == 0 then
			calm() -- after a wrong order: what that one is, over the switches again
		end
		table.insert(state.answer, index)
		UiSound.play(AudioConfig.Generator.Press)
		banks[index].throw.up()
		refresh()
		if #state.answer >= count then
			submit()
		end
	end

	for index = 1, count do
		local wire = wireNamed(colours[index])
		local bank = drawBank(sheet, "Switch" .. index, columns[index], wire.color, true)
		local button = bank.button
		banks[index] = bank
		if index == 1 then
			state.firstButton = button
		end
		bank.name.Text = wire.name
		bank.name.TextScaled = true
		local fit = Instance.new("UITextSizeConstraint")
		fit.MaxTextSize = TEXT.Large * sheet.unit
		fit.MinTextSize = TEXT.Small * sheet.unit
		fit.Parent = bank.name

		if keyboard then
			-- Level with the name, or beside the lamp where more than four leave the name no room
			-- for both; well away from the turn it was thrown in.
			local across = sheet:px(20)
			local middle = if count > 4
				then sheet:px(BANK.Lamp)
				else sheet:px(BANK.Name) + sheet:px(TEXT.Large + 6) // 2
			local cap = sheet:box(
				"Cap",
				sheet:px(SHAPE.Row),
				middle - across // 2,
				across,
				across,
				BoardPieces.Hollow,
				SHAPE.Piece,
				button
			)
			sheet:edge(cap, SHAPE.Piece)
			sheet:label(cap, "Key", FONT.Numeric, TEXT.Tiny, COLOR.TextDim).Text = tostring(index)
		end

		bodyTrove:connect(button.Activated, function()
			throw(index)
		end)
	end

	-- What is kept is up already, this once: a wrong order snaps them all back.
	for _, index in state.answer do
		banks[index].throw.up()
	end
	keep = nil
	switchKey = throw
	refresh()
end

-- ── 7. a light tower's fuse ─────────────────────────────────────────────────

--[[
	Campaign's light tower 1: the wires behind a fuse that has just been fitted,
	turned until the current gets from it to the lamp (Campaign/TowerPuzzles).

	UI/FuseBoard draws it, turns it and says when it is lit; here it is opened,
	stepped and sent. The literal "TowerFuse", as with the switch bank. Two things
	are its own. Nothing is ever cleared: a tile turned stays turned, through a
	redraw and through closing it (spec.leave hands the turns back), so CLEAR
	steps aside for the bonus. And there is no SUBMIT: the lamp is the answer.
]]
local function buildTowerFuse()
	local challenge, spec = state.challenge, state.spec or {}
	if typeof(challenge.tiles) ~= "table" or typeof(challenge.turns) ~= "table" then
		return
	end
	clearButton.Visible = false
	local width = panelSize()
	fuse = FuseBoard.new(body, clearButton.Parent :: Instance, {
		challenge = challenge,
		width = width - LAYOUT.PanelPadding * 2,
		height = bodyHeight(),
		touch = isTouch(),
		bonus = spec.bonus or "",
		fuse = spec.fuse or "",
		lamp = spec.lamp or "",
		close = closeButton,
		accepting = accepting,
	})
	bodyTrove:add(fuse)
	instruction.TextSize = TEXT.Body
	claimedAt = -math.huge
	state.firstButton = fuse:first()
	setStatus(spec.hint or "", COLOR.TextSecondary)
end

--[[ The lamp is lit, so the answer goes up, and again after CLAIM_AGAIN for as long
     as it is lit and nobody has taken it. ]]
local function claimFuse()
	if not fuse:lit() or not accepting() or os.clock() - claimedAt < CLAIM_AGAIN then
		return
	end
	claimedAt = os.clock()
	state.answer = FuseBoard.answer(state.challenge)
	submit()
	setStatus("", COLOR.TextSecondary) -- the current on its way to the lamp says CHECKING better
end

-- ── 8. a tower's own boards ─────────────────────────────────────────────────

--[[ One of BOARDS, on the whole of the panel under its title. How far somebody had got on
     this very one before is still in `kept`; another's is forgotten. ]]
local function buildBoard()
	local challenge = state.challenge
	local stamp = string.format("%s %s", state.kind, tostring(challenge.stamp))
	if kept.stamp ~= stamp then
		kept = { stamp = stamp, progress = { misses = 0 } }
	end
	instruction.Visible = false
	footer.Visible = false
	body.Position = UDim2.fromOffset(LAYOUT.PanelPadding, PANEL.HeaderHeight + BoardPieces.Gap * 2)
	body.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 1, -BOARD_CHROME)
	board = BOARDS[state.kind].new(body, {
		challenge = challenge,
		progress = kept.progress,
		width = bodyWidth(),
		height = bodyHeight(),
		touch = isTouch(),
		keyboard = onKeyboard(),
		close = closeButton,
		accepting = accepting,
	})
	bodyTrove:add(board)
	claimedAt = -math.huge
	state.firstButton = board:first()
	closeButton.NextSelectionDown = state.firstButton
end

--[[ A board of BOARDS says it is done, and its answer goes up, and again after CLAIM_AGAIN
     for as long as nobody has taken it: whoever has done it need not do it twice because
     a packet was lost. ]]
local function claimBoard()
	if not accepting() or os.clock() - claimedAt < CLAIM_AGAIN then
		return
	end
	local answer = board:answer()
	if answer then
		claimedAt = os.clock()
		state.answer = answer
		submit()
	end
end

-- ── drawing whichever one it is ─────────────────────────────────────────────

local BUILDERS = {
	[KIND.WireMatch] = buildWireMatch,
	[KIND.BreakerOrder] = buildBreakerOrder,
	[KIND.VoltageMatch] = buildVoltageMatch,
	[KIND.PressureValve] = buildPressureValve,
	[KIND.PhaseAlign] = buildPhaseAlign,
	-- The literal, not KIND.TowerSwitches: no generator is ever dealt it (see buildTowerSwitches).
	["TowerSwitches"] = buildTowerSwitches,
	["TowerFuse"] = buildTowerFuse,
	[KIND.Echo] = buildBoard,
	[KIND.Dial] = buildBoard,
	[KIND.Crank] = buildBoard,
}

-- ── what is done stays done ─────────────────────────────────────────────────

-- A deal in one line, so that the same one is known again: the server sends it afresh each time.
local function written(value: any): string
	if typeof(value) ~= "table" then
		return tostring(value)
	end
	local parts = {}
	for key, item in value do
		table.insert(parts, tostring(key) .. "=" .. written(item))
	end
	table.sort(parts)
	return "{" .. table.concat(parts, ",") .. "}"
end

-- What there is to keep of the board that is up: all of it that is not a wrong try.
local function sofar(): { number }?
	if state.route ~= "tower" or not (leveled() or state.kind == "TowerSwitches") then
		return nil
	end
	return table.clone(if state.pending then keep or {} else state.answer)
end

-- What was drawn last, and how large: drawn again at another size, it is a phone that turned.
local drawn = { challenge = nil :: any, size = nil :: UDim2? }

--[[ Back to the board as it was dealt, keeping the puzzle. Not a re-roll: the
     server still holds the same deal, and a CLEAR that changed the picture would
     look like the machine had reset itself. ]]
local function redraw()
	if drawn.challenge == state.challenge and drawn.size ~= panel.Size then
		keep = sofar() or keep
	end
	drawn.challenge, drawn.size = state.challenge, panel.Size
	bodyTrove:clean()
	--[[ Torn down BEFORE the early return below, not after it. A redraw with no
	     challenge is what a version mismatch and a closed panel both look like,
	     and leaving the previous layout's buttons alive in either case leaves a
	     screen you can still press. ]]
	for _, child in body:GetChildren() do
		child:Destroy()
	end

	gaugeStep = nil
	switchKey = nil
	fuse = nil
	held = nil
	board = nil
	--[[ Not on a tower's leveled boards: everything on one of those is right, or taken back by
	     pressing it again, or put right by turning on. ]]
	clearButton.Visible = not leveled()
	instruction.Visible = true
	footer.Visible = true
	local foot = FOOTER_HEIGHT + tallerFooter()
	footer.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, foot)
	clearButton.Size = UDim2.fromOffset(CLEAR_WIDTH, foot)
	body.Position =
		UDim2.fromOffset(LAYOUT.PanelPadding, PANEL.HeaderHeight + INSTRUCTION_HEIGHT + LAYOUT.ElementGap)
	body.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 1, -PANEL_CHROME - tallerFooter())
	closeButton.NextSelectionDown = nil
	state.firstButton = nil
	state.running = false
	state.pending = false
	table.clear(state.answer)
	table.clear(state.picked)
	table.clear(state.dials)
	state.stage = 1
	state.needle = 0
	state.sweep = 1

	if not state.challenge then
		return
	end
	if keep then
		state.answer = table.clone(keep)
	end
	--[[ Back to the generic line before a builder gets a chance to refine it.
	     Two of the five rewrite this with something specific to the deal, and
	     without the reset a CLEAR on a breaker panel would keep whatever the LAST
	     panel wrote. A tower's spec may say its own (the switch bank's, which
	     has no Presentation row). ]]
	local present = GeneratorConfig.Presentation[state.kind]
	local told = if state.spec then state.spec.instruction else nil
	instruction.Text = if typeof(told) == "string" then told elseif present then present.instruction else ""
	instruction.TextSize, instruction.TextColor3 = TEXT.Small, COLOR.TextSecondary

	for index, value in state.challenge.dials or {} do
		state.dials[index] = value
	end

	local builder = BUILDERS[state.kind]
	if builder then
		builder()
	else
		--[[ A kind this build does not draw. Said out loud on the panel rather
		     than left blank, because a blank machine reads as a bug in the map
		     and this is a version mismatch. ]]
		setStatus("UNKNOWN PANEL TYPE", COLOR.Danger)
	end

	calm()

	--[[ The body was just rebuilt, and a pad's selection was on a button in it.
	     Destroyed with it, selection went nowhere and a fault left a controller
	     player with no way to press anything. ]]
	if state.open then
		local selected = GuiService.SelectedObject
		if selected == nil or not selected:IsDescendantOf(game) then
			GamepadFocus.capture(state.firstButton or closeButton)
		end
	end
end

redrawKeeping = redraw

-- ── public ──────────────────────────────────────────────────────────────────

function GeneratorController:isOpen(): boolean
	return state.open
end

--[[ Start the current puzzle again from the board it was dealt. Bound to CLEAR
     and used by the fault path, so a wrong answer and a change of mind put the
     panel in the same place. ]]
function GeneratorController:reset()
	--[[ Not while an answer is in flight. `redraw` clears the pending flag, so a
	     CLEAR pressed between SUBMIT and the reply would unblock the panel and
	     let a second answer go up for a generator the first one may already have
	     powered. ]]
	if not state.open or state.pending then
		return
	end
	keep = nil
	redraw()
	UiSound.play(AudioConfig.UI.MenuBack)
end

--[[ Puts a dealt board up, on whichever route the caller set: the open()
     body both routes share. ]]
local function openBoard(target: Instance, order: number, kind: string, challenge: any, heading: string)
	state.target = target
	state.order = order
	state.kind = kind
	state.challenge = challenge
	state.retryAt = 0
	state.open = true
	keep = if state.route == "tower"
			and shelf.target == target
			and shelf.deal == written(challenge)
		then shelf.answer
		else nil
	refusals = 0

	--[[ Taller on a phone by one row's worth, the same allowance the keypad
	     makes. A finger is not a cursor, and five breakers across a 0.75-scaled
	     panel is where that stops being a slogan. The heading is fitted to the
	     width the panel got (Widgets.fitTitle), so GENERATOR 4 · FUEL PRESSURE
	     stops short of CLOSE instead of running into it. ]]
	local width, height = panelSize()
	panel.Size = UDim2.fromOffset(width, height)
	Widgets.fitTitle(title, heading, width)
	Widgets.thumbClose(closeButton, isTouch())
	gui.Enabled = true
	redraw()

	--[[ Unless the menu already has it, like every other panel in this folder.
	     Suppressing unconditionally means the close below hands the round back
	     even when the main menu is still up over it. ]]
	setSuppressed(not menuIsOpen())
	FreeCursor.take(restore)
	GamepadFocus.capture(state.firstButton or closeButton)
	UiSound.play(AudioConfig.Generator.Open)
end

-- Ready for another answer: the board as it was dealt, or a fuse's and a tower's own as they stand.
local function again()
	if fuse or board then
		state.pending = false
	else
		redraw()
	end
end

--[[ A board's answer, on either route: GeneratorResult's for a generator,
     panelResult's for a tower. A fault keeps the panel open on the board the
     player was working, cleared back to the dealt state, because the
     alternative — closing it — sends them back out to press interact again
     for the same puzzle. Success says so (ONLINE for a generator; a tower's
     words come from the server) and closes after DONE_DWELL. ]]
local function settle(payload: any)
	state.retryAt = tonumber(payload.retryAt) or 0
	state.pending = false

	if payload.ok == true then
		state.running = false
		--[[ Locked for the dwell: nothing is left to send, and a press or a
		     CLEAR here sent a second answer whose "already running" refusal
		     painted red over ONLINE. The close is tied to THIS panel, so a
		     new one opened inside the dwell is not shut by the old timer. ]]
		state.pending = true
		state.pendingAt = math.huge
		local said = payload.reason
		local spec = state.spec or {}
		setStatus(
			if state.route ~= "tower"
				then "ONLINE"
				elseif typeof(said) == "string" and said ~= "" then said
				else tostring(spec.done or ""),
			COLOR.HealthGood
		)
		if board then
			board:say(statusLabel.Text, "good")
		elseif fuse or leveled() or state.kind == "TowerSwitches" then
			-- Up over the board and large: nobody looks down at a footer with a lamp coming on beside it.
			sayLarge(statusLabel.Text, COLOR.AccentBright)
			statusLabel.Text = ""
		end
		UiSound.play(AudioConfig.Generator.Solved)
		local target = state.target
		task.delay(DONE_DWELL, function()
			if state.open and state.target == target then
				GeneratorController:close()
			end
		end)
		return
	end

	if board then
		--[[ It is done here and the server says it is not. Said again once, for a claim that
		     came too soon after another; after that the board starts over, or somebody
		     would stand before one that is finished and does nothing. ]]
		refusals += 1
		if refusals > 1 then
			refusals = 0
			kept.stamp = nil
			redraw()
			setStatus(tostring(payload.reason or "FAULT"), COLOR.Danger)
			UiSound.play(AudioConfig.Generator.Fault)
			return
		end
		state.pending = false
		return
	end
	again()
	setStatus(tostring(payload.reason or "FAULT"), COLOR.Danger)
	if leveled() or state.kind == "TowerSwitches" then
		sayLarge(WRONG_SAID[state.kind] or tostring(payload.reason or "FAULT"), BoardSigns.Bad)
	end
	UiSound.play(AudioConfig.Generator.Fault)
end

-- Whether a board is still showing that it is done.
local function celebrating(): boolean
	return (fuse ~= nil and fuse:striking()) or (board ~= nil and board:busy())
end

--[[ The answer to a tower's board. Good news for a fuse waits until its lamp is on, and
     for a board of BOARDS until its lamps have run: it is back while they still do. The words the
     server sent win over none, whichever of the two ways here came first. ]]
local function answered(payload: any)
	if payload.ok == true and celebrating() then
		if not held or held.reason == nil then
			held = payload
		end
		return
	end
	settle(payload)
end

--[[
	Opens a panel the server dealt.

	Only ever called from the GeneratorPanel remote — there is no way to open
	this from the client, because whether this is the next generator in the order
	is a fact only the server has. Not while the escape cutscene plays: see
	cutsceneRunning.
]]
function GeneratorController:open(payload: any)
	if typeof(payload) ~= "table" or not mayOpen() then
		return
	end
	local target = payload.generator
	if typeof(target) ~= "Instance" then
		return
	end
	local order = tonumber(payload.order) or 0
	local kind = tostring(payload.kind or "")
	local present = GeneratorConfig.Presentation[kind]
	state.route = "generator"
	state.spec = nil
	--[[ A middle dot (·, the bytes \194\183), the separator the tower boards'
	     titles use (CampaignConfig.Copy.PanelTitle), so a Campaign round on
	     Zombieville shows one style of title rather than two. ]]
	openBoard(
		target,
		order,
		kind,
		payload.challenge,
		string.format("GENERATOR %d \194\183 %s", order, if present then present.title else "PANEL")
	)
end

--[[ A board for one of Campaign's light towers (TowerPuzzleController, on
     its TowerPuzzleResult for "open" or "fit"): the junction box `target`, the
     kind and challenge the server dealt it, and a spec of title, instruction
     (optional, over the kind's own line), done (its success words when the
     server sends none) and submit(answer); a fuse's has its own words and
     leave(answer) besides (buildTowerFuse). The same refusals as open().
     Returns whether it is up. ]]
function GeneratorController:openFor(target: Instance?, kind: string, challenge: any, spec: any): boolean
	if typeof(target) ~= "Instance" or typeof(spec) ~= "table" or not mayOpen() then
		return false
	end
	state.route = "tower"
	state.spec = spec
	openBoard(target, 0, tostring(kind or ""), challenge, tostring(spec.title or "PANEL"))
	return true
end

--[[ A tower board's answer (TowerPuzzleResult, act "switches", "panel" or
     "connect"), handed on by TowerPuzzleController: acted on only by the board
     open for that box, and not once it is already saying it is done. ]]
function GeneratorController:panelResult(target: Instance?, payload: any)
	if typeof(payload) ~= "table" or not state.open or state.route ~= "tower" or state.target ~= target then
		return
	end
	if state.pending and state.pendingAt == math.huge then
		return
	end
	answered(payload)
end

--[[ What the switch bank open for `target` says over its switches, now that somebody may
     have found the tag. WRONG ORDER stays until the next switch is thrown. ]]
function GeneratorController:boardSays(target: Instance?, text: string)
	local spec = state.spec
	if not state.open or state.target ~= target or state.kind ~= "TowerSwitches" then
		return
	end
	if state.route ~= "tower" or not spec or spec.instruction == text then
		return
	end
	local waiting = instruction.Text == spec.instruction
	spec.instruction = text
	if waiting then
		calm()
	end
end

--[[ Closes the tower board open for `target`, if it is. `solved`: somebody
     solved that box's puzzle. The tag can come down ahead of the reply, so a
     board whose own answer is still in flight takes it as its success and
     says so before it closes; one already saying it closes on its own. ]]
function GeneratorController:closeFor(target: Instance?, solved: boolean?)
	if not state.open or state.route ~= "tower" or state.target ~= target then
		return
	end
	if state.pending and state.pendingAt == math.huge then
		return
	end
	if solved and state.pending then
		answered({ ok = true })
		return
	end
	self:close()
end

function GeneratorController:close()
	if not state.open then
		return
	end
	-- A fuse nobody has connected yet: how its tiles stand goes back to the box, for whoever is next.
	local spec = state.spec
	if fuse and spec and spec.leave and state.pendingAt ~= math.huge then
		spec.leave(FuseBoard.answer(state.challenge))
	end
	state.open = false
	local done = if state.pendingAt ~= math.huge then sofar() else nil
	shelf.target = if done then state.target else nil
	if done then
		shelf.deal, shelf.answer = written(state.challenge), done
	end
	state.running = false
	state.pending = false
	state.pendingAt = 0
	state.target = nil
	state.challenge = nil
	state.route = ""
	state.spec = nil
	gaugeStep = nil
	switchKey = nil
	fuse = nil
	held = nil
	board = nil
	keep = nil
	bodyTrove:clean()
	gui.Enabled = false
	GamepadFocus.release(nil)
	FreeCursor.giveBack(restore)
	setSuppressed(false)
	if menuIsOpen() then
		callController("MainMenuController", "reassertSuppression")
	end
	UiSound.play(AudioConfig.UI.MenuBack)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function GeneratorController:init()
	build()
end

function GeneratorController:start()
	--[[ The round ending closes this, the way it closes the keypad. A player
	     standing at a generator when the last survivor goes down would otherwise
	     keep a full-screen panel over the results poster, holding the cursor and
	     the input lock, and hand both back to a round that no longer exists. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if state.open and Attributes.get(Workspace, GA.RoundState, "") ~= Enums.RoundState.InProgress then
			self:close()
		end
	end)

	--[[
		Going down closes it too, and nothing used to.

		The round-state watch above catches a round ENDING under an open panel;
		it does not catch the far commoner thing, which is one player being
		grabbed, shot down or killed while the round carries on around them. A
		panel at DisplayOrder.Settings draws OVER the incapacitated card and the
		death overlay, so a survivor pulled off a generator by a Hunter kept a
		full-screen puzzle over the one screen that tells them what happened to
		them — still holding the cursor and the input lock.

		The same five states the trigger refuses on, for the same reason: they
		are the ones where the player is not standing at the machine any more.
	]]
	trove:connect(player:GetAttributeChangedSignal(PA.State), function()
		if not state.open then
			return
		end
		if SHUT_STATES[Attributes.get(player, PA.State, "")] then
			self:close()
		end
	end)

	--[[
		The server's answer to pressing interact on a machine.

		Two shapes. A refusal never opens anything — the player is standing in the
		open with a horde coming and the last thing they need is a screen telling
		them they are at the wrong generator, so it goes to the counter card where
		the vault's refusals go, and they keep running.
	]]
	trove:connect(Remotes.Event.GeneratorPanel.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		if payload.ok ~= true then
			callController("VaultController", "sayRefusal", tostring(payload.reason or ""))
			UiSound.play(AudioConfig.Generator.Fault)
			return
		end
		self:open(payload)
	end)

	--[[ And the answer to an answer (see settle). The generators' route only: a
	     tower's board hears its own through panelResult. ]]
	trove:connect(Remotes.Event.GeneratorResult.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" or not state.open or state.route ~= "generator" then
			return
		end
		settle(payload)
	end)

	--[[ Somebody else finished one. The panel closes rather than sitting on a
	     puzzle for a machine that is already running — and the closing IS the
	     notification, because a player staring at a wire panel is a player who
	     was working on exactly this. A generator's panel only: a light tower's
	     board shares no order with Zombieville's machines, and its own close
	     comes from its junction box (closeFor). ]]
	trove:connect(Remotes.Event.GeneratorPowered.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" or not state.open or state.route ~= "generator" then
			return
		end
		if payload.player ~= player and tonumber(payload.order) == state.order then
			self:close()
		end
	end)

	trove:add(WayBack.on(gui, function()
		self:close()
	end))

	--[[ The keyboard's 1 to N throw the switch bank's switches. Never input the
	     game already took, so a number typed into the chat stays in the chat;
	     the weapon slots on the same keys stay quiet, since InputController is
	     switched off while the panel is up (setSuppressed). ]]
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if not gui.Enabled then
			return -- under the list of PAUSED, which does not draw it
		end
		-- X turns a fuse's tile back, whether or not something has it already: with a tile selected it is ours.
		if fuse and input.KeyCode == Enum.KeyCode.ButtonX then
			fuse:turnFocused()
			return
		end
		--[[ A tower's own board has keys of its own. A gamepad's D-pad is its business however
		     Roblox used it, a keyboard's keys are not while somebody is typing. ]]
		if board and UserInputService:GetFocusedTextBox() == nil then
			board:key(input.KeyCode, true, SWITCH_KEYS[input.KeyCode])
			return
		end
		local index = SWITCH_KEYS[input.KeyCode]
		if processed or not index or not state.open or not switchKey then
			return
		end
		switchKey(index)
	end)

	trove:connect(UserInputService.InputEnded, function(input: InputObject)
		if board then
			board:key(input.KeyCode, false)
		end
	end)

	--[[ The needle, on the one puzzle that has one. Guarded on `running` rather
	     than on the kind, so the four layouts that never set it cost one boolean
	     test a frame and nothing else. ]]
	trove:connect(RunService.Heartbeat, function(dt: number)
		if state.running and gaugeStep then
			gaugeStep(dt)
		end
		if fuse then
			if not fuse:fits() then
				redraw() -- a screen of another size: its board is laid out in real pixels
			end
			fuse:step(dt)
			claimFuse()
		end
		if board then
			board:step(dt)
			claimBoard()
		end
		if held and not celebrating() then
			local news = held
			held = nil
			settle(news)
		end

		--[[ A phone turned sideways with a wire panel open, or a window dragged
		     narrower. Compared before assigning, so a frame where nothing moved
		     costs two math.min calls — and redrawn only on the frames it did,
		     because every row in the body was sized against the height that just
		     changed. ]]
		if state.open and state.pending and os.clock() - state.pendingAt > PENDING_TIMEOUT then
			again()
			if board then
				board:say("NO ANSWER. STAY CLOSE", "bad")
			end
			setStatus("NO RESPONSE \226\128\148 STAY AT THE MACHINE", COLOR.Danger)
		end
		if state.open and state.target then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local target = state.target
			local at = if target:IsA("Model")
				then target:GetBoundingBox().Position
				elseif target:IsA("BasePart") then target.Position
				else nil
			if root and root:IsA("BasePart") and at and (root.Position - at).Magnitude > REACH then
				self:close()
				return
			end
		end

		if state.open and panel then
			local width, height = panelSize()
			local wanted = UDim2.fromOffset(width, height)
			if panel.Size ~= wanted then
				panel.Size = wanted
				Widgets.fitTitle(title, title.Text, width)
				redraw()
			end
		end
	end)
end

function GeneratorController:destroy()
	bodyTrove:destroy()
	trove:destroy()
end

Registry.register("GeneratorController", GeneratorController)

return GeneratorController
