--!strict
--[[
	MenuOutside — what the safe room hears through its walls while the menu sits
	idle, and the dust that comes down when something heavy walks overhead.

	── MOSTLY YOU HEAR IT ──────────────────────────────────────────────────────
	About once a minute, on the menu's root page, one far-off thing: groaning,
	somebody trying the door, the horde a few streets away, glass breaking, a
	radio warning. Each is one row of AudioConfig.MenuOutside, the sound and its
	caption together, so the two can never drift apart. Nothing here draws a
	word: the caption goes back to UI/MenuCinema, which types it into the
	subtitle line it already owns, and on a screen with no subtitle line (a
	phone) the sound is heard alone.

	The heavy row, footsteps overhead, is the one event anybody sees: the bulb
	in the photograph dips twice and a few specks of dust fall out from under
	the letterbox's top bar. It is the first event of every session, so a player
	who sits still sees it once, and one in eight after that.

	The rest come out of a shuffle bag, so all eight are heard before any is
	heard again, and a fresh bag never opens on the one that closed the last.

	── WHEN IT IS ALLOWED TO PLAY ──────────────────────────────────────────────
	Not decided here. MenuCinema knows the page, the countdown and the intro, and
	asks the vote and the panels; it passes the answer in as `quiet`. This keeps
	only the clock:

	    reset()        the first event OutsideFirstMin..Max from now
	    an event       the next OutsideGapMin..Max after it
	    due and quiet  asks again in OutsideDefer

	An event is never played on the step that makes it due. wantsGates() turns
	true that frame, MenuCinema asks its questions on the next, and only then can
	anything be heard, so the slow questions (a dozen pcalls about panels) are
	never asked on a frame with nothing waiting on the answer.

	With a subtitle line on screen a due event also waits for the line's next
	change, and MenuCinema calls fire() for it there: the caption and its sound
	arrive together. Without one it plays by itself in step().

	── ITS OWN SOUNDS ──────────────────────────────────────────────────────────
	Not UiSound, which keeps one Sound per asset, shared with the in-round cues
	cut from the same sample, and can neither stop one nor fade it. Here every
	row has a Sound of its own under SoundService, in the group AMBIENCE turns
	(Audio/Buses), made when the row is picked: the wait before it is due is the
	time its sample has to load. One that has still not loaded LOAD_GRACE after it
	was played is dropped, because a groan that arrives ten seconds late is a groan
	about nothing.

	A row with `length` and `fadeOut` runs that long and fades over the last of
	it, off step's clock. hush() is a tween instead, because two of the things
	that ask for one, the vote opening and the menu closing, are exactly when
	the menu stops stepping this.

	── AND THE GENERATOR ───────────────────────────────────────────────────────
	boot() plays the cold open's first sound, a generator catching just before
	the bulb does. It is not one of the events: no gate applies to it, and it
	does not move the clock.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	No dust and no dips (MenuBackdrop refuses a blink then as well). The sounds
	play: a sound is not motion.

	No loop of its own: MenuCinema builds the one instance and steps it. At rest
	a step is one comparison of two clocks.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)
local Buses = require(script.Parent.Parent.Audio.Buses)

local COLOR = UITheme.Color
local OUTBREAK = UITheme.Outbreak
local ROWS = AudioConfig.MenuOutside

-- The session's first event, and the cold open's own sound.
local FIRST = "Overhead"
local GENERATOR = "Generator"
--[[ How long a sound that was asked to play may take to load before it is
     dropped, and how long before one that says it is not playing is believed:
     the engine starts a sound a moment after it is asked to. In seconds. ]]
local LOAD_GRACE = 2
local START_GRACE = 0.25

local HUSH_INFO = TweenInfo.new(OUTBREAK.OutsideHush, Enum.EasingStyle.Linear)

--[[ Every row the menu may hear by itself, in a fixed order for the shuffle to
     start from. A row whose sample has not been picked yet is left out: a
     caption for a sound nobody can hear is a lie. ]]
local AMBIENT: { string } = table.freeze((function(): { string }
	local names = {}
	for name, row in ROWS do
		if not row.boot and AudioConfig.pickId(row.cue) ~= "" then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end)())

-- The sound in the air.
type Playing = {
	sound: Sound,
	row: AudioConfig.OutsideRow,
	-- This module's clock when it was played.
	at: number,
	-- The knock that comes again: when, on the same clock.
	againAt: number?,
}

-- One speck of dust. Everything but the frame is rolled as its fall is set up.
type Speck = {
	frame: Frame,
	-- Seconds into the heavy event before it falls.
	start: number,
	-- Where it falls from, as a share of the width, and how far it drifts.
	x: number,
	drift: number,
	-- How far it falls, in how long, and how faint it starts.
	fall: number,
	time: number,
	faint: number,
	falling: boolean,
}

local MenuOutside = {}
MenuOutside.__index = MenuOutside

export type MenuOutside = typeof(setmetatable(
	{} :: {
		specks: { Speck },
		random: Random,
		sounds: { [string]: Sound },
		playing: Playing?,
		hushing: Tween?,
		-- Seconds this has been stepped, which is what everything below is measured on.
		clock: number,
		nextAt: number,
		-- The event picked for nextAt, and whether its time has come.
		nextName: string?,
		due: boolean,
		-- What is left of the shuffle, and the last event that played.
		bag: { string },
		last: string?,
		-- When the heavy event's sound started; -1 with none under way.
		heavyAt: number,
		nextDip: number,
		-- Dust still to finish falling.
		dust: number,
		-- Where the dust comes out from: the letterbox's top bar, in reference px.
		topBar: number,
	},
	MenuOutside
))

-- ── small helpers ───────────────────────────────────────────────────────────

-- The row's own Sound, made the first time the row is picked.
local function soundFor(self: MenuOutside, name: string): Sound
	local sound = self.sounds[name]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = "FL_MenuOutside"
		self.sounds[name] = sound
	end
	sound.SoundId = AudioConfig.pickId(ROWS[name].cue)
	if sound.Parent == nil then
		-- In AMBIENCE's group before it has a parent, or the menu takes it for an effect.
		Buses:join(sound, "Ambience")
		sound.Parent = SoundService
	end
	return sound
end

--[[ The next event: Overhead first in a session, then the bag, filled and
     shuffled again whenever it runs out. ]]
local function pick(self: MenuOutside): string?
	if self.last == nil and table.find(AMBIENT, FIRST) then
		return FIRST
	end
	local bag = self.bag
	if #bag == 0 then
		for _, name in AMBIENT do
			table.insert(bag, name)
		end
		self.random:Shuffle(bag)
		-- Taken from the end, so the end is what must not repeat the last one.
		if #bag > 1 and bag[#bag] == self.last then
			bag[1], bag[#bag] = bag[#bag], bag[1]
		end
	end
	return table.remove(bag)
end

--[[ Sets the clock for the next event, and picks it now so its sample can load
     while it waits. One already picked and never heard keeps its turn. ]]
local function schedule(self: MenuOutside, soonest: number, latest: number)
	self.due = false
	self.nextAt = self.clock + self.random:NextNumber(soonest, latest)
	local name = self.nextName or pick(self)
	self.nextName = name
	if name then
		soundFor(self, name)
	end
end

-- Nothing more to come of the heavy event, and every speck out of sight.
local function settle(self: MenuOutside)
	self.heavyAt = -1
	if self.dust > 0 then
		self.dust = 0
		for _, speck in self.specks do
			speck.falling = false
			speck.frame.Visible = false
		end
	end
end

--[[ The heavy event: every random number its dust needs, drawn here, so a frame
     of falling is arithmetic and two writes. ]]
local function heavy(self: MenuOutside)
	settle(self)
	if UiMotion.isReduced() then
		return
	end
	self.heavyAt = self.clock
	self.nextDip = 1
	local random = self.random
	local count = #self.specks
	self.dust = count
	for index, speck in self.specks do
		local along = if count > 1 then (index - 1) / (count - 1) else 0
		speck.start = OUTBREAK.DustAt + along * OUTBREAK.DustStagger
		speck.x = random:NextNumber(OUTBREAK.DustLeft, OUTBREAK.DustRight)
		speck.drift = random:NextNumber(-OUTBREAK.DustDrift, OUTBREAK.DustDrift)
		speck.fall = random:NextNumber(OUTBREAK.DustFallMin, OUTBREAK.DustFallMax)
		speck.time = random:NextNumber(OUTBREAK.DustTimeMin, OUTBREAK.DustTimeMax)
		speck.faint = random:NextNumber(OUTBREAK.DustTransparencyMin, OUTBREAK.DustTransparencyMax)
		speck.falling = true
		local size = random:NextInteger(OUTBREAK.DustSizeMin, OUTBREAK.DustSizeMax)
		speck.frame.Size = UDim2.fromOffset(size, size)
	end
end

--[[ Plays a row from its start, over whatever was in the air, and returns its
     caption. ]]
local function play(self: MenuOutside, name: string): string
	local row = ROWS[name]
	if not row then
		return ""
	end
	self:hush(true)
	local cue = row.cue
	local sound = self.sounds[name] or soundFor(self, name)
	sound.Volume = cue.volume
	sound.PlaybackSpeed = self.random:NextNumber(cue.pitchMin, cue.pitchMax)
	sound.TimePosition = 0
	sound:Play()
	self.playing = {
		sound = sound,
		row = row,
		at = self.clock,
		againAt = if row.again then self.clock + row.again else nil,
	}
	if row.heavy then
		heavy(self)
	end
	return row.caption
end

--[[ The sound in the air, this frame: the second knock, the fade at the end of
     a trimmed one, and letting go of one that has finished or never loaded. ]]
local function stepSound(self: MenuOutside)
	local playing = self.playing
	if not playing then
		return
	end
	local sound = playing.sound
	local since = self.clock - playing.at
	if since >= LOAD_GRACE and not sound.IsLoaded then
		self:hush(true)
		return
	end
	if playing.againAt then
		if self.clock >= playing.againAt then
			playing.againAt = nil
			sound.TimePosition = 0
			sound:Play()
		end
		return
	end
	local cue = playing.row.cue
	local length = cue.length
	if not length then
		-- Played whole: over when the sample is.
		if since >= START_GRACE and sound.IsLoaded and not sound.IsPlaying then
			self.playing = nil
		end
		return
	end
	local left = length - since
	local fade = cue.fadeOut or 0
	if left <= 0 then
		self:hush(true)
	elseif left < fade then
		sound.Volume = cue.volume * left / fade
	end
end

--[[ The heavy event, this frame: the bulb's two dips, asked of MenuBackdrop
     (the photograph's only writer) as each comes round, and the dust. ]]
local function stepHeavy(self: MenuOutside)
	if self.heavyAt < 0 then
		return
	end
	local since = self.clock - self.heavyAt
	local dip = OUTBREAK.Dips[self.nextDip]
	if dip and since >= dip[1] then
		self.nextDip += 1
		local backdrop = Registry.find("MenuBackdrop")
		if backdrop and typeof(backdrop.blink) == "function" then
			pcall(backdrop.blink, backdrop, dip[2], dip[3], true)
		end
	end

	for _, speck in self.specks do
		local fallen = since - speck.start
		if not speck.falling or fallen < 0 then
			continue
		end
		local frame = speck.frame
		if fallen >= speck.time then
			speck.falling = false
			self.dust -= 1
			frame.Visible = false
			continue
		end
		local along = fallen / speck.time
		frame.Position = UDim2.new(
			speck.x,
			speck.drift * along,
			0,
			self.topBar - OUTBREAK.DustFrom + speck.fall * UiMotion.ease.inQuad(along)
		)
		local fade = UiMotion.alpha(along - OUTBREAK.DustFadeFrom, 1 - OUTBREAK.DustFadeFrom)
		frame.BackgroundTransparency = speck.faint + (1 - speck.faint) * fade
		if not frame.Visible then
			frame.Visible = true
		end
	end
	if self.dust <= 0 and OUTBREAK.Dips[self.nextDip] == nil then
		self.heavyAt = -1
	end
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[ Builds the dust in `container`, every speck hidden: MenuCinema's Outside
     frame, which draws over the photograph and under the letterbox. `touch`
     asks for a phone's handful; left out, a touch screen with no mouse. ]]
function MenuOutside.new(container: Frame, touch: boolean?): MenuOutside
	local few = if touch ~= nil
		then touch
		else UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local specks: { Speck } = {}
	for index = 1, if few then OUTBREAK.DustCountTouch else OUTBREAK.DustCount do
		local frame = Instance.new("Frame")
		frame.Name = "Dust" .. index
		frame.AnchorPoint = Vector2.new(0.5, 0)
		frame.BackgroundColor3 = COLOR.TextDim
		frame.BorderSizePixel = 0
		frame.Visible = false
		frame.Parent = container
		table.insert(specks, {
			frame = frame,
			start = 0,
			x = 0,
			drift = 0,
			fall = 0,
			time = 1,
			faint = 1,
			falling = false,
		})
	end

	local self: MenuOutside = setmetatable({
		specks = specks,
		random = Random.new(),
		sounds = {},
		playing = nil,
		hushing = nil,
		clock = 0,
		nextAt = 0,
		nextName = nil,
		due = false,
		bag = {},
		last = nil,
		heavyAt = -1,
		nextDip = 1,
		dust = 0,
		topBar = 0,
	}, MenuOutside) :: any
	-- The generator is wanted within seconds of the client starting: loading from now.
	if ROWS[GENERATOR] then
		soundFor(self, GENERATOR)
	end
	schedule(self, OUTBREAK.OutsideFirstMin, OUTBREAK.OutsideFirstMax)
	return self
end

-- Where the dust starts: just above the top bar's inner edge, in reference px.
function MenuOutside.layout(self: MenuOutside, topBar: number)
	self.topBar = topBar
end

--[[ One frame. `quiet` is MenuCinema's answer to whether anything may be heard
     now, `captioned` whether a subtitle line is on screen to carry a caption;
     with one, a due event waits for fire(). ]]
function MenuOutside.step(self: MenuOutside, dt: number, quiet: boolean, captioned: boolean)
	self.clock += dt
	stepSound(self)
	stepHeavy(self)
	if self.clock < self.nextAt or self.nextName == nil then
		return
	end
	if not self.due then
		-- Its time has come. The gates are asked before the next step: see the header.
		self.due = true
	elseif quiet then
		self.due = false
		self.nextAt = self.clock + OUTBREAK.OutsideDefer
	elseif not captioned then
		self:fire()
	end
end

--[[ Whether MenuCinema has to know about the vote and the panels just now: an
     event is waiting, or a sound is in the air that one of them would hush. ]]
function MenuOutside.wantsGates(self: MenuOutside): boolean
	return self.due or self.playing ~= nil
end

-- Whether an event is waiting for a caption's turn.
function MenuOutside.isDue(self: MenuOutside): boolean
	return self.due
end

--[[ Plays the event that is due and starts the wait for the one after it.
     Returns its caption, "" when there is nothing to play. ]]
function MenuOutside.fire(self: MenuOutside): string
	local name = self.nextName
	if not name then
		return ""
	end
	self.nextName = nil
	self.last = name
	local caption = play(self, name)
	schedule(self, OUTBREAK.OutsideGapMin, OUTBREAK.OutsideGapMax)
	return caption
end

-- The cold open's generator, and its caption. Outside every gate and the clock.
function MenuOutside.boot(self: MenuOutside): string
	return play(self, GENERATOR)
end

--[[ Whether the generator is what is being heard now. A page change does not
     hush it, and its caption is only worth showing while it runs. ]]
function MenuOutside.isBooting(self: MenuOutside): boolean
	local playing = self.playing
	return playing ~= nil and playing.row.boot == true and playing.sound.IsLoaded
end

--[[ Lets go of whatever is in the air over OutsideHush, or at once with `now`,
     and of everything still to come of it: the second knock, the bulb's dips
     and the dust. ]]
function MenuOutside.hush(self: MenuOutside, now: boolean?)
	settle(self)
	local playing = self.playing
	self.playing = nil
	-- Asked again while a fade is running, with nothing new in the air: let it run.
	if now ~= true and not playing then
		return
	end
	local hushing = self.hushing
	if hushing then
		self.hushing = nil
		hushing:Cancel()
	end
	if playing and now ~= true then
		local sound = playing.sound
		local fade = TweenService:Create(sound, HUSH_INFO, { Volume = 0 })
		self.hushing = fade
		fade.Completed:Once(function(ended: Enum.PlaybackState)
			-- A cancelled fade was cut across by a new sound, or stopped outright.
			if ended == Enum.PlaybackState.Completed then
				sound:Stop()
			end
		end)
		fade:Play()
		return
	end
	-- Every one of them: a fade that was cancelled left its sound playing on.
	for _, sound in self.sounds do
		sound:Stop()
	end
end

--[[ On every open of the menu: silence, and the first event a while from now.
     An event picked and never heard keeps its turn. ]]
function MenuOutside.reset(self: MenuOutside)
	self:hush(true)
	schedule(self, OUTBREAK.OutsideFirstMin, OUTBREAK.OutsideFirstMax)
end

function MenuOutside.destroy(self: MenuOutside)
	self:hush(true)
	for _, sound in self.sounds do
		sound:Destroy()
	end
	table.clear(self.sounds)
	for _, speck in self.specks do
		speck.frame:Destroy()
	end
	table.clear(self.specks)
end

return MenuOutside
