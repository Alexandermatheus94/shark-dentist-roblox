-- Shark Dentist: cliente (HUD, mira, input, telas)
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

-- crosshair
local chDot = mk("Frame", {
	Name = "Crosshair", Size = UDim2.fromOffset(8, 8), AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 6,
}, gui)
mk("UIStroke", {Thickness = 1.5, Color = Color3.fromRGB(0, 0, 0), Transparency = 0.15}, chDot)

local hoverLabel = mk("TextLabel", {
	Name = "HoverLabel", Size = UDim2.fromOffset(520, 22), AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.5, 26), BackgroundTransparency = 1, Text = "",
	Font = Enum.Font.GothamMedium, TextSize = 15, TextColor3 = Color3.fromRGB(240, 240, 240),
	TextStrokeTransparency = 0.25, TextStrokeColor3 = Color3.fromRGB(0, 0, 0), ZIndex = 7,
}, gui)

local promptLabel = mk("TextLabel", {
	Name = "PromptLabel", Size = UDim2.fromOffset(520, 18), AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.5, 90), BackgroundTransparency = 1, Text = "",
	Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Color3.fromRGB(220, 230, 220),
	TextStrokeTransparency = 0.3, TextStrokeColor3 = Color3.fromRGB(0, 0, 0), ZIndex = 7,
}, gui)

local progBg = mk("Frame", {
	Name = "Progress", Size = UDim2.fromOffset(150, 9), AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.5, 72), BackgroundColor3 = Color3.fromRGB(12, 12, 14),
	BackgroundTransparency = 0.25, BorderSizePixel = 0, Visible = false, ZIndex = 7,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 4)}, progBg)
local progFill = mk("Frame", {
	Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(120, 255, 150),
	BorderSizePixel = 0, ZIndex = 8,
}, progBg)
mk("UICorner", {CornerRadius = UDim.new(0, 4)}, progFill)

-- ==== painel de vitais ====
local vitals = mk("Frame", {
	Name = "Vitals", Size = UDim2.fromOffset(306, 178), Position = UDim2.fromOffset(14, 14),
	BackgroundColor3 = Color3.fromRGB(10, 10, 12), BackgroundTransparency = 0.35,
	BorderSizePixel = 0, ZIndex = 5,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 10)}, vitals)

local patLabel = mk("TextLabel", {
	Size = UDim2.fromOffset(284, 22), Position = UDim2.fromOffset(12, 8), BackgroundTransparency = 1,
	Text = "PACIENTE #1", Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = Color3.fromRGB(235, 235, 235),
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
}, vitals)
local teethLabel = mk("TextLabel", {
	Size = UDim2.fromOffset(284, 18), Position = UDim2.fromOffset(12, 29), BackgroundTransparency = 1,
	Text = "Dentes tratados: 0/0", Font = Enum.Font.GothamMedium, TextSize = 13,
	TextColor3 = Color3.fromRGB(170, 205, 175), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
}, vitals)

local bars = {}
local function makeBar(id, labelText, color, y)
	mk("TextLabel", {
		Size = UDim2.fromOffset(82, 16), Position = UDim2.fromOffset(12, y), BackgroundTransparency = 1,
		Text = labelText, Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
	}, vitals)
	local bg = mk("Frame", {
		Size = UDim2.fromOffset(156, 12), Position = UDim2.fromOffset(92, y + 2),
		BackgroundColor3 = Color3.fromRGB(30, 30, 34), BorderSizePixel = 0, ZIndex = 6,
	}, vitals)
	mk("UICorner", {CornerRadius = UDim.new(0, 4)}, bg)
	local fill = mk("Frame", {
		Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 7,
	}, bg)
	mk("UICorner", {CornerRadius = UDim.new(0, 4)}, fill)
	local val = mk("TextLabel", {
		Size = UDim2.fromOffset(44, 16), Position = UDim2.fromOffset(254, y), BackgroundTransparency = 1,
		Text = "0", Font = Enum.Font.Code, TextSize = 12, TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
	}, vitals)
	bars[id] = {fill = fill, val = val}
end
makeBar("stress", "ESTRESSE", Color3.fromRGB(255, 90, 80), 52)
makeBar("anesthesia", "ANESTESIA", Color3.fromRGB(170, 130, 255), 74)
makeBar("oxygen", "OXIGÊNIO", Color3.fromRGB(90, 210, 255), 96)

