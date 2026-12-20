-- Messages starting with "/" are never shown to other players in chat.
-- Valid admin commands are already hidden by Roblox itself; this also guarantees
-- that a mistyped command (e.g. "/levle 50") is never displayed to anyone.
local TextChatService = game:GetService("TextChatService")

local function proteger(canal)
	if not canal:IsA("TextChannel") then return end
	canal.ShouldDeliverCallback = function(mensagem)
		return not string.match(mensagem.Text or "", "^%s*/")
	end
end

local canais = TextChatService:WaitForChild("TextChannels", 30)
if canais then
	for _, c in ipairs(canais:GetChildren()) do proteger(c) end
	canais.ChildAdded:Connect(proteger)
end
