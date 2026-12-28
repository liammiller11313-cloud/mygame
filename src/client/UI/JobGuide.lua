--!nonstrict
--[[
	JobGuide — where the radio's job is, in a Classic round (server Events/JobService).

	CampaignGuide's and ClueGuide's third brother: one answer, the same kind of step, for the sign over the thing
	(Signpost). The words and the count are under the clock (EventController). A job is there for a minute and a half and
	goes before the next clue, whose card on the left stays where it is.

	Everything comes off Workspace: the job's name, and the thing the server has tagged. So a late joiner has it too, and
	a job with no place of its own has no sign.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)

local CampaignGuide = require(script.Parent.CampaignGuide)

local GA = Attributes.Game

type Step = CampaignGuide.Step

-- One answer for everybody who asks within this many seconds, as CampaignGuide's.
local KEEP = 0.08
-- From how near the thing needs no more than a mark, in studs: its own size, within these two.
local LEAST, MOST = 5, 14

local JobGuide = {}

-- The thing the reach was worked out for, once each.
local measured: Instance? = nil
local reach = LEAST

local function wordOf(name: string): string
	local value = Workspace:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

local function goalOf(): Instance?
	for _, thing in CollectionService:GetTagged(Attributes.JobGoalTag) do
		if thing:IsDescendantOf(Workspace) and (thing:IsA("BasePart") or thing:IsA("Model")) then
			return thing
		end
	end
	return nil
end

local function work(): Step?
	local id = wordOf(GA.JobId)
	if id == "" then
		return nil
	end
	local goal: any = goalOf()
	if not goal then
		measured = nil
		return nil
	end
	if goal ~= measured then
		measured = goal
		local size = if goal:IsA("Model") then goal:GetExtentsSize() else goal.Size
		reach = math.clamp(math.max(size.X, size.Z) / 2, LEAST, MOST)
	end
	local name = wordOf(GA.JobName)
	local step = CampaignGuide.make("job." .. id, name, "")
	step.goal, step.mark, step.reach = goal, name, reach
	-- A part is a place and not a thing: a circle to stand in. In it there is nothing left to point at.
	local body = CampaignGuide.eyes().body
	if body and goal:IsA("BasePart") then
		local offset = body - goal.Position
		step.inRing = Vector2.new(offset.X, offset.Z).Magnitude <= reach and math.abs(offset.Y) <= 8
	end
	return step
end

local kept: Step? = nil
local keptAt = -math.huge

--[[ Where the job is, or nil. The same table to everybody who asks within KEEP: read it, never write to it. ]]
function JobGuide.read(): Step?
	local now = os.clock()
	if now - keptAt >= KEEP or now < keptAt then
		kept, keptAt = work(), now
	end
	return kept
end

return JobGuide
