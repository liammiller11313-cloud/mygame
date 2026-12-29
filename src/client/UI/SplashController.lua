--!nonstrict
--[[
	SplashController — black, then the studio, then the game: the loading screen.

	    black           a held breath, and a little dust
	    a torch         finds the studio's picture in the dark (UI/SplashLight)
	    the breaker     and on the chime all of it is lit
	    the foot        a tip and a bar from the start (UI/SplashFoot), while what
	                    the menu needs is fetched (UI/SplashLoad)
	    the lamp goes   and the menu's own comes on behind it

	This is what holds them together: when each begins, what is heard, how long it
	all lasts, and what everybody else is told about it.

	── THE EYE AND THE EAR GET THE SAME EVENT ──────────────────────────────────
	The light comes up AT THE INSTANT the chime lands, and that is what makes a
	title of it. So picture and chime are fetched before the torch comes on, in
	front of everything else: a chime that arrives forty milliseconds late lands on
	nothing.

	── HOW LONG ────────────────────────────────────────────────────────────────
	As long as the loading takes, never under SHORTEST, in which one tip can be
	read, and never over LONGEST: then it leaves whatever is missing. Somebody who
	comes back from another server of this game has all of it already, and gets a
	short one without torch or tips. Somebody who is standing in a round gets
	none: every second of it is one they are out there blind.

	── AND IT IS SKIPPABLE ─────────────────────────────────────────────────────
	Any press ends it once the picture is lit. A splash is charming once and an
	obstacle every time after, and the eleventh launch of a play session is the
	one that decides whether somebody keeps playing. The loading goes on behind
	the menu, and the bar goes with what it had. Skipping runs the same teardown
	as finishing, so there is no path that leaves it up.

	── AND IT CANNOT STAY ──────────────────────────────────────────────────────
	It is black, over everything, and it holds every press. So whatever fails in
	it, while it is built, as it begins, in a frame or on its way out, the answer
	is the same: the black goes, and here is the menu.

	── AND UNDER REDUCE MOTION ─────────────────────────────────────────────────
	The picture fades up at its own size and stays there: no torch, no stutter, no
	swell, no dust. The bar fills, and a tip changes where it stands. Roblox's own
	switch is known by the time anything moves: SettingsController's start applies
	it while this is still waiting for its picture. What was chosen in this game
	comes from the server and may be later than that; the light goes over to it.

	── OFF ─────────────────────────────────────────────────────────────────────
	With LOADING_SCREEN off it is the plain title card it was, with the same
	picture (UI/SplashCard), and nothing is fetched ahead.
]]

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local LessonConfig = require(Shared.Config.LessonConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local TipConfig = require(Shared.Config.TipConfig)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.GamepadFocus)
local ImageCheck = require(script.Parent.ImageCheck)
local SafeArea = require(script.Parent.SafeArea)
local SplashCard = require(script.Parent.SplashCard)
local SplashFoot = require(script.Parent.SplashFoot)
local SplashLight = require(script.Parent.SplashLight)
local SplashLoad = require(script.Parent.SplashLoad)
local UiSound = require(script.Parent.UiSound)

-- The whole of it, in one place: off is the plain card.
local LOADING_SCREEN = true

local IMAGE = "rbxassetid://76671141580198"
--[[ rbxassetid, not rbxsoundid. Roblox accepts the latter in some places and
     silently fails to load in others; the asset scheme is the one that always
     works. ]]
local CHIME = "rbxassetid://1085317309"
local CHIME_VOLUME = 0.62

--[[ The longest the black hold will wait for the picture and the chime. An id the
     client cannot reach can take its time about failing — which would be a black
     screen with no way to know why. The studio's name stands in for the picture
     then, and the chime may land a frame late; a late chime is a worse splash
     and an unbounded black screen is a broken game. ]]
local PRELOAD_BUDGET = 3.0

