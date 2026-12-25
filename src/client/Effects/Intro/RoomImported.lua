--!nonstrict
--[[
	RoomImported — the furniture of THE LAST QUIET NIGHT, and the street outside, as meshes, where the place has
	them. How they are asked for and handed on is Effects/ImportedPieces; what is said here is what this house
	needs of it.

	What takes the place of what is RoomKit's to know (`thing` and `has`). What glows of the household is Wally's
	belly, the lamp's shade and the light over the counter.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FilmPieces = require(ReplicatedStorage:WaitForChild("Shared").Util.FilmPieces)

local ImportedPieces = require(script.Parent.Parent.ImportedPieces)

-- What throws no shadow: what glows, what lies flat, and what is too small for anybody to miss it.
local NO_SHADOW = {
	WallyBelly = true,
	WallyShine = true,
	KitchenGlow = true,
	KitchenLamp = true,
	LampShade = true,
	Pendant = true,
	ChainLink = true,
	Kernel = true,
	Popcorn = true,
	Rug = true,
	DoorMat = true,
	Magazine = true,
	Calendar = true,
	FrameA = true,
	FrameB = true,
	FrameC = true,
	FrameD = true,
	FrameE = true,
}
-- The same of the street. (The lantern's cage stands round its own lamp, and glass is not there for a light.)
local NO_SHADOW_OUTSIDE = {
	PorchLantern = true,
	Path = true,
	CarGlass = true,
	WreckGlass = true,
	HeadLamps = true,
	TailLamps = true,
	BarRed = true,
	BarBlue = true,
}

-- Off the wall by so much: the stripes of the paper stand out of it, further than a sheet or a canvas hangs.
local FORWARD, BACK = Vector3.new(0, 0, 0.045), Vector3.new(0, 0, -0.045)
local OFF = { Calendar = FORWARD, FrameA = BACK, FrameB = BACK, FrameC = BACK, FrameD = BACK, FrameE = BACK }

local RoomImported = {}

-- Asks for the meshes, and does not wait for them. Answers something that `ready` can be asked of.
function RoomImported.load()
	return ImportedPieces.load({
		{ set = FilmPieces.Room, flat = NO_SHADOW, off = OFF },
		{ set = FilmPieces.Street, flat = NO_SHADOW_OUTSIDE },
	})
end

return RoomImported
