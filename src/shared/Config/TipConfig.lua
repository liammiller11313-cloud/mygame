--!strict
--[[
	TipConfig: the tips on the loading screen, one short sentence each.

	For somebody who is here for the first time and has four seconds. A tip in a round comes at
	the moment it is needed and is LessonConfig's; these have to be of use before anything has
	happened, so each one says a thing that wins a round or keeps somebody in it.

	── THE WORDS ───────────────────────────────────────────────────────────────
	One sentence, or two short ones, of at most Longest letters: that is one line on an iPhone. No
	number that a change of balance would make a lie. A thing goes by the name it has on the
	screen: SHOVE and REVIVE on the touch pad, SHOP and CAREER in the menu.

	── A BUTTON ────────────────────────────────────────────────────────────────
	`action` is a verb of InputController's, and %s in `say` is the key or button it is on for
	whoever reads it, off the live keymap. On a touch screen there is no key, so `touch` says it
	there with the word on the pad. A tip whose verb has no key on what is in the player's hands
	is left out.

	── WHO IT IS ABOUT, AND WHERE ──────────────────────────────────────────────
	A dead player reads them too, over the shoulder of whoever they are watching (Waiting, and
	UI/LessonController). `about` is the kind of zombie a tip is the answer to, or Own for one's own
	rocket and one's own fire: whoever was got by it reads that one first. `mode` is the only mode
	a tip is of any use in, and in a round of another one nobody waits with it.

	── WHAT IS TRUE ────────────────────────────────────────────────────────────
	`from` is where in the code the sentence is true. Nobody reads it but whoever changes that
	place, or this one.
]]

local PlayerListConfig = require(script.Parent.PlayerListConfig)

local TipConfig = {}

-- Off, there is a bar and no tips over it, and nothing about them is kept.
TipConfig.Enabled = true

TipConfig.Label = "TIP"
TipConfig.Longest = 60 -- letters
TipConfig.Hold = 4 -- seconds one of them stands
TipConfig.Change = 0.4 -- of which going and coming, each

--[[ For a dead player with somebody to watch: the first tip `After` seconds from their death, when
     the death card has gone, and a new one every `Every`. Nine, because the longest has sixty
     letters and there is a fight to look at meanwhile. Enabled = false: nobody reads anything.
     HoldOn: one tip under MOVING YOU TO ANOTHER SERVER. ]]
TipConfig.Waiting = table.freeze({ Enabled = true, After = 3, Every = 9, HoldOn = true })

export type Tip = {
	id: string,
	say: string,
	action: string?,
	touch: string?,
	about: string?,
	mode: string?,
	from: string,
}

--[[ The three that matter most. A new player's first visit begins with the first of them, the
     second visit with the second and the third with the third; the other two come right after. ]]
local FIRST: { Tip } = {
	{
		id = "together",
		say = "Stay together. A friend can pick you up when you go down.",
		from = "SurvivorService: INTERACT.Revive",
	},
	{
		id = "head",
		say = "Aim for the head. It hurts them much more.",
		about = "Common",
		from = "GameConfig.HitRegionMultipliers",
	},
	{
		id = "shove",
		say = "Press %s to shove zombies away from you.",
		action = "Shove",
		touch = "Tap SHOVE to push zombies back when they get close.",
		from = "GameConfig.Shove, MeleeService",
	},
}

