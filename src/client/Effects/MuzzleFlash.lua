--!nonstrict
--[[
	MuzzleFlash — the two frames of fire at the end of a barrel.

		local flash = MuzzleFlash.new(model, "FL_MuzzleFlash", MuzzleFlash.Own)
		flash:show(muzzle.WorldCFrame, definition, camera.CFrame)
		flash:hide()

	One shape for every gun in the game, in the shooter's own hands
	(ViewmodelController) and in a teammate's (ImpactController): a small white-hot
	middle, a tongue of flame down the barrel line and a few spikes round it, white
	at the root and orange at the edges. It used to be a glowing box in both.

	── ONE PART, AND THE FLAMES ARE BEAMS ──────────────────────────────────────
	Only the middle is a Part. A flame is a Beam from it, because a Beam comes to a
	point, changes color along its length and always shows its width to whoever is
	looking, and a Neon part does none of the three. Own and Friend are how many
	of them a flash has: five and the middle in your own hands, three and the middle
	on a teammate's.

	── NOTHING IS MADE OR DESTROYED A SHOT ─────────────────────────────────────
	`new` builds everything once. `show` moves the ends of the flames, sets their
	widths and switches them on; `hide` switches them off. The caller owns the clock,
	the light and the sparks, and hangs the last two on `flash.part`.

	── NO TWO ARE THE SAME ─────────────────────────────────────────────────────
	The whole flash is turned by any angle and every flame has its own length and
	width, a little off the ones in the table. At eleven hundred rounds a minute that
	is what makes it flicker rather than blink.

	── AND IT KEEPS OUT OF THE PLAYER'S EYE ────────────────────────────────────
	Down the sights the end of the barrel is a couple of degrees under whatever is
	being shot at, and the box hid it for two frames in every four. `show` is told
	where the player is looking from, and nothing in the flash comes nearer to the
	middle of the screen than SIGHT_CLEAR.
]]

local MuzzleFlash = {}
MuzzleFlash.__index = MuzzleFlash

-- How many flames: see the header.
MuzzleFlash.Own = 5
MuzzleFlash.Friend = 3

--[[
	What a gun's flash looks like. Every length is in studs at a muzzleFlashSize of
	1 and is multiplied by the weapon's own, so WeaponConfig still says how BIG each
	one is and this says what kind: a pistol pops, a rifle spits a long tongue, a
	marksman's brake throws it out of the sides, a shotgun's is as wide as it is long,
	a belt-fed gun has the most of everything, and a rocket leaving is a blast.
]]
type Look = {
	middle: number, -- how wide the white-hot part is
	tongue: number, -- how far the flame down the barrel line goes
	throat: number, -- and how wide it starts
	spikes: number, -- how many round the muzzle
	reach: number, -- how far one goes
	root: number, -- and how wide it starts
	lean: number, -- degrees forward from square to the barrel
	sides: boolean?, -- out of the left and right only, as a muzzle brake throws it
	arcs: boolean?, -- broken lines instead of flames: see the Tesla Rifle
}

local CLASS_LOOK: { [string]: Look } = {
	Pistol = { middle = 0.14, tongue = 0.45, throat = 0.24, spikes = 3, reach = 0.46, root = 0.2, lean = 22 },
	SMG = { middle = 0.13, tongue = 0.6, throat = 0.2, spikes = 4, reach = 0.44, root = 0.15, lean = 28 },
	Rifle = { middle = 0.14, tongue = 0.95, throat = 0.22, spikes = 4, reach = 0.5, root = 0.15, lean = 32 },
	Marksman = {
		middle = 0.14,
		tongue = 1.05,
		throat = 0.18,
		spikes = 4,
		reach = 0.55,
		root = 0.15,
		lean = 12,
		sides = true,
	},
	Shotgun = { middle = 0.17, tongue = 0.62, throat = 0.5, spikes = 4, reach = 0.46, root = 0.27, lean = 38 },
	LMG = { middle = 0.18, tongue = 1, throat = 0.28, spikes = 4, reach = 0.58, root = 0.21, lean = 24 },
	Launcher = { middle = 0.17, tongue = 0.6, throat = 0.5, spikes = 4, reach = 0.4, root = 0.28, lean = 18 },
	Special = { middle = 0.15, tongue = 0.7, throat = 0.36, spikes = 4, reach = 0.38, root = 0.18, lean = 30 },
}

--[[ The weapons whose class says nothing about what leaves their barrel. The
     Special class is one of each, and a flare is not a bullet.

     The Tesla Rifle burns no powder: arcs, and no tongue. A flamethrower's fire is
     nearly all tongue. A flare leaves with a pop, and a flintlock with a cloud of
     burning black powder. ]]
