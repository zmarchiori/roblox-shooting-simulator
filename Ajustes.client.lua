-- Settings: a button at the top of the screen opens a window to toggle and adjust the volume
-- of sound effects and music.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local FONTE = Enum.Font.GothamBlack

-- ===== sound groups =====
local grupoMusica = SoundService:WaitForChild("Musica", 20) -- created by the music script
if not grupoMusica then
	grupoMusica = Instance.new("SoundGroup")
	grupoMusica.Name = "Musica"
	grupoMusica.Parent = SoundService
end
local grupoEfeitos = Instance.new("SoundGroup")
grupoEfeitos.Name = "Efeitos"
grupoEfeitos.Parent = SoundService

-- every non-music sound goes to the effects group (shot, number, level up, rebirth, footsteps...)
local function classificar(s)
	if s:IsA("Sound") and s.SoundGroup == nil then
		s.SoundGroup = grupoEfeitos
	end
end
for _, d in ipairs(SoundService:GetChildren()) do classificar(d) end
SoundService.ChildAdded:Connect(classificar)
local function ligarPersonagem(char)
	for _, d in ipairs(char:GetDescendants()) do classificar(d) end
	char.DescendantAdded:Connect(classificar)
end
if player.Character then ligarPersonagem(player.Character) end
player.CharacterAdded:Connect(ligarPersonagem)

-- ===== state =====
local estado = {
	efeitos = { ligado = true, volume = 1 },
	musica = { ligado = true, volume = 1 },
}
local function aplicar()
	grupoEfeitos.Volume = estado.efeitos.ligado and estado.efeitos.volume or 0
	grupoMusica.Volume = estado.musica.ligado and estado.musica.volume or 0
end
-- mute everything until the saved settings arrive from the server (prevents music from playing too early)
grupoEfeitos.Volume = 0
grupoMusica.Volume = 0
do
	local t0 = os.clock()
	while not player:GetAttribute("AjustesProntos") and os.clock() - t0 < 10 do
		task.wait(0.1)
	end
	if player:GetAttribute("AjEfeitosOn") == false then estado.efeitos.ligado = false end
	if player:GetAttribute("AjMusicaOn") == false then estado.musica.ligado = false end
	estado.efeitos.volume = player:GetAttribute("AjEfeitosVol") or 1
	estado.musica.volume = player:GetAttribute("AjMusicaVol") or 1
end
aplicar()

local eventoSalvar = game:GetService("ReplicatedStorage"):WaitForChild("SalvarAjustes", 10)
local envioId = 0
local function salvarAjustes()
	if not eventoSalvar then return end
	envioId += 1
	local meu = envioId
	task.delay(0.4, function()
		if meu ~= envioId then return end
		eventoSalvar:FireServer(estado.efeitos.ligado, estado.efeitos.volume, estado.musica.ligado, estado.musica.volume)
	end)
end

-- ===== UI =====
local gui = Instance.new("ScreenGui")
gui.Name = "Ajustes"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true -- starts at the true top edge of the screen
gui.DisplayOrder = 20
gui.Parent = pg

