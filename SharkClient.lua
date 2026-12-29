-- Shark Dentist: cliente (HUD, mira, input, telas) — v3
-- Instalado por Installer.lua em StarterPlayer/StarterPlayerScripts/SharkClient
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local rdir = ReplicatedStorage:WaitForChild("SharkDentist", 60)
if not rdir then return end
local ActionRemote = rdir:WaitForChild("Action")
local StateRemote = rdir:WaitForChild("State")

local TOOLS = {
	{id = "syringe", key = "1", label = "Seringa", col = Color3.fromRGB(90, 200, 255)},
	{id = "mirror", key = "2", label = "Espelho", col = Color3.fromRGB(200, 220, 255)},
	{id = "drill", key = "3", label = "Broca", col = Color3.fromRGB(255, 170, 80)},
	{id = "pliers", key = "4", label = "Alicate", col = Color3.fromRGB(200, 200, 210)},
	{id = "saw", key = "5", label = "Serra", col = Color3.fromRGB(255, 110, 90)},
}
local TOOL_LABEL = {syringe = "Seringa", mirror = "Espelho", drill = "Broca", pliers = "Alicate", saw = "Serra"}
local ISSUE_NAME = {CARIE = "Cárie", TARTARO = "Tártaro", FRATURA = "Dente fraturado", ABSCESS = "Abscesso"}
local ISSUE_NEED = {CARIE = "drill", TARTARO = "saw", FRATURA = "pliers", ABSCESS = "syringe"}

local state = nil
local selectedTool = "drill"

local function clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end
local function lerp(a, b, t)
	return a + (b - a) * t
end

local function mk(class, props, parent)
	local inst = Instance.new(class)
	if props then
		for k, v in pairs(props) do
			if k ~= "Parent" then inst[k] = v end
		end
	end
	if parent then inst.Parent = parent end
	return inst
end

local UI = Enum.Font.SourceSans
local UIB = Enum.Font.SourceSansBold
local UIS = Enum.Font.SourceSansSemibold
local MONO = Enum.Font.Code

-- ============================================================
-- HUD
-- ============================================================
local gui = mk("ScreenGui", {
	Name = "SharkHUD", ResetOnSpawn = false, IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 10,
}, playerGui)

local vignette = mk("Frame", {
	Name = "Vignette", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(120, 0, 0),
	BackgroundTransparency = 0.97, BorderSizePixel = 0, ZIndex = 1, Active = false,
}, gui)

local flash = mk("Frame", {
	Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(190, 0, 0),
	BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 15, Active = false,
}, gui)

-- crosshair: anel + ponto central (o ponto e controlado pelo loop)
local chRing = mk("Frame", {
	Name = "CrosshairRing", Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 6,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(1, 0)}, chRing)
mk("UIStroke", {Thickness = 1, Color = Color3.fromRGB(255, 255, 255), Transparency = 0.72}, chRing)

local chDot = mk("Frame", {
	Name = "Crosshair", Size = UDim2.fromOffset(5, 5), AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 6,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(1, 0)}, chDot)
mk("UIStroke", {Thickness = 1, Color = Color3.fromRGB(0, 0, 0), Transparency = 0.25}, chDot)

local hoverLabel = mk("TextLabel", {
	Name = "HoverLabel", Size = UDim2.fromOffset(620, 24), AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.5, 28), BackgroundTransparency = 1, Text = "",
	Font = UIS, TextSize = 16, TextColor3 = Color3.fromRGB(240, 240, 240),
	TextStrokeTransparency = 0.3, TextStrokeColor3 = Color3.fromRGB(0, 0, 0), ZIndex = 7,
}, gui)

local promptLabel = mk("TextLabel", {
	Name = "PromptLabel", Size = UDim2.fromOffset(560, 20), AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.5, 94), BackgroundTransparency = 1, Text = "",
	Font = UIS, TextSize = 14, TextColor3 = Color3.fromRGB(220, 230, 220),
	TextStrokeTransparency = 0.3, TextStrokeColor3 = Color3.fromRGB(0, 0, 0), ZIndex = 7,
}, gui)

local progBg = mk("Frame", {
	Name = "Progress", Size = UDim2.fromOffset(168, 8), AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.5, 76), BackgroundColor3 = Color3.fromRGB(12, 14, 16),
	BackgroundTransparency = 0.2, BorderSizePixel = 0, Visible = false, ZIndex = 7,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 4)}, progBg)
local progFill = mk("Frame", {
	Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(120, 255, 150),
	BorderSizePixel = 0, ZIndex = 8,
}, progBg)
mk("UICorner", {CornerRadius = UDim.new(0, 4)}, progFill)
local progGrad = mk("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(70, 240, 170), Color3.fromRGB(180, 255, 210)),
	Rotation = 0,
}, progFill)

-- ==== painel de vitais (monitor clinico) ====
local vitals = mk("Frame", {
	Name = "Vitals", Size = UDim2.fromOffset(322, 194), Position = UDim2.fromOffset(16, 16),
	BackgroundColor3 = Color3.fromRGB(9, 11, 14), BackgroundTransparency = 0.22,
	BorderSizePixel = 0, ZIndex = 5,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 12)}, vitals)
mk("UIStroke", {Thickness = 1, Color = Color3.fromRGB(255, 255, 255), Transparency = 0.86}, vitals)
local vgrad = mk("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(38, 46, 54), Color3.fromRGB(10, 12, 15)),
	Rotation = 90,
}, vitals)
local accent = mk("Frame", {
	Size = UDim2.fromOffset(3, 30), Position = UDim2.fromOffset(0, 14), BackgroundColor3 = Color3.fromRGB(255, 92, 80),
	BorderSizePixel = 0, ZIndex = 6,
}, vitals)

local patLabel = mk("TextLabel", {
	Size = UDim2.fromOffset(286, 22), Position = UDim2.fromOffset(14, 10), BackgroundTransparency = 1,
	Text = "PACIENTE #1", Font = UIB, TextSize = 16, TextColor3 = Color3.fromRGB(238, 240, 242),
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
}, vitals)
local teethLabel = mk("TextLabel", {
	Size = UDim2.fromOffset(286, 18), Position = UDim2.fromOffset(14, 32), BackgroundTransparency = 1,
	Text = "Dentes tratados: 0/0", Font = UIS, TextSize = 13,
	TextColor3 = Color3.fromRGB(160, 205, 180), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
}, vitals)
mk("Frame", {
	Size = UDim2.new(1, -28, 0, 1), Position = UDim2.fromOffset(14, 54), BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.88, BorderSizePixel = 0, ZIndex = 6,
}, vitals)

local bars = {}
local function makeBar(id, labelText, color, y)
	mk("TextLabel", {
		Size = UDim2.fromOffset(88, 16), Position = UDim2.fromOffset(14, y), BackgroundTransparency = 1,
		Text = labelText, Font = UIS, TextSize = 11, TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
	}, vitals)
	local bg = mk("Frame", {
		Size = UDim2.fromOffset(152, 11), Position = UDim2.fromOffset(104, y + 3),
		BackgroundColor3 = Color3.fromRGB(24, 27, 32), BorderSizePixel = 0, ZIndex = 6,
	}, vitals)
	mk("UICorner", {CornerRadius = UDim.new(1, 0)}, bg)
	local fill = mk("Frame", {
		Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 7,
	}, bg)
	mk("UICorner", {CornerRadius = UDim.new(1, 0)}, fill)
	mk("UIGradient", {
		Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color),
	}, fill)
	local val = mk("TextLabel", {
		Size = UDim2.fromOffset(44, 16), Position = UDim2.fromOffset(266, y - 1), BackgroundTransparency = 1,
		Text = "0", Font = MONO, TextSize = 12, TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
	}, vitals)
	bars[id] = {fill = fill, val = val}
end
makeBar("stress", "ESTRESSE", Color3.fromRGB(255, 96, 86), 64)
makeBar("anesthesia", "ANESTESIA", Color3.fromRGB(172, 136, 255), 86)
makeBar("oxygen", "OXIGÊNIO", Color3.fromRGB(92, 206, 255), 108)

local pulseDot = mk("Frame", {
	Size = UDim2.fromOffset(10, 10), Position = UDim2.fromOffset(16, 138), AnchorPoint = Vector2.new(0, 0.5),
	BackgroundColor3 = Color3.fromRGB(255, 70, 70), BorderSizePixel = 0, ZIndex = 6,
}, vitals)
mk("UICorner", {CornerRadius = UDim.new(1, 0)}, pulseDot)
local pulseLbl = mk("TextLabel", {
	Size = UDim2.fromOffset(190, 18), Position = UDim2.fromOffset(34, 130), BackgroundTransparency = 1,
	Text = "PULSO  58 bpm", Font = UIB, TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 140, 130), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
}, vitals)
local statusLbl = mk("TextLabel", {
	Size = UDim2.fromOffset(294, 34), Position = UDim2.fromOffset(14, 152), BackgroundTransparency = 1,
	Text = "", Font = UIS, TextSize = 11, TextColor3 = Color3.fromRGB(255, 150, 140),
	TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
}, vitals)

-- ==== hotbar (icones 3D no ViewportFrame) ====
local hotbar = mk("Frame", {
	Name = "Hotbar", Size = UDim2.fromOffset(464, 92), AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10), BackgroundColor3 = Color3.fromRGB(8, 10, 13),
	BackgroundTransparency = 0.28, BorderSizePixel = 0, ZIndex = 5,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 14)}, hotbar)
