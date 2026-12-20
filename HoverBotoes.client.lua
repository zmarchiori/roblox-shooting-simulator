-- Hover effect on ANY on-screen button: it grows slightly and "lifts" forward (rises a few pixels).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
local ESCALA = 1.1
local ELEVACAO = 1.5 -- pixels the button rises (very slightly, straight up)
local INFO_ENTRA = TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local INFO_SAI = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local ativos = {} -- buttons currently hovered: [button] = function that undoes the effect

local function visivel(obj)
	local o = obj
	while o and o ~= pg do
		if o:IsA("GuiObject") and not o.Visible then return false end
		if o:IsA("ScreenGui") and not o.Enabled then return false end
		o = o.Parent
	end
	return o ~= nil
end

local function ligar(b)
	if not (b:IsA("TextButton") or b:IsA("ImageButton")) then return end
	if b:GetAttribute("HoverProprio") or b:GetAttribute("HoverLigado") then return end
	b:SetAttribute("HoverLigado", true)

	task.wait(0.3) -- wait for the script that created the button to finish building its children
	if not b.Parent then return end

	local mult = b:FindFirstChild("HoverMult") -- NumberValue (for buttons that already have an animated scale)
	local esc
	if not mult then
		if b:FindFirstChildWhichIsA("UIScale") then return end
		esc = Instance.new("UIScale")
		esc.Name = "HoverScale"
		esc.Parent = b
	end

	-- the button grows from its center: switch the anchor point to the middle without changing where it appears
	local ap = b.AnchorPoint
	if ap.X ~= 0.5 or ap.Y ~= 0.5 then
		local dx, dy = 0.5 - ap.X, 0.5 - ap.Y
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = b.Position + UDim2.new(b.Size.X.Scale * dx, b.Size.X.Offset * dx, b.Size.Y.Scale * dy, b.Size.Y.Offset * dy)
	end

	local basePos
	local function entrar()
		if ativos[b] then return end
		basePos = b.Position
		if mult then
			TweenService:Create(mult, INFO_ENTRA, { Value = ESCALA }):Play()
		else
			TweenService:Create(esc, INFO_ENTRA, { Scale = ESCALA }):Play()
		end
		if not b:GetAttribute("SemElevar") then
			TweenService:Create(b, INFO_SAI, { Position = basePos - UDim2.fromOffset(0, ELEVACAO) }):Play()
		end
		ativos[b] = function()
			if mult then
				TweenService:Create(mult, INFO_SAI, { Value = 1 }):Play()
			else
				TweenService:Create(esc, INFO_SAI, { Scale = 1 }):Play()
			end
			if not b:GetAttribute("SemElevar") and basePos then
				TweenService:Create(b, INFO_SAI, { Position = basePos }):Play()
			end
		end
	end
	local function sair()
		local f = ativos[b]
		if f then
			ativos[b] = nil
			f()
		end
	end
	b.MouseEnter:Connect(function()
		if b.Active or b:IsA("GuiButton") then entrar() end
	end)
	b.MouseLeave:Connect(sair)
end

for _, d in ipairs(pg:GetDescendants()) do task.spawn(ligar, d) end
pg.DescendantAdded:Connect(function(d) task.spawn(ligar, d) end)

-- if the button disappears (window closed) while hovered, MouseLeave may not fire: undo the effect
task.spawn(function()
	while true do
		task.wait(0.15)
		for b, f in pairs(ativos) do
			if not b.Parent or not visivel(b) then
				ativos[b] = nil
				f()
			end
		end
	end
end)
