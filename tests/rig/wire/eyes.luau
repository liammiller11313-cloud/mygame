--[[
	eyes — Roblox's own camera, which this engine leaves at rest: at the player's eyes, written anew every frame as Roblox
	does it. Without it whatever the game adds to the camera and takes off again (a kick, a shake) adds up over minutes.
]]

return function()
	game:GetService("RunService"):BindToRenderStep("WireEyes", Enum.RenderPriority.Camera.Value, function()
		local camera = workspace.CurrentCamera
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		if root and camera.CameraType ~= Enum.CameraType.Scriptable then
			local at = root.Position + Vector3.new(0, 1.5, 0)
			camera.CFrame = CFrame.lookAt(at, at + root.CFrame.LookVector)
		end
	end)
end
