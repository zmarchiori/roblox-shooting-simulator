local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local tiroEvent = ReplicatedStorage:WaitForChild("TiroAcertou")
local pontoEvent = ReplicatedStorage:WaitForChild("PontoGanho")
local autoEvent = ReplicatedStorage:WaitForChild("TiroAutomatico")
local autoCliqueEvent = ReplicatedStorage:WaitForChild("AutoClique")
local pedirRenascimentoEvent = ReplicatedStorage:WaitForChild("PedirRenascimento")
local alternarRenascAutoEvent = ReplicatedStorage:WaitForChild("AlternarRenascimentoAuto")
local renascidoEvent = ReplicatedStorage:WaitForChild("Renascido")

local NOME_ARMA = "ARMA INICIAL - (tool)"
local COOLDOWN_SERVIDOR = 0.1 -- slightly lower than the client cooldown (0.125) so valid shots are not rejected
local INTERVALO_AUTO_PADRAO = 0.5 -- auto-fire interval for a zone that does not define "IntervaloAuto"
local INTERVALO_AUTOCLIQUE_OP = 0.25 -- OP Auto Clicker owners click twice as often
local INTERVALO_AUTOCLIQUE = 0.5 -- free auto clicker interval (seconds between clicks)
local TEMPO_LIBERAR_AUTOCLIQUE = 210 -- the free auto clicker unlocks after this much playtime (seconds)

-- XP required to go from level N to N+1 (tune difficulty here)
local function xpNecessario(nivel)
	return math.floor(25 * 1.35 ^ (nivel - 1))
end

local ultimoTiro = {}
local zonaAtual = {}
local proximoAuto = {}
local proximoAutoClique = {}

-- ===== REBIRTH: rules (tunable) =====
local BONUS_RENASCIMENTO = 1 -- multiplier gained per rebirth (1 = x1, x2, x3... | 0.5 = x1, x1.5, x2...)
local NIVEL_BASE_RENASCER = 10 -- level required for the first rebirth
local NIVEL_POR_RENASCIMENTO = 3 -- additional level required per rebirth already done

local function nivelParaRenascer(renascimentos)
	return NIVEL_BASE_RENASCER + NIVEL_POR_RENASCIMENTO * renascimentos
end

local function multiplicadorRenascimento(renascimentos)
	return 1 + BONUS_RENASCIMENTO * renascimentos
end

-- Publishes the values read by the on-screen HUD
local function publicarRenascimento(player)
	local r = player:GetAttribute("Renascimentos") or 0
	player:SetAttribute("NivelParaRenascer", nivelParaRenascer(r))
	player:SetAttribute("MultiplicadorRenascimento", multiplicadorRenascimento(r))
	player:SetAttribute("MultiplicadorRenascimentoProximo", multiplicadorRenascimento(r + 1))
	-- total click multiplier (currently comes only from rebirths)
	player:SetAttribute("MultiplicadorClique", multiplicadorRenascimento(r))
end

-- ===== SAVE / LOAD PROGRESS (DataStore) =====
-- Saves: Power, Level, XP, Rebirths. To persist additional fields,
-- add them to "montarDados" and to the loading block in "configurarJogador".
local DataStoreService = game:GetService("DataStoreService")
local NOME_LOJA = "DadosJogador_v1" -- changing this name resets every player's data
local okLoja, lojaDados = pcall(function()
	return DataStoreService:GetDataStore(NOME_LOJA)
end)
if not okLoja then
	warn("[Data] DataStore unavailable (publish the place and enable Studio access to API services). Progress will not be saved: " .. tostring(lojaDados))
	lojaDados = nil
end
local INTERVALO_AUTOSAVE = 60 -- seconds

local carregado = {} -- only players whose data loaded successfully are saved (prevents overwriting progress after an error)
local salvando = {}

local function chaveDe(player)
	return "Jogador_" .. player.UserId
end

local function numeroOk(v, minimo)
	return typeof(v) == "number" and v == v and v ~= math.huge and v >= minimo
end

local function carregarDados(player)
	if not lojaDados then
		return false, nil
	end
	for tentativa = 1, 3 do
		local ok, resultado = pcall(function()
			return lojaDados:GetAsync(chaveDe(player))
		end)
		if ok then
			return true, resultado
		end
		warn("[Data] Failed to load " .. player.Name .. " (attempt " .. tentativa .. "): " .. tostring(resultado))
		task.wait(1.5 * tentativa)
		if not player.Parent then
			break
		end
	end
	return false, nil
