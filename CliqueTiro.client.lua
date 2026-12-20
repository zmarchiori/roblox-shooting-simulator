local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local player = Players.LocalPlayer
local tiroEvent = ReplicatedStorage:WaitForChild("TiroAcertou")
local pontoEvent = ReplicatedStorage:WaitForChild("PontoGanho")
local Numeros = require(ReplicatedStorage:WaitForChild("Numeros"))

-- notifies the HUD that an attack happened (the Attack button plays its press + reload animation)
local animarAtaque = ReplicatedStorage:FindFirstChild("AnimarAtaque") or Instance.new("BindableEvent")
animarAtaque.Name = "AnimarAtaque"
animarAtaque.Parent = ReplicatedStorage

local COOLDOWN = 0.125 -- minimum time between clicks (seconds): each click grants power and shows the +NUMBER
local COOLDOWN_EFEITO = 0.3 -- minimum time between muzzle flash/shot sound (fewer shots than numbers, to avoid a machine-gun feel)
local ultimoEfeito = 0
local ICONE = "💪" -- fallback emoji, used when no image is available
local ICONE_IMAGEM_ID = "112562104921465" -- asset id of the strength icon

-- Hides the backpack bar: the weapon spawns already equipped
task.spawn(function()
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end)
		if ok then break end
		task.wait(0.5)
	end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "NumerosFlutuantes"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local pendentes = {} -- shot id -> screen position of the click
local idTiro = 0
local ultimoDisparo = 0

local function obterPersonagemEPonta()
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("PontaCano")
	return character, muzzle
end


-- ===== SHOT SOUND =====
-- shot = sons[5] (Gun Shot); number popup = sons[1]
local SONS = {
	[1] = { nome = "Number: Pop Sound Effect", id = "140323850218372" },
	[5] = { nome = "Shot: Gun Shot", id = "1905367471" },
}
local VOLUME_TIRO = 0.06

local sonsBase = {}
for i, s in pairs(SONS) do
	local so = Instance.new("Sound")
	so.Name = "SomTiro" .. i
	so.SoundId = "rbxassetid://" .. s.id
	so.Volume = VOLUME_TIRO
	so.Parent = SoundService
	sonsBase[i] = so
end
local somAtual = 5
local somPonto = 1
task.spawn(function()
	pcall(function() ContentProvider:PreloadAsync(sonsBase) end)
end)

local VOL_TIRO_POP = 0.013
local VOL_TIRO_GRAVE = 0.3
local VOL_NUMERO = 0.045