local SHORTEST, LONGEST = 4.5, 12
local SHORTEST_BACK, LONGEST_BACK = 2.0, 3.0 -- for somebody who comes back from another server
local FULL_HOLD = 0.25 -- the bar is seen to be full
local FADE_OUT = 0.7

--[[ How long the picture has to have been LIT before an input may end it.
     See the InputBegan handler: this is the whole fix for a splash nobody ever
     saw. Short — anybody deliberately skipping is through as soon as there has
     been something to see — but past the point where the first click of a
     session lands, and past the stutter of the lamp by enough that its going out
     is not a fourth change of the light within one second (UI/SplashLight). A
     press that comes earlier than this on a lit picture is kept until then. The
     plain card counts from when its mark begins to come up. ]]
local SKIP_AFTER_LIT = 0.6
local SKIP_AFTER_CARD = 0.6

-- The foot comes up this soon, and its first tip waits this long to be told how new the player is.
local FOOT_AT = 0.25
local TIP_WAIT = 0.7

--[[ The longest step the light takes in one frame. The client is still starting up
     behind it, and a frame of half a second would be a sweep nobody saw. Not much
     shorter than this either, or an old phone looks at a black screen for ten seconds. ]]
local LONGEST_FRAME = 1 / 12
--[[ And the most one frame counts for in how long this has been up, and for the bar. All the other controllers start
     in the very frame this does, which takes an old phone seconds in which nothing can come: by the
     clock on the wall the wait for the picture was over before it had begun, and the studio's name
     stood in for a picture that was already there. ]]
local LONGEST_WAIT = 0.25

