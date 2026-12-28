--[[
	little_charms — the eight charms of THE LONG NIGHT: the server lays out all sixteen, each new one has its weight near
	its middle and is no larger than the ones there were, and on every gun it hangs clear of the strip with the name.
]]

local MINE = {
	"Matchbox",
	"Candle",
	"Cassette",
	"LittleFlashlight",
	"OldKey",
	"LittleTv",
	"StreetLamp",
	"SleepyWally",
}
local GLOWS = { Candle = true, LittleFlashlight = true, LittleTv = true, StreetLamp = true }

return {
	seconds = 60,
	run = function(S)
		local core = S.G.core
		local CFrame, Vector3, Instance = core.T.CFrame, core.T.Vector3, core.I.Instance
		S.wait(5)
		local Smith = S.lib("Config/GunsmithConfig")
		local Seats = S.lib("Config/GunSeats")
		local GunParts = S.lib("Util/GunParts")
		local GunPieces = S.lib("Util/GunPieces")
		local Pieces = S.lib("Util/SmithPieces")
		local folder = S.G.services.ReplicatedStorage:FindFirstChild(Pieces.Folder)
		S.expect(folder ~= nil, "the pieces of the bench are laid out")

		local there = 0
		for _, piece in folder:GetChildren() do
			if string.sub(piece.Name, 1, 3) == Pieces.Charm then
				there += 1
			end
		end
		S.expect(there == 16, "sixteen charms are laid out (%d)", there)
		S.expect(#Smith.CharmOrder == 16, "and sixteen are in the order they hang in")

		-- How far one reaches, from the low corner to the high one, in the space of `frame`.
		local function reach(parts: { any }, frame: CFrame): (Vector3, Vector3)
			local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, part in parts do
				local at = frame:ToObjectSpace(part.CFrame)
				local half = (
					at.XVector:Abs() * part.Size.X
					+ at.YVector:Abs() * part.Size.Y
					+ at.ZVector:Abs() * part.Size.Z
				) / 2
				low = low:Min(at.Position - half)
				high = high:Max(at.Position + half)
			end
			return low, high
		end
		local function blocks(id: string): { any }
			local parts = {}
			for _, part in folder:FindFirstChild(Pieces.Charm .. id):GetDescendants() do
				if part:IsA("BasePart") then
					table.insert(parts, part)
				end
			end
			return parts
		end

		for _, id in MINE do
			S.expect(folder:FindFirstChild(Pieces.Charm .. id) ~= nil, "%s is laid out", id)
			local parts = blocks(id)
			-- (Sixteen is what ROCKET WALLY has, and the walruses need them.)
			S.expect(
				#parts >= 5 and #parts <= (if id == "SleepyWally" then 16 else 14),
				"%s: %d blocks",
				id,
				#parts
			)
			local low, high = reach(parts, CFrame.identity)
			local wide = math.max(-low.X, high.X)
			local deep = math.max(-low.Z, high.Z)
			S.expect(
				wide <= 0.14 and deep <= 0.125 and low.Y >= -0.42,
				"%s reaches %.3f, %.3f, %.3f",
				id,
				wide,
				low.Y,
				deep
			)
			S.expect(high.Y <= 0.001, "%s hangs under its nail (%.3f)", id, high.Y)
			local body = parts[1]
			for _, part in parts do
				if part.Size.X * part.Size.Y * part.Size.Z > body.Size.X * body.Size.Y * body.Size.Z then
					body = part
				end
			end
			local off = Vector3.new(body.Position.X, 0, body.Position.Z).Magnitude
			S.expect(off < 0.01, "the weight of %s is %.3f off its cord", id, off)
			local mark = Pieces.point(folder:FindFirstChild(Pieces.Charm .. id), Pieces.Glow)
			S.expect((mark ~= nil) == (GLOWS[id] == true), "whether %s glows", id)
		end

		-- On every gun there is, with the longest name on it.
		local function gun(id: string): any
			local model = Instance.new("Model")
			model.Name = id
			model:SetAttribute(GunPieces.Made, true)
			local host = Instance.new("Part")
			host.Name = id .. "_Body"
			host.Size = Vector3.new(0.16, 0.4, 2.4)
			host.Anchored = true
			local grip = Instance.new("Attachment")
			grip.Name = "Grip"
			grip.Parent = host
			host.Parent = model
			return model
		end
		local function hang(weapon: string, charm: string): ({ any }, any, number, number, number)
			local model = gun(weapon)
			local text = weapon .. "|Charm=" .. charm
			GunParts.fit(model, weapon, text, "WWWWWWWWWWWWWW")
			local parts, plate, swinging, lights, riders = {}, nil, 0, 0, 0
			for _, item in model:GetDescendants() do
				if item:IsA("PointLight") then
					lights += 1
				elseif item:IsA("BasePart") and item:GetAttribute(Pieces.Mark) == "Charm" then
					if item.Name ~= "FL_Hook" and item.Name ~= "FL_Glow" then
						table.insert(parts, item)
					end
					if item:GetAttribute(GunPieces.Attribute) == GunPieces.Charm then
						swinging += 1
					elseif item:GetAttribute(GunPieces.On) == GunPieces.Charm then
						riders += 1
					end
				elseif item:IsA("BasePart") and item:GetAttribute(Pieces.Mark) == "Plate" then
					plate = item
				end
			end
			return parts, plate, swinging, lights, riders
		end
		local function over(parts: { any }, plate: any): number
			if not plate then
				return 0
			end
			local low, high = reach(parts, CFrame.identity)
			local from, to = reach({ plate }, CFrame.identity)
			local common = high:Min(to) - low:Max(from)
			return math.max(math.min(common.X, common.Y, common.Z), 0)
		end
		local guns = 0
		for weapon, seats in Seats do
			if typeof(seats) ~= "table" or not seats.Charm then
				continue
			end
			-- The most that any of the old ones reaches over the name on this gun: it is what the seats were made for.
			local most, lowest = 0, math.huge
			for _, id in { "Wally", "DogTags", "Duck", "Dice", "RocketWally" } do
				local parts, plate = hang(weapon, id)
				if #parts > 0 then
					most = math.max(most, over(parts, plate))
					lowest = math.min(lowest, (reach(parts, CFrame.identity)).Y)
				end
			end
			if lowest == math.huge then
				continue
			end
			guns += 1
			for _, id in MINE do
				local parts, plate, swinging, lights, riders = hang(weapon, id)
				S.expect(#parts >= 5, "%s hangs on %s", id, weapon)
				S.expect(swinging == 1, "%s on %s has one weight (%d)", id, weapon, swinging)
				S.expect(
					riders == #parts - 1 + (if GLOWS[id] then 1 else 0),
					"the rest of %s goes along (%d)",
					id,
					riders
				)
				S.expect(lights == 0, "the server puts no light on %s", weapon)
				S.expect(
					over(parts, plate) <= most + 1e-3,
					"%s lies %.3f over the name on %s, and the old ones %.3f",
					id,
					over(parts, plate),
					weapon,
					most
				)
				S.expect(
					(reach(parts, CFrame.identity)).Y >= lowest - 0.03,
					"%s hangs too low on %s",
					id,
					weapon
				)
			end
		end
		S.expect(guns >= 25, "on all the guns (%d)", guns)
		S.log("on %d guns", guns)
	end,
}
