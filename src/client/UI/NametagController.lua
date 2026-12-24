--!strict
--[[
	NametagController — a teammate's service tag over their head, between waves.

	In prep and every breather each teammate carries their chip and their name —
	"47 MARCUS", the name in their survivor colour, and AFK after it while nobody
	is at their controls — with their callsign or title under it in their accent.
	Prep and fourteen breathers are about three minutes of every round, and
	nothing else in the game gives a callsign, a title or a grade an audience
	while people are standing around deciding who to stay near. When a wave lands
	the tag shrinks to the chip and the name, shows only up close, and steps back
	near the crosshair: during a wave, a word in the middle of the screen is a
	word over a Hunter.

	── WHO GETS ONE ────────────────────────────────────────────────────────────
	Exactly the players LifelineController:isTeammate says this player would go
	and get: everybody else outside Versus; in Versus only my own side, and
	nobody at all while I am playing the infected. One copy of that rule, over
	there, so a tag can never name somebody the lifeline thinks is on the other
	side. If the lifeline is not there to ask, nobody gets a tag — a missing
	answer is never read as "yes" in the one mode where "yes" is a wallhack.

	A player never sees their own tag.

	In EVERY MAN FOR THEMSELVES there is no team, and everybody has one, because a name is
	how you know who has just beaten you: the name alone, in white, at CalmRange, and only
	while the head under it is in plain sight (SIGHT_EVERY). With NAMETAGS on OFF the tag is
	held and never shown, which keeps Roblox's own name off as well.

	── WHAT IT SHOWS ───────────────────────────────────────────────────────────
	Row 1: a ServiceTag chip, Nametag.ChipHeight tall, then the DisplayName in
	FONT.Heading at TextSize.Small with a dark outline, in the colour that already
	says who somebody is on the panels, the beacons and the outline (Identity),
	and with their number in front of it when PLAYER COLORS asks for one. AFK
	goes after it, in the same colour. Row 2, in calm phases and on FULL only:
	ServiceTag.titleText, the callsign or ◆ title in its accent and in
	TextSecondary when no accent is worn, at Tiny. The chip sits on a dark plate,
	because an outline grade (WICK, CANDLE, TORCH) is an outline on nothing, and
	in the world nothing is the sky.

	The tag is laid out in reference px (Nametag.Width × Height) under one
	UIScale: the screen factor, floored so the smallest text on it — the title,
	at Tiny — never draws under Nametag.MinText real pixels. Scaling the whole
	tag rather than each text keeps the chip, the name and the title in
	proportion, and keeps the name its two pixels ahead of the title on a phone
	instead of flooring both to the same size.

	── WHEN IT SHOWS ───────────────────────────────────────────────────────────
	By Attributes.Game.WavePhase:

	  Prep, Breather, Over  the full tag to CalmRange (90 studs), fading from
	                        CalmFadeFrom (70)
	  Active                chip and name only, to ActiveRange (50), fading from
	                        ActiveFadeFrom (35); a tag drawn within ReticleRadius
	                        (64 reference px) of the crosshair is held at
	                        ReticleAlpha (35%)

	Hidden while the teammate is Incapacitated, LedgeHanging, Pinned, Dead or
	Spectating — the beacon and the outline own somebody in trouble — within
	HideWithin (4 studs), and whenever HudController:isVisible() is false (the
	menu, the results, a full-frame card). Distances are measured the way
	LifelineController measures them: from my own body while I have one, from
	the camera once I am dead or watching. AlwaysOnTop is off, so a wall hides a
	tag, and a tag never says where somebody is that you could not see anyway.

	Down altogether while a cutscene or an end-of-round card has the screen
	(setCinematic, OverlayController's cinematic switch): every tag at once, and
	none shown until it lets go, when the next tick decides as it always does.
	A tag is a BillboardGui in the world, so a cutscene lifting every screen out
	of PlayerGui never touches it, and the HUD going dark took tags down only a
	tick late and only while there was a HUD to ask. In the escape a tag is a
	name over the shot, and over a teammate's real body, hidden while a stand-in
	with no tag runs to the door.

	The crosshair test projects the TAG, not the head under it. It is the tag
	that would sit on the reticle, and the head is 2.4 studs below it — about
	150 px at ten studs — so a head on the crosshair has its tag well clear.

	The strip at the top of the screen gets the same test in every phase
	(TopStack.coversBillboard): a tag that would be drawn behind the wave clock or
	a card under it goes out over STRIP_TICKS ticks and comes back as it clears.
	A teammate up a flight of stairs had half a name sticking out from behind the
	clock, and it read as a broken clock.
	The line over the crosshair (YOU'RE ALONE, ROCHELLE IS DOWN) is up for two
	seconds and gets it too: a name across it left neither to be read.

	── ROBLOX'S OWN NAME ───────────────────────────────────────────────────────
	A tagged teammate's Humanoid.DisplayDistanceType is set to None on this
	client only, so their name is not drawn twice. Whatever it was is put back —
	Viewer, for every survivor — the moment the tag goes: NAMETAGS set to OFF,
	the player leaving or changing sides, their body being replaced, and
	destroy(). It stays None while a tag is merely hidden (out of range, down,
	the menu up): a Roblox name popping in whenever ours fades would be two
	systems arguing over one head. The server writes None only on bodies it
	builds that way — ghosts, the horde, placeholders — and none is ever tagged.

	While a cutscene or a card has the screen, every teammate's Roblox name is
	quieted the same way, NAMETAGS OFF included: a hidden tag is kept for each
	of them, so the shot carries no names at all, and OFF hands them back on the
	first tick after the cinematic lets go.

	── THE SETTING ─────────────────────────────────────────────────────────────
	NAMETAGS, in GRAPHICS (SettingsConfig): FULL, COMPACT (never the title) or
	OFF. SettingsController pushes it through setMode at start and on every
	change, so a saved OFF holds from the first prep.

	── COST ────────────────────────────────────────────────────────────────────
	One RenderStepped that returns on its first line except Nametag.TickHz (10)
	times a second. A tick asks who is a teammate, then per tag reads three
	attributes, takes one distance and makes one projection, or two during a wave.
	Every property is written only when its value changes, and opacity moves in
	FADE_STEP steps, so a teammate standing still costs no writes at all. The
	chip and the title are rebuilt only when FL_Level, FL_Callsign or FL_Accent
	changes (ServiceTag.watch), and the name only when it reads differently. No
	server work and no remotes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Identity = require(script.Parent.Identity)
local ScaleLayer = require(script.Parent.ScaleLayer)
local ServiceTag = require(script.Parent.ServiceTag)
local TopStack = require(script.Parent.TopStack)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local NAMETAG = UITheme.Nametag
local TAG = UITheme.ServiceTag
local TEXT = UITheme.TextSize
local GA = Attributes.Game
local PA = Attributes.Player
local STATE = Enums.SurvivorState

--[[ The one value of Attributes.Game.WavePhase that changes anything here.
     RoundService writes Prep, Active, Breather and Over (WaveController keeps
     the set); everything that is not a wave is calm. ]]
local PHASE_ACTIVE = "Active"

-- SettingsConfig's three NAMETAGS options.
local MODE = table.freeze({
	Full = "FULL",
	Compact = "COMPACT",
	Off = "OFF",
})

--[[ The states a teammate's tag goes away for. Each of them already has
     something louder saying so — the beacon, the outline, the panel — and a
     name floating over somebody on the floor is a name over a fight. ]]
local HIDDEN: { [string]: boolean } = table.freeze({
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
	[STATE.Pinned] = true,
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
})

local TICK = 1 / NAMETAG.TickHz
local LIFT = Vector3.new(0, NAMETAG.StudsUp, 0)
-- The UIScale's floor: the title is the smallest text, at Tiny.
local MIN_SCALE = NAMETAG.MinText / TEXT.Tiny

--[[ Row 1 is as tall as a chip with both its bars (DAYBREAK has one above and
     one below, each BarHeight and one stroke clear of the box), so no grade
     draws past the top of the tag or into the title. Row 2 is the rest. ]]
local ROW_HEIGHT = NAMETAG.ChipHeight + 2 * (TAG.BarHeight + TAG.Stroke)
local CHIP_TOP = (ROW_HEIGHT - NAMETAG.ChipHeight) / 2
local TITLE_HEIGHT = NAMETAG.Height - ROW_HEIGHT

--[[ The outline on the name and the title at full strength. Read over the
     whole 3D scene — muzzle flash, fire, a white sky — the way the turret bar
     and the lifeline captions are, and it fades with them. ]]
local TEXT_OUTLINE = 0.4
-- The plate under the chip: dark enough to put an outline grade on something.
local PLATE_REST = 0.45
local CHIP_ROUND = UITheme.Shape.Piece
--[[ Opacity moves in twentieths. Finer steps are invisible at ten ticks a
     second; this many means a teammate walking slowly through the fade band
     writes a handful of properties a second, not ten. ]]
local FADE_STEP = 0.05
-- How many ticks a tag takes to go out behind the strip under the wave clock, and to come back.
local STRIP_TICKS = 3

-- How often a rival's head is looked for, in seconds: one ray each, and only while in range.
local SIGHT_EVERY = 0.2

-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 100)
-- A capital's width in ems if TextService will not answer; Oswald runs under it.
local FALLBACK_EM = 0.62

type Entry = {
	player: Player,
	gui: BillboardGui,
	scale: UIScale,
	plate: Frame,
	chip: ServiceTag.Chip,
	name: TextLabel,
	title: TextLabel,
	-- The name's width at Small, in reference px, measured whenever it reads differently.
	nameWidth: number,
	-- The chip and the name together, as layoutRow last set them out.
	rowWidth: number,
	-- Whether there is a callsign or title to show in row 2 at all.
	hasTitle: boolean,
	trove: Trove.Trove,

	-- The body this tag is on, and what it was before we quieted its name.
	character: Model?,
	humanoid: Humanoid?,
	previous: Enum.HumanoidDisplayDistanceType?,
	head: BasePart?,

	-- A rival's: no chip and no title, and only in plain sight. When that was last looked at, and the answer.
	bare: boolean,
	lookAt: number,
	seen: boolean,

	-- How far the tag has gone out behind the strip, 0 to 1. See STRIP_TICKS.
	behind: number,

	-- What was last WRITTEN, so a tag holding still writes nothing.
	alpha: number,
	showTitle: boolean,
	scaleShown: number,
	color: Color3?,
}

local NametagController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local playerGui: Instance? = nil

local state = {
	mode = MODE.Full,
	nextTickAt = 0,
	-- A cutscene or a takeover card has the screen. See setCinematic.
	cinematic = false,
}

-- Every other player in the server; who of them is tagged is decided per tick.
local everyone: { [Player]: boolean } = {}
local entries: { [Player]: Entry } = {}

-- ── small pieces ────────────────────────────────────────────────────────────

local function readState(target: Player): string
	local value = target:GetAttribute(PA.State)
	return if typeof(value) == "string" then value else STATE.Spectating
end

local function textWidth(text: string, size: number): number
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, FONT.Heading, MEASURE_BOUND)
	end)
	if ok and typeof(bounds) == "Vector2" then
		return bounds.X
	end
	return #text * size * FALLBACK_EM
end

--[[ Asked of LifelineController, which owns the rule — see the header. No
     lifeline, or a lifeline that throws, is "no": the safe answer in Versus. ]]
local function isTeammate(other: Player): boolean
	if Rivals.isOn() then
		return true
	end
	local lifeline = Registry.find("LifelineController")
	if lifeline and typeof(lifeline.isTeammate) == "function" then
		local ok, answer = pcall(lifeline.isTeammate, lifeline, other)
		return ok and answer == true
	end
	return false
end

--[[ False while the menu, the results or a full-frame card has the screen.
     A HUD that is not there to ask is taken as visible: the tags are drawn in
     the world, under every ScreenGui, so the worst case is a tag behind a menu
     nobody can see through. ]]
local function hudVisible(): boolean
	local hud = Registry.find("HudController")
	if hud and typeof(hud.isVisible) == "function" then
		local ok, visible = pcall(hud.isVisible, hud)
		return not ok or visible ~= false
	end
	return true
end

--[[ What the name says. AFK is the panel's word for it (TeamPanel), and only
     somebody on their feet is ever AFK. ]]
local function nameOf(target: Player): string
	local name = Identity.name(target)
	return if target:GetAttribute(PA.Idle) == true then name .. " \194\183 AFK" else name
end

--[[ Where distances are measured from: my own body while I have one, the
     camera while I am dead or watching somebody else. LifelineController's
     eyePosition, for the same reason. ]]
local function eyePosition(camera: Camera): Vector3
	local mine = readState(player)
	local character = player.Character
	if character and mine ~= STATE.Dead and mine ~= STATE.Spectating then
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		if rootPart and rootPart:IsA("BasePart") then
			return rootPart.Position
		end
	end
	return camera.CFrame.Position
end

--[[ Whether a point draws within ReticleRadius of the screen's centre, where
     the crosshair is. The radius is in reference px, like the crosshair's own
     spread, so it covers the same part of the reticle on every screen. ]]
local function nearReticle(camera: Camera, at: Vector3, factor: number): boolean
	local point = camera:WorldToViewportPoint(at)
	if point.Z <= 0 then
		return false
	end
	local viewport = camera.ViewportSize
	local radius = NAMETAG.ReticleRadius * factor
	local dx = point.X - viewport.X / 2
	local dy = point.Y - viewport.Y / 2
	return dx * dx + dy * dy <= radius * radius
end

--[[ The line over the crosshair (HudController's notice) while it says something: half its
     width, its top and its foot in reference px, from the middle of the screen and its top. ]]
local function noticeLine(): (number?, number?, number?)
	local hud = Registry.find("HudController")
	if hud and typeof(hud.getNoticeRect) == "function" then
		local ok, half, top, foot = pcall(hud.getNoticeRect, hud)
		if ok then
			return half, top, foot
		end
	end
	return nil, nil, nil
end

-- Whether a tag `width` by `height` REAL pixels would be drawn across that line.
local function onNotice(
	camera: Camera,
	at: Vector3,
	width: number,
	height: number,
	factor: number,
	line: { number }
): boolean
	local point = camera:WorldToViewportPoint(at)
	if point.Z <= 0 then
		return false
	end
	local x = math.abs(point.X - camera.ViewportSize.X / 2) / factor
	local y, tall = point.Y / factor, height / 2 / factor
	return x < line[1] + width / 2 / factor and y + tall > line[2] and y - tall < line[3]
end

-- ── one tag ─────────────────────────────────────────────────────────────────

--[[ Row 1, centred as one piece: the chip, ServiceTag.Gap, the name. A name
     too long for what is left beside the chip is cut with an ellipsis rather
     than pushed off the tag. Run again whenever the chip's width can change. ]]
local function layoutRow(entry: Entry)
	local chipWidth = if entry.bare then -TAG.Gap else entry.chip.getWidth()
	local room = math.max(NAMETAG.Width - chipWidth - TAG.Gap, 0)
	local nameWidth = math.min(entry.nameWidth, room)
	local left = math.floor((NAMETAG.Width - chipWidth - TAG.Gap - nameWidth) / 2)
	entry.chip.frame.Position = UDim2.fromOffset(left, CHIP_TOP)
	entry.plate.Position = UDim2.fromOffset(left, CHIP_TOP)
	entry.plate.Size = UDim2.fromOffset(chipWidth, NAMETAG.ChipHeight)
	entry.name.Position = UDim2.fromOffset(left + chipWidth + TAG.Gap, 0)
	entry.name.Size = UDim2.fromOffset(nameWidth, ROW_HEIGHT)
	entry.rowWidth = chipWidth + TAG.Gap + nameWidth
end

-- The chip and the title, from the three attributes. The name is setName's.
local function refreshText(entry: Entry, tag: ServiceTag.Tag?)
	if not tag then
		return
	end
	entry.chip.set(tag.level)
	local text = ServiceTag.titleText(tag, TEXT.Tiny, COLOR.TextSecondary)
	entry.hasTitle = text ~= "" and not entry.bare
	if entry.title.Text ~= text then
		entry.title.Text = text
	end
	layoutRow(entry)
end

-- The name, and the row set out again around it. Asked every tick, and mostly nothing.
local function setName(entry: Entry, text: string)
	if entry.name.Text == text then
		return
	end
	entry.name.Text = text
	-- One pixel of slack, so a name that fits exactly is not cut by rounding.
	entry.nameWidth = math.ceil(textWidth(text, TEXT.Small)) + 1
	layoutRow(entry)
end

--[[ Gives a body back its Roblox name: whatever DisplayDistanceType it had
     before this tag took it. A body that has already gone needs nothing. ]]
local function release(entry: Entry)
	local humanoid = entry.humanoid
	local previous = entry.previous
	entry.humanoid = nil
	entry.previous = nil
	if humanoid and previous and humanoid.Parent then
		humanoid.DisplayDistanceType = previous
	end
end

--[[ Points a tag at its teammate's current body: the Head, or the root on a rig
     without one, and that body's Humanoid quieted. Cheap when nothing has
     changed, so every tick calls it — a body that streams in a part at a time,
     or is replaced on a respawn, is picked up within a tick. ]]
local function attach(entry: Entry)
	local character = entry.player.Character
	if character ~= entry.character then
		release(entry)
		entry.character = character
		entry.head = nil
	end
	if not character then
		if entry.gui.Adornee ~= nil then
			entry.gui.Adornee = nil
		end
		return
	end

	local humanoid = entry.humanoid
	if humanoid == nil or humanoid.Parent ~= character then
		local found = character:FindFirstChildOfClass("Humanoid")
		if found and found ~= humanoid then
			release(entry)
			entry.humanoid = found
			entry.previous = found.DisplayDistanceType
			found.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end

	local head = entry.head
	if head == nil or head.Parent ~= character then
		local found = character:FindFirstChild("Head")
		if not (found and found:IsA("BasePart")) then
			found = character:FindFirstChild("HumanoidRootPart")
		end
		local part: BasePart? = if found and found:IsA("BasePart") then found :: BasePart else nil
		entry.head = part
		entry.gui.Adornee = part
	end
end

local function build(other: Player)
	local tagTrove = Trove.new()

	local gui = Instance.new("BillboardGui")
	gui.Name = "FL_Nametag"
	-- In PlayerGui, so a respawn of OURS would otherwise take every tag with it.
	gui.ResetOnSpawn = false
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = NAMETAG.CalmRange
	gui.StudsOffsetWorldSpace = LIFT
	gui.Size = UDim2.fromOffset(NAMETAG.Width, NAMETAG.Height)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	tagTrove:add(gui)

	local root = Widgets.frame(gui, "Tag", COLOR.Background, 1)
	root.Size = UDim2.fromOffset(NAMETAG.Width, NAMETAG.Height)
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local plate = Widgets.frame(root, "Plate", COLOR.Background, PLATE_REST)
	plate.Size = UDim2.fromOffset(TAG.MinWidth, NAMETAG.ChipHeight)

	local chip = ServiceTag.chip(root, NAMETAG.ChipHeight)
	chip.frame.ZIndex = plate.ZIndex + 1
	--[[ Round on this tag, like everything else drawn over the game. The chip is the
	     main menu's too, and there it is cut square with the rest of the page, so
	     it is rounded here and not where it is made. A bar over or under it is a
	     short line clear of the corners. ]]
	Widgets.round(plate, CHIP_ROUND)
	Widgets.round(chip.frame, CHIP_ROUND)
	for _, part in { "BarAbove", "BarBelow" } do
		local bar = chip.frame:FindFirstChild(part) :: Frame
		bar.Position += UDim2.fromOffset(CHIP_ROUND, 0)
		bar.Size -= UDim2.fromOffset(CHIP_ROUND * 2, 0)
	end

	local name = Widgets.label(root, "Name", FONT.Heading, TEXT.Small, COLOR.TextPrimary)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.TextStrokeTransparency = TEXT_OUTLINE

	local title = Widgets.label(root, "Title", FONT.Heading, TEXT.Tiny, COLOR.TextSecondary)
	title.Position = UDim2.fromOffset(0, ROW_HEIGHT)
	title.Size = UDim2.fromOffset(NAMETAG.Width, TITLE_HEIGHT)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.TextStrokeTransparency = TEXT_OUTLINE
	title.RichText = true
	title.Visible = false

	local entry: Entry = {
		player = other,
		gui = gui,
		scale = scale,
		plate = plate,
		chip = chip,
		name = name,
		title = title,
		nameWidth = 0,
		rowWidth = NAMETAG.Width,
		hasTitle = false,
		trove = tagTrove,
		character = nil,
		humanoid = nil,
		previous = nil,
		head = nil,
		bare = Rivals.isOn(),
		lookAt = 0,
		seen = false,
		behind = 0,
		alpha = 0,
		showTitle = false,
		scaleShown = 0,
		color = nil,
	}
	entries[other] = entry
	plate.Visible = not entry.bare
	chip.frame.Visible = not entry.bare
	setName(entry, nameOf(other))

	tagTrove:add(ServiceTag.watch(other, function(tag: ServiceTag.Tag?)
		refreshText(entry, tag)
	end))
	--[[ A new body is taken at once rather than on the next tick, so Roblox's
	     own name does not get a tenth of a second on it. A body whose Humanoid
	     arrives after it is caught by the tick. ]]
	tagTrove:connect(other.CharacterAdded, function()
		attach(entry)
	end)
	refreshText(entry, ServiceTag.read(other))
	gui.Parent = playerGui
	attach(entry)
end

local function drop(other: Player)
	local entry = entries[other]
	if not entry then
		return
	end
	entries[other] = nil
	release(entry)
	entry.trove:destroy()
end

--[[ Writes one tag's frame: shown at `alpha`, with or without its title, at
     `scale`. Everything is compared with what was last written first. ]]
local function apply(entry: Entry, alpha: number, showTitle: boolean, scale: number)
	local stepped = math.floor(alpha / FADE_STEP + 0.5) * FADE_STEP
	if stepped <= 0 then
		if entry.gui.Enabled then
			entry.gui.Enabled = false
		end
		return
	end

	if entry.scaleShown ~= scale then
		entry.scaleShown = scale
		entry.scale.Scale = scale
		entry.gui.Size = UDim2.fromOffset(NAMETAG.Width * scale, NAMETAG.Height * scale)
	end
	if entry.showTitle ~= showTitle then
		entry.showTitle = showTitle
		entry.title.Visible = showTitle
	end
	setName(entry, nameOf(entry.player))
	local color = if entry.bare then COLOR.TextPrimary else Identity.color(entry.player)
	if entry.color ~= color then
		entry.color = color
		entry.name.TextColor3 = color
	end
	if entry.alpha ~= stepped then
		entry.alpha = stepped
		local clear = 1 - stepped
		-- The outline goes with its text: an outline left behind is a ghost of the word.
		local outline = 1 - (1 - TEXT_OUTLINE) * stepped
		entry.name.TextTransparency = clear
		entry.name.TextStrokeTransparency = outline
		entry.title.TextTransparency = clear
		entry.title.TextStrokeTransparency = outline
		entry.plate.BackgroundTransparency = 1 - (1 - PLATE_REST) * stepped
		entry.chip.fade(clear)
	end
	if not entry.gui.Enabled then
		entry.gui.Enabled = true
	end
end

--[[ Whether a rival's head is in plain sight of this player's eye. The horde does not count,
     or a name would blink as they run past it. ]]
local function inSight(entry: Entry, camera: Camera, head: BasePart): boolean
	local now = os.clock()
	if now >= entry.lookAt then
		entry.lookAt = now + SIGHT_EVERY
		local ignore: { Instance } = { entry.player.Character :: Instance }
		if player.Character then
			table.insert(ignore, player.Character)
		end
		local horde = Workspace:FindFirstChild("Infected")
		if horde then
			table.insert(ignore, horde)
		end
		entry.seen = RaycastUtil.hasLineOfSight(camera.CFrame.Position, head.Position, ignore)
	end
	return entry.seen
end

-- ── the tick ────────────────────────────────────────────────────────────────

local function step()
	--[[ Who: everybody the lifeline would go and get, unless NAMETAGS is OFF.
	     Under a cinematic, OFF too: no tag is shown then, but holding one is
	     what keeps that teammate's Roblox name off the shot (see the header). ]]
	local rivals = Rivals.isOn()
	for other in everyone do
		local wanted = (state.mode ~= MODE.Off or state.cinematic or rivals) and isTeammate(other)
		-- Made for the other kind of round: again, from nothing.
		if entries[other] and entries[other].bare ~= rivals then
			drop(other)
		end
		if wanted and not entries[other] then
			build(other)
		elseif not wanted and entries[other] then
			drop(other)
		end
	end
	if next(entries) == nil then
		return
	end

	local camera = Workspace.CurrentCamera
	local shown = not state.cinematic and camera ~= nil and hudVisible() and state.mode ~= MODE.Off
	local active = Workspace:GetAttribute(GA.WavePhase) == PHASE_ACTIVE
	local near = active and not rivals
	local range = if near then NAMETAG.ActiveRange else NAMETAG.CalmRange
	local fadeFrom = if near then NAMETAG.ActiveFadeFrom else NAMETAG.CalmFadeFrom
	local titles = not active and state.mode == MODE.Full
	local factor = ScaleLayer.getFactor()
	local scale = math.max(factor, MIN_SCALE)
	local eye = if camera then eyePosition(camera) else Vector3.zero
	local half, top, foot = nil, nil, nil
	if shown then
		half, top, foot = noticeLine()
	end
	local line = if half and top and foot then { half, top, foot } else nil

	for _, entry in entries do
		attach(entry)
		local alpha = 0
		local head = entry.head
		if shown and camera and head and not HIDDEN[readState(entry.player)] then
			local distance = (head.Position - eye).Magnitude
			if
				distance > NAMETAG.HideWithin
				and distance < range
				and (not entry.bare or inSight(entry, camera, head))
			then
				alpha = if distance <= fadeFrom then 1 else (range - distance) / (range - fadeFrom)
				local at = head.Position + LIFT
				if active and nearReticle(camera, at, factor) then
					alpha *= NAMETAG.ReticleAlpha
				end
				-- The words' own width, but for a title, which is not measured.
				local width = if titles and entry.hasTitle then NAMETAG.Width else entry.rowWidth
				local behind = TopStack.coversBillboard(camera, at, width * scale, NAMETAG.Height * scale)
					or line ~= nil
						and onNotice(camera, at, width * scale, NAMETAG.Height * scale, factor, line)
				entry.behind = math.clamp(entry.behind + (if behind then 1 else -1) / STRIP_TICKS, 0, 1)
				alpha *= 1 - entry.behind
			end
		end
		apply(entry, alpha, titles and entry.hasTitle, scale)
	end
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ FULL, COMPACT or OFF (SettingsConfig's NAMETAGS). Safe before start():
     the mode is only remembered until the first tick reads it. OFF takes every
     tag down at once and gives every head its Roblox name back — except under
     a cinematic, where every tag is already down and a name handed back now
     would land in the shot: the first tick after it lets go does it then. ]]
function NametagController:setMode(mode: string)
	if mode ~= MODE.Full and mode ~= MODE.Compact and mode ~= MODE.Off then
		return
	end
	state.mode = mode
	if mode == MODE.Off and not state.cinematic then
		for other in entries do
			drop(other)
		end
	end
end

--[[ Pushed by OverlayController's cinematic switch, for a cutscene and for the
     end-of-round cards, the same as the HUD: every tag goes at once and none is
     shown while it is up. Hidden, not dropped, so no Roblox name comes back
     over the shot (see the header). Unset, the next tick decides everything
     afresh, exactly as it would have. ]]
function NametagController:setCinematic(value: boolean)
	local wanted = value == true
	if wanted == state.cinematic then
		return
	end
	state.cinematic = wanted
	if wanted then
		for _, entry in entries do
			if entry.gui.Enabled then
				entry.gui.Enabled = false
			end
		end
	end
	state.nextTickAt = 0
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function NametagController:init()
	playerGui = player:WaitForChild("PlayerGui")
end

function NametagController:start()
	for _, other in Players:GetPlayers() do
		if other ~= player then
			everyone[other] = true
		end
	end
	trove:connect(Players.PlayerAdded, function(other: Player)
		if other ~= player then
			everyone[other] = true
		end
	end)
	trove:connect(Players.PlayerRemoving, function(other: Player)
		everyone[other] = nil
		drop(other)
	end)

	trove:connect(RunService.RenderStepped, function()
		local now = os.clock()
		if now < state.nextTickAt then
			return
		end
		state.nextTickAt = now + TICK
		step()
	end)
end

function NametagController:destroy()
	for other in entries do
		drop(other)
	end
	table.clear(everyone)
	trove:destroy()
end

Registry.register("NametagController", NametagController)

return NametagController
