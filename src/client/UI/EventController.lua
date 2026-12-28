--!nonstrict
--[[
	EventController — the banner that says something is happening, and the rain.

	Two jobs, one file, because they are two halves of one moment: the server
	decides an event has started, and this is everything the player sees and
	hears about it.

	── THE BANNER SITS UNDER THE ROUND BLOCK ───────────────────────────────────
	Directly below the clock and the wave pips, because that is where a player
	already looks for "what is the state of this round". It asks WaveController
	for the height of that block rather than hard-coding one — the block reserves
	space for a modifier line whether or not the round has one, and a number
	copied from it here would be a number that stops matching the first time it
	changes.

	It holds for four seconds and goes. The event usually has not: the banner is
	the ANNOUNCEMENT, and what is happening afterwards is the weather, the dark
	and the noise. A permanent bar would be a HUD element competing with the
	thing it is describing.

	── AND THE BONUS STAYS ─────────────────────────────────────────────────────
	One event is not described by the sky. BONUS is a goal with a count and a
	clock, and there is nothing else on the screen to read either of them off, so
	its banner is a counter and it stays up until the event is over:

	    BONUS    12 / 36 INFECTED    0:41

	It gets no siren. The siren says something is coming for you, and this is
	something you may have if you want it: it is told by the sound a new
	objective makes, and by a pickup's when it is done.

	On a phone it does not stay. The strip under the clock is most of the top half
	there, and what is in it besides is the round's own: the objective line, which
	would step aside to make room, the light towers' card, the countdown, and the
	arrow, which fades wherever the strip reaches it (WaypointController). So
	there it comes up for the banner's four seconds at a time — as it starts, as
	each quarter of the count goes by, as it is done — and for the last ten
	seconds, and in a breather or where it would crowd the objective out it does
	not come up at all.

	── THE RAIN IS DRAWN HERE ──────────────────────────────────────────────────
	Because it has to be. Rain that reads is rain near the camera, and the camera
	is a client-side object — a server-side emitter would either be somewhere
	nobody is or one per player, which is the same thing done four times.

	So the SERVER decides it is raining and publishes that; this draws it. The
	client is told what is true and gets no say in it, which is the same split
	every other system here uses.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local EventConfig = require(Shared.Config.EventConfig)
local Device = require(Shared.Util.Device)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local ScaleLayer = require(script.Parent.ScaleLayer)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local Buses = require(script.Parent.Parent.Audio.Buses)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local TEXT = UITheme.TextSize
local GA = Attributes.Game
local ID = EventConfig.Id

local player = Players.LocalPlayer

--[[ Four seconds, as asked for, and it is the right number: long enough to read
     a short line twice and short enough that it is gone before the player has
     to decide whether to keep looking at it. ]]
local HOLD_SECONDS = 4
local FADE_SECONDS = 0.35

local BANNER_WIDTH = 300
local BANNER_HEIGHT = TEXT.Body + 14
local BANNER_ALPHA = 0.15
-- Either side of the event's name, on a phone too narrow for the whole banner. See wording.
local BANNER_PAD = 14

--[[ The bonus's counter. COUNTER_PAD and COUNTER_GAP are what is round its three
     pieces and between them where it is drawn as narrow as it goes (layCounter).
     A quarter of the count, and the last ten seconds, are when a phone shows it
     again; every screen turns the clock red for those ten, as the wave clock
     does for its own. COUNTER_POP is how far the number jumps as it moves. ]]
local COUNTER_PAD = 10
local COUNTER_GAP = 8
local COUNTER_QUARTERS = 4
local COUNTER_LAST = 10
local COUNTER_POP = 1.15
local COUNTER_DONE = "DONE"
--[[ How long the clock goes on standing still after a pause, at most, for the
     end stamp to be moved on by as long as the pause was. The director does that
     when it next looks, which is every half second (RandomEventDirector). ]]
local PAUSE_SETTLE = 1
-- RoundService's word for a wave being fought, in FL_WavePhase.
local FIGHTING = "Active"

--[[ Which events make it rain, and how hard. Fog is not here on purpose: fog is
     a grade on the sky and drawing particles for it as well would be the same
     idea said twice, once badly. ]]
local RAIN = table.freeze({
	[ID.HeavyRain] = 1.0,
	[ID.Thunderstorm] = 1.35,
})

--[[ The volume of rain above the camera, and how far up it starts. Over the top of
     the picture and no higher, because a drop costs the same on its way down to it,
     and wide enough that turning does not reveal an edge. ]]
local RAIN_HEIGHT = 22
local RAIN_SPREAD = 34

--[[
	Drops a second at full strength, and how much of that a small device gets.

	Nine hundred is a desktop number and it was being asked of every device in
	the game. A phone rendering nine hundred transparent, light-influenced quads
	a second — over the horde it is already drawing, in the weather event that
	also just dropped the light level — is the frame rate going, in a way that
	looks like the game breaking rather than like weather.

	Every other effect in this client already scales this way; see
	ImpactController and OutlineController, whose numbers these are modelled on.
	Rain reads as rain at a third of it, because the eye counts streaks rather
	than particles.
]]
local RAIN_RATE = 900
local RAIN_DEVICE_SCALE = Device.scale({ Mobile = 0.3, Tablet = 0.55 })
--[[ The most one emitter makes in a second, whatever it is asked for: Roblox's own
     limit, and a quarter of it on a phone or a tablet. All of the rain asked of one
     emitter was under half of it on a computer and a fifth of it on a tablet, so it
     is shared between as many as it takes. ]]
local RAIN_EMITTER_MOST = 400 * Device.scale({ Mobile = 0.25, Tablet = 0.25 })
--[[ It stops at a roof. The drops fall round the camera and through anything, and one
     of the maps is all indoors: with something to be seen over the camera, no new ones
     are made. How far up is looked, in studs, and how often, in seconds. ]]
local ROOF_HEIGHT = 200
local ROOF_INTERVAL = 0.2

local EventController = {}

local trove = Trove.new()

local gui: ScreenGui
local banner: Frame
local bannerLine: UIStroke
local bannerLabel: TextLabel
-- The counter's three pieces, in the same banner. See layCounter.
local counterWord: TextLabel
local counterCount: TextLabel
local counterClock: TextLabel
local counterPunch: UiMotion.Punch

local rainPart: BasePart? = nil
local rainEmitters: { ParticleEmitter } = {}
local rainConnection: RBXScriptConnection? = nil

local hideAt = 0

--[[ The bonus, while Workspace says there is one: what it asks for and how far
     the team has got, and how much of that the counter is showing. ]]
local bonus = {
	on = false,
	-- The job's id when it is one of the radio's jobs that is counted, else "". See counted.
	what = "",
	job = false,
	goal = "",
	count = -1,
	target = 0,
	done = false,
	-- The most the count can read, which is what its box is measured on.
	widest = "",
	-- Whether the counter is up, and on a phone when it goes away again. See stepBonus.
	up = false,
	upUntil = 0,
	-- The quarter of the count last passed, and the whole second last written.
	quarter = 0,
	second = -1,
	-- The end stamp the clock is on, and until when it waits for the next one. See stepBonus.
	endsAt = 0,
	stillUntil = 0,
}

-- ── the banner ──────────────────────────────────────────────────────────────

--[[
	Under everything already at the top of the screen, asked for rather than
	assumed.

	Two numbers, not one. The wave block's height is the obvious half — and on
	its own it puts the banner exactly where the boss bar draws, because that
	anchors to the same reserved top. A Tank and a random event overlapping is
	not a corner case either: the surge is gated to wave 3 and Tanks arrive at
	wave 5, so a banner over a boss health bar was going to happen in most
	rounds that saw both.

	TopStack settles it, and settles the other two cards that draw up here as
	well. The banner takes the last slot but the HUD's own warning on purpose: it
	comes and goes, and a transient card above the objective line and Campaign's
	would shove both of them down and back up again every time an event fired.
]]
local function bannerY(): number
	return TopStack.top("Event")
end

--[[ What the banner says of event `name`, and how wide that makes it. On the
     narrowest phones the pad's buttons stand either side of where the banner
     hangs, with less than its width between them, and the name is the half of it
     anybody has to read. ]]
local function wording(name: string): (string, number)
	local label = string.upper(name)
	local _, _, half = TouchLayout.stripFloor(TouchLayout.now())
	if half * 2 >= BANNER_WIDTH then
		return string.format("\240\159\154\168 RANDOM EVENT \240\159\154\168  %s", label), BANNER_WIDTH
	end
	return label, TouchLayout.textWidth(label, bannerLabel.TextSize, bannerLabel.Font) + BANNER_PAD * 2
end

-- How wide `label` draws `words`, rounded up to a whole pixel.
local function widthOf(label: TextLabel, words: string): number
	return math.ceil(TouchLayout.textWidth(words, label.TextSize, label.Font))
end

--[[ Lays the counter out, and says how wide that makes the banner. Its own width
     wherever the strip has that much: the word and the clock hold the two ends
     and the count its own place between them, so a second going by moves nothing
     but the clock. Between a phone's buttons it is as narrow as its pieces, with
     the count against the clock; and without the word on the narrowest, which
     the announcement has already said. Measured on the most the count can read,
     so it is one width for as long as it is up. ]]
local function layCounter(): number
	local _, _, half = TouchLayout.stripFloor(TouchLayout.now())
	local width, pad, worded = BANNER_WIDTH, BANNER_PAD, true
	local at = UDim2.fromScale(0.5, 0.5)
	if half * 2 < BANNER_WIDTH then
		local word = widthOf(counterWord, counterWord.Text) + COUNTER_GAP
		local count = widthOf(counterCount, bonus.widest)
		local clock = widthOf(counterClock, COUNTER_DONE)
		pad = COUNTER_PAD
		width = pad + count + COUNTER_GAP + clock + pad
		worded = width + word <= half * 2
		if worded then
			width += word
		end
		at = UDim2.new(1, -(pad + clock + COUNTER_GAP + count / 2), 0.5, 0)
	end
	counterWord.Visible = worded
	counterWord.Position = UDim2.new(0, pad, 0.5, 0)
	counterCount.Position = at
	counterClock.Position = UDim2.new(1, -pad, 0.5, 0)
	return width
end

--[[ Whether the counter would be in the way, which only a phone asks: in the
     break, whose countdown has the middle of the screen, and wherever the strip
     could not hold it and the objective line as well. The line is counted whether
     or not it is up, so the answer is the same before the counter comes and
     after. The banner that only names an event is gone before any of this
     matters, and does not ask. ]]
local function counterInTheWay(width: number): boolean
	local screen = TouchLayout.now()
	if not screen.short then
		return false
	end
	if Workspace:GetAttribute(GA.WavePhase) ~= FIGHTING then
		return true
	end
	local floor, shoulder, half = TouchLayout.stripFloor(screen)
	return not TopStack.fits("Event", BANNER_HEIGHT, width, floor, shoulder, half, "Objective")
end

--[[ What the banner has on it, "Name" or "Counter", or nil once it has faded out;
     and the event it is naming when that is what it has. ]]
local showing: string? = nil
local naming = ""

--[[ The banner at its width and in its slot, for as long as it is up: again
     whenever the strip or the screen moves under it, because a late joiner's
     stays for the whole of an event and the bonus's for everybody. Out of sight
     while it has stepped aside, which only a phone asks of it: for the HUD's own
     warning, where a boss bar leaves no room for both (HudController's
     placeNotice), and for the round's own lines when it is the counter. ]]
local function place()
	if not (banner and showing) then
		return
	end
	local counting = showing == "Counter"
	local width: number
	if counting then
		width = layCounter()
	else
		bannerLabel.Text, width = wording(naming)
	end
	banner.Size = UDim2.fromOffset(width, BANNER_HEIGHT)
	-- Aside before the claim, so a counter with no room for it never moves anything first.
	TopStack.stepAside("Event", "Counter", counting and counterInTheWay(width))
	TopStack.set("Event", BANNER_HEIGHT, width)
	banner.Position = UDim2.new(0.5, 0, 0, bannerY())
	banner.Visible = not TopStack.isAside("Event")
end

--[[ Moves on every time the banner is raised or taken down, so a fade that has
     been overtaken does not take down what came after it. ]]
local turn = 0

--[[ How much of the banner is there, 0 to 1, and the fade it is in the middle of.

     One number over its box, its line and its words, and not a CanvasGroup's: a
     group's words are drawn soft at low graphics quality, and a bonus has them up
     for a minute and a half. ]]
local level = { now = 0, from = 0, to = 0, at = 0 }

local function setLevel(value: number)
	level.now = value
	banner.BackgroundTransparency = 1 - (1 - BANNER_ALPHA) * value
	bannerLine.Transparency = 1 - value
	for _, piece in { bannerLabel, counterWord, counterCount, counterClock } do
		piece.TextTransparency = 1 - value
	end
end

local function fade(to: number)
	level.from, level.to, level.at = level.now, to, os.clock()
end

local function stepFade()
	if level.now ~= level.to then
		local along = UiMotion.ease.outQuad(UiMotion.alpha(os.clock() - level.at, FADE_SECONDS))
		setLevel(if along >= 1 then level.to else UiMotion.lerp(level.from, level.to, along))
	end
end

--[[ Puts `what` on the banner and fades it up: from nothing, or from wherever a
     fade had got to if it is the same thing back again. It stays until it is
     hidden; whoever wants it on a timer sets one after this. ]]
local function raise(what: string)
	turn += 1
	hideAt = 0
	local fresh = showing ~= what
	showing = what
	bannerLabel.Visible = what == "Name"
	for _, piece in { counterWord, counterCount, counterClock } do
		piece.Visible = what == "Counter"
	end
	place()
	if fresh then
		setLevel(0)
	end
	fade(1)
end

local function hide()
	hideAt = 0
	if not banner then
		return
	end
	turn += 1
	local mine = turn
	fade(0)
	task.delay(FADE_SECONDS, function()
		--[[ Only if nothing has claimed it since. A second event inside the fade
		     would otherwise be taken down by the first one's timer. ]]
		if banner and turn == mine then
			showing = nil
			banner.Visible = false
			TopStack.set("Event", 0)
			TopStack.stepAside("Event", "Counter", false)
		end
	end)
end

--[[ A sound of the banner's, heard only while the banner can be seen, as this screen
     goes away with the HUD. Under the main menu it is somebody else's round, and a
     siren there warned of something no word on the screen explained. ]]
local function cue(definition: any)
	if gui.Enabled then
		UiSound.play(definition)
	end
end

--[[ Whether this client has already captioned an event it arrived in the middle
     of. One caption per client per session start, so the mid-event notice cannot
     re-fire every time the attribute is touched. ]]
local joinedDuring = false

local function show(name: string)
	if not banner then
		return
	end
	naming = name
	raise("Name")

	--[[ An absolute deadline rather than a delayed call, so a second event
	     landing inside the first one's four seconds simply moves the deadline
	     instead of leaving two timers racing to hide the same frame. ]]
	hideAt = os.clock() + HOLD_SECONDS
end

-- ── the bonus ───────────────────────────────────────────────────────────────

-- Keeps the counter up on a phone for a banner's length from now. See stepBonus.
local function hold()
	bonus.upUntil = os.clock() + HOLD_SECONDS
end

--[[ What there is to count, or nil: what the radio asks for in Classic (Events/JobService), by its id, or the bonus. The
     two never run together, and a job goes first. The counter below is the same for both, and is called the bonus's in
     what follows because that was here first. ]]
local function counted(): string?
	local job = Workspace:GetAttribute(GA.JobId)
	if typeof(job) == "string" and job ~= "" then
		return job
	end
	return if Workspace:GetAttribute(GA.EventId) == ID.BonusObjective then "" else nil
end

-- The attributes that say how far it is: the goal, the count, the target and the end.
local COUNTS = table.freeze({
	job = table.freeze({ GA.JobNoun, GA.JobCount, GA.JobTarget, GA.JobEndsAt }),
	bonus = table.freeze({ GA.EventGoal, GA.EventCount, GA.EventTarget, GA.EventEndsAt }),
})

--[[ What Workspace says of the bonus, onto the counter. Called when any of it
     changes, so it writes the count once per change and never on a clock. ]]
local function readBonus()
	if not bonus.on then
		return
	end
	local from = if bonus.job then COUNTS.job else COUNTS.bonus
	local goal = Workspace:GetAttribute(from[1])
	local count = tonumber(Workspace:GetAttribute(from[2])) or 0
	local target = tonumber(Workspace:GetAttribute(from[3])) or 0
	if bonus.job then
		counterWord.Text = tostring(Workspace:GetAttribute(GA.JobName) or "")
	end
	if typeof(goal) ~= "string" or goal == "" or target <= 0 then
		-- The event and its numbers are separate attributes; the rest are on their way.
		return
	end
	if goal ~= bonus.goal or target ~= bonus.target then
		bonus.goal = goal
		bonus.target = target
		bonus.count = -1
		bonus.widest = string.format("%d / %d %s", target, target, goal)
	end
	if count == bonus.count then
		return
	end

	--[[ The first number is where this client came in, whether that is the start or
	     the middle of it: nothing has just happened, so nothing jumps. ]]
	local first = bonus.count < 0
	bonus.count = count
	counterCount.Text = string.format("%d / %d %s", count, target, goal)
	local quarter = math.floor(count * COUNTER_QUARTERS / target)
	if first or quarter > bonus.quarter then
		hold()
	end
	bonus.quarter = quarter
	bonus.second = -1
	if not first then
		-- Nothing under Reduce Motion: the number changes and stays where it is.
		counterPunch:kick(COUNTER_POP)
	end
	if count >= target and not bonus.done then
		bonus.done = true
		if not first then
			cue(AudioConfig.UI.Pickup)
		end
	end
end

--[[
	One frame of the bonus: whether the counter is up, and what its clock says.

	A phone has it for as long as `hold` last said, and through the last ten
	seconds; every other screen has it from start to finish. The clock is the
	event's own end stamp, which the server moves on once a pause is over, so
	from the start of one until that has come it stands still, instead of running
	down behind the menu. It is written once a second, and says DONE from the
	moment the count is.
]]
local function stepBonus(dt: number)
	counterPunch:step(dt)
	if not bonus.on or bonus.target <= 0 then
		return
	end
	local endsAt = tonumber(Workspace:GetAttribute(if bonus.job then GA.JobEndsAt else GA.EventEndsAt)) or 0
	if Workspace:GetAttribute(GA.Paused) == true then
		bonus.stillUntil = os.clock() + PAUSE_SETTLE
	end
	if bonus.second >= 0 and endsAt == bonus.endsAt and os.clock() < bonus.stillUntil then
		return
	end
	bonus.endsAt = endsAt
	local left = math.max(endsAt - Workspace:GetServerTimeNow(), 0)
	local last = left <= COUNTER_LAST

	local wanted = not TouchLayout.now().short or bonus.done or last or os.clock() < bonus.upUntil
	if wanted ~= bonus.up then
		bonus.up = wanted
		if wanted then
			raise("Counter")
		else
			hide()
		end
	end

	local second = if bonus.done then 0 else math.ceil(left)
	if second == bonus.second then
		return
	end
	bonus.second = second
	counterClock.Text = if bonus.done
		then COUNTER_DONE
		else string.format("%d:%02d", second // 60, second % 60)
	counterClock.TextColor3 = if bonus.done
		then COLOR.Accent
		elseif last then COLOR.Danger
		else COLOR.TextSecondary
end

--[[ Whether the bonus is running, off FL_EventId, so a player who drops in
     halfway through has its counter as well. Neither half does anything the
     second time. ]]
local function setBonus(what: string?)
	local on = what ~= nil
	if bonus.on == on and (not on or bonus.what == what) then
		return
	end
	bonus.on = on
	bonus.what = what or ""
	bonus.job = on and what ~= ""
	counterWord.Text = "BONUS"
	bonus.goal = ""
	bonus.count = -1
	bonus.target = 0
	bonus.quarter = 0
	bonus.second = -1
	bonus.done = false
	if on then
		readBonus()
	elseif bonus.up then
		bonus.up = false
		if showing == "Counter" then
			hide()
		end
	end
end

-- ── the rain ────────────────────────────────────────────────────────────────

local function stopRain()
	if rainConnection then
		rainConnection:Disconnect()
		rainConnection = nil
	end
	for _, emitter in rainEmitters do
		--[[ Rate to zero rather than destroyed immediately: the drops already in
		     the air finish falling, and rain that vanishes mid-screen is worse
		     than rain that eases off. ]]
		emitter.Rate = 0
	end
	local part = rainPart
	rainPart = nil
	table.clear(rainEmitters)
	if part then
		task.delay(2, function()
			part:Destroy()
		end)
	end
end

-- Whether something is over `eye`. What cannot be seen (a map's own lid) does not count.
local function underRoof(eye: Vector3): boolean
	local bodies: { Instance } = {}
	for _, other in Players:GetPlayers() do -- a helmet is no roof, one's own or whoever's eyes these are
		if other.Character then
			table.insert(bodies, other.Character)
		end
	end
	local params = RaycastUtil.excluding(bodies)
	for _ = 1, 4 do
		local hit = Workspace:Raycast(eye, Vector3.yAxis * ROOF_HEIGHT, params)
		if not hit then
			return false
		elseif hit.Instance.Transparency < 0.9 then
			return true
		end
		params:AddToFilter(hit.Instance)
	end
	return false
end

local function startRain(strength: number)
	stopRain()

	local camera = Workspace.CurrentCamera
	if not camera then
		--[[ No camera yet. Refused rather than parented to nil, which would have
		     made an orphan part and then thrown on the signal below — and this is
		     genuinely reachable, because a client can be told it is raining
		     before its camera exists. The state listener re-runs and rain starts
		     on the next change. ]]
		return
	end

	local part = Instance.new("Part")
	part.Name = "FL_Rain"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(RAIN_SPREAD, 1, RAIN_SPREAD)
	--[[ Parented to the camera, so it is drawn for this player and replicates to
	     nobody. A Part in Workspace would be a Part every other client also has
	     to stream. ]]
	part.Parent = camera

	local rate = RAIN_RATE * strength * RAIN_DEVICE_SCALE
	local share = math.ceil(rate / RAIN_EMITTER_MOST)
	for _ = 1, share do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "Drops"
		--[[ Roblox's own glint, which is what an emitter has anyway: pulled out this
		     long it is a pale line, bright in the middle and thin at both ends. ]]
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(Color3.fromRGB(176, 190, 202))
		--[[ Long and thin: a raindrop at speed is a streak, and a round particle
		     falling fast reads as snow. Squash is how much taller than Size a drop is
		     drawn and how much narrower, less one, so this is a stud and a quarter by
		     a twelfth. At the fourteen it had, a drop was a third of a pixel wide
		     ten studs away, and it rained without anybody seeing it. ]]
		emitter.Size = NumberSequence.new(0.32)
		emitter.Squash = NumberSequence.new(3)
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.1, 0.4),
			NumberSequenceKeypoint.new(0.85, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		})
		-- Down past the feet of whoever is looking, and no further.
		emitter.Lifetime = NumberRange.new(0.38, 0.5)
		emitter.Speed = NumberRange.new(78, 96)
		emitter.SpreadAngle = Vector2.new(4, 4)
		emitter.Rate = rate / share
		emitter.Acceleration = Vector3.new(0, -40, 0)
		emitter.LightEmission = 0.25
		emitter.LightInfluence = 1
		emitter.Rotation = NumberRange.new(0, 0)
		emitter.ZOffset = 1
		--[[ Straight down. The emitter is aimed by the PART's orientation, and the
		     part is re-aimed every frame below so the rain keeps falling downward
		     however the camera is pointed. ]]
		emitter.EmissionDirection = Enum.NormalId.Bottom
		emitter.Parent = part
		table.insert(rainEmitters, emitter)
	end

	rainPart = part

	--[[
		The rain's own sound. Its row had no id for a long time and has none again if
		Roblox refuses the recording, and then rain is silent: a wrong loop running
		for two minutes is worse than none.

		On the rain part, so it rides the camera and is the same volume wherever
		the player is standing. Weather is not a thing you can walk away from,
		but it can be turned down: the menu takes in only what is under
		SoundService, so this one joins the AMBIENCE group by hand.
	]]
	local loop = AudioConfig.Event.RainLoop
	if loop.id ~= "" then
		local sound = Instance.new("Sound")
		sound.Name = "FL_RainLoop"
		sound.SoundId = loop.id
		sound.Volume = loop.volume * strength * Buses:join(sound, "Ambience")
		sound.Looped = true
		sound.Parent = part
		sound:Play()
	end

	--[[
		Follows the camera in POSITION only, never in rotation: rain that inherits
		the camera's pitch falls sideways the moment you look up.

		On RenderStepped rather than on the camera's own CFrame signal, and
		re-parented every frame if the camera has changed. Both are the same bug:
		Workspace.CurrentCamera is REPLACED, not moved, when a character
		respawns — so a connection bound to the old one stops firing and a part
		parented to it is destroyed with it, and the rain quietly stops halfway
		through an event with nothing in the log. Reading the camera fresh each
		frame is the only version that survives that.
	]]
	local lookAt = 0
	rainConnection = RunService.RenderStepped:Connect(function()
		--[[ `rainPart ~= part` means this connection belongs to rain that has
		     already been replaced. stopRain disconnects before it destroys, so
		     this should not happen — and checking is a compare, while being wrong
		     is a write to a destroyed instance. ]]
		local current = Workspace.CurrentCamera
		if not current or rainPart ~= part then
			return
		end
		if part.Parent ~= current then
			part.Parent = current
		end
		local eye = current.CFrame.Position
		part.CFrame = CFrame.new(eye + Vector3.new(0, RAIN_HEIGHT, 0))
		local now = os.clock()
		if now >= lookAt then
			lookAt = now + ROOF_INTERVAL
			local open = not underRoof(eye)
			for _, emitter in rainEmitters do
				emitter.Enabled = open
			end
		end
	end)
end

-- ── reacting to the server ──────────────────────────────────────────────────

-- An event that has no banner and no siren, because what happens says it (EventConfig's `quiet`).
local function isQuiet(id: any): boolean
	local definition = EventConfig.get(id)
	return definition ~= nil and definition.quiet == true
end

-- HudController's answer: false while a menu has the screen or a card that takes all of it is up.
local function hudShown(): boolean
	local hud = Registry.find("HudController")
	if hud and typeof(hud.isVisible) == "function" then
		local ok, shown = pcall(hud.isVisible, hud)
		return not ok or shown ~= false
	end
	return true
end

--[[
	Reads the published state rather than the banner's remote, so a player who
	joins into an event already running gets its rain — the banner is a moment
	they missed and the weather is a fact they are standing in.

	AND NOW ALSO ITS NAME. Three attributes are published for exactly this
	reason, and the docblock over them in Attributes.lua says so: "a client that
	joins mid-event has to be able to see it". Only the first was ever read. So a
	player who joined during a storm got the rain, was told nothing about why,
	and the two attributes carrying the answer were write-only — a promise made
	in the contract and kept nowhere.

	The banner is still a MOMENT for the people who were here: the remote plays
	the siren and fades it after four seconds. A joiner gets the same banner with
	no siren, because nothing just happened to them; it is a caption on a thing
	already in progress, and it holds until the event's own end stamp rather than
	on the four-second timer.
]]
local function refreshWorld()
	local id = Workspace:GetAttribute(GA.EventId)
	local strength = if typeof(id) == "string" then RAIN[id] else nil
	if strength then
		if not rainPart then
			startRain(strength)
		end
	elseif rainPart then
		stopRain()
	end

	setBonus(counted())
	if bonus.on then
		-- Its banner says all of this and more, to a joiner and to everybody else.
		return
	end

	local live = typeof(id) == "string" and id ~= "" and not isQuiet(id)
	if not live then
		--[[ The event ended while we were in it. The banner may still be up on
		     its own timer, and that is fine — it is describing something that
		     just stopped, which is worth the last second of reading. ]]
		return
	end

	--[[ Only for somebody who did NOT get the remote. joinedDuring is set once,
	     the first time this sees a live event it has no banner for, so a player
	     who was here all along is never captioned about an event they watched
	     arrive. ]]
	if joinedDuring or banner == nil or showing then
		return
	end
	joinedDuring = true

	local name = Workspace:GetAttribute(GA.EventName)
	if typeof(name) ~= "string" or name == "" then
		return
	end
	show(name)

	--[[ Held to the event's real end rather than the banner's four seconds,
	     because this is a caption on a state rather than an announcement of a
	     change. An absent or past stamp falls back to the ordinary timer, which
	     show() has already set. ]]
	local endsAt = tonumber(Workspace:GetAttribute(GA.EventEndsAt))
	if endsAt then
		local remaining = endsAt - Workspace:GetServerTimeNow()
		if remaining > 0 then
			hideAt = os.clock() + remaining
		end
	end
end

function EventController:init()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Event"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	--[[ The HUD's layer. It belongs with the round block it sits under, and above
	     that is where the menus live — a banner that drew over the pause menu
	     would be a banner nobody could get away from. ]]
	gui.DisplayOrder = UITheme.DisplayOrder.Hud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	local layer = ScaleLayer.new(gui, "Scaled")

	banner = Widgets.frame(layer, "Banner", COLOR.Panel, BANNER_ALPHA)
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, bannerY())
	banner.Size = UDim2.fromOffset(BANNER_WIDTH, BANNER_HEIGHT)
	banner.Visible = false
	bannerLine = Widgets.edge(banner, UITheme.Shape.Row, COLOR.Warning)

	bannerLabel = Widgets.label(banner, "Text", FONT.Heading, TEXT.Body, COLOR.Warning)
	bannerLabel.Size = UDim2.fromScale(1, 1)
	bannerLabel.TextXAlignment = Enum.TextXAlignment.Center
	bannerLabel.TextYAlignment = Enum.TextYAlignment.Center
	bannerLabel.Text = ""

	--[[ The counter, on the same banner and hidden until there is a bonus. The
	     clock is in the numbers' own face, whose digits are all one width, so it
	     does not shuffle as it runs. ]]
	counterWord = Widgets.label(banner, "BonusWord", FONT.Heading, TEXT.Body, COLOR.Accent)
	counterWord.AnchorPoint = Vector2.new(0, 0.5)
	counterWord.Size = UDim2.new(0, 60, 1, 0)
	counterWord.Text = "BONUS"
	counterCount = Widgets.label(banner, "BonusCount", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	counterCount.AnchorPoint = Vector2.new(0.5, 0.5)
	counterCount.Size = UDim2.fromScale(1, 1)
	counterCount.TextXAlignment = Enum.TextXAlignment.Center
	counterClock = Widgets.label(banner, "BonusClock", FONT.Numeric, TEXT.Body, COLOR.TextSecondary)
	counterClock.AnchorPoint = Vector2.new(1, 0.5)
	counterClock.Size = UDim2.new(0, 60, 1, 0)
	counterClock.TextXAlignment = Enum.TextXAlignment.Right
	for _, piece in { counterWord, counterCount, counterClock } do
		piece.Visible = false
	end
	local scale = Instance.new("UIScale")
	scale.Parent = counterCount
	counterPunch = UiMotion.Punch.new(scale)
	setLevel(0)
end

function EventController:start()
	--[[ A Tank can arrive during the banner's four seconds, and the boss bar
	     opening above it moves everything below. Without this the banner would
	     stay where it was posted and the bar would be drawn through it. ]]
	trove:add(TopStack.onChanged(place))
	trove:add(TouchLayout.onChanged(place))

	trove:connect(Remotes.Event.RandomEvent.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" or typeof(payload.name) ~= "string" then
			return
		end
		if isQuiet(payload.id) then
			return
		end
		if payload.id == ID.BonusObjective then
			-- Something to win, not something coming: no siren, and its banner is the counter's.
			cue(AudioConfig.UI.ObjectiveChange)
			refreshWorld()
			return
		end
		show(payload.name)
		-- The surge comes with a howl of its own.
		if payload.siren ~= false then
			cue(AudioConfig.Event.Siren)
		end
		refreshWorld()
	end)

	--[[ The state, which is what a joiner reads and what an ending event
	     clears. The banner's remote only ever fires for people who were here. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.EventId), refreshWorld)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.JobId), refreshWorld)
	for _, name in
		{ GA.EventGoal, GA.EventCount, GA.EventTarget, GA.JobName, GA.JobNoun, GA.JobCount, GA.JobTarget }
	do
		trove:connect(Workspace:GetAttributeChangedSignal(name), readBonus)
	end
	-- A wave ending or starting is what a phone's counter makes way for. See counterInTheWay.
	trove:connect(Workspace:GetAttributeChangedSignal(GA.WavePhase), place)

	--[[ One timer for the banner rather than a delayed call per event. See
	     `show`: a deadline can be moved and a scheduled call cannot be
	     un-scheduled. The bonus's clock is on the same one. ]]
	trove:connect(RunService.Heartbeat, function(dt: number)
		if hideAt > 0 and os.clock() >= hideAt then
			-- An event that ran beside a job has had its name read: the job's counter comes back.
			if bonus.on and bonus.up then
				raise("Counter")
			else
				hide()
			end
		end
		stepBonus(dt)
		stepFade()
		--[[ With the HUD, which goes away for a menu and for a card that takes the
		     whole screen. Four seconds of a banner under either of those was
		     nothing; a minute and a half of one is. ]]
		local shown = hudShown()
		if gui.Enabled ~= shown then
			gui.Enabled = shown
		end
	end)

	refreshWorld()
end

function EventController:destroy()
	trove:destroy()
	stopRain()
	if gui then
		gui:Destroy()
	end
end

Registry.register("EventController", EventController)

return EventController
