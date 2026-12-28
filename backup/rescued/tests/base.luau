-- base.luau: the client in the menu with somebody's things, and stand-ins for the parts of the others.
-- B = loadchunk(readfile(CFG.extra.t .. "/base.luau"), "=base")()    who=new|old|all   parts=none
local X = CFG.extra
X.scene = "none"
pcall(function() loadchunk(readfile(CFG.here .. "/s_panels.luau"), "=panels")() end)
local B = {}
local Economy = require(moduleAt("shared/Config/EconomyConfig"))
local Weapons = require(moduleAt("shared/Config/WeaponConfig"))
local Pass = require(moduleAt("shared/Config/PassConfig"))
local Look = require(moduleAt("shared/Config/LookConfig"))
local GC = require(moduleAt("shared/Config/GunsmithConfig"))
local Own = require(moduleAt("client/UI/Inventory/Own"))
B.Own, B.Pass, B.Look, B.Economy = Own, Pass, Look, Economy
local RS = game:GetService("ReplicatedStorage")
local assets = RS:FindFirstChild("Assets") or newInstance("Folder", "Assets", RS)
local folder = assets:FindFirstChild("Weapons") or newInstance("Folder", "Weapons", assets)
for id in Weapons.Definitions do
	if not folder:FindFirstChild(id) then
		local m = newInstance("Model", id, nil)
		P.part("Handle", V(0.3, 0.5, 0.4), V(0, -0.3, 0), m) P.part("Barrel", V(0.3, 0.5, 3), V(0, 0, 0), m)
		m.Parent = folder
	end