local WEAPON_LOOK: { [string]: Look } = {
	TeslaRifle = {
		middle = 0.16,
		tongue = 0,
		throat = 0,
		spikes = 5,
		reach = 0.62,
		root = 0.07,
		lean = 24,
		arcs = true,
	},
	Flamethrower = {
		middle = 0.12,
		tongue = 1.1,
		throat = 0.34,
		spikes = 3,
		reach = 0.5,
		root = 0.24,
		lean = 58,
	},
	-- A soft lick out of a pane, and no spikes: nothing explodes in it.
	Lamplighter = {
		middle = 0.12,
		tongue = 0.62,
		throat = 0.36,
		spikes = 2,
		reach = 0.3,
		root = 0.2,
		lean = 62,
	},
	-- Black powder: wide, short and orange, with sparks out of the mouth.
	FourthOfJuly = {
		middle = 0.16,
		tongue = 0.72,
		throat = 0.42,
		spikes = 5,
		reach = 0.46,
		root = 0.2,
		lean = 34,
	},
	FlareGun = { middle = 0.13, tongue = 0.4, throat = 0.2, spikes = 4, reach = 0.32, root = 0.12, lean = 20 },
	FlintLock = {
		middle = 0.13,
		tongue = 0.55,
		throat = 0.34,
		spikes = 4,
		reach = 0.36,
		root = 0.2,
		lean = 34,
	},
}

--[[ How near the middle of the screen a flash in the player's own hands may come,
     as a share of how far off the muzzle is: about two and a half degrees. And what
     it keeps when a muzzle is nearer than that by itself, in studs, because a gun
     that fires without any flash at all reads as a gun that did not fire. ]]
local SIGHT_CLEAR = 0.045
local SIGHT_LEAST = 0.045

local WHITE_HOT = Color3.fromRGB(255, 250, 238)
local EDGE = Color3.fromRGB(255, 122, 30)
--[[ How much further from grey the tips are than the tracer, on a gun whose color is
     not fire's. See edgeOf. ]]
local VIVID = 1.7

-- Solid at the root, thin at the tip.
local FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.55, 0.2),
	NumberSequenceKeypoint.new(1, 0.9),
})

local random = Random.new()

--[[ A weapon's colors, worked out the first time it fires. A teammate's flash comes
     out of a pool, so one of them changes hands between two guns all through a
     fight. ]]
local colorsOf: { [string]: { middle: Color3, flame: ColorSequence } } = {}

type Flame = { beam: Beam, root: Attachment, tip: Attachment }

local function newFlame(part: BasePart): Flame
	local root = Instance.new("Attachment")
	root.Name = "Root"
	root.Parent = part
	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.Parent = part

	local beam = Instance.new("Beam")
	beam.Name = "Flame"
	beam.Attachment0 = root
	beam.Attachment1 = tip
	beam.FaceCamera = true
	beam.Segments = 4 -- twice what the three keypoints of its color and of FADE need
	-- Light of its own, laid over what is behind it.
	beam.LightInfluence = 0
	beam.LightEmission = 0.8
	beam.Brightness = 2
	beam.Transparency = FADE
	beam.Enabled = false
	beam.Parent = part
	return { beam = beam, root = root, tip = tip }
end

