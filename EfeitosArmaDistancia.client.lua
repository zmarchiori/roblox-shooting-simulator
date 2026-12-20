-- ===== WEAPON EFFECT OPTIMIZATION =====
-- Particles and lights from OTHER players' weapons that are far away are disabled on your screen
-- (such detail is not visible from a distance). They are re-enabled when the player gets close.
-- Your own weapon always stays enabled. Runs only twice per second, so the cost is negligible.
local Players = game:GetService("Players")

local DISTANCIA_MAX = 60 -- studs
local player = Players.LocalPlayer

local function ligarEfeitos(tool, ligado)
	if tool:GetAttribute("_efeitosLigados") == ligado then return end
	tool:SetAttribute("_efeitosLigados", ligado)
	for _, d in ipairs(tool:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Light") then
			d.Enabled = ligado
		end
	end
end

while true do
	task.wait(0.5)
	local meuChar = player.Character
	local minhaRaiz = meuChar and meuChar:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	local centro = (minhaRaiz and minhaRaiz.Position) or (cam and cam.CFrame.Position)
	if centro then
		for _, outro in ipairs(Players:GetPlayers()) do
			if outro ~= player and outro.Character then
				local tool = outro.Character:FindFirstChildOfClass("Tool")
				local raiz = outro.Character:FindFirstChild("HumanoidRootPart")
				if tool and raiz then
					ligarEfeitos(tool, (raiz.Position - centro).Magnitude <= DISTANCIA_MAX)
				end
			end
		end
	end
end
