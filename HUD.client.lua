-- On-screen panel: multiplier, total Power, level bar, Robux buttons and auto clicker
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local player = Players.LocalPlayer
local Numeros = require(ReplicatedStorage:WaitForChild("Numeros"))
local autoCliqueEvent = ReplicatedStorage:WaitForChild("AutoClique")

local ICONE_IMAGEM = "rbxassetid://112562104921465" -- strength icon
local ID_SOM_NIVEL = "112485797063762"
local FONTE = Enum.Font.GothamBlack

local PRETO = Color3.fromRGB(18, 18, 24)
local OURO_TOPO = Color3.fromRGB(255, 232, 110)
local OURO_BASE = Color3.fromRGB(255, 150, 25)

-- ===== UI building helpers =====
local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function contorno(obj, espessura)
	local st = Instance.new("UIStroke")
	st.Thickness = espessura
	st.Color = PRETO
	st.LineJoinMode = Enum.LineJoinMode.Round
	if obj:IsA("GuiButton") then
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border -- on buttons the stroke is applied to the border (otherwise it would outline only the text)
	end
	st.Parent = obj
	return st
end

local function degrade(obj, topo, base)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(topo, base)
	g.Parent = obj
	return g
end

local function cantos(obj, raio)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, raio)
	c.Parent = obj
end

local function texto(pai, cfg)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONTE
	l.TextSize = cfg.tamanho
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Text = cfg.texto or ""
	l.AnchorPoint = cfg.ancora or Vector2.zero
	l.Position = cfg.pos
	l.Size = cfg.tam
	l.TextXAlignment = cfg.alinhar or Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.Parent = pai
	contorno(l, math.max(2, cfg.tamanho * 0.1))
	if cfg.ouro then
		degrade(l, OURO_TOPO, OURO_BASE)
	end
	return l
end

local function botao(pai, pos, tam, topo, base)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.Text = ""
	b.BackgroundColor3 = Color3.new(1, 1, 1)
	b.Position = pos
	b.Size = tam
	b.Parent = pai
	cantos(b, 9)
	contorno(b, 3.5)
	degrade(b, topo, base)
	return b
end

local function icone(pai, pos, tam)
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.Image = ICONE_IMAGEM
	i.ScaleType = Enum.ScaleType.Fit
	i.Position = pos
	i.Size = tam
	i.Parent = pai
	return i
end

-- ===== Main panel (bottom center) =====
local raiz = Instance.new("Frame")
raiz.Name = "Painel"
raiz.AnchorPoint = Vector2.new(0.5, 1)
raiz.Position = UDim2.new(0.5, 0, 1, -10)
raiz.Size = UDim2.fromOffset(572, 176) -- exact content width, so the panel is centered on screen
raiz.BackgroundTransparency = 1
raiz.Parent = gui

local escala = Instance.new("UIScale")
escala.Parent = raiz
local function ajustarEscala()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local v = cam.ViewportSize
	escala.Scale = math.clamp(math.min(v.X / 900, v.Y / 700), 0.5, 1.15)
end
ajustarEscala()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustarEscala)
end

-- top row: multiplier + total Power
local lblMult = texto(raiz, { texto = "Multiplier: x1", tamanho = 24, ouro = true,
	pos = UDim2.fromOffset(34, 8), tam = UDim2.fromOffset(240, 34) })
local lblPoder = texto(raiz, { texto = "0 POWER", tamanho = 34, ouro = true,
	pos = UDim2.fromOffset(270, 2), tam = UDim2.fromOffset(300, 44) })

-- level bar
local barra = Instance.new("Frame")
barra.Name = "BarraNivel"
barra.Position = UDim2.fromOffset(34, 50)
barra.Size = UDim2.fromOffset(400, 52)
barra.BackgroundColor3 = Color3.fromRGB(86, 86, 94)
barra.Parent = raiz
cantos(barra, 10)
contorno(barra, 4)

local preenchimento = Instance.new("Frame")
preenchimento.Name = "Preenchimento"
preenchimento.BackgroundColor3 = Color3.new(1, 1, 1)
preenchimento.Size = UDim2.fromScale(0, 1)
preenchimento.Parent = barra
cantos(preenchimento, 10)
degrade(preenchimento, Color3.fromRGB(255, 195, 60), Color3.fromRGB(255, 120, 10))

local lblNivel = texto(barra, { texto = "Level 1", tamanho = 26,
	pos = UDim2.fromOffset(48, 0), tam = UDim2.fromOffset(170, 52) })
local lblXP = texto(barra, { texto = "0 / 25", tamanho = 22, alinhar = Enum.TextXAlignment.Right,
	ancora = Vector2.new(1, 0), pos = UDim2.new(1, -12, 0, 0), tam = UDim2.fromOffset(200, 52) })

local iconeNivel = icone(raiz, UDim2.fromOffset(0, 42), UDim2.fromOffset(70, 70))
iconeNivel.ZIndex = 5

-- pack buttons (visual only, no purchase integration)
local pacotes = {
	{ Color3.fromRGB(255, 195, 60), Color3.fromRGB(255, 125, 15), "+1K" },
	{ Color3.fromRGB(90, 220, 255), Color3.fromRGB(20, 125, 225), "+10K" },
	{ Color3.fromRGB(195, 125, 255), Color3.fromRGB(110, 50, 210), "+100K" },
}
local botoesPacote = {}
for i, p in ipairs(pacotes) do
	local b = botao(raiz, UDim2.fromOffset((i - 1) * 148, 112), UDim2.fromOffset(138, 54), p[1], p[2])
	icone(b, UDim2.fromOffset(8, 9), UDim2.fromOffset(36, 36))
	texto(b, { texto = p[3], tamanho = 26, pos = UDim2.fromOffset(48, 0), tam = UDim2.fromOffset(86, 54) })
	table.insert(botoesPacote, b)
end

-- auto clicker (right side)
local COR_OP_TOPO = Color3.fromRGB(255, 192, 47)
local COR_OP_BASE = Color3.fromRGB(255, 71, 145)
local COR_VERDE_TOPO = Color3.fromRGB(151, 248, 30)
local COR_VERDE_BASE = Color3.fromRGB(57, 189, 10)
local COR_CINZA_TOPO = Color3.fromRGB(110, 110, 118)
local COR_CINZA_BASE = Color3.fromRGB(70, 70, 78)