local function tocarSomTiro()
	-- two layers: a low "thump" (body) + a "pop" (attack)
	local pop = sonsBase[somAtual]:Clone()
	-- each shot uses a different pitch (low, medium, high) + a small random variation
	local TONS = { 1.0, 1.1, 1.2, 1.3, 1.4, 1.5 }
	local tom = TONS[math.random(1, #TONS)]
	pop.PlaybackSpeed = tom * (1 + (math.random() - 0.5) * 0.08)
	pop.Volume = VOL_TIRO_POP * (0.85 + math.random() * 0.3)
	pop.Parent = SoundService
	pop:Play()
	Debris:AddItem(pop, 3)

end

local function tocarSomPonto()
	local som = sonsBase[somPonto]:Clone()
	som.Volume = VOL_NUMERO
	som.PlaybackSpeed = 1.45 + (math.random() - 0.5) * 0.1
	local eqn = Instance.new("EqualizerSoundEffect")
	eqn.LowGain = -18
	eqn.MidGain = -2
	eqn.HighGain = 2
	eqn.Parent = som
	som.Parent = SoundService
	som:Play()
	Debris:AddItem(som, 3)
end


-- ===== ARM RECOIL (weapon kick on every shot) =====
-- The arm kicks up quickly and returns smoothly. Procedural, applied on top of the normal pose.
-- The server relays the event to other players, so everyone sees everyone's recoil.
local RunService = game:GetService("RunService")
local recuoEvent = ReplicatedStorage:WaitForChild("RecuoArma")
local RECUO_SUBIDA = 0.05 -- kick duration (s)
local RECUO_VOLTA = 0.2 -- return duration (s)
local RECUO_OMBRO = math.rad(8) -- how much the shoulder lifts
local RECUO_COTOVELO = math.rad(5) -- how much the elbow bends
local recuos = {} -- character -> time the recoil started

-- ===== REST POSE =====
-- After a while without shooting, the character lowers the arm (weapon pointing forward and down).
-- On firing, the arm returns quickly. Works for all players (uses the same relay as the recoil).
local DESCANSO_APOS = 7 -- seconds without shooting before the arm lowers
local DESCANSO_OMBRO = math.rad(-88) -- how far the arm drops (75 = weapon diagonal, 88 = arm hanging)
local DESCANSO_COTOVELO = math.rad(8) -- how much the elbow bends
local VEL_ABAIXAR = 3.5 -- lowering speed (slow, relaxed)
local VEL_LEVANTAR = 30 -- raising speed (fast, ready to shoot)
local POSTURA_GIRO = math.rad(45) -- how far the body turns diagonally while aiming (0 = facing forward)
local ultimoTiro = {} -- character -> time of the last shot
local pesoDescanso = {} -- character -> 0 (aiming) .. 1 (resting)
local function forcaRecuo(inicio)
	local t = os.clock() - inicio
	if t < 0 or t > RECUO_SUBIDA + RECUO_VOLTA then return 0 end
	if t < RECUO_SUBIDA then
		return t / RECUO_SUBIDA
	end
	local u = (t - RECUO_SUBIDA) / RECUO_VOLTA
	return (1 - u) * (1 - u)
end
RunService.PreSimulation:Connect(function(dt)
	-- rest pose (lowered arm) for every character holding a weapon
	local agora = os.clock()
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char and char:FindFirstChildOfClass("Tool") then
			local alvo = (agora - (ultimoTiro[char] or -100)) > DESCANSO_APOS and 1 or 0
			local peso = pesoDescanso[char] or 1
			local vel = alvo > peso and VEL_ABAIXAR or VEL_LEVANTAR
			peso = peso + (alvo - peso) * math.min(1, dt * vel)
			pesoDescanso[char] = peso
			-- shooter stance: body turned diagonally (opens to the right), arm still aims straight
			do
				local kMira = 1 - peso * peso * (3 - 2 * peso)
				if kMira > 0.005 then
					local giro = POSTURA_GIRO * kMira
					local torsoInf = char:FindFirstChild("LowerTorso")
					local raizJunta = torsoInf and torsoInf:FindFirstChild("Root")
					local ombroP = char:FindFirstChild("RightUpperArm") and char.RightUpperArm:FindFirstChild("RightShoulder")
					local cabeca = char:FindFirstChild("Head")
					local pescoco = cabeca and cabeca:FindFirstChild("Neck")
					if raizJunta then raizJunta.Transform = CFrame.Angles(0, giro, 0) * raizJunta.Transform end
					if ombroP then ombroP.Transform = CFrame.Angles(0, -giro, 0) * ombroP.Transform end
					if pescoco then pescoco.Transform = CFrame.Angles(0, -giro * 0.8, 0) * pescoco.Transform end
				end
			end
			if peso > 0.005 then
				-- smooth curve (eases in and out)
				local k = peso * peso * (3 - 2 * peso)
				local bracoSup = char:FindFirstChild("RightUpperArm")
				local bracoInf = char:FindFirstChild("RightLowerArm")
				local ombro = bracoSup and bracoSup:FindFirstChild("RightShoulder")
				local cotovelo = bracoInf and bracoInf:FindFirstChild("RightElbow")
				if ombro then ombro.Transform = ombro.Transform * CFrame.Angles(DESCANSO_OMBRO * k, 0, 0) end
				if cotovelo then cotovelo.Transform = cotovelo.Transform * CFrame.Angles(DESCANSO_COTOVELO * k, 0, 0) end
			end
		end
	end
	for char in pairs(pesoDescanso) do
		if not char.Parent then pesoDescanso[char] = nil; ultimoTiro[char] = nil end
	end

	for char, inicio in pairs(recuos) do
		local k = forcaRecuo(inicio)
		if k <= 0 or not char.Parent then
			recuos[char] = nil
		elseif char:FindFirstChildOfClass("Tool") then
			local bracoSup = char:FindFirstChild("RightUpperArm")
			local bracoInf = char:FindFirstChild("RightLowerArm")
			local ombro = bracoSup and bracoSup:FindFirstChild("RightShoulder")
			local cotovelo = bracoInf and bracoInf:FindFirstChild("RightElbow")
			if ombro then ombro.Transform = ombro.Transform * CFrame.Angles(RECUO_OMBRO * k, 0, 0) end
			if cotovelo then cotovelo.Transform = cotovelo.Transform * CFrame.Angles(RECUO_COTOVELO * k, 0, 0) end
		end
	end
end)

-- recoil of ANOTHER player (relayed by the server)
recuoEvent.OnClientEvent:Connect(function(outro)
	if typeof(outro) == "Instance" and outro:IsA("Player") and outro.Character then
		recuos[outro.Character] = os.clock()
		ultimoTiro[outro.Character] = os.clock()
	end
end)

local function meuRecuo()
	if player.Character then
		recuos[player.Character] = os.clock()
		ultimoTiro[player.Character] = os.clock()
	end
	recuoEvent:FireServer()
end

-- ===== MUZZLE EFFECT =====
local function criarClarao(muzzle, direcao)
	-- only when the shot actually fires (muzzle flash): the Attack button presses and reloads
	animarAtaque:Fire()
	meuRecuo()
	local origem = muzzle.WorldPosition

	-- invisible part aimed along the shot direction, holding the effects
	local base = Instance.new("Part")
	base.Anchored = true
	base.CanCollide = false
	base.CanQuery = false
	base.CanTouch = false
	base.CastShadow = false
	base.Transparency = 1
	base.Size = Vector3.new(0.2, 0.2, 0.2)
	base.CFrame = CFrame.lookAt(origem, origem + direcao)
	base.Parent = workspace
	Debris:AddItem(base, 1.2)

	local function emissor(config, quantidade)
		local e = Instance.new("ParticleEmitter")
		e.Rate = 0
		e.EmissionDirection = Enum.NormalId.Front
		e.LightEmission = 1
		for k, v in pairs(config) do e[k] = v end
		e.Parent = base
		e:Emit(quantidade)
	end

	-- 1) flash star (very short)
	emissor({
		Color = ColorSequence.new(Color3.fromRGB(150, 215, 255), Color3.fromRGB(0, 120, 255)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(0.35, 3.2), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.15), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.07, 0.1),
		Speed = NumberRange.new(0, 0),
		Rotation = NumberRange.new(0, 360),
	}, 2)

	-- 2) fire streaks moving forward
	emissor({
		Color = ColorSequence.new(Color3.fromRGB(70, 180, 255), Color3.fromRGB(0, 80, 255)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.06, 0.12),
		Speed = NumberRange.new(40, 70),
		SpreadAngle = Vector2.new(14, 14),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
	}, 7)

	-- 3) sparks falling with gravity
	emissor({
		Color = ColorSequence.new(Color3.fromRGB(60, 170, 255), Color3.fromRGB(0, 70, 255)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.15, 0.35),
		Speed = NumberRange.new(18, 40),
		SpreadAngle = Vector2.new(30, 30),
		Acceleration = Vector3.new(0, -35, 0),
	}, 10)

	-- 4) light smoke
	emissor({
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(200, 230, 255)),
		LightEmission = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1.8) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.4, 0.7),
		Speed = NumberRange.new(3, 8),
		SpreadAngle = Vector2.new(22, 22),
		Acceleration = Vector3.new(0, 3, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-60, 60),
	}, 3)

	-- 5) light that flashes on and off quickly
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(30, 140, 255)
	luz.Brightness = 3
	luz.Range = 7
	luz.Parent = base
	TweenService:Create(luz, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
end

-- ===== IMPACT LIGHT (appears where the shot lands) =====
local function criarLuzAcerto(pos)
	local base = Instance.new("Part")
	base.Anchored = true
	base.CanCollide = false
	base.CanQuery = false
	base.CanTouch = false
	base.CastShadow = false
	base.Transparency = 1
	base.Size = Vector3.new(0.2, 0.2, 0.2)
	base.Position = pos
	base.Parent = workspace
	Debris:AddItem(base, 1)

	-- light that flashes on and off
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(30, 140, 255)
	luz.Brightness = 3
	luz.Range = 6
	luz.Parent = base
	TweenService:Create(luz, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()

	-- quick flash + sparks
	local function emissor(config, quantidade)
		local e = Instance.new("ParticleEmitter")
		e.Rate = 0
		e.LightEmission = 1
		for k, v in pairs(config) do e[k] = v end
		e.Parent = base
		e:Emit(quantidade)
	end
	emissor({
		Color = ColorSequence.new(Color3.fromRGB(140, 210, 255), Color3.fromRGB(0, 120, 255)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.12, 0.18),
		Speed = NumberRange.new(0, 0),
		Rotation = NumberRange.new(0, 360),
	}, 1)
	emissor({
		Color = ColorSequence.new(Color3.fromRGB(70, 180, 255), Color3.fromRGB(0, 80, 255)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.2, 0.4),
		Speed = NumberRange.new(10, 24),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -25, 0),
	}, 8)
end

-- screenPos is in the same space as InputObject.Position (already excluding the top bar)
local function atirar(posTela)
	if os.clock() - ultimoDisparo < COOLDOWN then return end

	local character, muzzle = obterPersonagemEPonta()
	local camera = workspace.CurrentCamera
	if not muzzle or not camera then return end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }

	-- Where the player is aiming on screen
	local raio = camera:ScreenPointToRay(posTela.X, posTela.Y)
	local mira = workspace:Raycast(raio.Origin, raio.Direction * 1000, params)
	local alvoPos = mira and mira.Position or (raio.Origin + raio.Direction * 1000)

	-- Visual shot leaving the weapon muzzle
	local origem = muzzle.WorldPosition
	local direcao = alvoPos - origem
	if direcao.Magnitude < 0.05 then return end
	ultimoDisparo = os.clock()

	if os.clock() - ultimoEfeito >= COOLDOWN_EFEITO then
		ultimoEfeito = os.clock()
		criarClarao(muzzle, direcao.Unit)
		tocarSomTiro()
	end

	idTiro += 1
	local meuId = idTiro
	pendentes[meuId] = posTela
	task.delay(3, function() pendentes[meuId] = nil end)
	tiroEvent:FireServer(alvoPos, meuId)
