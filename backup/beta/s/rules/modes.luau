guns()
local Menu = menu()
local spot = Menu:spot("Play")
print("spot", spot and spot[1])
for _, each in buttons(playerGui.FL_MainMenu) do
	if each.object.Name == "Play" or string.find(each.object.Name, "Play") then
		tap(each.object)
		break
	end
end
run(4)
print("page", Menu:page())
SHOT("modes")
