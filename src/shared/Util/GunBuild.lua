--!strict
--[[
	GunBuild — what is on a gun, and what that makes of its numbers.

	A build is the parts on a gun, its paint and its charm. In a profile it is a table; everywhere else
	it is one line of text, because it travels as an attribute and is asked for on every frame:

	    "M4A1|Sight=Holo;Muzzle=Comp;Paint=Rust;Charm=Wally"

	The line says whose it is. The id of a gun and its build are two attributes, and for a moment one
	of them can be there without the other: a line that belongs to another gun is no build at all. In an
	attribute a gun without anything on it is "M4A1|" and not "", so that "it has nothing on it" and "it
	is not there yet" are two things (`line`); everywhere else plain is "".

	── ONE FUNCTION, BOTH SIDES ────────────────────────────────────────────────
	`definition` is the only place where a build becomes numbers. The server decides a shot with it and
	the client that fired predicts the same shot with it, so the two cannot disagree about a rate of
	fire or the size of a magazine (RequisitionConfig.reloadScale is the same idea). Nothing the client
	says is in it: the server reads the line it wrote itself.

	For a gun with no parts it gives back the very table WeaponConfig has, and for one with parts always
	the same table for the same parts, frozen: WeaponController and CrosshairController ask whether the
	gun is still the one it was by comparing those tables. WeaponConfig's own are never written to. They
	are every player's.

	── THE LIMIT ───────────────────────────────────────────────────────────────
	Three things on the bench move how much a gun does in a long fight: the size of its magazine, its rate
	of fire and its reload. docs/WEAPON_BALANCE.md holds every gun of a class under one number of damage a
	second with the reload counted in, and scripts/weapon_balance.py checks it. A pile of parts that got a
	gun over it pays with the reload: that is made as long as it takes to be under it again. The bench
	shows that number like every other, so nobody is told one thing and given another.
]]

local Attributes = require(script.Parent.Parent.Net.Attributes)
local GunsmithConfig = require(script.Parent.Parent.Config.GunsmithConfig)
local WeaponConfig = require(script.Parent.Parent.Config.WeaponConfig)

type WeaponDefinition = WeaponConfig.WeaponDefinition

export type Build = {
	parts: { [string]: string }?, -- slot -> part id
	paint: string?,
	charm: string?,
}

local GunBuild = {}

local PAINT = "Paint"
local CHARM = "Charm"

-- ── from a table to a line and back ─────────────────────────────────────────

local function partOf(weaponId: string, slot: string, id: any): string?
	if typeof(id) ~= "string" then
		return nil
	end
	local part = GunsmithConfig.Parts[id]
	if part and part.slot == slot and GunsmithConfig.fits(weaponId, id) then
		return id
	end
	return nil
end

--[[ Only what is on the bench, fits this gun and stands in its own place; `may` can say no to anything
     by its id (what somebody does not own, or whose level the gun has not got). Whatever comes in, what
     comes out is a build of its own that nobody else holds. ]]
function GunBuild.sanitise(weaponId: string, raw: any, may: ((id: string) -> boolean)?): Build
	local build: Build = {}
	if typeof(raw) ~= "table" or not GunsmithConfig.takes(weaponId) then
		return build
	end
	local parts = raw.parts
	if typeof(parts) == "table" then
		for _, slot in GunsmithConfig.Slots do
			local id = partOf(weaponId, slot, parts[slot])
			if id and (not may or may(id)) then
				local mine = build.parts or {}
				mine[slot] = id
				build.parts = mine
			end
		end
	end
	local paint = raw.paint
	if typeof(paint) == "string" and GunsmithConfig.Paints[paint] and (not may or may(paint)) then
		build.paint = paint
	end
	local charm = raw.charm
	if typeof(charm) == "string" and GunsmithConfig.Charms[charm] and (not may or may(charm)) then
		build.charm = charm
	end
	return build
end

function GunBuild.encode(weaponId: string, build: Build?): string
	if not build then
		return ""
	end
	local words = {}
	local parts = build.parts
	if parts then
		for _, slot in GunsmithConfig.Slots do
			if parts[slot] then
				table.insert(words, slot .. "=" .. parts[slot])
			end
		end
	end
	if build.paint then
		table.insert(words, PAINT .. "=" .. build.paint)
	end
	if build.charm then
		table.insert(words, CHARM .. "=" .. build.charm)
	end
	if #words == 0 then
		return ""
	end
	return weaponId .. "|" .. table.concat(words, ";")