end
local rgb = Color3.fromRGB
local parts = X.parts ~= "none"
local real = X.real ~= nil
if parts and not real then
	-- everything drawn
	local COLORS = { ColorTvBlue = rgb(96, 164, 226), ColorMint = rgb(128, 214, 170), ColorLilac = rgb(178, 146, 224), ColorDawnPink = rgb(238, 150, 160), Color5 = rgb(230, 120, 70), Color6 = rgb(220, 200, 90), Color7 = rgb(120, 200, 90), Color8 = rgb(200, 90, 90),
		LightWarmBulb = rgb(255, 204, 128), LightIce = rgb(160, 214, 246), LightSwamp = rgb(140, 200, 90), LightViolet = rgb(166, 120, 236), LightRedRoom = rgb(236, 70, 54), LightSunrise = rgb(255, 160, 96) }
	local by, list = {}, {}
	for _, row in Look.List do
		local copy = table.clone(row)
		if row.kind ~= "Paint" and row.kind ~= "Charm" then copy.look = COLORS[row.id] or true end
		by[row.id] = copy table.insert(list, copy)
	end
	Look.List = list
	Look.get = function(id) return by[id] end
	-- name cards
	local SKIN = { CardStreetSign = { rgb(18, 112, 66), rgb(236, 240, 232) }, CardEvidenceTag = { rgb(204, 172, 112), rgb(40, 30, 20) }, CardLicensePlate = { rgb(196, 214, 230), rgb(32, 52, 98) }, CardWarningTape = { rgb(28, 26, 22), rgb(240, 176, 40) }, CardMovieTicket = { rgb(206, 84, 66), rgb(250, 238, 214) }, CardNeon = { rgb(24, 20, 24), rgb(255, 92, 72) }, CardNewMorning = { rgb(66, 48, 110), rgb(255, 232, 196) }, CardAlpha = { rgb(26, 26, 26), rgb(232, 226, 212) } }
	local Fake = {}
	function Fake.new(parent, width)
		local r = newInstance("Frame", "NameCard", parent) r.Size = UDim2.fromOffset(width, width / 4) r.BorderSizePixel = 0
		local c = newInstance("UICorner", "C", r) c.CornerRadius = UDim.new(0, 6)
		local function text(name, x, w, size, al) local l = newInstance("TextLabel", name, r) l.BackgroundTransparency = 1 l.Position = UDim2.fromScale(x, 0) l.Size = UDim2.fromScale(w, 1) l.Font = Enum.Font.Oswald l.TextSize = size l.TextXAlignment = al return l end
		local n, l = text("N", 0.05, 0.7, width * 0.11, Enum.TextXAlignment.Left), text("L", 0.7, 0.25, width * 0.06, Enum.TextXAlignment.Right)
		return { root = r, show = function(_, i) B.shown = i local s = SKIN[i.card or ""] or { rgb(70, 74, 76), rgb(240, 236, 226) } r.BackgroundColor3 = s[1] n.TextColor3 = i.color or s[2] l.TextColor3 = s[2] n.Text = i.name l.Text = "LEVEL " .. i.level end, destroy = function() r:Destroy() end }
	end
	function Fake.of(p) local id = p:GetAttribute("FL_WornCard") return { name = X.name or "NIGHTOWL_77", level = B.level, card = if id ~= "" then id else nil } end
	Own.nameCard = function() return Fake end
	local names = { FirstNight = { "FIRST NIGHT", "Stay until the end of a round of Campaign, Classic or Versus, win or lose." }, FirstLight = { "FIRST LIGHT", "Win a round." }, EscapedZombieville = { "ESCAPED ZOMBIEVILLE", "Escape Zombieville in Campaign." }, EscapedClinton = { "ESCAPED CLINTON", "Escape Clinton in Campaign." }, EscapedCrossroads = { "ESCAPED CROSSROADS", "Escape Crossroads in Campaign." }, EscapedBackrooms = { "ESCAPED THE BACKROOMS", "Escape the Backrooms in Campaign." }, AlphaSurvivor = { "ALPHA SURVIVOR", "Play before Beta." }, LightsOn = { "LIGHTS ON", "Turn a tower's light on." }, LootRoom = { "LOOT ROOM", "Open a loot room in Classic." }, FoundWally = { "FOUND WALLY", "Pick up Wally, or let him get you up when you play alone." }, Lifeline = { "LIFELINE", "Get 25 teammates back up." }, CloseWork = { "CLOSE WORK", "500 kills with a blade or a club." }, BigGame = { "BIG GAME", "Bring down 10 bosses." }, MyOwnGun = { "MY OWN GUN", "Name a gun, paint it and hang a charm on it." }, SevenNights = { "SEVEN NIGHTS", "Finish a week's three orders." }, LastOneStanding = { "LAST ONE STANDING", "Win EVERY MAN FOR THEMSELVES." }, AllAlone = { "ALL ALONE", "Win a round alone." }, SurvivedHard = { "SURVIVED HARD", "Win on HARD and be alive at the end." }, SurvivedDevil = { "SURVIVED DEVIL", "Win on DEVIL and be alive at the end." }, WholeStreet = { "THE WHOLE STREET", "Light all 30 lamps." } }
	local Badge = { Enabled = true, Order = { "FirstNight", "FirstLight", "EscapedZombieville", "EscapedClinton", "EscapedCrossroads", "EscapedBackrooms", "AlphaSurvivor", "LightsOn", "LootRoom", "FoundWally", "Lifeline", "CloseWork", "BigGame", "MyOwnGun", "SevenNights", "LastOneStanding", "AllAlone", "SurvivedHard", "SurvivedDevil", "WholeStreet" } }
	function Badge.get(id) return { id = id, name = names[id][1], how = names[id][2], badgeId = 0, picture = "Badge" .. id } end
	Own.badgeConfig = function() return Badge end
	B.Badge = Badge
