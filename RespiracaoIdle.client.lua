-- ===== BREATHING (idle animation while holding the weapon) =====
-- When the character is STANDING STILL holding the weapon, the chest rises and falls slowly,
-- the shoulders follow (the weapon sways slightly) and the head compensates to stay steady.
-- Each client computes this for ALL characters on its own screen, so everyone sees everyone breathing.
-- While walking the breathing fades out smoothly; when stopping it fades back in.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local PERIODO = 3.4 -- seconds per breath (inhale + exhale)
local TRONCO = math.rad(2.0) -- backward torso tilt while inhaling
local PEITO_SOBE = 0.05 -- how much the chest rises (studs)
local OMBRO_DIR = math.rad(2.3) -- weapon arm follows
local OMBRO_ESQ = math.rad(3.5) -- free arm opens slightly
local PESCOCO = math.rad(-1.4) -- head compensates (stays steadier)
local VEL_PARADO = 0.6 -- below this speed the character counts as standing still
local SUAVIDADE = 3 -- on/off fade speed

local pesos = {} -- character -> 0..1 (how much of the breathing is applied)

local function motor(char, parte, nome)
	local p = char:FindFirstChild(parte)
	return p and p:FindFirstChild(nome)
end

RunService.PreSimulation:Connect(function(dt)
	local t = os.clock()
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local raiz = char and char:FindFirstChild("HumanoidRootPart")
		if hum and raiz and hum.Health > 0 then
			local v = raiz.AssemblyLinearVelocity
			local parado = Vector3.new(v.X, 0, v.Z).Magnitude < VEL_PARADO
				and hum.FloorMaterial ~= Enum.Material.Air
				and char:FindFirstChildOfClass("Tool") ~= nil
			local peso = pesos[char] or 0
			local alvo = parado and 1 or 0
			peso = peso + (alvo - peso) * math.min(1, dt * SUAVIDADE)
			pesos[char] = peso

			if peso > 0.01 then
				-- each player breathes at a slightly different rhythm (not all synchronized)
				local fase = (plr.UserId % 97) / 97 * math.pi * 2
				-- 0 = exhaled, 1 = inhaled (smooth curve)
				local r = (1 - math.cos(t / PERIODO * math.pi * 2 + fase)) / 2
				local k = r * peso

				local cintura = motor(char, "UpperTorso", "Waist")
				local pescoco = motor(char, "Head", "Neck")
				local ombroD = motor(char, "RightUpperArm", "RightShoulder")
				local ombroE = motor(char, "LeftUpperArm", "LeftShoulder")
				if cintura then
					cintura.Transform = cintura.Transform * CFrame.new(0, PEITO_SOBE * k, 0) * CFrame.Angles(TRONCO * k, 0, 0)
				end
				if pescoco then pescoco.Transform = pescoco.Transform * CFrame.Angles(PESCOCO * k, 0, 0) end
				if ombroD then ombroD.Transform = ombroD.Transform * CFrame.Angles(OMBRO_DIR * k, 0, 0) end
				if ombroE then ombroE.Transform = ombroE.Transform * CFrame.Angles(0, 0, -OMBRO_ESQ * k) end
			end
		elseif char then
			pesos[char] = nil
		end
	end
	-- removes characters that no longer exist
	for char in pairs(pesos) do
		if not char.Parent then pesos[char] = nil end
	end
end)
