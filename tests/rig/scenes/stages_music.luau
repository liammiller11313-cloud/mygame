--[[
	stages_music — what plays in a Classic round (MusicController). A table of the round's moments against the cue: the
	soft bed until wave 12, none from wave 13 but in the silence the wave opens with and in a hush, the boss's track
	once the flare burns. The drums get heavier with the parts. Never two tracks at once for longer than they change
	over, nothing more than before under the main menu, in another mode or with the switch off, and MUSIC at nothing
	is silence.
]]

menu()
local ClassicConfig = require(moduleAt("shared/Config/ClassicConfig"))
local GameModeConfig = require(moduleAt("shared/Config/GameModeConfig"))
local AudioConfig = require(moduleAt("shared/Config/AudioConfig"))
local GA = Attributes.Game
local W = game:GetService("Workspace")
local Music = Registry.find("MusicController")
round({ wave = 1 })

local PLACE = GameModeConfig.Extraction.Label
-- Puts the round where it is asked to, lets the tracks change over and says what plays.
local function at(wave: number, phase: string, pacing: string, into: number?, more: any): string
	local o = more or {}
	local length = GameModeConfig.getWave(wave).duration
	W:SetAttribute(GA.Mode, o.mode or "Classic")
	W:SetAttribute(GA.WaypointLabel, o.label or "")
	W:SetAttribute(GA.TankActive, o.tank == true)
	W:SetAttribute(GA.HushUntil, if o.hush then W:GetServerTimeNow() + 60 else 0)
	W:SetAttribute(GA.WaveIndex, wave)
	W:SetAttribute(GA.WavePhase, phase)
	W:SetAttribute(GA.PacingState, pacing)
	W:SetAttribute(GA.WaveEndsAt, W:GetServerTimeNow() + length - (into or 30))
	run(o.run or 1)
	return Music:getCue()
end

-- What can be heard, by the name of its cue.
local function heard(): { [string]: { any } }
	local out = {}
	for _, sound in game:GetDescendants() do
		-- By the volume alone: here a track is a second and a half long and laps over itself without an end.
		if sound:IsA("Sound") and sound.Volume > 0.0005 then
			local name = string.match(sound.Name, "^FL_Music_(.+)_%d+$")
			if name then
				out[name] = out[name] or {}
				table.insert(out[name], sound)
			end
		end
	end
	return out
end
-- How loud a cue is: two laps of a track share their power.
local function loudness(name: string): number
	local power = 0
	for _, sound in heard()[name] or {} do
		power += sound.Volume * sound.Volume
	end
	return math.sqrt(power)
end
local function count(list: any): number
	local n = 0
	for _ in list do
		n += 1
	end
	return n
end

local function check(what: string, wanted: string, got: string)
	expect(got == wanted, "%s: %s, not %s", what, got, wanted)
end

check("wave 3, before it comes", "Ambient", at(3, "Active", "BuildUp"))
check("wave 3, the peak", "Horde", at(3, "Active", "SustainPeak"))
check("wave 12, before it comes", "Ambient", at(12, "Active", "BuildUp"))
check("wave 12, let go", "Ambient", at(12, "Active", "Relax"))
check("wave 13, its silence", "Ambient", at(13, "Active", "BuildUp", 3))
check("wave 13, after it", "Buildup", at(13, "Active", "BuildUp", 24))
check("wave 13, let go", "Buildup", at(13, "Active", "Relax"))
check("wave 14, let go", "Buildup", at(14, "Active", "Relax"))
check("wave 14, the peak", "Horde", at(14, "Active", "SustainPeak"))
check("wave 14, a hush", "Ambient", at(14, "Active", "Relax", 30, { hush = true }))
check("the break after 13", "Ambient", at(13, "Breather", "Relax", GameModeConfig.getWave(13).duration - 20))
check("wave 15, before the flare", "Horde", at(15, "Active", "SustainPeak"))
check("wave 15, the flare", "TankTheme", at(15, "Active", "SustainPeak", 30, { label = PLACE }))
check("the flare in a hush", "TankTheme", at(15, "Active", "Relax", 30, { label = PLACE, hush = true }))
check("a Tank before the flare", "TankTheme", at(15, "Active", "SustainPeak", 30, { tank = true }))
Music:play("Horde", 20)
check("the flare over a panic", "TankTheme", at(15, "Active", "SustainPeak", 30, { label = PLACE }))
Music:resume()