end

local function montarDados(player)
	local ls = player:FindFirstChild("leaderstats")
	local poder = ls and ls:FindFirstChild("Power")
	return {
		Versao = 1,
		Power = poder and poder.Value or 0,
		Nivel = player:GetAttribute("Nivel") or 1,
		XP = player:GetAttribute("XP") or 0,
		Renascimentos = player:GetAttribute("Renascimentos") or 0,
		AjEfeitosOn = player:GetAttribute("AjEfeitosOn") ~= false,
		AjEfeitosVol = player:GetAttribute("AjEfeitosVol") or 1,
		AjMusicaOn = player:GetAttribute("AjMusicaOn") ~= false,
		AjMusicaVol = player:GetAttribute("AjMusicaVol") or 1,
	}
end

local function salvarDados(player)
	if not lojaDados or not carregado[player] or salvando[player] then
		return
	end
	salvando[player] = true
	local dados = montarDados(player)
	local ok, erro
	for tentativa = 1, 3 do
		ok, erro = pcall(function()
			lojaDados:UpdateAsync(chaveDe(player), function()
				return dados
			end)
		end)
		if ok then
			break
		end
		warn("[Data] Failed to save " .. player.Name .. " (attempt " .. tentativa .. "): " .. tostring(erro))
		task.wait(1.5)
	end
	salvando[player] = nil
end