local REST: { Tip } = {
	-- ── hands ───────────────────────────────────────────────────────────────
	{
		id = "revive",
		say = "Stand over a friend who is down and hold %s to help.",
		action = "Interact",
		touch = "Stand over a friend who is down and hold REVIVE.",
		from = "GameConfig.Survivor.ReviveTime, TouchController's words",
	},
	{
		id = "slide",
		say = "Press %s while you run to slide.",
		action = "Crouch",
		touch = "While you run, CROUCH turns into SLIDE. Tap it to slide.",
		from = "SlideController, TouchController's words",
	},
	{
		id = "ping",
		say = "Press %s to point something out to your team.",
		action = "Ping",
		touch = "Tap PING to point something out to your team.",
		from = "CalloutController",
	},
	-- ── staying alive ───────────────────────────────────────────────────────
	{
		id = "down",
		say = "When you are down, keep shooting. Help can still come.",
		from = "GameConfig.Survivor.IncapWeapon",
	},
	{
		id = "pills",
		say = "Pills help right away, but that health fades again.",
		from = "GameConfig.Survivor.PillHealth, PillDecayPerSecond",
	},
	{
		id = "crate",
		say = "Open an ammo crate next to your team. They get some, too.",
		from = "AmmoCrateService: share",
	},
	-- ── the special infected ────────────────────────────────────────────────
	{
		id = "pinned",
		say = "A Hunter or a Jockey on a friend? Shove it off or shoot it.",
		from = "Specials/Hunter, Specials/Jockey, MeleeService",
	},
	{
		id = "hunter",
		say = "A Hunter growls before it jumps. Stay close to a friend.",
		about = "Hunter",
		from = "Specials/Hunter: CROUCH_TIME, ISOLATION_BIAS",
	},
	{
		id = "jockey",
		say = "A Jockey steers you away. Walk against it until help comes.",
		about = "Jockey",
		from = "Specials/Jockey: the ride is a tug of war",
	},
	{
		id = "charger",
		say = "A Charger roars, then runs. Step aside at the last moment.",
		about = "Charger",
		from = "Specials/Charger: WindUp, and in Charge it still turns a little",
	},
	{
		id = "boomer",
		say = "Shoot a Boomer from far away. Up close it bursts on you.",
		about = "Boomer",
		from = "Specials/Boomer: BURST_RADIUS",
	},
	{
		id = "spitter",
		say = "Get out of a Spitter's green acid. Do not stand still.",
		about = "Spitter",
		from = "Specials/Spitter: the longer in it, the more it hurts",
	},
	{
		id = "tongue",
		say = "A Tongue grabs from far away. A wall between you stops it.",
		about = "Tongue",
		from = "Specials/Tongue: needs line of sight and keeps needing it",
	},
	{
		id = "witch",
		say = "Hear crying? That is a Witch. Stay away and do not shoot.",
		about = "Witch",
		from = "Specials/Witch: NEAR, SHOT",
	},
	{
		id = "tank",
		say = "Fire hurts a Tank badly. Save a Molotov for him.",
		about = "Tank",
		from = "InfectedConfig: Tank.burnDamagePerSecond",
	},
	{
		id = "tankmiss",
		say = "When a Tank swings and misses, shoot. It hurts him double.",
		from = "Specials/Tank: EXPOSED_MULTIPLIER",
	},
	{
		id = "metallic",
		say = "The Metallic charges in a straight line. Step to the side.",
		about = "Metallic",
		from = "Specials/Metallic: Charge",
	},
	{
		id = "bacteria",
		say = "The Bacteria Monster grows where you stand. Keep moving.",
		about = "BacteriaMonster",
		from = "Specials/BacteriaMonster: a colony under whoever shot it",
	},
	{
		id = "own",
		say = "Your own rockets, bombs and fire hurt you, too. Keep away.",
		about = "Own",
		from = "DamageService: a player's own blast and fire",
	},
	{
		id = "pipe",
		say = "Zombies run after a pipe bomb. Throw it away from you.",
		from = "ProjectileService: PIPE_LURE_RADIUS",
	},
	-- ── a round ─────────────────────────────────────────────────────────────
	{
		id = "campaign",
		say = "Campaign: follow the orange. It shows you where to go next.",
		mode = "Campaign",
		from = "CampaignConfig.Guide.Brief: the mark, and in the Backrooms the cable",
	},
	{
		id = "circle",
		say = "Campaign: stand in the white circle together. It is faster.",
		mode = "Campaign",
		from = "CampaignConfig.crewRate",
	},
	{
		id = "loot",
		say = "Classic: every map has a locked loot room. Find a way in.",
		mode = "Classic",
		from = "PuzzleConfig.Puzzles, one for each map",
	},
	{
		id = "everyman",
		say = "EVERY MAN FOR THEMSELVES: other players can shoot you.",
		mode = "EveryMan",
		from = "EveryManConfig.hitDamage",
	},
	{
		id = "wally",
		say = "Find Wally, the little walrus light, and keep him safe.",
		from = "WallyService, ProgressionConfig.Xp.Wally",
	},
	-- ── between rounds ──────────────────────────────────────────────────────
	{
		id = "shop",
		say = "Every round pays you. A gun from the SHOP is yours forever.",
		from = "EconomyConfig, ShopController",
	},
	{
		id = "gunsmith",
		say = "Use a gun to level it up. The GUNSMITH has parts for it.",
		from = "GunsmithConfig: How one gets a part",
	},
	{
		id = "daily",
		say = "A free reward waits for you in CAREER every day.",
		from = "ProgressionConfig.LoginStreak",
	},
}

