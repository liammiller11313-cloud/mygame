--!strict
--[[
	SoundStart — where in its recording a sound begins.

	A recording can have half a second of nothing before what it is for, and a warning that waits
	for that comes after the blow it warns of. A row that AudioConfig calls `startsAt` says how far
	in its sound begins (`from`), and whoever is about to play a Sound says so here first:

	    SoundStart.set(sound, definition.from)   -- before every Play, with a start or without one

	By PlaybackRegion and not by TimePosition alone. The server makes the sounds of the world and
	other machines play them: the region is part of the Sound and goes with it, and a client that
	has not loaded the recording yet has it in hand when it has. TimePosition is not replicated the
	way a property is. It is set as well, for whoever plays the Sound right here, and says the same.

	A pooled Sound that is used again gets rid of the last one's here.
]]

-- Past the end of any recording: the region has a beginning, and no end of its own.
local NO_END = 60000

local SoundStart = {}

function SoundStart.set(sound: Sound, from: any)
	local at = if typeof(from) == "number" and from > 0 and from < NO_END then from else 0
	if at > 0 then
		sound.PlaybackRegion = NumberRange.new(at, NO_END)
		sound.PlaybackRegionsEnabled = true
		sound.TimePosition = at
	elseif sound.PlaybackRegionsEnabled then
		sound.PlaybackRegionsEnabled = false
		-- Written and not only read: Play begins where a script last put it.
		sound.TimePosition = 0
	end
end

return SoundStart