local pulseDot = mk("Frame", {
	Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(14, 124),
	BackgroundColor3 = Color3.fromRGB(255, 70, 70), BorderSizePixel = 0, ZIndex = 6,
}, vitals)
mk("UICorner", {CornerRadius = UDim.new(0, 6)}, pulseDot)
local pulseLbl = mk("TextLabel", {
	Size = UDim2.fromOffset(190, 18), Position = UDim2.fromOffset(32, 121), BackgroundTransparency = 1,
	Text = "PULSO  58 bpm", Font = Enum.Font.GothamBold, TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 140, 130), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
}, vitals)
local statusLbl = mk("TextLabel", {
	Size = UDim2.fromOffset(282, 30), Position = UDim2.fromOffset(12, 144), BackgroundTransparency = 1,
	Text = "", Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = Color3.fromRGB(255, 150, 140),
	TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
}, vitals)

-- ==== hotbar ====
local hotbar = mk("Frame", {
	Name = "Hotbar", Size = UDim2.fromOffset(430, 84), AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -8), BackgroundColor3 = Color3.fromRGB(10, 10, 12),
	BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 5,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 10)}, hotbar)

local slots = {}
for i, t in ipairs(TOOLS) do
	local btn = mk("TextButton", {
		Size = UDim2.fromOffset(74, 68), Position = UDim2.fromOffset(8 + (i - 1) * 83, 8),
		BackgroundColor3 = Color3.fromRGB(28, 28, 32), BackgroundTransparency = 0.08,
		AutoButtonColor = true, Text = "", ZIndex = 6,
	}, hotbar)
	mk("UICorner", {CornerRadius = UDim.new(0, 7)}, btn)
	mk("Frame", {
		Size = UDim2.new(1, -12, 0, 4), Position = UDim2.fromOffset(6, 6),
		BackgroundColor3 = t.col, BorderSizePixel = 0, ZIndex = 7,
	}, btn)
	mk("TextLabel", {
		Size = UDim2.fromOffset(20, 16), Position = UDim2.fromOffset(6, 12), BackgroundTransparency = 1,
		Text = t.key, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Color3.fromRGB(150, 150, 160), ZIndex = 7,
	}, btn)
	mk("TextLabel", {
		Size = UDim2.new(1, -8, 0, 18), Position = UDim2.fromOffset(4, 30), BackgroundTransparency = 1,
		Text = t.label, Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Color3.fromRGB(240, 240, 240), ZIndex = 7,
	}, btn)
	local stockLbl = mk("TextLabel", {
		Size = UDim2.new(1, -8, 0, 16), Position = UDim2.fromOffset(4, 48), BackgroundTransparency = 1,
		Text = "", Font = Enum.Font.Code, TextSize = 12, TextColor3 = Color3.fromRGB(160, 220, 180), ZIndex = 7,
	}, btn)
	local border = mk("UIStroke", {Thickness = 1.5, Color = Color3.fromRGB(80, 80, 90), Transparency = 0.35}, btn)
	slots[t.id] = {btn = btn, stock = stockLbl, border = border}
end

-- ==== botões de ação (O2 e TRATAR) ====
local useBtn = mk("TextButton", {
	Name = "UseButton", Size = UDim2.fromOffset(128, 64), AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -10, 1, -106), BackgroundColor3 = Color3.fromRGB(70, 40, 14),
	BackgroundTransparency = 0.1, Text = "TRATAR\n(segure)", Font = Enum.Font.GothamBold, TextSize = 15,
	TextColor3 = Color3.fromRGB(255, 220, 170), AutoButtonColor = true, ZIndex = 6,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 12)}, useBtn)

local o2Btn = mk("TextButton", {
	Name = "O2Button", Size = UDim2.fromOffset(96, 88), AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -10, 1, -12), BackgroundColor3 = Color3.fromRGB(16, 46, 60),
	BackgroundTransparency = 0.1, Text = "O2\n(segure)\n[E]", Font = Enum.Font.GothamBold, TextSize = 14,
	TextColor3 = Color3.fromRGB(160, 230, 255), AutoButtonColor = true, ZIndex = 6,
}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 12)}, o2Btn)

