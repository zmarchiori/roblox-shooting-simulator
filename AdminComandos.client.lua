-- Admin commands typed in chat. They only forward the request to the server, which verifies ownership.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local DONO_ID = 0 -- set your UserId here (same as in the server's DONOS table). 0 = commands disabled
local player = Players.LocalPlayer
if player.UserId ~= DONO_ID then return end

local evento = ReplicatedStorage:WaitForChild("AdminComando", 30)
if not evento then return end

local function avisar(msg)
	local ok = pcall(function()
		TextChatService.TextChannels.RBXGeneral:DisplaySystemMessage("[Admin] " .. msg)
	end)
	if not ok then print("[Admin] " .. msg) end
end
evento.OnClientEvent:Connect(avisar)

local function comando(nome, alias, usaArgumento)
	local c = Instance.new("TextChatCommand")
	c.Name = "Admin_" .. nome
	c.PrimaryAlias = alias
	c.Parent = TextChatService
	c.Triggered:Connect(function(_, texto)
		local arg = texto:match("^%S+%s+(.+)$")
		if usaArgumento and not arg then
			avisar("Use: " .. alias .. " <number>")
			return
		end
		evento:FireServer(nome, arg)
	end)
end

comando("level", "/level", true)
comando("rebirth", "/rebirth", true)
comando("power", "/power", true)
comando("xp", "/xp", true)
comando("unlockauto", "/unlockauto", false)
comando("op", "/op", false)
comando("reset", "/reset", false)

local ajuda = Instance.new("TextChatCommand")
ajuda.Name = "Admin_help"
ajuda.PrimaryAlias = "/admin"
ajuda.Parent = TextChatService
ajuda.Triggered:Connect(function()
	avisar("/level N  /rebirth N  /power N (accepts 1k, 2.5m, 3b)  /xp N  /unlockauto  /op on|off  /reset")
end)
