--!nonstrict
--[[
	LobbyClock — the countdown, drawn over everything the menu can open.

		LobbyClock.set(endsAt, running)   -- absolute server time, or 0 for none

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
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local MENU = require(script.Parent.MainMenuLayout)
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

--[[ LAST TEN, as last drawn, so each property is written only when it moves:
     the tape's crawl (nil while it is down), how much flash is left to decay,
     and which step of the flash ramp is on the fill. ]]
local crawlShown: number? = nil
local flashLeft = 0
local flashShown = 0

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
	frame.Position = UDim2.new(0.5, 0, 0, TOP_MARGIN)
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

	local line = Widgets.label(frame, "Caption", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	line.AnchorPoint = Vector2.new(1, 0.5)
	line.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, CHIP_HEIGHT * 0.5)
	line.Size = UDim2.fromOffset(CHIP_WIDTH - NUMBER_WIDTH - LAYOUT.PanelPadding * 3, TEXT.Tiny + 4)
	line.TextXAlignment = Enum.TextXAlignment.Right
	line.Text = "UNTIL IT STARTS"

	gui, number, caption = screen, big, line
	chip, edge, tape = frame, stroke, band
	tapeGradient = band:FindFirstChildWhichIsA("UIGradient")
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
		gui.Enabled = true
	end
	LobbyClock.update()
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
			caption.Text = if whole <= URGENT then "STARTING" else "UNTIL IT STARTS"
		end
	end
	if second ~= nil then
		drawLastTen(dt or 0, flash == true, crawl)
	end
end

--[[ True while the chip is on screen. For a test, and for anything that wants
     to know whether the player is on a clock. ]]
function LobbyClock.isRunning(): boolean
	return armed
end

function LobbyClock.destroy()
	if gui then
		gui:Destroy()
	end
	gui, number, caption = nil, nil, nil
	chip, edge, tape, tapeGradient = nil, nil, nil, nil
	endsAt = 0
	armed = false
	shown = -1
	crawlShown = nil
	flashLeft = 0
	flashShown = 0
end

return LobbyClock