mk("UIStroke", {Thickness = 1, Color = Color3.fromRGB(255, 255, 255), Transparency = 0.88}, hotbar)

local slots = {}
for i, t in ipairs(TOOLS) do
	local btn = mk("TextButton", {
		Size = UDim2.fromOffset(84, 76), Position = UDim2.fromOffset(8 + (i - 1) * 91, 8),
		BackgroundColor3 = Color3.fromRGB(18, 21, 26), BackgroundTransparency = 0.08,
		AutoButtonColor = true, Text = "", ZIndex = 6,
	}, hotbar)
	mk("UICorner", {CornerRadius = UDim.new(0, 9)}, btn)
	local vp = mk("ViewportFrame", {
		Name = "Icon", Size = UDim2.fromOffset(76, 52), Position = UDim2.fromOffset(4, 3),
		BackgroundColor3 = Color3.fromRGB(26, 31, 37), BackgroundTransparency = 0.15,
		BorderSizePixel = 0, ZIndex = 7, Ambient = Color3.fromRGB(120, 122, 126),
		LightColor = Color3.fromRGB(255, 246, 232), LightDirection = Vector3.new(-0.4, -0.7, -0.6),
	}, btn)
	mk("UICorner", {CornerRadius = UDim.new(0, 7)}, vp)
	mk("TextLabel", {
		Size = UDim2.fromOffset(18, 16), Position = UDim2.fromOffset(0, 4), AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1, Text = t.key, Font = UIB, TextSize = 12,
		TextColor3 = Color3.fromRGB(215, 222, 230), TextTransparency = 0.25, ZIndex = 8,
	}, btn)
	local nameLbl = mk("TextLabel", {
		Size = UDim2.fromOffset(74, 16), Position = UDim2.fromOffset(5, 57), BackgroundTransparency = 1,
		Text = t.label, Font = UIS, TextSize = 11, TextColor3 = Color3.fromRGB(175, 185, 195),
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 8,
	}, btn)
	local stockLbl = mk("TextLabel", {
		Size = UDim2.fromOffset(78, 16), Position = UDim2.fromOffset(0, 57), BackgroundTransparency = 1,
		Text = "", Font = MONO, TextSize = 11, TextColor3 = Color3.fromRGB(160, 225, 185),
		TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 8,
	}, btn)
	local border = mk("UIStroke", {Thickness = 1.2, Color = Color3.fromRGB(76, 86, 98), Transparency = 0.4}, btn)
	slots[t.id] = {btn = btn, stock = stockLbl, border = border, viewport = vp, label = nameLbl}
end

-- ==== botões de ação (O2 e TRATAR) ====
local useBtn = mk("TextButton", {
	Name = "UseButton", Size = UDim2.fromOffset(132, 60), AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -12, 1, -112), BackgroundColor3 = Color3.fromRGB(62, 38, 14),
	BackgroundTransparency = 0.08, Text = "TRATAR\n(segure)", Font = UIB, TextSize = 15,
	TextColor3 = Color3.fromRGB(255, 224, 180), AutoButtonColor = true, ZIndex = 6,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 14)}, useBtn)
mk("UIStroke", {Thickness = 1.2, Color = Color3.fromRGB(255, 190, 110), Transparency = 0.45}, useBtn)

local o2Btn = mk("TextButton", {
	Name = "O2Button", Size = UDim2.fromOffset(100, 92), AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -12, 1, -12), BackgroundColor3 = Color3.fromRGB(14, 44, 60),
	BackgroundTransparency = 0.08, Text = "O2\n(segure)\n[E]", Font = UIB, TextSize = 14,
	TextColor3 = Color3.fromRGB(165, 232, 255), AutoButtonColor = true, ZIndex = 6,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 14)}, o2Btn)
mk("UIStroke", {Thickness = 1.2, Color = Color3.fromRGB(110, 210, 255), Transparency = 0.45}, o2Btn)

-- ==== mensagens ====
local msgLabel = mk("TextLabel", {
	Name = "Message", Size = UDim2.fromOffset(520, 46), AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 14), BackgroundTransparency = 1, Text = "",
	Font = UIB, TextSize = 16, TextColor3 = Color3.fromRGB(240, 240, 240),
	TextStrokeTransparency = 0.12, TextStrokeColor3 = Color3.fromRGB(0, 0, 0), TextWrapped = true, ZIndex = 9,
}, gui)

local hint = mk("TextLabel", {
	Name = "Hint", Size = UDim2.fromOffset(680, 34), AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -106), BackgroundTransparency = 1,
	Text = isMobile
		and "Arraste para mirar · segure TRATAR · O2 para oxigênio · toque nas ferramentas para trocar"
		or "1–5 trocam ferramenta · segure CLIQUE (ou F) para tratar · E segura o oxigênio",
	Font = UIS, TextSize = 13, TextColor3 = Color3.fromRGB(222, 226, 230),
	TextStrokeTransparency = 0.3, TextStrokeColor3 = Color3.fromRGB(0, 0, 0), ZIndex = 8,
}, gui)

-- ==== tela de melhoria (roguelike) ====
local reward = mk("Frame", {
	Name = "Reward", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(4, 7, 9),
	BackgroundTransparency = 0.22, Visible = false, ZIndex = 20, Active = true,
}, gui)
mk("TextLabel", {
	Size = UDim2.fromOffset(700, 42), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.14, 0),
	BackgroundTransparency = 1, Text = "PACIENTE ESTABILIZADO", Font = UIB,
	TextSize = 30, TextColor3 = Color3.fromRGB(190, 255, 205), ZIndex = 21,
}, reward)
mk("TextLabel", {
	Size = UDim2.fromOffset(700, 24), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.14, 44),
	BackgroundTransparency = 1, Text = "Escolha uma melhoria para o próximo paciente",
	Font = UIS, TextSize = 15, TextColor3 = Color3.fromRGB(200, 205, 200), ZIndex = 21,
}, reward)
local rewardList = mk("Frame", {
	Size = UDim2.fromOffset(540, 228), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.30, 0),
	BackgroundTransparency = 1, ZIndex = 21,
}, reward)

-- ==== tela de morte ====
local dead = mk("Frame", {
	Name = "Dead", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(12, 0, 0),
	BackgroundTransparency = 0.12, Visible = false, ZIndex = 22, Active = true,
}, gui)
local deadTitle = mk("TextLabel", {
	Size = UDim2.fromOffset(800, 70), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.22, 0),
	BackgroundTransparency = 1, Text = "VOCÊ FOI DEVORADO", Font = UIB,
	TextSize = 44, TextColor3 = Color3.fromRGB(255, 70, 60), TextStrokeTransparency = 0.1,
	TextStrokeColor3 = Color3.fromRGB(0, 0, 0), ZIndex = 23,
}, dead)
local deadCause = mk("TextLabel", {
	Size = UDim2.fromOffset(660, 44), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.44, 0),
	BackgroundTransparency = 1, Text = "", Font = UIS, TextSize = 18,
	TextColor3 = Color3.fromRGB(240, 210, 200), TextWrapped = true, ZIndex = 23,
}, dead)
local deadStats = mk("TextLabel", {
	Size = UDim2.fromOffset(660, 26), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.56, 0),
	BackgroundTransparency = 1, Text = "", Font = UIS, TextSize = 15,
	TextColor3 = Color3.fromRGB(190, 190, 190), ZIndex = 23,
}, dead)
local retryBtn = mk("TextButton", {
	Size = UDim2.fromOffset(280, 58), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.68, 0),
	BackgroundColor3 = Color3.fromRGB(90, 22, 20), BackgroundTransparency = 0.05,
	Text = "TENTAR DE NOVO", Font = UIB, TextSize = 20,
	TextColor3 = Color3.fromRGB(255, 235, 225), AutoButtonColor = true, ZIndex = 23,
}, dead)
mk("UICorner", {CornerRadius = UDim.new(0, 12)}, retryBtn)
mk("UIStroke", {Thickness = 2, Color = Color3.fromRGB(255, 100, 90), Transparency = 0.3}, retryBtn)

-- ============================================================
-- CÂMERA / PERSONAGEM
-- ============================================================
local function setupChar(char)
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	player.CameraMinZoomDistance = 0.5
	player.CameraMaxZoomDistance = 0.5
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.AutoRotate = false
	end
end

player.CameraMode = Enum.CameraMode.LockFirstPerson
player.CameraMinZoomDistance = 0.5
player.CameraMaxZoomDistance = 0.5
if player.Character then
	task.spawn(setupChar, player.Character)
end
player.CharacterAdded:Connect(function(char)
	task.wait(0.05)
	setupChar(char)
end)

-- ============================================================
-- LEITURA DOS DENTES (raycast da mira)
-- ============================================================
local toothParts = {}
local rayParams = nil

