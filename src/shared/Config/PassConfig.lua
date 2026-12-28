--!strict
--[[
	PassConfig — what is for sale for Robux.

	── WHY THIS IS NOT IN EconomyConfig ─────────────────────────────────────────
	The obvious build adds a row to EconomyConfig.Catalogue with a category of
	"PASSES" and gets three things wrong at once:

	  * `priceOf` returns Dollars, and the shop compares that against a balance.
	    A pass priced 100 would read as a hundred Dollars — buyable by anyone who
	    played two rounds.
	  * `defaultOwned()` walks the catalogue and grants everything priced at or
	    below zero, because that is how the starting UMP-45 and M1911 are handed
	    out. A pass with no Dollars price would be **given away free on join**.
	  * `economy.py` models a round's pacing from that catalogue and fails the
	    build when the numbers drift. A Robux price in there is not a number it
	    can reason about.

	Two currencies, two catalogues. They meet in exactly one place — the shop
	draws a tab from each — and nowhere else.

	── OWNERSHIP LIVES NOWHERE ──────────────────────────────────────────────────
	Nothing in this file, and nothing anywhere else, writes pass ownership to a
	profile. `ProfileService.owned` is the Dollars economy's set and it lives in a
	DataStore, which means a bad save or a wiped key takes an item away. That is
	survivable for a gun somebody earned in an evening and unacceptable for one
	they paid real money for.

	Roblox already stores this, permanently and authoritatively. PassService asks
	it once per session and caches the answer in memory. See its header.

	── AND IT IS WIRED, WHICH IT WAS NOT WHEN THIS WAS WRITTEN ──────────────────
	This block used to carry a ⚠ saying `PassService:owns` had no callers and
	that buying the pack changed nothing. Both halves are now false and were left
	standing long after they stopped being true, which is the more dangerous
	direction for a warning to be wrong in: it reads as a reason not to publish.

	The four weapons below are real WeaponConfig entries. ProfileService and
	LoadoutService both reach PassService through the registry, so owning the
	pass merges into the unlocked set the loadout UI and every equip gate read.

	The design question the old text said was unmade has been made, too, and the
	answer was not "classic tools in their own lane". The author's own Tools sit
	in Assets.Weapons and contribute their parts and their Grip pose; everything
	they DO comes from WeaponConfig and the services, because sanitise() destroys
	every script in a supplied asset and that is the security line. See
	docs/BRICKBATTLE_WEAPONS.md.

	── FOUR OF THE SEVEN, AND WHY ───────────────────────────────────────────────
	The pack is seven tools. Four of them are weapons in the sense WeaponConfig
	means: a thing held in a slot that damages what it points at. Those are
	listed below. The other three are not, and forcing them into a weapon block
	would be the wrong shape rather than a shortcut:

	  * the TIMEBOMB is a throwable. This game already has that pipeline —
	    ProjectileService, a map family, an inventory slot — and it is where a
	    planted bomb belongs, beside the pipe bomb it is a cousin of.
	  * the SUPERBALL is a thrown bouncing projectile with no barrel and no
	    magazine. Same pipeline as the timebomb, different fuse.
	  * the TROWEL builds geometry. It is not a weapon in any sense and it wants
	    the barricade system, not the ballistics one.

	Selling four and describing seven would be a lie, so `grants` says four. The
	other three arrive when their pipelines do.

	The rule that produced that warning still stands for anything added later:
	do not sell a pass whose weapons are not in WeaponConfig. Selling a hundred
	Robux for nothing is a refund and a report, not a bug. The four below have
	been checked against it — see the ids in `grants`.

	── A PASS FOR ONE WEAPON ────────────────────────────────────────────────────
	The LAMPLIGHTER and the FOURTH OF JULY are a pass each. Their weapons are only in
	the game once their file has been imported (Util/NewGuns), and that rule holds for
	them by itself: a pass whose weapon is not in is not in either. `get`, `all` and
	`forWeapon` do not know it, so it is not shown, not sold and gives nothing. `known`
	is for a save, and for a purchase that has been made already.

	Roblox owns their price, and there is no copy of it here. Until Roblox has said
	that one is for sale, and for how much, nobody sees it but those who have it.
]]

local NewGuns = require(script.Parent.Parent.Util.NewGuns)