local function cantos(o, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = o
end
local function borda(o, cor, esp)
	local s = Instance.new("UIStroke")
	s.Color = cor
	s.Thickness = esp
	s.Parent = o
	return s
end
local function rotulo(pai, texto, tam, pos, tamanho, alinhar)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONTE
	l.Text = texto
	l.TextSize = tam
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextXAlignment = alinhar or Enum.TextXAlignment.Left
	l.Position = pos
	l.Size = tamanho
	borda(l, Color3.fromRGB(10, 14, 28), 2).LineJoinMode = Enum.LineJoinMode.Round
	l.Parent = pai
	return l
end

-- settings button (top-right): gear icon and label only, no box
local botao = Instance.new("TextButton")
botao.Name = "BotaoConfig"
botao.Text = ""
botao.AutoButtonColor = false
botao.BackgroundTransparency = 1
botao.AnchorPoint = Vector2.new(1, 0)
botao.Position = UDim2.new(1, 4, 0, 0)
botao.Size = UDim2.fromOffset(96, 84)
botao.Parent = gui
local engrenagem = Instance.new("TextLabel")
engrenagem.BackgroundTransparency = 1
engrenagem.AnchorPoint = Vector2.new(0.5, 0)
engrenagem.Position = UDim2.new(0.5, 0, 0, 0)
engrenagem.Size = UDim2.fromOffset(80, 58)
engrenagem.Font = FONTE
engrenagem.Text = "⚙️"
engrenagem.TextSize = 54
engrenagem.Parent = botao
borda(engrenagem, Color3.fromRGB(8, 10, 22), 3).LineJoinMode = Enum.LineJoinMode.Round
rotulo(botao, "Settings", 20, UDim2.fromOffset(0, 50), UDim2.new(1, 0, 0, 26), Enum.TextXAlignment.Center)

-- window
local janela = Instance.new("Frame")
janela.Name = "JanelaConfig"
janela.AnchorPoint = Vector2.new(0.5, 0.5)
janela.Position = UDim2.fromScale(0.5, 0.42)
janela.Size = UDim2.fromOffset(460, 372)
janela.BackgroundColor3 = Color3.fromRGB(20, 27, 48)
janela.Active = true -- prevents clicks from passing through and firing a shot
janela.Visible = false
janela.Parent = gui
cantos(janela, 16)
borda(janela, Color3.fromRGB(8, 10, 22), 4)
local escJanela = Instance.new("UIScale")
escJanela.Parent = janela

local topo = Instance.new("Frame")
topo.Size = UDim2.new(1, 0, 0, 62)
topo.BackgroundColor3 = Color3.new(1, 1, 1)
topo.Parent = janela
cantos(topo, 16)
local gt = Instance.new("UIGradient")
gt.Rotation = 0
gt.Color = ColorSequence.new(Color3.fromRGB(40, 190, 170), Color3.fromRGB(35, 120, 190))
gt.Parent = topo
rotulo(topo, "⚙️  Settings", 30, UDim2.fromOffset(20, 8), UDim2.new(1, -90, 0, 46))

local fechar = Instance.new("TextButton")
fechar.Text = "X"
fechar.Font = FONTE
fechar.TextSize = 24
fechar.TextColor3 = Color3.new(1, 1, 1)
fechar.AutoButtonColor = false
fechar.BackgroundColor3 = Color3.fromRGB(225, 70, 80)
fechar.AnchorPoint = Vector2.new(1, 0.5)
fechar.Position = UDim2.new(1, -12, 0.5, 0)
fechar.Size = UDim2.fromOffset(42, 42)
fechar.Parent = topo
cantos(fechar, 10)
borda(fechar, Color3.fromRGB(8, 10, 22), 3)

local COR_LIGADO = Color3.fromRGB(70, 210, 110)
local COR_DESLIGADO = Color3.fromRGB(110, 118, 140)
local COR_BARRA = Color3.fromRGB(60, 205, 235)

local function criarLinha(y, titulo, chave)
	local linha = Instance.new("Frame")
	linha.Position = UDim2.fromOffset(18, y)
	linha.Size = UDim2.new(1, -36, 0, 106)
	linha.BackgroundColor3 = Color3.fromRGB(30, 39, 66)
	linha.Parent = janela
	cantos(linha, 12)

	rotulo(linha, titulo, 24, UDim2.fromOffset(16, 8), UDim2.fromOffset(240, 36))

	-- toggle switch (on/off)
	local trilho = Instance.new("TextButton")
	trilho.Text = ""
	trilho.AutoButtonColor = false
	trilho.AnchorPoint = Vector2.new(1, 0)
	trilho.Position = UDim2.new(1, -16, 0, 10)
	trilho.Size = UDim2.fromOffset(84, 34)
	trilho.BackgroundColor3 = COR_LIGADO
	trilho.Parent = linha
	cantos(trilho, 17)
	borda(trilho, Color3.fromRGB(8, 10, 22), 3)
	local bolinha = Instance.new("Frame")
	bolinha.AnchorPoint = Vector2.new(0, 0.5)
	bolinha.Position = UDim2.new(1, -30, 0.5, 0)
	bolinha.Size = UDim2.fromOffset(24, 24)
	bolinha.BackgroundColor3 = Color3.new(1, 1, 1)
	bolinha.Parent = trilho
	cantos(bolinha, 12)
	local txtEstado = Instance.new("TextLabel")
	txtEstado.BackgroundTransparency = 1
	txtEstado.Font = FONTE
	txtEstado.TextSize = 15
	txtEstado.TextColor3 = Color3.new(1, 1, 1)
	txtEstado.Text = "ON"
	txtEstado.Position = UDim2.fromOffset(8, 0)
	txtEstado.Size = UDim2.fromOffset(40, 34)
	txtEstado.Parent = trilho

	-- volume control
	rotulo(linha, "Volume", 18, UDim2.fromOffset(16, 62), UDim2.fromOffset(80, 28))
	local pista = Instance.new("Frame")
	pista.Position = UDim2.fromOffset(104, 68)
	pista.Size = UDim2.new(1, -214, 0, 16)
	pista.BackgroundColor3 = Color3.fromRGB(12, 16, 32)
	pista.Parent = linha
	cantos(pista, 8)
	local cheio = Instance.new("Frame")
	cheio.Size = UDim2.fromScale(1, 1)
	cheio.BackgroundColor3 = COR_BARRA
	cheio.Parent = pista
	cantos(cheio, 8)
	local botaoVol = Instance.new("Frame")
	botaoVol.AnchorPoint = Vector2.new(0.5, 0.5)
	botaoVol.Position = UDim2.fromScale(1, 0.5)
	botaoVol.Size = UDim2.fromOffset(26, 26)
	botaoVol.BackgroundColor3 = Color3.new(1, 1, 1)
	botaoVol.Parent = pista
	cantos(botaoVol, 13)
	borda(botaoVol, Color3.fromRGB(8, 10, 22), 3)
	local pct = rotulo(linha, "100%", 18, UDim2.new(1, -96, 0, 62), UDim2.fromOffset(80, 28), Enum.TextXAlignment.Right)

	local function desenhar()
		local e = estado[chave]
		local f = e.volume
		cheio.Size = UDim2.fromScale(f, 1)
		botaoVol.Position = UDim2.fromScale(f, 0.5)
		pct.Text = math.floor(f * 100 + 0.5) .. "%"
		trilho.BackgroundColor3 = e.ligado and COR_LIGADO or COR_DESLIGADO
		TweenService:Create(bolinha, TweenInfo.new(0.12), {
			Position = e.ligado and UDim2.new(1, -30, 0.5, 0) or UDim2.new(0, 6, 0.5, 0),
		}):Play()
		txtEstado.Text = e.ligado and "ON" or "OFF"
		txtEstado.Position = e.ligado and UDim2.fromOffset(8, 0) or UDim2.fromOffset(36, 0)
		cheio.BackgroundColor3 = e.ligado and COR_BARRA or COR_DESLIGADO
		aplicar()
	end

	trilho.Activated:Connect(function()
		estado[chave].ligado = not estado[chave].ligado
		desenhar()
		salvarAjustes()
	end)

	-- slider dragging
	local arrastando = false
	local function mover(x)
		local f = math.clamp((x - pista.AbsolutePosition.X) / math.max(pista.AbsoluteSize.X, 1), 0, 1)
		estado[chave].volume = f
		if f > 0 and not estado[chave].ligado then estado[chave].ligado = true end
		desenhar()
	end
	local function comecar(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			arrastando = true
			mover(input.Position.X)
		end
	end
	pista.InputBegan:Connect(comecar)
	botaoVol.InputBegan:Connect(comecar)
	UserInputService.InputChanged:Connect(function(input)
		if arrastando and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			mover(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if arrastando then salvarAjustes() end
			arrastando = false
		end
	end)
	desenhar()
end

criarLinha(78, "Sound Effects", "efeitos")
criarLinha(196, "Music", "musica")
-- currently playing track
local tocando = Instance.new("Frame")
tocando.Position = UDim2.fromOffset(18, 312)
tocando.Size = UDim2.new(1, -36, 0, 44)
tocando.BackgroundColor3 = Color3.fromRGB(30, 39, 66)
tocando.Parent = janela
cantos(tocando, 12)
local lblTocando = rotulo(tocando, "🎵 Now Playing: -", 18, UDim2.fromOffset(14, 0), UDim2.new(1, -28, 1, 0))
lblTocando.TextTruncate = Enum.TextTruncate.AtEnd
task.spawn(function()
	while true do
		local nome = nil
		for _, snd in ipairs(SoundService:GetChildren()) do
			if snd:IsA("Sound") and snd.Name:sub(1, 7) == "Musica_" and snd.IsPlaying then
				nome = snd.Name:sub(8)
				break
			end
		end
		lblTocando.Text = "🎵 Now Playing: " .. (nome or "-")
		task.wait(1)
	end
end)

-- open/close
local aberta = false
local function abrir(v)
	aberta = v
	janela.Visible = v
end
botao.Activated:Connect(function() abrir(not aberta) end)
fechar.Activated:Connect(function() abrir(false) end)

-- scale proportionally to the screen
local function ajustar()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local v = cam.ViewportSize
	escJanela.Scale = math.clamp(math.min(v.X / 700, v.Y / 480), 0.5, 1.1)
end
ajustar()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustar)
end
