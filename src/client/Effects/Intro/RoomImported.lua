--!nonstrict
--[[
	RoomImported — the furniture of THE LAST QUIET NIGHT as meshes, where the place has them.

	The server has laid them ready in the room's own frame (Assets/ImportedRoom, and Shared/Util/RoomPieces for
	what is written on them). This asks for them while the film is getting ready, and hands them to whoever builds
	the thing: a mesh takes the place of the parts that would have been built, and those are not built at all
	(RoomKit's `thing` and `has`). A piece that is not there, or whose shape and pictures did not come in time,
	is not in the list, and that one thing is built out of parts. So nothing changes on the screen later.

	── WHAT GLOWS ──────────────────────────────────────────────────────────────
	A mesh with its pictures on cannot shine by itself. So what glows is there twice: a bare one in Neon,
	whose color Room sets, and over that, a hair larger and half clear, the one with the pictures, through which
	it shines. That is Wally's belly, the lamp's shade and the light over the counter.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RoomPieces = require(Shared.Util.RoomPieces)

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
-- How much of a glow comes through the pictures over it, and how much larger they are.
local THROUGH, OVER = 0.55, 1.012

-- Off the wall by so much: the stripes of the paper stand out of it, further than a sheet or a canvas hangs.
local FORWARD, BACK = Vector3.new(0, 0, 0.045), Vector3.new(0, 0, -0.045)
local OFF = { Calendar = FORWARD, FrameA = BACK, FrameB = BACK, FrameC = BACK, FrameD = BACK, FrameE = BACK }

local RoomImported = {}
RoomImported.__index = RoomImported

--[[ One piece. `parts` are the server's own and are only copied: `at` is each one's place in the piece's frame, which
     is the room's, or for what is held its own. ]]
local Piece = {}
Piece.__index = Piece

local function copy(piece, row, frame: CFrame, parent: Instance): BasePart
	local part = row.part:Clone()
	part.Name = piece.name
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = not NO_SHADOW[piece.name]
	part.CFrame = frame * row.at
	part.Parent = parent
	return part
end

--[[ A copy of it with its frame at `frame`. Answers its parts, each with its place in that frame: { part, offset }. ]]
function Piece:put(frame: CFrame, parent: Instance): { any }
	local list = {}
	for _, row in self.parts do
		table.insert(list, { part = copy(self, row, frame, parent), offset = row.at })
	end
	return list
end

-- And where it lies when nobody holds it, in a room that is at `room`.
function Piece:stand(room: CFrame, parent: Instance): { any }
	return self:put(if self.rest then room * self.rest else room, parent)
end

--[[ One that glows: answers the bare ones, whose color is the glow's. ]]
function Piece:glow(room: CFrame, parent: Instance, color: Color3): { BasePart }
	local bare = {}
	for _, each in self:stand(room, parent) do
		local part = each.part
		for _, child in part:GetChildren() do
			child:Destroy()
		end
		if part:IsA("MeshPart") then
			part.TextureID = ""
		end
		part.Material = Enum.Material.Neon
		part.Color = color
		table.insert(bare, part)
	end
	for _, each in self:stand(room, parent) do
		each.part.Size *= OVER
		each.part.Transparency = THROUGH
	end
	return bare
end

--[[ Asks for the meshes, and does not wait for them. Answers something that `ready` can be asked of. ]]
function RoomImported.load()
	local self = setmetatable({ began = os.clock(), pieces = {}, waiting = 0, done = false }, RoomImported)
	local folder = ReplicatedStorage:FindFirstChild(RoomPieces.Folder)
	if not folder then
		return self
	end
	local found = {}
	for _, part in folder:GetChildren() do
		if part:IsA("BasePart") then
			local name = string.sub(part.Name, #RoomPieces.Prefix + 1)
			local piece = found[name]
			if not piece then
				piece = setmetatable({ name = name, parts = {} }, Piece)
				piece.rest = part:GetAttribute(RoomPieces.Rest)
				piece.hinge = part:GetAttribute(RoomPieces.Hinge)
				piece.axis = part:GetAttribute(RoomPieces.Axis)
				piece.grip = part:GetAttribute(RoomPieces.Grip)
				found[name] = piece
			end
			table.insert(piece.parts, { part = part, at = part.CFrame + (OFF[name] or Vector3.zero) })
		end
	end
	for name, piece in found do
		self.waiting += 1
		task.spawn(function()
			local wanted = {}
			for _, row in piece.parts do
				table.insert(wanted, row.part)
				for _, picture in row.part:GetChildren() do
					table.insert(wanted, picture)
				end
			end
			local came = true
			local ok = pcall(function()
				ContentProvider:PreloadAsync(wanted, function(_content: string, status: Enum.AssetFetchStatus)
					if
						status == Enum.AssetFetchStatus.Failure
						or status == Enum.AssetFetchStatus.TimedOut
					then
						came = false
					end
				end)
			end)
			if self.done then
				return
			end
			self.waiting -= 1
			if ok and came then
				self.pieces[name] = piece
			end
		end)
	end
	return self
end

--[[ Waits for them until `seconds` after they were asked for, and answers what is there by then, by name. `breathe` is
     called in between: it throws when nobody is waiting for the film any more. What comes later is too late. ]]
function RoomImported:ready(seconds: number, breathe: () -> ()): { [string]: any }
	while self.waiting > 0 and os.clock() - self.began < seconds do
		task.wait()
		breathe()
	end
	return table.clone(self.pieces)
end

function RoomImported:destroy()
	self.done = true
	table.clear(self.pieces)
end

return RoomImported