export type Pass = {
	id: string, -- our own key, stable across renames
	gamePassId: number, -- the id Roblox knows it by
	displayName: string,
	-- What it costs, for display only; Roblox owns the real price. None: nothing is shown until Roblox has said it.
	robux: number?,
	image: string?, -- 512x512, drawn where a weapon's 3D preview would be
	-- The one weapon it is for. It is drawn as that weapon and has no picture of its own.
	weapon: string?,
	-- Not shown before Roblox has said that it is for sale (PassController.isOffered).
	onWord: boolean?,
	blurb: string,
	--[[ What buying it actually gives, in the player's words rather than ours.
	     Drawn as a list under the image, because a pass with no visible contents
	     is asking for a hundred Robux on trust. ]]
	grants: { string },
	--[[ And the same thing in ids: the WeaponConfig entries owning this pass
	     unlocks. Kept separate from `grants` on purpose — one is prose for a
	     storefront and the other is the gate, and collapsing them would make
	     every wording change a balance change. A weapon here does not need a
	     shop row: LoadoutConfig.candidates already appends anything in
	     WeaponConfig the catalogue does not list. ]]
	grantsWeapons: { string },
}

local PassConfig = {}

PassConfig.Passes = table.freeze({
	{
		id = "BrickbattlersPack",
		gamePassId = 1975538258,
		displayName = "BRICKBATTLER'S PACK",
		robux = 100,
		image = "rbxassetid://124168366933983",
		blurb = "Four classics out of Brickbattle Ultimate, pogo and all.",
		grants = {
			"Classic Sword",
			"Classic Paintball Gun",
			"Classic Slingshot",
			"Rocket Launcher",
		},
		grantsWeapons = {
			"ClassicSword",
			"ClassicPaintballGun",
			"ClassicSlingshot",
			"ClassicRocketLauncher",
		},
	},
	{
		id = "LamplighterPass",
		gamePassId = 2133763900,
		displayName = "LAMPLIGHTER",
		weapon = "Lamplighter",
		onWord = true,
		blurb = "Primary, twelve flames to a bottle of gas.",
		grants = {
			"Tosses small flames that stick to walls and zombies and burn on.",
			"The lantern on it lights your way.",
		},
		grantsWeapons = { "Lamplighter" },
	},
	{
		id = "FourthOfJulyPass",
		gamePassId = 2134233526,
		displayName = "FOURTH OF JULY",
		weapon = "FourthOfJuly",
		onWord = true,
		blurb = "Sidearm, one rocket at a time.",
		grants = {
			"Fires a rocket that bursts into a firework, every time a different one.",
			"Its blast hurts you too. Keep your distance.",
		},
		grantsWeapons = { "FourthOfJuly" },
	},
} :: { Pass })

local byId: { [string]: Pass } = {}
local byGamePassId: { [number]: Pass } = {}
local byWeapon: { [string]: Pass } = {}
for _, pass in PassConfig.Passes do
	byId[pass.id] = pass
	byGamePassId[pass.gamePassId] = pass
	for _, weaponId in pass.grantsWeapons do
		byWeapon[weaponId] = pass
	end
end

-- Whether everything it gives is in the game (Util/NewGuns).
local function isIn(pass: Pass): boolean
	for _, weaponId in pass.grantsWeapons do
		if not NewGuns.isIn(weaponId) then
			return false
		end
	end
	return true
end

function PassConfig.get(id: string): Pass?
	local pass = byId[id]
	return if pass and isIn(pass) then pass else nil
end

-- The same for one that is not in the game just now: for a save, which must not lose it.
function PassConfig.known(id: string): Pass?
	return byId[id]
end

-- Every pass there is for a player, in the order they are written in.
function PassConfig.all(): { Pass }
	local out: { Pass } = {}
	for _, pass in PassConfig.Passes do
		if isIn(pass) then
			table.insert(out, pass)
		end
	end
	return out
end

--[[ The lookup the purchase-finished signal needs: Roblox hands back the game
     pass id it just sold, and nothing else. ]]
function PassConfig.byGamePassId(gamePassId: number): Pass?
	return byGamePassId[gamePassId]
end

--[[
	Which pass unlocks this weapon, or nil for one bought with Dollars.

	The question the LOADOUT screen has, and it had no way to ask it. A pack
	weapon has no catalogue row, so an unowned one drew as a bare "LOCKED" — no
	price, nothing saying it was for sale at all — and pressing it opened the
	shop on a weapons tab that does not stock it. Four weapons behind a hundred
	Robux, presented as four weapons behind nothing.

	Built from `grantsWeapons` rather than written out, so it is the same list
	the entitlement is granted from and cannot disagree with it.
]]
function PassConfig.forWeapon(weaponId: string): Pass?
	local pass = byWeapon[weaponId]
	return if pass and isIn(pass) then pass else nil
end

--[[ Formatted the way Roblox writes a price, so the shop's Robux column cannot
     drift from the prompt the player is about to see. ]]
function PassConfig.format(robux: number): string
	return "R$ " .. tostring(robux)
end

return PassConfig
