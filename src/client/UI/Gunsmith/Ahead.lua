--!nonstrict
--[[
	Ahead — what the workbench looks like, fetched before it is looked at.

	Everything on the bench has its pictures in a SurfaceAppearance, and PreloadAsync does nothing for one
	(Roblox's own page on it says so): only the shapes come that way. What makes the engine fetch such a
	picture is a part that is drawn with it. So a few of them are drawn, small, where nobody sees them:

	  under the menu     one piece of each file of the bench, before the camera, while the menu covers the
	                     whole picture. Four or five pictures are all that the bench, its tools, the parts
	                     and the charms have between them.
	  under a tag        the coats of paint of the gun on the mat, in the drawer with the cans, each behind a
	                     tag that hangs on the glass (UI/Gunsmith/Drawer).

	Without the imported files there is nothing to fetch, and nothing here does anything.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPaint = require(Shared.Util.GunPaint)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local Registry = require(Shared.Util.Registry)
local SmithPieces = require(Shared.Util.SmithPieces)

local Ahead = {}

-- One out of each file, and so out of each set of pictures.
local ONE_OF_EACH = { "GS_Mat", "GS_Mug", "GP_RedDot", "GC_Wally", "GS_Card_Bone" }
-- How large each is, how far before the camera, and how far from the next, in studs.
local SMALL, BEFORE, APART = 0.12, 1, 0.15
-- The camera may move behind the menu: they are put before it anew so often, in seconds.
local EVERY = 1
-- And a coat's square in the drawer.
local SQUARE = 0.05

local shown: Folder? = nil

-- A copy that is only there to be drawn. Nil for one that has no picture.
local function small(from: Instance?, size: number): MeshPart?
	if not from or not from:IsA("MeshPart") or not from:FindFirstChildWhichIsA("SurfaceAppearance") then
		return nil
	end
	local part = from:Clone()
	part.Size *= size / math.max(part.Size.X, part.Size.Y, part.Size.Z, 0.001)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	return part
end

-- The menu has the whole picture, with its lights on. Not over the results, which let the world through.
local function covered(): boolean
	local menu = Registry.find("MainMenuController")
	local gui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local screen = gui and gui:FindFirstChild("FL_MainMenu")
	return screen ~= nil and screen.Enabled and menu ~= nil and menu:page() ~= nil
end

-- They are gone, at once.
function Ahead.rest()
	if shown then
		shown:Destroy()
		shown = nil
	end
end

-- They are before the camera, if the menu hides them there.
function Ahead.look()
	local camera = Workspace.CurrentCamera
	if not camera or not covered() then
		Ahead.rest()
		return
	end
	if not shown then
		local folder = Instance.new("Folder")
		folder.Name = "FL_GunsmithAhead"
		for _, name in ONE_OF_EACH do
			local part = small(SmithPieces.find(name), SMALL)
			if part then
				part.Parent = folder
			end
		end
		if not folder:FindFirstChildWhichIsA("BasePart") then
			folder:Destroy()
			return
		end
		folder.Parent = camera
		shown = folder
	end
	for index, part in (shown :: Folder):GetChildren() do
		(part :: BasePart).CFrame = camera.CFrame * CFrame.new((index - 3) * APART, 0, -BEFORE)
	end
end

--[[ Has them there whenever the menu is up and `may` says so. Answers with what ends it. ]]
function Ahead.watch(may: () -> boolean): () -> ()
	local on = true
	local watched: RBXScriptConnection? = nil
	task.spawn(function()
		while on do
			local gui = Players.LocalPlayer:FindFirstChild("PlayerGui")
			local screen = gui and gui:FindFirstChild("FL_MainMenu")
			if screen and not watched then
				-- In the frame the menu goes, so do they.
				watched = screen:GetPropertyChangedSignal("Enabled"):Connect(function()
					if not screen.Enabled then
						Ahead.rest()
					end
				end)
			end
			if may() then
				Ahead.look()
			end
			task.wait(EVERY)
		end
	end)
	return function()
		on = false
		if watched then
			watched:Disconnect()
		end
		Ahead.rest()
	end
end

-- The bench's shapes, which PreloadAsync does fetch.
function Ahead.shapes()
	task.spawn(pcall, function()
		local pieces = ReplicatedStorage:FindFirstChild(SmithPieces.Folder)
		if pieces then
			ContentProvider:PreloadAsync({ pieces })
		end
	end)
end

--[[ A small square of every coat that gun can have, for whoever has a place to hide them. A pair has two of
     each. Those of the paints in `first` come first, and there are no more than `most`: whoever hides them has only
     so much room, and what is on the shelf is what will be sprayed next. ]]
function Ahead.coats(weaponId: string, first: { string }?, most: number?): { MeshPart }
	local folder = ReplicatedStorage:FindFirstChild(SmithPieces.Coats)
	local list, had = {}, {}
	if not folder then
		return list
	end
	local order = table.clone(first or {})
	table.move(GunsmithConfig.PaintOrder, 1, #GunsmithConfig.PaintOrder, #order + 1, order)
	for _, id in order do
		-- (As the gun will wear it: a paint whose own pattern was not imported has another one on.)
		local pattern = GunPaint.worn(weaponId, GunsmithConfig.Paints[id])
		if pattern == "Gold" then
			-- The one with the reflections in it. The other gold there is no gun wears.
			pattern = GunPaint.Gilt
		end
		if not had[pattern] then
			had[pattern] = true
			for _, gun in { weaponId, weaponId .. "L", weaponId .. "R" } do
				local part = small(folder:FindFirstChild(SmithPieces.Coat .. gun .. "_" .. pattern), SQUARE)
				if part and #list < (most or math.huge) then
					table.insert(list, part)
				end
			end
		end
	end
	return list
end

return table.freeze(Ahead)
