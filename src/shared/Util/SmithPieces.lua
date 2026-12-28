--!strict
--[[
	SmithPieces — where the workbench's models lie ready, what they are called, and how one is put
	somewhere.

	The bench, its tools, the parts, the charms and the coats of paint are modeled in Blender and
	imported once (Assets/ImportedSmith, on the server). What the server found, and what it had to
	build out of blocks because no file is there, lies in two folders in ReplicatedStorage under these
	names. Each screen takes its copies from there for the bench (UI/Gunsmith/Scene) and for the gun in
	its hands, and the server its own for the gun everybody else sees (Util/GunParts).

	── EVERY PIECE HAS A FRAME OF ITS OWN ──────────────────────────────────────
	A sight's is the middle of its foot, a suppressor's the middle of the end that is screwed on, and a
	thing that stands on the bench has the bench's own. Whether a piece is one imported mesh or a model
	of blocks, its PIVOT is that frame, so `put(piece, frame)` is all it takes and nobody has to know
	where the middle of a mesh is. The points named below are attachments in it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SmithPieces = {
	Folder = "FL_Gunsmith",
	Coats = "FL_Coats",

	-- How a mesh's name begins, and with that what it is: something of the bench, a part of a gun, a
	-- charm, or a coat of paint: PT_M4A1_Blotch.
	Bench = "GS_",
	Part = "GP_",
	Charm = "GC_",
	Coat = "PT_",

	--[[ On every part that is put on a gun: the place it is in ("Sight", "Charm", "Plate"). Whoever
	     asks what a gun is made of asks for GunPieces.Attribute; this one says it came from the bench. ]]
	Mark = "FL_Smith",

	-- Points in a piece: what one looks along, where a light or a laser comes out, what glows, where
	-- the left hand goes.
	Line = "Line",
	Lens = "Lens",
	Glow = "Glow",
	Hold = "Hold",

	-- On the point that glows, where it is not the light bulb's: how wide the shine is, and its color.
	Wide = "FL_Wide",
	Tone = "FL_Tone",
}

-- The piece itself, which nobody writes to. Nil before the server has laid it out.
function SmithPieces.find(name: string): PVInstance?
	local folder = ReplicatedStorage:FindFirstChild(SmithPieces.Folder)
	local piece = folder and folder:FindFirstChild(name)
	return if piece and piece:IsA("PVInstance") then piece else nil
end

-- A copy of it, in no place yet.
function SmithPieces.take(name: string): PVInstance?
	local piece = SmithPieces.find(name)
	return if piece then piece:Clone() else nil
end

--[[ An empty model round its own 0, 0, 0. Until its pivot is written for the first time it is the middle of
     whatever is in it, and writing the value it already has may not count as that. So it is written twice. ]]
function SmithPieces.model(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.WorldPivot = CFrame.new(0, 1, 0)
	model.WorldPivot = CFrame.identity
	return model
end

-- Moves a piece so that its own frame is `frame`.
function SmithPieces.put(piece: PVInstance, frame: CFrame)
	if piece:IsA("BasePart") then
		piece.CFrame = frame * piece.PivotOffset:Inverse()
	else
		piece:PivotTo(frame)
	end
end

-- A point of a piece, where it is now, by one of the names above. Nil when the piece has none.
function SmithPieces.point(piece: Instance, name: string): Attachment?
	local found = piece:FindFirstChild(name, true)
	return if found and found:IsA("Attachment") then found else nil
end

return table.freeze(SmithPieces)