end

-- Each click (mouse) or tap anywhere on the screen = one shot.
-- Holding the button does NOT fire again: another click is required.
UserInputService.InputBegan:Connect(function(input, processadoPelaUI)
	if processadoPelaUI then return end
	local tipo = input.UserInputType
	if tipo == Enum.UserInputType.Touch then
		atirar(Vector2.new(input.Position.X, input.Position.Y))
	elseif tipo == Enum.UserInputType.MouseButton1 then
		atirar(UserInputService:GetMouseLocation() - GuiService:GetGuiInset())
	end
end)

-- On-screen attack button: fires forward (screen center)
task.spawn(function()
	ReplicatedStorage:WaitForChild("AtaqueBotao").Event:Connect(function()
		local cam = workspace.CurrentCamera
		local tela = cam and cam.ViewportSize or Vector2.new(1280, 720)
		atirar(Vector2.new(tela.X / 2, tela.Y / 2))
	end)
end)

-- Floating number across the screen (orange gradient + thick black outline + strength icon)
local function formatar(n)
	return "+" .. Numeros.abreviar(n)
end

local DURACAO_SUBIDA = 1.2 -- total rise time (seconds)
local DISTANCIA_SUBIDA = 100 -- rise distance (pixels)
local ATRASO_SUMIR = 0.35 -- starts fading after this delay
local TEMPO_SUMIR = 0.85 -- fades gradually over this time
local ESPACO_ICONE = 5 -- spacing between the number and the icon

