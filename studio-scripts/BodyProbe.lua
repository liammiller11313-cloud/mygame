--!nonstrict
--[[
	BodyProbe — what becomes of a dead zombie, and why?

	Paste into the Roblox Studio COMMAND BAR during a Play session, with the
	command bar set to Server (Test tab, "Current: Server"), and press Enter.
	Then kill thirty zombies. It reads and prints; it changes nothing.

	── WHY THIS EXISTS ─────────────────────────────────────────────────────────
	"When you kill a zombie, they disappear." A body can leave the screen in at
	least seven ways, and from where the player stands they all look the same: it
	is hidden and lumps are drawn in its place, it is thrown out of sight, it
	sinks through the floor, it falls out of the world, it is taken away to make
	room for newer ones, its time is up, or (on a tablet or a phone) that one
	screen stops drawing it. This follows every body for ten seconds and says
	which of them it was.

	── HOW TO USE IT ───────────────────────────────────────────────────────────
	For one good run, kill about ten with each of these and read the lines:
	  the UMP-45, in the chest           the UMP-45, in the head or the legs
	  a shotgun, from 10 to 15 studs     (and one from arm's length)
	To see what a tablet or a phone hides, paste it a second time with the
	command bar set to Client, in the Device Emulator, and kill thirty more.

	── WHAT IT PRINTS ──────────────────────────────────────────────────────────
	One line per body, ten seconds after its death or when it is gone:
	  [BodyProbe] 07 Common "Infected 12" R6 | UMP45 at 14 | THROWN 31 studs, ...
	The first word in capitals is the answer:
	  STAYED    it fell and is still lying there, near where it died
	  THROWN    it left the place where it died: how far after half a second, and
	            in the end; and the fastest it went (a sprint is about 20)
	  BURST     every part of it was made invisible, and when
	  SANK      all of it was under the floor: from when, for how long, how deep,
	            and which floor that was
	  FELL OUT  it dropped out of the bottom of the world
	  RECYCLED  it was taken away while the floor held its full number of bodies
	  REMOVED   it was taken away and none of the above explains it
	  HIDDEN    (Client only) this screen stopped drawing it; it is still there
	After that, for whoever has to mend it:
	  held      how long its death clip ran before it went limp, how far its root
	            dropped meanwhile (about 2 means its legs went into the floor), and
	            whether it jumped back up as it went limp
	  floor     what it stood on, when that is something a dead body falls through
	  lost      the parts that came off it
	  not solid body parts the floor does not stop, half a second and two seconds
	            in (a Humanoid can take that away again after a script gave it)
	  owner     who works out how it moves: the server, or a player's computer
	  state     what its Humanoid thought it was doing
	Then a count per gun and a RESULT line, after thirty bodies or five minutes.
	Send all of it.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BODIES = 30
local FOLLOW = 10 -- seconds each
local GIVE_UP = 300

--[[ What counts as what, in studs. A body that falls over ends within a few studs
     of its feet; 12 is well past the longest fall that still looks like one. ]]
local THROWN = 12
local BURIED = 0.1 -- the highest point of the body, this far under the floor
local BURIED_FOR = 0.3 -- seconds of that before it counts
local FULL_FLOOR = 47 -- GameConfig.Corpses.MaxRagdolls, less the one that made room

local SIDE = if RunService:IsServer() then "SERVER" else "CLIENT"
local TAG = "[BodyProbe] " .. SIDE

local LIMBS = {
	"Head",
	"Left Arm",
	"Right Arm",
	"Left Leg",
	"Right Leg",
	"LeftUpperArm",
	"RightUpperArm",
	"LeftUpperLeg",
	"RightUpperLeg",
	"LeftLowerArm",
	"RightLowerArm",
	"LeftLowerLeg",
	"RightLowerLeg",
}

local function childPart(model: Model, ...): BasePart?
	for _, name in { ... } do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

local function chestOf(model: Model): BasePart?
	return childPart(model, "Torso", "UpperTorso", "HumanoidRootPart")
end

-- The gun in the hands of whoever is nearest, which is nearly always the killer.
local function nearestGun(at: Vector3): (string, number)
	local best, distance = "nobody near", math.huge
	for _, player in Players:GetPlayers() do
		local body = player.Character
		local root = body and childPart(body, "HumanoidRootPart")
		if root then
			local far = (root.Position - at).Magnitude
			if far < distance then
				distance = far
				local slot = tostring(player:GetAttribute("FL_ActiveSlot") or "")
				local id = player:GetAttribute("FL_" .. slot .. "Id")
				best = if typeof(id) == "string" and id ~= ""
					then id
					else (if slot ~= "" then slot else player.Name)
			end
		end
	end
	return best, distance
end

--[[ The floor straight down from `at` that stops a part of this collision group:
     "Debris" is a dead body, "Infected" a living one. Through every body. ]]
local function floorUnder(at: Vector3, group: string): (number?, BasePart?)
	local ignore: { Instance } = {}
	for _, child in Workspace:GetChildren() do
		-- The server's gore folder and this screen's have the one name.
		if child.Name == "Infected" or child.Name == "FL_Gore" or child.Name == "FL_Impacts" then
			table.insert(ignore, child)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	pcall(function()
		params.CollisionGroup = group
	end)
	local hit = Workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -400, 0), params)
	if hit then
		return hit.Position.Y, hit.Instance
	end
	return nil, nil
end

-- How far a part's box reaches up from its middle.
local function halfHeight(part: BasePart): number
	local frame, size = part.CFrame, part.Size
	return (
		math.abs(frame.XVector.Y) * size.X
		+ math.abs(frame.YVector.Y) * size.Y
		+ math.abs(frame.ZVector.Y) * size.Z
	) / 2
end

local function nameFloor(part: BasePart?): string
	if not part then
		return "nothing"
	end
	return if part:IsA("Terrain")
		then "the terrain"
		else string.format(
			'"%s", %.1f thick, group %s',
			part.Name,
			halfHeight(part) * 2,
			part.CollisionGroup
		)
end

local function deadOnTheFloor(folder: Instance): number
	local count = 0
	for _, model in folder:GetChildren() do
		if model:GetAttribute("FL_IsDead") == true then
			count += 1
		end
	end
	return count
end

--[[ Which limbs nothing holds any more: no working Motor6D and no working socket
     has one of its two ends on them. ]]
local function cutOff(model: Model, limbs: { [string]: BasePart }): { string }
	local held: { [Instance]: boolean } = {}
	for _, joint in model:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Enabled and joint.Part0 and joint.Part1 then
			held[joint.Part0], held[joint.Part1] = true, true
		elseif joint:IsA("BallSocketConstraint") and joint.Enabled then
			for _, at in { joint.Attachment0, joint.Attachment1 } do
				if at and at.Parent then
					held[at.Parent] = true
				end
			end
		end
	end
	local out = {}
	for _, name in LIMBS do
		local part = limbs[name]
		if part and (part.Parent ~= model or not held[part]) then
			table.insert(out, name)
		end
	end
	return out
end

local function ownerOf(part: BasePart): string
	if part.Anchored then
		return "at rest"
	end
	local ok, owner = pcall(part.GetNetworkOwner, part)
	if not ok then
		return "?"
	end
	return if owner then owner.Name else "server"
end

local function addOnce(list: { string }, word: string)
	if list[#list] ~= word then
		table.insert(list, word)
	end
end

local started = os.clock()
local taken, done = 0, 0
local seen: { [Instance]: boolean } = {}
local tally: { [string]: number } = {}
local byGun: { [string]: { [string]: number } } = {}
local farthest, farthestBy = 0, ""
local heldBodies, heldDropped, limpBodies, softBodies = 0, 0, 0, 0
local finished = false

local function result()
	if finished then
		return
	end
	finished = true
	local words = {}
	for _, verdict in { "STAYED", "THROWN", "BURST", "SANK", "FELL OUT", "RECYCLED", "REMOVED", "HIDDEN" } do
		if tally[verdict] then
			table.insert(words, string.format("%d %s", tally[verdict], verdict))
		end
	end
	for gun, row in byGun do
		local parts = {}
		for verdict, count in row do
			table.insert(parts, string.format("%d %s", count, verdict))
		end
		table.sort(parts)
		print(TAG, string.format("  with %s: %s", gun, table.concat(parts, ", ")))
	end
	print(
		TAG,
		string.format(
			"  held for a death clip: %d; their root dropped by a stud or more in %d",
			heldBodies,
			heldDropped
		)
	)
	print(
		TAG,
		string.format(
			"  limp after two seconds: %d; the floor does not stop some part of %d",
			limpBodies,
			softBodies
		)
	)
	print(
		TAG,
		string.format(
			"RESULT %d bodies: %s.%s",
			done,
			if #words > 0 then table.concat(words, ", ") else "none died",
			if farthest > THROWN
				then string.format(" The farthest went %.0f studs (%s).", farthest, farthestBy)
				else ""
		)
	)
end

local function follow(model: Model, folder: Instance)
	taken += 1
	local number = taken
	local chest = chestOf(model)
	if not chest then
		done += 1
		print(TAG, string.format("%02d %s has no torso to follow", number, model.Name))
		return
	end

	local from = os.clock()
	local origin = chest.Position
	local gun, range = nearestGun(origin)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = childPart(model, "HumanoidRootPart")
	local rootStood = if root then root.Position.Y else origin.Y

	-- What it stood on alive, and what will stop it dead: they should be one floor.
	local ground, groundPart = floorUnder(origin, "Debris")
	local stoodOn, stoodPart = floorUnder(origin, "Infected")
	local leaky = stoodOn ~= nil and (ground == nil or stoodOn - ground > 0.5)

	-- The body itself, without its root, its hair or what it wears.
	local shell: { BasePart } = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part ~= root then
			table.insert(shell, part)
		end
	end
	local limbs: { [string]: BasePart } = {}
	for _, name in LIMBS do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			limbs[name] = part
		end
	end
	local rig = if model:FindFirstChild("UpperTorso")
		then "R15"
		elseif model:FindFirstChild("Torso") then "R6"
		else "?"

	local last = origin
	local atHalf: number? = nil
	local fastest, went = 0, 0
	local hiddenAt: number?, goneAt: number?, restAt: number?, limpAt: number? = nil, nil, nil, nil
	local unseenAt: number? = nil
	local heldFor, rootDrop = 0, 0
	local lowest, jumped = origin.Y, 0
	local owners, states, soft = {}, {}, {}
	local lost: { string } = {}
	local nextLook = { 0.5, 2 }
	local floorHere, floorPart, floorAt = ground, groundPart, 0
	local under, deepest = -math.huge, 0
	local buriedFor = 0
	local buriedFrom: number? = nil

	while os.clock() - from < FOLLOW do
		local step = RunService.Heartbeat:Wait()
		local age = os.clock() - from
		if not model.Parent or not chest.Parent then
			goneAt = age
			break
		end
		local here = chest.Position
		last = here
		went = (Vector3.new(here.X, 0, here.Z) - Vector3.new(origin.X, 0, origin.Z)).Magnitude
		if not chest.Anchored then
			fastest = math.max(fastest, chest.AssemblyLinearVelocity.Magnitude)
		elseif not restAt then
			restAt = age
		end
		if not atHalf and age >= 0.5 then
			atHalf = went
		end

		if not hiddenAt then
			local shown = false
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 1 then
					shown = true
					break
				end
			end
			if not shown then
				hiddenAt = age
			end
		end
		if not unseenAt and chest.LocalTransparencyModifier >= 1 then
			unseenAt = age
		end

		-- Limp once a socket has taken a joint's place. Until then the clip has it.
		if not limpAt then
			if model:FindFirstChild("FL_Ragdoll", true) then
				limpAt = age
			else
				heldFor = age
				lowest = math.min(lowest, here.Y)
				rootDrop = if root then rootStood - root.Position.Y else 0
			end
		elseif age - limpAt < 0.25 then
			jumped = math.max(jumped, here.Y - lowest)
		end

		if went > 2 and age - floorAt > 0.25 then
			-- From its own height at death, so a floor it went through is still found.
			floorAt = age
			floorHere, floorPart =
				floorUnder(Vector3.new(here.X, math.max(here.Y, origin.Y), here.Z), "Debris")
		end
		if floorHere then
			local top = -math.huge
			for _, part in shell do
				if part.Parent == model then
					top = math.max(top, part.Position.Y + halfHeight(part))
				end
			end
			under = floorHere - top
			if under > BURIED then
				buriedFor += step
				buriedFrom = buriedFrom or age
				deepest = math.max(deepest, under)
			end
		end
		if humanoid then
			addOnce(states, humanoid:GetState().Name)
		end
		if SIDE == "SERVER" then
			addOnce(owners, ownerOf(chest))
		end
		if nextLook[1] and age >= nextLook[1] then
			local at = table.remove(nextLook, 1)
			if not chest.Anchored and not hiddenAt then
				local names = {}
				for _, name in LIMBS do
					local part = limbs[name]
					if part and part.Parent and not part.CanCollide then
						table.insert(names, name)
					end
				end
				if not chest.CanCollide then
					table.insert(names, chest.Name)
				end
				if #names > 0 then
					table.insert(soft, string.format("%s at %.1f s", table.concat(names, ", "), at))
				end
				if at == 2 then
					limpBodies += 1
					softBodies += if #names > 0 then 1 else 0
				end
			end
			lost = cutOff(model, limbs)
		end
	end

	-- The verdict, the surest first.
	local verdict, why
	local dead = deadOnTheFloor(folder)
	if hiddenAt then
		verdict = "BURST"
		why = string.format("every part of it made invisible %.2f s after it died", hiddenAt)
	elseif goneAt and last.Y < Workspace.FallenPartsDestroyHeight + 40 then
		verdict = "FELL OUT"
		why = string.format(
			"through %s, last seen at height %.0f, %.1f s after it died",
			nameFloor(stoodPart),
			last.Y,
			goneAt
		)
	elseif goneAt and dead >= FULL_FLOOR then
		verdict = "RECYCLED"
		why = string.format("after %.1f s, with %d bodies on the floor", goneAt, dead)
	elseif goneAt then
		verdict = "REMOVED"
		why = string.format(
			"after %.1f s, %.0f studs from where it died, %d bodies on the floor",
			goneAt,
			went,
			dead
		)
	elseif unseenAt then
		verdict = "HIDDEN"
		why = string.format("this screen stopped drawing it after %.1f s; it is still there", unseenAt)
	elseif buriedFrom and (buriedFor >= BURIED_FOR or under > BURIED) then
		verdict = "SANK"
		why = string.format(
			"all of it was under the floor from %.1f s on, for %.1f s, up to %.1f studs deep, %s (%s)",
			buriedFrom,
			buriedFor,
			deepest,
			if under > BURIED then "and it still is" else "then it came back up",
			nameFloor(floorPart)
		)
	elseif went > THROWN then
		verdict = "THROWN"
		why = string.format(
			"%.0f studs: %.0f after half a second, at up to %.0f studs a second",
			went,
			atHalf or went,
			fastest
		)
	else
		verdict = "STAYED"
		why = string.format(
			"%.0f studs from where it died, %s",
			went,
			if restAt then string.format("at rest after %.1f s", restAt) else "never came to rest"
		)
	end
	if went > farthest then
		farthest, farthestBy = went, gun
	end

	local words = {
		string.format(
			'%02d %s "%s" %s',
			number,
			tostring(model:GetAttribute("FL_Kind")),
			tostring(model:GetAttribute("FL_Variant") or model.Name),
			rig
		),
		string.format("%s at %.0f", gun, if range == math.huge then 0 else range),
		verdict .. " " .. why,
	}
	if leaky then
		table.insert(words, "floor " .. nameFloor(stoodPart) .. " does not stop a dead body")
	end
	if heldFor > 0.1 and not hiddenAt then
		heldBodies += 1
		heldDropped += if rootDrop >= 1 then 1 else 0
		table.insert(
			words,
			string.format(
				"held %.1f s, its root dropped %.1f studs%s",
				heldFor,
				rootDrop,
				if jumped > 0.8
					then string.format(", then it jumped up %.1f studs as it went limp", jumped)
					else ""
			)
		)
	end
	if #lost > 0 and not hiddenAt then
		table.insert(words, "lost " .. table.concat(lost, ", "))
	end
	if #soft > 0 and not hiddenAt then
		table.insert(words, "not solid: " .. table.concat(soft, "; "))
	end
	if #owners > 0 then
		table.insert(words, "owner " .. table.concat(owners, " > "))
	end
	if #states > 0 then
		table.insert(words, "state " .. table.concat(states, " > "))
	end
	print(TAG, table.concat(words, " | "))

	tally[verdict] = (tally[verdict] or 0) + 1
	byGun[gun] = byGun[gun] or {}
	byGun[gun][verdict] = (byGun[gun][verdict] or 0) + 1
	done += 1
	if done >= BODIES then
		result()
	end
end

local function watch(model: Instance, folder: Instance)
	if not model:IsA("Model") or seen[model] or model:GetAttribute("FL_IsDead") == true then
		return
	end
	seen[model] = true
	local connection: RBXScriptConnection
	connection = model:GetAttributeChangedSignal("FL_IsDead"):Connect(function()
		if model:GetAttribute("FL_IsDead") ~= true then
			return
		end
		connection:Disconnect()
		if taken < BODIES and not finished then
			task.spawn(follow, model, folder)
		end
	end)
end

local folder = Workspace:FindFirstChild("Infected") or Workspace:WaitForChild("Infected", 60)
if not folder then
	print(TAG, "no zombie has been in the world for a minute: start a round and paste this again")
	return
end
for _, model in folder:GetChildren() do
	watch(model, folder)
end
local arrivals = folder.ChildAdded:Connect(function(model)
	watch(model, folder)
end)
print(TAG, string.format("watching: the next %d zombies to die, ten seconds each. Kill some.", BODIES))

task.spawn(function()
	while not finished and os.clock() - started < GIVE_UP do
		task.wait(1)
	end
	arrivals:Disconnect()
	result()
end)
