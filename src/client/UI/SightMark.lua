--!strict
--[[
	SightMark — what one sees in the glass of a sight from the workbench: a red dot, the ring and dot of a
	holo sight, or the dot and three fine lines of a prism.

	It draws and nothing else. CrosshairController says when the eye is there, holds it over the place
	the next shot goes to, and says in what color it is.

	Small on purpose. The glass of a sight is some sixty pixels wide on the largest screen, and what is
	aimed at is behind the mark.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunBuild = require(Shared.Util.GunBuild)
local UITheme = require(Shared.Config.UITheme)

local CROSSHAIR = UITheme.Crosshair

local SightMark = {}

SightMark.Color = Color3.fromRGB(255, 62, 46)

-- In the crosshair's own pixels, which grow with the screen.
local DOT = 5
local RING, RING_LINE = 26, 1.5
local LINE_LONG, LINE_THICK, LINE_OUT = 7, 1.5, 6

type Kind = "RedDot" | "Holo" | "Prism"

local holder: Frame? = nil
local groups: { [string]: Frame } = {}
-- What is painted: the parts of a mark that are filled, and those that are only a line.
local filled: { Frame } = {}
local lines: { UIStroke } = {}
local color = SightMark.Color

local function plain(name: string, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function solid(parent: Instance, width: number, height: number, x: number, y: number, round: boolean)
	local frame = plain("Lit", parent)
	frame.Position = UDim2.new(0.5, x, 0.5, y)
	frame.Size = UDim2.fromOffset(width, height)
	frame.BackgroundTransparency = 0
	frame.BackgroundColor3 = color
	-- A thin dark edge, as the ticks have: red on a pale wall in the sun is hard to find.
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = CROSSHAIR.EdgeColor
	edge.Transparency = 0.6
	edge.Thickness = 1
	edge.Parent = frame
	if round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
	end
	table.insert(filled, frame)
end

function SightMark.build(parent: Instance)
	table.clear(groups)
	table.clear(filled)
	table.clear(lines)
	local frame = plain("Sight", parent)
	frame.Size = UDim2.fromOffset(RING, RING)
	frame.Visible = false
	holder = frame

	for _, name in { "RedDot", "Holo", "Prism" } do
		local group = plain(name, frame)
		group.Size = UDim2.fromOffset(RING, RING)
		group.Visible = false
		groups[name] = group
		solid(group, DOT, DOT, 0, 0, true)
	end

	local ring = plain("Ring", groups.Holo)
	ring.Size = UDim2.fromOffset(RING, RING)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = ring
	local line = Instance.new("UIStroke")
	line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	line.Thickness = RING_LINE
	line.Transparency = 0.15
	line.Color = color
	line.Parent = ring
	table.insert(lines, line)

	-- Left, right and below: over the dot there is what one shoots at.
	local out = LINE_OUT + LINE_LONG / 2
	solid(groups.Prism, LINE_LONG, LINE_THICK, -out, 0, false)
	solid(groups.Prism, LINE_LONG, LINE_THICK, out, 0, false)
	solid(groups.Prism, LINE_THICK, LINE_LONG, 0, out, false)
end

--[[ Which sight is on a gun somebody carries. A gun with one in its numbers and none in its build is not
     to be had; it is given the plain dot. ]]
function SightMark.of(player: Player, weaponId: string): Kind
	local build = GunBuild.decode(weaponId, GunBuild.of(player, weaponId))
	local part = GunBuild.partAt(build, "Sight")
	return if part == "Holo" or part == "Prism" then part :: Kind else "RedDot"
end

function SightMark.show(kind: Kind?)
	local frame = holder
	if not frame then
		return
	end
	for name, group in groups do
		group.Visible = name == kind
	end
	frame.Visible = kind ~= nil
end

function SightMark.paint(new: Color3)
	if new == color then
		return
	end
	color = new
	for _, frame in filled do
		frame.BackgroundColor3 = new
	end
	for _, line in lines do
		line.Color = new
	end
end

return SightMark