local function criarTexto(texto, tamanho)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.Size = UDim2.fromOffset(0, 0)
	label.Font = Enum.Font.FredokaOne
	label.Text = texto
	label.TextSize = tamanho
	label.TextColor3 = Color3.new(1, 1, 1)
	return label
end

-- Strength icon with black outline (UIStroke applied directly to the emoji)
local function criarIcone(tamanho)
	local caixa = Instance.new("Frame")
	caixa.BackgroundTransparency = 1
	caixa.Size = UDim2.fromOffset(tamanho * 1.1, tamanho * 1.1)
	caixa.LayoutOrder = 2

	if ICONE_IMAGEM_ID ~= "" then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = "rbxassetid://" .. ICONE_IMAGEM_ID
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = caixa
		return caixa, { img }
	end

	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.5)
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Enum.Font.FredokaOne
	l.Text = ICONE
	l.TextSize = tamanho
	l.TextColor3 = Color3.fromRGB(255, 170, 50)

	local contorno = Instance.new("UIStroke")
	contorno.Thickness = math.max(3, tamanho * 0.08)
	contorno.Color = Color3.new(0, 0, 0)
	contorno.LineJoinMode = Enum.LineJoinMode.Round
	contorno.Parent = l

	l.Parent = caixa
	return caixa, { l }