-- ===== Player joins =====
local function equiparArma(player, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local backpack = player:WaitForChild("Backpack", 10)
	local arma = backpack and backpack:WaitForChild(NOME_ARMA, 10)
	if humanoid and arma then
		humanoid:EquipTool(arma)
	end
end

local function configurarJogador(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	-- NumberValue supports decimals such as 1.5
	local poder = Instance.new("NumberValue")
	poder.Name = "Power"
	poder.Value = 0
	poder.Parent = leaderstats

	-- Values read by the HUD
	player:SetAttribute("Nivel", 1)
	player:SetAttribute("XP", 0)
	player:SetAttribute("XPNecessario", xpNecessario(1))
	player:SetAttribute("Renascimentos", 0)
	player:SetAttribute("TemRenascimentoAuto", false) -- becomes true when the Robux pass is granted
	player:SetAttribute("RenascimentoAuto", false)
	player:SetAttribute("AutoClique", false)
	player:SetAttribute("AutoCliqueLiberaEm", workspace:GetServerTimeNow() + TEMPO_LIBERAR_AUTOCLIQUE) -- server time at which the free auto clicker unlocks

	-- load saved progress
	local ok, dados = carregarDados(player)
	if not player.Parent then
		return
	end
	if ok then
		if typeof(dados) == "table" then
			if numeroOk(dados.Power, 0) then
				poder.Value = dados.Power
			end
			local nivel = numeroOk(dados.Nivel, 1) and math.floor(dados.Nivel) or 1
			player:SetAttribute("Nivel", nivel)
			player:SetAttribute("XPNecessario", xpNecessario(nivel))
			if numeroOk(dados.XP, 0) then
				player:SetAttribute("XP", dados.XP)
			end
			if numeroOk(dados.Renascimentos, 0) then
				player:SetAttribute("Renascimentos", math.floor(dados.Renascimentos))
			end
			-- audio settings chosen by the player
			if typeof(dados.AjEfeitosOn) == "boolean" then player:SetAttribute("AjEfeitosOn", dados.AjEfeitosOn) end
			if typeof(dados.AjMusicaOn) == "boolean" then player:SetAttribute("AjMusicaOn", dados.AjMusicaOn) end
			if numeroOk(dados.AjEfeitosVol, 0) then player:SetAttribute("AjEfeitosVol", math.clamp(dados.AjEfeitosVol, 0, 1)) end
			if numeroOk(dados.AjMusicaVol, 0) then player:SetAttribute("AjMusicaVol", math.clamp(dados.AjMusicaVol, 0, 1)) end
		end
		carregado[player] = true
	else
		warn("[Data] Could not load progress for " .. player.Name .. ". Progress from this session will NOT be saved.")
	end
	publicarRenascimento(player)
	player:SetAttribute("AjustesProntos", true) -- the client may now read the audio settings
	-- tells the client that saved data has loaded (so "Level Up" is not shown on join).
	-- The short delay ensures the loaded level reaches the client BEFORE this flag, so it never counts as a level-up.
	task.delay(1.5, function()
		if player.Parent then
			player:SetAttribute("DadosProntos", true)
		end
	end)

	player.CharacterAdded:Connect(function(character)
		equiparArma(player, character)
	end)
	if player.Character then
		task.spawn(equiparArma, player, player.Character)
	end
end

Players.PlayerAdded:Connect(configurarJogador)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(configurarJogador, player)
end

Players.PlayerRemoving:Connect(function(player)
	salvarDados(player)
	carregado[player] = nil
	salvando[player] = nil
	ultimoTiro[player] = nil
	zonaAtual[player] = nil
	proximoAuto[player] = nil
	proximoAutoClique[player] = nil
end)

-- ===== Stand zones =====
-- Each zone is a Part tagged "ZonaStand" with a "Multiplicador" attribute
-- and an ObjectValue "Alvo" pointing to the target that auto-fire hits.
local function dentroDaZona(zona, pos)
	local p = zona.CFrame:PointToObjectSpace(pos)
	local s = zona.Size
	return math.abs(p.X) <= s.X / 2 and math.abs(p.Z) <= s.Z / 2 and p.Y > -4 and p.Y < 12
end

local function zonaNaPosicao(pos)
	for _, zona in ipairs(CollectionService:GetTagged("ZonaStand")) do
		if zona:IsA("BasePart") and dentroDaZona(zona, pos) then
			return zona
		end
	end
	return nil
end

-- A zone applies only if the player has the rebirths it requires (attribute "RenascimentosNecessarios").
-- Players without them may stay inside, but get no multiplier and no auto-fire.
local function zonaLiberada(player, zona)
	if not zona then
		return nil
	end
	local necessarios = zona:GetAttribute("RenascimentosNecessarios")
	if typeof(necessarios) == "number" and (player:GetAttribute("Renascimentos") or 0) < necessarios then
		return nil
	end
	return zona
end

local function multiplicadorDa(zona)
	local m = zona and zona:GetAttribute("Multiplicador")
	if typeof(m) == "number" and m > 0 then
		return m
	end
	return 1
end

local function raizDoPersonagem(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local raiz = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and raiz and humanoid.Health > 0 then
		return raiz
	end
	return nil
end

local function obterPoder(player)
	local ls = player:FindFirstChild("leaderstats")
	return ls and ls:FindFirstChild("Power")
end

-- ===== Power + XP gain =====
-- gain = 1 x player click multiplier x zone multiplier (if inside one)
local function aplicarGanho(player, multZona)
	local poder = obterPoder(player)
	if not poder then
		return 0
	end

	local multClique = player:GetAttribute("MultiplicadorClique")
	if typeof(multClique) ~= "number" or multClique <= 0 then
		multClique = 1
	end
	local ganho = 1 * multClique * multZona
	poder.Value += ganho

	-- XP increases together with Power; exceeding the requirement raises the level
	local nivel = player:GetAttribute("Nivel") or 1
	local xp = (player:GetAttribute("XP") or 0) + ganho
	local necessario = xpNecessario(nivel)
	while xp >= necessario do
		xp -= necessario
		nivel += 1
		necessario = xpNecessario(nivel)
	end
	player:SetAttribute("XPNecessario", necessario)
	player:SetAttribute("XP", xp)
	player:SetAttribute("Nivel", nivel)

	return ganho
end

-- Rebirth: resets Power, level and XP; adds +1 rebirth and raises the multiplier
local function renascer(player, ignorarNivel)
	local poder = obterPoder(player)
	if not poder then
		return false
	end
	local r = player:GetAttribute("Renascimentos") or 0
	local nivel = player:GetAttribute("Nivel") or 1
	if not ignorarNivel and nivel < nivelParaRenascer(r) then
		return false
	end

	poder.Value = 0
	player:SetAttribute("XPNecessario", xpNecessario(1))
	player:SetAttribute("XP", 0)
	player:SetAttribute("Nivel", 1)

	r += 1
	player:SetAttribute("Renascimentos", r)
	publicarRenascimento(player)
	renascidoEvent:FireClient(player, multiplicadorRenascimento(r), r)
	return true
end

-- Checks every 0.1 s: zone auto-fire + auto clicker
task.spawn(function()
	while true do
		task.wait(0.1)
		local agora = os.clock()
		for _, player in ipairs(Players:GetPlayers()) do
			local raiz = raizDoPersonagem(player)
			local zona = raiz and zonaLiberada(player, zonaNaPosicao(raiz.Position))
			player:SetAttribute("MultiplicadorZona", zona and multiplicadorDa(zona) or nil)

			if zona ~= zonaAtual[player] then
				zonaAtual[player] = zona
				proximoAuto[player] = zona and (agora + 0.3) or nil
			end

			-- auto-fire (only inside a stand zone)
			if zona and agora >= (proximoAuto[player] or 0) then
				local alvoObj = zona:FindFirstChild("Alvo")
				local alvo = alvoObj and alvoObj.Value
				if alvo and obterPoder(player) then
					local intervalo = zona:GetAttribute("IntervaloAuto")
					if typeof(intervalo) ~= "number" or intervalo <= 0 then
						intervalo = INTERVALO_AUTO_PADRAO
					end
					proximoAuto[player] = agora + intervalo

					local ganho = aplicarGanho(player, multiplicadorDa(zona))
					local cf = alvo:IsA("Model") and alvo:GetBoundingBox() or alvo.CFrame
					local pontoAlvo = cf.Position
					-- aim at the target center (the yellow circle) if the target stores that point
					local off = alvo:GetAttribute("OffsetAcerto")
					local parteAlvo = alvo:IsA("Model") and alvo:FindFirstChildWhichIsA("BasePart", true) or alvo
					if typeof(off) == "Vector3" and parteAlvo then
						pontoAlvo = parteAlvo.CFrame:PointToWorldSpace(off)
					end
					autoEvent:FireClient(player, pontoAlvo)
					pontoEvent:FireClient(player, ganho, ganho > 1, 0)
				end
			end

			-- auto rebirth (only for players with the pass who left it enabled)
			if player:GetAttribute("TemRenascimentoAuto") == true and player:GetAttribute("RenascimentoAuto") == true then
				renascer(player, false)
			end

			-- auto clicker (no shot animation, only Power increasing)
			if raiz and player:GetAttribute("AutoClique") == true and agora >= (proximoAutoClique[player] or 0) then
				proximoAutoClique[player] = agora + (player:GetAttribute("TemAutoCliqueOP") == true and INTERVALO_AUTOCLIQUE_OP or INTERVALO_AUTOCLIQUE)
				local ganho = aplicarGanho(player, multiplicadorDa(zona))
				pontoEvent:FireClient(player, ganho, ganho > 1, 0)
			end
		end
	end
end)

-- ===== Rebirth request =====
-- The server validates the level; a rebirth is not possible without the required level.
-- (The "ignorarNivel" parameter of renascer() is never accepted from a client request.)
pedirRenascimentoEvent.OnServerEvent:Connect(function(player)
	renascer(player, false)
end)

alternarRenascAutoEvent.OnServerEvent:Connect(function(player, ligado)
	if typeof(ligado) ~= "boolean" or player:GetAttribute("TemRenascimentoAuto") ~= true then
		return
	end
	player:SetAttribute("RenascimentoAuto", ligado)
end)

-- ===== Toggle auto clicker =====
autoCliqueEvent.OnServerEvent:Connect(function(player, ligado)
	if typeof(ligado) ~= "boolean" then
		return
	end
	-- the free button stays locked until the timer ends (OP owners do not wait)
	if ligado and player:GetAttribute("TemAutoCliqueOP") ~= true then
		local libera = player:GetAttribute("AutoCliqueLiberaEm")
		if typeof(libera) == "number" and workspace:GetServerTimeNow() < libera then
			return
		end
	end
	player:SetAttribute("AutoClique", ligado)
	if ligado then
		proximoAutoClique[player] = os.clock() + 0.3
	end
end)

-- ===== Player click =====
-- The zone multiplier applies if the player is INSIDE the zone (it does not depend on hitting the target).
tiroEvent.OnServerEvent:Connect(function(player, alvoPos, idTiro)
	if typeof(alvoPos) ~= "Vector3" or alvoPos ~= alvoPos then
		return
	end
	if typeof(idTiro) ~= "number" then
		return
	end

	local agora = os.clock()
	if ultimoTiro[player] and agora - ultimoTiro[player] < COOLDOWN_SERVIDOR then
		return
	end

	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local raiz = raizDoPersonagem(player)
	if not tool or not raiz or not obterPoder(player) then
		return
	end
	ultimoTiro[player] = agora

	local ganho = aplicarGanho(player, multiplicadorDa(zonaLiberada(player, zonaNaPosicao(raiz.Position))))
	pontoEvent:FireClient(player, ganho, ganho > 1, idTiro)
end)


-- ===== Autosave and save on server shutdown =====
task.spawn(function()
	while true do
		task.wait(INTERVALO_AUTOSAVE)
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(salvarDados, player)
		end
	end
end)

game:BindToClose(function()
	local pendentes = 0
	for _, player in ipairs(Players:GetPlayers()) do
		pendentes += 1
		task.spawn(function()
			salvarDados(player)
			pendentes -= 1
		end)
	end
	local limite = os.clock() + 20
	while pendentes > 0 and os.clock() < limite do
		task.wait(0.1)
	end
end)


-- ===== ADMIN COMMANDS (owner only) =====
-- Type in chat: /level 500, /rebirth 10, /power 1m, /xp 100, /unlockauto, /op on, /reset
local DONOS = {} -- add the UserId of whoever may use the commands, e.g. { [123456789] = true }. Empty = nobody can use them
local adminEvento = Instance.new("RemoteEvent")
adminEvento.Name = "AdminComando"
adminEvento.Parent = ReplicatedStorage

local SUFIXOS = { k = 1e3, m = 1e6, b = 1e9, t = 1e12, qa = 1e15, qi = 1e18 }
local function lerNumero(texto)
	if typeof(texto) ~= "string" then return nil end
	texto = texto:lower():gsub(",", ""):gsub("%s", "")
	local num, suf = texto:match("^(%-?[%d%.]+)(%a*)$")
	num = tonumber(num)
	if not num then return nil end
	if suf ~= "" then
		if not SUFIXOS[suf] then return nil end
		num = num * SUFIXOS[suf]
	end
	if num ~= num or num == math.huge or num == -math.huge then return nil end
	return num
end

local function definirNivel(player, nivel)
	player:SetAttribute("Nivel", nivel)
	player:SetAttribute("XPNecessario", xpNecessario(nivel))
	player:SetAttribute("XP", 0)
end

adminEvento.OnServerEvent:Connect(function(player, comando, argumento)
	-- the owner check is ALWAYS performed here on the server
	if not DONOS[player.UserId] then
		return
	end
	if typeof(comando) ~= "string" then
		return
	end
	local resposta
	local numero = lerNumero(argumento)

	if comando == "level" and numero then
		local n = math.clamp(math.floor(numero), 1, 1000000)
		definirNivel(player, n)
		resposta = "Level = " .. n
	elseif comando == "rebirth" and numero then
		local n = math.clamp(math.floor(numero), 0, 100000)
		player:SetAttribute("Renascimentos", n)
		publicarRenascimento(player)
		resposta = "Rebirths = " .. n
	elseif comando == "power" and numero then
		local poder = obterPoder(player)
		if poder then
			poder.Value = math.clamp(numero, 0, 1e300)
			resposta = "Power = " .. tostring(poder.Value)
		end
	elseif comando == "xp" and numero then
		player:SetAttribute("XP", math.max(0, numero))
		resposta = "XP = " .. numero
	elseif comando == "unlockauto" then
		player:SetAttribute("AutoCliqueLiberaEm", workspace:GetServerTimeNow() - 1)
		resposta = "Free Auto Clicker unlocked"
	elseif comando == "op" then
		local ligado = tostring(argumento):lower() ~= "off"
		player:SetAttribute("TemAutoCliqueOP", ligado)
		resposta = "OP Auto Clicker = " .. (ligado and "ON" or "OFF")
	elseif comando == "reset" then
		definirNivel(player, 1)
		player:SetAttribute("Renascimentos", 0)
		publicarRenascimento(player)
		local poder = obterPoder(player)
		if poder then poder.Value = 0 end
		resposta = "Progress reset"
	end

	adminEvento:FireClient(player, resposta or "Invalid command or value")
end)


-- ===== Audio settings (saved with progress) =====
do
	local RS = game:GetService("ReplicatedStorage")
	local ev = Instance.new("RemoteEvent")
	ev.Name = "SalvarAjustes"
	ev.Parent = RS
	ev.OnServerEvent:Connect(function(player, efOn, efVol, muOn, muVol)
		if typeof(efOn) ~= "boolean" or typeof(muOn) ~= "boolean" then return end
		if not numeroOk(efVol, 0) or not numeroOk(muVol, 0) then return end
		player:SetAttribute("AjEfeitosOn", efOn)
		player:SetAttribute("AjMusicaOn", muOn)
		player:SetAttribute("AjEfeitosVol", math.clamp(efVol, 0, 1))
		player:SetAttribute("AjMusicaVol", math.clamp(muVol, 0, 1))
	end)
end
