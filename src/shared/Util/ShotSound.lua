--!strict
--[[
	ShotSound — what a shot sounds like, with what is on the gun.

	A plain gun has the row AudioConfig.WeaponFire has for it, the very same one. One with a suppressor
	(WeaponDefinition's `quiet`) has the recording of a suppressed shot, at the height and the loudness
	of its kind of gun (AudioConfig.Suppressed). How much it matters is the gun's own. It is heard from
	less far away, by zombies too: that is the server's to work out (InfectedService), and here it is
	only how far a friend hears it.

	── WITHOUT THAT RECORDING ──────────────────────────────────────────────────
	Where Roblox refuses it, a suppressed gun has its own shot, muffled: shorter, much softer, a little
	deeper, and with everything sharp taken out of it. What is left is the thump of the action, which is
	all one hears of the real thing from a few steps away. The row says `dull` for that last part, and
	whoever plays it puts a filter in front of the Sound (client/Audio/Dull).

	── ONE ROW A GUN ───────────────────────────────────────────────────────────
	AudioService tells sounds apart by their rows, so a gun's quiet row is made once and handed out
	again. It is made anew when the row it comes from has changed: a recording Roblox refuses goes back
	to an old one in place (Util/SoundStandIn).
]]

local AudioConfig = require(script.Parent.Parent.Config.AudioConfig)

type SoundDefinition = AudioConfig.SoundDefinition

local ShotSound = {}

-- The gun's own shot, muffled.
local SOFTER = 0.42
local DEEPER = 0.94
-- Seconds of the recording, and how many of those fade. The crack is over in the first few hundredths.
local LENGTH, FADE = 0.3, 0.24
-- Of how far the gun is heard by other players, and never less than a room.
local CARRIES, ROOM = 0.45, 90

local made: { [string]: { from: SoundDefinition, id: string, ids: { string }?, row: SoundDefinition } } = {}

-- `from` is the kind's own row, or the gun's where there is none to be had.
local function quietRow(row: SoundDefinition, from: SoundDefinition): SoundDefinition
	local quiet: any = table.clone(from)
	quiet.standIn = nil
	if from == row then
		quiet.volume = row.volume * SOFTER
		quiet.pitchMin = row.pitchMin * DEEPER
		quiet.pitchMax = row.pitchMax * DEEPER
		quiet.length = LENGTH
		quiet.fadeOut = FADE
		quiet.dull = true
	end
	quiet.rollOffMin = row.rollOffMin
	quiet.rollOffMax = math.max(row.rollOffMax * CARRIES, ROOM)
	quiet.priority = row.priority
	-- Which of AudioService's budgets it is billed to: a shot's.
	quiet.category = "WeaponFire"
	return table.freeze(quiet)
end

-- `quiet` as the gun's definition has it, or nil. Nil for a weapon without a sound of its own.
function ShotSound.of(weaponId: string, quiet: number?): SoundDefinition?
	local row = AudioConfig.WeaponFire[weaponId]
	if not row or not quiet or quiet >= 1 or AudioConfig.QuietByItself[weaponId] then
		return row
	end
	local kind = AudioConfig.suppressedShot(weaponId)
	local from = if not kind.refused and AudioConfig.isConfigured(kind) then kind else row
	local entry = made[weaponId]
	if not entry or entry.from ~= from or entry.id ~= from.id or entry.ids ~= from.ids then
		entry = { from = from, id = from.id, ids = from.ids, row = quietRow(row, from) }
		made[weaponId] = entry
	end
	return entry.row
end

return table.freeze(ShotSound)