end

-- As it stands in an attribute: a plain gun has a line too.
function GunBuild.line(weaponId: string, text: string?): string
	return if text and text ~= "" then text else weaponId .. "|"
end

-- Whether that is a line of this gun, a plain one's as well.
function GunBuild.names(weaponId: string, text: any): boolean
	return typeof(text) == "string" and string.sub(text, 1, #weaponId + 1) == weaponId .. "|"
end

--[[ What a player has on this gun, by what the server wrote on them: for a screen that draws somebody
     else's flash, tracer or tile, and for the server where it has no slot at hand. The two guns somebody
     carries are never the same one. "" when they do not carry it. ]]
function GunBuild.of(player: Player, weaponId: string): string
	for _, name in { Attributes.Loadout.PrimaryBuild, Attributes.Loadout.SecondaryBuild } do
		local text = player:GetAttribute(name)
		if GunBuild.names(weaponId, text) then
			return text :: string
		end
	end
	return ""
end

-- Nil for a plain gun, for a line that is another gun's, and for anything that is no such line.
function GunBuild.decode(weaponId: string, text: any): Build?
	if typeof(text) ~= "string" or text == "" then
		return nil
	end
	local whose, rest = string.match(text, "^(%w+)|(.+)$")
	if whose ~= weaponId or not rest then
		return nil
	end
	local raw: any = { parts = {} }
	for key, id in string.gmatch(rest, "(%w+)=(%w+)") do
		if key == PAINT then
			raw.paint = id
		elseif key == CHARM then
			raw.charm = id
		else
			raw.parts[key] = id
		end
	end
	local build = GunBuild.sanitise(weaponId, raw)
	if not build.parts and not build.paint and not build.charm then
		return nil
	end
	return build
end

-- The part in a place of a build, or nil.
function GunBuild.partAt(build: Build?, slot: string): string?
	local parts = build and build.parts
	return if parts then parts[slot] else nil
end

--[[ A build that is the same but for one place: "Sight" and the other slots, "Paint" or "Charm". Nil
     takes off what is there. ]]
function GunBuild.with(weaponId: string, build: Build?, place: string, id: string?): Build
	local raw: any = { parts = {} }
	if build then
		for slot, part in build.parts or {} do
			raw.parts[slot] = part
		end
		raw.paint = build.paint
		raw.charm = build.charm
	end
	if place == PAINT then
		raw.paint = id
	elseif place == CHARM then
		raw.charm = id
	else
		raw.parts[place] = id
	end
	return GunBuild.sanitise(weaponId, raw)
end

-- ── what it makes of the gun ────────────────────────────────────────────────

-- As scripts/weapon_balance.py counts it. A very good finger pulls a trigger this often in a second.
local CLICKS = 8
--[[ The most a gun may do in a second over a long fight, by class: what that script allows a sold one,
     with a little room. A light machine gun is held to itself: doing the most over a long fight is what
     it is for. ]]
local LIMIT = table.freeze({
	SMG = 105,
	Rifle = 105,
	Marksman = 105,
	Pistol = 107,
	Shotgun = 107,
})
local LMG_ROOM = 1.06
-- A finger's fastest, by the same script, and what one player may fire in a second whatever it is
-- (GameConfig.HitValidation.MaxShotsPerSecond), with a little room.
local FASTEST_FINGER = 480
local FASTEST = 1300
-- The nearest a holo sight brings anything: one degree over where the crosshair gives way to a scope.
local WINDOW = 46
local HIP_OVER_AIM = 1.1

local function byHand(definition: WeaponDefinition): boolean
	return definition.fireMode ~= "Auto" and definition.fireMode ~= "Melee"
end

local function between(definition: WeaponDefinition): number
	local own = 60 / math.max(definition.rpm, 1)
	return if byHand(definition) then math.max(own, 1 / CLICKS) else own
end

--[[ Shots a minute, as a screen says it. A gun with one round in it cannot shoot faster than it is loaded: the
     Crossbow's own 120 stood over the Lever-Action's 105, and it does forty. ]]
function GunBuild.rate(definition: WeaponDefinition): number
	if definition.magSize ~= 1 then
		return definition.rpm
	end
	return math.min(definition.rpm, 60 / math.max(definition.reloadTime + definition.reloadPerShell, 0.01))
end

-- Damage a second to one body with the reload counted in, magazine after magazine.
function GunBuild.sustained(definition: WeaponDefinition): number
	local shot = definition.damage * definition.pellets
	local size = definition.magSize
	if size <= 0 or definition.reserveMax == 0 then
		return shot * definition.rpm / 60
	end
	local reload = definition.reloadTime + definition.reloadPerShell * size
	return shot
		* size
		/ ((size - 1) * between(definition) + math.max(reload, 60 / math.max(definition.rpm, 1)))
end

local function limitOf(base: WeaponDefinition): number
	local limit = (LIMIT :: any)[base.class]
	if limit then
		return math.max(limit, GunBuild.sustained(base))
	end
	return if base.class == "LMG" then GunBuild.sustained(base) * LMG_ROOM else math.huge
end

local function hold(definition: any, base: WeaponDefinition)
	local limit = limitOf(base)
	if GunBuild.sustained(definition) <= limit then
		return
	end
	local shot = definition.damage * definition.pellets
	local size = definition.magSize
	local reload = shot * size / limit - (size - 1) * between(definition)
	definition.reloadTime = reload - definition.reloadPerShell * size
end

--[[ How many rounds: whole ones, and never the same as before when a part says it changes them. ]]
local function rounds(size: number, by: number): number
	if size <= 0 or by == 1 then
		return size
	end
	local new = math.floor(size * by + 0.5)
	if by > 1 then
		return math.max(new, size + 1)
	end
	return math.max(math.min(new, size - 1), 1)
end

local function change(definition: any, field: string, by: number)
	local value = definition[field]
	if typeof(value) ~= "number" then
		return
	end
	if field == "magSize" then
		definition.magSize = rounds(value, by)
	else
		definition[field] = value * by
	end
end

--[[ Held weakly: a table lives as long as somebody has the gun, and a client that sends one build after
     the other fills nothing. ]]
local made: { [string]: any } = setmetatable({}, { __mode = "v" }) :: any

local function make(base: WeaponDefinition, parts: { [string]: string }): WeaponDefinition
	local definition: any = table.clone(base)
	for _, slot in GunsmithConfig.Slots do
		local part = parts[slot] and GunsmithConfig.Parts[parts[slot]]
		if part then
			for _, pair in part.gives do
				change(definition, pair[1], pair[2])
			end
			for _, pair in part.costs do
				change(definition, pair[1], pair[2])
			end
			if part.closer then
				-- Not on a gun that sees further than that by itself: a window is no telescope.
				definition.aimFov =
					math.min(definition.aimFov, math.max(definition.aimFov - part.closer, WINDOW))
			end
			if part.zoom then
				definition.aimFov = math.min(definition.aimFov, part.zoom)
			end
			if part.scope then
				definition.scope = part.scope
			end
			if part.optic then
				definition.optic = true
			end
			if part.quiet then
				definition.quiet = part.quiet
			end
			if part.torch then
				definition.torch = part.torch
			end
			if part.laser then
				definition.laser = true
			end
		end
	end
	-- A laser may make the hip as good as the eye, and no better: aiming must never be the worse way.
	definition.spreadHip = math.max(definition.spreadHip, definition.spreadAim * HIP_OVER_AIM)
	definition.rpm =
		math.min(definition.rpm, if byHand(base) then math.max(FASTEST_FINGER, base.rpm) else FASTEST)
	hold(definition, base)
	return table.freeze(definition)
end

--[[ The numbers of this gun with this build on it. The gun's own table when there are no parts on it:
     paint and charms are only looks. Nil for an id that is no weapon. ]]
function GunBuild.definition(weaponId: string, text: any): WeaponDefinition?
	local base = WeaponConfig.get(weaponId)
	if not base or typeof(text) ~= "string" or text == "" then
		return base
	end
	local build = GunBuild.decode(weaponId, text)
	local parts = build and build.parts
	if not parts then
		return base
	end
	-- By its parts alone: the same gun in another paint is the same gun.
	local key = GunBuild.encode(weaponId, { parts = parts })
	local found = made[key]
	if not found then
		found = make(base, parts)
		made[key] = found
	end
	return found
end

return table.freeze(GunBuild)
