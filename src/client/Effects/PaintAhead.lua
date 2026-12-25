--!nonstrict
--[[
	PaintAhead — has the pictures of meshes fetched before the meshes are seen, in the middle of a round.

	What a mesh is painted with (SurfaceAppearance) cannot be asked for. PreloadAsync does nothing with it:
	Roblox fetches those pictures when the mesh is first drawn, and until they are there it is plain white. A
	helicopter that is seen for the first time as it comes over the roofs was white for all of its first shot.

	So it is drawn before that. In the lobby the menu hides what is drawn there for this (Effects/IntroController,
	UI/Gunsmith/Ahead). In a round nothing covers the picture, so here it is drawn on the glass instead: in one
	small ViewportFrame in the corner, under everything else, without a light on it, that lets all of the picture
	behind it through but a fiftieth. A few meshes at a time, and the others wait behind its camera: they are
	still there then, and what is fetched for them is not thrown out again.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local PaintAhead = {}

-- How large the frame is, in px, and how much of what is behind it comes through. At 1 it would not be drawn at all.
local SIDE, CLEAR = 160, 0.98
-- So many in a row and so many rows at a time, each of this size, in studs.
local ACROSS, DOWN = 2, 2
local SIZE, APART = 1, 1.1
-- Where its camera stands, how much it sees, and where the others wait.
local BEFORE, SEES = 4, 34
local BEHIND = CFrame.new(0, 0, 60)

--[[ Draws `parts` in turn, `seconds` a few of them, until what it answers is called. They are only copied. ]]
function PaintAhead.start(parts: { BasePart }, seconds: number): () -> ()
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui or #parts == 0 then
		return function() end
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_PaintAhead"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.PaintAhead

	local view = Instance.new("ViewportFrame")
	view.Name = "Paint"
	view.BackgroundTransparency = 1
	view.ImageTransparency = CLEAR
	view.Ambient, view.LightColor = Color3.new(), Color3.new()
	view.Size = UDim2.fromOffset(SIDE, SIDE)
	view.Parent = gui

	local camera = Instance.new("Camera")
	camera.FieldOfView = SEES
	camera.CFrame = CFrame.new(0, 0, BEFORE)
	camera.Parent = view
	view.CurrentCamera = camera

	local copies = {}
	for index, part in parts do
		local copy = part:Clone()
		local size = copy.Size
		copy.Size = size * (SIZE / math.max(size.X, size.Y, size.Z, 0.001))
		copy.Anchored = true
		copy.CFrame = BEHIND
		copy.Parent = view
		copies[index] = copy
	end
	gui.Parent = playerGui

	local on = true
	task.spawn(function()
		local all = ACROSS * DOWN
		local first = 0
		while on do
			for index, copy in copies do
				local place = index - first - 1
				if place < 0 or place >= all then
					copy.CFrame = BEHIND
				else
					copy.CFrame = CFrame.new(
						(place % ACROSS - (ACROSS - 1) / 2) * APART,
						(place // ACROSS - (DOWN - 1) / 2) * APART,
						0
					)
				end
			end
			first = if first + all < #copies then first + all else 0
			task.wait(seconds)
		end
	end)

	return function()
		on = false
		gui:Destroy()
	end
end

return table.freeze(PaintAhead)
