--!strict
--[[
	LeaveMatch — somebody walks out of the match, by their own hand or by the server's.

	LEAVE MATCH is one press and many services hear it: the body goes, the pay is settled, a pause ends, the row is
	written, the side in VERSUS is given up. They used to listen to the remote itself, so nobody but the player could
	ever make it happen. They listen to `left` now, which is the remote and one door more: `putOut`, for the server.

	What happens after either is the same thing, handler by handler and in the same order. There is no second way out of
	a round that could forget something the first one does. It is used by nobody but Security/MoveWatch, and by that only
	once it is allowed to act (Security/WatchRules).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Net.Remotes)

local LeaveMatch = {}

type Handler = { fn: (player: Player, ...any) -> (), on: boolean }
local handlers: { Handler } = {}

--[[ To be connected like any signal of the engine's (Trove.connect takes it), and disconnected like one. ]]
LeaveMatch.left = {
	Connect = function(_self: any, fn: (player: Player, ...any) -> ()): any
		local mine: Handler = { fn = fn, on = true }
		table.insert(handlers, mine)
		local remote = Remotes.Event.LeaveMatch.OnServerEvent:Connect(fn)
		return {
			Disconnect = function()
				mine.on = false
				local index = table.find(handlers, mine)
				if index then
					table.remove(handlers, index)
				end
				remote:Disconnect()
			end,
		}
	end,
} :: any

-- As if they had pressed it. Their own screen follows by itself: the menu opens when FL_LeftMatch comes.
function LeaveMatch.putOut(player: Player)
	for _, handler in table.clone(handlers) do
		if handler.on then
			task.spawn(handler.fn, player)
		end
	end
end

return LeaveMatch
