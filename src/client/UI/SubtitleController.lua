--!nonstrict
--[[
	SubtitleController — survivor callouts and captions, one line at a time.

	In Left 4 Dead the callouts ARE information: "reloading", "pills here",
	"Hunter!". A caption that is unreadable because a second one landed on top of
	it has failed at the only job it has, so this is a strict queue — one line on
	screen, the rest waiting, never two at once.

	The speaker's name is drawn in that survivor's identity colour, the same
	colour as their HUD panel and their outline through a wall, and so is the
	name in a line about somebody ("NICK is dead."). One colour everywhere, no
	legend needed.

	When callouts stack up (a Boomer landing on the whole team produces four at
	once) each line's dwell shortens toward MIN_DWELL rather than the queue
	playing out in slow motion for eight seconds after the moment has passed.

	── SOMEBODY IN TROUBLE DOES NOT WAIT ───────────────────────────────────────
	First come, first served put "I'm down!" behind the radio and the wave, up to
	seven seconds after he had gone down, and with five waiting it was the oldest
	that was thrown away, whatever it said. So a line has a rank, 0 for nearly all
	of them. One of URGENT_RANK goes in front of the queue and is up as soon as the
	running line has had MIN_DWELL; that one comes back afterward for the rest of
	its time, so that nothing the radio has to say is lost to it. At most
	MAX_URGENT of them wait, the newest: four people going down together is one
	thing that has happened, not four. And a queue that is too long loses the
	oldest of its lowest rank.

	── WHAT THE SPECIALS ARE HEARD TO DO ───────────────────────────────────────
	The same line also writes down the sound a special infected makes, and which
	way it is: "[HUNTER GROWLS]  LEFT". Those are not callouts and never join the
	queue. One goes up only while nobody is speaking and is gone the moment
	somebody does, so a growl can never stand in front of "I'm down!". They have
	a switch of their own, INFECTED CAPTIONS, and work with SUBTITLES off. See
	SubtitleController:cue.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Identity = require(script.Parent.Identity)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local MOTION = UITheme.Motion
local TEXT = UITheme.TextSize

-- Clear of the item slots along the bottom edge; captions must never cover the
-- one part of the HUD a player checks under pressure.
local BOTTOM_OFFSET = LAYOUT.ScreenMargin + LAYOUT.ItemSlotSize + LAYOUT.ElementGap * 3

--[[
	How wide a caption is allowed to get, and why it is not simply 720.

	The line is centred, and the bottom corners of the HUD are not: survivor
	panels sit in the left one at 214 wide and the ammo readout in the right at
	190 plus its margin. On a desktop a 720-wide line is nowhere near either of
	them. On a landscape phone it is: an iPhone 14 is a thousand reference pixels
	across, and a centred 720 would run ninety into the ammo count.

	So the cap is the room BETWEEN the columns rather than a number: whatever is
	left of the viewport once the wider of the two side panels is subtracted from
	each edge. On anything desktop-shaped that arithmetic is larger than 720 and
	nothing changes at all.

	On touch the survivor panels are not down there: they stand on the
	thumbstick (UI/TouchLayout), and on a phone the lowest of them ends where a
	caption's third line would begin. The ammo readout still is, and the line is
	centred, so the same cap holds on both sides. The thumbstick is on the left as
	well, and on a small tablet its ring reaches further in than a panel would.
]]
local LINE_WIDTH = 720
local LINE_MIN_WIDTH = 260
local LINE_HEIGHT = 52

local MIN_DWELL = 1.1
local MAX_DWELL = 6.0
local DEFAULT_DWELL = 2.6

-- Past this the queue is stale rather than backed up: the fight has moved on.
local MAX_QUEUE = 4

-- A line of this rank or more is somebody in trouble (Remotes.Subtitle), and how many of them may wait.
local URGENT_RANK = 2
local MAX_URGENT = 2

--[[ A special's sound, in seconds: how long its line stays up, how long it may
     wait for the line to come free before it is old news, and how soon the same
     sound may be written again. The last a little under the four seconds a
     Boomer, a Spitter and a Jockey leave between two of theirs: at four, every
     second one came a hair too early and was never written. ]]
local CUE_DWELL = 1.6
local CUE_STALE = 1.5
local CUE_REPEAT = 3.8
-- Studs along the ground. Nearer than this it is on top of you, and any side
-- the line named would be wrong a step later.
local CUE_NEAR = 6
local CUE_SIDES = table.freeze({ AHEAD = 0, RIGHT = 90, BEHIND = 180, LEFT = -90 })
-- How many degrees nearer the side already written counts as, so that a sound
-- halfway between two of them does not flicker while the view sways.
local CUE_HOLD = 10
-- How far each creature's colour is taken toward white: two of them are too dark
-- for type this small.
local CUE_LIGHTEN = 0.25

local SubtitleController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local gui: ScreenGui
-- The scaled content layer. See Client/UI/ScaleLayer.
local root: Frame
local line: TextLabel

-- Each line as it will be drawn, names coloured. See compose.
local queue: { { text: string, dwell: number, rank: number } } = {}

-- Who left the server last, the newest first. "Nick has dropped out." is about one of them.
local gone: { Player } = {}
local GONE_KEPT = 4

--[[ The subtitles setting. On by default: a player who never opens the options
     panel should still be told what the Boomer just did. ]]
local enabled = true

-- The same for the specials' sounds, on its own switch.
local cuesEnabled = true
-- The one sound waiting for the line: { key, position, text, side, age, stale }.
local waiting = nil :: any
-- When each sound was last written, by its AudioConfig.Infected key.
local writtenAt: { [string]: number } = {}
local clock = 0

local state = {
	cinematic = false,
	remaining = 0,
	-- How long the line that is up has been up.
	shown = 0,
	alpha = 0,
	target = 0,
	current = nil :: any,
}

local function hex(color: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

--[[ A line as it is drawn: the name in its owner's colour, the words in white. The
     name is the speaker's, or, in a line nobody speaks, that of whoever it
     starts with. A speaker who is no player (a radio, the level itself) gets the
     amber accent, which is the game's own voice.

     Done as the line is queued rather than as it is drawn: the last thing said
     about somebody can be that they have gone, and by its turn they are not here
     to be asked their colour. ]]
local function compose(speaker: string, text: string): string
	local name = ""
	if speaker ~= "" then
		local who = Identity.named(speaker)
		name = (if who then Identity.rich(who) else Identity.tint(string.upper(speaker), COLOR.Accent))
			.. "  "
	else
		local who = Identity.subject(text, gone)
		if who then
			name = Identity.rich(who)
			text = string.sub(text, #who.DisplayName + 1)
		end
	end
	return string.format('%s<font color="%s">%s</font>', name, hex(COLOR.TextPrimary), text)
end

--[[ Re-measured whenever a caption is drawn, and for the one already up when
     the screen or the input changes under it, rather than fixed at build. A
     phone rotates and a window resizes, and this costs two divisions. ]]
local function lineWidth(): number
	local camera = Workspace.CurrentCamera
	local factor = ScaleLayer.getFactor()
	if not camera or factor <= 0 then
		return LINE_WIDTH
	end
	local room = camera.ViewportSize.X / factor
	--[[ The wider of the two columns with its border, or the thumbstick, applied
	     to BOTH edges, because the line is centred and cannot be kept off one
	     side without being kept off the other. ]]
	local side = math.max(LAYOUT.SurvivorPanelWidth, LAYOUT.AmmoPanelWidth)
		+ LAYOUT.ScreenMargin
		+ LAYOUT.BorderThickness
	side = math.max(side, TouchLayout.now().stickRight + LAYOUT.ElementGap)
	return math.max(math.min(LINE_WIDTH, room - side * 2), LINE_MIN_WIDTH)
end

local function advance()
	local entry = table.remove(queue, 1)
	state.current = entry
	if not entry then
		state.target = 0
		state.remaining = 0
		return
	end

	-- A backed-up queue plays faster; the line still reads, but the batch clears
	-- before the situation that produced it is over.
	local pressure = math.min(#queue, MAX_QUEUE) / MAX_QUEUE
	state.remaining = entry.dwell - (entry.dwell - MIN_DWELL) * pressure
	state.shown = 0
	line.Text = entry.text
	-- Sized per caption; see lineWidth for why it is not a constant.
	line.Size = UDim2.fromOffset(lineWidth(), LINE_HEIGHT)
	state.target = 1
end

-- How many of the lines at the front of the queue are somebody in trouble.
local function urgentWaiting(): number
	local count = 0
	while queue[count + 1] and queue[count + 1].rank >= URGENT_RANK do
		count += 1
	end
	return count
end

--[[ Takes the running line down for somebody in trouble, once it has had MIN_DWELL. It goes
     back in the queue, behind them, for what it has left, if that is long enough to read. ]]
local function stepAside()
	local running = state.current
	if urgentWaiting() == 0 or state.shown < MIN_DWELL then
		return
	end
	if running.rank < URGENT_RANK and state.remaining >= MIN_DWELL then
		running.dwell = state.remaining
		table.insert(queue, urgentWaiting() + 1, running)
	end
	-- Taken down, not faded, for the reason a sound's words are.
	state.current = nil
	state.alpha = 0
end

--[[ Which side of where the camera is looking a sound came from, or "" on top
     of it. Yaw only, and straight up or down read off the camera's own up, as
     the damage bars do it (OverlayController's updateIndicators). ]]
local function sideOf(position: Vector3, written: string?): string
	local camera = Workspace.CurrentCamera
	if not camera then
		return ""
	end
	local view = camera.CFrame
	local look, up = view.LookVector, view.UpVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 1e-3 then
		forward = Vector3.new(up.X, 0, up.Z) * (if look.Y < 0 then 1 else -1)
	end
	local away = position - view.Position
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < CUE_NEAR or forward.Magnitude < 1e-3 then
		return ""
	end

	-- 0 is straight ahead, 90 to the right, 180 behind.
	local angle = math.deg(math.atan2(forward.X * away.Z - forward.Z * away.X, forward:Dot(away)))
	local best, least = "", math.huge
	for side, centre in CUE_SIDES do
		local off = math.abs((angle - centre + 180) % 360 - 180)
		if side == written then
			off -= CUE_HOLD
		end
		if off < least then
			best, least = side, off
		end
	end
	return best
end

--[[ The side is asked again every frame, because the player turns to look while
     the line is still up. Written only when the answer changes. ]]
local function writeCue(entry: any)
	local side = sideOf(entry.position, entry.side)
	if side == entry.side then
		return
	end
	entry.side = side
	line.Text = if side == ""
		then entry.text
		else string.format('%s  <font color="%s">%s</font>', entry.text, hex(COLOR.TextPrimary), side)
end

local function showCue()
	local entry = waiting
	waiting = nil
	writtenAt[entry.key] = clock
	state.current = entry
	state.remaining = CUE_DWELL
	state.target = 1
	line.Size = UDim2.fromOffset(lineWidth(), LINE_HEIGHT)
	writeCue(entry)
end

local function update(dt: number)
	clock += dt
	if waiting then
		waiting.age += dt
		if waiting.age > waiting.stale then
			waiting = nil
		end
	end
	if state.current and state.current.key then
		writeCue(state.current)
		if #queue > 0 then
			--[[ Somebody is speaking. The sound's words are taken down rather than
			     faded, so that theirs go up in this same frame: the fade held
			     "I'm down!" back for half a second. ]]
			state.current = nil
			state.alpha = 0
		end
	end

	if state.current and not state.current.key then
		state.shown += dt
		stepAside()
	end

	if state.cinematic then
		state.target = 0
	elseif state.current then
		state.remaining -= dt
		if state.remaining <= 0 then
			state.target = 0
			if state.alpha < 0.02 then
				state.current = nil
			end
		end
	elseif state.alpha < 0.02 then
		if #queue > 0 then
			advance()
		elseif waiting then
			showCue()
		end
	end

	local speed = if state.target > state.alpha then MOTION.FastIn else MOTION.FastOut
	state.alpha += (state.target - state.alpha) * math.min(dt / speed, 1)
	if math.abs(state.target - state.alpha) < 0.01 then
		state.alpha = state.target
		if state.alpha == 0 and state.current and state.remaining <= 0 then
			state.current = nil
		end
	end

	local visible = state.alpha > 0.01
	if line.Visible ~= visible then
		line.Visible = visible
	end
	if visible then
		line.TextTransparency = 1 - state.alpha
		line.TextStrokeTransparency = 0.5 + (1 - state.alpha) * 0.5
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Subtitles"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Subtitle
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	root = ScaleLayer.new(gui, "Scaled")

	line = Instance.new("TextLabel")
	line.Name = "Line"
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Position = UDim2.new(0.5, 0, 1, -BOTTOM_OFFSET)
	line.Size = UDim2.fromOffset(lineWidth(), LINE_HEIGHT)
	line.BackgroundTransparency = 1
	line.Font = FONT.Body
	line.TextSize = TEXT.Body
	line.TextColor3 = COLOR.TextPrimary
	line.TextXAlignment = Enum.TextXAlignment.Center
	line.TextYAlignment = Enum.TextYAlignment.Bottom
	line.TextWrapped = true
	line.RichText = true
	-- Captions are read against gunfire, muzzle flash and blood. The stroke is
	-- what keeps them legible when the frame behind them is white for a moment.
	line.TextStrokeColor3 = COLOR.Background
	line.TextStrokeTransparency = 0.5
	line.Visible = false
	line.Text = ""
	line.Parent = root
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ Queues a caption. `speaker` may be empty for a line with no owner, and `rank` is
     left out by everything but somebody in trouble. See the header. ]]
function SubtitleController:say(speaker: string, text: string, duration: number?, rank: number?)
	if not enabled or typeof(text) ~= "string" or text == "" then
		return
	end
	local dwell = if typeof(duration) == "number" and duration > 0 then duration else DEFAULT_DWELL
	local entry = {
		text = compose(if typeof(speaker) == "string" then speaker else "", text),
		dwell = math.clamp(dwell, MIN_DWELL, MAX_DWELL),
		rank = if typeof(rank) == "number" then rank else 0,
	}
	if entry.rank >= URGENT_RANK then
		local ahead = urgentWaiting()
		table.insert(queue, ahead + 1, entry)
		if ahead >= MAX_URGENT then
			table.remove(queue, 1)
		end
	else
		table.insert(queue, entry)
	end
	while #queue > MAX_QUEUE do
		local worst = 1
		for index, waits in queue do
			if waits.rank < queue[worst].rank then
				worst = index
			end
		end
		table.remove(queue, worst)
	end
end

--[[
	Writes down a sound a special infected just made, and which way it came from.

	The words are the sound's own, on its row in AudioConfig, and the server says
	which row and where (Remotes.InfectedCue). Which side that is belongs to each
	player's own view, so it is worked out here.

	Of several waiting only the newest is kept, and not for long: a growl from two
	seconds ago is not a warning.
]]
function SubtitleController:cue(key: string, position: Vector3)
	local row = AudioConfig.Infected[key]
	if not cuesEnabled or state.cinematic or not row or not row.caption then
		return
	end
	--[[ Nor on the infected side of Versus, where the sounds are its own. The mode
	     is asked first, because the sides outlive a match. ]]
	if
		Workspace:GetAttribute(Attributes.Game.Mode) == GameModeConfig.Modes.Versus
		and player:GetAttribute(Attributes.Player.VersusRole) == Enums.Team.Infected
	then
		return
	end
	-- Whoever it has hold of knows. "HUNTER CLAWING SOMEBODY" is for the others.
	if row.kind and player:GetAttribute(Attributes.Player.PinnedBy) == row.kind then
		return
	end
	if clock - (writtenAt[key] or -math.huge) < CUE_REPEAT then
		return
	end
	--[[ The server sends to every body near enough to hear it well, and to
	     everybody who is only watching. What a watcher hears is what their camera
	     is near, so that is asked here. ]]
	local camera = Workspace.CurrentCamera
	local reach = row.rollOffMax * AudioConfig.CaptionReach
	if not camera or (camera.CFrame.Position - position).Magnitude > reach then
		return
	end

	local definition = row.kind and InfectedConfig.get(row.kind)
	local color = if definition
		then definition.outlineColor:Lerp(COLOR.TextPrimary, CUE_LIGHTEN)
		else COLOR.TextPrimary
	waiting = {
		key = key,
		position = position,
		text = string.format('<font color="%s">%s</font>', hex(color), row.caption),
		side = nil,
		age = 0,
		stale = row.captionWaits or CUE_STALE,
	}
end

function SubtitleController:clear()
	table.clear(queue)
	waiting = nil
	state.current = nil
	state.remaining = 0
	state.target = 0
end

function SubtitleController:setCinematic(value: boolean)
	state.cinematic = value
	if value then
		self:clear()
	end
end

--[[
	Turns captions off for a player who does not want them.

	Clears what is on screen as well as refusing what comes next: a caption
	already up when the setting is switched off would otherwise sit there for its
	full dwell, which reads as the switch not working.
]]
function SubtitleController:setEnabled(value: boolean)
	enabled = value == true
	if not enabled then
		self:clear()
	end
end

function SubtitleController:isEnabled(): boolean
	return enabled
end

--[[ The specials' sounds, on or off, whatever SUBTITLES says. One that is up
     when they are switched off fades at once, for the reason above. ]]
function SubtitleController:setCuesEnabled(value: boolean)
	cuesEnabled = value == true
	if not cuesEnabled then
		waiting = nil
		if state.current and state.current.key then
			state.remaining = 0
		end
	end
end

function SubtitleController:isBusy(): boolean
	return state.current ~= nil or #queue > 0
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function SubtitleController:init()
	build()
end

function SubtitleController:start()
	trove:connect(Remotes.Event.Subtitle.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		SubtitleController:say(
			tostring(payload.speaker or ""),
			tostring(payload.text or ""),
			if typeof(payload.duration) == "number" then payload.duration else nil,
			payload.rank
		)
	end)

	trove:connect(Players.PlayerRemoving, function(who: Player)
		table.insert(gone, 1, who)
		table.remove(gone, GONE_KEPT + 1)
	end)

	trove:add(TouchLayout.onChanged(function()
		line.Size = UDim2.fromOffset(lineWidth(), LINE_HEIGHT)
	end))

	trove:connect(Remotes.Event.InfectedCue.OnClientEvent, function(payload: any)
		if
			typeof(payload) == "table"
			and typeof(payload.key) == "string"
			and typeof(payload.position) == "Vector3"
		then
			SubtitleController:cue(payload.key, payload.position)
		end
	end)

	trove:connect(RunService.RenderStepped, update)
end

function SubtitleController:destroy()
	trove:destroy()
end

Registry.register("SubtitleController", SubtitleController)

return SubtitleController
