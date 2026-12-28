--!strict
--[[
	BoardModel — what boards look like (Level/BoardService): the planks that lean at the workbench, a set across an
	opening, and the two on somebody's back.

	Plain planks of three tones of old wood. Everything here is built out of parts and nothing is looked for in the
	place, so there are boards on every map. Nothing runs at require time and nothing is parented.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Openings = require(Shared.Util.Openings)

local GunBenchModel = require(script.Parent.GunBenchModel)

local BoardModel = {}

local TONES = table.freeze({
	Color3.fromRGB(134, 100, 64),
	Color3.fromRGB(118, 86, 54),
	Color3.fromRGB(146, 113, 76),
	Color3.fromRGB(126, 95, 66),
})
local POST = Color3.fromRGB(92, 68, 45)

local function piece(name: string, size: Vector3, frame: CFrame, color: Color3): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.CFrame = frame
	made.Color = color
	made.Material = Enum.Material.Wood
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Anchored = true
	made.CanCollide = false
	made.CanTouch = false
	made.CanQuery = false
	return made
end

--[[ One plank of a set, solid to everybody. The gaps between two are left open on purpose: one sees them come, and
     shoots through. ]]
function BoardModel.plank(at: Openings.Piece, index: number, seed: number): Part
	local made = piece("Plank", at.size, at.frame, TONES[(seed + index) % #TONES + 1])
	made.CanCollide = true
	made.CanQuery = true
	return made
end

--[[ What a set starts with, before the first plank is up: the two posts. Its pivot is at a survivor's chest, for
     that is where a hand reaches to and distances to it are measured from. ]]
function BoardModel.set(opening: Openings.Opening): Model
	local model = Instance.new("Model")
	model.Name = "Nailed Boards"
	for _, post in Openings.posts(opening) do
		local made = piece("Post", post.size, post.frame, POST)
		made.Parent = model
	end
	model.WorldPivot = opening.frame * CFrame.new(0, 3, 0)
	return model
end

-- ── at the workbench ────────────────────────────────────────────────────────

--[[ They stand on end beside the bench, within the room its own place was found for (Level/BenchSpot), so there is
     never a wall or a door behind them that somebody would have to be told about. `side` is 1 for its right end and
     -1 for its left, in the bench's own frame. ]]
local STACK = table.freeze({
	{ x = 0.12, z = 0.7, high = 4.7, lean = 3 },
	{ x = 0.3, z = -0.35, high = 5.2, lean = 5 },
	{ x = 0.2, z = -1.25, high = 4.4, lean = 2 },
	{ x = 0.42, z = 0.15, high = 4.1, lean = 7 },
})
local THIN = 0.16
local BODY_HALF = 5.2

function BoardModel.stack(bench: Model, side: number): Model?
	local body = bench.PrimaryPart
	if not body then
		return nil
	end
	local floor = body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0)
	local model = Instance.new("Model")
	model.Name = "Boards"
	for index, one in STACK do
		local turn = CFrame.Angles(0, 0, math.rad(one.lean) * side)
		local frame = floor
			* CFrame.new(side * (BODY_HALF + one.x + math.sin(math.rad(one.lean)) * one.high / 2), 0, one.z)
			* turn
			* CFrame.new(0, one.high / 2, 0)
		local made = piece("Plank", Vector3.new(THIN, one.high, 0.86), frame, TONES[index % #TONES + 1])
		-- Looked at, and shot at, as what it is; walked through, as the rest of the bench's pieces are.
		made.CanQuery = true
		made.Parent = model
	end
	model.WorldPivot = floor * CFrame.new(side * (BODY_HALF + 0.3), 2.5, 0)
	return model
end

-- Half of what the bench is wide, for whoever asks which end of it is free.
BoardModel.End = GunBenchModel.Half

-- ── on a back ───────────────────────────────────────────────────────────────

local PACK = "FL_CarriedBoards"

--[[ Two planks crossed on somebody's back while they carry any. Under the medkit, which hangs further out
     (Survivors/CarryVisualService). ]]
function BoardModel.wear(character: Model?, carried: number)
	if not character then
		return
	end
	local worn = character:FindFirstChild(PACK)
	if carried <= 0 then
		if worn then
			worn:Destroy()
		end
		return
	end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if worn or not torso or not torso:IsA("BasePart") then
		return
	end
	local model = Instance.new("Model")
	model.Name = PACK
	for index, turn in { 28, -28 } do
		local offset = CFrame.new(0, -0.1, torso.Size.Z / 2 + 0.02 + index * 0.11)
			* CFrame.Angles(0, 0, math.rad(turn))
		local made = piece("Plank", Vector3.new(0.42, 3, 0.1), torso.CFrame * offset, TONES[index])
		made.Massless = true
		made.Anchored = false
		local weld = Instance.new("Weld")
		weld.Part0 = torso
		weld.Part1 = made
		weld.C0 = offset
		weld.Parent = made
		made.Parent = model
	end
	model.Parent = character
end

return table.freeze(BoardModel)