--[[ From one server to the next, on the player's own machine, and gone when the game is
     closed (SettingsController's way): that there has been a loading screen, and which tip
     it began with. ]]
local SEEN_SETTING = "FL_SplashSeen"
local TIP_SETTING = "FL_SplashTip"

--[[ The torch, the breaker and the lamp: the interface's own cues, turned down. This is
     in front of a menu that has not made a sound yet. ]]
local CUES = {
	torch = { cue = AudioConfig.UI.PullChain, volume = 0.5 },
	breaker = { cue = AudioConfig.LootRoom.Breaker, volume = 0.45 },
	out = { cue = AudioConfig.UI.PullChain, volume = 0.4 },
}

local SplashController = {}

local trove = Trove.new()

local gui: ScreenGui
local backdrop: Frame
-- What is on it: the light with its foot, or the plain card. One of the two.
local light: any = nil
local foot: any = nil
local card: any = nil
local load: any = nil
local frames: RBXScriptConnection? = nil
--[[ A transparent button over everything while the splash runs. A Frame and an
     ImageLabel do not consume clicks, so the menu opened underneath was live:
     the skip tap landed on PLAY. Gone the moment the fade-out starts. ]]
local sink: TextButton? = nil
-- The last selection a screen asked for while the splash held selection off.
local heldSelection: Instance? = nil

local state = {
	running = false,
	finished = false,
	--[[ When a skip starts being allowed. Zero means never — see the note on the
	     InputBegan handler in start(), which is where this bug lived. ]]
	skippableAt = 0,
	age = 0, -- how long it has been up, in frames that were drawn
	pressed = false, -- on the lit picture, and a moment too early
	-- Somebody who comes back from another server.
	back = false,
	picture = nil :: boolean?, -- whether it came, once that is known
	chimeCame = false,
	tipped = false,
	fullAt = nil :: number?,
}

-- ── small things ────────────────────────────────────────────────────────────

local function kept(name: string): any
	local ok, value = pcall(TeleportService.GetTeleportSetting, TeleportService, name)
	return if ok then value else nil
end

local function keep(name: string, value: any)
	pcall(TeleportService.SetTeleportSetting, TeleportService, name, value)
end

local function play(name: string)
	local row = CUES[name]
	if not row or not row.cue then
		return
	end
	local quiet = table.clone(row.cue)
	quiet.volume *= row.volume
	UiSound.play(quiet)
end

--[[ Whether this player stands in a round that is on. The menu says skip() for the one
     who did as the client started; the server may let somebody into its round a moment
     after that, and a vote may end under this. ]]
local function inRound(): boolean
	local player = Players.LocalPlayer
	local round = Attributes.get(Workspace, Attributes.Game.RoundState, Enums.RoundState.Lobby)
	if round ~= Enums.RoundState.Starting and round ~= Enums.RoundState.InProgress then
		return false
	end
	local PA = Attributes.Player
	if player:GetAttribute(PA.LeftMatch) == true then
		return false
	end
	local spectating = Enums.SurvivorState.Spectating
	if Attributes.get(player, PA.State, spectating) ~= spectating then
		return true
	end
	-- One of the infected in VERSUS is in it without a survivor's body.
	return Attributes.get(Workspace, Attributes.Game.Mode, "") == GameModeConfig.Modes.Versus
		and player:GetAttribute(PA.VersusRole) == Enums.Team.Infected
end

-- ── the end of it ───────────────────────────────────────────────────────────

--[[ Takes the splash down and hands the screen over. Idempotent: the skip path
     and the natural end both call it, and they can race. ]]
local function finish()
	if state.finished then
		return
	end
	state.finished = true
	state.running = false
	if sink then
		sink:Destroy()
		sink = nil
	end
	--[[ The black lifts by a tween of its own and is put away first of all, so that it
	     goes whatever else may fail. ]]
	local info = TweenInfo.new(FADE_OUT, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(backdrop, info, { BackgroundTransparency = 1 }):Play()
	task.delay(FADE_OUT, function()
		if frames then
			frames:Disconnect()
			frames = nil
		end
		if gui then
			gui.Enabled = false
		end
		-- Its lights are drawn into pictures of their own, which a phone can use for something else.
		if light then
			light:destroy()
		end
		if foot then
			foot:destroy()
		end
	end)

	--[[ The pad's selection was held off the screen while the splash ran (an A
	     press to skip would otherwise also press PLAY). The menu puts its own
	     back; anything else that asked in the meantime — a map vote that opened
	     during the splash, say — gets its button back after that, if it is
	     still on a live screen. ]]
	local menu = Registry.find("MainMenuController")
	if menu and typeof(menu.reassertSuppression) == "function" then
		pcall(menu.reassertSuppression, menu)
	end
	local held = heldSelection
	heldSelection = nil
	if held and held.Parent and held:IsA("GuiObject") and held.Visible then
		local screen = held:FindFirstAncestorWhichIsA("LayerCollector")
		local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local menuGui = if playerGui then playerGui:FindFirstChild("FL_MainMenu") else nil
		if screen and screen.Enabled and not (menuGui and held:IsDescendantOf(menuGui)) then
			GamepadFocus.capture(held)
		end
	end

	if not inRound() then
		-- Only counted (server/Economy/StairsService).
		Remotes.Event.MenuSeen:FireServer()
	end

	if card then
		card:out(FADE_OUT * 0.7)
	elseif foot then
		light:out()
		foot:leave()
		if light:isLit() and not inRound() then
			play("out")
		end
	end
end

--[[ Something in it failed. What it still shows is taken off at once, because nothing moves it any
     more, and the menu is behind it and is not broken. ]]
local function giveUp(err: any)
	if frames then
		frames:Disconnect()
		frames = nil
	end
	warn("[SplashController] the loading screen stopped, here is the menu: " .. tostring(err))
	for _, piece in backdrop:GetChildren() do
		if piece:IsA("GuiObject") then
			piece.Visible = false
		end
	end
	local ok, why = pcall(finish)
	if not ok then
		warn("[SplashController] and on its way out: " .. tostring(why))
	end
end

-- For a player who is in a round, and will not see the menu for a while.
local function leaveForRound()
	if load then
		load:stop()
	end
	finish()
end

-- ── the chime ───────────────────────────────────────────────────────────────

local function makeChime(): Sound
	local chime = Instance.new("Sound")
	chime.Name = "FL_SplashChime"
	chime.SoundId = CHIME
	chime.Volume = CHIME_VOLUME
	chime.Parent = SoundService
	trove:add(chime)
	return chime
end

--[[
	Into the mixer, by hand, and it has to be by hand.

	MainMenuController owns the FL_Master SoundGroup and adopts anything that
	appears under SoundService — but it connects DescendantAdded in its own
	start(), and this controller is FIRST in the boot list precisely so it can
	draw before everything else. The chime is therefore parented several
	modules before that listener exists, so it would slip past the adoption
	and ignore the master volume slider: the one sound a player hears before
	they have any way to turn it down.
]]
local function ring(chime: Sound)
	if not chime.SoundGroup then
		local group = SoundService:FindFirstChild("FL_Master")
		if group and group:IsA("SoundGroup") then
			chime.SoundGroup = group
		end
	end
	chime:Play()
end

--[[ A failure is NAMED. The picture gets its own named check through ImageCheck,
     so the chime was the one asset in this file that could fail in silence.
     Losing it costs the sequence its whole point: the eye and the ear are
     supposed to get the same event. ]]
local function reportChime()
	warn(
		string.format(
			"[SplashController] the splash chime %s could not be fetched, so the boot "
				.. "sequence will play silent. Audio is licensed per place: an id uploaded "
				.. "under an account that does not own this one fails for every player and "
				.. "still plays in Studio for whoever uploaded it.",
			CHIME
		)
	)
end

-- ── the tips ────────────────────────────────────────────────────────────────

--[[
	How often this player has been here before, up to the number of tips that are for
	somebody new, or nil while the server has not said.

	Kept as marks in the list of what a player has been taught, which comes back to them on
	every device. Until that list has come a visit counts as the first: a tip for beginners
	in front of somebody who is none costs four seconds, and the other way round it would be
	missing where it was needed.
]]
local function visits(): number?
	local settings = Registry.find("SettingsController")
	if not settings or typeof(settings.isKept) ~= "function" or not settings:isKept() then
		return nil
	end
	local marks = settings:getMarks("taught")
	local count = 0
	for _, mark in LessonConfig.VisitMarks do
		if marks[mark] then
			count += 1
		end
	end
	return count
end

-- Writes this visit down, whenever the list comes. For as long as that may take, and no longer.
local function countVisit()
	task.spawn(function()
		for _ = 1, 60 do
			local before = visits()
			if before then
				local mark = LessonConfig.VisitMarks[before + 1]
				if mark then
					Registry.find("SettingsController"):addMark("taught", mark)
				end
				return
			end
			task.wait(1)
		end
	end)
end

local function beginTips(before: number)
	local tips = TipConfig.order(Random.new(), before, kept(TIP_SETTING))
	local first = foot:setTips(tips)
	if first then
		keep(TIP_SETTING, first)
	end
	countVisit()
end

-- ── the loading screen ──────────────────────────────────────────────────────

local function frame(dt: number)
	local now = os.clock()
	local wait = math.min(dt, LONGEST_WAIT)
	state.age += wait
	local age = state.age
	dt = math.min(dt, LONGEST_FRAME)

	if state.finished then
		light:step(dt)
		foot:step(wait, 1, 1)
		return
	end
	if inRound() then
		leaveForRound()
		return
	end

	-- The torch waits for what it is to find, and for the sound that goes with it.
	if not light:hasBegun() then
		if (state.picture ~= nil and state.chimeCame) or age >= PRELOAD_BUDGET then
			--[[ Not here in time, or refused. The label is asked as well, because it is what
			     will be looked at: it may have drawn what the fetch had nothing good to say of. ]]
			if state.picture ~= true and not light.mark.IsLoaded then
				light:useWords()
			end
			light:begin(if state.back then "short" else "whole")
		end
	end
	light:step(dt)

	if age >= FOOT_AT then
		foot:show(state.back)
		if TipConfig.Enabled and not state.back and not state.tipped then
			local before = visits()
			if before or age >= FOOT_AT + TIP_WAIT then
				state.tipped = true
				beginTips(before or 0)
			end
		end
	end
	foot:step(wait, load:share(), load:nextShare())

	if light:isLit() then
		if state.skippableAt <= 0 then
			state.skippableAt = now + SKIP_AFTER_LIT
		elseif now >= state.skippableAt then
			if state.pressed then
				finish()
				return
			end
			foot:offerSkip()
		end
	end

	local shortest = if state.back then SHORTEST_BACK else SHORTEST
	local longest = if state.back then LONGEST_BACK else LONGEST
	if age >= longest - 0.6 then
		foot:complete()
	end
	if foot:isFull() then
		state.fullAt = state.fullAt or now
	end
	local seen = age >= shortest and light:litFor() >= 0.8
	if (seen and state.fullAt and now - state.fullAt >= FULL_HOLD) or age >= longest then
		finish()
	end
end

local function runLoading()
	local chime = makeChime()
	light.onCue = function(cue: string)
		--[[ Under Reduce Motion there is no torch and no breaker to be heard, and the
		     chime lands on the picture all the same. ]]
		if cue == "lit" then
			ring(chime)
		else
			play(cue)
		end
	end
	load = SplashLoad.start({ light.mark, chime }, function(item: Instance, ok: boolean)
		if item == chime then
			state.chimeCame = true
			if not ok then
				reportChime()
			end
		else
			state.picture = ok
		end
	end)
	frames = trove:connect(RunService.RenderStepped, function(dt: number)
		local ok, err = pcall(frame, dt)
		if not ok then
			giveUp(err)
		end
	end)
end

-- ── the plain card ──────────────────────────────────────────────────────────

local function runCard()
	local chime = makeChime()
	--[[ Both assets fetched before a single frame of the sequence plays, and bounded:
	     see PRELOAD_BUDGET. Wrapped because PreloadAsync throws on an id the client
	     cannot see, and a splash that errors is a black screen nobody gets past. ]]
	local preloaded = false
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ card.mark, chime }, function(content: string, status: any)
				if content == CHIME and status ~= Enum.AssetFetchStatus.Success then
					reportChime()
				end
			end)
		end)
		preloaded = true
	end)
	local deadline = os.clock() + PRELOAD_BUDGET
	while not preloaded and os.clock() < deadline and not state.finished do
		task.wait()
	end
	if state.finished then
		return -- skipped while the preload was in flight
	end
	card:play({
		over = function()
			return state.finished
		end,
		shown = function()
			-- Armed only now, when there is finally something on screen to skip.
			state.skippableAt = os.clock() + SKIP_AFTER_CARD
		end,
		chime = function()
			ring(chime)
		end,
	})
	finish()