end

pontoEvent.OnClientEvent:Connect(function(ganho, acertouAlvo, id)
	pendentes[id] = nil

	-- Random position anywhere on screen
	local camera = workspace.CurrentCamera
	local tela = camera and camera.ViewportSize or Vector2.new(1280, 720)
	-- central area only (never over the left/right menus or the bottom HUD)
	local x = math.random(math.floor(tela.X * 0.20), math.floor(tela.X * 0.80))
	local y = math.random(math.floor(tela.Y * 0.22), math.floor(tela.Y * 0.62))
	local tamanho = acertouAlvo and 48 or 40

	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.AutomaticSize = Enum.AutomaticSize.XY
	frame.Size = UDim2.fromOffset(0, 0)
	frame.Position = UDim2.fromOffset(x, y)

	local lista = Instance.new("UIListLayout")
	lista.FillDirection = Enum.FillDirection.Horizontal
	lista.VerticalAlignment = Enum.VerticalAlignment.Center
	lista.SortOrder = Enum.SortOrder.LayoutOrder
	lista.Padding = UDim.new(0, ESPACO_ICONE)
	lista.Parent = frame

	local escala = Instance.new("UIScale")
	escala.Scale = 0.5
	escala.Parent = frame

	local numero = criarTexto(formatar(ganho), tamanho)
	tocarSomPonto()
	numero.LayoutOrder = 1
	local contorno = Instance.new("UIStroke")
	contorno.Thickness = math.max(4, tamanho * 0.12)
	contorno.Color = Color3.fromRGB(0, 0, 0)
	contorno.LineJoinMode = Enum.LineJoinMode.Round
	contorno.Parent = numero
	local degrade = Instance.new("UIGradient")
	degrade.Rotation = 90
	degrade.Color = ColorSequence.new(Color3.fromRGB(255, 238, 110), Color3.fromRGB(255, 140, 20))
	degrade.Parent = numero
	numero.Parent = frame

	local caixaIcone, camadasIcone = criarIcone(tamanho)
	caixaIcone.Parent = frame

	frame.Parent = gui

	-- quick "pop" on appearance
	TweenService:Create(escala, TweenInfo.new(0.1, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.15 }):Play()
	task.delay(0.1, function()
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)

	-- rises immediately (starts at the same instant)
	TweenService:Create(frame, TweenInfo.new(DURACAO_SUBIDA, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(x, y - DISTANCIA_SUBIDA),
	}):Play()

	-- fades gradually while still rising
	local infoSumir = TweenInfo.new(TEMPO_SUMIR, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, ATRASO_SUMIR)
	TweenService:Create(numero, infoSumir, { TextTransparency = 1 }):Play()
	TweenService:Create(contorno, infoSumir, { Transparency = 1 }):Play()
	for _, camadaIcone in ipairs(camadasIcone) do
		if camadaIcone:IsA("ImageLabel") then
			TweenService:Create(camadaIcone, infoSumir, { ImageTransparency = 1 }):Play()
		else
			TweenService:Create(camadaIcone, infoSumir, { TextTransparency = 1 }):Play()
		end
		local c = camadaIcone:FindFirstChildOfClass("UIStroke")
		if c then TweenService:Create(c, infoSumir, { Transparency = 1 }):Play() end
	end

	task.delay(DURACAO_SUBIDA + 0.05, function() frame:Destroy() end)
end)

-- ===== TARGET SWAY (the target is knocked back when hit) =====
-- visual only and client-side: changes nothing on the server and is very cheap
local RunService = game:GetService("RunService")
local balanco = { ang = 0, vel = 0, eixo = Vector3.xAxis, parte = nil, cfBase = nil, pivo = nil, conexao = nil }
local function pegarParteAlvo()
	local modelo = workspace:FindFirstChild("PAREDE ALVO v0")
	if not modelo then return nil end
	return modelo:FindFirstChildWhichIsA("BasePart", true)