end
if X.pics then Own.picture = function(name) if string.sub(name, 1, 5) == "Badge" and name ~= "BadgeEscapedZombieville" and name ~= "BadgeBigGame" and not string.find(name, "Alone") and not string.find(name, "Survived") and not string.find(name, "Last") then return "pic:" .. name end end end
B.level = 24
B.dollars, B.scrip = 12400, 385
B.owned = { UMP45 = true, M1911A1 = true, Knife = true }
B.looks, B.badges, B.history, B.lifetime = {}, {}, {}, {}
B.smith = { owned = {}, guns = {} }
B.worn = {}
B.tier = 0
if X.who == "new" then B.level, B.dollars, B.scrip = 1, 0, 0
else
	for _, id in { "M4A1", "AKM", "Shotgun", "PPSh41", "M9", "Glock18", "Machete", "BaseballBat" } do if Weapons.get(id) then B.owned[id] = true end end
	for _, id in Pass.Passes[1].grantsWeapons do B.owned[id] = true end
	B.looks = { CardStreetSign = true, CardEvidenceTag = true, CardLicensePlate = true, LightIce = true, LightWarmBulb = true, SprayWally = true, NameNightOwl = true, ColorTvBlue = true, CardAlpha = true }
	B.worn = { Card = "CardStreetSign", Light = "LightIce", Name = "", Color = "", Spray = "SprayWally", Badges = "FirstNight,LightsOn" }
	for _, id in { "FirstNight", "FirstLight", "EscapedZombieville", "AlphaSurvivor", "LightsOn", "FoundWally", "LootRoom" } do B.badges[id] = true end
	B.smith = { owned = { Tiger = true, Moss = true, Night = true, Dice = true, Duck = true }, guns = { M4A1 = { xp = GC.xpFor(11) + 50, paint = "Tiger", charm = "Duck", name = "OLD FAITHFUL" }, Shotgun = { xp = GC.xpFor(5) + 20, paint = "Moss" }, AKM = { xp = GC.xpFor(3) } } }
	B.tier = 7
	local t = os.time()
	B.history = {
		{ mode = "Classic", map = "Zombieville", difficulty = "Medium", wave = 12, won = false, kills = 214, revives = 3, when = t - 600 },
		{ mode = "Campaign", map = "Clinton", difficulty = "Hard", wave = 0, won = true, kills = 163, revives = 1, when = t - 5000 },
		{ mode = "Classic", map = "Backrooms", difficulty = "Easy", wave = 15, won = true, kills = 402, revives = 0, when = t - 9000 },
		{ mode = "EveryMan", map = "Crossroads", wave = 0, won = false, kills = 31, revives = 0, when = t - 90000 },
		{ mode = "Versus", map = "Zombieville", wave = 4, won = true, kills = 55, revives = 6, when = t - 200000 },
		{ mode = "Classic", map = "Zombieville", difficulty = "Devil", wave = 6, won = false, kills = 88, revives = 1, when = t - 300000 },
		{ mode = "Classic", map = "Clinton", difficulty = "Medium", wave = 9, won = false, kills = 120, revives = 0, when = t - 400000 },
		{ mode = "Campaign", map = "Backrooms", difficulty = "Easy", wave = 0, won = true, kills = 96, revives = 2, when = t - 500000 },
	}
	B.lifetime = { kills = 14210, rounds = 61, victories = 14, specialKills = 318, bossKills = 12, headshots = 3120, revives = 44, bestWave = 15, escZombieville = 1, escClinton = 1, rifleKills = 6100, pistolKills = 640, smgKills = 2210, shotgunKills = 900, meleeKills = 310, bestRound = 3146, bestRevives = 6, fastestEscape = 1300, weeklies = 1 }
end
if X.who == "all" then for id in Weapons.Definitions do B.owned[id] = true end for _, l in Look.List do B.looks[l.id] = true end for _, id in GC.PaintOrder do B.smith.owned[id] = true end for _, id in GC.CharmOrder do B.smith.owned[id] = true end end
local PC, PR = Registry.find("ProfileController"), Registry.find("ProgressionController")
if parts then
	if not real then PC.getLooks = function() return { owned = B.looks, worn = B.worn, gifts = {}, fresh = B.fresh or {} } end end
	PC.getBadges = function() return B.badges end
	PR.getHistory = function() return B.history end