end

local function run()
	if state.running or state.finished then
		return
	end
	state.running = true
	-- A yield inside a pcall is allowed, and the plain card is nothing but waits.
	local ok, err = pcall(function()
		if LOADING_SCREEN then
			runLoading()
		else
			runCard()
		end
	end)
	if not ok then
		giveUp(err)
	end
end

--[[ The end of it, now. For a player who is already standing in a round, whose
     client finished loading after it began: every second of this is one they
     are out there blind, with their taps going nowhere. ]]
function SplashController:skip()
	leaveForRound()
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

-- What is on the black: the light with its foot, or the plain card.
local function build()
	--[[ The fetch above the torch is BOUNDED, and what it says only decides what is
	     drawn: it cannot be what reports a bad id. See ImageCheck. ]]
	ImageCheck.verify(IMAGE, "the splash mark")
	if LOADING_SCREEN then
		light = SplashLight.new(backdrop, IMAGE)
		foot = SplashFoot.new(SafeArea.inner(gui, "Safe", backdrop))
		-- Before this visit is written down as one.
		state.back = kept(SEEN_SETTING) == true
		keep(SEEN_SETTING, true)
	else
		card = SplashCard.new(backdrop, IMAGE)
	end
end

function SplashController:init()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Splash"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Splash
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	--[[ Black to the edges of the glass, on a phone with a notch too: the world
	     loading in a strip down each side is the first thing the game would
	     show. The picture and its light are nowhere near a notch; what is read at
	     the foot stands in the safe area, below. ]]
	SafeArea.bleed(gui)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	trove:add(gui)

	backdrop = Instance.new("Frame")
	backdrop.Name = "Black"
	backdrop.BackgroundColor3 = Color3.new()
	backdrop.BackgroundTransparency = 0
	backdrop.BorderSizePixel = 0
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Parent = gui

	local button = Instance.new("TextButton")
	button.Name = "Sink"
	button.BackgroundTransparency = 1
	button.Text = ""
	button.AutoButtonColor = false
	button.Selectable = false
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = 10
	button.Parent = gui
	sink = button

	-- And the pad's selection off the menu underneath until the splash ends.
	trove:connect(GuiService:GetPropertyChangedSignal("SelectedObject"), function()
		if not state.finished and GuiService.SelectedObject ~= nil then
			heldSelection = GuiService.SelectedObject
			GuiService.SelectedObject = nil
		end
	end)

	--[[ If this throws it is answered here: the bootstrap does not start what did not build, and
	     nothing would ever take the black away. ]]
	local ok, err = pcall(build)
	if not ok then
		giveUp(err)
	end
