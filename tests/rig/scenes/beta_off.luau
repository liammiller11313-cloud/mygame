--[[
	beta_off — the menu without a word about Beta: BetaConfig.LastCall switched off, or, with beta=1, Beta out. Run with
	boot=0, because the menu asks once, as it is built.
]]

local Config = require(moduleAt("shared/Config/BetaConfig"))
if CFG.extra.beta then
	Config.Out = true
else
	Config.LastCall = false
end
Config.At = workspace:GetServerTimeNow() + 3 * 86400
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
local Menu = menu({ rounds = 40, extra = { badges = { AlphaSurvivor = true } } })
run(2)
local screen = gui("FL_MainMenu")
expect(screen:FindFirstChild("LastCall", true) == nil, "there is no strip")
expect(screen:FindFirstChild("LastCallRest", true) == nil, "nor the rest of one")
local kicker = screen:FindFirstChild("Kicker", true)
expect(kicker.Visible or DEVICE.h < 500, "the credit is there")
for _, entry in words(screen) do
	expect(not string.find(entry.object.Text, "ALPHA SURVIVOR"), "nobody is told about the badge")
end
expect(Menu:page() == "Root", "and the menu stands")
SHOT("menu")
Menu:showModes()
run(0.5)
Menu:showRoot()
run(0.5)
Menu:close()
Menu:open()
run(4)
expect(Menu:page() == "Root", "and opens again")

local version = screen:FindFirstChild("Version", true)
expect(
	version.Text == (if CFG.extra.beta then Config.Version else "0.9 ALPHA"),
	"the corner says %s",
	version.Text
)

-- ── the badge and the card in INVENTORY ─────────────────────────────────────

local Inventory = Registry.find("InventoryController")
local function pages(has: boolean, tag: string)
	local badges = { FirstNight = true, AlphaSurvivor = if has then true else nil }
	-- What the server says of the card is the server's (LookConfig.isEarned, by the badge once Beta is out).
	local cards = { CardAlpha = if has or not Config.Out then true else nil }
	who({ extra = { badges = badges, looks = { owned = cards, worn = {} } } })
	run(6)
	for _, each in { { "Badges", "ALPHA SURVIVOR" }, { "Cards", "ALPHA" } } do
		Inventory:open(each[1])
		run(2)
		local there = false
		for _, entry in gui("FL_Inventory"):GetDescendants() do
			there = there or (entry:IsA("TextLabel") and entry.Text == each[2])
		end
		local expected = if each[1] == "Badges" then has or not Config.Out else cards.CardAlpha == true
		expect(there == expected, "%s: %s on the page %s: %s", tag, each[2], each[1], tostring(there))
		SHOT(tag .. "_" .. each[1])
		Inventory:close()
		run(1.5)
	end
end
pages(true, "with")
pages(false, "without")