end
local function balancarAlvo(direcaoTiro)
	local parte = pegarParteAlvo()
	if not parte then return end
	if balanco.parte ~= parte or not balanco.parte.Parent then
		balanco.parte = parte
		balanco.cfBase = parte.CFrame
		balanco.pivo = parte.Position - Vector3.new(0, parte.Size.Y / 2, 0) -- rotates about the base
	end
	local plano = Vector3.new(direcaoTiro.X, 0, direcaoTiro.Z)
	if plano.Magnitude < 0.01 then return end
	-- color flash on the target when hit
	local modeloAlvo = parte:FindFirstAncestorOfClass("Model") or parte
	local brilho = modeloAlvo:FindFirstChild("BrilhoAcerto")
	if not brilho then
		brilho = Instance.new("Highlight")
		brilho.Name = "BrilhoAcerto"
		brilho.FillColor = Color3.fromRGB(255, 235, 120)
		brilho.OutlineTransparency = 1
		brilho.DepthMode = Enum.HighlightDepthMode.Occluded
		brilho.FillTransparency = 1
		brilho.Enabled = false
		brilho.Parent = modeloAlvo
	end
	brilho.Enabled = true
	brilho.FillTransparency = 0.35
	local tw = TweenService:Create(brilho, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FillTransparency = 1 })
	tw:Play()
	local idPiscada = (brilho:GetAttribute("id") or 0) + 1
	brilho:SetAttribute("id", idPiscada)
	task.delay(0.22, function()
		if brilho:GetAttribute("id") == idPiscada then brilho.Enabled = false end
	end)
	balanco.eixo = Vector3.yAxis:Cross(plano.Unit) -- tilts the top away from the shooter
	balanco.vel = math.max(balanco.vel, 0) + 70 -- impulse
	if balanco.conexao then return end
	balanco.conexao = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 1 / 30)
		-- damped spring
		local acel = -260 * balanco.ang - 14 * balanco.vel
		balanco.vel += acel * dt
		balanco.ang += balanco.vel * dt
		balanco.ang = math.clamp(balanco.ang, -6, 6)
		local p = balanco.parte
		if not p or not p.Parent then
			balanco.conexao:Disconnect() balanco.conexao = nil return
		end
		local giro = CFrame.new(balanco.pivo) * CFrame.fromAxisAngle(balanco.eixo, math.rad(balanco.ang)) * CFrame.new(-balanco.pivo)
		p.CFrame = giro * balanco.cfBase
		if math.abs(balanco.ang) < 0.02 and math.abs(balanco.vel) < 0.05 then
			p.CFrame = balanco.cfBase
			balanco.ang, balanco.vel = 0, 0
			balanco.conexao:Disconnect() balanco.conexao = nil
		end
	end)
end

-- ===== AUTO-FIRE (inside the stand zone) =====
local autoEvent = ReplicatedStorage:WaitForChild("TiroAutomatico")
autoEvent.OnClientEvent:Connect(function(alvoPos)
	if typeof(alvoPos) ~= "Vector3" then return end
	local character, muzzle = obterPersonagemEPonta()
	if not character or not muzzle then return end

	local origem = muzzle.WorldPosition
	local direcao = alvoPos - origem
	if direcao.Magnitude < 0.05 then return end

	-- turns the character toward the target
	local raiz = character:FindFirstChild("HumanoidRootPart")
	if raiz then
		local alvoPlano = Vector3.new(alvoPos.X, raiz.Position.Y, alvoPos.Z)
		if (alvoPlano - raiz.Position).Magnitude > 0.5 then
			TweenService:Create(raiz, TweenInfo.new(0.12), { CFrame = CFrame.lookAt(raiz.Position, alvoPlano) }):Play()
		end
	end

	criarClarao(muzzle, direcao.Unit)

	-- finds the target surface facing the player (the light sits IN FRONT of the target, not inside it)
	local posLuz = alvoPos - direcao.Unit * 2.5
	local modeloAlvo = workspace:FindFirstChild("PAREDE ALVO v0")
	if modeloAlvo then
		local p = RaycastParams.new()
		p.FilterType = Enum.RaycastFilterType.Include
		p.FilterDescendantsInstances = { modeloAlvo }
		local r = workspace:Raycast(origem, direcao.Unit * (direcao.Magnitude + 10), p)
		if r then
			posLuz = r.Position + r.Normal * 0.5
		end
	end
	criarLuzAcerto(posLuz)
	tocarSomTiro()
	balancarAlvo(direcao)
end)