-- mouse icon (white and red)
local ID_MOUSE_BRANCO = "rbxassetid://124457377223419"
local ID_MOUSE_VERMELHO = "rbxassetid://136858696310328"
local function criarMouse(pai, pos, imagem, tamanho)
	local i = Instance.new("ImageLabel")
	i.Name = "IconeMouse"
	i.BackgroundTransparency = 1
	i.Image = imagem
	i.ScaleType = Enum.ScaleType.Fit
	i.Position = pos
	i.Size = UDim2.fromOffset(tamanho, tamanho)
	i.ZIndex = 5
	i.Parent = pai
	return i
end

local botaoOP = botao(raiz, UDim2.fromOffset(448, 50), UDim2.fromOffset(124, 52), COR_OP_TOPO, COR_OP_BASE)
local gradOP = botaoOP:FindFirstChildOfClass("UIGradient")
criarMouse(botaoOP, UDim2.fromOffset(9, 9), ID_MOUSE_VERMELHO, 34)
local txtOP1 = texto(botaoOP, { texto = "OP Auto", tamanho = 16.5, alinhar = Enum.TextXAlignment.Center,
	pos = UDim2.fromOffset(44, 4), tam = UDim2.fromOffset(74, 22) })
local txtOP2 = texto(botaoOP, { texto = "Clicker", tamanho = 19.5, alinhar = Enum.TextXAlignment.Center,
	pos = UDim2.fromOffset(44, 24), tam = UDim2.fromOffset(74, 24) })
-- RGB effect: the text colors continuously shift (rainbow)
local gradTxtOP1 = Instance.new("UIGradient")
gradTxtOP1.Parent = txtOP1
local gradTxtOP2 = Instance.new("UIGradient")
gradTxtOP2.Parent = txtOP2
local function corRGB(t)
	-- the hue spans only ~20% of the color wheel across the text; the whole pattern drifts to the right (hue decreases over time)
	local base = 0.64 - t * 0.11
	local pontos = {}
	for k = 0, 6 do
		table.insert(pontos, ColorSequenceKeypoint.new(k / 6, Color3.fromHSV((base + 0.2 * k / 6) % 1, 0.62, 1)))
	end
	return ColorSequence.new(pontos)
end


-- "ON" tag on the corner of the OP button (shown only after purchase)
local etiquetaOP = texto(botaoOP, { texto = "ON", tamanho = 18, alinhar = Enum.TextXAlignment.Center,
	ancora = Vector2.new(1, 0.5), pos = UDim2.new(1, 6, 0, -2), tam = UDim2.fromOffset(36, 20) })
etiquetaOP.TextColor3 = Color3.fromRGB(120, 235, 50)
etiquetaOP.Rotation = 18
etiquetaOP.ZIndex = 7
etiquetaOP.Visible = false

-- diagonal white shine that sweeps across the OP button
local brilhoOP = Instance.new("Frame")
brilhoOP.BackgroundColor3 = Color3.new(1, 1, 1)
brilhoOP.BorderSizePixel = 0
brilhoOP.Size = UDim2.fromScale(1, 1)
brilhoOP.ZIndex = 6
brilhoOP.Parent = botaoOP
cantos(brilhoOP, 9)
local gradBrilho = Instance.new("UIGradient")
gradBrilho.Rotation = 20
gradBrilho.Offset = Vector2.new(-2, 0) -- outside the button (hidden)
gradBrilho.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.38, 1),
	NumberSequenceKeypoint.new(0.45, 0.6),
	NumberSequenceKeypoint.new(0.5, 0.2),
	NumberSequenceKeypoint.new(0.55, 0.6),
	NumberSequenceKeypoint.new(0.62, 1),
	NumberSequenceKeypoint.new(1, 1),
})
gradBrilho.Parent = brilhoOP

local botaoAuto = botao(raiz, UDim2.fromOffset(448, 112), UDim2.fromOffset(124, 54), COR_CINZA_TOPO, COR_CINZA_BASE)
local gradAuto = botaoAuto:FindFirstChildOfClass("UIGradient")
texto(botaoAuto, { texto = "Auto Clicker", tamanho = 15, alinhar = Enum.TextXAlignment.Center,
	pos = UDim2.fromOffset(0, 4), tam = UDim2.new(1, 0, 0, 18) })
local lblAutoEstado = texto(botaoAuto, { texto = "OFF", tamanho = 25, alinhar = Enum.TextXAlignment.Left,
	pos = UDim2.fromOffset(54, 22), tam = UDim2.fromOffset(64, 28) })
criarMouse(botaoAuto, UDim2.fromOffset(16, 19), ID_MOUSE_BRANCO, 33)


-- ===== On-screen notices =====
local aviso = texto(gui, { texto = "", tamanho = 26, alinhar = Enum.TextXAlignment.Center,
	ancora = Vector2.new(0.5, 0), pos = UDim2.new(0.5, 0, 0.12, 0), tam = UDim2.fromOffset(700, 40) })
local avisoId = 0
local function mostrarAviso(msg)
	avisoId += 1
	local meu = avisoId
	aviso.Text = msg
	aviso.TextTransparency = 0
	task.delay(2.2, function()
		if avisoId == meu then
			aviso.Text = ""
		end
	end)
end

local bannerNivel = texto(gui, { texto = "", tamanho = 36, ouro = true, alinhar = Enum.TextXAlignment.Center,
	ancora = Vector2.new(0.5, 0.5), pos = UDim2.new(0.5, 0, 0.21, 0), tam = UDim2.fromOffset(700, 80) })
bannerNivel.ZIndex = 30
local escalaBanner = Instance.new("UIScale")
escalaBanner.Parent = bannerNivel
local bannerId = 0
local bannerRen = texto(gui, { texto = "", tamanho = 36, alinhar = Enum.TextXAlignment.Center,
	ancora = Vector2.new(0.5, 0.5), pos = UDim2.new(0.5, 0, 0.21, 0), tam = UDim2.fromOffset(900, 100) })
bannerRen.ZIndex = 30
degrade(bannerRen, Color3.fromRGB(205, 140, 255), Color3.fromRGB(120, 50, 225))
local escalaRen = Instance.new("UIScale")
escalaRen.Parent = bannerRen
-- gradually fades out the banner text
local function apagarBanner(label)
	local ti = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(label, ti, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	for _, d in ipairs(label:GetDescendants()) do
		if d:IsA("UIStroke") then TweenService:Create(d, ti, { Transparency = 1 }):Play() end
	end
end
local function mostrarBanner(label)
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0
	for _, d in ipairs(label:GetDescendants()) do
		if d:IsA("UIStroke") then d.Transparency = 0 end
	end
end

local function mostrarNivel(nivel)
	bannerId += 1
	local meu = bannerId
	mostrarBanner(bannerNivel)
	bannerNivel.Text = "LEVEL UP (" .. nivel .. ")"
	-- size follows the screen (same scale as the bottom panel)
	escalaBanner.Scale = 0.4 * escala.Scale
	TweenService:Create(escalaBanner, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = escala.Scale }):Play()
	task.delay(1.1, function()
		if bannerId == meu then apagarBanner(bannerNivel) end
	end)
	task.delay(1.6, function()
		if bannerId == meu then
			bannerNivel.Text = ""
		end
	end)