-- Other modes as they were.
for _, mode in { "Campaign", "Versus", "EveryMan" } do
	local quiet = at(13, "Active", "Relax", 30, { mode = mode })
	expect(quiet ~= "Buildup" and quiet ~= "TankTheme", "%s: %s", mode, quiet)
	local flare = at(15, "Active", "SustainPeak", 30, { mode = mode, label = PLACE })
	expect(flare ~= "TankTheme", "%s with that arrow: %s", mode, flare)
end

-- The drums, part by part; the tracks come one after the other.
local base = AudioConfig.Music.Horde.volume
local before = 0
for index, part in ClassicConfig.Stages.List do
	check("part " .. index, "Horde", at(part.from, "Active", "SustainPeak", 30, { run = 9 }))
	local now = heard()
	expect(count(now) == 1, "part %d: %d cues are heard at once", index, count(now))
	local loud = loudness("Horde")
	print(string.format("part %d: the drums at %.3f of %.3f", index, loud, base))
	expect(loud > before, "part %d is heavier than the one before", index)
	expect(
		math.abs(loud - base * ClassicConfig.Music.Drums[index] * Music:getVolume()) < 0.02,
		"part %d: %.3f",
		index,
		loud
	)
	before = loud
end
at(15, "Active", "SustainPeak", 30, { label = PLACE, run = 9 })
expect(count(heard()) == 1 and heard().TankTheme ~= nil, "with the flare the boss's track, and it alone")
at(3, "Active", "SustainPeak", 30, { mode = "Versus", run = 9 })
expect(math.abs(loudness("Horde") - base * Music:getVolume()) < 0.01, "Versus has the old drums")

-- MUSIC at nothing: silence, also with the flare. Then as before.
local volume = Music:getVolume()
Music:setVolume(0)
at(15, "Active", "SustainPeak", 30, { label = PLACE, run = 9 })
for name, sounds in heard() do
	expect(name == "Ambient", "with MUSIC at nothing %s plays (%.2f)", name, sounds[1].Volume)
end
at(14, "Active", "Relax", 30, { run = 6 })
expect(heard().Buildup == nil, "nor the drone")
Music:setVolume(volume)

-- Reduce Motion is about pictures: the music does not ask.
Registry.find("SettingsController"):set("reduceMotion", true)
check("with Reduce Motion", "Buildup", at(14, "Active", "Relax"))
Registry.find("SettingsController"):set("reduceMotion", false)

-- A Witch who sits and cries has her quiet, as ever; and with the switch off all of it is as before.
local folder = W:FindFirstChild("Infected")
if folder then
	local witch = Instance.new("Model")
	witch:SetAttribute(Attributes.Infected.Kind, "Witch")
	witch:SetAttribute(Attributes.Infected.Act, "mourn")
	witch.Parent = folder
	check("while she cries", "Ambient", at(14, "Active", "Relax"))
	witch:Destroy()
	check("and after her", "Buildup", at(14, "Active", "Relax"))
end
local rows = ClassicConfig.Music
ClassicConfig.Music = { Enabled = false, Drums = rows.Drums, NoCalmFrom = rows.NoCalmFrom }
check("off, wave 14", "Ambient", at(14, "Active", "Relax"))
check("off, the flare", "Horde", at(15, "Active", "SustainPeak", 30, { label = PLACE, run = 9 }))
expect(math.abs(loudness("Horde") - base * Music:getVolume()) < 0.01, "off, the old drums")
ClassicConfig.Music = rows

-- The main menu, with the others' round behind it.
at(15, "Active", "SustainPeak", 30, { label = PLACE, run = 6 })
me:SetAttribute(PA.State, "Spectating")
Registry.find("MainMenuController"):open()
run(6)
check("under the menu, the flare", "Horde", at(15, "Active", "SustainPeak", 30, { label = PLACE }))
check("under the menu, late", "Ambient", at(14, "Active", "Relax", 30, { run = 9 }))
expect(heard().TankTheme == nil and heard().Buildup == nil, "nothing is left playing under it")

-- And the end of it.
Registry.find("MainMenuController"):close()
me:SetAttribute(PA.State, "Healthy")
at(15, "Active", "SustainPeak", 30, { label = PLACE, run = 4 })
W:SetAttribute(GA.RoundState, "Victory")
run(9)
check("won", "Victory", Music:getCue())
expect(heard().TankTheme == nil and heard().Horde == nil, "the boss's track goes with the round")
W:SetAttribute(GA.WaypointLabel, "")
W:SetAttribute(GA.WavePhase, "Idle")
W:SetAttribute(GA.WaveIndex, 0)
W:SetAttribute(GA.PacingState, "Relax")
W:SetAttribute(GA.RoundState, "Lobby")
run(4)
check("the lobby", "Ambient", Music:getCue())