end
B.kits = B.kits or { { Primary = if X.who == "new" then "UMP45" else "M4A1", Secondary = "M1911A1", Melee = "Knife" }, { Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" }, { Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" } }
function B.wear() for kind, id in B.worn do me:SetAttribute("FL_Worn" .. kind, id) end end
function B.sync()
	me:SetAttribute(PA.Dollars, B.dollars) me:SetAttribute(PA.Scrip, B.scrip)
	hear("ProfileSynced", { dollars = B.dollars, owned = (function() local all = table.clone(B.owned) if real then for id in B.looks do all[id] = true end end return all end)(), loadouts = B.kits, active = 1, abilities = {}, abilitySlots = {}, goal = "", degraded = false, smith = (function() if not real then return B.smith end local c = table.clone(B.smith) c.owned = table.clone(c.owned) for id in B.looks do c.owned[id] = true end return c end)(), looks = { owned = B.looks, worn = B.worn, gifts = {}, fresh = B.fresh or {} } })
	hear("ProgressionSynced", { xp = 48210, level = B.level, into = 900, cost = 1750, scrip = B.scrip, passTier = B.tier, degraded = false, quests = {}, weekly = {}, login = { day = 3, streak = 3, pending = false, claimed = true, dollars = 300, scrip = 15 }, day = 20000, week = 2850, lifetime = B.lifetime })
end
function B.pass(owns, known) hear("PassesSynced", { BrickbattlersPack = { owns = owns, known = known ~= false } }) end
B.log = {}
P.onSend = function(name, ...) table.insert(B.log, { name, ... })
	local a = { ... }
	if name == "SetLoadout" then B.kits[a[1].index] = a[1].slots B.sync() end
	-- (the two remotes of the others are not in this tree: see `send`)
end
-- the remotes of the others
local Remotes = require(moduleAt("shared/Net/Remotes"))
if parts then
	Remotes.Event.WearLook = { FireServer = function(_, kind, id) table.insert(B.log, { "WearLook", kind, id }) B.worn[kind] = id B.wear() end }
	Remotes.Event.BuyLook = { FireServer = function(_, id) table.insert(B.log, { "BuyLook", id })
		if B.refuse then hear("PurchaseResult", { itemId = id, ok = false, reason = B.refuse }) return end
		if B.silent then return end
		B.looks[id] = true B.scrip -= Look.get(id).price B.sync() end }
end
if X.pretty then me._props.DisplayName = "NIGHTOWL_77" me:SetAttribute(PA.Callsign, "") me:SetAttribute(PA.Level, 24) for _, id in Pass.Passes[1].grantsWeapons do folder:FindFirstChild(id):Destroy() end end
B.pass(X.who ~= "new", X.case ~= "before") B.wear() B.sync() run(0.5)
run(0.1) if playerGui:FindFirstChild("FL_InventoryNote") then run(6.5) end for _, pg in { "Weapons", "Cosmetics", "Cards", "Badges" } do Own.seen(pg) end
B.inv = Registry.find("InventoryController")
function B.gui() return playerGui:FindFirstChild("FL_Inventory") end
function B.find(name, under) return (under or B.gui()):FindFirstChild(name, true) end
function B.page(id) return B.find("Page"):FindFirstChild(id) end
function B.press(b) tap(b) run(0.25) end
B.fails, B.checks = 0, 0
function B.expect(ok, text, ...) B.checks += 1 if select("#", ...) > 0 then text = string.format(text, ...) end if not ok then B.fails += 1 print("FAIL  " .. text) elseif X.all then print("ok    " .. text) end return ok end
function B.done() for _, e in ERRORS do print("ERR", string.sub(e, 1, 700)) end print(string.format("CHECKS %d FAILS %d errors %d", B.checks, B.fails, #ERRORS)) end
return B