end

for _, b in ipairs(botoesPacote) do
	b.Activated:Connect(function()
		mostrarAviso("Robux purchase not set up yet")
	end)
end
botaoOP.Activated:Connect(function()
	if player:GetAttribute("TemAutoCliqueOP") == true then
		autoCliqueEvent:FireServer(player:GetAttribute("AutoClique") ~= true)
	else
		mostrarAviso("OP Auto Clicker not set up yet")
	end
end)
-- seconds remaining until the free auto clicker unlocks (0 = unlocked)
local function segundosParaLiberar()
	local libera = player:GetAttribute("AutoCliqueLiberaEm")
	if typeof(libera) ~= "number" then return 0 end
	return math.max(0, math.ceil(libera - workspace:GetServerTimeNow()))
end
local function formatarTempo(seg)
	return string.format("%d:%02d", seg // 60, seg % 60)
end

botaoAuto.Activated:Connect(function()
	local falta = segundosParaLiberar()
	if falta > 0 then
		mostrarAviso("Auto Clicker unlocks in " .. formatarTempo(falta))
		return
	end
	autoCliqueEvent:FireServer(player:GetAttribute("AutoClique") ~= true)
end)

-- ===== Level-up sound =====
local somNivel = Instance.new("Sound")
somNivel.Name = "SomNivel"
somNivel.SoundId = "rbxassetid://106894079464481" -- level-up sound (the file starts with ~0.9 s of silence, skipped below)
somNivel.Volume = 0.3
somNivel.PlaybackSpeed = 1
somNivel.Parent = SoundService
task.spawn(function()
	pcall(function() ContentProvider:PreloadAsync({ somNivel }) end)
end)

-- ===== Value updates =====
local nivelAnterior = nil
local function atualizar()
	local nivel = player:GetAttribute("Nivel") or 1
	local xp = player:GetAttribute("XP") or 0
	local necessario = player:GetAttribute("XPNecessario") or 1
	local mult = (player:GetAttribute("MultiplicadorClique") or 1) * (player:GetAttribute("MultiplicadorZona") or 1)

	lblMult.Text = "Multiplier: x" .. Numeros.abreviar(mult)
	lblNivel.Text = "Level " .. nivel
	lblXP.Text = Numeros.abreviar(xp) .. " / " .. Numeros.abreviar(necessario)
	local fracao = math.clamp(xp / math.max(necessario, 1), 0, 1)
	TweenService:Create(preenchimento, TweenInfo.new(0.12), { Size = UDim2.fromScale(fracao, 1) }):Play()

	if nivelAnterior and nivel > nivelAnterior and player:GetAttribute("DadosProntos") then
		somNivel.TimePosition = 0.87
		somNivel:Play()
		mostrarNivel(nivel)
	end
	nivelAnterior = nivel
end

local function atualizarAuto()
	local ligado = player:GetAttribute("AutoClique") == true
	local temOP = player:GetAttribute("TemAutoCliqueOP") == true
	local falta = segundosParaLiberar()
	local bloqueado = falta > 0 and not temOP

	-- bottom button (free): gray when off / green when on; hidden if the player owns the OP
	botaoAuto.Visible = not temOP
	if bloqueado then
		-- locked: darker, with the countdown in place of OFF
		lblAutoEstado.Text = formatarTempo(falta)
		lblAutoEstado.TextSize = 19
		gradAuto.Color = ColorSequence.new(Color3.fromRGB(88, 88, 96), Color3.fromRGB(52, 52, 60))
	else
		lblAutoEstado.TextSize = 22
		lblAutoEstado.Text = ligado and "ON" or "OFF"
		gradAuto.Color = ligado and ColorSequence.new(COR_VERDE_TOPO, COR_VERDE_BASE)
			or ColorSequence.new(COR_CINZA_TOPO, COR_CINZA_BASE)
	end

	-- OP button: the RGB text always animates; after purchase the ON/OFF tag appears
	etiquetaOP.Visible = temOP
	etiquetaOP.Text = ligado and "ON" or "OFF"
	etiquetaOP.TextColor3 = ligado and Color3.fromRGB(120, 235, 50) or Color3.fromRGB(255, 90, 90)
end

for _, nome in ipairs({ "Nivel", "XP", "XPNecessario", "MultiplicadorClique", "MultiplicadorZona" }) do
	player:GetAttributeChangedSignal(nome):Connect(atualizar)
end
player:GetAttributeChangedSignal("AutoClique"):Connect(atualizarAuto)
player:GetAttributeChangedSignal("TemAutoCliqueOP"):Connect(atualizarAuto)
atualizar()
atualizarAuto()
-- refreshes the locked button's countdown every 0.25 s
task.spawn(function()
	while true do
		task.wait(0.25)
		if segundosParaLiberar() > 0 or lblAutoEstado.Text:find(":", 1, true) then
			atualizarAuto()
		end
	end
end)
-- when saved progress loads, the level jumps from 1 to the saved value: this is not a real level-up
player:GetAttributeChangedSignal("DadosProntos"):Connect(function()
	nivelAnterior = player:GetAttribute("Nivel") or nivelAnterior
end)

-- total Power
local leaderstats = player:WaitForChild("leaderstats")
local poder = leaderstats:WaitForChild("Power")
local function atualizarPoder()
	lblPoder.Text = Numeros.abreviar(poder.Value) .. " POWER"
end
poder.Changed:Connect(atualizarPoder)
atualizarPoder()


-- =====================================================================
-- REBIRTH: side button + window
-- =====================================================================
local pedirRenascimento = ReplicatedStorage:WaitForChild("PedirRenascimento")
local alternarRenascAuto = ReplicatedStorage:WaitForChild("AlternarRenascimentoAuto")
local renascidoEvent = ReplicatedStorage:WaitForChild("Renascido")

local ID_SOM_RENASCER = "133977339172345"
local ICONE_RENASCER_IMG = "rbxassetid://107085227611324" -- rebirth icon (circular arrows)
local function iconeRenasc(pai, pos, tam, z)
	local img = Instance.new("ImageLabel")
	img.Name = "IconeRenasc"
	img.BackgroundTransparency = 1
	img.Image = ICONE_RENASCER_IMG
	img.ScaleType = Enum.ScaleType.Fit
	img.Position = pos
	img.Size = tam
	img.ZIndex = z or 5
	img.Parent = pai
	return img
end

local somRenascer = Instance.new("Sound")
somRenascer.Name = "SomRenascer"
somRenascer.SoundId = "rbxassetid://" .. ID_SOM_RENASCER
somRenascer.Volume = 0.6
somRenascer.Parent = SoundService
task.spawn(function()
	pcall(function() ContentProvider:PreloadAsync({ somRenascer }) end)
end)

-- left column
local lateral = Instance.new("Frame")
lateral.Name = "Lateral"
lateral.AnchorPoint = Vector2.new(0, 0.5)
lateral.Position = UDim2.new(0, 14, 0.5, 0)
lateral.Size = UDim2.fromOffset(140, 190)
lateral.BackgroundTransparency = 1
lateral.Parent = gui
local escalaLateral = Instance.new("UIScale")
escalaLateral.Parent = lateral
local function ajustarEscalaLateral()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local v = cam.ViewportSize
	escalaLateral.Scale = math.clamp(math.min(v.X / 1000, v.Y / 700), 0.55, 1.1)
end
ajustarEscalaLateral()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustarEscalaLateral)
end

