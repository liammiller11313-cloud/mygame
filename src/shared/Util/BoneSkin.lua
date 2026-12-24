--!strict
--[[
	BoneSkin — what is written on a body that is one mesh with bones in it.

	Some monsters come as a single skinned mesh: there is no arm to shoot at and no leg to pose, only
	bones that bend it. This game goes by parts, for hits, poses, flinches and falls alike. So the
	server gives such a body a skeleton of parts nobody sees (Assets/BoneRig), and every screen puts
	its bones where those parts are (Effects/BoneController). Whatever moves the parts moves him: a
	pose, a clip, a fall.

	Both read the names here. They are on the template, so they come with every copy of it.
]]

local BoneSkin = {}

-- CollectionService, on the mesh.
BoneSkin.Tag = "FL_BoneSkin"
-- On the model: it is one piece, and no limb of it can come off.
BoneSkin.Whole = "FL_OneSkin"

-- On a bone: the name of the part it goes with, and where it is, seen from that part. Lengths are in
-- heights of the mesh, so it is right at any size.
BoneSkin.Part = "FL_BonePart"
BoneSkin.At = "FL_BoneAt"

--[[ On a bone that goes with none (a finger): it hangs from the bone above it and sways by itself.
     A Vector3, the line it turns about in its own axes, as long as the degrees it goes each way; and
     a Vector2, how often a second, and how far through that it begins, 0 to 1. ]]
BoneSkin.Sway = "FL_BoneSway"
BoneSkin.Beat = "FL_BoneBeat"

-- Whether `model` is one piece, dead or alive.
function BoneSkin.isWhole(model: Instance): boolean
	return model:GetAttribute(BoneSkin.Whole) == true
end

--[[ Whether `part` is the box such a body walks in, which no shot may meet. It is as wide as his shoulders,
     and he is made of wire: most of it stands in the open air between his arms and his spine, where one
     sees the wall behind him. It has to be solid, and a solid part stops a ray whatever its CanQuery says,
     so whoever casts a shot asks here (RaycastUtil's pierce and firstMet). On every other kind that box is
     inside the body. ]]
function BoneSkin.isWalkBox(part: Instance): boolean
	local model = part.Parent
	return part.Name == "HumanoidRootPart" and model ~= nil and BoneSkin.isWhole(model)
end

return table.freeze(BoneSkin)
