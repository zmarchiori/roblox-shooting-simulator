-- Relays a player's weapon recoil to all other players so everyone sees the shot animation.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local evento = Instance.new("RemoteEvent")
evento.Name = "RecuoArma"
evento.Parent = ReplicatedStorage

local INTERVALO_MINIMO = 0.15 -- protection: ignores senders that fire too fast (spam)
local ultimo = {}

evento.OnServerEvent:Connect(function(player)
	local agora = os.clock()
	if ultimo[player] and agora - ultimo[player] < INTERVALO_MINIMO then return end
	ultimo[player] = agora
	for _, outro in ipairs(Players:GetPlayers()) do
		if outro ~= player then
			evento:FireClient(outro, player)
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	ultimo[player] = nil
end)