local renascimentoPronto = false -- becomes true when the level reaches 100% (the button turns green and pulses)
local botaoRenasc = botao(lateral, UDim2.fromOffset(52, 52), UDim2.fromOffset(104, 104), Color3.fromRGB(195, 125, 255), Color3.fromRGB(110, 50, 210))
botaoRenasc.AnchorPoint = Vector2.new(0.5, 0.5)
local escalaBotaoRenasc = Instance.new("UIScale")
escalaBotaoRenasc.Parent = botaoRenasc
local hoverRenasc = Instance.new("NumberValue") -- the HoverBotoes script animates this value on mouse hover
hoverRenasc.Name = "HoverMult"
hoverRenasc.Value = 1
hoverRenasc.Parent = botaoRenasc
local icRenascBotao = iconeRenasc(botaoRenasc, UDim2.new(0.5, -42, 0, 0), UDim2.fromOffset(84, 84), 5)
texto(botaoRenasc, { texto = "Rebirth", tamanho = 18, alinhar = Enum.TextXAlignment.Center,
	pos = UDim2.fromOffset(0, 78), tam = UDim2.new(1, 0, 0, 24) })
local lblPorcento = texto(botaoRenasc, { texto = "0%", tamanho = 26, alinhar = Enum.TextXAlignment.Center,
	ancora = Vector2.new(0.5, 0.5), pos = UDim2.new(1, -6, 0, 4), tam = UDim2.fromOffset(78, 32) })
lblPorcento.ZIndex = 6
lblPorcento.Rotation = 14

iconeRenasc(lateral, UDim2.fromOffset(4, 112), UDim2.fromOffset(46, 46), 5)
local lblContagem = texto(lateral, { texto = "0", tamanho = 32, ouro = true,
	pos = UDim2.fromOffset(56, 113), tam = UDim2.fromOffset(80, 44) })
-- pink color of the rebirth counter
for _, f in ipairs(lblContagem:GetChildren()) do
	if f:IsA("UIGradient") then
		f.Color = ColorSequence.new(Color3.fromRGB(252, 130, 182), Color3.fromRGB(248, 78, 142))
	elseif f:IsA("UIStroke") then
		f.Color = Color3.fromRGB(96, 30, 62)
	end
end
lblContagem.TextStrokeColor3 = Color3.fromRGB(96, 30, 62)

-- rebirth window
local janela = Instance.new("Frame")
janela.Name = "JanelaRenascimento"
janela.AnchorPoint = Vector2.new(0.5, 0.5)
janela.Position = UDim2.new(0.5, 0, 0.45, 0)
janela.Size = UDim2.fromOffset(540, 402)
janela.BackgroundColor3 = Color3.fromRGB(62, 62, 68)
janela.Active = true -- prevents clicks from passing through and firing a shot
janela.Visible = false
janela.ZIndex = 10
janela.Parent = gui
cantos(janela, 10)
contorno(janela, 4)
local escalaJanela = Instance.new("UIScale")
escalaJanela.Parent = janela
local function ajustarEscalaJanela()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local v = cam.ViewportSize
	escalaJanela.Scale = math.clamp(math.min(v.X / 760, v.Y / 600), 0.5, 1.1)
end
ajustarEscalaJanela()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustarEscalaJanela)
end

local titulo = Instance.new("Frame")
titulo.Position = UDim2.fromOffset(0, 0)
titulo.Size = UDim2.new(1, 0, 0, 68)
titulo.BackgroundColor3 = Color3.new(1, 1, 1)
titulo.ZIndex = 11
titulo.Parent = janela
cantos(titulo, 10)
contorno(titulo, 3)
degrade(titulo, Color3.fromRGB(255, 70, 140), Color3.fromRGB(210, 15, 95))

local icTitulo = iconeRenasc(titulo, UDim2.fromOffset(12, 6), UDim2.fromOffset(56, 56), 12)
icTitulo.ZIndex = 12
local txtTitulo = texto(titulo, { texto = "Rebirth", tamanho = 36,
	pos = UDim2.fromOffset(84, 8), tam = UDim2.fromOffset(340, 52) })
txtTitulo.ZIndex = 12

local botaoX = Instance.new("TextButton")
botaoX.Text = "X"
botaoX.Font = FONTE
botaoX.TextSize = 28
botaoX.TextColor3 = Color3.new(1, 1, 1)
botaoX.BackgroundColor3 = Color3.fromRGB(225, 70, 70)
botaoX.AnchorPoint = Vector2.new(1, 0.5)
botaoX.Position = UDim2.new(1, -12, 0.5, 0)
botaoX.Size = UDim2.fromOffset(50, 48)
botaoX.ZIndex = 13
botaoX.Parent = titulo
cantos(botaoX, 8)
contorno(botaoX, 3)

-- current multiplier -> next
local icA = icone(janela, UDim2.fromOffset(58, 92), UDim2.fromOffset(78, 78))
icA.ZIndex = 11
local lblMultAtual = texto(janela, { texto = "x1", tamanho = 50,
	pos = UDim2.fromOffset(144, 92), tam = UDim2.fromOffset(100, 78) })
lblMultAtual.ZIndex = 11
local seta = texto(janela, { texto = "➡️", tamanho = 46, alinhar = Enum.TextXAlignment.Center,
	pos = UDim2.fromOffset(240, 92), tam = UDim2.fromOffset(60, 78) })