if PlayerListConfig.Enabled then
	table.insert(REST, {
		id = "whoishere",
		say = "Hold %s to see who is here and how they are doing.",
		action = "PlayerList",
		touch = "Tap the people next to PAUSE to see who is here.",
		from = "PlayerListController, PlayerListConfig.Enabled",
	})
end

for _, list in { FIRST, REST } do
	for _, tip in list do
		table.freeze(tip)
	end
end
TipConfig.First = table.freeze(FIRST)
TipConfig.Rest = table.freeze(REST)

--[[
	All of them in the order one visit shows them.

	`visits` is how often this player has seen the screen before, as far as that is known: while
	it is under the number of First, the visit begins with those, its own one in front. After
	that they are among the others. `last` is the tip the last screen began with, which this one
	does not begin with again.
]]
function TipConfig.order(random: Random, visits: number, last: string?): { Tip }
	local mixed = table.clone(REST)
	local out: { Tip } = {}
	if visits < #FIRST then
		for step = 0, #FIRST - 1 do
			table.insert(out, FIRST[(visits + step) % #FIRST + 1])
		end
	else
		for _, tip in FIRST do
			table.insert(mixed, tip)
		end
	end
	for index = #mixed, 2, -1 do
		local other = random:NextInteger(1, index)
		mixed[index], mixed[other] = mixed[other], mixed[index]
	end
	table.move(mixed, 1, #mixed, #out + 1, out)
	if last and out[1].id == last then
		out[1], out[2] = out[2], out[1]
	end
	return out
end

--[[ What there is to read about what killed somebody: `kind` is one of Enums.Infected, or Own. ]]
function TipConfig.about(kind: string?): Tip?
	if kind then
		for _, list in { FIRST, REST } do
			for _, tip in list do
				if tip.about == kind then
					return tip
				end
			end
		end
	end
	return nil
end

--[[ All that is of use to somebody dead in a round of `mode`, in the order they read it: the answer
     to what got them, then the rest mixed. What is to be done with living hands comes after what
     is only to be known. ]]
function TipConfig.waiting(random: Random, kind: string?, mode: string): { Tip }
	local answer = TipConfig.about(kind)
	local known: { Tip }, done: { Tip } = {}, {}
	for _, tip in TipConfig.order(random, #FIRST, nil) do
		if tip ~= answer and (tip.mode == nil or tip.mode == mode) then
			table.insert(if tip.action then done else known, tip)
		end
	end
	local out: { Tip } = if answer then { answer } else {}
	table.move(known, 1, #known, #out + 1, out)
	table.move(done, 1, #done, #out + 1, out)
	return out
end

--[[ A tip as somebody playing with `scheme` (InputController.Scheme) reads it, or nil for one
     that is not for them. `key` is what its verb is on there, "" for nothing. ]]
function TipConfig.read(tip: Tip, scheme: string, key: string): string?
	if not tip.action then
		return tip.say
	elseif scheme == "Touch" then
		return tip.touch
	end
	return if key ~= "" then string.format(tip.say, key) else nil
end

return table.freeze(TipConfig)
