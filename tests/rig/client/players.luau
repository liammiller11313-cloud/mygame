--[[
	players — Players and Player, as far as a client asks them: who is here, whose body that is, and the calls to
	Roblox's servers for faces and avatars, which take time and can fail (avatar=fail).
]]

return function(E)
	local T, A, I = E.T, E.A, E.I
	local task = E.S.task

	A.define("Players", {
		GetPlayers = function(self)
			local out = {}
			for _, each in self._k do
				if each._c.name == "Player" then
					table.insert(out, each)
				end
			end
			return out
		end,
		GetPlayerByUserId = function(self, id: number)
			for _, each in self._k do
				if each._c.name == "Player" and each._p.UserId == id then
					return each
				end
			end
			return nil
		end,
		GetPlayerFromCharacter = function(self, body)
			for _, each in self._k do
				if each._c.name == "Player" and body ~= nil and each._p.Character == body then
					return each
				end
			end
			return nil
		end,
		GetNameFromUserIdAsync = function(_, id: number)
			task.wait(0.1)
			return "User" .. id
		end,
		GetUserThumbnailAsync = function(_, id: number, kind, size)
			task.wait(0.1)
			return string.format(
				"rbxthumb://type=%s&id=%d&w=%s",
				kind.Name,
				id,
				string.match(size.Name, "%d+")
			),
				true
		end,
		GetHumanoidDescriptionFromUserId = function()
			task.wait(0.2)
			if E.options.avatar == "fail" then
				error("HTTP 429 (Too many requests)", 2)
			end
			return I.make("HumanoidDescription")
		end,
		GetHumanoidDescriptionFromUserIdAsync = function()
			task.wait(0.2)
			if E.options.avatar == "fail" then
				error("HTTP 429 (Too many requests)", 2)
			end
			return I.make("HumanoidDescription")
		end,
		CreateHumanoidModelFromDescription = function(_, _description, _rig)
			task.wait(0.2)
			return E.body("Character", T.Vector3.zero)
		end,
		CreateHumanoidModelFromDescriptionAsync = function(_, _description, _rig)
			task.wait(0.2)
			return E.body("Character", T.Vector3.zero)
		end,
	})
	A.define("Player", {
		GetNetworkPing = function()
			return 0.05
		end,
		HasAppearanceLoaded = function(self)
			return self._p.Character ~= nil
		end,
		IsFriendsWith = function()
			return false
		end,
		IsFriendsWithAsync = function()
			task.wait(0.05)
			return false
		end,
		GetJoinData = function()
			return { TeleportData = E.teleportData }
		end,
		DistanceFromCharacter = function(self, at)
			local body = self._p.Character
			local root = body and I.findChild(body, "HumanoidRootPart")
			return if root then (root._p.CFrame.Position - at).Magnitude else 0
		end,
	})
end