end

function SplashController:start()
	if state.finished then
		return
	end
	--[[
		Skipping, and it is armed LATE on purpose.

		This listener used to fire from the moment it was connected, which is
		before the logo has faded in and — critically — before the player has
		done the very first thing anybody does: click into the window to focus
		it, or tap the screen on a phone. That click is an InputBegan, so the
		splash skipped itself on frame one and the whole sequence played to
		nobody. It looked exactly like a splash that had never been written.

		So a skip is only accepted once there has been something to see. Any press
		at all then, and the mouse and touch cases both matter: a player who has
		seen this eleven times is reaching for the mouse before it finishes, and a
		phone player is already tapping where PLAY will be.
	]]
	trove:connect(UserInputService.InputBegan, function()
		if state.finished then
			return
		elseif state.skippableAt > 0 and os.clock() >= state.skippableAt then
			finish()
		elseif light and light:isLit() then
			state.pressed = true
		end
	end)

	task.spawn(run)
	--[[ A backstop. The splash holds input and the pad's selection while it
	     runs, so a sequence that errored part-way must not keep them: well
	     past the longest it can take, it ends regardless. ]]
	local most = if LOADING_SCREEN then LONGEST else PRELOAD_BUDGET + SplashCard.Length
	task.delay(most + 3, finish)
