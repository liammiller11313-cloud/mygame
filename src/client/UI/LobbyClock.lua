--!nonstrict
--[[
	LobbyClock — the countdown, drawn over everything the menu can open.

		LobbyClock.set(endsAt, running)      -- absolute server time, or 0 for none
		LobbyClock.follow(posterUp, voteUp)  -- one countdown on screen; see below
		LobbyClock.getRect()                 -- where the chip sits, for its neighbours

	── WHY THIS IS NOT JUST THE NUMBER IN THE MENU PANEL ───────────────────────
	The lobby now waits for somebody to choose a mode before it starts counting,
	which is the point: a player gets to read the menu, open the shop, spend
	their dollars and set a loadout before anything is on a clock.

	That creates a new way to be ambushed. The shop and the loadout screen draw
	on a HIGHER layer than the menu — deliberately, they are modals opened from
	inside it — so the panel with the countdown in it is behind them. A player
	who picks a mode, opens the shop and starts comparing shotguns has no way to
	know the round is eight seconds away until the screen fades out from under
	them.

	So the clock leaves the panel and follows them. One small chip, top centre,
	above every screen the menu can open and below the teleport fade, which has
	to be the last thing anyone sees.

	── WHAT IT DOES NOT DO ─────────────────────────────────────────────────────
	It has no opinion about the lobby. It renders a number that was handed to it
	and hides when it is handed nothing, so it cannot disagree with the panel it
	is duplicating — there is one source of truth (MainMenuController's lobby
	state) and this is a second view of it.

	It also owns no loop of its own. MainMenuController already runs exactly one
	RenderStepped for the whole menu and drives this from inside it, for the same
	reason Confetti and TitleFlicker do not connect to one either.

	── AND THE LAST THREE SECONDS ──────────────────────────────────────────────
	LAST TEN (UI/LastTen) counts the end of the clock out loud, and this chip is
	where a player browsing the shop sees it happen. From three it wears a
	hazard tape along its foot that crawls with the one under the menu's number,
	its edge turns AccentBright, and its fill flashes PanelRaised on each tick.
	It still decides none of that: LastTen hands it the second, whether this
	frame ticked, and where the tape's crawl is, so the chip and the menu change
	on the same edge and crawl in step.

	── ONE COUNTDOWN ───────────────────────────────────────────────────────────
	The menu's NOW SHOWING poster carries the countdown at its foot, and the map
	vote has a fuse that burns to whichever ends first, the vote or this clock,
	with the lobby's own number beside it. With the chip up as
	well, the root page showed the same number twice, so the chip steps aside
	wherever one of those is on screen and comes back the moment something
	covers them: a full panel (SHOP, INVENTORY, ABILITIES, CAREER, RANKS, CODES,
	SETTINGS, the PLAY panel, anything in UI/Covering), or neither the poster
	nor the vote being up while the clock is armed — the results poster, say.
	The countdown is hardly ever off screen; it is only never on it twice. The
	other half of that is theirs: while the chip is up (isShown) the poster and
	the vote put their own number away, because a panel's scrim does not hide
	what is behind it. There are two moments with neither. One is HOLD ON, which
	the menu counts as its poster: this clock is this server's, and the player
	is leaving it. The other is the few seconds over the results poster when the
	card with a round's XP stands where the chip hangs: a Classic win starts the
	clock at once, with most of a minute on it, and the card is not up for long.

	follow(posterUp, voteUp) is that rule, kept here so it is written once.
	MainMenuController calls it whenever its own visibility changes and ten
	times a second besides, because a panel opening over the menu tells nobody.
	isCovered() is the "a full panel is over the poster" half on its own, for
	anything else that has to step aside under a panel, so the list of panels
	stays written once. It works through setMasked, which only switches the
	chip's ScreenGui: the chip goes on counting while it is masked, and LAST TEN
	goes on drawing its tape, edge and flash into it, so a chip unmasked in the
	middle of the last three seconds comes back exactly as it would have been.
	isRunning still means armed, masked or not.

	── AND ON A TELEVISION ─────────────────────────────────────────────────────
	A console may lose the edge of the picture to overscan, so there the chip
	comes down to the 5% title-safe line (UI/SafeArea) instead of sitting
	TOP_MARGIN from the top, and moves again if the screen changes. getRect is
	where it is, for the nameplate that shares its row.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local Covering = require(script.Parent.Covering)
local MENU = require(script.Parent.MainMenuLayout)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local TEN = UITheme.LastTen
local TEXT = UITheme.TextSize

--[[ The menu's own urgent threshold, read from where the menu reads it rather
     than kept as a second copy, because the two are the same clock. ]]
local URGENT = MENU.COUNTDOWN_URGENT

local CHIP_WIDTH = 190
local CHIP_HEIGHT = 46
local NUMBER_WIDTH = 52
local TOP_MARGIN = 14

--[[ What covers the poster and is not in Covering.Screens: the menu entry that
     opens a full panel, and the way round the menu while it has the screen dim.
     Both are only ever over the menu, so Covering leaves them to its
     `includeMenu` (see its header). Asked by name, the way Covering asks its
     own list. ]]
local MENU_PANELS = table.freeze({ "CodesController", "TourController" })

--[[ The fill's flash on a final tick, from PanelRaised back to Panel, as a
     ramp built once: a flash written every frame of its decay is a table
     lookup rather than a new Color3. ]]
local FLASH_STEPS = 8
local FLASH_RAMP = table.freeze((function(): { Color3 }
	local ramp = {}
	for step = 0, FLASH_STEPS do
		ramp[step + 1] = COLOR.Panel:Lerp(COLOR.PanelRaised, step / FLASH_STEPS)
	end
	return ramp
end)())

local LobbyClock = {}

local gui: ScreenGui? = nil
local number: TextLabel? = nil
local caption: TextLabel? = nil
local chip: Frame? = nil
local edge: UIStroke? = nil
local tape: Frame? = nil
local tapeGradient: UIGradient? = nil

local endsAt = 0
local armed = false
local shown = -1
--[[ This player went home from the last round and has not picked again: the
     clock is the others', and it starts without them. See words. ]]
local leftOut = false
--[[ Something else on screen is showing the time (see ONE COUNTDOWN), so the
     chip's ScreenGui is off while it is armed. Only setMasked writes it
     (destroy resets it). ]]
local masked = false
-- SafeArea.changed, re-placing the chip; made in build, dropped in destroy.
local insetConnection: any = nil

--[[ LAST TEN, as last drawn, so each property is written only when it moves:
     the tape's crawl (nil while it is down), how much flash is left to decay,
     and which step of the flash ramp is on the fill. ]]
local crawlShown: number? = nil
local flashLeft = 0
local flashShown = 0

--[[ The chip's top edge, in reference px: TOP_MARGIN, or a console's
     title-safe line where that is lower. ]]
local function chipTop(): number
	return math.max(TOP_MARGIN, SafeArea.read().titleSafeY)
end

--[[ How far right of the middle it hangs: nowhere but on a phone held upright, where Roblox's own buttons reach
     over the middle and lay on the number. ]]
local BESIDE_BUTTONS = 8
local function chipShift(): number
	local camera = Workspace.CurrentCamera
	local width = if camera then camera.ViewportSize.X / ScaleLayer.getFactor() else 0
	local most = (width - CHIP_WIDTH) / 2 - TOP_MARGIN
	local need = SafeArea.read().left + BESIDE_BUTTONS - (width - CHIP_WIDTH) / 2
	return math.ceil(math.clamp(need, 0, math.max(most, 0)))
end

--[[ Built on first use rather than at boot. A player who never opens the menu —
     one dropped straight into a round in progress — never pays for this. ]]
local function build()
	if gui then
		return
	end
	local player = Players.LocalPlayer
	local parent = player:WaitForChild("PlayerGui")

	local screen = Instance.new("ScreenGui")
	screen.Name = "FL_LobbyClock"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = UITheme.DisplayOrder.LobbyClock
	screen.Enabled = false
	screen.Parent = parent

	--[[ Through ScaleLayer for the same reason every other screen is: the offsets
	     below were chosen against a 900px viewport, and a chip that is legible on
	     a monitor is four pixels tall on a phone. ]]
	local root = ScaleLayer.new(screen, "Scale")

	local frame = Widgets.frame(root, "Chip", COLOR.Panel, 0.12)
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, chipShift(), 0, chipTop())
	frame.Size = UDim2.fromOffset(CHIP_WIDTH, CHIP_HEIGHT)
	local stroke = Widgets.stroke(frame, COLOR.Border, LAYOUT.BorderThickness)

	--[[ LAST TEN's tape along the chip's foot, inside its edge. Built here,
	     hidden, so the last three seconds make nothing: they only show it. ]]
	local band = Widgets.hazardBand(frame, "Tape", TEN.ChipBand)
	band.AnchorPoint = Vector2.new(0, 1)
	band.Position = UDim2.fromScale(0, 1)
	band.Visible = false

	local big = Widgets.label(frame, "Number", FONT.Display, TEXT.Heading, COLOR.Accent)
	big.AnchorPoint = Vector2.new(0, 0.5)
	big.Position = UDim2.fromOffset(LAYOUT.PanelPadding, CHIP_HEIGHT * 0.5)
	big.Size = UDim2.fromOffset(NUMBER_WIDTH, TEXT.Heading + 4)
	big.Text = "—"

	local line = Widgets.label(frame, "Caption", FONT.Body, TEXT.Small, COLOR.TextDim)
	line.AnchorPoint = Vector2.new(1, 0.5)
	line.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, CHIP_HEIGHT * 0.5)
	line.Size = UDim2.fromOffset(CHIP_WIDTH - NUMBER_WIDTH - LAYOUT.PanelPadding * 3, TEXT.Small + 4)
	line.TextXAlignment = Enum.TextXAlignment.Right
	line.Text = "UNTIL IT STARTS"

	gui, number, caption = screen, big, line
	chip, edge, tape = frame, stroke, band
	tapeGradient = band:FindFirstChildWhichIsA("UIGradient")

	--[[ The title-safe line is a share of the screen, so it is asked again
	     whenever SafeArea says the screen moved: a resize, a new camera, or
	     the camera's first real size arriving after this was built. ]]
	insetConnection = SafeArea.changed:connect(function()
		local top, shift = chipTop(), chipShift()
		if chip and (chip.Position.Y.Offset ~= top or chip.Position.X.Offset ~= shift) then
			chip.Position = UDim2.new(0.5, shift, 0, top)
		end
	end)
end

--[[ Whether a full panel is drawn over the poster and the vote: anything in
     UI/Covering, or the menu entry it leaves out. Each asked by its own isOpen
     through the Registry, inside a pcall, so a panel that is not registered
     counts as closed rather than taking the caller down. ]]
local function covered(): boolean
	if Covering.anyOpen(false) then
		return true
	end
	for _, name in MENU_PANELS do
		local controller = Registry.find(name)
		if controller and typeof(controller.isOpen) == "function" then
			local ok, open = pcall(controller.isOpen, controller)
			if ok and open == true then
				return true
			end
		end
	end
	return false
end

-- Whether the card with a round's XP is standing where the chip hangs.
local function awardUp(): boolean
	local award = Registry.find("AwardController")
	if not award or typeof(award.isAtTop) ~= "function" then
		return false
	end
	local ok, up = pcall(award.isAtTop, award)
	return ok and up == true
end

--[[ The chip as it is outside the last three seconds: no tape, the house edge,
     the plain fill. Written only where it is not already so. ]]
local function restChip()
	if crawlShown ~= nil then
		crawlShown = nil
		if tape then
			tape.Visible = false
		end
		if tapeGradient then
			tapeGradient.Offset = Vector2.zero
		end
		if edge then
			edge.Color = COLOR.Border
		end
	end
	flashLeft = 0
	if flashShown ~= 0 then
		flashShown = 0
		if chip then
			chip.BackgroundColor3 = FLASH_RAMP[1]
		end
	end
end

--[[ LAST TEN on the chip, for this frame. `crawl` is nil outside the last three
     seconds, which puts the chip back as it was; inside them the tape is up and
     crawling in step with the menu's, the edge is lit, and `flash` — a final
     tick landing this frame — puts the fill at PanelRaised, decaying back to
     Panel over the number's own punch. A flash is a colour, not a movement, so
     Reduce Motion keeps it; LastTen has already stilled the crawl. ]]
local function drawLastTen(dt: number, flash: boolean, crawl: number?)
	if crawl == nil then
		restChip()
		return
	end
	if crawlShown == nil then
		if tape then
			tape.Visible = true
		end
		if edge then
			edge.Color = COLOR.AccentBright
		end
	end
	if crawlShown ~= crawl then
		crawlShown = crawl
		if tapeGradient then
			tapeGradient.Offset = Vector2.new(crawl, 0)
		end
	end

	if flash then
		flashLeft = TEN.PunchDecay
	elseif flashLeft > 0 then
		flashLeft = math.max(flashLeft - dt, 0)
	end
	local step = math.floor(FLASH_STEPS * flashLeft / TEN.PunchDecay + 0.5)
	if step ~= flashShown then
		flashShown = step
		if chip then
			chip.BackgroundColor3 = FLASH_RAMP[step + 1]
		end
	end
end

--[[
	What the clock is counting to, in absolute server time, and whether it is
	actually running.

	`running` is separate from a non-zero `endsAt` on purpose: a lobby short of
	players holds its clock at full and re-stamps it every tick, so the stamp is
	real but the number would sit frozen. Showing a countdown that never moves is
	worse than showing none.
]]
function LobbyClock.set(stamp: number, running: boolean)
	local wanted = running and typeof(stamp) == "number" and stamp > 0
	if not wanted then
		endsAt = 0
		armed = false
		shown = -1
		-- So the next clock armed starts on a plain chip, not the last one's end.
		restChip()
		if gui then
			gui.Enabled = false
		end
		return
	end

	build()
	endsAt = stamp
	armed = true
	if gui then
		-- Armed, but drawn only while nothing else shows the time (setMasked).
		gui.Enabled = not masked
	end
	LobbyClock.update()
end

--[[ What the clock is counting to, in words, for the chip and for the menu's
     poster. Somebody who was sent home after a round is not in the next one
     until they press PLAY or vote, nor is anybody in one against other players who
     has not picked it, and a bare countdown told them they were. ]]
function LobbyClock.words(whole: number): string
	if leftOut then
		return "PLAY TO JOIN"
	end
	return if whole >= 0 and whole <= URGENT then "STARTING" else "UNTIL IT STARTS"
end

function LobbyClock.setLeftOut(on: boolean)
	if leftOut ~= on then
		leftOut = on
		shown = -1 -- the words again, with the same number
	end
end

--[[
	Driven from the menu's own RenderStepped. Writes only when the whole number
	moves, so this allocates a string once a second rather than sixty times.

	UI/LastTen drives it, once a frame, with the second the menu's own number is
	showing, so the two views change on one edge; set() calls it bare, and then
	the chip works the second out from its own stamp. `flash` and `crawl` are
	LAST TEN's — see drawLastTen.

	Only LastTen's call touches the last three seconds. The server re-sends the
	lobby state every time its own count of seconds moves, and every one of
	those lands in set(): a bare call that put the chip back would take its tape
	down and cut its flash short a beat after every tick.
]]
function LobbyClock.update(dt: number?, second: number?, flash: boolean?, crawl: number?)
	if not armed or not number then
		return
	end
	local whole = second or math.max(math.ceil(endsAt - Workspace:GetServerTimeNow()), 0)
	if whole ~= shown then
		shown = whole
		number.Text = string.format("%d", whole)
		number.TextColor3 = if whole <= URGENT then COLOR.AccentBright else COLOR.Accent
		if caption then
			caption.Text = LobbyClock.words(whole)
		end
	end
	if second ~= nil then
		drawLastTen(dt or 0, flash == true, crawl)
	end
end

--[[ True while the clock is armed: counting down, whether or not the chip is
     drawn (isShown says that). For LAST TEN, for a test, and for anything that
     wants to know whether the player is on a clock. ]]
function LobbyClock.isRunning(): boolean
	return armed
end

--[[ True while the chip is actually on screen: armed, and not masked. ]]
function LobbyClock.isShown(): boolean
	return armed and not masked
end

--[[ What the armed clock counts to, in absolute server time; 0 while it is not
     armed. The map vote's fuse burns to whichever of its own end and this one
     comes first. ]]
function LobbyClock.getEndsAt(): number
	return if armed then endsAt else 0
end

--[[ Where the chip sits, in reference px, centred across the screen: its top
     edge, its width and its height. Asked at layout time by whatever shares its
     row (UI/MenuNameplate), so a fresh table each call. ]]
function LobbyClock.getRect(): { top: number, width: number, height: number }
	return { top = chipTop(), width = CHIP_WIDTH, height = CHIP_HEIGHT }
end

--[[ Keeps the chip off screen while `on`, without disarming it: it goes on
     counting, and LAST TEN goes on drawing into it, so unmasking shows exactly
     what it would have shown. Writes the ScreenGui only when that changes, so
     it is cheap to call on a poll. ]]
function LobbyClock.setMasked(on: boolean)
	masked = on == true
	if gui then
		local enabled = armed and not masked
		if gui.Enabled ~= enabled then
			gui.Enabled = enabled
		end
	end
end

--[[ ONE COUNTDOWN, in one place: the chip steps aside while the menu's poster
     (`posterUp`) or the map vote (`voteUp`) shows the time, and while a round's
     XP card is in its place, unless a full panel covers them; with none of them
     up it shows. See the header. ]]
function LobbyClock.follow(posterUp: boolean, voteUp: boolean)
	local aside = posterUp == true or voteUp == true or awardUp()
	LobbyClock.setMasked(aside and not covered())
end

--[[ Whether a full panel is drawn over the poster and the vote, the same
     question follow asks. For the menu's other layers that step aside under a
     panel, so none of them keeps a second list of panel names. ]]
function LobbyClock.isCovered(): boolean
	return covered()
end

function LobbyClock.destroy()
	if insetConnection then
		insetConnection:disconnect()
		insetConnection = nil
	end
	if gui then
		gui:Destroy()
	end
	gui, number, caption = nil, nil, nil
	chip, edge, tape, tapeGradient = nil, nil, nil, nil
	endsAt = 0
	armed = false
	shown = -1
	masked = false
	crawlShown = nil
	flashLeft = 0
	flashShown = 0
end

return LobbyClock