local function collectTeeth()
	local world = Workspace:WaitForChild("SharkWorld", 60)
	if not world then return end
	table.clear(toothParts)
	for _, d in ipairs(world:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("IsTooth") then
			table.insert(toothParts, d)
		end
	end
	rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.IgnoreWater = true
	rayParams.FilterDescendantsInstances = toothParts
end

task.spawn(function()
	pcall(collectTeeth)
end)

local function aimTooth()
	if not rayParams or #toothParts == 0 then return nil end
	local cam = Workspace.CurrentCamera
	if not cam then return nil end
	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then return nil end
	local ray = cam:ViewportPointToRay(vp.X * 0.5, vp.Y * 0.5)
	local res = Workspace:Raycast(ray.Origin, ray.Direction * 50, rayParams)
	if res and res.Instance then
		return res.Instance:GetAttribute("ToothName"), res.Instance, res.Position
	end
	return nil
end

-- ============================================================
-- AÇÕES LOCAIS
-- ============================================================
local holding = false
local oxygenLocal = false

local function sendAction(action, a, b)
	ActionRemote:FireServer(action, a, b)
end

local function selectTool(id)
	selectedTool = id
	for tid, s in pairs(slots) do
		local on = tid == id
		s.border.Color = on and Color3.fromRGB(120, 255, 160) or Color3.fromRGB(80, 80, 90)
		s.border.Thickness = on and 2.5 or 1.5
		s.btn.BackgroundColor3 = on and Color3.fromRGB(34, 48, 42) or Color3.fromRGB(18, 21, 26)
		if s.label then s.label.TextColor3 = on and Color3.fromRGB(235, 245, 240) or Color3.fromRGB(175, 185, 195) end
	end
end

local function startHold()
	if holding then return end
	if not state or state.phase ~= "playing" then return end
	holding = true
	local toothName = aimTooth()
	sendAction("start", selectedTool, toothName)
end

local function stopHold()
	if not holding then return end
	holding = false
	sendAction("stop")
end

local function setOxygen(on)
	on = on == true
	if oxygenLocal == on then return end
	oxygenLocal = on
	if state and state.phase == "playing" then
		sendAction("oxygen", on)
	end
	if on and not isMobile then
		-- nada extra
	end
end

-- clique nas ferramentas da hotbar
for _, t in ipairs(TOOLS) do
	local s = slots[t.id]
	s.btn.MouseButton1Click:Connect(function()
		selectTool(t.id)
	end)
end

-- botão TRATAR (segurar)
useBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		startHold()
	end
end)
useBtn.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		stopHold()
	end
end)

-- botão O2 (segurar)
o2Btn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		setOxygen(true)
	end
end)
o2Btn.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		setOxygen(false)
	end
end)

-- teclado e mouse
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	local code = input.KeyCode
	if code == Enum.KeyCode.One then
		selectTool("syringe")
	elseif code == Enum.KeyCode.Two then
		selectTool("mirror")
	elseif code == Enum.KeyCode.Three then
		selectTool("drill")
	elseif code == Enum.KeyCode.Four then
		selectTool("pliers")
	elseif code == Enum.KeyCode.Five then
		selectTool("saw")
	elseif code == Enum.KeyCode.E then
		setOxygen(true)
	elseif code == Enum.KeyCode.F then
		startHold()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not isMobile then
		startHold()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local code = input.KeyCode
	if code == Enum.KeyCode.E then
		setOxygen(false)
	elseif code == Enum.KeyCode.F then
		stopHold()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not isMobile then
		stopHold()
	elseif input.UserInputType == Enum.UserInputType.Touch then
		stopHold()
		setOxygen(false)
	end
end)

UserInputService.WindowFocusReleased:Connect(function()
	stopHold()
	setOxygen(false)
end)

-- ============================================================
-- ESTADO VINDO DO SERVIDOR
-- ============================================================
local lastPhase = "boot"
local lastMsgId = 0
local rewardShownFor = -1
local deadToken = 0

local function clearChildren(parent)
	for _, c in ipairs(parent:GetChildren()) do
		c:Destroy()
	end
end

local function showReward(cards)
	if not cards or #cards == 0 then return end
	clearChildren(rewardList)
	for i, c in ipairs(cards) do
		local btn = mk("TextButton", {
			Size = UDim2.new(1, 0, 0, 64), Position = UDim2.fromOffset(0, (i - 1) * 78),
			BackgroundColor3 = Color3.fromRGB(12, 24, 20), BackgroundTransparency = 0.04,
			Text = "", AutoButtonColor = true, ZIndex = 22,
		}, rewardList)
		mk("UICorner", {CornerRadius = UDim.new(0, 12)}, btn)
		mk("UIStroke", {Thickness = 1.5, Color = Color3.fromRGB(70, 210, 160), Transparency = 0.35}, btn)
		mk("TextLabel", {
			Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(12, 7), BackgroundTransparency = 1,
			Text = c.name .. (((c.lvl or 1) > 1) and ("  Nv." .. tostring(c.lvl)) or ""),
			Font = Enum.Font.SourceSansBold, TextSize = 16, TextColor3 = Color3.fromRGB(190, 255, 200),
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23,
		}, btn)
		mk("TextLabel", {
			Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(12, 33), BackgroundTransparency = 1,
			Text = c.desc or "", Font = Enum.Font.SourceSans, TextSize = 13,
			TextColor3 = Color3.fromRGB(220, 225, 220), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23,
		}, btn)
		btn.MouseButton1Click:Connect(function()
			if state and state.phase == "reward" then
				sendAction("upgrade", c.id)
				reward.Visible = false
			end
		end)
	end
	reward.Visible = true
end

retryBtn.MouseButton1Click:Connect(function()
	if state and state.phase == "dead" then
		sendAction("restart")
	end
end)

local msgToken = 0
local function showMsg(text, kind)
	msgToken = msgToken + 1
	local token = msgToken
	msgLabel.Text = text or ""
	if kind == "bad" then
		msgLabel.TextColor3 = Color3.fromRGB(255, 120, 110)
	elseif kind == "good" then
		msgLabel.TextColor3 = Color3.fromRGB(140, 255, 170)
	else
		msgLabel.TextColor3 = Color3.fromRGB(240, 240, 240)
	end
	msgLabel.TextTransparency = 0
	msgLabel.TextStrokeTransparency = 0.1
	task.delay(2.9, function()
		if token ~= msgToken then return end
		local tw = TweenService:Create(msgLabel, TweenInfo.new(0.6), {TextTransparency = 1, TextStrokeTransparency = 1})
		tw:Play()
	end)
end

local function onState(s)
	if not s then return end
	state = s

	if s.msgId and s.msgId ~= lastMsgId then
		lastMsgId = s.msgId
		showMsg(s.msg, s.msgKind)
	end

	if s.phase ~= "playing" then
		stopHold()
	end
	if s.phase ~= "playing" and oxygenLocal then
		oxygenLocal = false
	end

	-- reward
	if s.phase == "reward" then
		if rewardShownFor ~= s.rewardId then
			rewardShownFor = s.rewardId
			showReward(s.rewardCards)
		end
	elseif reward.Visible then
		reward.Visible = false
	end

	-- death
	if s.phase == "dead" then
		if lastPhase ~= "dead" then
			deadToken = deadToken + 1
			local token = deadToken
			flash.BackgroundTransparency = 0.55
			local flashTw = TweenService:Create(flash, TweenInfo.new(0.9), {BackgroundTransparency = 1})
			flashTw:Play()
			task.delay(0.85, function()
				if token ~= deadToken or not state or state.phase ~= "dead" then return end
				deadTitle.Text = "VOCÊ FOI DEVORADO"
				deadCause.Text = state.deathReason or "O paciente acordou."
				deadStats.Text = string.format(
					"Melhor sequência: %d paciente(s)  ·  Este paciente: %d/%d dentes tratados",
					math.max(0, (state.best or 0)), state.fixed or 0, state.total or 0
				)
				dead.Visible = true
			end)
		end
	elseif dead.Visible then
		deadToken = deadToken + 1
		dead.Visible = false
	end

	if s.phase == "playing" and lastPhase ~= "playing" then
		holding = false
		oxygenLocal = false
		deadToken = deadToken + 1
		dead.Visible = false
		reward.Visible = false
	end

	lastPhase = s.phase
end

StateRemote.OnClientEvent:Connect(onState)

-- esconde a dica depois de um tempo
task.delay(14, function()
	local tw = TweenService:Create(hint, TweenInfo.new(1.0), {TextTransparency = 1})
	tw:Play()
end)

-- ============================================================
-- LOOP DE RENDERIZAÇÃO (HUD, mira, tremor)
-- ============================================================
local dispStress, dispAnes, dispO2, dispProg = 0, 0, 0, 0
local beatPhase, beatPulse = 0, 0
local o2Default = Color3.fromRGB(16, 46, 60)
local o2Active = Color3.fromRGB(40, 130, 170)

local ping = Instance.new("Sound")
ping.Name = "MonitorBeep"
ping.SoundId = "rbxasset://sounds/electronicpingshort.wav"
ping.Volume = 0.08
ping.Parent = gui

