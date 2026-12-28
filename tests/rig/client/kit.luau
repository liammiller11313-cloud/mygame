--[[
	kit — what many scenes begin with and what many of them look at. Every function here is a name a scene has.

		who { level = 24, ... }     somebody with things of their own: their profile as the server would send it
		menu()                      past the loading screen, standing in the main menu
		quiet(gui, seconds)         lets time pass until nothing of a screen moves any more, at most that long
		round { wave = 3, ... }     in a round: a floor, a body, teammates, a gun in hand, the HUD
		guns()                      plain models for every weapon, where the owner's own would lie
		votes()                     the map vote opens, with every map there is
		buttons(gui)                everything of a screen that can be pressed now
		words(gui)                  everything that is written on it now
		checkFingers(gui, tag)      large enough, on the glass, on top, clear of Roblox's own buttons, not over another
		checkGlass(gui, tag)        nothing that is read or pressed is off the glass, behind the notch or Roblox's buttons
]]

local kit = {}

local Economy = require(moduleAt("shared/Config/EconomyConfig"))
local Attributes = require(moduleAt("shared/Net/Attributes"))

-- ── somebody ────────────────────────────────────────────────────────────────

-- What the server says of the player. A scene changes it and calls who() again.
kit.profile = {
	level = 24,
	dollars = 12400,
	scrip = 385,
	rounds = 12, -- none means somebody new, whom Wally shows around
	owned = {
		UMP45 = true,
		M1911A1 = true,
		Knife = true,
		M4A1 = true,
		Shotgun = true,
		AKM = true,
		M9 = true,
		Machete = true,
	},
	loadouts = {
		{ Primary = "M4A1", Secondary = "M1911A1", Melee = "Knife" },
		{ Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" },
		{ Primary = "Shotgun", Secondary = "M9", Melee = "Machete" },
	},
	active = 1,
	abilities = {},
	abilitySlots = {},
	smith = { owned = {}, guns = {} },
	passes = {},
	tourPaid = true,
	settings = {},
	extra = {}, -- anything else for ProfileSynced, by name
}

--[[ Sends the whole of it: attributes, ProfileSynced, ProgressionSynced, PassesSynced, SettingsLoaded. ]]
function kit.who(changes)
	local p = kit.profile
	for name, value in changes or {} do
		p[name] = value
	end
	me:SetAttribute(PA.Dollars, p.dollars)
	me:SetAttribute(PA.Scrip, p.scrip)
	me:SetAttribute(PA.Level, p.level)
	local owned = table.clone(p.owned)
	for id, item in Economy.Items or {} do
		if type(item) == "table" and item.price == 0 then
			owned[id] = true
		end
	end
	local payload = {
		dollars = p.dollars,
		owned = owned,
		loadouts = p.loadouts,
		loadoutNames = p.loadoutNames,
		active = p.active,
		abilities = p.abilities,
		abilitySlots = p.abilitySlots,
		goal = "",
		tourPaid = p.tourPaid,
		smith = p.smith,
		degraded = false,
	}
	for name, value in p.extra do
		payload[name] = value
	end
	hear("ProfileSynced", payload)
	hear("ProgressionSynced", {
		xp = 48210,
		level = p.level,
		into = 900,
		cost = 1750,
		scrip = p.scrip,
		passTier = 7,
		degraded = false,
		quests = {},
		weekly = {},
		login = { day = 3, streak = 3, pending = false, dollars = 300, scrip = 15 },
		day = 20000,
		week = 2850,
		lifetime = {
			rounds = p.rounds,
			kills = p.rounds * 214,
			victories = math.floor(p.rounds / 4),
			headshots = p.rounds * 40,
			revives = p.rounds * 2,
			bestWave = 12,
		},
	})
	hear("PassesSynced", p.passes)
	if not kit.settled then
		kit.settled = true
		hear("SettingsLoaded", p.settings)
	end
end

-- ── the way to the menu ─────────────────────────────────────────────────────

--[[ Past the loading screen with a press, as somebody does who has seen it, and on until the menu can be used. ]]
function kit.menu(changes)
	kit.who(changes)
	local splash, menuOf = Registry.find("SplashController"), Registry.find("MainMenuController")
	run(3)
	if splash and splash:isRunning() then
		local w, h = ui.viewport()
		if DEVICE.pad then
			key(Enum.KeyCode.ButtonA)
		else
			input.down(w / 2, h / 2)
			run(0.07)
			input.up()
		end
	end
	for _ = 1, 100 do
		if menuOf:page() == "Root" then
			break
		end
		run(0.2)
	end
	expect(menuOf:page() == "Root", "the main menu stands within 23 seconds")
	run(1.5)
	return menuOf
end

function kit.gui(name: string)
	return playerGui:FindFirstChild(name)
end

--[[ Lets time pass until two pictures a tenth of a second apart have everything in the same place. ]]
kit.settleScreen = function(gui)
	return kit.quiet(gui, 2)
end
function kit.quiet(gui, most: number?)
	local before
	for _ = 1, math.ceil((most or 3) / 0.1) do
		run(0.1)
		local now = {}
		for _, item in ui.pile(gui) do
			table.insert(
				now,
				string.format("%.1f %.1f %.1f %.1f", item.box.x, item.box.y, item.box.w, item.box.h)
			)
		end
		local all = table.concat(now, "|")
		if all == before then
			return true
		end
		before = all
	end
	return false
end

-- ── looking at a screen ─────────────────────────────────────────────────────

-- Every piece of a screen that is shown, with its box and what cuts it off, the lowest first.
function kit.pieces(gui)
	ui.settle()
	local out = {}
	local function take(items)
		for _, item in items do
			table.insert(out, item)
			if item.children then
				take(item.children)
			end
		end
	end
	if gui.Enabled then
		take(ui.pile(gui))
	end
	return out
end

-- The part of a piece that can be seen, in points of the glass: x1, y1, x2, y2. Nil when none of it is.
local function seen(item)
	local box = item.box
	local cut = { box.x, box.y, box.w, box.h }
	if item.clip and not item.turn then
		cut = ui.layout.meet(item.clip, cut)
	end
	if cut[3] <= 0.5 or cut[4] <= 0.5 then
		return nil
	end
	local x, y = ui.glass(cut[1], cut[2])
	return { x, y, x + cut[3], y + cut[4] }
end
kit.seen = seen

--[[ A piece that is not seen because it stands beside the glass, and not because a list or a frame cuts it off. ]]
local function beside(item, gui): boolean
	local box = item.box
	if item.turn or box.w <= 0 or box.h <= 0 or seen(item) then
		return false
	end
	local at = item.object.Parent
	while at and at:IsA("GuiObject") do
		if at.ClipsDescendants or at.ClassName == "ScrollingFrame" or at.ClassName == "CanvasGroup" then
			return false
		end
		at = at.Parent
	end
	local cut = ui.layout.meet(ui.clip(gui), { box.x, box.y, box.w, box.h })
	return cut[3] <= 0.5 or cut[4] <= 0.5
end

--[[ What takes a press: buttons and boxes that are Active and can be seen. A sheet as large as the screen, which
     only catches what falls beside, is none. With `all` also what stands wholly beside the glass (its rect is nil). ]]
function kit.buttons(gui, all: boolean?)
	local out = {}
	local w, h = ui.viewport()
	for _, item in kit.pieces(gui) do
		local object = item.object
		if (object:IsA("GuiButton") or object:IsA("TextBox")) and object.Active then
			local rect = seen(item)
			if
				(rect or (all and beside(item, gui)))
				and not (item.box.w >= w * 0.9 and item.box.h >= h * 0.9)
			then
				table.insert(out, { object = object, rect = rect, whole = item.box, item = item })
			end
		end
	end
	return out
end

function kit.words(gui, all: boolean?)
	local out = {}
	for _, item in kit.pieces(gui) do
		local object = item.object
		if ui.layout.LABELS[object.ClassName] and object.Text ~= "" and object.TextTransparency < 1 then
			local rect = seen(item)
			if rect or (all and beside(item, gui)) then
				table.insert(out, {
					object = object,
					rect = rect,
					set = item.box.text,
					item = item,
					text = object.ContentText,
				})
			end
		end
	end
	return out
end

--[[ How far the nearest list round a piece shows it: whole, or cut off by the list's edge (which a hand scrolls). ]]
local function cutByList(item): boolean
	local at = item.object.Parent
	while at and at:IsA("GuiObject") do
		if at.ClassName == "ScrollingFrame" then
			local list, box = ui.layout.of[at], item.box
			return box.y < list.y - 0.5
				or box.y + box.h > list.y + list.h + 0.5
				or box.x < list.x - 0.5
				or box.x + box.w > list.x + list.w + 0.5
		end
		at = at.Parent
	end
	return false
end

local LEAST = 42

-- Whether one rectangle has the other wholly in it: a net round a button, which gives way to it in the middle.
local function round_(outer, inner): boolean
	return inner[1] >= outer[1] - 2
		and inner[2] >= outer[2] - 2
		and inner[3] <= outer[3] + 2
		and inner[4] <= outer[4] + 2
end

--[[ Everything on a screen that a thumb has to hit. `allow[name]` is a reason why one may be otherwise. ]]
function kit.checkFingers(gui, tag: string, allow)
	allow = allow or {}
	local all = {}
	for _, each in kit.buttons(gui) do
		if not cutByList(each.item) and not allow[each.object.Name] then
			table.insert(all, each)
		end
	end
	for _, each in all do
		local r, name = each.rect, pathOf(each.object)
		local w, h = r[3] - r[1], r[4] - r[2]
		if DEVICE.touch then
			expect(
				w >= LEAST - 0.5 and h >= LEAST - 0.5,
				"%s: %s is %.0f x %.0f, less than %d points",
				tag,
				name,
				w,
				h,
				LEAST
			)
		end
		-- Through the hit test, in its middle.
		local x, y = ui.real((r[1] + r[3]) / 2, (r[2] + r[4]) / 2)
		local taker, top, _, tops = input.owner(x, y, if DEVICE.touch then "touch" else "mouse")
		local net = false
		for _, other in all do
			net = net or (other.object == taker and other ~= each and round_(r, other.rect))
		end
		expect(
			taker == each.object or net,
			"%s: a press on %s goes to %s (on top: %s)",
			tag,
			name,
			pathOf(taker),
			pathOf(if taker then top else tops[gui] or top)
		)
		-- Roblox's own two buttons take what is under them.
		local right = DEVICE.left + 12 + 142
		if DEVICE.topbar > 0 then
			expect(
				not (
						r[1] < right
						and r[3] > DEVICE.left + 12
						and r[2] < DEVICE.top + 55
						and r[4] > DEVICE.top + 11
					),
				"%s: %s is under Roblox's own buttons (%.0f, %.0f)",
				tag,
				name,
				r[1],
				r[2]
			)
		end
	end
	for i = 1, #all do
		for j = i + 1, #all do
			local a, b = all[i], all[j]
			if a.object:IsDescendantOf(b.object) or b.object:IsDescendantOf(a.object) then
				continue
			elseif round_(a.rect, b.rect) or round_(b.rect, a.rect) then
				continue
			end
			local wide = math.min(a.rect[3], b.rect[3]) - math.max(a.rect[1], b.rect[1])
			local high = math.min(a.rect[4], b.rect[4]) - math.max(a.rect[2], b.rect[2])
			expect(
				not (wide > 4 and high > 4),
				"%s: %s and %s lie over each other by %.0f x %.0f",
				tag,
				pathOf(a.object),
				pathOf(b.object),
				wide,
				high
			)
		end
	end
	return #all
end

--[[ What is read or pressed is on the glass and not behind the notch or the home bar. ]]
function kit.checkGlass(gui, tag: string, allow)
	allow = allow or {}
	local left, top = DEVICE.left, DEVICE.top
	local right, bottom = DEVICE.w - DEVICE.right, DEVICE.h
	local count = 0
	local function look(object, x1: number, y1: number, x2: number, y2: number, what: string)
		count += 1
		expect(
			x1 >= left - 1 and y1 >= top - 1 and x2 <= right + 1 and y2 <= bottom + 1,
			"%s: %s is off the glass: %.0f, %.0f to %.0f, %.0f of %d x %d",
			tag,
			what,
			x1,
			y1,
			x2,
			y2,
			DEVICE.w,
			DEVICE.h
		)
	end
	for _, each in kit.words(gui, true) do
		if not allow[each.object.Name] and not each.item.turn and each.set and not cutByList(each.item) then
			-- The words themselves, not the box they stand in.
			local box, set = each.item.box, each.set
			local ax, ay = each.object.TextXAlignment.Name, each.object.TextYAlignment.Name
			local x = box.inX
				+ (box.inW - set.width) * (if ax == "Left" then 0 elseif ax == "Right" then 1 else 0.5)
			local y = box.inY
				+ (box.inH - set.height) * (if ay == "Top" then 0 elseif ay == "Bottom" then 1 else 0.5)
			x, y = ui.glass(x, y)
			look(
				each.object,
				x,
				y,
				x + set.width,
				y + set.height,
				string.format("%s '%s'", pathOf(each.object), each.text)
			)
			-- And not behind Roblox's own two buttons, which lie over everything.
			local bx, by = DEVICE.left + 12, DEVICE.top + 11
			local wide = math.min(x + set.width, bx + 142) - math.max(x, bx)
			local high = math.min(y + set.height, by + 44) - math.max(y, by)
			expect(
				not (wide > 4 and high > 4),
				"%s: %s '%s' is behind Roblox's own buttons by %.0f x %.0f",
				tag,
				pathOf(each.object),
				each.text,
				wide,
				high
			)
		end
	end
	for _, each in kit.buttons(gui, true) do
		if not allow[each.object.Name] and not cutByList(each.item) then
			local x, y = ui.glass(each.whole.x, each.whole.y)
			look(each.object, x, y, x + each.whole.w, y + each.whole.h, pathOf(each.object))
		end
	end
	return count
end

--[[ Words that do not stand in their box and are not cut either: they run over whatever is beside them. A list of
     { object, text, wide, room }. ]]
function kit.spills(gui)
	local out = {}
	for _, each in kit.words(gui) do
		local set, box = each.set, each.item.box
		if
			set
			and not set.cut
			and (set.width > box.inW + 1.5 or set.height > box.inH + 1.5)
			and each.object.AutomaticSize.Name == "None"
		then
			table.insert(out, {
				object = each.object,
				text = each.text,
				wide = set.width,
				room = box.inW,
				high = set.height,
				tall = box.inH,
			})
		end
	end
	return out
end

-- ── a round ─────────────────────────────────────────────────────────────────

local GA, LA = Attributes.Game, Attributes.Loadout
local Workspace = game:GetService("Workspace")

--[[ What the owner's folder of models holds in the real place: here a grip and a barrel for each. ]]
function kit.guns()
	local Weapons = require(moduleAt("shared/Config/WeaponConfig"))
	local storage = game:GetService("ReplicatedStorage")
	local assets = storage:FindFirstChild("Assets") or newInstance("Folder", "Assets", storage)
	local folder = assets:FindFirstChild("Weapons") or newInstance("Folder", "Weapons", assets)
	for id in Weapons.Definitions do
		if not folder:FindFirstChild(id) then
			local model = newInstance("Model", id, nil)
			P.part("Handle", V(0.3, 0.5, 0.4), V(0, -0.3, 0), model)
			P.part("Barrel", V(0.3, 0.5, 3), V(0, 0, 0), model)
			model.Parent = folder
		end
	end
end

local function survivor(player, colour: number, health: number)
	player:SetAttribute(PA.State, "Healthy")
	player:SetAttribute(PA.Health, health)
	player:SetAttribute(PA.TempHealth, 0)
	player:SetAttribute(PA.IncapCount, 0)
	player:SetAttribute(PA.Colour, colour)
	player:SetAttribute(PA.Ready, true)
	player:SetAttribute(PA.RoundKills, 40 - colour * 7)
end

--[[ A round that is running, as far as a screen can tell. options: mode, map, wave, seconds (left of the wave),
     mates (how many others, 3), primary, secondary, melee, throwable, health, pills, ammo, reserve. ]]
function kit.round(options)
	local o = options or {}
	local map = o.map or "Zombieville"
	local now = Workspace:GetServerTimeNow()
	local live = Workspace:FindFirstChild("CurrentMap") or newInstance("Folder", "CurrentMap", Workspace)
	local world = live:FindFirstChild(map)
	if not world then
		world = newInstance("Model", map, nil)
		P.part("Floor", V(400, 2, 400), V(0, -1, 0), world)
		world.Parent = live
	end
	Workspace:SetAttribute(GA.MapParts, 1)
	Workspace:SetAttribute(GA.CurrentMap, map)
	Workspace:SetAttribute(GA.MapPhase, "Ready")
	Workspace:SetAttribute(GA.Mode, o.mode or "Classic")
	Workspace:SetAttribute(GA.Difficulty, o.difficulty or "Medium")
	hear("MapLoading", { mapId = map, phase = "Ready" })

	if not me.Character then
		E.spawn(me, V(0, 3, 0))
	end
	kit.mates = kit.mates or {}
	for i = #kit.mates + 1, o.mates or 3 do
		local name = ({ "NightOwl_77", "BrickLayer", "LampLighter_XL", "Moth", "Dana_R", "Wick", "Ember" })[i]
			or ("Mate" .. i)
		local mate = E.addPlayer(name, 2000 + i, name)
		E.spawn(mate, V(4 * i, 3, -12))
		table.insert(kit.mates, mate)
		survivor(mate, i + 1, 100 - i * 22)
	end
	for name, value in
		{
			[LA.PrimaryId] = o.primary or "M4A1",
			[LA.PrimaryAmmo] = o.ammo or 30,
			[LA.PrimaryReserve] = o.reserve or 240,
			[LA.SecondaryId] = o.secondary or "M1911A1",
			[LA.SecondaryAmmo] = 7,
			[LA.MeleeId] = o.melee or "Knife",
			[LA.ThrowableId] = o.throwable or "",
			[LA.HealthItemId] = o.health or "",
			[LA.PillItemId] = o.pills or "",
			[LA.ActiveSlot] = o.slot or "Primary",
			[LA.IsReloading] = false,
		}
	do
		me:SetAttribute(name, value)
	end
	survivor(me, 1, o.hurt or 82)
	Workspace:SetAttribute(GA.AliveSurvivors, (o.mates or 3) + 1)
	Workspace:SetAttribute(GA.InfectedAlive, o.infected or 14)
	Workspace:SetAttribute(GA.WaveIndex, o.wave or 3)
	Workspace:SetAttribute(GA.WavePhase, o.phase or "Active")
	Workspace:SetAttribute(GA.WaveEndsAt, now + (o.seconds or 48))
	Workspace:SetAttribute(GA.RoundEndsAt, now + (o.left or 640))
	Workspace:SetAttribute(GA.RoundState, "InProgress")
	hear("RoundStateChanged", { state = "InProgress", payload = {} })
	run(o.settle or 3)
end

--[[ The map vote, as MapVoteService opens it. Returns the maps' ids in the order of the cards. ]]
function kit.votes(seconds: number?)
	local Maps = require(moduleAt("shared/Config/MapConfig"))
	local ids, cards = Maps.ids(), {}
	for _, id in ids do
		local map = Maps.get(id)
		table.insert(cards, { id = id, displayName = map.displayName, blurb = map.blurb, image = map.image })
	end
	local ends = Workspace:GetServerTimeNow() + (seconds or 20)
	hear("MapVoteStarted", { options = cards, endsAt = ends })
	hear("MapVoteUpdated", { tally = {}, voters = 1, endsAt = ends })
	return ids
end

kit.Attributes = Attributes

return kit
