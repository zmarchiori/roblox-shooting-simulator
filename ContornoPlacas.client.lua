-- Keeps the black outline proportional to the sign size on screen: it does not thicken as the camera moves away
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local PX_REFERENCIA = 32 -- pixels per stud at the distance where the "Base" thickness was chosen
local ALTURA_ESTUDE = 1
local function pxPorStud(pos)
	local cam = workspace.CurrentCamera
	if not cam then return PX_REFERENCIA end
	local dist = (cam.CFrame.Position - pos).Magnitude
	if dist < 1 then dist = 1 end
	return cam.ViewportSize.Y / (2 * dist * math.tan(math.rad(cam.FieldOfView) / 2))
end
RunService.RenderStepped:Connect(function()
	for _, placa in ipairs(CollectionService:GetTagged("PlacaEscala")) do
		local fator = pxPorStud(placa.Position) / PX_REFERENCIA
		for _, d in ipairs(placa:GetDescendants()) do
			if d:IsA("UIStroke") then
				local base = d:GetAttribute("Base")
				if base then d.Thickness = math.max(0.5, base * fator) end
			end
		end
	end
end)
