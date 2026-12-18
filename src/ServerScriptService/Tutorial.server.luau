-- Tutorial (server): when a player finishes or skips the tutorial, remember it.
-- SaveData saves the "TutorialDone" attribute so it only shows once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

ReplicatedStorage.Remotes.Tutorial.OnServerEvent:Connect(function(player, action)
	if action == "Done" then
		player:SetAttribute("TutorialDone", true)
	end
end)