seta.ZIndex = 11
local icB = icone(janela, UDim2.fromOffset(331, 92), UDim2.fromOffset(78, 78))
icB.ZIndex = 11
local lblMultProx = texto(janela, { texto = "x2", tamanho = 50,
	pos = UDim2.fromOffset(417, 92), tam = UDim2.fromOffset(115, 78) })
lblMultProx.ZIndex = 11

local lblAviso = texto(janela, { texto = "REBIRTH RESETS YOUR POWER", tamanho = 24, alinhar = Enum.TextXAlignment.Center,
	pos = UDim2.fromOffset(0, 184), tam = UDim2.new(1, 0, 0, 36) })
lblAviso.ZIndex = 11

local barraRen = Instance.new("Frame")
barraRen.Position = UDim2.fromOffset(30, 232)
barraRen.Size = UDim2.fromOffset(480, 54)
barraRen.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
barraRen.ZIndex = 11
barraRen.Parent = janela
cantos(barraRen, 8)
contorno(barraRen, 4)
local fillRen = Instance.new("Frame")
fillRen.BackgroundColor3 = Color3.new(1, 1, 1)
fillRen.Size = UDim2.fromScale(0, 1)
fillRen.ZIndex = 12
fillRen.Parent = barraRen
cantos(fillRen, 8)
degrade(fillRen, Color3.fromRGB(165, 255, 55), Color3.fromRGB(70, 175, 10))
local lblNivelRen = texto(barraRen, { texto = "Level 1/10", tamanho = 26, alinhar = Enum.TextXAlignment.Center,
	pos = UDim2.fromOffset(0, 0), tam = UDim2.fromScale(1, 1) })
lblNivelRen.ZIndex = 13

local botaoRenascer = botao(janela, UDim2.fromOffset(30, 310), UDim2.fromOffset(225, 72), Color3.fromRGB(150, 150, 158), Color3.fromRGB(100, 100, 108))
botaoRenascer.ZIndex = 11
local gradRenascer = botaoRenascer:FindFirstChildOfClass("UIGradient")
local txtRenascer = texto(botaoRenascer, { texto = "Rebirth", tamanho = 28, alinhar = Enum.TextXAlignment.Center,
	pos = UDim2.fromOffset(0, 0), tam = UDim2.fromScale(1, 1) })
txtRenascer.ZIndex = 12

local botaoPular = botao(janela, UDim2.fromOffset(285, 310), UDim2.fromOffset(225, 72), Color3.fromRGB(175, 105, 255), Color3.fromRGB(105, 45, 205))
botaoPular.ZIndex = 11
local txtPular = texto(botaoPular, { texto = "Skip", tamanho = 32, alinhar = Enum.TextXAlignment.Center,
	pos = UDim2.fromOffset(0, 0), tam = UDim2.fromScale(1, 1) })
txtPular.ZIndex = 12

-- block (stud) pattern and light inner border
local function estudar(pai, w, h, passo, transp, raio)
	local cont = Instance.new("Frame")
	cont.Name = "Studs"
	cont.BackgroundTransparency = 1
	cont.Size = UDim2.fromScale(1, 1)
	cont.ClipsDescendants = true
	cont.ZIndex = pai.ZIndex
	cont.Parent = pai
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, raio or 8)
	c.Parent = cont
	for iy = 0, math.ceil(h / passo) - 1 do
		for ix = 0, math.ceil(w / passo) - 1 do
			local f = Instance.new("Frame")
			f.BackgroundTransparency = 1
			f.Size = UDim2.fromOffset(passo * 0.5, passo * 0.5)
			f.Position = UDim2.fromOffset(ix * passo + passo * 0.25, iy * passo + passo * 0.25)
			f.ZIndex = pai.ZIndex
			local st = Instance.new("UIStroke")
			st.Thickness = 1.5
			st.Color = Color3.new(1, 1, 1)
			st.Transparency = transp
			st.Parent = f
			f.Parent = cont
		end
	end
end
local function bordaClara(pai, cor, raio)
	local f = Instance.new("Frame")
	f.Name = "BordaClara"
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromOffset(2, 2)
	f.Size = UDim2.new(1, -4, 1, -4)
	f.ZIndex = pai.ZIndex
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Color = Color3.new(1, 1, 1)
	st.Transparency = 0.4
	st.Parent = f
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, raio or 7)
	c.Parent = f
	f.Parent = pai
end
bordaClara(titulo, Color3.fromRGB(255, 170, 205), 8)
bordaClara(botaoRenascer, Color3.fromRGB(215, 215, 222), 7)
bordaClara(botaoPular, Color3.fromRGB(205, 150, 255), 7)

-- thick light border on the side-menu Rebirth button (flush with the edge, inside the black outline)
do
	local esp = 3
	local f = Instance.new("Frame")
	f.Name = "BordaGrossa"
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromOffset(esp, esp)
	f.Size = UDim2.new(1, -esp * 2, 1, -esp * 2)
	f.ZIndex = botaoRenasc.ZIndex
	local st = Instance.new("UIStroke")
	st.Thickness = esp
	st.Color = Color3.new(1, 1, 1)
	st.Transparency = 0.4
	st.Parent = f
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 9 - esp)
	c.Parent = f
	f.Parent = botaoRenasc
end

-- white inner border, flush with the outer black one (on all boxes)
local function bordaBranca(obj, esp, transp)
	esp = esp or 3
	if obj:FindFirstChild("BordaBranca") then return end
	local raio = 9
	local c = obj:FindFirstChildOfClass("UICorner")
	if c then raio = c.CornerRadius.Offset end
	local f = Instance.new("Frame")
	f.Name = "BordaBranca"
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromOffset(esp, esp)
	f.Size = UDim2.new(1, -esp * 2, 1, -esp * 2)
	f.ZIndex = obj.ZIndex
	local st = Instance.new("UIStroke")
	st.Thickness = esp
	st.Color = Color3.new(1, 1, 1)
	st.Transparency = transp or 0.4
	st.Parent = f
	local uc = Instance.new("UICorner")
	uc.CornerRadius = UDim.new(0, math.max(raio - esp, 0))
	uc.Parent = f
	f.Parent = obj
end
for _, b in ipairs(botoesPacote) do bordaBranca(b, 2.5) end
bordaBranca(botaoOP, 2.5)
bordaBranca(botaoAuto, 2.5)
bordaBranca(barra, 2.5)
bordaBranca(barraRen, 2.5)
bordaBranca(botaoX, 2.5)