RunService:BindToRenderStep("SharkHUD", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local s = state
	local cam = Workspace.CurrentCamera

	-- tremor de câmera (pós-câmera)
	if cam then
		local sh = 0
		if s then
			sh = clamp(s.thrash or 0, 0, 1.6) * 0.010
			if s.phase == "dead" then sh = sh + 0.016 end
		end
		if sh > 0 then
			local t = os.clock()
			cam.CFrame = cam.CFrame
				* CFrame.new(math.sin(t * 53) * sh, math.sin(t * 47 + 2) * sh, 0)
				* CFrame.Angles(math.sin(t * 41) * sh * 1.2, math.sin(t * 59) * sh, math.sin(t * 37) * sh)
		end
	end

	if not s then return end

	-- barras
	dispStress = lerp(dispStress, s.stress or 0, math.min(1, dt * 9))
	dispAnes = lerp(dispAnes, s.anesthesia or 0, math.min(1, dt * 9))
	dispO2 = lerp(dispO2, s.oxygen or 0, math.min(1, dt * 9))
	bars.stress.fill.Size = UDim2.fromScale(clamp(dispStress / 100, 0, 1), 1)
	bars.anesthesia.fill.Size = UDim2.fromScale(clamp(dispAnes / 100, 0, 1), 1)
	bars.oxygen.fill.Size = UDim2.fromScale(clamp(dispO2 / 100, 0, 1), 1)
	bars.stress.val.Text = tostring(math.floor((s.stress or 0) + 0.5))
	bars.anesthesia.val.Text = tostring(math.floor((s.anesthesia or 0) + 0.5))
	bars.oxygen.val.Text = tostring(math.floor((s.oxygen or 0) + 0.5))

	-- pulso
	local pulse = s.pulse or 56
	beatPhase = beatPhase + dt
	local interval = 60 / math.max(30, pulse)
	if beatPhase >= interval then
		beatPhase = 0
		beatPulse = 1
		if s.phase == "playing" then
			ping.TimePosition = 0
			pcall(function() ping:Play() end)
		end
	end
	beatPulse = math.max(0, beatPulse - dt * 4.5)
	pulseDot.Size = UDim2.fromOffset(12 + beatPulse * 7, 12 + beatPulse * 7)
	pulseDot.BackgroundTransparency = 0.05 + (1 - beatPulse) * 0.5
	pulseLbl.Text = string.format("PULSO  %d bpm", math.floor(pulse + 0.5))

	-- textos do painel
	patLabel.Text = string.format("PACIENTE #%d   ·   melhor: %d", s.patient or 1, s.best or 0)
	teethLabel.Text = string.format("Dentes tratados: %d/%d", s.fixed or 0, s.total or 0)

	local st = ""
	if s.blackout then st = "QUEDA DE ENERGIA — luzes apagadas!" end
	if s.jamTool then
		local jn = s.jamTool == "drill" and "BROCA TRAVADA" or "SERRA TRAVADA"
		st = (st ~= "" and (st .. "  ·  ") or "") .. jn
	end
	if (s.oxygen or 100) < 78 then
		st = (st ~= "" and (st .. "  ·  ") or "") .. "OXIGÊNIO BAIXO — segure O2"
	end
	if (s.anesthesia or 0) > 90 then
		st = (st ~= "" and (st .. "  ·  ") or "") .. "OVERDOSE DE ANESTESIA"
	end
	statusLbl.Text = st

	-- estoque das ferramentas
	local tools = s.tools or {}
	for _, t in ipairs(TOOLS) do
		local sl = slots[t.id]
		local txt = ""
		if t.id == "syringe" then
			txt = "x" .. tostring(tools.syringe or 0)
		elseif t.id == "drill" or t.id == "saw" then
			txt = tostring(math.floor((tools[t.id] or 0) + 0.5)) .. "%"
		elseif t.id == "pliers" then
			txt = "∞"
		else
			txt = "—"
		end
		if s.jamTool == t.id then
			txt = "TRAVOU"
		end
		sl.stock.Text = txt
		sl.stock.TextColor3 = (s.jamTool == t.id) and Color3.fromRGB(255, 110, 100) or Color3.fromRGB(160, 220, 180)
	end

	-- mira / dente sob o crosshair
	local toothName = nil
	if s.phase == "playing" then
		toothName = aimTooth()
	end
	local rec = nil
	if toothName and s.teeth then
		rec = s.teeth[toothName]
	end

	local hoverText = ""
	local hoverColor = Color3.fromRGB(240, 240, 240)
	if rec then
		if rec.fixed then
			hoverText = tostring(toothName) .. " · tratado"
			hoverColor = Color3.fromRGB(150, 200, 160)
		elseif rec.issue == "???" then
			hoverText = tostring(toothName) .. " · ???  →  segure com o Espelho (2)"
			hoverColor = Color3.fromRGB(180, 190, 225)
		else
			local need = ISSUE_NEED[rec.issue]
			local ok = need == selectedTool
			hoverText = tostring(toothName) .. " · " .. (ISSUE_NAME[rec.issue] or "?") .. "  →  " .. (TOOL_LABEL[need] or "?")
			hoverColor = ok and Color3.fromRGB(130, 255, 160) or Color3.fromRGB(255, 190, 110)
			if rec.progress and rec.progress > 0.01 and rec.progress < 1 then
				hoverText = hoverText .. string.format("  (%d%%)", math.floor(rec.progress * 100))
			end
		end
	elseif selectedTool == "syringe" then
		hoverText = "Seringa: clique para dose de anestesia (gasta 1)"
		hoverColor = Color3.fromRGB(150, 215, 255)
	elseif selectedTool == "mirror" then
		hoverText = "Espelho: segure em um dente ??? para revelar"
		hoverColor = Color3.fromRGB(200, 210, 235)
	end
	hoverLabel.Text = hoverText
	hoverLabel.TextColor3 = hoverColor

	if rec and not rec.fixed then
		if rec.issue == "???" then
			chDot.BackgroundColor3 = Color3.fromRGB(200, 210, 240)
		elseif ISSUE_NEED[rec.issue] == selectedTool then
			chDot.BackgroundColor3 = Color3.fromRGB(120, 255, 150)
		else
			chDot.BackgroundColor3 = Color3.fromRGB(255, 170, 80)
		end
		chDot.BackgroundTransparency = 0.0
	else
		chDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		chDot.BackgroundTransparency = 0.35
	end

	-- progresso do tratamento
	local tr = s.treating
	if tr and tr.progress then
		progBg.Visible = true
		dispProg = lerp(dispProg, tr.progress, math.min(1, dt * 12))
		progFill.Size = UDim2.fromScale(clamp(dispProg, 0, 1), 1)
		if tr.kind == "examine" then
			progFill.BackgroundColor3 = Color3.fromRGB(160, 190, 255)
			promptLabel.Text = "Examinando com o espelho..."
		else
			progFill.BackgroundColor3 = Color3.fromRGB(120, 255, 150)
			promptLabel.Text = "Tratando " .. tostring(tr.tooth or "") .. " com " .. (TOOL_LABEL[tr.tool] or tostring(tr.tool)) .. " — continue segurando"
		end
	else
		if progBg.Visible then
			progBg.Visible = false
		end
		dispProg = 0
		promptLabel.Text = ""
	end

	-- vinheta de estresse
	local stress = s.stress or 0
	local vigTrans = 0.97
	if stress > 45 then
		vigTrans = 0.97 - ((stress - 45) / 55) * 0.30
	end
	if stress > 75 then
		vigTrans = vigTrans - 0.05 * (0.5 + 0.5 * math.sin(os.clock() * 6))
	end
	if s.phase == "dead" then
		vigTrans = 0.55
	end
	vignette.BackgroundTransparency = lerp(vignette.BackgroundTransparency, clamp(vigTrans, 0.45, 0.98), math.min(1, dt * 6))

	-- destaque do botão O2
	o2Btn.BackgroundColor3 = oxygenLocal and o2Active or o2Default
end)

selectTool(selectedTool)

-- se o jogador ficar sem estado (reconexão), tenta de novo o raycast dos dentes
task.spawn(function()
	task.wait(2)
	if #toothParts == 0 then
		pcall(collectTeeth)
	end
	for _ = 1, 20 do
		task.wait(1)
		if #toothParts < 19 then
			pcall(collectTeeth)
		else
			break
		end
	end
end)

