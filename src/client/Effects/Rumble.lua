--!nonstrict
--[[
	Rumble: the gun kicks in the hand that holds the phone or the controller.

		Rumble.shot(definition)   -- a round out of this gun
		Rumble.kill()             -- and somebody fell to it
		Rumble.blow(strength)     -- something big landed, on them or near them
		Rumble.canBuzz()          -- whether what they play on has a motor at all

	CameraController calls the first three, because everything that shakes the view comes
	through it already. This file has how each of them feels and how often there may be one.

	── WHAT HAS A MOTOR ────────────────────────────────────────────────────────
	Most phones, and the controllers of both consoles. No tablet: an iPad has none, and
	there is nothing to ask that would say so, so a tablet is told from a phone by its
	screen (Util/Device). A controller is asked. Somebody with a mouse in the hand feels
	nothing, even with a controller lying on the desk beside them. Where there is no motor
	Roblox does nothing with any of this, and every call is guarded all the same: a device
	that has never heard of an effect must not stop a gun from firing.

	── TEN A SECOND ────────────────────────────────────────────────────────────
	A motor takes a moment to stop, and past ten a second it no longer stops at all: a fast
	gun was one long hum, and a battery. So a shot buzzes only a tenth of a second after the
	last: every shot of anything up to six hundred a minute, and every second one of a gun
	that is faster. A kill and a blow go before the shots. The last of the ten is kept for
	them, and a blow that finds none left has its turn as soon as there is one.

	── AND WHEN IT IS QUIET ────────────────────────────────────────────────────
	With VIBRATION off, under REDUCE MOTION, and while any screen is open.
]]

