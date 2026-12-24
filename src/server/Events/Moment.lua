--!nonstrict
--[[
	Moment: whether this is the time for a fright, and a clock for the ones that need one.

	A wave has a shape of its own now (Director/WaveShape): quiet, a howl, a wall, clearing up, calm. A
	fright that lands in the wall is lost, and one that lands in the calm takes away what the team has
	just earned. So a fright that was drawn does not begin on the spot. It is kept, `fits` is asked twice
	a second, and it begins when the wave has room for it. When none has for WAIT seconds the draw is
	given back and the director tries something else soon (`wasted`).

	What it never does, whatever it is: begin while somebody is down or pinned, within AfterBoss seconds
	of a boss (AfterWitch of the Witch, who is a fright herself), into somebody else's panic or silence,
	in the last wave, or in one of the waves that are one long silence by name (GameModeConfig.Waves).

	`play` is a list of things to do and when. It counts the time the game was running, so a pause holds
	it where it is, and `stop` ends it, so nothing is left over when a round ends in the middle.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)

local FRIGHTS = EventConfig.Frights
local GA = Attributes.Game

local Moment = {}

export type Needs = {
	step: string, -- the part of the wave's shape it belongs in: "Stalk" or "Lull"
	into: number?, -- seconds of the wave that are over by then
	left: number?, -- and that are still to come
	last: boolean?, -- only when none of the wave's own walls is still to come
	noBoss: boolean?, -- not while one is alive, however long he has been
	breather: number?, -- or in the break after a wave, with so many seconds of it left
}

-- When the last boss came, and the last Witch, as seen by `watch`. -math.huge: none this round.
local bossAt, witchAt = -math.huge, -math.huge
local bossUp, witches = false, 0

--[[ Classic and Campaign, for a module's `supported`: Versus gives neither half anything the other did not get, and in
     EVERY MAN FOR THEMSELVES there is no team to frighten. ]]
function Moment.isForATeam(): boolean
	local round = Registry.find("RoundService")
	local mode = round and round:getMode()
	return mode == GameModeConfig.Modes.Classic or mode == GameModeConfig.Modes.Campaign
end

function Moment.forget()
	bossAt, witchAt = -math.huge, -math.huge
	bossUp, witches = false, 0
end

-- RandomEventDirector's tick. Bosses come from more than one place, so it is the horde that is looked at.
function Moment.watch(now: number)
	local up = Workspace:GetAttribute(GA.TankActive) == true
	if up and not bossUp then
		bossAt = now
	end
	bossUp = up
	local infected = Registry.find("InfectedService")
	local count = if infected then infected:getCount(Enums.Infected.Witch) else 0
	if count > witches then
		witchAt = now
	end
	witches = count
end

--[[ Whether anything that frightens may begin at all, for the drawn events as well (EventConfig.Frights):
     nobody down, and no boss who has only just come. ]]
function Moment.isCalmEnough(now: number): (boolean, string?)
	local survivors = Registry.find("SurvivorService")
	if survivors and survivors:getRescueCounts() > 0 then
		return false, "somebody is down"
	end
	for _, player in if survivors then survivors:getAliveSurvivors() else {} do
		if survivors:isIncapacitated(player) then -- on a ledge
			return false, "somebody is hanging"
		end
	end
	if now - bossAt < FRIGHTS.AfterBoss or now - witchAt < FRIGHTS.AfterWitch then
		return false, "a boss has only just come"
	end
	return true, nil
end

--[[ Whether the wave has room for a fright now, and why not. In a mode whose waves have no shape (Versus)
     only the time in it counts. ]]
function Moment.fits(needs: Needs, now: number, intensity: number): (boolean, string?)
	local calm, why = Moment.isCalmEnough(now)
	if not calm then
		return false, why
	end
	local round, director = Registry.find("RoundService"), Registry.find("DirectorService")
	local phase = Workspace:GetAttribute(GA.WavePhase)
	local resting = phase == "Breather" and needs.breather ~= nil
	if not round or not director or (phase ~= "Active" and not resting) then
		return false, "no wave is being fought"
	end
	local wave = round:getWave()
	local left = round:getWaveTimeRemaining()
	if resting then
		if left < needs.breather then
			return false, "the break is nearly over"
		end
	elseif wave.breather <= 0 then
		return false, "it is the last wave"
	elseif left < (needs.left or 0) or wave.duration - left < (needs.into or 0) then
		return false, "it is not that part of the wave"
	end
	if needs.noBoss and bossUp then
		return false, "a boss is alive"
	elseif director:isPanicking() or director:isHushed() then
		return false, "something else is going on"
	end
	local shape = director:getShape()
	if shape then
		if shape.step ~= needs.step then
			return false, "the wave is at " .. shape.step
		elseif shape.finale or (shape.step == "Stalk" and (shape.row.stalk or shape.lied)) then
			return false, "this wave is a silence already"
		elseif needs.last and shape.walls > 0 then
			return false, "a wall is still to come"
		end
	end
	local campaign = Registry.find("CampaignService")
	if campaign and campaign:refusesEvent(intensity) then
		return false, "a light tower is being lit"
	end
	return true, nil
end

--[[ Whether the quiet at the top of a wave that such a fright needs is this one's or the next one's. Asked at the
     draw (a module's `soon`): a boss wave, one that is a long silence by name, or the last has none, and a fright
     that would only wait for nothing leaves its turn to another event. ]]
function Moment.isSoon(): boolean
	local round, director = Registry.find("RoundService"), Registry.find("DirectorService")
	if not round or not director then
		return false
	end
	local index = round:getWaveIndex()
	local shape = director:getShape()
	if not shape or shape.step ~= "Stalk" or shape.walls < shape.planned then
		index += 1 -- this one's is over; the pause between two of its walls is too short
	end
	if round:getMode() == GameModeConfig.Modes.Campaign then
		index = math.min(index, CampaignConfig.Ladder.Rows) -- it has no last wave but the finale's, which refuse everything
	end
	local wave = GameModeConfig.getWave(index)
	return wave ~= nil and wave.breather > 0 and #wave.bosses == 0 and not (wave.shape and wave.shape.stalk)
end

--[[
	Keeps an event that was drawn until its moment comes, and then calls `go` with it, once. For a module's
	`start`: `Moment.await(context, NEEDS, go)`, and `Moment.waiting(context, now)` at the top of its
	`update`, which is true for as long as there is nothing to do yet. `go` may still say false, when it
	finds no place; it is asked again. One a tester asked for (`context.asked`) does not wait for the wave.
]]
function Moment.await(context: any, needs: Needs, go: (any) -> boolean?)
	context.state.await = { needs = needs, go = go }
	context.endsAt += FRIGHTS.Wait - context.definition.duration
	context.wasted = true
end

function Moment.waiting(context: any, now: number): boolean
	local await = context.state.await
	if not await then
		return false
	end
	if not context.asked and not Moment.fits(await.needs, now, context.definition.intensity) then
		return true
	end
	if await.go(context) == false then
		return true
	end
	context.state.await = nil
	context.wasted = false
	context.endsAt = now + context.definition.duration
	print(string.format("[RandomEventDirector] %s: its moment has come", context.definition.id))
	return false
end

export type Beat = { at: number, act: () -> () }

--[[ Does each of `beats` at its second, counted from now while the game is not paused. In order of time.
     Kept on the event's own state, for `stop`. ]]
function Moment.play(context: any, beats: { Beat })
	Moment.stop(context)
	local clock, turn = 0, 1
	local connection
	connection = RunService.Heartbeat:Connect(function(dt: number)
		if Workspace:GetAttribute(GA.Paused) == true then
			return
		end
		clock += dt
		while beats[turn] and clock >= beats[turn].at do
			turn += 1
			beats[turn - 1].act()
		end
		if not beats[turn] then
			connection:Disconnect()
		end
	end)
	context.state.beats = connection
end

function Moment.stop(context: any)
	local connection = context.state.beats
	context.state.beats = nil
	if connection then
		connection:Disconnect()
	end
end

-- A sound that says something, with its words for whoever plays without (AudioConfig.Infected). What the horde itself uses.
function Moment.sound(key: string, at: Vector3)
	local audio = Registry.find("AudioService")
	local cue = AudioConfig.Infected[key]
	if audio and audio:playAt(cue, at) and cue.caption then
		Remotes.fireInRange(
			"InfectedCue",
			at,
			cue.rollOffMax * AudioConfig.CaptionReach,
			{ key = key, position = at }
		)
	end
end

-- Whether a fight is about to come in or is on, for a line or a body that has to come late (EmergencyBroadcast).
function Moment.isFighting(): boolean
	local director = Registry.find("DirectorService")
	local step = director and director:getWaveStep()
	return step == "Warn" or step == "Surge" or (director ~= nil and director:isPanicking())
end

return Moment
