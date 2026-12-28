--[[
	boot — the client starts: every controller of the list in init.client.lua is loaded, its init and its start ran,
	and nothing complains in the first twenty seconds, loading screen and main menu included.
]]

local source = readfile(CFG.tree .. "/src/client/init.client.lua")
local list = string.match(source, "local CONTROLLERS = (%b{})")
local wanted = 0
for line in string.gmatch(string.gsub(string.gsub(list, "%-%-%[%[.-%]%]", ""), "%-%-[^\n]*", ""), "[^\n]+") do
	if string.find(line, '"[%w_/]+"') then
		wanted += 1
	end
end
local loaded, total, initOk, initBad, startOk, startBad = string.match(
	E.banner or "",
	"(%d+)/(%d+) controllers loaded.-init (%d+) ok / (%d+) failed, start (%d+) ok / (%d+) failed"
)
expect(loaded ~= nil, "the banner says how many were loaded: %s", tostring(E.banner))
expect(tonumber(total) == wanted, "the banner's list has %s, the source has %d", tostring(total), wanted)
expect(loaded == total, "%s of %s controllers were loaded", tostring(loaded), tostring(total))
expect(
	initBad == "0" and startBad == "0",
	"init failed %s times, start %s times",
	tostring(initBad),
	tostring(startBad)
)
print(string.format("client up: %s/%s controllers, init %s, start %s", loaded, total, initOk, startOk))

for _, name in { "RequestProfile", "RequestProgression", "RequestSettings", "RequestInitialState" } do
	local asked = 0
	for _, each in sent do
		if each.name == name then
			asked += 1
		end
	end
	expect(asked == 1, "%s was sent %d times", name, asked)
end

run(1)
SHOT("loading")
menu()
SHOT("menu")
run(8)
expect(Registry.find("MainMenuController"):isOpen(), "the menu is still open")
