--!strict
--[[
	SoundStandIn — a new recording that Roblox will not give out goes back to the old one.

	Audio is licensed per place. An id can play for whoever uploaded it and be refused to this
	game: private, moderated, taken down since. AudioConfig is full of cues that used to borrow
	another cue's sample at another pitch, and a cue that was given a recording of its own keeps
	what it had in `standIn`. So a refusal costs the new sound and not the cue: a Charger that
	bellows with a borrowed voice is a warning, and a silent one is not.

	The row itself is changed, in place. Everything that plays a cue holds the row and reads it
	when it plays, so nobody has to be told.

	── WHO ASKS ────────────────────────────────────────────────────────────────
	Every client for itself: Audio/SoundCheck fetches the whole bank anyway and says what did
	not come. And the server, because a sound it puts in the world is one id for everybody
	(AudioService:start calls `ask`).
]]

local ContentProvider = game:GetService("ContentProvider")

local AudioConfig = require(script.Parent.Parent.Config.AudioConfig)

local SoundStandIn = {}

-- What a stand-in brings back. How far a cue carries and how much it matters is the cue's own.
local BROUGHT = { "id", "ids", "volume", "pitchMin", "pitchMax", "length", "fadeOut", "from" }

-- Every id that was refused so far.
local gone: { [string]: boolean } = {}

--[[ Recordings the game has had since its first weeks, to ask with. See `ask`. ]]
local KNOWN = { AudioConfig.Id.PistolShot, AudioConfig.Id.ShotgunBlast, AudioConfig.Id.M4Shot }

--[[ Every row that has a stand-in, with its name: banks of rows, and banks one level deeper. ]]
local function each(visit: (row: any, label: string) -> ())
	for category, bank in AudioConfig :: any do
		if typeof(category) ~= "string" or typeof(bank) ~= "table" then
			continue
		end
		for key, entry in bank do
			if typeof(entry) ~= "table" then
				continue
			end
			local label = string.format("%s.%s", category, tostring(key))
			if entry.standIn then
				visit(entry, label)
			elseif entry.id == nil and entry.ids == nil then
				for inner, row in entry do
					if typeof(row) == "table" and row.standIn then
						visit(row, label .. "." .. tostring(inner))
					end
				end
			end
		end
	end
end

--[[ `id` was refused: every cue with a stand-in that plays it has what it had before. If that has a
     stand-in too, it is the next in line, and is had at once where the first was refused already. One
     of several recordings is only taken off its list. Returns the cues' names. ]]
function SoundStandIn.refuse(id: string): { string }
	gone[id] = true
	local back = {}
	each(function(row: any, label: string)
		if row.ids then
			local at = table.find(row.ids, id)
			if at and #row.ids > 1 then
				local left = table.clone(row.ids)
				table.remove(left, at)
				row.ids = left
				row.id = left[1]
				return
			elseif not at then
				return
			end
		elseif row.id ~= id then
			return
		end
		repeat
			local was = row.standIn
			for _, field in BROUGHT do
				row[field] = was[field]
			end
			row.standIn = was.standIn
		until not row.standIn or not gone[row.id]
		row.refused = id
		table.insert(back, label)
	end)
	table.sort(back)
	return back
end

local function refused(id: string): boolean
	local sound = Instance.new("Sound")
	sound.SoundId = id
	local status: any = nil
	ContentProvider:PreloadAsync({ sound }, function(_content: string, fetchStatus: any)
		status = fetchStatus
	end)
	sound:Destroy()
	return status == Enum.AssetFetchStatus.Failure
end

--[[
	The server's own question, once, in its own thread: which of the new recordings are refused
	here. `report` hears each, with the cues that went back.

	Nothing promises that a server can fetch a sound at all, and one that cannot would call every
	recording refused. So it first asks for some that this game has played all along, and is only
	believed about the new ones if one of those came. A refusal has to be heard twice.
]]
function SoundStandIn.ask(report: (id: string, cues: { string }) -> ())
	local new: { string } = {}
	each(function(row: any)
		for _, id in row.ids or { row.id } do
			if id ~= "" and not table.find(new, id) then
				table.insert(new, id)
			end
		end
	end)
	table.sort(new)
	task.spawn(function()
		-- It throws where it cannot run at all. Then nothing is known, and nothing changes.
		pcall(function()
			local can = false
			for _, id in KNOWN do
				can = can or not refused(id)
			end
			if not can then
				return
			end
			for _, id in new do
				if refused(id) and refused(id) then
					report(id, SoundStandIn.refuse(id))
				end
			end
		end)
	end)
end

return SoundStandIn
