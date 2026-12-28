--!nonstrict
--[[
	SplashLoad: fetches what the menu needs right after the loading screen, and says how far it is.

	The menu used to open on whatever had arrived: its photograph, the mode cards and the maps
	filled in one by one while somebody new was looking at them. So they are asked for while the
	studio's picture is up, and the bar at the foot of it counts them.

	── IN SMALL LOTS ───────────────────────────────────────────────────────────
	A few at a time, in the order in which they will be seen. All at once would be quicker on a fast
	line, and on an old phone it is a second in which nothing moves, in the middle of the start of
	everything else. Nothing waits for this: it runs beside the other controllers, and goes on behind
	the menu if somebody is through the screen before it is done.

	── WHAT DOES NOT COME ──────────────────────────────────────────────────────
	counts as done. The bar says how much there is still to wait for, and there is nothing to wait for
	from a picture that was refused; the menu has an answer for each that is missing. That one is wrong
	is for UI/ImageCheck and Audio/SoundCheck to say. A lot that is not answered at all is left
	after LOT_WAIT and the next one asked for.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Device = require(Shared.Util.Device)
local MapConfig = require(Shared.Config.MapConfig)
local UITheme = require(Shared.Config.UITheme)

local LOT = { Mobile = 2, Tablet = 3, Desktop = 4 }
local LOT_WAIT = 5

-- What the menu's own buttons and its title sound with.
local CLICKS = { "MenuHover", "MenuConfirm", "MenuBack", "MenuPage", "TubeStrike", "PullChain", "Slam" }

local SplashLoad = {}
SplashLoad.__index = SplashLoad

--[[ Everything there is to fetch, each once, as PreloadAsync takes it: a picture as a label that
     shows it, because what it says of a bare id is not about the picture (UI/ImageCheck). ]]
local function wanted(): { any }
	local out, seen = {}, {}
	local function add(id: any, class: string?)
		if typeof(id) ~= "string" or id == "" or seen[id] then
			return
		end
		seen[id] = true
		if class == "ImageLabel" then
			local label = Instance.new("ImageLabel")
			label.Image = id
			table.insert(out, label)
		elseif class == "Sound" then
			local sound = Instance.new("Sound")
			sound.SoundId = id
			table.insert(out, sound)
		else
			table.insert(out, id)
		end
	end

	-- The type first: the bar's own words are in it, and the game's title.
	for _, face in UITheme.Face do
		add(face.Family)
	end
	add(UITheme.Backdrop.Image, "ImageLabel")
	for _, name in CLICKS do
		local cue = AudioConfig.UI[name]
		if cue then
			add(cue.id, "Sound")
		end
	end
	for _, picture in UITheme.ModeCard.Pictures do
		add(picture.image, "ImageLabel")
	end
	for _, map in MapConfig.Maps do
		add(map.image, "ImageLabel")
	end
	for _, map in MapConfig.Maps do
		add(map.backdrop, "ImageLabel")
	end
	return out
end

--[[ Begins. `first` is what the screen itself shows and plays: it is asked for at the same moment and
     beside the rest, so that a picture that never answers holds up nothing. `came` is called for each
     of those with whether it did. ]]
function SplashLoad.start(first: { Instance }, came: (item: Instance, ok: boolean) -> ())
	local self = setmetatable({ done = 0, total = 0, coming = 0, stopped = false }, SplashLoad)
	local list = wanted()
	self.total = #first + #list
	local many = Device.pick(LOT, LOT.Desktop)

	-- Fetches these, and counts each as it is answered for.
	local function fetch(items: { any }, each: ((ok: boolean) -> ())?)
		local answered, over = 0, false
		self.coming += #items
		local function count(to: number)
			self.done += to - answered
			self.coming -= to - answered
			answered = to
		end
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(items, function(_, status: any)
					if not over then
						count(math.min(answered + 1, #items))
						if each then
							each(status == Enum.AssetFetchStatus.Success)
						end
					end
				end)
			end)
			over = true
		end)
		local waited = 0
		while not over and waited < LOT_WAIT do
			waited += task.wait()
		end
		over = true
		count(#items)
	end

	for _, item in first do
		task.spawn(function()
			local answer = false
			fetch({ item }, function(ok)
				answer = ok
			end)
			came(item, answer)
		end)
	end
	task.spawn(function()
		for index = 1, #list, many do
			if self.stopped then
				return
			end
			fetch(table.move(list, index, math.min(index + many - 1, #list), 1, {}))
			-- A frame for everything else, however fast it goes.
			task.wait()
		end
	end)
	return self
end

-- How much of it is here, 0 to 1.
function SplashLoad:share(): number
	return if self.total > 0 then self.done / self.total else 1
end

-- And how much will be, once what is being fetched now has come.
function SplashLoad:nextShare(): number
	return if self.total > 0 then math.min((self.done + math.max(self.coming, 1)) / self.total, 1) else 1
end

function SplashLoad:isDone(): boolean
	return self.done >= self.total
end

-- No more of it, for a player who is in a round and will not see the menu for a while.
function SplashLoad:stop()
	self.stopped = true
end

return SplashLoad