-- Auto Rebirth: round button at the right of the window, with the Robux price on top
local PRECO_AUTO_RENASCIMENTO = 47 -- price shown (in Robux)
local botaoAutoRen = Instance.new("TextButton")
botaoAutoRen.Name = "AutoRenascimento"
botaoAutoRen:SetAttribute("HoverProprio", true)
botaoAutoRen.Text = ""
botaoAutoRen.BackgroundTransparency = 1
botaoAutoRen.AnchorPoint = Vector2.new(0.5, 0.5)
botaoAutoRen.Position = UDim2.fromOffset(612, 197)
botaoAutoRen.Size = UDim2.fromOffset(150, 170)
botaoAutoRen.ZIndex = 11
botaoAutoRen.Parent = janela
local escalaAutoRen = Instance.new("UIScale")
escalaAutoRen.Parent = botaoAutoRen
local infoHover = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
botaoAutoRen.MouseEnter:Connect(function()
	TweenService:Create(escalaAutoRen, infoHover, { Scale = 1.12 }):Play()
	TweenService:Create(botaoAutoRen, infoHover, { Position = UDim2.fromOffset(612, 189) }):Play()
end)
botaoAutoRen.MouseLeave:Connect(function()
	TweenService:Create(escalaAutoRen, infoHover, { Scale = 1 }):Play()
	TweenService:Create(botaoAutoRen, infoHover, { Position = UDim2.fromOffset(612, 197) }):Play()
end)
local icAutoRen = iconeRenasc(botaoAutoRen, UDim2.fromOffset(15, 22), UDim2.fromOffset(110, 110), 12)
local txtAutoRen = texto(botaoAutoRen, { texto = "Auto", tamanho = 34, alinhar = Enum.TextXAlignment.Center,
	pos = UDim2.fromOffset(0, 118), tam = UDim2.fromOffset(140, 40) })
txtAutoRen.ZIndex = 12
local gradAutoRen = Instance.new("UIGradient")
gradAutoRen.Rotation = 90
gradAutoRen.Parent = txtAutoRen

local tagRobux = Instance.new("Frame")
tagRobux.BackgroundTransparency = 1
tagRobux.Position = UDim2.fromOffset(77, 3)
tagRobux.Size = UDim2.fromOffset(84, 34)
tagRobux.ZIndex = 14
tagRobux.Parent = botaoAutoRen
local moeda = Instance.new("ImageLabel")
moeda.BackgroundTransparency = 1
moeda.Image = "rbxassetid://87111745426588"
moeda.ScaleType = Enum.ScaleType.Fit
moeda.Position = UDim2.fromOffset(0, 1)
moeda.Size = UDim2.fromOffset(33, 33)
moeda.ZIndex = 14
moeda.Parent = tagRobux
local lblPrecoRobux = texto(tagRobux, { texto = tostring(PRECO_AUTO_RENASCIMENTO), tamanho = 28,
	pos = UDim2.fromOffset(29, 1), tam = UDim2.fromOffset(52, 32) })
lblPrecoRobux.TextColor3 = Color3.fromRGB(120, 240, 50)
lblPrecoRobux.ZIndex = 14

-- ===== Logic =====
local function abrirJanela(abrir)
	janela.Visible = abrir
end

botaoRenasc.Activated:Connect(function()
	abrirJanela(not janela.Visible)
end)
botaoX.Activated:Connect(function()
	abrirJanela(false)
end)

local function podeRenascer()
	local nivel = player:GetAttribute("Nivel") or 1
	local req = player:GetAttribute("NivelParaRenascer") or 10
	return nivel >= req, nivel, req
end

botaoRenascer.Activated:Connect(function()
	local pode, _, req = podeRenascer()
	if pode then
		pedirRenascimento:FireServer()
		abrirJanela(false) -- closes the window so the player sees the rebirth effect
	else
		mostrarAviso("You need level " .. req .. " to rebirth")
	end
end)
botaoPular.Activated:Connect(function()
	mostrarAviso("Skip with Robux not set up yet")
end)
botaoAutoRen.Activated:Connect(function()
	if player:GetAttribute("TemRenascimentoAuto") == true then
		alternarRenascAuto:FireServer(player:GetAttribute("RenascimentoAuto") ~= true)
	else
		mostrarAviso("Auto rebirth not set up yet")
	end
end)

local function atualizarRenascimento()
	local pode, nivel, req = podeRenascer()
	local r = player:GetAttribute("Renascimentos") or 0
	local atual = player:GetAttribute("MultiplicadorRenascimento") or 1
	local proximo = player:GetAttribute("MultiplicadorRenascimentoProximo") or 2

	local fracao = math.clamp(nivel / math.max(req, 1), 0, 1)
	lblPorcento.Text = math.floor(fracao * 100) .. "%"
	renascimentoPronto = fracao >= 1
	lblPorcento.TextColor3 = renascimentoPronto and Color3.fromRGB(110, 240, 45) or Color3.new(1, 1, 1)
	lblContagem.Text = Numeros.abreviar(r)

	lblMultAtual.Text = "x" .. Numeros.abreviar(atual)
	lblMultProx.Text = "x" .. Numeros.abreviar(proximo)
	lblNivelRen.Text = "Level " .. nivel .. "/" .. req
	TweenService:Create(fillRen, TweenInfo.new(0.15), { Size = UDim2.fromScale(fracao, 1) }):Play()

	gradRenascer.Color = pode
		and ColorSequence.new(Color3.fromRGB(125, 240, 95), Color3.fromRGB(40, 170, 55))
		or ColorSequence.new(Color3.fromRGB(150, 150, 158), Color3.fromRGB(100, 100, 108))

	local tem = player:GetAttribute("TemRenascimentoAuto") == true
	local ligado = player:GetAttribute("RenascimentoAuto") == true
	tagRobux.Visible = not tem
	txtAutoRen.Text = tem and (ligado and "Auto ON" or "Auto OFF") or "Auto"
	gradAutoRen.Color = (tem and ligado)
		and ColorSequence.new(Color3.fromRGB(150, 255, 90), Color3.fromRGB(50, 190, 50))
		or ColorSequence.new(Color3.fromRGB(205, 140, 255), Color3.fromRGB(125, 55, 230))
end

for _, nome in ipairs({ "Nivel", "NivelParaRenascer", "Renascimentos", "MultiplicadorRenascimento", "MultiplicadorRenascimentoProximo", "TemRenascimentoAuto", "RenascimentoAuto" }) do
	player:GetAttributeChangedSignal(nome):Connect(atualizarRenascimento)
end
atualizarRenascimento()