end

--[[ Whether the splash still owns the screen. UI/MenuIntro asks rather than
     guessing from a timer: the title's intro holds while this is true, and a
     press while it is true was the splash's skip, not the menu's. ]]
function SplashController:isRunning(): boolean
	return state.running and not state.finished
end

--[[
	How much of the screen the splash still blacks out, 0 to 1: its black, or
	the picture on it where that is more. 1 from the moment it is built until
	finish() starts the fade-out, falling through FADE_OUT, 0 once it is gone.

	isRunning goes false on the FIRST frame of that fade, with the black still
	whole and the picture on top of it, and the menu's cold start used to begin
	right there: both of its flicks were spent behind the splash. UI/MenuIntro
	waits on this instead. It is read off the fading instances rather than
	worked out again from a clock and a curve over there, so it follows
	FADE_OUT and its easing wherever they go.
]]
function SplashController:getCover(): number
	if not gui or not gui.Enabled or not backdrop then
		return 0
	end
	local cover = 1 - backdrop.BackgroundTransparency
	local drawn = card or light
	if drawn then
		cover = math.max(cover, drawn:getSolid())
	end
	return math.clamp(cover, 0, 1)
end

function SplashController:destroy()
	trove:destroy()
end

Registry.register("SplashController", SplashController)

return SplashController
