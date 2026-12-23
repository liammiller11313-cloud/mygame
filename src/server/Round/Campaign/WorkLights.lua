--!nonstrict
--[[
	WorkLights — what a FIND THE WAY OUT map gets besides its work lights: the
	orange cable on the floor, and the ceiling lamps of the rooms round each
	light.

	A plain module CampaignService requires, not a registered service.

	── THE CABLE ───────────────────────────────────────────────────────────────
	In rooms that all look alike it is the objective: "follow the orange cable".
	One leg from the spawn to the first light, one from each light to the next,
	and one on to the exit door, along the ways Campaign/Maze walked. The leg to
	follow glows, those behind it are lit like the lamps they feed, those ahead
	are dead. Thin anchored parts nobody bumps into and no ray meets.

	── THE LAMPS ───────────────────────────────────────────────────────────────
	Flat panels under the ceiling, dead from prep. When their light comes on they
	flicker on one after another, and when it is knocked out they go with it.
	They are the game's own: no part of the map is touched, so nothing has to be
	put back.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)

local LightTowerModel = require(script.Parent.Parent.Parent.Assets.LightTowerModel)
local Types = require(script.Parent.Types)

type Ctx = Types.Ctx
type Tower = Types.Tower

local MAZE = CampaignConfig.Maze
local MODELS = CampaignConfig.Models

local UP = Vector3.yAxis

local CABLE_HIGH = 0.12
-- Its middle over the floor: half of it is sunk in, so no edge of it stands up.
local CABLE_LIFT = 0.02
-- Two points this near in height are on one floor, and one straight run may take in both.
local LEVEL = 0.05
-- Deeper than the amber of a light's column: Neon pales what it shows, and this has to be called orange.
local LEAD_COLOR = Color3.fromRGB(255, 122, 20)
local DEAD_COLOR = Color3.fromRGB(58, 58, 60)

local PANEL = Vector3.new(4, 0.15, 2)
local PANEL_OFF = Color3.fromRGB(128, 126, 118)
local PANEL_RANGE = 26
local PANEL_BRIGHTNESS = 1.1
-- What is over the floor counts as a ceiling between these heights.
local LOWEST, HIGHEST = 7, 24
-- One lamp after another, and when in its first moments each is switched: on, off, on, off, on.
local NEXT_LAMP = 0.35
local FLICKER = { 0, 0.05, 0.1, 0.15, 0.2 }

local WorkLights = {}

-- This round's cable, a list of parts for each leg, and the leg last shown as the one to follow.
local legs: { { BasePart } } = {}
local led: number? = nil
-- Each light's ceiling panels, nearest first.
local hung: { [any]: { { part: BasePart, light: Light } } } = {}

local function bare(name: string, size: Vector3, frame: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- ── the cable ───────────────────────────────────────────────────────────────

-- `points` without the ones in the middle of a straight run at one height.
local function bendsOf(points: { Vector3 }): { Vector3 }
	local bends = { points[1] }
	for index = 2, #points do
		local point, last = points[index], bends[#bends]
		if (point - last).Magnitude < LEVEL then
			continue
		end
		local before = bends[#bends - 1]
		local straight = before ~= nil
			and math.abs(point.Y - last.Y) <= LEVEL
			and math.abs(last.Y - before.Y) <= LEVEL
			and (point - last).Unit:Dot((last - before).Unit) > 0.9999
		if straight then
			bends[#bends] = point
		else
			table.insert(bends, point)
		end
	end
	return bends
end

--[[ Lays the cable, dead: leg n leads to light n, and the one after the last light to the door. A leg with fewer than two
     points is no leg, and the others keep their numbers. ]]
function WorkLights.cable(ctx: Ctx, ways: { { Vector3 } })
	legs, led = {}, nil
	local folder = Instance.new("Folder")
	folder.Name = "Cable"
	ctx.trove:add(folder)
	for index, points in ways do
		local parts = {}
		if #points >= 2 then
			local bends = bendsOf(points)
			for at = 2, #bends do
				local from, to = bends[at - 1] + UP * CABLE_LIFT, bends[at] + UP * CABLE_LIFT
				-- A cable's width longer than the run, so that two of them close the corner between them.
				local size = Vector3.new(MAZE.Cable, CABLE_HIGH, (to - from).Magnitude + MAZE.Cable)
				local part = bare("Cable " .. index, size, CFrame.lookAt((from + to) / 2, to))
				part.Color = DEAD_COLOR
				part.Parent = folder
				table.insert(parts, part)
			end
		end
		legs[index] = parts
	end
	folder.Parent = ctx.folder
end

--[[ Shows `leg` as the one to follow. Asked every time the round publishes, so it writes only when that is another leg. With 0
     none is, and all of them are lit. ]]
function WorkLights.lead(_ctx: Ctx, leg: number)
	if leg == led then
		return
	end
	led = leg
	for index, parts in legs do
		local material, color = Enum.Material.SmoothPlastic, DEAD_COLOR
		if index == leg then
			material, color = Enum.Material.Neon, LEAD_COLOR
		elseif leg == 0 or index < leg then
			color = LightTowerModel.LightColor
		end
		for _, part in parts do
			part.Material = material
			part.Color = color
		end
	end
end

-- ── the lamps ───────────────────────────────────────────────────────────────

-- The ceiling over a floor point, seen past everybody, the horde, the gore and what Campaign built.
local function ceilingOver(floor: Vector3): Vector3?
	local ignore = {}
	for _, name in { MODELS.WorldFolder, "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local hit = Workspace:Raycast(floor + UP, UP * HIGHEST, RaycastUtil.excluding(ignore))
	if
		hit
		and hit.Normal.Y < -0.5
		and hit.Position.Y - floor.Y >= LOWEST
		and hit.Position.Y - floor.Y <= HIGHEST
	then
		return hit.Position
	end
	return nil
end

local function hang(tower: Tower): { { part: BasePart, light: Light } }
	local panels = {}
	for _, floor in tower.site.rooms or {} do
		local ceiling = ceilingOver(floor)
		if ceiling then
			local part = bare("Ceiling Light", PANEL, CFrame.new(ceiling - UP * (PANEL.Y / 2 + 0.02)))
			part.Color = PANEL_OFF
			local light = Instance.new("PointLight")
			light.Color = LightTowerModel.LightColor
			light.Range = PANEL_RANGE
			light.Brightness = PANEL_BRIGHTNESS
			light.Shadows = false
			light.Enabled = false
			light.Parent = part
			tower.trove:add(part)
			part.Parent = tower.model.Parent
			table.insert(panels, { part = part, light = light })
		end
	end
	return panels
end

local function switch(panel: { part: BasePart, light: Light }, on: boolean)
	panel.light.Enabled = on
	panel.part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	panel.part.Color = if on then LightTowerModel.LightColor else PANEL_OFF
end

--[[ The ceiling lamps round `tower`, on or off; the first call hangs them. They come on one after another, and only while the
     light is lit: one knocked out in the middle of it takes them all at once. ]]
function WorkLights.rooms(tower: Tower, lit: boolean)
	local panels = hung[tower]
	if not panels then
		panels = hang(tower)
		hung[tower] = panels
	end
	for order, panel in panels do
		if not lit then
			switch(panel, false)
			continue
		end
		for beat, after in FLICKER do
			task.delay((order - 1) * NEXT_LAMP + after, function()
				if tower.state == "Lit" and panel.part.Parent then
					switch(panel, beat % 2 == 1)
				end
			end)
		end
	end
end

-- Forgets the round's cable and lamps. The parts are the round's and the lights' own, and go with them.
function WorkLights.reset()
	legs, led = {}, nil
	table.clear(hung)
end

return WorkLights
