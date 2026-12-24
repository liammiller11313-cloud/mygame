--!strict
--[[
	BoneController — a monster that is one skinned mesh, bent to where its parts are.

	Its body is a skeleton of parts nobody sees (server Assets/BoneRig). They are what is shot, posed
	(SpecialPoseController), made to flinch and thrown down, as with every other infected. What is seen is
	one mesh with bones in it, and here each of those is put where its part is, once a frame, just before
	the picture is drawn.

	So nothing has to be told what he is doing: a pose, a clip of Roblox's, a shove, the fall of a dead
	body, all of it is in the parts already.

	── WHAT IS WRITTEN ─────────────────────────────────────────────────────────
	Bone.Transform, which Roblox has for exactly this and does not send to anybody: every screen bends its
	own. A bone's Transform is seen from the bone above it, so they are done from the pelvis outward.
	A finger goes with no part. It hangs from its hand and feels about, each in its own time, by the
	clock the poses run by: held in a solo pause it is held as well, and a dead one keeps still.

	The mesh is found by its tag (Shared/Util/BoneSkin), alive in the horde, dead on the floor or stood
	up to be looked at.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BoneSkin = require(Shared.Util.BoneSkin)
local InfectedPose = require(Shared.Util.InfectedPose)
local Trove = require(Shared.Util.Trove)

local UiMotion = require(script.Parent.Parent.UI.UiMotion)

local BoneController = {}

type Bone_ = {
	inst: Bone,
	above: number, -- which of the row is the bone it hangs from, 0 for the mesh itself
	rest: CFrame, -- as it was built, seen from the one above
	part: BasePart?,
	at: CFrame, -- and where it is, seen from its part
	line: Vector3?, -- what sways: about this line of its own
	degrees: number,
	hz: number,
	phase: number,
	world: CFrame,
}
type Skin = {
	mesh: MeshPart,
	model: Model?,
	size: number, -- the mesh's height when its bones were read, 0 for "not yet"
	row: { Bone_ },
	askAt: number,
	drift: number,
	stopped: number?, -- when it died, by the clock its fingers move by
	coming: RBXScriptConnection,
}

-- A body that is still arriving does not have all of its parts. It is asked about again.
local RETRY = 0.25
-- Further off than this nobody sees a finger move, and the rest is done every other frame.
local FINE = 90
local FAR = 220

local trove = Trove.new()
local skins: { [MeshPart]: Skin } = {}
local frame = 0

--[[ The row of its bones, each after the one it hangs from. Nil while something of the body is missing. ]]
local function read(mesh: MeshPart): { Bone_ }?
	local model = mesh:FindFirstAncestorWhichIsA("Model")
	if not model then
		return nil
	end
	local row: { Bone_ } = {}
	local whole = true
	local height = mesh.Size.Y
	local function walk(under: Instance, above: number)
		for _, bone in under:GetChildren() do
			if not bone:IsA("Bone") then
				continue
			end
			local name, at = bone:GetAttribute(BoneSkin.Part), bone:GetAttribute(BoneSkin.At)
			local sway, beat = bone:GetAttribute(BoneSkin.Sway), bone:GetAttribute(BoneSkin.Beat)
			local part = if typeof(name) == "string" then model:FindFirstChild(name) else nil
			if typeof(name) == "string" and not (part and part:IsA("BasePart")) then
				whole = false
			end
			local lies = if typeof(at) == "CFrame" then at else CFrame.identity
			local swings = typeof(sway) == "Vector3" and sway.Magnitude > 0.01 and typeof(beat) == "Vector2"
			table.insert(row, {
				inst = bone,
				above = above,
				rest = bone.CFrame,
				part = if part and part:IsA("BasePart") then part else nil,
				at = CFrame.new(lies.Position * height) * lies.Rotation,
				line = if swings then (sway :: Vector3).Unit else nil,
				degrees = if swings then (sway :: Vector3).Magnitude else 0,
				hz = if swings then (beat :: Vector2).X else 0,
				phase = if swings then (beat :: Vector2).Y else 0,
				world = CFrame.identity,
			})
			walk(bone, #row)
		end
	end
	walk(mesh, 0)
	return if whole and #row > 0 then row else nil
end

local function bend(skin: Skin, clock: number, fine: boolean)
	local mesh = skin.mesh
	local from = mesh.CFrame
	for _, bone in skin.row do
		local free = (if bone.above > 0 then skin.row[bone.above].world else from) * bone.rest
		local part = bone.part
		local world = free
		if part and part.Parent then
			world = part.CFrame * bone.at
		elseif bone.line and fine then
			local turn = math.sin(2 * math.pi * (bone.hz * (clock + skin.drift) + bone.phase))
			world = free * CFrame.fromAxisAngle(bone.line, math.rad(bone.degrees) * turn)
		end
		bone.world = world
		bone.inst.Transform = free:ToObjectSpace(world)
	end
end

local function step()
	if next(skins) == nil then
		return
	end
	frame += 1
	local now = os.clock()
	local clock = InfectedPose.clock(Workspace:FindFirstChild("Infected"), Workspace:GetServerTimeNow())
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local calm = UiMotion.isReduced()
	for mesh, skin in skins do
		if not mesh:IsDescendantOf(Workspace) then
			continue
		end
		if skin.size ~= mesh.Size.Y then
			-- Not read yet, or made bigger since.
			if now < skin.askAt then
				continue
			end
			skin.askAt = now + RETRY
			local row = read(mesh)
			if not row then
				continue
			end
			skin.row, skin.size = row, mesh.Size.Y
			skin.model = mesh:FindFirstAncestorWhichIsA("Model")
		end
		local distance = (mesh.Position - eye).Magnitude
		if distance > FAR and frame % 2 == 0 then
			continue
		end
		if
			not skin.stopped
			and skin.model
			and skin.model:GetAttribute(Attributes.Infected.IsDead) == true
		then
			skin.stopped = clock
		end
		bend(skin, skin.stopped or clock, distance < FINE and not calm)
	end
end

local function track(mesh: Instance)
	if mesh:IsA("MeshPart") and not skins[mesh] then
		local skin: Skin
		skin = {
			mesh = mesh,
			model = nil,
			size = 0,
			row = {},
			askAt = 0,
			-- So that two of them do not feel about in step.
			drift = (os.clock() * 7.31) % 60,
			stopped = nil,
			--[[ The mesh can be here before the last of its bones is, and then the row is short of a limb.
			     So whatever comes after has it read again. ]]
			coming = mesh.DescendantAdded:Connect(function(late)
				if late:IsA("Bone") then
					skin.size = 0
				end
			end),
		}
		skins[mesh] = skin
	end
end

local function untrack(mesh: Instance)
	local skin = skins[mesh :: MeshPart]
	if skin then
		skin.coming:Disconnect()
		skins[mesh :: MeshPart] = nil
	end
end

--[[ Where a bone of this mesh has been put, for the tests. ]]
function BoneController:rowOf(mesh: MeshPart): { any }?
	local skin = skins[mesh]
	return if skin and skin.size > 0 then skin.row else nil
end

function BoneController:init() end

function BoneController:start()
	for _, mesh in CollectionService:GetTagged(BoneSkin.Tag) do
		track(mesh)
	end
	trove:connect(CollectionService:GetInstanceAddedSignal(BoneSkin.Tag), track)
	trove:connect(CollectionService:GetInstanceRemovedSignal(BoneSkin.Tag), untrack)
	trove:connect(RunService.RenderStepped, step)
end

function BoneController:destroy()
	trove:destroy()
	for mesh in skins do
		untrack(mesh)
	end
end

return BoneController
