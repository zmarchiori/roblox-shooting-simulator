-- Background music: plays the listed tracks in random order, one after another.
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local VOLUME = 0.09 -- low volume so it does not compete with effects
local MUSICAS = {
	{ nome = "Romantic Promenade", id = "9044701629" },
	{ nome = "Town Talk", id = "1845756489" },
	{ nome = "Happy Adventure", id = "9047876673" },
	{ nome = "Playful Times", id = "9043508814" },
	{ nome = "Cheeky", id = "1840517502" },
	{ nome = "Perky Pinky", id = "1836362394" },
	{ nome = "Weekender", id = "1842768069" },
	{ nome = "Happy Reason", id = "1836270108" },
}

local grupo = Instance.new("SoundGroup")
grupo.Name = "Musica"
grupo.Volume = 1
grupo.Parent = SoundService

local faixas = {}
for _, m in ipairs(MUSICAS) do
	local s = Instance.new("Sound")
	s.Name = "Musica_" .. m.nome
	s.SoundId = "rbxassetid://" .. m.id
	s.Volume = VOLUME
	s.SoundGroup = grupo
	s.Parent = SoundService
	table.insert(faixas, s)
end
task.spawn(function()
	pcall(function() ContentProvider:PreloadAsync(faixas) end)
end)

local ultima
task.wait(2)
while true do
	-- picks a loaded track at random, never repeating the previous one
	local opcoes = {}
	for _, s in ipairs(faixas) do
		if s.IsLoaded and s.TimeLength > 1 and s ~= ultima then table.insert(opcoes, s) end
	end
	if #opcoes == 0 then
		task.wait(3)
	else
		local s = opcoes[math.random(1, #opcoes)]
		ultima = s
		s.TimePosition = 0
		print("[Music] Now playing: " .. s.Name:gsub("^Musica_", ""))
		s:Play()
		s.Ended:Wait()
	end
end