-- ============================================================
-- VIEWMODEL: equipamento na mao (1a pessoa) + animacoes
-- ============================================================
do
	local camFolder = Instance.new("Folder")
	camFolder.Name = "SharkViewModel"
	camFolder.Parent = Workspace

	local RY = CFrame.Angles(0, math.rad(90), 0) -- cilindro apontando para Z
	local RZ = CFrame.Angles(0, 0, math.rad(90)) -- cilindro em pe (Y)

	local rigs = {}
	local function newRig(id, offset, kind)
		local rig = {
			id = id, offset = offset, kind = kind, parts = {}, visible = false,
			useT = 0, spin = 0, spinSpeed = 0, pinch = 0, slide = 0,
			headTilt = 0, headYaw = 0, swayX = 0, swayY = 0,
			pulse = 0, pivot = nil, main = nil,
		}
		function rig.add(group, shape, size, cfBase, color, material, transparency)
			local p = Instance.new("Part")
			p.Name = "vm_" .. id
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Size = size
			p.Color = color
			p.Material = material or Enum.Material.SmoothPlastic
			p.Transparency = transparency or 0
			if shape then p.Shape = shape end
			p.CFrame = cfBase
			table.insert(rig.parts, {p = p, group = group, cf = cfBase})
			if not rig.main then
				rig.main = p
				local pl = Instance.new("PointLight")
				pl.Range = 2.8
				pl.Brightness = 0.55
				pl.Color = Color3.fromRGB(255, 236, 208)
				pl.Shadows = false
				pl.Parent = p
			end
			return p
		end
		rigs[id] = rig
		return rig
	end

	-- ============ SERINGA ============
	local syringe = newRig("syringe",
		CFrame.new(0.56, -0.36, -1.0) * CFrame.Angles(math.rad(4), math.rad(16), math.rad(-8)), "syringe")
	-- corpo de vidro + liquido + graduacao
	syringe.add("body", Enum.PartType.Cylinder, Vector3.new(0.62, 0.2, 0.2), CFrame.new(0, 0, -0.18) * RY,
		Color3.fromRGB(206, 232, 244), Enum.Material.Glass, 0.55)
	syringe.add("body", Enum.PartType.Cylinder, Vector3.new(0.44, 0.155, 0.155), CFrame.new(0, 0, -0.14) * RY,
		Color3.fromRGB(86, 206, 246), Enum.Material.SmoothPlastic, 0.15)
	for i = 0, 3 do
		syringe.add("body", Enum.PartType.Cylinder, Vector3.new(0.026, 0.206, 0.206),
			CFrame.new(0, 0, -0.42 + i * 0.105) * RY, Color3.fromRGB(240, 244, 248), Enum.Material.SmoothPlastic, 0.1)
	end
	syringe.add("body", Enum.PartType.Cylinder, Vector3.new(0.045, 0.36, 0.36), CFrame.new(0, 0, 0.125) * RY,
		Color3.fromRGB(216, 234, 242))
	syringe.add("body", Enum.PartType.Cylinder, Vector3.new(0.05, 0.15, 0.15), CFrame.new(0, 0, 0.16) * RY,
		Color3.fromRGB(196, 214, 222))
	-- embolo (grupo plunger): haste, borracha, dedeira
	syringe.add("plunger", Enum.PartType.Cylinder, Vector3.new(0.46, 0.058, 0.058), CFrame.new(0, 0, 0.24) * RY,
		Color3.fromRGB(236, 240, 244))
	syringe.add("plunger", Enum.PartType.Cylinder, Vector3.new(0.09, 0.17, 0.17), CFrame.new(0, 0, 0.12) * RY,
		Color3.fromRGB(48, 128, 156))
	syringe.add("plunger", Enum.PartType.Cylinder, Vector3.new(0.03, 0.18, 0.18), CFrame.new(0, 0, 0.165) * RY,
		Color3.fromRGB(58, 140, 168))
	syringe.add("plunger", Enum.PartType.Cylinder, Vector3.new(0.055, 0.28, 0.28), CFrame.new(0, 0, 0.49) * RY,
		Color3.fromRGB(150, 220, 240))
	-- bico, hub e agulha
	syringe.add("body", Enum.PartType.Cylinder, Vector3.new(0.1, 0.17, 0.17), CFrame.new(0, 0, -0.51) * RY,
		Color3.fromRGB(72, 168, 204), Enum.Material.SmoothPlastic)
	syringe.add("body", Enum.PartType.Cylinder, Vector3.new(0.14, 0.11, 0.11), CFrame.new(0, 0, -0.6) * RY,
		Color3.fromRGB(96, 190, 226), Enum.Material.Glass, 0.2)
	syringe.add("body", Enum.PartType.Cylinder, Vector3.new(0.46, 0.028, 0.028), CFrame.new(0, 0, -0.87) * RY,
		Color3.fromRGB(224, 228, 234), Enum.Material.Metal)
	syringe.add("body", Enum.PartType.Ball, Vector3.new(0.034, 0.034, 0.034), CFrame.new(0, 0, -1.1),
		Color3.fromRGB(236, 240, 244), Enum.Material.Metal)
	syringe.add("body", Enum.PartType.Cylinder, Vector3.new(0.07, 0.05, 0.05), CFrame.new(0, 0, -0.64) * RY,
		Color3.fromRGB(120, 200, 230), Enum.Material.Glass, 0.3)

	-- ============ ESPELHO ============
	local mirror = newRig("mirror",
		CFrame.new(0.56, -0.40, -1.0) * CFrame.Angles(math.rad(4), math.rad(18), math.rad(-4)), "mirror")
	mirror.pivot = Vector3.new(0, 0, -0.46)
	-- cabo de inox com pegada recartilhada
	mirror.add("body", Enum.PartType.Cylinder, Vector3.new(0.52, 0.105, 0.105), CFrame.new(0, 0, 0.08) * RY,
		Color3.fromRGB(158, 164, 172), Enum.Material.Metal, nil)
	for i = 0, 3 do
		mirror.add("body", Enum.PartType.Cylinder, Vector3.new(0.035, 0.13, 0.13),
			CFrame.new(0, 0, -0.1 + i * 0.095) * RY, Color3.fromRGB(44, 66, 76), Enum.Material.SmoothPlastic)
	end
	mirror.add("body", Enum.PartType.Ball, Vector3.new(0.13, 0.13, 0.13), CFrame.new(0, 0, 0.35),
		Color3.fromRGB(70, 74, 80), Enum.Material.Metal)
	-- haste fina com curva
	mirror.add("body", Enum.PartType.Cylinder, Vector3.new(0.22, 0.05, 0.05), CFrame.new(0, 0, -0.27) * RY,
		Color3.fromRGB(170, 176, 184), Enum.Material.Metal)
	mirror.add("body", Enum.PartType.Cylinder, Vector3.new(0.2, 0.05, 0.05),
		CFrame.new(0, -0.025, -0.44) * CFrame.Angles(math.rad(-16), 0, 0) * RY,
		Color3.fromRGB(170, 176, 184), Enum.Material.Metal)
	-- cabeca (grupo head): aro, vidro espelhado, fundo e brilho
	local discCF = CFrame.new(0, 0, -0.54) * CFrame.Angles(math.rad(-18), math.rad(-32), 0)
	mirror.add("head", Enum.PartType.Cylinder, Vector3.new(0.06, 0.5, 0.5), discCF * RY,
		Color3.fromRGB(168, 174, 182), Enum.Material.Metal, nil)
	mirror.add("head", Enum.PartType.Cylinder, Vector3.new(0.05, 0.46, 0.46), discCF * CFrame.new(0.045, 0, 0) * RY,
		Color3.fromRGB(52, 58, 64), Enum.Material.Metal, nil)
	mirror.add("head", Enum.PartType.Cylinder, Vector3.new(0.024, 0.4, 0.4), discCF * CFrame.new(-0.038, 0, 0) * RY,
		Color3.fromRGB(186, 230, 255), Enum.Material.Neon)
	mirror.add("head", Enum.PartType.Ball, Vector3.new(0.09, 0.09, 0.09), discCF * CFrame.new(-0.06, 0.1, 0.1),
		Color3.fromRGB(255, 255, 255), Enum.Material.Neon)

	-- ============ BROCA (caneta de alta rotacao) ============
	local drill = newRig("drill",
		CFrame.new(0.54, -0.44, -1.02) * CFrame.Angles(math.rad(8), math.rad(12), math.rad(-10)), "drill")
	drill.add("body", Enum.PartType.Cylinder, Vector3.new(0.5, 0.27, 0.27), CFrame.new(0, 0, 0.07) * RY,
		Color3.fromRGB(236, 150, 52))
	for i = 0, 3 do
		drill.add("body", Enum.PartType.Cylinder, Vector3.new(0.035, 0.282, 0.282),
			CFrame.new(0, 0, -0.09 + i * 0.1) * RY, Color3.fromRGB(196, 112, 32))
	end
	drill.add("body", Enum.PartType.Ball, Vector3.new(0.31, 0.31, 0.31), CFrame.new(0, 0, 0.4),
		Color3.fromRGB(46, 48, 54))
	drill.add("body", Enum.PartType.Cylinder, Vector3.new(0.14, 0.24, 0.24), CFrame.new(0, 0, -0.25) * RY,
		Color3.fromRGB(74, 78, 84), Enum.Material.Metal)
	drill.add("body", Enum.PartType.Cylinder, Vector3.new(0.12, 0.17, 0.17), CFrame.new(0, 0, -0.35) * RY,
		Color3.fromRGB(128, 132, 140), Enum.Material.Metal)
	drill.add("body", Enum.PartType.Ball, Vector3.new(0.19, 0.19, 0.19), CFrame.new(0, 0, -0.42),
		Color3.fromRGB(96, 100, 108), Enum.Material.Metal)
	-- mangueira de ar curvada para baixo
	local hose = {
		{Vector3.new(0, 0.02, 0.52), Vector3.new(0, -0.08, 0.72)},
		{Vector3.new(0, -0.08, 0.72), Vector3.new(0.02, -0.3, 0.82)},
		{Vector3.new(0.02, -0.3, 0.82), Vector3.new(0.08, -0.56, 0.78)},
		{Vector3.new(0.08, -0.56, 0.78), Vector3.new(0.14, -0.8, 0.66)},
	}
	for i, seg in ipairs(hose) do
		local a, b = seg[1], seg[2]
		local mid = (a + b) * 0.5
		local d = (b - a).Magnitude
		drill.add("body", Enum.PartType.Cylinder, Vector3.new(d + 0.04, 0.095, 0.095),
			CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(40, 42, 46))
	end
	drill.add("body", Enum.PartType.Cylinder, Vector3.new(0.1, 0.13, 0.13), CFrame.new(0, 0.02, 0.5) * RY,
		Color3.fromRGB(160, 160, 166), Enum.Material.Metal)
	-- gatilho, LEDs e bico de agua
	drill.add("body", Enum.PartType.Cylinder, Vector3.new(0.44, 0.15, 0.15),
		CFrame.new(0, -0.25, 0.18) * CFrame.Angles(math.rad(16), 0, 0) * RZ, Color3.fromRGB(38, 40, 46))
	drill.add("body", Enum.PartType.Ball, Vector3.new(0.11, 0.11, 0.11), CFrame.new(0, -0.13, 0.05),
		Color3.fromRGB(210, 60, 48), Enum.Material.Neon)
	drill.add("body", Enum.PartType.Ball, Vector3.new(0.08, 0.08, 0.08), CFrame.new(0, 0.145, 0.02),
		Color3.fromRGB(110, 235, 255), Enum.Material.Neon)
	drill.add("body", Enum.PartType.Cylinder, Vector3.new(0.16, 0.045, 0.045),
		CFrame.new(0, -0.105, -0.3) * RY, Color3.fromRGB(176, 180, 186), Enum.Material.Metal)
	-- ponta (grupo spin): haste, flautas e ponta
	drill.add("spin", Enum.PartType.Cylinder, Vector3.new(0.5, 0.042, 0.042), CFrame.new(0, 0, -0.83) * RY,
		Color3.fromRGB(214, 220, 226), Enum.Material.Metal)
	for i = 0, 3 do
		local a = math.rad(i * 90)
		drill.add("spin", Enum.PartType.Cylinder, Vector3.new(0.46, 0.03, 0.03),
			CFrame.new(math.cos(a) * 0.024, math.sin(a) * 0.024, -0.83) * RY,
			Color3.fromRGB(150, 156, 164), Enum.Material.Metal)
	end
	for i = 0, 2 do
		drill.add("spin", Enum.PartType.Cylinder, Vector3.new(0.05, 0.072, 0.072),
			CFrame.new(0, 0, -0.64 - i * 0.16) * RY, Color3.fromRGB(104, 108, 116), Enum.Material.Metal)
	end
	drill.add("spin", Enum.PartType.Ball, Vector3.new(0.05, 0.05, 0.05), CFrame.new(0, 0, -1.09),
		Color3.fromRGB(228, 232, 238), Enum.Material.Metal)

	-- ============ ALICATE (fórceps de extracao) ============
	local pliers = newRig("pliers",
		CFrame.new(0.54, -0.42, -1.02) * CFrame.Angles(math.rad(6), math.rad(14), math.rad(-6)), "pliers")
	pliers.pivot = Vector3.new(0, 0, -0.28)
	pliers.add("body", Enum.PartType.Ball, Vector3.new(0.18, 0.18, 0.18), CFrame.new(0, 0, -0.28),
		Color3.fromRGB(86, 90, 98), Enum.Material.Metal)
	pliers.add("body", Enum.PartType.Cylinder, Vector3.new(0.16, 0.1, 0.1), CFrame.new(0, 0, -0.28) * RY,
		Color3.fromRGB(140, 144, 150), Enum.Material.Metal)
	for _, side in ipairs({-1, 1}) do
		local grp = (side < 0) and "halfL" or "halfR"
		-- haste do cabo
		pliers.add(grp, Enum.PartType.Cylinder, Vector3.new(0.62, 0.115, 0.115),
			CFrame.new(side * 0.09, 0, 0.11) * CFrame.Angles(0, math.rad(-side * 8), 0) * RY,
			Color3.fromRGB(72, 124, 154), Enum.Material.Metal)
		-- empunhadura de borracha com anilhas
		pliers.add(grp, Enum.PartType.Cylinder, Vector3.new(0.3, 0.145, 0.145),
			CFrame.new(side * 0.115, 0, 0.27) * CFrame.Angles(0, math.rad(-side * 8), 0) * RY,
			Color3.fromRGB(26, 28, 34))
		for k = 0, 2 do
			pliers.add(grp, Enum.PartType.Cylinder, Vector3.new(0.03, 0.16, 0.16),
				CFrame.new(side * (0.1 + k * 0.017), 0, 0.19 + k * 0.08) * CFrame.Angles(0, math.rad(-side * 8), 0) * RY,
				Color3.fromRGB(48, 52, 60))
		end
		pliers.add(grp, Enum.PartType.Ball, Vector3.new(0.16, 0.16, 0.16),
			CFrame.new(side * 0.155, 0, 0.44), Color3.fromRGB(22, 24, 28))
		-- haste da ponta
		pliers.add(grp, Enum.PartType.Cylinder, Vector3.new(0.34, 0.088, 0.088),
			CFrame.new(side * 0.042, 0, -0.43) * CFrame.Angles(0, math.rad(side * 5), 0) * RY,
			Color3.fromRGB(190, 196, 204), Enum.Material.Metal)
		-- ponta de apreensao
		pliers.add(grp, Enum.PartType.Ball, Vector3.new(0.1, 0.125, 0.17),
			CFrame.new(side * 0.02, 0, -0.63) * CFrame.Angles(0, math.rad(side * 5), 0),
			Color3.fromRGB(214, 220, 228), Enum.Material.Metal)
		pliers.add(grp, Enum.PartType.Cylinder, Vector3.new(0.09, 0.05, 0.05),
			CFrame.new(side * 0.02, 0, -0.64) * CFrame.Angles(0, 0, math.rad(side * 10)) * RY,
			Color3.fromRGB(150, 156, 164), Enum.Material.Metal)
		-- mola lâmina
		pliers.add(grp, Enum.PartType.Cylinder, Vector3.new(0.3, 0.03, 0.03),
			CFrame.new(side * 0.06, 0, 0.05) * CFrame.Angles(0, math.rad(-side * 6), 0) * RY,
			Color3.fromRGB(90, 94, 100), Enum.Material.Metal)
	end

	-- ============ SERRA (serra oscilatoria cirurgica) ============
	local saw = newRig("saw",
		CFrame.new(0.58, -0.42, -1.05) * CFrame.Angles(math.rad(6), math.rad(16), math.rad(-8)), "saw")
	saw.pivot = Vector3.new(0, 0, -0.50)
	-- motor + anilhas de ventilacao
	saw.add("body", Enum.PartType.Cylinder, Vector3.new(0.46, 0.3, 0.3), CFrame.new(0, 0, 0.14) * RY,
		Color3.fromRGB(70, 72, 78), Enum.Material.SmoothPlastic)
	for i = 0, 2 do
		saw.add("body", Enum.PartType.Cylinder, Vector3.new(0.03, 0.315, 0.315),
			CFrame.new(0, 0, 0.02 + i * 0.1) * RY, Color3.fromRGB(34, 36, 42))
	end
	saw.add("body", Enum.PartType.Ball, Vector3.new(0.32, 0.32, 0.32), CFrame.new(0, 0, 0.4),
		Color3.fromRGB(56, 58, 64))
	-- cabo e gatilho
	saw.add("body", Enum.PartType.Cylinder, Vector3.new(0.38, 0.15, 0.15),
		CFrame.new(0, -0.22, 0.24) * CFrame.Angles(math.rad(12), 0, 0) * RZ, Color3.fromRGB(26, 28, 34))
	saw.add("body", Enum.PartType.Ball, Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, -0.07, 0.08),
		Color3.fromRGB(230, 170, 40), Enum.Material.Neon)
	saw.add("body", Enum.PartType.Ball, Vector3.new(0.08, 0.08, 0.08), CFrame.new(0, 0.12, 0.2),
		Color3.fromRGB(255, 120, 90), Enum.Material.Neon)
	-- caixa de engrenagem
	saw.add("body", Enum.PartType.Cylinder, Vector3.new(0.2, 0.21, 0.21), CFrame.new(0, 0, -0.12) * RY,
		Color3.fromRGB(140, 146, 154), Enum.Material.Metal)
	for i = 0, 3 do
		local a = math.rad(i * 90 + 45)
		saw.add("body", Enum.PartType.Ball, Vector3.new(0.07, 0.07, 0.07),
			CFrame.new(math.cos(a) * 0.085, math.sin(a) * 0.085, -0.12), Color3.fromRGB(60, 62, 68), Enum.Material.Metal)
	end
	saw.add("body", Enum.PartType.Cylinder, Vector3.new(0.16, 0.13, 0.13), CFrame.new(0, 0, -0.27) * RY,
		Color3.fromRGB(160, 166, 174), Enum.Material.Metal)
	-- bico de irrigacao
	saw.add("body", Enum.PartType.Cylinder, Vector3.new(0.22, 0.045, 0.045),
		CFrame.new(0.1, 0.09, -0.32) * CFrame.Angles(math.rad(-22), 0, 0) * RY,
		Color3.fromRGB(186, 190, 196), Enum.Material.Metal)
	-- guarda curva + suporte
	saw.add("body", Enum.PartType.Ball, Vector3.new(0.78, 0.22, 0.3), CFrame.new(0, 0.3, -0.5),
		Color3.fromRGB(236, 150, 52))
	saw.add("body", Enum.PartType.Cylinder, Vector3.new(0.44, 0.08, 0.08),
		CFrame.new(0, 0.2, -0.27) * CFrame.Angles(math.rad(52), 0, 0) * RZ, Color3.fromRGB(60, 62, 68), Enum.Material.Metal)
	saw.add("body", Enum.PartType.Ball, Vector3.new(0.13, 0.13, 0.13), CFrame.new(0, 0.36, -0.24),
		Color3.fromRGB(40, 42, 46), Enum.Material.Metal)
	for k = 0, 1 do
		saw.add("body", Enum.PartType.Ball, Vector3.new(0.07, 0.07, 0.07),
			CFrame.new(-0.22 + k * 0.44, 0.36, -0.5), Color3.fromRGB(196, 120, 40), Enum.Material.Metal)
	end
	-- disco (grupo spin): lamina, cubo, parafuso, furos e 16 dentes
	saw.add("spin", Enum.PartType.Cylinder, Vector3.new(0.05, 0.68, 0.68), CFrame.new(0, 0, -0.5) * RY,
		Color3.fromRGB(190, 196, 204), Enum.Material.Metal)
	saw.add("spin", Enum.PartType.Cylinder, Vector3.new(0.075, 0.24, 0.24), CFrame.new(0, 0, -0.5) * RY,
		Color3.fromRGB(96, 100, 108), Enum.Material.Metal)
	saw.add("spin", Enum.PartType.Cylinder, Vector3.new(0.085, 0.09, 0.09), CFrame.new(0, 0, -0.5) * RY,
		Color3.fromRGB(210, 214, 220), Enum.Material.Metal)
	for i = 0, 3 do
		local a = math.rad(i * 90 + 45)
		saw.add("spin", Enum.PartType.Cylinder, Vector3.new(0.075, 0.085, 0.085),
			CFrame.new(math.cos(a) * 0.21, math.sin(a) * 0.21, -0.5) * RY, Color3.fromRGB(58, 60, 66), Enum.Material.Metal)
	end
	for i = 0, 15 do
		local a = math.rad(i * 22.5)
		saw.add("spin", nil, Vector3.new(0.11, 0.1, 0.062),
			CFrame.new(math.cos(a) * 0.355, math.sin(a) * 0.355, -0.5) * CFrame.Angles(0, 0, a),
			Color3.fromRGB(214, 220, 228), Enum.Material.Metal)
	end

	-- ============ LUVA CIRURGICA (mao em 1a pessoa) ============
	local function addGlove(rig)
		local glove = Color3.fromRGB(112, 164, 192)
		local gloveDark = Color3.fromRGB(88, 136, 164)
		local gown = Color3.fromRGB(58, 96, 116)
		rig.add("hand", Enum.PartType.Ball, Vector3.new(0.36, 0.42, 0.46),
			CFrame.new(0.20, -0.10, 0.24) * CFrame.Angles(0, 0, math.rad(-14)), glove)
		for i = 0, 3 do
			local z = 0.41 - i * 0.135
			rig.add("hand", Enum.PartType.Cylinder, Vector3.new(0.40, 0.13, 0.13),
				CFrame.new(0.06, 0.09 - i * 0.012, z) * CFrame.Angles(0, math.rad(-8 - i * 3), math.rad(6)), glove)
			rig.add("hand", Enum.PartType.Ball, Vector3.new(0.17, 0.17, 0.17),
				CFrame.new(-0.12, 0.075 - i * 0.012, z - 0.02), gloveDark)
		end
		rig.add("hand", Enum.PartType.Cylinder, Vector3.new(0.34, 0.15, 0.15),
			CFrame.new(0.10, -0.17, 0.16) * CFrame.Angles(0, math.rad(-28), math.rad(-18)), gloveDark)
		rig.add("hand", Enum.PartType.Cylinder, Vector3.new(0.16, 0.34, 0.34),
			CFrame.new(0.24, -0.20, 0.44) * CFrame.Angles(math.rad(-20), math.rad(24), 0) * RY, glove)
		local d = Vector3.new(0.5, -0.52, 0.68).Unit
		local p0 = Vector3.new(0.27, -0.24, 0.48)
		local p1 = p0 + d * 0.62
		local mid = (p0 + p1) * 0.5
		local sleeveCF = CFrame.new(mid, mid + d) * CFrame.Angles(0, math.rad(90), 0)
		rig.add("hand", Enum.PartType.Cylinder, Vector3.new(0.66, 0.40, 0.40), sleeveCF, gown)
	end
	for _, rig in pairs(rigs) do
		addGlove(rig)
	end

	local function setRigVisible(rig, vis)
		if rig.visible == vis then return end
		rig.visible = vis
		for _, e in ipairs(rig.parts) do
			e.p.Parent = vis and camFolder or nil
		end
	end

	-- ============ PARTICULAS DE TRATAMENTO ============
	local fxPart = Instance.new("Part")
	fxPart.Name = "SharkFx"
	fxPart.Anchored = true
	fxPart.CanCollide = false
	fxPart.CanQuery = false
	fxPart.CanTouch = false
	fxPart.CastShadow = false
	fxPart.Transparency = 1
	fxPart.Size = Vector3.new(0.12, 0.12, 0.12)
	fxPart.Parent = camFolder
	local fx = Instance.new("ParticleEmitter")
	fx.Enabled = false
	fx.Rate = 46
	fx.Lifetime = NumberRange.new(0.16, 0.38)
	fx.Speed = NumberRange.new(1.4, 4.4)
	fx.SpreadAngle = Vector2.new(55, 55)
	fx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(1, 0) })
	fx.Color = ColorSequence.new(Color3.fromRGB(255, 220, 140))
	fx.LightEmission = 0.85
	fx.Acceleration = Vector3.new(0, -5, 0)
	fx.Rotation = NumberRange.new(0, 360)
	fx.RotSpeed = NumberRange.new(-200, 200)
	fx.Parent = fxPart

	-- ============ ICONES 3D DAS FERRAMENTAS (ViewportFrame) ============
	local icons = {}
	local function buildIcon(rig)
		local slot = slots and slots[rig.id]
		if not slot or not slot.viewport then return end
		local vp = slot.viewport
		local wm = Instance.new("WorldModel")
		wm.Parent = vp
		local center = Vector3.new(0, 0, 0)
		local n = 0
		for _, e in ipairs(rig.parts) do
			if e.group ~= "hand" then
				center = center + e.cf.Position
				n = n + 1
			end
		end
		if n == 0 then return end
		center = center / n
		local radius = 0.3
		for _, e in ipairs(rig.parts) do
			if e.group ~= "hand" then
				local c = e.p:Clone()
				for _, ch in ipairs(c:GetChildren()) do
					if ch:IsA("Light") then ch:Destroy() end
				end
				c.Anchored = true
				c.CanCollide = false
				c.CanQuery = false
				c.CFrame = e.cf
				c.Parent = wm
				local sz = e.p.Size
				local reach = (e.cf.Position - center).Magnitude + math.max(sz.X, sz.Y, sz.Z) * 0.75
				if reach > radius then radius = reach end
			end
		end
		local cam = Instance.new("Camera")
		cam.FieldOfView = 26
		local dir = Vector3.new(0.95, 0.6, -1.3).Unit
		local dist = radius / math.tan(math.rad(13)) * 1.02
		cam.CFrame = CFrame.lookAt(center + dir * dist, center)
		cam.Parent = vp
		vp.CurrentCamera = cam
		wm.WorldPivot = CFrame.new(center)
		table.insert(icons, {model = wm, center = center, phase = (#icons + 1) * 1.25})
	end
	for _, rig in pairs(rigs) do
		buildIcon(rig)
	end

	local lastFixedCount = 0
	local lastAnes = 0
	local snapPulse = 0

	RunService:BindToRenderStep("SharkViewmodel", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local now = os.clock()
		local s = state
		local playing = s ~= nil and s.phase == "playing"
		local treating = playing and s.treating ~= nil
		local using = playing and (holding or treating)
		local activeTool = selectedTool

		-- pulso de "encaixe" quando um dente e concluido ou uma dose e aplicada
		if s then
			if (s.fixed or 0) > lastFixedCount then snapPulse = 1 end
			lastFixedCount = s.fixed or 0
			if (s.anesthesia or 0) > lastAnes + 8 then snapPulse = 1 end
			lastAnes = s.anesthesia or 0
		end
		snapPulse = math.max(0, snapPulse - dt * 3.2)

		local md = UserInputService:GetMouseDelta()
		for _, rig in pairs(rigs) do
			rig.swayX = lerp(rig.swayX, clamp(-md.X * 0.0035, -0.07, 0.07), math.min(1, dt * 9))
			rig.swayY = lerp(rig.swayY, clamp(-md.Y * 0.0035, -0.07, 0.07), math.min(1, dt * 9))
		end
		for _, ic in ipairs(icons) do
			ic.model:PivotTo(CFrame.new(ic.center) * CFrame.Angles(0, now * 0.65 + ic.phase, 0))
		end

		for _, rig in pairs(rigs) do
			local active = (rig.id == activeTool) and (s == nil or s.phase ~= "dead")
			setRigVisible(rig, active)
			if active then
				rig.useT = lerp(rig.useT, using and 1 or 0, math.min(1, dt * 8))
				local t = now
				local blend = rig.useT
				local base = cam.CFrame * rig.offset
					* CFrame.new(
						rig.swayX + math.sin(t * 1.55 + 0.6) * 0.008,
						rig.swayY + math.sin(t * 2.1) * 0.010,
						0)
					* CFrame.Angles(rig.swayY * 0.8, -rig.swayX * 0.8, rig.swayX * 0.4)

				if rig.kind == "syringe" then
					rig.slide = lerp(rig.slide, -0.02 - blend * 0.05 - snapPulse * 0.15, math.min(1, dt * 14))
					base = base * CFrame.new(0, -0.015 * blend, -0.07 * blend + snapPulse * 0.03)
						* CFrame.Angles(0.03 * blend, 0, 0)
				elseif rig.kind == "mirror" then
					rig.headTilt = math.sin(t * 2.3) * 0.08 * blend
					rig.headYaw = math.sin(t * 1.7) * (0.10 + 0.35 * blend)
					base = base * CFrame.new(0, 0.015 * blend, -0.03 * blend)
						* CFrame.Angles(math.sin(t * 1.9) * 0.05 * blend, math.sin(t * 1.3) * 0.10 * blend, 0)
				elseif rig.kind == "drill" then
					rig.spinSpeed = lerp(rig.spinSpeed, 4 + 42 * blend, math.min(1, dt * 7))
					rig.spin = rig.spin + dt * rig.spinSpeed
					local sh = 0.003 + 0.007 * blend
					base = base * CFrame.new(math.sin(t * 97) * sh, math.sin(t * 83 + 1) * sh, -0.05 * blend)
						* CFrame.Angles(math.sin(t * 91) * 0.012 * blend, math.sin(t * 77) * 0.010 * blend, math.sin(t * 89) * 0.015 * blend)
				elseif rig.kind == "pliers" then
					rig.pinch = (0.06 + 0.24 * blend * (0.5 + 0.5 * math.sin(t * 9.5))) + snapPulse * 0.22
					base = base * CFrame.new(0, 0, -0.04 * blend + snapPulse * 0.04)
						* CFrame.Angles(0.02 * math.sin(t * 2.2), 0, 0)
				elseif rig.kind == "saw" then
					rig.spinSpeed = lerp(rig.spinSpeed, 2 + 30 * blend, math.min(1, dt * 6))
					rig.spin = rig.spin + dt * rig.spinSpeed
					local sh = 0.002 + 0.009 * blend
					base = base * CFrame.new(math.sin(t * 71) * sh, math.sin(t * 67 + 1) * sh, -0.04 * blend)
						* CFrame.Angles(math.sin(t * 63) * 0.012 * blend, math.sin(t * 59) * 0.010 * blend, math.sin(t * 79) * 0.016 * blend)
				end

				for _, e in ipairs(rig.parts) do
					local cf = e.cf
					if rig.kind == "syringe" and e.group == "plunger" then
						cf = CFrame.new(0, 0, rig.slide) * cf
					elseif rig.kind == "mirror" and e.group == "head" then
						local p = rig.pivot or Vector3.new(0, 0, -0.46)
						cf = CFrame.new(p) * CFrame.Angles(rig.headTilt or 0, rig.headYaw or 0, 0) * CFrame.new(-p) * cf
					elseif rig.kind == "drill" and e.group == "spin" then
						cf = CFrame.Angles(0, 0, rig.spin) * cf
					elseif rig.kind == "saw" and e.group == "spin" then
						local p = rig.pivot or Vector3.new(0, 0, -0.50)
						cf = CFrame.new(p) * CFrame.Angles(0, 0, rig.spin) * CFrame.new(-p) * cf
					elseif rig.kind == "pliers" and (e.group == "halfL" or e.group == "halfR") then
						local p = rig.pivot or Vector3.new(0, 0, -0.28)
						local sgn = (e.group == "halfL") and -1 or 1
						cf = CFrame.new(p) * CFrame.Angles(0, sgn * (rig.pinch or 0), 0) * CFrame.new(-p) * cf
					end
					e.p.CFrame = base * cf
				end
			end
		end

		-- faiscas / brilho no dente sendo tratado
		if treating and s and s.treating and s.treating.tooth then
			local tname, tpart, tpos = aimTooth()
			if tname and tpos then
				fxPart.CFrame = CFrame.new(tpos)
				local tool = s.treating.tool or activeTool
				if tool == "drill" or tool == "saw" then
					fx.Color = ColorSequence.new(Color3.fromRGB(255, 190, 90))
					fx.Speed = NumberRange.new(2.0, 5.5)
					fx.Rate = 58
				elseif tool == "mirror" then
					fx.Color = ColorSequence.new(Color3.fromRGB(170, 220, 255))
					fx.Speed = NumberRange.new(0.6, 1.8)
					fx.Rate = 18
				elseif tool == "syringe" then
					fx.Color = ColorSequence.new(Color3.fromRGB(170, 255, 130))
					fx.Speed = NumberRange.new(0.8, 2.2)
					fx.Rate = 26
				else
					fx.Color = ColorSequence.new(Color3.fromRGB(240, 240, 255))
					fx.Speed = NumberRange.new(1.2, 3.0)
					fx.Rate = 34
				end
				fx.Enabled = true
			else
				fx.Enabled = false
			end
		else
			fx.Enabled = false
		end
	end)
end

-- ============================================================
-- ANIMACAO DO TUBARAO NO CLIENTE (mandibula + dentes)
-- ============================================================
do
	local sw = Workspace:WaitForChild("SharkWorld", 45)
	if sw then
		local shark = sw:WaitForChild("Shark", 20)
		local jaw = shark and shark:FindFirstChild("LowerJawModel")
		-- dobradica no mundo: origem (0,12.2,3) + (0,-2.6,5.3)
		local hinge = CFrame.new(0, 9.6, 8.3)
		if jaw then
			jaw.WorldPivot = hinge
		end

		local teeth = {}
		local decoRel = setmetatable({}, {__mode = "k"})
		local scanned = false
		local scanTries = 0
		local function scanTeeth()
			for _, d in ipairs(sw:GetDescendants()) do
				if d:IsA("BasePart") and d:GetAttribute("IsTooth") then
					local nm = d:GetAttribute("ToothName")
					if nm and not teeth[nm] then
						teeth[nm] = {
							part = d, baseCF = d.CFrame,
							lower = (jaw ~= nil and d:IsDescendantOf(jaw)) or false,
							prevFixed = nil, popT = nil, popBase = nil,
						}
					end
				end
			end
			local total = 0
			for _ in pairs(teeth) do total = total + 1 end
			scanTries = scanTries + 1
			if total >= 19 or scanTries >= 120 then
				scanned = true
			end
			return total
		end

		local snapSnd = Instance.new("Sound")
		snapSnd.SoundId = "rbxasset://sounds/snap.wav"
		snapSnd.Volume = 0.45
		snapSnd.Parent = gui
		local chompSnd = Instance.new("Sound")
		chompSnd.SoundId = "rbxasset://sounds/bass.wav"
		chompSnd.Volume = 0.7
		chompSnd.Parent = gui

		local jawAngle = 0
		local wasDead = false

		RunService:BindToRenderStep("SharkTeeth", Enum.RenderPriority.Camera.Value, function(dt)
			if not jaw then return end
			if not scanned then
				if scanTeeth() < 19 then return end
			end
			local now = os.clock()
			local s = state
			local alive = s ~= nil and (s.phase == "playing" or s.phase == "reward")
			local dead = s ~= nil and s.phase == "dead"
			local stressN = s and clamp((s.stress or 0) / 100, 0, 1) or 0
			local thr = s and (s.thrash or 0) or 0

			if dead and not wasDead then
				wasDead = true
				chompSnd.TimePosition = 0
				pcall(function() chompSnd:Play() end)
			elseif not dead then
				wasDead = false
			end

			-- mandibula: respira, abre mais com estresse, morde ao morrer
			local target
			if dead then
				target = math.rad(8.2)
			elseif alive then
				local breath = 0.5 + 0.5 * math.sin(now * (1.0 + stressN * 1.7))
				target = -(math.rad(0.8) + math.rad(1.9) * breath * (0.5 + stressN))
				if thr > 0.05 then
					target = target + thr * math.sin(now * 33) * math.rad(2.0)
				end
			else
				target = 0
			end
			jawAngle = lerp(jawAngle, target, math.min(1, dt * (dead and 16 or 3.5)))
			local roll = thr * math.sin(now * 29 + 1.1) * math.rad(0.9)
			local jawCF = hinge * CFrame.Angles(jawAngle + math.rad(0.35) * math.sin(now * 1.3), 0, roll)
			jaw:PivotTo(jawCF)
			local jawDelta = jawCF * hinge:Inverse()

			local tr = alive and s and s.treating or nil
			local activeName = tr and tr.tooth or nil

			for name, ti in pairs(teeth) do
				local rest = ti.lower and (jawDelta * ti.baseCF) or ti.baseCF
				local anim = rest
				local moved = ti.lower
				local rec = s and s.teeth and s.teeth[name]
				local fixedNow = (rec ~= nil and rec.fixed == true)
				if ti.prevFixed == nil then
					ti.prevFixed = fixedNow
				elseif fixedNow and not ti.prevFixed then
					ti.popT = now
					ti.popBase = ti.part.Size
					snapSnd.PlaybackSpeed = 0.92 + math.random() * 0.22
					snapSnd.TimePosition = 0
					pcall(function() snapSnd:Play() end)
				end
				ti.prevFixed = fixedNow
				if ti.popT then
					local el = now - ti.popT
					if el >= 0.34 then
						if ti.popBase then ti.part.Size = ti.popBase end
						ti.popT = nil
					else
						local f = 1 + 0.22 * math.sin((el / 0.34) * math.pi)
						ti.part.Size = (ti.popBase or ti.part.Size) * f
						moved = true
					end
				end
				if tr and name == activeName then
					local speed, amp, twist
					if tr.kind == "examine" then
						speed, amp, twist = 8, 0.03, 0.05
					elseif tr.tool == "drill" then
						speed, amp, twist = 47, 0.035, 0.9
					elseif tr.tool == "saw" then
						speed, amp, twist = 33, 0.07, 1.1
					elseif tr.tool == "pliers" then
						speed, amp, twist = 21, 0.06, 0.8
					else
						speed, amp, twist = 13, 0.025, 0.5
					end
					local scale = 0.35 + 0.65 * clamp(tr.progress or 0.15, 0, 1)
					local a = math.sin(now * speed) * amp * scale
					local b = math.cos(now * speed * 1.37 + 0.4) * amp * scale
					anim = rest * CFrame.new(a * 0.3, b * 0.22, 0)
						* CFrame.Angles(a * twist, b * twist * 0.9, a * twist * 0.7)
					moved = true
				end
				if moved then
					ti.part.CFrame = anim
					for _, ch in ipairs(ti.part:GetChildren()) do
						if ch:IsA("BasePart") then
							local rel = decoRel[ch]
							if not rel then
								rel = ti.baseCF:Inverse() * ch.CFrame
								decoRel[ch] = rel
							end
							ch.CFrame = anim * rel
						end
					end
				end
			end
		end)
	end
end