--[[ A flash with nothing showing. `name` is the part's, for whoever looks it up. ]]
function MuzzleFlash.new(parent: Instance, name: string, flames: number)
	local part = Instance.new("Part")
	part.Name = name
	-- A real ball, not a stretched one: Roblox's reference says a SpecialMesh does not show its
	-- part's material properly, and this has to glow.
	part.Shape = Enum.PartType.Ball
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	part.Transparency = 1

	local self = setmetatable({
		part = part,
		flames = table.create(flames) :: { Flame },
		weaponId = nil :: string?, -- whose colors it has on
	}, MuzzleFlash)
	for index = 1, flames do
		self.flames[index] = newFlame(part)
	end
	part.Parent = parent
	return self
end

--[[ What the tips burn to. Every powder tracer in WeaponConfig is some red, less
     green and less blue again, which is fire, and fire goes orange. Any other order
     is a color somebody chose for that weapon (the Tesla Rifle's blue, a paintball's
     green), and it keeps that to the tips, only stronger. ]]
local function edgeOf(tracer: Color3): Color3
	local red, green, blue = tracer.R, tracer.G, tracer.B
	if red >= green and green >= blue then
		return EDGE
	end
	local most = math.max(red, green, blue)
	local pull = math.min(VIVID / most, 1 / (most - math.min(red, green, blue)))
	return Color3.new(1 - (most - red) * pull, 1 - (most - green) * pull, 1 - (most - blue) * pull)
end

-- The weapon's own tracer color, white-hot at the root and burnt at the tip.
local function colorsFor(definition: any): { middle: Color3, flame: ColorSequence }
	local colors = colorsOf[definition.id]
	if not colors then
		local tracer: Color3 = definition.tracerColor
		colors = {
			middle = WHITE_HOT:Lerp(tracer, 0.2),
			flame = ColorSequence.new({
				ColorSequenceKeypoint.new(0, WHITE_HOT:Lerp(tracer, 0.35)),
				ColorSequenceKeypoint.new(0.4, tracer),
				ColorSequenceKeypoint.new(1, edgeOf(tracer)),
			}),
		}
		colorsOf[definition.id] = colors
	end
	return colors
end

function MuzzleFlash:_wear(definition: any)
	if self.weaponId == definition.id then
		return
	end
	self.weaponId = definition.id
	local colors = colorsFor(definition)
	self.part.Color = colors.middle
	for _, flame in self.flames do
		flame.beam.Color = colors.flame
	end
end

local function burn(flame: Flame, from: Vector3, to: Vector3, width: number, tipWidth: number)
	flame.root.Position = from
	flame.tip.Position = to
	flame.beam.Width0 = width
	flame.beam.Width1 = tipWidth
	flame.beam.Enabled = true
end

--[[
	One shot, at `frame`: the end of the barrel, -Z the way it points.

	`eye` is the camera the player is looking through. On their own gun it is what
	the flash keeps clear of. On a teammate's it is where the flash is seen from, and
	its two spikes are laid across that: left to chance, one shot in three would show
	them end on.
]]
function MuzzleFlash:show(frame: CFrame, definition: any, eye: CFrame?)
	self:_wear(definition)
	local size: number = definition.muzzleFlashSize
	local look = WEAPON_LOOK[definition.id] or CLASS_LOOK[definition.class] or CLASS_LOOK.Rifle
	local flames: { Flame } = self.flames
	local own = #flames >= MuzzleFlash.Own

	--[[ Everything from here is in the muzzle's own space: X right, Y up, -Z out.
	     `open` is how far a flame may go toward the middle of the screen, which lies
	     `sight` of the muzzle, and half of how wide anything at the muzzle may be. ]]
	local sight, open = Vector3.yAxis, math.huge
	local roll = random:NextNumber(0, math.pi * 2)
	if eye then
		if own then
			local depth = (frame.Position - eye.Position):Dot(eye.LookVector)
			local middle = frame:PointToObjectSpace(eye.Position + eye.LookVector * depth)
			local across = Vector3.new(middle.X, middle.Y, 0)
			local room = across.Magnitude
			if room > 1e-3 then
				sight = across / room
			end
			open = math.max(room - SIGHT_CLEAR * depth, SIGHT_LEAST)
		else
			local from = frame:PointToObjectSpace(eye.Position)
			roll = math.atan2(from.Y, from.X) + math.pi / 2 + random:NextNumber(-0.5, 0.5)
		end
	end

	local middle = math.min(look.middle * size * random:NextNumber(0.9, 1.15), open * 2)
	local part = self.part
	part.Size = Vector3.one * middle
	part.CFrame = frame * CFrame.new(0, 0, -middle * 0.4)
	part.Transparency = 0
	-- The end of the barrel, from the middle of the part the flames hang on.
	local start = Vector3.new(0, 0, middle * 0.4)

	local used = 0
	if look.tongue > 0 then
		used = 1
		local long = look.tongue * size * random:NextNumber(0.75, 1.2)
		local aside = Vector3.new(random:NextNumber(-0.06, 0.06), random:NextNumber(-0.06, 0.06), -1)
		local throat = math.min(look.throat * size * random:NextNumber(0.85, 1.15), open * 2)
		burn(flames[1], start, start + aside * long, throat, 0)
	end

	local spikes = math.min(look.spikes, #flames - used)
	-- An arc takes two flames, bent where they meet; the odd one out is straight.
	local lines = if look.arcs then math.ceil(spikes / 2) else spikes
	for index = 1, lines do
		local angle = roll + (index - 1) * math.pi * 2 / lines + random:NextNumber(-0.35, 0.35)
		if look.sides and own then
			angle = (if index % 2 == 0 then math.pi else 0) + random:NextNumber(-0.6, 0.6)
		end
		local lean = math.rad(look.lean + random:NextNumber(-10, 10))
		local round = Vector3.new(math.cos(angle), math.sin(angle), 0)
		local out = round * math.cos(lean) - Vector3.zAxis * math.sin(lean)
		local reach = look.reach * size * random:NextNumber(0.65, 1.25)
		local toward = out:Dot(sight)
		if toward > 0.35 then
			reach = math.min(reach, open / toward)
		end
		local width = math.min(look.root * size * random:NextNumber(0.8, 1.25), open * 2)

		used += 1
		if look.arcs and used < #flames then
			local bend = Vector3.new(-round.Y, round.X, 0)
				* (reach * random:NextNumber(0.1, 0.2) * (if random:NextNumber() < 0.5 then -1 else 1))
			local knee = start + out * (reach * random:NextNumber(0.4, 0.6)) + bend
			burn(flames[used], start, knee, width, width * 0.7)
			used += 1
			burn(flames[used], knee, start + out * reach, width * 0.7, 0)
		else
			burn(flames[used], start, start + out * reach, width, 0)
		end
	end
	for index = used + 1, #flames do
		flames[index].beam.Enabled = false
	end
end

function MuzzleFlash:hide()
	self.part.Transparency = 1
	for _, flame in self.flames do
		flame.beam.Enabled = false
	end
end

return MuzzleFlash