-- ==== mensagens ====
local msgLabel = mk("TextLabel", {
	Name = "Message", Size = UDim2.fromOffset(460, 44), AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 12), BackgroundTransparency = 1, Text = "",
	Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = Color3.fromRGB(240, 240, 240),
	TextStrokeTransparency = 0.1, TextStrokeColor3 = Color3.fromRGB(0, 0, 0), TextWrapped = true, ZIndex = 9,
}, gui)

local hint = mk("TextLabel", {
	Name = "Hint", Size = UDim2.fromOffset(640, 34), AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -100), BackgroundTransparency = 1,
	Text = isMobile
		and "Arraste para mirar · segure TRATAR · O2 para oxigênio · toque nas ferramentas para trocar"
		or "1–5 trocam ferramenta · segure CLIQUE (ou F) para tratar · E segura o oxigênio",
	Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Color3.fromRGB(225, 225, 225),
	TextStrokeTransparency = 0.25, TextStrokeColor3 = Color3.fromRGB(0, 0, 0), ZIndex = 8,
}, gui)

-- ==== tela de melhoria (roguelike) ====
local reward = mk("Frame", {
	Name = "Reward", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(4, 6, 8),
	BackgroundTransparency = 0.3, Visible = false, ZIndex = 20, Active = true,
}, gui)
mk("TextLabel", {
	Size = UDim2.fromOffset(700, 40), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.14, 0),
	BackgroundTransparency = 1, Text = "PACIENTE ESTABILIZADO", Font = Enum.Font.GothamBlack,
	TextSize = 30, TextColor3 = Color3.fromRGB(190, 255, 205), ZIndex = 21,
}, reward)
mk("TextLabel", {
	Size = UDim2.fromOffset(700, 24), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.14, 42),
	BackgroundTransparency = 1, Text = "Escolha uma melhoria para o próximo paciente",
	Font = Enum.Font.GothamMedium, TextSize = 15, TextColor3 = Color3.fromRGB(200, 205, 200), ZIndex = 21,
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
	BackgroundTransparency = 1, Text = "VOCÊ FOI DEVORADO", Font = Enum.Font.GothamBlack,
	TextSize = 44, TextColor3 = Color3.fromRGB(255, 70, 60), TextStrokeTransparency = 0.1,
	TextStrokeColor3 = Color3.fromRGB(0, 0, 0), ZIndex = 23,
}, dead)
local deadCause = mk("TextLabel", {
	Size = UDim2.fromOffset(660, 44), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.44, 0),
	BackgroundTransparency = 1, Text = "", Font = Enum.Font.GothamMedium, TextSize = 18,
	TextColor3 = Color3.fromRGB(240, 210, 200), TextWrapped = true, ZIndex = 23,
}, dead)
local deadStats = mk("TextLabel", {
	Size = UDim2.fromOffset(660, 26), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.56, 0),
	BackgroundTransparency = 1, Text = "", Font = Enum.Font.GothamMedium, TextSize = 15,
	TextColor3 = Color3.fromRGB(190, 190, 190), ZIndex = 23,
}, dead)
local retryBtn = mk("TextButton", {
	Size = UDim2.fromOffset(280, 58), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.68, 0),
	BackgroundColor3 = Color3.fromRGB(90, 22, 20), BackgroundTransparency = 0.05,
	Text = "TENTAR DE NOVO", Font = Enum.Font.GothamBold, TextSize = 20,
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
		return res.Instance:GetAttribute("ToothName"), res.Instance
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
		s.btn.BackgroundColor3 = on and Color3.fromRGB(40, 54, 45) or Color3.fromRGB(28, 28, 32)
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
			BackgroundColor3 = Color3.fromRGB(22, 32, 26), BackgroundTransparency = 0.05,
			Text = "", AutoButtonColor = true, ZIndex = 22,
		}, rewardList)
		mk("UICorner", {CornerRadius = UDim.new(0, 10)}, btn)
		mk("UIStroke", {Thickness = 1.5, Color = Color3.fromRGB(100, 200, 130), Transparency = 0.3}, btn)
		mk("TextLabel", {
			Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(12, 7), BackgroundTransparency = 1,
			Text = c.name .. (((c.lvl or 1) > 1) and ("  Nv." .. tostring(c.lvl)) or ""),
			Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = Color3.fromRGB(190, 255, 200),
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23,
		}, btn)
		mk("TextLabel", {
			Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(12, 33), BackgroundTransparency = 1,
			Text = c.desc or "", Font = Enum.Font.Gotham, TextSize = 13,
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
end)
