--!strict
--[[
	SlideRules — who may slide, what it costs, and when it is over.

	SurvivorService keeps one of these in every survivor's record and asks it. The
	numbers are GameConfig.Slide's. Nothing in here touches an instance, or writes
	anything anybody else can see.

	A slide starts on the frame the key goes down, on the player's own machine, so it has
	begun by the time the server hears of it. What is asked here is what the client has
	asked itself already, a little more loosely: by as much as the news of a run, or of
	the end of the last slide, can be late on a slow connection. Somebody who plays fair
	is never told no. Somebody who does not still has to run, to pay for every slide and
	to wait for the next.

	Two things are not loose. The wind is taken by the server and by nobody else. And a
	slide is over when the longest one there is would be, whatever is said about it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

local SLIDE = GameConfig.Slide

--[[ What was a run, as a share of the speed they were given for one. The client asks
     for four fifths of a body it is moving itself; this is a copy of that body, late
     and smoothed on the way. ]]
local RAN_SHARE = 0.6
-- And how long ago it may have been: a jump with the key held down all the way, and the news of it.
local RAN_MEMORY = SLIDE.AirMemory + SLIDE.RunMemory + 0.3
-- How much too soon the next one may seem to come, and how long over its time one may last.
local EARLY = 0.25
local LATE = 0.4
--[[ There is wind for one from this much over the price of it: what a run takes while
     the word is on its way to the player and their press is on its way back. ]]
local WIND_SPARE = 3

export type Slide = {
	on: boolean,
	beganAt: number,
	endedAt: number,
	ranAt: number, -- when they were last really running
	tackles: number, -- how many more this one may knock aside
}

local SlideRules = {}

function SlideRules.new(): Slide
	return { on = false, beganAt = -math.huge, endedAt = -math.huge, ranAt = -math.huge, tackles = 0 }
end

--[[ Seen going `planar` studs a second, having been given `speed` for a run. ]]
function SlideRules.saw(slide: Slide, now: number, planar: number, speed: number)
	if speed > 0 and planar >= speed * RAN_SHARE then
		slide.ranAt = now
	end
end

--[[ Whether a slide asked for now can be one: out of a run, and not on the heels of
     the last. What their body is up to is SurvivorService's to say. ]]
function SlideRules.due(slide: Slide, now: number): boolean
	return not slide.on and now - slide.endedAt >= SLIDE.Cooldown - EARLY and now - slide.ranAt <= RAN_MEMORY
end

function SlideRules.affords(stamina: number, sprintLocked: boolean): boolean
	return not sprintLocked and stamina >= SLIDE.StaminaCost
end

-- What the player is told, before the key goes down.
function SlideRules.hasWind(stamina: number, sprintLocked: boolean): boolean
	return SlideRules.affords(stamina - WIND_SPARE, sprintLocked)
end

function SlideRules.begin(slide: Slide, now: number)
	slide.on = true
	slide.beganAt = now
	slide.tackles = SLIDE.TackleMax
end

function SlideRules.finish(slide: Slide, now: number)
	slide.on = false
	slide.endedAt = now
	slide.tackles = 0
end

-- Nobody has said that this one is over, and it is.
function SlideRules.overdue(slide: Slide, now: number): boolean
	return now - slide.beganAt > SLIDE.MaxTime + LATE
end

-- Sliding, or only just up again: what a kill has to be to be a slide's.
function SlideRules.lately(slide: Slide, now: number): boolean
	return slide.on or now - slide.endedAt <= SLIDE.KillGrace
end

-- One Common more, if there is one left in it.
function SlideRules.tackle(slide: Slide): boolean
	if not slide.on or slide.tackles <= 0 then
		return false
	end
	slide.tackles -= 1
	return true
end

return table.freeze(SlideRules)