-- confetti: spawns at the top (near the REBIRTH text) and falls across the screen, behind the text
local CORES_CONFETE = {
	Color3.fromRGB(255, 70, 70), Color3.fromRGB(255, 170, 40), Color3.fromRGB(255, 235, 60),
	Color3.fromRGB(80, 220, 90), Color3.fromRGB(60, 190, 255), Color3.fromRGB(170, 90, 255),
	Color3.fromRGB(255, 100, 200), Color3.fromRGB(40, 90, 230),
}
local function confete()
	local camada = Instance.new("Frame")
	camada.BackgroundTransparency = 1
	camada.Size = UDim2.fromScale(1, 1)
	camada.ZIndex = 10
	camada.Parent = gui
	local viewport = camada.AbsoluteSize
	local escala = viewport.Y / 700
	local pedacos = {}
	local TOTAL = 130
	local SPAWN = 0.7 -- pieces are released over this duration
	for i = 1, TOTAL do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = CORES_CONFETE[math.random(#CORES_CONFETE)]
		local tipo = math.random(1, 10)
		if tipo <= 5 then -- rectangle
			f.Size = UDim2.fromOffset(math.random(6, 10) * escala, math.random(12, 20) * escala)
		elseif tipo <= 7 then -- thin strip
			f.Size = UDim2.fromOffset(math.random(3, 4) * escala, math.random(14, 24) * escala)
		else -- dot
			local d = math.random(8, 13) * escala
			f.Size = UDim2.fromOffset(d, d)
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = f
		end
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.ZIndex = 10
		f.Visible = false
		f.Parent = camada
		table.insert(pedacos, {
			f = f,
			atraso = (i / TOTAL) * SPAWN,
			x = viewport.X * (0.5 + (math.random() - 0.5) * 0.06),
			y = viewport.Y * (0.26 + (math.random() - 0.5) * 0.03),
			vx = (math.random() < 0.5 and -1 or 1) * math.random(80, 750) * escala,
			vy = -math.random(330, 640) * escala,
			rot = math.random(0, 360), vr = math.random(-420, 420),
			fase = math.random() * math.pi * 2, balanco = math.random(40, 120) * escala,
			vel = math.random(320, 480) * escala,
		})
	end
	local t0 = os.clock()
	local ultimo = t0
	local DURACAO = 5
	local conexao
	conexao = game:GetService("RunService").RenderStepped:Connect(function()
		local agora = os.clock()
		local dt = agora - ultimo
		ultimo = agora
		local idade = agora - t0
		if idade >= DURACAO then
			conexao:Disconnect()
			camada:Destroy()
			return
		end
		for _, p in ipairs(pedacos) do
			local vida = idade - p.atraso
			if vida >= 0 then
				p.f.Visible = true
				p.vy = math.min(p.vy + 900 * escala * dt, p.vel) -- falls and reaches a terminal velocity
				p.vx *= (1 - 1.0 * dt)
				p.x += p.vx * dt
				p.y += p.vy * dt
				p.rot += p.vr * dt
				local balanco = math.sin(vida * 5 + p.fase) * p.balanco * dt
				p.f.Position = UDim2.fromOffset(p.x + balanco, p.y)
				p.f.Rotation = p.rot
				if idade > DURACAO - 0.7 then
					p.f.BackgroundTransparency = (idade - (DURACAO - 0.7)) / 0.7
				end
			end
		end
	end)
end

-- ===== FIREWORKS: several bursts at once =====
local SONS_FOGOS = {
	{ nome = "FireworkSpark", id = "100559751053348" }, -- 1: the crackling burst
	{ nome = "firework_fly", id = "84790178390954" }, -- 2: the rising hiss
}
local sonsFogos = {}
for i, info in ipairs(SONS_FOGOS) do
	local so = Instance.new("Sound")
	so.Name = "SomFogos" .. i
	so.SoundId = "rbxassetid://" .. info.id
	so.Volume = 0.3
	so.Parent = SoundService
	sonsFogos[i] = so
end
task.spawn(function()
	pcall(function() ContentProvider:PreloadAsync(sonsFogos) end)
end)
local somFogosAtual = 1

local function tocarFogo(volume)
	local som = sonsFogos[somFogosAtual]:Clone()
	som.Volume = volume or 0.3
	som.PlaybackSpeed = 0.85 + math.random() * 0.35
	som.Parent = SoundService
	som:Play()
	game:GetService("Debris"):AddItem(som, 6)
end

-- confetti bursts: sound bursts played in sequence
local function tocarFogoIdx(idx, volume, velocidade)
	local som = sonsFogos[idx]:Clone()
	som.Volume = volume
	som.PlaybackSpeed = velocidade
	som.Parent = SoundService
	som:Play()
	game:GetService("Debris"):AddItem(som, 6)
end
-- FireworkSpark + firework_fly: "fly" is the rising hiss (0.6 s) and "spark" is the crackling burst
local function explosoes()
	for i = 0, 0 do -- plays once (change the 0 to 1 to play twice)
		local atraso = i * 0.2
		local tom = 0.92 + math.random() * 0.2
		task.delay(atraso, function() tocarFogoIdx(2, 0.17, tom) end)
		task.delay(atraso + 0.5, function() tocarFogoIdx(1, 0.2, tom) end)
	end
end

-- rebirth effect
renascidoEvent.OnClientEvent:Connect(function(novoMultiplicador, quantidade)
	confete()
	explosoes()
	bannerId += 1
	local meu = bannerId
	mostrarBanner(bannerRen)
	bannerRen.Text = "REBIRTH (" .. tostring(quantidade or player:GetAttribute("Renascimentos") or 1) .. ")"
	-- size follows the screen (same scale as the bottom panel)
	escalaRen.Scale = 0.4 * escala.Scale
	TweenService:Create(escalaRen, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = escala.Scale }):Play()
	task.delay(1.5, function()
		if bannerId == meu then apagarBanner(bannerRen) end
	end)
	task.delay(2.0, function()
		if bannerId == meu then
			bannerRen.Text = ""
		end
	end)
end)

-- sway of the auto clicker buttons: they sway TOGETHER, rotating smoothly from side to side
-- (back and forth, ~4.5°, one cycle every 0.6 s). While the auto clicker is ON,
-- its button stops swaying.
do
	local RunService = game:GetService("RunService")
	local PERIODO = 0.6
	local ANGULO = 4.5
	local t0 = os.clock()
	RunService.RenderStepped:Connect(function()
		local rot = math.sin((os.clock() - t0) / PERIODO * math.pi * 2) * ANGULO
		local tRGB = os.clock()
		gradTxtOP1.Color = corRGB(tRGB)
		gradTxtOP2.Color = corRGB(tRGB)
		local temOP = player:GetAttribute("TemAutoCliqueOP") == true
		-- OP owners: the OP button stays still (and the bottom one is hidden). Otherwise the bottom one stops while on
		botaoOP.Rotation = temOP and 0 or rot
		botaoAuto.Rotation = (player:GetAttribute("AutoClique") == true or segundosParaLiberar() > 0) and 0 or rot
		-- rebirth-ready button (100%): pulses (0.9 s cycle: rest, grow ~9.5%, return)
		-- OP button shine: every 1.57 s a stripe takes 0.6 s to cross the button from left to right
		local tb = (os.clock() - t0) % 1.565
		if tb < 0.6 then
			gradBrilho.Offset = Vector2.new(-0.7 + 1.4 * (tb / 0.6), 0)
		else
			gradBrilho.Offset = Vector2.new(-2, 0)
		end
		if renascimentoPronto then
			local fase = ((os.clock() - t0) % 0.9) / 0.9
			local v = fase < 1 / 3 and 0 or math.sin(math.pi * (fase - 1 / 3) / (2 / 3))
			escalaBotaoRenasc.Scale = (1 + 0.095 * v) * hoverRenasc.Value * 0.9
		else
			escalaBotaoRenasc.Scale = hoverRenasc.Value * 0.9
		end
	end)
end

-- ===== Attack button (bottom right): clicking fires and the button briefly "reloads" =====
do
	local TweenService = game:GetService("TweenService")
	local RS = game:GetService("ReplicatedStorage")
	local TEMPO_RECARGA = 0.3

	local ataqueEvent = Instance.new("BindableEvent")
	ataqueEvent.Name = "AtaqueBotao"
	ataqueEvent.Parent = RS

	local caixa = Instance.new("Frame")
	caixa.Name = "BotaoAtaque"
	caixa.AnchorPoint = Vector2.new(1, 1)
	caixa.Position = UDim2.new(1, -2, 1, -2)
	caixa.Size = UDim2.fromOffset(132, 132)
	caixa.BackgroundTransparency = 1
	caixa.Parent = gui
	local escCaixa = Instance.new("UIScale")
	escCaixa.Parent = caixa
	local function ajustar()
		local cam = workspace.CurrentCamera
		if not cam then return end
		local v = cam.ViewportSize
		escCaixa.Scale = math.clamp(math.min(v.X / 1000, v.Y / 700), 0.6, 1.1)
	end
	ajustar()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustar)
	end

	local b = botao(caixa, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(112, 112), Color3.fromRGB(255, 120, 110), Color3.fromRGB(205, 30, 50))
	b.Name = "Ataque"
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b:SetAttribute("HoverProprio", true)
	local esc = Instance.new("UIScale")
	esc.Parent = b

	-- light border flush with the button edge
	local anel = Instance.new("Frame")
	anel.BackgroundTransparency = 1
	anel.Position = UDim2.fromOffset(2.5, 2.5)
	anel.Size = UDim2.new(1, -5, 1, -5)
	local anelSt = Instance.new("UIStroke")
	anelSt.Thickness = 2.5
	anelSt.Color = Color3.new(1, 1, 1)
	anelSt.Transparency = 0.4
	anelSt.Parent = anel
	local anelC = Instance.new("UICorner")
	anelC.CornerRadius = UDim.new(0, 6)
	anelC.Parent = anel
	anel.Parent = b

	local icone = Instance.new("TextLabel")
	icone.BackgroundTransparency = 1
	icone.AnchorPoint = Vector2.new(0.5, 0.5)
	icone.Position = UDim2.new(0.5, -5, 0, 44)
	icone.Size = UDim2.fromOffset(100, 72)
	icone.Font = Enum.Font.GothamBlack
	icone.Text = "🔫"
	icone.TextSize = 72
	icone.Parent = b
	local nome = texto(b, { texto = "Attack", tamanho = 24, alinhar = Enum.TextXAlignment.Center,
		pos = UDim2.fromOffset(0, 70), tam = UDim2.new(1, 0, 0, 34) })

	-- dark reload layer: starts full and shrinks (the color is revealed from top to bottom)
	local escura = Instance.new("Frame")
	escura.Name = "Recarga"
	escura.BackgroundColor3 = Color3.new(0, 0, 0)
	escura.BackgroundTransparency = 0.35
	escura.AnchorPoint = Vector2.new(0, 1)
	escura.Position = UDim2.fromScale(0, 1)
	escura.Size = UDim2.fromScale(1, 0)
	escura.ZIndex = 20
	escura.Visible = false
	local escC = Instance.new("UICorner")
	escC.CornerRadius = UDim.new(0, 9)
	escC.Parent = escura
	escura.Parent = b

	local passando, apertado = false, false
	local function alvoEscala()
		if apertado then return 0.9 end
		return passando and 1.1 or 1
	end
	local function aplicarEscala(rapido)
		TweenService:Create(esc, TweenInfo.new(rapido and 0.05 or 0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = alvoEscala() }):Play()
	end
	local basePos = b.Position
	b.MouseEnter:Connect(function()
		passando = true
		aplicarEscala()
		TweenService:Create(b, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Position = basePos - UDim2.fromOffset(0, 1.5) }):Play()
	end)
	b.MouseLeave:Connect(function()
		passando = false
		apertado = false
		aplicarEscala()
		TweenService:Create(b, TweenInfo.new(0.1, Enum.EasingStyle.Quad), { Position = basePos }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		apertado = true
		aplicarEscala(true)
	end)
	b.MouseButton1Up:Connect(function()
		apertado = false
		aplicarEscala(true)
	end)

	-- clicking the button = one shot forward (the animation comes from the shot itself, below)
	b.Activated:Connect(function()
		ataqueEvent:Fire()
	end)

	-- ON EVERY SHOT THAT LEAVES THE WEAPON (not on every click):
	-- the button is "pressed" and the dark layer fills and shrinks (reload)
	local animarEvent = RS:WaitForChild("AnimarAtaque")
	local twRecarga
	local idAnim = 0
	animarEvent.Event:Connect(function()
		idAnim += 1
		local meu = idAnim
		-- quick press
		TweenService:Create(esc, TweenInfo.new(0.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.88 }):Play()
		task.delay(0.06, function()
			if meu == idAnim then
				TweenService:Create(esc, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = alvoEscala() }):Play()
			end
		end)
		-- reload: full dark layer that shrinks
		if twRecarga then twRecarga:Cancel() end
		escura.Size = UDim2.fromScale(1, 1)
		escura.Visible = true
		twRecarga = TweenService:Create(escura, TweenInfo.new(TEMPO_RECARGA, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 0) })
		twRecarga.Completed:Connect(function(estado)
			if estado == Enum.PlaybackState.Completed then
				escura.Visible = false
			end
		end)
		twRecarga:Play()
	end)
end
