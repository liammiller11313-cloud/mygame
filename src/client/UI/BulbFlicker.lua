--!strict
--[[
	BulbFlicker — a bulb that will not hold steady, as one number.

	The main menu has it behind it (UI/MenuBackdrop) and the shop hangs its lamp on it
	(UI/ShopRoom): it is one bulb, so it fails in one way.

	    local bulb = BulbFlicker.new()
	    bulb:rearm(now)                    -- a steady bulb first
	    local level = bulb:level(now, true)

	`now` is the owner's own clock, which only runs while its screen is up. `level` is from 0 to
	1 and built from three things that do not agree with each other:

	  * a slow breath — two sines on deliberately non-harmonic periods, so the bulb is never
	    quite still and never repeats
	  * a STUTTER — every few seconds the light is gone for a moment, and half of the time once
	    more a good second later. This is the one that reads as a failing bulb rather than a
	    dimmer, because real filaments do not fade, they interrupt. It was a burst of on-off, up
	    to eleven a second, over a whole screen: it is never more than three changes in any second
	    now, which is what an eye that a flicker hurts can take
	  * a BROWN-OUT — rarely, a slow sag most of the way down and a slower recovery, which is
	    what makes the stutters feel like symptoms

	With `wild` false there is only the breath: while a light is scripted, and under Reduce
	Motion, where a flicker is what the setting is for.
]]

local BulbFlicker = {}
BulbFlicker.__index = BulbFlicker

--[[ How long between stutters, and how long one lasts. The gap is wide because
     a bulb that fails on a rhythm is a metronome: the whole effect depends on
     not being able to predict the next one. ]]
local STUTTER_GAP_MIN = 3.5
local STUTTER_GAP_MAX = 12.0
local STUTTER_MIN = 0.06
local STUTTER_MAX = 0.16

--[[ How often it goes a second time, and how long after. Never under a second: the two together
     would be four changes in one. ]]
local STUTTER_AGAIN = 0.5
local STUTTER_AGAIN_MIN = 1.0
local STUTTER_AGAIN_MAX = 1.5

-- And the rarer, slower sag. See the header.
local BROWNOUT_GAP_MIN = 24.0
local BROWNOUT_GAP_MAX = 62.0
local BROWNOUT_FALL = 0.55
local BROWNOUT_HOLD = 0.45
local BROWNOUT_RISE = 1.6
local BROWNOUT_FLOOR = 0.22

--[[ The breath. Two sines whose periods share no small common multiple, so the
     pair never lines back up inside a session anybody will sit through. ]]
local BREATH_SLOW = 6.7
local BREATH_FAST = 2.3
local BREATH_DEPTH = 0.07

export type BulbFlicker = typeof(setmetatable(
	{} :: {
		random: Random,
		nextStutterAt: number,
		stutterUntil: number,
		again: boolean,
		nextBrownoutAt: number,
		brownoutAt: number,
	},
	BulbFlicker
))

function BulbFlicker.new(random: Random?): BulbFlicker
	return setmetatable({
		random = random or Random.new(),
		nextStutterAt = 0,
		stutterUntil = 0,
		again = false,
		nextBrownoutAt = 0,
		brownoutAt = 0,
	}, BulbFlicker) :: any
end

local function scheduleStutter(self: BulbFlicker, now: number)
	self.nextStutterAt = now + self.random:NextNumber(STUTTER_GAP_MIN, STUTTER_GAP_MAX)
end

local function scheduleBrownout(self: BulbFlicker, now: number)
	self.nextBrownoutAt = now + self.random:NextNumber(BROWNOUT_GAP_MIN, BROWNOUT_GAP_MAX)
end

--[[ Where a brown-out is in its own arc: 1 for "not in one", falling to
     BROWNOUT_FLOOR and back. Returned as a MULTIPLIER so it composes with the
     breath and the stutter rather than overriding them. The two are kept a
     second apart: together they were more than three changes in one. ]]
local function brownoutLevel(self: BulbFlicker, now: number): number
	if self.brownoutAt <= 0 then
		return 1
	end
	local elapsed = now - self.brownoutAt
	if elapsed < BROWNOUT_FALL then
		return 1 - (1 - BROWNOUT_FLOOR) * (elapsed / BROWNOUT_FALL)
	end
	elapsed -= BROWNOUT_FALL
	if elapsed < BROWNOUT_HOLD then
		return BROWNOUT_FLOOR
	end
	elapsed -= BROWNOUT_HOLD
	if elapsed < BROWNOUT_RISE then
		return BROWNOUT_FLOOR + (1 - BROWNOUT_FLOOR) * (elapsed / BROWNOUT_RISE)
	end
	self.brownoutAt = 0
	scheduleBrownout(self, now)
	return 1
end

--[[ The stutter: a square wave rather than anything smooth. A filament failing
     does not fade, it interrupts, and an eased flicker reads as a dimmer being
     turned by hand. ]]
local function stutterLevel(self: BulbFlicker, now: number): number
	return if now < self.stutterUntil then 0.14 else 1
end

-- Whatever is in flight, dropped: a script owns the light now.
function BulbFlicker.still(self: BulbFlicker)
	self.brownoutAt = 0
	self.stutterUntil = 0
	self.again = false
end

--[[ No stutter and no brown-out for so long from `now`: something else that is lit has just flickered, and the two
     would be one flicker to whoever looks at it. ]]
function BulbFlicker.wait(self: BulbFlicker, now: number, seconds: number)
	self.nextStutterAt = math.max(self.nextStutterAt, now + seconds)
	self.nextBrownoutAt = math.max(self.nextBrownoutAt, now + seconds)
end

--[[ Both timers from `now`, and nothing of either in flight: a steady bulb first, whatever it
     was doing before. Every opening of a screen does this, and a scripted light does it when it
     hands the bulb back. ]]
function BulbFlicker.rearm(self: BulbFlicker, now: number)
	self:still()
	scheduleStutter(self, now)
	scheduleBrownout(self, now)
end

function BulbFlicker.level(self: BulbFlicker, now: number, wild: boolean): number
	if wild then
		if self.brownoutAt > 0 then
			self.nextStutterAt = math.max(self.nextStutterAt, now + 1)
		end
		if now >= self.nextStutterAt then
			self.stutterUntil = now + self.random:NextNumber(STUTTER_MIN, STUTTER_MAX)
			self.nextBrownoutAt = math.max(self.nextBrownoutAt, self.stutterUntil + 1)
			self.again = not self.again and self.random:NextNumber() < STUTTER_AGAIN
			if self.again then
				self.nextStutterAt = self.stutterUntil
					+ self.random:NextNumber(STUTTER_AGAIN_MIN, STUTTER_AGAIN_MAX)
			else
				scheduleStutter(self, now)
			end
		end
		if self.brownoutAt <= 0 and now >= self.nextBrownoutAt then
			self.brownoutAt = now
			self.nextStutterAt = math.max(self.nextStutterAt, now + 1)
		end
	end
	--[[ Two sines that do not share a period, so the resting bulb never settles into a rhythm a
	     viewer can follow. ]]
	local breath = 1
		- BREATH_DEPTH
			* (0.6 + 0.4 * math.sin(now / BREATH_FAST))
			* (0.5 + 0.5 * math.sin(now / BREATH_SLOW))
	return if wild then breath * brownoutLevel(self, now) * stutterLevel(self, now) else breath
end

return BulbFlicker
