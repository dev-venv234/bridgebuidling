-- ChatNotes: the server can put a colored system line in YOUR chat window,
-- like "[SABOTAGE] Sam used Bomb on Alex's bridge!" (see Remotes.ChatNote).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ChatNote")

-- Chat lines can use colors (rich text), so <, > and & in names must be made safe first
local function safe(text)
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- VIP pass: a gold [VIP] tag in front of the name. (This callback only works on the client.)
TextChatService.OnIncomingMessage = function(message)
	local source = message.TextSource
	local sender = source and Players:GetPlayerByUserId(source.UserId)
	if not (sender and sender:GetAttribute("Owns_VIP")) then return nil end
	local properties = Instance.new("TextChatMessageProperties")
	properties.PrefixText = '<font color="#FFD75A">[VIP]</font> ' .. message.PrefixText
	return properties
end

remote.OnClientEvent:Connect(function(text, color)
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = channels and channels:FindFirstChild("RBXGeneral")
	if not general then return end
	local hex = (color or Color3.new(1, 1, 1)):ToHex()
	general:DisplaySystemMessage(('<font color="#%s">%s</font>'):format(hex, safe(text)))
end)