local GuiService = game:GetService("GuiService")
local HapticService = game:GetService("HapticService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Device = require(Shared.Util.Device)
local Registry = require(Shared.Util.Registry)

local FreeCursor = require(script.Parent.Parent.UI.FreeCursor)
local UiMotion = require(script.Parent.Parent.UI.UiMotion)

local Rumble = {}

-- The most in any one second, and how many of those a gun may take for itself.
local MOST = 10
local MOST_SHOTS = 9
--[[ The least between a shot's and whatever came before it, a little under a tenth so that a gun
     that fires ten a second is not put out of step by a frame; and between two kills. ]]
local SHOT_GAP = 0.095
local KILL_GAP = 0.12

--[[ By the size of the gun, which is how much it shakes the view (WeaponConfig.shakeMagnitude):
     up to `under`, how hard the motor goes at once and in how many milliseconds it has let go.
     `plain` is Roblox's own effect nearest to it, for where a curve of ours is refused. A nine
     millimeter is a tick, a rifle a knock, a pump gun a punch. ]]
local SHOTS = table.freeze({
	{ name = "Small", under = 0.8, hard = 0.4, fades = 45, plain = "UIClick" },
	{ name = "Middle", under = 1.4, hard = 0.65, fades = 65, plain = "UIClick" },
	{ name = "Big", under = math.huge, hard = 1, fades = 120, plain = "GameplayCollision" },
})

--[[ What a blow has to be worth, in studs the view is pushed. Under the first it is nothing (the
     player's own shove is 0.18), up to the second a thump (a Hunter knocked off them, a bomb
     across the street), and above it the hard one: a Tank's fist, a Charger, a bomb close by. ]]
local THUMP_FROM, HARD_FROM = 0.25, 0.55

-- How long what is known about a controller is believed.
local ASK_AGAIN = 3

local enabled = true
local effects: { [string]: any } = {}
-- When the last ten went out, round and round.
local times = table.create(MOST, -math.huge)
local cursor = 0
local lastAt, lastKill = -math.huge, -math.huge
local owed = false
local pad = { has = true, askedAt = -math.huge }

--[[ One of the effects, made the first time it is wanted and kept. False for one that could not
     be made here, so that it is not tried again on every shot. ]]
local function effectFor(name: string, make: (any) -> ()): any
	local effect = effects[name]
	if effect == nil then
		local ok, made = pcall(function()
			local built = Instance.new("HapticEffect")
			built.Name = "FL_Rumble" .. name
			make(built)
			built.Parent = Workspace
			return built
		end)
		effect = if ok then made else false
		effects[name] = effect
	end
	return effect
end

-- One point of a curve: how hard, so many milliseconds in.
local function point(milliseconds: number, hard: number): any
	-- selene: allow(undefined_variable)
	return FloatCurveKey.new(milliseconds, hard, Enum.KeyInterpolationMode.Linear)
end

local function shotEffect(size: any): any
	return effectFor(size.name, function(built)
		local own = pcall(function()
			built.Type = Enum.HapticEffectType.Custom
			built:SetWaveformKeys({
				point(0, size.hard),
				point(size.fades * 0.4, size.hard * 0.7),
				point(size.fades, 0),
			})
		end)
		if not own then
			built.Type = Enum.HapticEffectType[size.plain]
		end
	end)
end

local function plainEffect(name: string): any
	return effectFor(name, function(built)
		built.Type = Enum.HapticEffectType[name]
	end)
end

-- Any controller there is will do: which of two is in the hand is not worth a wrong answer.
local function padHasMotor(): boolean
	local now = os.clock()
	if now - pad.askedAt >= ASK_AGAIN then
		pad.askedAt = now
		local ok, has = pcall(function()
			for _, which in UserInputService:GetConnectedGamepads() do
				if HapticService:IsVibrationSupported(which) then
					return true
				end
			end
			return false
		end)
		-- One that cannot be asked is taken to have one. The worst of that is a row in SETTINGS.
		pad.has = not ok or has == true
	end
	return pad.has
end

--[[ Whether the player would feel anything on what they are playing with now. SETTINGS shows the
     switch by this. ]]
function Rumble.canBuzz(): boolean
	local input = Registry.find("InputController")
	if not input then
		return false
	end
	local scheme = input:getScheme()
	if scheme == input.Scheme.Gamepad then
		return padHasMotor()
	end
	return scheme == input.Scheme.Touch and Device.get() == Device.Class.Mobile
end

local function mayBuzz(): boolean
	return enabled
		and not UiMotion.isReduced()
		and not FreeCursor.isHeld()
		and not GuiService.MenuIsOpen
		and Rumble.canBuzz()
end

-- How many have gone out in the second up to `now`, and when the first of the last ten did.
local function lately(now: number): (number, number)
	local count, first = 0, math.huge
	for _, at in times do
		if now - at < 1 then
			count += 1
		end
		first = math.min(first, at)
	end
	return count, first
end

local function play(effect: any, now: number)
	if not effect then
		return
	end
	cursor = cursor % MOST + 1
	times[cursor] = now
	lastAt = now
	pcall(effect.Play, effect)
end

function Rumble.shot(definition: any)
	local now = os.clock()
	if now - lastAt < SHOT_GAP or not mayBuzz() or lately(now) >= MOST_SHOTS then
		return
	end
	local shake = definition.shakeMagnitude or 0
	for _, size in SHOTS do
		if shake < size.under then
			play(shotEffect(size), now)
			return
		end
	end
end

local function thump(now: number)
	if now - lastKill < KILL_GAP or not mayBuzz() or lately(now) >= MOST then
		return
	end
	lastKill = now
	play(plainEffect("GameplayCollision"), now)
end

function Rumble.kill()
	thump(os.clock())
end

-- `strength` in studs: how far it pushes the view. See THUMP_FROM.
function Rumble.blow(strength: number)
	local now = os.clock()
	if strength < THUMP_FROM then
		return
	elseif strength < HARD_FROM then
		thump(now)
		return
	end
	if owed or not mayBuzz() then
		return
	end
	local count, first = lately(now)
	if count < MOST then
		play(plainEffect("GameplayExplosion"), now)
		return
	end
	owed = true
	task.delay(math.max(first + 1 - now, 0) + 0.005, function()
		owed = false
		local later = os.clock()
		if mayBuzz() and lately(later) < MOST then
			play(plainEffect("GameplayExplosion"), later)
		end
	end)
end

--[[ VIBRATION, from the settings. Off, it stops one that is still going. ]]
function Rumble.setEnabled(value: boolean)
	enabled = value
	if not value then
		for _, effect in effects do
			if effect then
				pcall(effect.Stop, effect)
			end
		end
	end
end

return Rumble
