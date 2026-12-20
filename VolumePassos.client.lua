-- lowers the volume of the character's footstep sound
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VOLUME_PASSOS = 0.12
local jogador = Players.LocalPlayer
local function ajustar(character)
	local raiz = character:WaitForChild("HumanoidRootPart", 10)
	if not raiz then return end
	local som = raiz:WaitForChild("Running", 10)
	if not som then return end
	-- the default Roblox script may reset the volume, so it is reapplied
	local conexao
	conexao = RunService.Heartbeat:Connect(function()
		if not som.Parent then conexao:Disconnect() return end
		if som.Volume ~= VOLUME_PASSOS then som.Volume = VOLUME_PASSOS end
	end)
end
if jogador.Character then task.spawn(ajustar, jogador.Character) end
jogador.CharacterAdded:Connect(ajustar)
