--!nonstrict
--[[
	CalloutController — pointing something out to your team, and saying a line to
	them, without typing.

	One button does both. A tap on PING marks what is under the crosshair for
	everybody on your side. PING held for CalloutConfig.HoldTime opens the
	message wheel (UI/CalloutWheel), and letting go says the line that is lit.
	Letting go as good as at once is still a ping: a tap by a slow finger, for
	which the wheel only flashed up (CalloutConfig.SlowTap).
	The ping goes out on the release rather than on the press because until then
	nobody can tell which of the two it is; what it marks is still what was under
	the crosshair when the button went down.

	── WHAT THE OTHERS GET ─────────────────────────────────────────────────────
	A ping used to be a line of captions and nothing else, "Supplies here", which
	said neither which supplies nor where. It is a mark now as well: a square of
	the pinger's colour with a picture in it, MEDKIT over it, and under that who
	is pointing and how far it is, NICK · 18m. It stands over the thing, walls or
	no walls, and on LIFELINE's ring round the crosshair while the thing is off
	the screen. It follows a body, and goes with it: with an enemy that dies, a
	pick-up somebody takes, a crate somebody empties, or after MarkTime.

	One for each player, the newest. A second ping is somebody changing their mind
	about what matters, and two marks from one person is a legend to learn.

	A line off the wheel is a chip over whoever said it, on the same terms, for
	ChipTime. Both make a sound, and both write the caption they always did: with
	SUBTITLES off the mark, the chip and the sound are still there.

	What a survivor says by himself (CalloutConfig.Auto, Survivors/VoiceService) is
	such a chip as well, up for a little less long, with a click half as loud and
	only from a friend who is near. On a phone there is one of those at a time, and
	only over somebody who is on the screen, clear of the pad and the panels, and has
	no beacon: the caption has said it, and there is no room to say it twice.
	SURVIVOR CALLOUTS in SETTINGS turns all of it off, and nothing else with it.

	A friend who is down, hanging or pinned gets no mark when they are pinged,
	only the caption and the sound. LIFELINE has a beacon on them already.

	── WHAT IT IS CALLED IS THE SERVER'S TO SAY ────────────────────────────────
	All that goes up is a spot and a part, or a number. The kind, the name and the
	picture come back from the server (CalloutConfig.describe), to the pinger's
	own side only, and the sender hears it when everybody else does. A line that
	Roblox's filter did not let through comes back to its sender alone, `refused`.
	`describe` is asked here too, but only to find what a player meant to point at: a pill
	bottle thirty studs off is four pixels wide, so when the crosshair is on
	nothing with a name, or on a tower or a door behind the thing, the nearest
	thing beside it that has one is taken.

	── WHO GETS THE PLACE ──────────────────────────────────────────────────────
	A mark must never sit on a beacon. Every frame the beacons' boxes are put down
	first, then the waypoint arrow and the big seconds between waves, then the
	chips, then the marks, newest first, and each keeps off everything before it: a
	step aside, then without its words, and if there is still no room it waits,
	unseen. Moving over, it slides, but never across a beacon. Somebody who needs
	help always wins.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	A mark fades in rather than popping, and goes from the thing to the ring in
	one step rather than sliding. Nothing else about it changes.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	One mark and one chip for each player, built the first time they are needed
	and kept. The one RenderStepped returns on its first lines while nobody has
	said anything and PING is up, which is most of every round, and while
	something is drawn a property is written only when its value has changed.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CalloutConfig = require(Shared.Config.CalloutConfig)
local Enums = require(Shared.Enums)
local MapConfig = require(Shared.Config.MapConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local CalloutWheel = require(script.Parent.CalloutWheel)
local Glyph = require(script.Parent.Glyph)
local PadGlyph = require(script.Parent.PadGlyph)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Stage = require(script.Parent.Stage)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local CALLOUT = UITheme.Callout
local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local INDICATOR = UITheme.DamageIndicator
local LIFE = UITheme.Lifeline
local MOTION = UITheme.Motion
local NAMETAG = UITheme.Nametag
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local CUE = AudioConfig.UI
local IA = Attributes.Infected
local PA = Attributes.Player
local KIND = CalloutConfig.Kind
local STATE = Enums.SurvivorState

local player = Players.LocalPlayer

-- ── sending ─────────────────────────────────────────────────────────────────

--[[ Added to the server's own clock before anything is sent. Two presses reach
     it as far apart as the connection makes them, not as far apart as they were
     made, and one that arrives a moment early is thrown away without a word. ]]
local SEND_MARGIN = 0.15

--[[ How far to either side of the crosshair a thing with a name may be, in studs
     from the line of sight, and still be what was meant. ]]
local REACH = 2

--[[ How long a teammate going down keeps the pings quiet. The two are on one
     recording, and UiSound rewinds it for whichever comes last: a ping in the
     same second would cut off the pips that say a friend is on the floor. ]]
local PIPS = 0.8

-- ── a sign's shape, in reference px ─────────────────────────────────────────

--[[ "A sign" is either of the two: a mark or a chip. A mark's own box is the
     square with its border; the tail under it points at the thing. ]]
local MARK_HALF = CALLOUT.Mark / 2 + CALLOUT.Stroke
local TAIL_REACH = CALLOUT.Tail / math.sqrt(2)
-- The point of the tail, which is no sharper than the square it hangs from.
local TAIL_ROUND = 2
-- From the square's middle up to the first line of words, or down to it, or across.
local WORDS_GAP = MARK_HALF + CALLOUT.Clear
-- The words' outline: they are read over the whole of the world, like a beacon's.
local OUTLINE = 0.4
local LEADING = 3

--[[ How far above the top of a thing its mark's tail ends, in studs, and above a
     teammate's head the chip and the mark stand: over their nametag, which is
     StudsUp of it and half its own height more. ]]
local THING_LIFT = 0.4
local TAG_LIFT = Vector3.new(0, NAMETAG.StudsUp, 0)
local TAG_CLEAR = NAMETAG.Height / 2 + CALLOUT.Clear

--[[ "TopStack.top('Event') + 32", the first line under the whole strip whatever
     it is holding, which is where LIFELINE keeps its ring below. ]]
local CLEAR_BELOW_STACK = 32
-- Past this much sideways, words go beside a mark on the ring rather than over or under it.
local SIDE_SPLIT = 0.6
-- How much further in a thing has to come before its mark leaves the ring for it.
local SCREEN_HYSTERESIS = 0.02
--[[ For when LifelineController cannot say where its beacons are: how far one
     reaches from the middle of its square with its words on whichever side they
     may be, and how far over a head that stands. ]]
local BEACON_WIDE = LIFE.Beacon / 2 + 174
local BEACON_TALL = LIFE.Beacon / 2 + 38
local BEACON_LIFT = 34

--[[ The places a sign tries, in order, in steps of its own size. Round the ring
     it is a beacon's width at a time to either side of its own bearing. On the
     screen a mark steps aside, which is where a second one on the same thing
     belongs; a chip is three times as wide as it is tall, and steps up. ]]
local RING_STEP = math.rad(9)
local RING_TRIES = table.freeze({ 0, 1, -1, 2, -2, 3, -3, 4, -4 })
local MARK_TRIES = table.freeze({
	Vector2.new(0, 0),
	Vector2.new(1, 0),
	Vector2.new(-1, 0),
	Vector2.new(2, 0),
	Vector2.new(-2, 0),
	Vector2.new(0, -1),
})
local CHIP_TRIES = table.freeze({
	Vector2.new(0, 0),
	Vector2.new(0, -1),
	Vector2.new(1, 0),
	Vector2.new(-1, 0),
	Vector2.new(0, -2),
})
-- Over somebody who has a beacon there: higher, never to the side, where the next friend may be.
local CHIP_OVER = table.freeze({ Vector2.new(0, 0), Vector2.new(0, -1), Vector2.new(0, -2) })

-- A chip's plate, as see-through as the panels are.
local PLATE_REST = 0.1

-- Down or hanging, which has a sound of its own, and with a pin the three that have a beacon.
local DOWN: { [string]: boolean } = table.freeze({
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
})

--[[ One player's mark, or their chip. What it says is written once, when it goes
     up; the rest is this frame's. ]]
type Sign = {
	player: Player,
	chip: boolean,

	holder: Frame,
	box: Frame,
	stroke: UIStroke,
	-- A mark's: its pop, its picture, its tail and its words. A chip's words are in its box.
	punch: any,
	icon: Frame?,
	pictures: { [string]: any },
	picture: any,
	tail: Frame?,
	tailStroke: UIStroke?,
	words: Frame,
	label: TextLabel,
	who: TextLabel,

	-- Whether it is up at all, when it went up, when it ends, and how it is going.
	live: boolean,
	-- A chip for something its owner said by himself.
	auto: boolean,
	at: number,
	ends: number,
	leaving: boolean,
	kind: string,
	position: Vector3,
	-- What it follows, and how far over that thing's pivot its top is.
	target: Instance?,
	rise: number,

	-- Its own box either side of its middle, and its words' size.
	halfWidth: number,
	halfHeight: number,
	wordsWidth: number,
	wordsHeight: number,

	-- Where it is this frame, and what it is sliding from.
	x: number,
	y: number,
	off: boolean,
	place: string,
	slide: number,
	fromX: number,
	fromY: number,
	side: string,
	-- How much of it is there: coming and going, and standing back for the crosshair or for want of room.
	alpha: number,
	seen: number,
	-- Not drawn yet: its first frame takes its answer as it is instead of fading to it.
	fresh: boolean,

	-- What was last written.
	painted: number,
	metres: number,
	drawnX: number,
	drawnY: number,
}

local CalloutController = {}

local trove = Trove.new()

local gui: ScreenGui
local layer: Frame
local input: any = nil
-- The three that are asked where they are drawing before a sign is given its place, and the one the wheel stands over.
local lifeline: any = nil
local waypoint: any = nil
local wave: any = nil
local prompt: any = nil
local overlay: any = nil
local hudController: any = nil

local state = {
	cinematic = false,

	--[[ PING, while it is down: when it went down, what was under the crosshair
	     then, and the finger on it. `released` and `dropped` are read by the next
	     frame rather than acted on where they happen: a menu opening lets go of
	     every key as well, and only once everything has settled can the two be
	     told apart. ]]
	press = nil :: any,
	-- Something to say that the clock is not ready for yet. The newest only.
	waiting = nil :: any,
	-- When the server will next take something from me, when a line, and when I last sent messages.
	readyAt = 0,
	lineAt = 0,
	messagesAt = {} :: { number },
	quietUntil = 0,
	hinted = false,
	-- SURVIVOR CALLOUTS: whether what survivors say by themselves is drawn and heard.
	auto = true,
}

-- Up at the moment, newest first, and the order the two are given their places in.
local chips: { Sign } = {}
local marks: { Sign } = {}
local LISTS = table.freeze({ chips, marks })
-- Everybody's, built when first needed.
local signs: { [Player]: { mark: Sign?, chip: Sign? } } = {}

--[[ This frame's view, as LifelineController measures its own: reference px, the
     band the ring stays in, where distances are measured from, and the camera
     turned level for bearings. ]]
local view = {
	screen = TouchLayout.now(),
	viewport = Vector2.zero,
	factor = 1,
	width = 0,
	height = 0,
	top = 0,
	bottom = 0,
	ringY = 0,
	eye = Vector3.zero,
	yaw = CFrame.identity,
}

-- Boxes already given out this frame, four numbers each: left, top, right, bottom.
local taken: { number } = {}
local takenCount = 0
-- How many of them, from the start, are not signs: the beacons, the waypoint and the countdown.
local keptCount = 0

local sightParams = RaycastUtil.excluding({})
local nearParams = RaycastUtil.including({})

-- ── small pieces ────────────────────────────────────────────────────────────

local function readState(target: Player): string
	local value = target:GetAttribute(PA.State)
	return if typeof(value) == "string" then value else STATE.Spectating
end

-- Whether LIFELINE has a beacon for somebody, on whoever's screen they are off or on.
local function inTrouble(target: Player): boolean
	local now = readState(target)
	local pinned = target:GetAttribute(PA.PinnedBy)
	return DOWN[now] == true or now == STATE.Pinned or (typeof(pinned) == "string" and pinned ~= "")
end

--[[ False while the menu, the results or a full-frame card has the screen: the
     HUD's own answer, which is NametagController's rule as well. ]]
local function shown(): boolean
	if state.cinematic then
		return false
	end
	local hud = Registry.find("HudController")
	if hud and typeof(hud.isVisible) == "function" then
		local ok, visible = pcall(hud.isVisible, hud)
		return not ok or visible ~= false
	end
	return true
end

-- Whether this player has anybody to say something to, and a key to say it with.
local function mayTalk(): boolean
	return input ~= nil and input:isEnabled() and shown() and readState(player) ~= STATE.Spectating
end

-- The colour that says who somebody is, from HudController, which owns it.
local function survivorColor(target: Player): Color3
	local hud = Registry.find("HudController")
	if hud and typeof(hud.getSurvivorColor) == "function" then
		local ok, color = pcall(hud.getSurvivorColor, hud, target)
		if ok and typeof(color) == "Color3" then
			return color
		end
	end
	return UITheme.getSurvivorColor(table.find(Players:GetPlayers(), target) or 1)
end

--[[ Their name in capitals, with their number in front of it where the player
     has asked for one (HudController's getSurvivorMark): a mark's colour is who
     made it, and colour is never the only sign of anything. ]]
local function nameOf(target: Player): string
	local name = string.upper(target.DisplayName)
	local hud = Registry.find("HudController")
	if hud and typeof(hud.getSurvivorMark) == "function" then
		local ok, mark = pcall(hud.getSurvivorMark, hud, target)
		if ok and typeof(mark) == "string" then
			return mark .. name
		end
	end
	return name
end

local function isTeammate(other: Player): boolean
	if lifeline and typeof(lifeline.isTeammate) == "function" then
		local ok, answer = pcall(lifeline.isTeammate, lifeline, other)
		return ok and answer == true
	end
	return false
end

local function say(speaker: string, text: string, rank: number?)
	local subtitles = Registry.find("SubtitleController")
	if subtitles and typeof(subtitles.say) == "function" then
		subtitles:say(speaker, text, CalloutConfig.CaptionTime, rank)
	end
end

-- `value` moved toward `target` by at most `step`.
local function approach(value: number, target: number, step: number): number
	return if target > value then math.min(value + step, target) else math.max(value - step, target)
end

-- ── what is under the crosshair ─────────────────────────────────────────────

local function friendOf(node: Instance): Player?
	local other = if node:IsA("Model") then Players:GetPlayerFromCharacter(node) else nil
	return if other and other ~= player then other else nil
end

-- What lies about to be picked up. A book, Wally and the fuse are no ordinary pick-ups, and have tags of their own.
local LOOSE_TAGS = table.freeze({
	Attributes.PickupTag,
	Attributes.EnchantBookTag,
	Attributes.WallyTag,
	Attributes.TowerFuseTag,
})

--[[ Two lists for the two looks below: what a ping goes through, and what it may
     find beside the crosshair.

     Through me, and through whoever I am watching: that camera looks straight at
     them from behind, so a dead player's every ping was their friend's back.
     Through a Versus player who has not come into the world yet, whom nobody can
     see and a ray stops at. And through the dead, who lie about just when there is
     loot to point out.

     It may find every pick-up, the crates that still hold something and the
     infected that are alive. Nothing without a name, because that look ends at the
     first thing it meets. ]]
local function sightLists(camera: Camera?): ({ Instance }, { Instance })
	local through: { Instance } = CollectionService:GetTagged(Attributes.VersusGhostTag)
	if player.Character then
		table.insert(through, player.Character)
	end
	local subject = camera and camera.CameraSubject
	if subject and subject:IsA("Humanoid") and subject.Parent then
		table.insert(through, subject.Parent)
	end

	local things: { Instance } = {}
	for _, tag in LOOSE_TAGS do
		for _, thing in CollectionService:GetTagged(tag) do
			table.insert(things, thing)
		end
	end
	for _, crate in CollectionService:GetTagged(MapConfig.AmmoCrates.Tag) do
		if crate:GetAttribute(Attributes.Crate.Spent) ~= true then
			table.insert(things, crate)
		end
	end
	local horde = Workspace:FindFirstChild("Infected")
	for _, body in if horde then horde:GetChildren() else {} do
		if body:GetAttribute(IA.IsDead) == true then
			table.insert(through, body)
		elseif body:GetAttribute(IA.Kind) ~= nil then
			table.insert(things, body)
		end
	end
	return through, things
end

--[[ What this player is pointing at: the spot, and the part there if any.

     Along the aim and not the drawn camera, which carries the shake. If the
     crosshair is on nothing with a name, the nearest pick-up, crate or infected
     within REACH of the line of sight is taken instead, as long as it is not
     behind something. The same when it is on something as big as a tower or a
     door, which fills the view behind whatever stands before it, if the thing is on
     this side of that: pills at the foot of a tower are pills. ]]
local function pointedAt(): (Vector3, BasePart?)
	local aimer = Registry.find("CameraController")
	local camera = Workspace.CurrentCamera
	local aim = if aimer and typeof(aimer.getAimCFrame) == "function"
		then aimer:getAimCFrame()
		elseif camera then camera.CFrame
		else CFrame.identity
	local from, way = aim.Position, aim.LookVector

	local through, things = sightLists(camera)
	sightParams.FilterDescendantsInstances = through
	local hit = Workspace:Raycast(from, way * CalloutConfig.Range, sightParams)
	local found = CalloutConfig.describe(if hit then hit.Instance else nil, friendOf)
	if hit and found.kind ~= KIND.Place and not found.wide then
		return hit.Position, hit.Instance
	end

	local reach = if hit then (hit.Position - from).Magnitude else CalloutConfig.Range
	nearParams.FilterDescendantsInstances = things
	local near = Workspace:Spherecast(from, REACH, way * reach, nearParams)
	if
		near
		and (not found.wide or (near.Position - from).Magnitude < reach)
		and CalloutConfig.describe(near.Instance, friendOf).kind ~= KIND.Place
		and RaycastUtil.hasLineOfSight(from, near.Position - (near.Position - from).Unit, through)
	then
		return near.Position, near.Instance
	end
	return if hit then hit.Position else from + way * CalloutConfig.Range, if hit then hit.Instance else nil
end

-- ── sending ─────────────────────────────────────────────────────────────────

--[[ How many seconds until the server would take a line from me, 0 or less for now. Not the
     clock lines share with the pings: that is over before a wheel is read, and what is
     chosen meanwhile waits it out (flush). ]]
local function lineLeft(now: number): number
	local sent = state.messagesAt
	while sent[1] and now - sent[1] >= CalloutConfig.MessageWindow do
		table.remove(sent, 1)
	end
	local left = state.lineAt - now
	if #sent >= CalloutConfig.MessageLimit then
		left = math.max(left, sent[1] + CalloutConfig.MessageWindow - now)
	end
	return left
end

--[[ The first ping of a session says that the same button does more: nothing on
     the screen would ever let on that it can be held. ]]
local function hint()
	if state.hinted then
		return
	end
	state.hinted = true
	local scheme = input:getScheme()
	local key = if scheme == "Touch" then "PING" else Glyph.spelled(Glyph.forAction("Ping", scheme, input))
	if key ~= "" then
		say("", string.format("Hold %s to say something.", key))
	end
end

--[[ Sends what is waiting, once the server will take it. A press made too soon
     is held back rather than lost, and only the last of them: what was worth
     pointing at a second ago has been replaced by whatever this is. ]]
local function flush(now: number)
	local waiting = state.waiting
	if not waiting or now < state.readyAt then
		return
	end
	state.waiting = nil
	state.readyAt = now + CalloutConfig.Cooldown + SEND_MARGIN
	if waiting.phrase then
		table.insert(state.messagesAt, now)
		state.lineAt = now + CalloutConfig.LineEvery + SEND_MARGIN
		Remotes.Event.SendCallout:FireServer(waiting.phrase)
		return
	end
	--[[ Where that part has got to since: a Charger pinged a moment ago is not
	     where it was, and the server asks for the two to be together. ]]
	local part = waiting.part
	local position = waiting.position
	if part and part.Parent then
		position = part.CFrame:PointToWorldSpace(waiting.inPart)
	end
	Remotes.Event.PingLocation:FireServer({ position = position, target = part })
	hint()
end

-- ── PING, tapped or held ────────────────────────────────────────────────────

local function onPingEnded()
	if state.press then
		state.press.released = true
	end
end

-- The window or a text box has taken the keyboard: the key came up, and nobody let go of it.
local function onPingDropped()
	if state.press then
		state.press.dropped = true
	end
end

local function holdLook(on: boolean)
	local camera = Registry.find("CameraController")
	if camera and typeof(camera.holdLook) == "function" then
		camera:holdLook(on)
	end
end

--[[ One frame of a press. Whether it was let go of or taken away is asked here,
     a frame after the fact, when whatever took it has finished: every key is
     released when a menu opens, and a pad that is put away lets go of its
     buttons. A finger that lifted says so itself. ]]
local function stepPress(now: number)
	local press = state.press
	local touch: InputObject? = press.touch
	local lost = press.dropped
		or not mayTalk()
		or (touch ~= nil and press.released and touch.UserInputState ~= Enum.UserInputState.End)
		or (touch ~= nil and touch.UserInputState == Enum.UserInputState.Cancel)
	if lost or press.released then
		state.press = nil
		-- The wheel never came up, or only just had: see CalloutConfig.SlowTap.
		local tapped = not press.wheel or now - press.at < CalloutConfig.HoldTime + CalloutConfig.SlowTap
		if press.wheel then
			local said = if lost or tapped then nil else CalloutWheel.choice()
			CalloutWheel.close(said)
			holdLook(false)
			if said then
				state.waiting = { phrase = said }
			end
		end
		if tapped and not lost then
			state.waiting = press
		end
	elseif not press.wheel and now - press.at >= CalloutConfig.HoldTime then
		press.wheel = true
		local scheme = input:getScheme()
		CalloutWheel.open(scheme, press.from, lineLeft(now))
		holdLook(scheme ~= "Touch")
	end
end

local function onPingBegan()
	--[[ Let go of and pressed again before the next frame, which a stutter or a key
	     that bounces will do. The first press is finished here, or its wheel would
	     stay up, the view would stay held, and the line it had chosen would never be
	     said. ]]
	if state.press then
		local now = os.clock()
		stepPress(now)
		flush(now)
	end
	if not mayTalk() then
		return
	end
	local position, part = pointedAt()
	local pad = Registry.find("TouchController")
	local touch = if pad and typeof(pad.getTouch) == "function" then pad:getTouch("Ping") else nil
	state.press = {
		at = os.clock(),
		position = position,
		part = part,
		inPart = if part then part.CFrame:PointToObjectSpace(position) else nil,
		touch = touch,
		from = if touch then Vector2.new(touch.Position.X, touch.Position.Y) else nil,
		wheel = false,
		released = false,
		dropped = false,
	}
end

-- ── a sign, as Instances ────────────────────────────────────────────────────

local function wordsLabel(parent: Instance, name: string, size: number, color: Color3): TextLabel
	local label = Widgets.label(parent, name, FONT.Heading, size, color)
	label.TextStrokeColor3 = COLOR.Background
	label.TextStrokeTransparency = 1
	label.TextTransparency = 1
	return label
end

-- Not Widgets.edge: how see-through this line is, is paint's to write.
local function outlined(frame: Frame, radius: number): UIStroke
	Widgets.round(frame, radius)
	local stroke = Widgets.stroke(frame, COLOR.Background, CALLOUT.Stroke)
	stroke.Transparency = 1
	return stroke
end

--[[ Builds one, hidden. A mark is the square, its tail behind it and its words
     beside it; a chip is a plate with its words inside. Nothing on either is
     Active: a tap on a mark goes through it to whatever is there. ]]
local function newSign(owner: Player, chip: boolean): Sign
	local holder = Widgets.frame(layer, (if chip then "Chip" else "Mark") .. owner.UserId, COLOR.Panel, 1)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(0, 0)
	holder.Visible = false

	local tail: Frame? = nil
	local tailStroke: UIStroke? = nil
	local icon: Frame? = nil
	local punch: any = nil
	if not chip then
		--[[ A square on its corner, most of it behind the box: what shows is a
		     point, pointing down. ]]
		tail = Widgets.frame(holder, "Tail", COLOR.Panel, 1)
		tail.AnchorPoint = Vector2.new(0.5, 0.5)
		tail.Position = UDim2.fromOffset(0, CALLOUT.Mark / 2)
		tail.Size = UDim2.fromOffset(CALLOUT.Tail, CALLOUT.Tail)
		tail.Rotation = 45
		tailStroke = outlined(tail, TAIL_ROUND)
	end
	local box = Widgets.frame(holder, "Box", COLOR.Panel, 1)
	-- Hung from its middle, which is what a UIScale scales it about.
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Size = UDim2.fromOffset(CALLOUT.Mark, CALLOUT.Mark)
	local stroke = outlined(box, if chip then SHAPE.Row else SHAPE.Piece)
	if not chip then
		icon = Widgets.frame(box, "Picture", COLOR.Panel, 1)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromOffset(CALLOUT.Picture, CALLOUT.Picture)
		local scale = Instance.new("UIScale")
		scale.Parent = box
		punch = UiMotion.Punch.new(scale)
	end

	local words = if chip then box else Widgets.frame(holder, "Words", COLOR.Panel, 1)
	local label = wordsLabel(words, "What", if chip then TEXT.Body else TEXT.Small, COLOR.TextPrimary)
	local who = wordsLabel(words, "Who", TEXT.Small, COLOR.TextSecondary)
	who.RichText = true
	if chip then
		label.TextXAlignment = Enum.TextXAlignment.Center
		who.TextXAlignment = Enum.TextXAlignment.Center
	end

	return {
		player = owner,
		chip = chip,
		holder = holder,
		box = box,
		stroke = stroke,
		punch = punch,
		icon = icon,
		pictures = {},
		picture = nil,
		tail = tail,
		tailStroke = tailStroke,
		words = words,
		label = label,
		who = who,
		live = false,
		auto = false,
		at = 0,
		ends = 0,
		leaving = false,
		kind = "",
		position = Vector3.zero,
		target = nil,
		rise = 0,
		halfWidth = MARK_HALF,
		halfHeight = MARK_HALF,
		wordsWidth = 0,
		wordsHeight = 0,
		x = 0,
		y = 0,
		off = false,
		place = "",
		slide = 0,
		fromX = 0,
		fromY = 0,
		side = "",
		alpha = 0,
		seen = 0,
		fresh = true,
		painted = -1,
		metres = -1,
		drawnX = math.huge,
		drawnY = math.huge,
	}
end

local function signOf(owner: Player, chip: boolean): Sign
	local row = signs[owner]
	if not row then
		row = {}
		signs[owner] = row
	end
	local key = if chip then "chip" else "mark"
	local sign = row[key]
	if not sign then
		sign = newSign(owner, chip)
		row[key] = sign
	end
	return sign
end

-- Off the screen at once, and off the list.
local function drop(sign: Sign)
	local list = if sign.chip then chips else marks
	local index = table.find(list, sign)
	if index then
		table.remove(list, index)
	end
	sign.live = false
	sign.holder.Visible = false
end

--[[ The second line: who is saying it, in their colour, and how far off it is.
     Just the distance on my own mark, which I know is mine. ]]
local function writeWho(sign: Sign, metres: number)
	if sign.metres == metres then
		return
	end
	sign.metres = metres
	local far = string.format("%dm", metres)
	if sign.player == player then
		sign.who.Text = far
		return
	end
	local color = survivorColor(sign.player)
	sign.who.Text = string.format(
		'<font color="#%02X%02X%02X">%s</font> · %s',
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5),
		nameOf(sign.player),
		far
	)
end

--[[ Puts a sign up afresh, over whatever that player's last one was: `label` and
     the size of everything on it, which hold for as long as it is up. ]]
local function raise(sign: Sign, label: string, seconds: number)
	local list = if sign.chip then chips else marks
	local index = table.find(list, sign)
	if index then
		table.remove(list, index)
	end
	table.insert(list, 1, sign)

	local now = os.clock()
	sign.live = true
	sign.auto = false
	sign.at = now
	sign.ends = now + seconds
	sign.leaving = false
	sign.place = ""
	sign.slide = 0
	sign.off = false
	sign.metres = -1
	sign.fresh = true

	local small = TouchLayout.smallText(TouchLayout.now())
	local big = if sign.chip then TEXT.Body else TEXT.Small
	sign.label.Text = label
	sign.who.TextSize = small
	-- As wide as it gets: the distance is at most three figures, and 8 is a wide one.
	local whoText = if sign.player == player then "888m" else nameOf(sign.player) .. " · 888m"
	local width = math.ceil(
		math.max(
			TouchLayout.textWidth(label, big, FONT.Heading),
			TouchLayout.textWidth(whoText, small, FONT.Heading)
		)
	) + 2
	local height = big + small + LEADING * 2
	sign.wordsWidth = width
	sign.wordsHeight = height

	local color = survivorColor(sign.player)
	if sign.chip then
		width += CALLOUT.ChipPad * 2
		height += CALLOUT.ChipPad
		sign.halfWidth = width / 2 + CALLOUT.Stroke
		sign.halfHeight = height / 2 + CALLOUT.Stroke
		sign.box.Size = UDim2.fromOffset(width, height)
		sign.stroke.Color = color
		local top = CALLOUT.ChipPad / 2
		sign.label.Position = UDim2.fromOffset(0, top)
		sign.label.Size = UDim2.new(1, 0, 0, big + LEADING)
		sign.who.Position = UDim2.fromOffset(0, top + big + LEADING)
		sign.who.Size = UDim2.new(1, 0, 0, small + LEADING)
	else
		sign.box.BackgroundColor3 = color
		if sign.tail then
			sign.tail.BackgroundColor3 = color
		end
		sign.words.Size = UDim2.fromOffset(width, height)
		sign.label.Size = UDim2.new(1, 0, 0, big + LEADING)
		sign.who.Position = UDim2.fromOffset(0, big + LEADING)
		sign.who.Size = UDim2.new(1, 0, 0, small + LEADING)
	end

	if UiMotion.isReduced() then
		sign.alpha = 0
		if sign.punch then
			sign.punch:settle()
		end
	else
		sign.alpha = 1
		if sign.punch then
			sign.punch:kick(CALLOUT.Pop, CALLOUT.PopTime)
		end
	end
	sign.painted = -1
end

local function setPicture(sign: Sign, name: string)
	local icon = sign.icon
	if not icon then
		return
	end
	if sign.picture then
		sign.picture:setVisible(false)
	end
	if not PadGlyph.has(name) then
		name = CalloutConfig.Kinds[KIND.Place].glyph
	end
	local picture = sign.pictures[name]
	if not picture then
		picture = PadGlyph.build(icon, name, CALLOUT.Picture) :: any
		picture:setColor(COLOR.Background)
		sign.pictures[name] = picture
	end
	picture:setVisible(true)
	sign.picture = picture
end

-- Every part of it at `alpha`, written only when that has moved.
local function paint(sign: Sign, alpha: number)
	if sign.painted == alpha then
		return
	end
	sign.painted = alpha
	local clear = 1 - alpha
	sign.holder.Visible = alpha > 0
	sign.box.BackgroundTransparency = if sign.chip then 1 - (1 - PLATE_REST) * alpha else clear
	sign.stroke.Transparency = clear
	if sign.tail and sign.tailStroke then
		sign.tail.BackgroundTransparency = clear
		sign.tailStroke.Transparency = clear
	end
	if sign.picture then
		sign.picture:setFade(clear)
	end
	local outline = 1 - (1 - OUTLINE) * alpha
	for _, label in { sign.label, sign.who } do
		label.TextTransparency = clear
		label.TextStrokeTransparency = outline
	end
end

-- ── where things are ────────────────────────────────────────────────────────

local function headOf(character: Model?): BasePart?
	if not character then
		return nil
	end
	local found = character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")
	return if found and found:IsA("BasePart") then found else nil
end

--[[ How far over a thing's pivot the top of it is, measured once as its mark goes
     up. A Tank is three times the height of a pill bottle, and some of the big
     ones have no part called Head to go by. ]]
local function riseOf(target: Instance): number
	if target:IsA("Model") then
		local frame, size = target:GetBoundingBox()
		return frame.Position.Y + size.Y / 2 - target:GetPivot().Position.Y
	end
	return if target:IsA("BasePart") then target.Size.Y / 2 else 0
end

--[[ Where the thing a sign is about is, or nil once there is nothing there: an
     enemy that has died, a pick-up somebody has, a crate that is empty, a friend
     whose beacon has taken over. Then how far over that the sign stands, in the
     world and on the screen. ]]
local function anchorOf(sign: Sign): (Vector3?, Vector3, number)
	local target = sign.target
	local body: Model? = nil
	if sign.chip then
		body = sign.player.Character
	elseif target and sign.kind == KIND.Teammate then
		local owner = Players:GetPlayerFromCharacter(target :: Model)
		body = if owner and not inTrouble(owner) then target :: Model else nil
	elseif target then
		local gone = not target:IsDescendantOf(Workspace)
			or target:GetAttribute(IA.IsDead) == true
			or target:GetAttribute(Attributes.Crate.Spent) == true
		local at = if target:IsA("PVInstance") then target:GetPivot().Position else sign.position
		return if gone then nil else at, Vector3.new(0, sign.rise + THING_LIFT, 0), 0
	else
		return sign.position, Vector3.zero, 0
	end
	local head = headOf(body)
	return if head and head:IsDescendantOf(Workspace) then head.Position else nil, TAG_LIFT, TAG_CLEAR
end

local function beginFrame(camera: Camera)
	local viewport = camera.ViewportSize
	local factor = ScaleLayer.getFactor()
	view.viewport = viewport
	view.factor = factor
	view.screen = TouchLayout.now()
	view.width = viewport.X / factor
	view.height = viewport.Y / factor
	view.top = TopStack.top("Event") + CLEAR_BELOW_STACK
	view.bottom = view.height - LIFE.BottomClear
	view.ringY = if Stage.isCompact() then LIFE.CompactRy * view.height else LIFE.Radius

	-- From my own body while I have one, and from the camera once I am only watching.
	local mine = readState(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	view.eye = if root
			and root:IsA("BasePart")
			and mine ~= STATE.Dead
			and mine ~= STATE.Spectating
		then root.Position
		else camera.CFrame.Position

	--[[ Level, so that looking up or down does not turn a bearing: the damage
	     ring's rule and LIFELINE's. Straight up or down, the top of the screen
	     is ahead. ]]
	local cframe = camera.CFrame
	local look = cframe.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 1e-3 then
		local up = cframe.UpVector
		forward = Vector3.new(up.X, 0, up.Z) * (if look.Y < 0 then 1 else -1)
	end
	view.yaw = if forward.Magnitude >= 1e-3
		then CFrame.lookAt(cframe.Position, cframe.Position + forward.Unit)
		else cframe
end

--[[ Where a point draws, in reference px, and whether that is far enough in to
     count as on the screen: LIFELINE's middle 80%, and a little further in for
     something that is on the ring already. ]]
local function onScreen(camera: Camera, at: Vector3, wasOff: boolean): (boolean, number, number)
	local point = camera:WorldToViewportPoint(at)
	if point.Z <= 0 then
		return false, 0, 0
	end
	local x, y = point.X / view.viewport.X, point.Y / view.viewport.Y
	local inset = LIFE.OnScreenInset + (if wasOff then SCREEN_HYSTERESIS else 0)
	local inside = x >= inset and x <= 1 - inset and y >= inset and y <= 1 - inset
	return inside, x * view.width, y * view.height
end

-- Which way round the ring a point is, or nil for something straight over or under me.
local function bearingOf(at: Vector3): number?
	local relative = view.yaw:PointToObjectSpace(at)
	local flat = relative.X * relative.X + relative.Z * relative.Z
	return if flat >= INDICATOR.MinDistance * INDICATOR.MinDistance
		then math.atan2(relative.X, -relative.Z)
		else nil
end

--[[ A place on the ring, held between the strip at the top and the captions:
     LIFELINE's own ring, so a mark and a beacon on one bearing point the same
     way. `out` is half of what stands there, which a wide chip is moved out by. ]]
local function ringPoint(angle: number, halfWidth: number, halfHeight: number): (number, number)
	local x = view.width / 2 + math.sin(angle) * (LIFE.Radius + halfWidth - MARK_HALF)
	local y = view.height / 2 - math.cos(angle) * (view.ringY + halfHeight - MARK_HALF)
	local low, high = view.top + halfHeight, view.bottom - halfHeight
	y = if low <= high then math.clamp(y, low, high) else (low + high) / 2
	-- On a phone the ring runs in under the pad: there its edge is as far as anything goes.
	local pad = TouchLayout.padLeft(view.screen, y - halfHeight, y + halfHeight)
	return math.min(x, pad - CALLOUT.Clear - halfWidth), y
end

-- ── who gets which place ────────────────────────────────────────────────────

local function take(left: number, top: number, right: number, bottom: number)
	local base = takenCount * 4
	taken[base + 1], taken[base + 2], taken[base + 3], taken[base + 4] = left, top, right, bottom
	takenCount += 1
end

--[[ How near two boxes may come. A hair less than the air they are laid out with
     (placeOf), because whether two numbers that ought to be equal are is down to
     rounding: with the same number here, the second mark on one thing shook, and
     jumped from side to side of the first. ]]
local AIR = CALLOUT.Clear - 0.05

-- Whether a box comes too near any of the first `count` given out.
local function meets(left: number, top: number, right: number, bottom: number, count: number): boolean
	for index = 0, count - 1 do
		local base = index * 4
		if
			left < taken[base + 3] + AIR
			and right > taken[base + 1] - AIR
			and top < taken[base + 4] + AIR
			and bottom > taken[base + 2] - AIR
		then
			return true
		end
	end
	return false
end

-- Whether a box is on the screen, off the strip along the top of it, and clear of everything given out.
local function isFree(left: number, top: number, right: number, bottom: number): boolean
	if
		left < CALLOUT.Clear
		or right > view.width - CALLOUT.Clear
		or top < CALLOUT.Clear
		or bottom > view.height - CALLOUT.Clear
		-- The pad's buttons are drawn over whatever is behind them.
		or right > TouchLayout.padLeft(view.screen, top, bottom)
	then
		return false
	end
	if TopStack.covers(left - view.width / 2, top, right - view.width / 2, bottom) then
		return false
	end
	return not meets(left, top, right, bottom, takenCount)
end

--[[ The beacons', before anything else is placed. LifelineController knows where
     each one is. Without its answer this keeps clear of the two places one could
     be for a friend who needs help: over their head, and on the ring at their
     bearing. ]]
local function takeBeacons(camera: Camera)
	takenCount = 0
	if lifeline and typeof(lifeline.getBoxes) == "function" then
		takenCount = lifeline:getBoxes(taken)
		return
	end
	for _, other in Players:GetPlayers() do
		local needy = other ~= player and inTrouble(other) and isTeammate(other)
		local head = if needy then headOf(other.Character) else nil
		if head then
			local inside, x, y = onScreen(camera, head.Position, false)
			if inside then
				y -= BEACON_LIFT
				take(x - BEACON_WIDE, y - BEACON_TALL, x + BEACON_WIDE, y + BEACON_TALL)
			end
			local bearing = bearingOf(head.Position)
			if bearing then
				x, y = ringPoint(bearing, MARK_HALF, MARK_HALF)
				take(x - BEACON_WIDE, y - BEACON_TALL, x + BEACON_WIDE, y + BEACON_TALL)
			end
		end
	end
end

--[[ And two things that are read in the middle of the screen, where a mark would be
     printed through the words. The waypoint arrow points at just what a friend
     would ping, on a ring inside this one, with the thing's name beside it. The big
     seconds between waves stand where something a little way over the crosshair is. ]]
local function takeReadouts()
	-- And my own card while I am held or down.
	if overlay and typeof(overlay.getCardBox) == "function" then
		local left, top, right, bottom = overlay:getCardBox()
		if left then
			take(left, top, right, bottom)
		end
	end
	if prompt and typeof(prompt.getBox) == "function" then
		local left, top, right, bottom = prompt:getBox()
		if left then
			take(left, top, right, bottom)
		end
	end
	-- And the line over the crosshair that says what somebody gave you.
	if hudController and typeof(hudController.getNoticeRect) == "function" then
		local half, top, foot = hudController:getNoticeRect()
		if half and top and foot then
			take(view.width / 2 - half, top, view.width / 2 + half, foot)
		end
	end
	if waypoint and typeof(waypoint.getBoxes) == "function" then
		takenCount = waypoint:getBoxes(taken, takenCount)
	end
	if wave and typeof(wave.getCountdownRect) == "function" then
		local left, top, right, bottom = wave:getCountdownRect()
		if left then
			local middleX, middleY = view.width / 2, view.height / 2
			take(middleX + left, middleY + top, middleX + right, middleY + bottom)
		end
	end
end

-- A mark's words, as a box round its middle.
local function wordsBox(sign: Sign, side: string): (number, number, number, number)
	local width, height = sign.wordsWidth, sign.wordsHeight
	if side == "Above" then
		return -width / 2, -WORDS_GAP - height, width / 2, -WORDS_GAP
	elseif side == "Below" then
		return -width / 2, WORDS_GAP, width / 2, WORDS_GAP + height
	elseif side == "Left" then
		return -WORDS_GAP - width, -height / 2, -WORDS_GAP, height / 2
	end
	return WORDS_GAP, -height / 2, WORDS_GAP + width, height / 2
end

local ALIGN: { [string]: Enum.TextXAlignment } = table.freeze({
	Above = Enum.TextXAlignment.Center,
	Below = Enum.TextXAlignment.Center,
	Left = Enum.TextXAlignment.Right,
	Right = Enum.TextXAlignment.Left,
})
-- Where a mark's words go, best first, by which way it is standing.
local OVER = table.freeze({ "Above", "Right", "Left", "Below" })
local RING_TOP = table.freeze({ "Above", "Below", "Right", "Left" })
local RING_FOOT = table.freeze({ "Below", "Above", "Right", "Left" })
local RING_RIGHT = table.freeze({ "Right", "Below", "Above", "Left" })
local RING_LEFT = table.freeze({ "Left", "Below", "Above", "Right" })

--[[ Settles a sign at (x, y) if its own box is free there, and its words beside
     it on the first side that is. Without a side for them they are left out. ]]
local function settle(sign: Sign, x: number, y: number, sides: { string }): boolean
	if not isFree(x - sign.halfWidth, y - sign.halfHeight, x + sign.halfWidth, y + sign.halfHeight) then
		return false
	end
	local chosen = ""
	if not sign.chip then
		for _, side in sides do
			local left, top, right, bottom = wordsBox(sign, side)
			if isFree(x + left, y + top, x + right, y + bottom) then
				chosen = side
				take(x + left, y + top, x + right, y + bottom)
				break
			end
		end
		if sign.side ~= chosen then
			sign.side = chosen
			sign.words.Visible = chosen ~= ""
			if chosen ~= "" then
				local left, top = wordsBox(sign, chosen)
				sign.words.Position = UDim2.fromOffset(left, top)
				sign.label.TextXAlignment = ALIGN[chosen]
				sign.who.TextXAlignment = ALIGN[chosen]
			end
		end
	end
	take(x - sign.halfWidth, y - sign.halfHeight, x + sign.halfWidth, y + sign.halfHeight)
	return true
end

--[[ Finds a sign its place for this frame. Returns where, and a name for the
     place, so that a sign that has to move over can slide there; nil when there
     is no room for it anywhere, or nothing to point at. ]]
local function placeOf(sign: Sign, camera: Camera): (number?, number?, string)
	local at, over, lift = anchorOf(sign)
	if not at then
		return nil, nil, "gone"
	end
	local distance = (at - view.eye).Magnitude
	writeWho(sign, math.clamp(math.floor(distance + 0.5), 0, 999))

	local inside, x, y = onScreen(camera, at + over, sign.off)
	sign.off = not inside
	local troubled = sign.auto and inTrouble(sign.player)
	if sign.auto and Stage.isCompact() then
		-- Moved over by no more than half of itself: further, and it is over somebody else.
		local left, right = TouchLayout.promptRoom(TouchLayout.now())
		local kept = math.max(left + sign.halfWidth, math.min(x, right - sign.halfWidth))
		if troubled or not inside or math.abs(kept - x) > sign.halfWidth then
			return nil, nil, "full"
		end
		x = kept
	end
	if inside then
		-- A mark's tail ends on the thing. A chip has none, and stands on its own foot.
		y -= lift + (if sign.chip then sign.halfHeight else CALLOUT.Mark / 2 + TAIL_REACH)
		local stepX = sign.halfWidth * 2 + CALLOUT.Clear
		local stepY = sign.halfHeight * 2 + CALLOUT.Clear
		for index, try in if troubled then CHIP_OVER elseif sign.chip then CHIP_TRIES else MARK_TRIES do
			local toX, toY = x + try.X * stepX, y + try.Y * stepY
			if settle(sign, toX, toY, OVER) then
				return toX, toY, "over" .. index
			end
		end
		if troubled then
			return nil, nil, "full"
		end
	elseif distance <= LIFE.HideInside then
		-- Standing on it. An arrow to something two steps away only swings about.
		return nil, nil, "near"
	end

	local bearing = bearingOf(at)
	if bearing then
		for index, try in RING_TRIES do
			local angle = bearing + try * RING_STEP
			local toX, toY = ringPoint(angle, sign.halfWidth, sign.halfHeight)
			local sideways = math.sin(angle)
			local sides = if math.abs(sideways) >= SIDE_SPLIT
				then (if sideways > 0 then RING_RIGHT else RING_LEFT)
				elseif math.cos(angle) > 0 then RING_TOP
				else RING_FOOT
			if settle(sign, toX, toY, sides) then
				return toX, toY, "ring" .. index
			end
		end
	end
	return nil, nil, "full"
end

--[[ Whether a sign at (x, y), its words where they are, would be over one of the
     things that are never covered. Asked while it is not in a place it has just
     been given: on its way from one to the next, a straight line that can run right
     across a friend who needs help, or fading out where it was with no other to go
     to. ]]
local function covers(sign: Sign, x: number, y: number): boolean
	local halfWidth, halfHeight = sign.halfWidth, sign.halfHeight
	if meets(x - halfWidth, y - halfHeight, x + halfWidth, y + halfHeight, keptCount) then
		return true
	end
	if sign.chip or sign.side == "" then
		return false
	end
	local left, top, right, bottom = wordsBox(sign, sign.side)
	return meets(x + left, y + top, x + right, y + bottom, keptCount)
end

-- One sign, one frame.
local function stepSign(sign: Sign, camera: Camera, dt: number, now: number)
	-- One that ended while a menu had the screen has nothing left to fade.
	if now >= sign.ends + MOTION.Normal then
		drop(sign)
		return
	end
	local x, y, place = placeOf(sign, camera)
	if now >= sign.ends or (place == "gone" and not sign.chip) then
		sign.leaving = true
	end

	local want = 0
	if x and y then
		if sign.place ~= place then
			-- One that has only just come up, or is coming back, has nowhere to slide from.
			local slides = sign.place ~= "" and sign.seen > 0 and not UiMotion.isReduced()
			sign.slide = if slides then CALLOUT.Slide else 0
			sign.fromX, sign.fromY = sign.x, sign.y
			sign.place = place
		end
		if sign.slide > 0 then
			sign.slide = math.max(sign.slide - dt, 0)
			local a = UiMotion.ease.outQuad(1 - sign.slide / CALLOUT.Slide)
			local alongX, alongY = UiMotion.lerp(sign.fromX, x, a), UiMotion.lerp(sign.fromY, y, a)
			if covers(sign, alongX, alongY) then
				-- There at once instead.
				sign.slide = 0
			else
				x, y = alongX, alongY
			end
		end
		sign.x, sign.y = x, y

		--[[ Back from the crosshair, once it has been read: a nametag's own line
		     and strength. A mark is over what somebody is about to shoot. ]]
		local dx, dy = x - view.width / 2, y - view.height / 2
		local close = dx * dx + dy * dy <= NAMETAG.ReticleRadius * NAMETAG.ReticleRadius
		want = if close and now - sign.at > CALLOUT.ReticleAfter then NAMETAG.ReticleAlpha else 1
	elseif sign.place ~= "" then
		sign.place = ""
	end
	sign.seen = if sign.fresh then want else approach(sign.seen, want, dt / MOTION.FastOut)
	sign.fresh = false
	-- Nowhere to go, and a beacon has come to where it is: gone at once, not faded out on top of it.
	if not x and sign.seen > 0 and covers(sign, sign.x, sign.y) then
		sign.seen = 0
	end

	if sign.leaving then
		sign.alpha -= dt / MOTION.Normal
		if sign.alpha <= 0 then
			drop(sign)
			return
		end
	elseif sign.alpha < 1 then
		sign.alpha = math.min(sign.alpha + dt / FEEL.ReducedFade, 1)
	end

	if sign.punch then
		sign.punch:step(dt)
	end
	-- To the half pixel, so one standing still is written once.
	local px, py = math.floor(sign.x * 2 + 0.5) / 2, math.floor(sign.y * 2 + 0.5) / 2
	if px ~= sign.drawnX or py ~= sign.drawnY then
		sign.drawnX, sign.drawnY = px, py
		sign.holder.Position = UDim2.fromOffset(px, py)
	end
	local tail = sign.tail
	if tail then
		-- Only over the thing itself: anywhere else it would point at nothing.
		local points = place == "over1" and sign.side ~= "Below"
		if tail.Visible ~= points then
			tail.Visible = points
		end
	end
	paint(sign, math.clamp(sign.alpha * sign.seen, 0, 1))
end

local function step(dt: number)
	local now = os.clock()
	if state.press then
		stepPress(now)
	end
	if state.waiting then
		flush(now)
	end
	if CalloutWheel.isUp() then
		local under = prompt ~= nil
			and typeof(prompt.staysUnderWheel) == "function"
			and prompt:staysUnderWheel()
		CalloutWheel.step(dt, state.press and state.press.touch, under, lineLeft(now))
	end
	if #chips == 0 and #marks == 0 then
		return
	end
	local camera = Workspace.CurrentCamera
	local visible = camera ~= nil and camera.ViewportSize.Y > 0 and shown()
	if gui.Enabled ~= visible then
		gui.Enabled = visible
	end
	if not visible then
		return
	end
	beginFrame(camera)
	takeBeacons(camera)
	takeReadouts()
	keptCount = takenCount
	for _, list in LISTS do
		local index = 1
		while index <= #list do
			local sign = list[index]
			stepSign(sign, camera, dt, now)
			-- One that has just gone has moved the next into its place.
			if list[index] == sign then
				index += 1
			end
		end
	end
end

-- ── hearing it ──────────────────────────────────────────────────────────────

--[[ Something a survivor said by himself: the caption, a chip over anybody but me, and a click
     of the radio from a friend who is near. Somebody who is held has the pips instead
     (LifelineController), and whoever is running out of time gets them again. ]]
local function onAuto(from: Player, payload: any)
	local voice = CalloutConfig.Auto[payload.auto]
	local about = payload.about
	local text = CalloutConfig.autoText(
		payload.auto,
		payload.line,
		if typeof(about) == "Instance" and about:IsA("Player") then about else nil,
		payload.name
	)
	if not state.auto or not text then
		return
	end
	say(from.DisplayName, text, voice.caption)
	if from == player then
		return
	end
	if Stage.isCompact() then
		for _, other in chips do
			other.leaving = other.leaving or other.auto
		end
	end
	local sign = signOf(from, true)
	raise(sign, string.upper(text), CalloutConfig.AutoChipTime)
	sign.auto = true

	local now = os.clock()
	if voice.key == "Fading" then
		state.quietUntil = now + PIPS
		UiSound.play(CUE.TeammateDown)
	elseif voice.key ~= "Pinned" and now >= state.quietUntil then
		local mine, theirs = headOf(player.Character), headOf(from.Character)
		if mine and theirs and (mine.Position - theirs.Position).Magnitude <= CalloutConfig.AutoEarshot then
			UiSound.play(CUE.CalloutAuto)
		end
	end
end

--[[ My own line, back from the server. The ten seconds count from when it was said there, which
     was before now, so from now they are never too short, however long the way up took. One
     that was not said costs nothing, and the reason stands in the notice that comes with it. ]]
local function onOwnLine(refused: boolean)
	if refused then
		state.lineAt = 0
		table.remove(state.messagesAt)
	else
		state.lineAt = math.max(state.lineAt, os.clock() + CalloutConfig.LineEvery)
	end
end

local function onCallout(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	-- Before anything is asked about the screen: the clock runs behind a menu as well.
	if payload.phrase ~= nil and payload.player == player then
		onOwnLine(payload.refused == true)
	end
	if payload.refused == true or not shown() then
		return
	end
	local from = payload.player
	if typeof(from) ~= "Instance" or not from:IsA("Player") then
		return
	end

	if payload.auto ~= nil then
		onAuto(from, payload)
		return
	end

	local phrase = CalloutConfig.Phrases[payload.phrase]
	if phrase then
		say(from.DisplayName, phrase.line)
		-- My own would be over my own head, where I cannot see it.
		if from ~= player then
			raise(signOf(from, true), phrase.label, CalloutConfig.ChipTime)
		end
	elseif typeof(payload.kind) == "string" and typeof(payload.position) == "Vector3" then
		local label = tostring(payload.label or "")
		say(from.DisplayName, CalloutConfig.line(payload.kind, label))
		local target = if typeof(payload.target) == "Instance" then payload.target else nil
		-- Nor on me: it would hang over my own view, and the caption has my name in it.
		local onMe = target ~= nil and target == player.Character
		if payload.kind ~= KIND.InTrouble and not onMe then
			local sign = signOf(from, false)
			sign.kind = payload.kind
			sign.position = payload.position
			sign.target = target
			sign.rise = if target then riseOf(target) else 0
			raise(sign, if label ~= "" then label else CalloutConfig.PlaceLabel, CalloutConfig.MarkTime)
			setPicture(sign, tostring(payload.glyph))
		end
	else
		return
	end

	if os.clock() >= state.quietUntil then
		UiSound.play(if phrase then CUE.Callout else CUE.Ping)
	end
end

local function clearSigns()
	for _, list in LISTS do
		for index = #list, 1, -1 do
			drop(list[index])
		end
	end
end

-- Everything of this player's own as well: the press, the wheel, whatever was waiting to go out.
local function clearAll()
	clearSigns()
	state.waiting = nil
	state.press = nil
	holdLook(false)
	CalloutWheel.clear()
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

--[[ SURVIVOR CALLOUTS in SETTINGS. A chip that is up as it is switched off goes at once, or the
     switch would look as if it did nothing. ]]
function CalloutController:setAutoEnabled(value: boolean)
	state.auto = value == true
	if not state.auto then
		for index = #chips, 1, -1 do
			if chips[index].auto then
				drop(chips[index])
			end
		end
	end
end

--[[ Pushed by OverlayController's cinematic switch, for a cutscene and for the
     end-of-round cards: everything goes at once, the wheel included. ]]
function CalloutController:setCinematic(value: boolean)
	state.cinematic = value == true
	if state.cinematic then
		clearAll()
	end
end

function CalloutController:init()
	local playerGui = player:WaitForChild("PlayerGui")
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Callouts"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Callouts
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	trove:add(gui)
	layer = ScaleLayer.new(gui, "Scaled")
	trove:add(CalloutWheel.build(playerGui))
end

function CalloutController:start()
	lifeline = Registry.find("LifelineController")
	waypoint = Registry.find("WaypointController")
	wave = Registry.find("WaveController")
	prompt = Registry.find("PromptController")
	overlay = Registry.find("OverlayController")
	hudController = Registry.find("HudController")
	input = Registry.find("InputController")
	if input and typeof(input.onBegan) == "function" then
		trove:add(input:onBegan(input.Action.Ping):connect(onPingBegan))
		trove:add(input:onEnded(input.Action.Ping):connect(onPingEnded))
	else
		warn("[CalloutController] no InputController; teammates' pings are drawn but none can be sent")
	end
	trove:connect(UserInputService.WindowFocusReleased, onPingDropped)
	trove:connect(UserInputService.TextBoxFocused, onPingDropped)

	trove:connect(Remotes.Event.Callout.OnClientEvent, onCallout)
	trove:connect(Remotes.Event.SurvivorStateChanged.OnClientEvent, function(payload: any)
		-- A new pin has the same pips.
		local pips = typeof(payload) == "table" and (DOWN[payload.state] or payload.state == STATE.Pinned)
		if pips and payload.player ~= player then
			state.quietUntil = os.clock() + PIPS
		end
	end)
	-- Nothing said in one round is about anything in the next, nor for the other side at half time.
	trove:connect(Remotes.Event.RoundEnded.OnClientEvent, clearAll)
	trove:connect(player:GetAttributeChangedSignal(PA.VersusRole), clearAll)
	trove:connect(Players.PlayerRemoving, function(other: Player)
		local row = signs[other]
		signs[other] = nil
		for _, sign in row or {} do
			drop(sign)
			sign.holder:Destroy()
		end
	end)

	trove:connect(RunService.RenderStepped, step)
end

function CalloutController:destroy()
	clearAll()
	trove:destroy()
end

Registry.register("CalloutController", CalloutController)

return CalloutController
