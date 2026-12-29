--[[
  SHARK DENTIST — instalador para Roblox Studio (Command Bar)
  Cole TODO este arquivo no Command Bar do Roblox Studio (View > Command Bar) e aperte Enter.
  Depois aperte F5 (Play) para jogar.

  O que este script faz:
    - instala ServerScriptService.SharkServer (mundo, tubarão, regras, vitais, eventos)
    - instala StarterPlayer.StarterPlayerScripts.SharkClient (HUD, mira, telas)
    - limpa instalações antigas (SharkWorld / remotes / scripts)
  Nada é alterado fora do place aberto.
]]
local StarterPlayer = game:GetService("StarterPlayer")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SERVER_SRC = [====[
-- Shark Dentist — servidor autoritativo (Roblox)
-- Instalado por Installer.lua em ServerScriptService/SharkServer
-- Todo o estado do jogo (dentes, vitais, ferramentas, eventos) roda aqui.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local TOOL_ORDER = {"syringe", "mirror", "drill", "pliers", "saw"}
local TOOL_LABEL = {syringe = "Seringa", mirror = "Espelho", drill = "Broca", pliers = "Alicate", saw = "Serra"}
local ISSUE_TOOL = {CARIE = "drill", TARTARO = "saw", FRATURA = "pliers", ABSCESS = "syringe"}
local ISSUE_LABEL = {CARIE = "Cárie", TARTARO = "Tártaro", FRATURA = "Dente fraturado", ABSCESS = "Abscesso"}
local TOOL_SPEED = {drill = 0.55, saw = 0.48, pliers = 0.55, syringe = 0.75}
local TOOL_PAIN = {drill = 2.0, saw = 3.4, pliers = 2.6, syringe = 1.2}
local TOOL_DRAIN = {drill = 4.2, saw = 5.0}

local WORLD_NAME = "SharkWorld"

local function ensureFolder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

local RDIR = ensureFolder(ReplicatedStorage, "SharkDentist")
local function ensureRemote(name)
	local r = RDIR:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = RDIR
	end
	return r
end
local ActionRemote = ensureRemote("Action")
local StateRemote = ensureRemote("State")

local function clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

local function newPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Color = props.Color or Color3.fromRGB(120, 120, 120)
	p.Size = props.Size or Vector3.new(1, 1, 1)
	p.CFrame = props.CFrame or CFrame.new(0, 0, 0)
	p.Name = props.Name or "Part"
	p.CanCollide = props.CanCollide == true
	p.CastShadow = props.CastShadow ~= false
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Parent = props.Parent
	return p
end

-- ============================================================
-- MUNDO: clínica subterrânea + tubarão gigante
-- ============================================================
local world = {}
world.lights = {}
world.monitorLights = {}
world.toothParts = {}
world.toothInfo = {}

local SKIN = Color3.fromRGB(86, 98, 106)
local SKIN_DARK = Color3.fromRGB(58, 68, 76)
local BELLY = Color3.fromRGB(186, 186, 176)
local GUM = Color3.fromRGB(152, 74, 84)
local GUM_LIGHT = Color3.fromRGB(176, 98, 102)
local TEETH = Color3.fromRGB(238, 231, 210)
local MOUTH_DARK = Color3.fromRGB(46, 12, 14)
local TOOTH_SIZE = Vector3.new(0.82, 1.35, 0.62)

local function toothArc(i, count, zBase, zDepth, radius)
	local t = (i - 0.5) / count
	local ang = math.rad(-58 + 116 * t)
	local x = math.sin(ang) * radius
	local z = zBase - math.cos(ang) * zDepth
	return x, z, ang
end

local function buildShark(parent, lamps)
	local shark = Instance.new("Model")
	shark.Name = "Shark"
	shark.Parent = parent
	world.shark = shark

	local function sp(name, size, cf, color, material)
		return newPart({Name = name, Size = size, CFrame = cf, Color = color,
			Material = material or Enum.Material.SmoothPlastic, Parent = shark, CanCollide = false})
	end

	-- corpo e cabeça
	sp("Body", Vector3.new(19, 14, 26), CFrame.new(0, 11, 25), SKIN)
	sp("Belly", Vector3.new(16, 5, 23), CFrame.new(0, 5.4, 25), BELLY)
	sp("Head", Vector3.new(17, 5.4, 18), CFrame.new(0, 12.2, 5.0), SKIN)
	sp("Snout", Vector3.new(13.5, 3.4, 5.5), CFrame.new(0, 11.0, -2.0), SKIN)
	sp("DorsalFin", Vector3.new(1.6, 7, 8), CFrame.new(0, 19.5, 23) * CFrame.Angles(math.rad(-18), 0, 0), SKIN_DARK)
	sp("TailFin", Vector3.new(1.4, 11, 7), CFrame.new(0, 15, 39) * CFrame.Angles(math.rad(25), 0, 0), SKIN_DARK)

	-- olhos e guelras
	for _, side in ipairs({-1, 1}) do
		local eye = newPart({Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.new(1.25, 1.25, 1.25),
			CFrame = CFrame.new(side * 8.3, 11.4, 2.2), Color = Color3.fromRGB(8, 8, 10), Parent = shark, CanCollide = false})
		sp("EyeGlow", Vector3.new(0.3, 0.3, 0.12), CFrame.new(side * 8.95, 11.55, 1.9), Color3.fromRGB(220, 220, 200))
		for g = 1, 4 do
			sp("Gill" .. g, Vector3.new(0.25, 3.4, 0.5), CFrame.new(side * 9.55, 10.5, 8 + g * 1.1), Color3.fromRGB(30, 36, 42))
		end
	end

	-- boca: cavidade escura, garganta, língua
	sp("MouthCavity", Vector3.new(13.6, 5.2, 11), CFrame.new(0, 7.6, 8.2), MOUTH_DARK, Enum.Material.SmoothPlastic)
	sp("Throat", Vector3.new(9, 4.4, 3), CFrame.new(0, 7.4, 14.3), Color3.fromRGB(6, 4, 5))
	sp("Tongue", Vector3.new(9.5, 0.7, 8), CFrame.new(0, 5.6, 6.4), Color3.fromRGB(122, 48, 58))

	-- gengiva superior
	local upperGum = newPart({Name = "UpperGum", Size = Vector3.new(13.6, 1.15, 9.8),
		CFrame = CFrame.new(0, 9.28, 3.45), Color = GUM, Parent = shark, CanCollide = false})

	-- mandíbula inferior (modelo que gira em torno da dobradiça)
	local jaw = Instance.new("Model")
	jaw.Name = "LowerJawModel"
	jaw.Parent = shark
	local hingeCF = CFrame.new(0, 5.4, 11.4)
	world.hingeCF = hingeCF
	world.jawModel = jaw

	local function jp(name, size, cf, color, material)
		return newPart({Name = name, Size = size, CFrame = cf, Color = color,
			Material = material or Enum.Material.SmoothPlastic, Parent = jaw, CanCollide = false})
	end
	jp("LowerJaw", Vector3.new(15.5, 2.3, 15.0), CFrame.new(0, 4.35, 4.5), SKIN_DARK)
	jp("LowerBelly", Vector3.new(11, 1.0, 12), CFrame.new(0, 3.35, 4.6), BELLY)
	jp("LowerGum", Vector3.new(13.2, 1.0, 9.6), CFrame.new(0, 5.65, 4.0), GUM_LIGHT)
	jaw.WorldPivot = hingeCF

	-- dentes
	local teethFolder = Instance.new("Folder")
	teethFolder.Name = "Teeth"
	teethFolder.Parent = parent

	local function addTooth(name, cf, holder)
		local p = newPart({Name = "Tooth_" .. name, Size = TOOTH_SIZE, CFrame = cf,
			Color = TEETH, Parent = holder, CanCollide = false})
		p:SetAttribute("IsTooth", true)
		p:SetAttribute("ToothName", name)
		world.toothParts[p] = true
		world.toothInfo[name] = {part = p, baseCF = cf, baseSize = TOOTH_SIZE,
			broken = false, deco = {}, holder = holder}
		return p
	end

	-- arcadas: 10 superiores + 10 inferiores
	local count = 10
	for i = 1, count do
		local x, z = toothArc(i, count, 3.55, 3.0, 6.15)
		-- superior: pendurado (ponta pra baixo), levemente inclinado
		local upperCF = CFrame.new(x, 8.05, z) * CFrame.Angles(math.rad(7), math.rad((x / 6.15) * 16), math.rad(45))
		local upName = "U" .. i
		addTooth(upName, upperCF, teethFolder)

		-- inferior: em pé (ponta pra cima)
		local xl, zl = toothArc(i, count, 4.15, 3.15, 5.85)
		local lowCF = CFrame.new(xl, 6.55, zl) * CFrame.Angles(math.rad(173), math.rad((-xl / 5.85) * 14), math.rad(45))
		local loName = "L" .. i
		local lp = addTooth(loName, lowCF, jaw)
		-- mantém referência ao holder (jaw) para o PivotTo mover junto
		world.toothInfo[loName].holder = jaw
	end
	return shark, teethFolder
end

local function buildRoom(parent, lamps)
	local old = Workspace:FindFirstChild(WORLD_NAME)
	if old then old:Destroy() end
	for _, n in ipairs({"Baseplate", "SpawnLocation"}) do
		local o = Workspace:FindFirstChild(n)
		if o then o:Destroy() end
	end
	local root = Instance.new("Folder")
	root.Name = WORLD_NAME
	root.Parent = Workspace

	-- teto/chão/paredes
	newPart({Name = "Floor", Size = Vector3.new(46, 1, 48), CFrame = CFrame.new(0, -0.5, 8),
		Color = Color3.fromRGB(40, 38, 36), Material = Enum.Material.Concrete, Parent = root, CanCollide = true, CastShadow = false})
	newPart({Name = "Ceiling", Size = Vector3.new(46, 1, 48), CFrame = CFrame.new(0, 25.5, 8),
		Color = Color3.fromRGB(26, 25, 24), Material = Enum.Material.Concrete, Parent = root, CastShadow = false})
	newPart({Name = "WallLeft", Size = Vector3.new(1.2, 25, 48), CFrame = CFrame.new(-22.4, 12.5, 8),
		Color = Color3.fromRGB(58, 54, 49), Material = Enum.Material.Concrete, Parent = root})
	newPart({Name = "WallRight", Size = Vector3.new(1.2, 25, 48), CFrame = CFrame.new(22.4, 12.5, 8),
		Color = Color3.fromRGB(58, 54, 49), Material = Enum.Material.Concrete, Parent = root})
	newPart({Name = "WallFront", Size = Vector3.new(46, 25, 1.2), CFrame = CFrame.new(0, 12.5, -15.4),
		Color = Color3.fromRGB(52, 48, 44), Material = Enum.Material.Concrete, Parent = root})
	newPart({Name = "WallBack", Size = Vector3.new(46, 25, 1.2), CFrame = CFrame.new(0, 12.5, 31.4),
		Color = Color3.fromRGB(44, 40, 36), Material = Enum.Material.Concrete, Parent = root})

	-- rejuntes do piso (lajotas 6x6)
	for i = -3, 3 do
		newPart({Name = "GroutX", Size = Vector3.new(46, 0.04, 0.1), CFrame = CFrame.new(0, 0.02, i * 6),
			Color = Color3.fromRGB(18, 17, 16), Parent = root, CastShadow = false})
	end
	for i = -3, 3 do
		newPart({Name = "GroutZ", Size = Vector3.new(0.1, 0.04, 48), CFrame = CFrame.new(i * 6.5, 0.02, 8),
			Color = Color3.fromRGB(18, 17, 16), Parent = root, CastShadow = false})
	end

	-- manchas de sangue e dreno
	local bloods = {{-4.5, -7, 3.2}, {3.8, -5.5, 2.2}, {1.5, -1.5, 4.2}, {-2.2, 1.2, 2.6}, {7.5, 3.5, 3.0}}
	for i, b in ipairs(bloods) do
		newPart({Name = "Blood" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.06, b[3], b[3]),
			CFrame = CFrame.new(b[1], 0.03, b[2]) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(62, 9, 9), Parent = root, CastShadow = false})
	end
	newPart({Name = "Drain", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.08, 2.4, 2.4),
		CFrame = CFrame.new(0.5, 0.05, -3.5) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(20, 20, 22), Material = Enum.Material.Metal, Parent = root, CastShadow = false})

	-- painéis enferrujados na parede do fundo
	for i, x in ipairs({-14, -5, 6, 15}) do
		newPart({Name = "RustPanel" .. i, Size = Vector3.new(7.5, 8, 0.25), CFrame = CFrame.new(x, 12 + (i % 2) * 2, 30.65),
			Color = Color3.fromRGB(78, 48, 32), Material = Enum.Material.CorrodedMetal, Parent = root})
	end

	-- tubulações
	local pipeMat = Enum.Material.Metal
	local pipeCol = Color3.fromRGB(70, 54, 42)
	newPart({Name = "PipeA", Shape = Enum.PartType.Cylinder, Size = Vector3.new(45, 0.7, 0.7),
		CFrame = CFrame.new(0, 21.5, 30.4), Color = pipeCol, Material = pipeMat, Parent = root})
	newPart({Name = "PipeB", Shape = Enum.PartType.Cylinder, Size = Vector3.new(45, 0.45, 0.45),
		CFrame = CFrame.new(0, 20.4, 30.4), Color = Color3.fromRGB(52, 58, 60), Material = pipeMat, Parent = root})
	for i, x in ipairs({-19.5, -9, 9, 19.5}) do
		newPart({Name = "PipeV" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(24, 0.5, 0.5),
			CFrame = CFrame.new(x, 12.5, 30.3) * CFrame.Angles(0, 0, math.rad(90)),
			Color = pipeCol, Material = pipeMat, Parent = root})
	end

	-- correntes segurando o tubarão no teto
	local chainCol = Color3.fromRGB(64, 64, 70)
	for i, c in ipairs({{-5.4, 0, 8.5}, {5.4, 0, 8.5}, {-4.5, 0, 18}, {4.5, 0, 18}}) do
		newPart({Name = "Chain" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(13, 0.35, 0.35),
			CFrame = CFrame.new(c[1], 19.0, c[3]) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(math.rad(6), 0, 0),
			Color = chainCol, Material = Enum.Material.Metal, Parent = root})
	end

	-- lâmpadas do teto (piscam)
	local fixturePos = {{-11, 24.6, 6}, {11, 24.6, 6}, {-11, 24.6, -7}, {11, 24.6, -7}}
	for i, p in ipairs(fixturePos) do
		newPart({Name = "Fixture" .. i, Size = Vector3.new(4.6, 0.25, 1.1), CFrame = CFrame.new(p[1], p[2] + 0.25, p[3]),
			Color = Color3.fromRGB(30, 30, 32), Material = Enum.Material.Metal, Parent = root, CastShadow = false})
		local bar = newPart({Name = "Lamp" .. i, Size = Vector3.new(4.2, 0.3, 0.85), CFrame = CFrame.new(p[1], p[2], p[3]),
			Color = Color3.fromRGB(206, 224, 198), Material = Enum.Material.Neon, Parent = root, CastShadow = false})
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(200, 224, 194)
		pl.Brightness = 1.5
		pl.Range = 30
		pl.Shadows = false
		pl.Parent = bar
		table.insert(world.lights, {light = pl, base = 1.5, bar = bar, flicker = i == 2 and 0.5 or 0})
	end

	-- luminária cirúrgica sobre a boca
	local opBody = newPart({Name = "SurgicalLamp", Size = Vector3.new(3.6, 0.7, 3.6), CFrame = CFrame.new(0, 23.8, 2.8),
		Color = Color3.fromRGB(52, 52, 56), Material = Enum.Material.Metal, Parent = root, CastShadow = false})
	local lens = newPart({Name = "SurgicalLens", Size = Vector3.new(2.7, 0.14, 2.7), CFrame = CFrame.new(0, 23.42, 2.8),
		Color = Color3.fromRGB(255, 244, 222), Material = Enum.Material.Neon, Parent = root, CastShadow = false})
	local spot = Instance.new("SpotLight")
	spot.Angle = 86
	spot.Range = 46
	spot.Brightness = 2.8
	spot.Color = Color3.fromRGB(255, 242, 218)
	spot.Face = Enum.NormalId.Bottom
	spot.Shadows = true
	spot.Parent = lens
	table.insert(world.lights, {light = spot, base = 2.8, bar = lens, flicker = 0})
	-- haste da luminária
	newPart({Name = "LampArm", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.2, 0.25, 0.25),
		CFrame = CFrame.new(0, 24.7, 2.8), Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Metal, Parent = root})
	newPart({Name = "LampStem", Shape = Enum.PartType.Cylinder, Size = Vector3.new(25, 0.25, 0.25),
		CFrame = CFrame.new(0, 12.8, 2.8) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Metal, Parent = root})
	-- fio da lâmpada (detalhe)
	newPart({Name = "LampWire", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 0.08, 0.08),
		CFrame = CFrame.new(0, 24.3, 2.8), Color = Color3.fromRGB(12, 12, 12), Parent = root})

	-- monitor cardíaco (luz verde constante)
	local stand = newPart({Name = "MonitorStand", Size = Vector3.new(0.6, 4.4, 0.6), CFrame = CFrame.new(-14.5, 2.2, -4.5),
		Color = Color3.fromRGB(38, 38, 42), Material = Enum.Material.Metal, Parent = root})
	local mBody = newPart({Name = "MonitorBody", Size = Vector3.new(4.4, 3.1, 0.55),
		CFrame = CFrame.new(-14.5, 5.6, -4.5) * CFrame.Angles(0, math.rad(-68), 0),
		Color = Color3.fromRGB(28, 28, 32), Parent = root})
	local screen = newPart({Name = "MonitorScreen", Size = Vector3.new(3.8, 2.5, 0.08),
		CFrame = mBody.CFrame * CFrame.new(0, 0, -0.31), Color = Color3.fromRGB(34, 128, 72), Material = Enum.Material.Neon,
		Parent = root, CastShadow = false})
	-- linha de ECG decorativa via SurfaceGui
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(380, 250)
	sg.LightInfluence = 0
	sg.Parent = screen
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(4, 14, 8)
	bg.BorderSizePixel = 0
	bg.Parent = sg
	local ecg = Instance.new("Frame")
	ecg.Size = UDim2.fromOffset(300, 6)
	ecg.Position = UDim2.fromOffset(36, 122)
	ecg.BackgroundColor3 = Color3.fromRGB(80, 255, 140)
	ecg.BorderSizePixel = 0
	ecg.Parent = sg
	world.ecgFrame = ecg
	world.lastPulse = 58
	local ml = Instance.new("PointLight")
	ml.Color = Color3.fromRGB(70, 255, 140)
	ml.Brightness = 1.1
	ml.Range = 17
	ml.Parent = screen
	table.insert(world.monitorLights, ml)

	-- carrinho de instrumentos à direita
	local trolleyTop = newPart({Name = "TrolleyTop", Size = Vector3.new(5, 0.35, 3.2), CFrame = CFrame.new(10.5, 4.1, -6.5),
		Color = Color3.fromRGB(62, 66, 70), Material = Enum.Material.Metal, Parent = root, CanCollide = true})
	for i, off in ipairs({Vector3.new(-2.1, 0, -1.2), Vector3.new(2.1, 0, -1.2), Vector3.new(-2.1, 0, 1.2), Vector3.new(2.1, 0, 1.2)}) do
		newPart({Name = "TrolleyLeg" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(4.0, 0.22, 0.22),
			CFrame = CFrame.new(10.5 + off.X, 2.0, -6.5 + off.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(46, 50, 54), Material = Enum.Material.Metal, Parent = root})
	end
	for i, off in ipairs({Vector3.new(-1.4, 0.2, -0.4), Vector3.new(0.2, 0.2, 0.3), Vector3.new(1.5, 0.2, -0.2)}) do
		newPart({Name = "TrayInstrument" .. i, Size = Vector3.new(1.7, 0.08, 0.18),
			CFrame = CFrame.new(10.5 + off.X, 4.1 + off.Y, -6.5 + off.Z) * CFrame.Angles(0, i * 0.5, 0),
			Color = Color3.fromRGB(180, 185, 188), Material = Enum.Material.Metal, Parent = root})
	end

	-- plataforma do dentista + spawn invisível
	newPart({Name = "Platform", Size = Vector3.new(11, 2.5, 8.5), CFrame = CFrame.new(0, 1.25, -10.5),
		Color = Color3.fromRGB(46, 46, 50), Material = Enum.Material.DiamondPlate, Parent = root, CanCollide = true})
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "OperatorSpawn"
	spawn.Size = Vector3.new(6, 0.4, 5)
	spawn.CFrame = CFrame.new(0, 2.45, -10.5)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = root

	return root
end

local renderLighting = {}
world.lampLights = renderLighting

local function setupLighting()
	Lighting.ClockTime = 0
	Lighting.Brightness = 0.55
	Lighting.Ambient = Color3.fromRGB(18, 14, 14)
	Lighting.OutdoorAmbient = Color3.fromRGB(10, 9, 9)
	Lighting.FogColor = Color3.fromRGB(7, 8, 7)
	Lighting.FogStart = 22
	Lighting.FogEnd = 85
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.15
	Lighting.EnvironmentSpecularScale = 0.08
	for _, e in ipairs(Lighting:GetChildren()) do
		if e:IsA("PostEffect") then
			e:Destroy()
		end
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "SharkCC"
	cc.Brightness = -0.02
	cc.Contrast = 0.16
	cc.Saturation = -0.26
	cc.TintColor = Color3.fromRGB(234, 238, 224)
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "SharkBloom"
	bloom.Intensity = 0.5
	bloom.Size = 22
	bloom.Threshold = 0.93
	bloom.Parent = Lighting
end

setupLighting()
local worldRoot = buildRoom(Workspace, renderLighting)
buildShark(worldRoot, renderLighting)
-- os dentes superiores vão para a pasta, os inferiores ficam dentro do modelo da mandíbula;
-- o cliente coleta todos por atributo IsTooth.
-- ============================================================
-- ESTADO DO JOGO
-- ============================================================

-- nomes ordenados dos dentes (U1..U10, L1..L10)
local TEETH_NAMES = {}
do
	local ups, lows = {}, {}
	for name, _ in pairs(world.toothInfo) do
		if string.sub(name, 1, 1) == "U" then table.insert(ups, name) else table.insert(lows, name) end
	end
	table.sort(ups); table.sort(lows)
	for _, n in ipairs(ups) do table.insert(TEETH_NAMES, n) end
	for _, n in ipairs(lows) do table.insert(TEETH_NAMES, n) end
end

local TEETH_WHITE = Color3.fromRGB(238, 231, 210)
local state = nil
local msgId = 0
local upgrades = {}

local function clearDeco(name)
	local info = world.toothInfo[name]
	if not info then return end
	for _, d in ipairs(info.deco) do
		if d and d.Parent then d:Destroy() end
	end
	info.deco = {}
end

local function addDeco(name, issue)
	local info = world.toothInfo[name]
	if not info then return end
	clearDeco(name)
	local part = info.part
	local cf = part.CFrame
	local function deco(size, rel, color, material, shape)
		local p = newPart({Name = "Deco", Size = size, CFrame = cf * rel, Color = color,
			Material = material or Enum.Material.SmoothPlastic, Parent = part, CanCollide = false, CastShadow = false, Shape = shape})
		table.insert(info.deco, p)
		return p
	end
	if issue == "CARIE" then
		deco(Vector3.new(0.38, 0.34, 0.16), CFrame.new(0.04, 0.22, -0.34), Color3.fromRGB(44, 22, 10))
		deco(Vector3.new(0.24, 0.22, 0.16), CFrame.new(-0.13, -0.2, -0.34), Color3.fromRGB(30, 15, 8))
		deco(Vector3.new(0.18, 0.5, 0.16), CFrame.new(0.22, 0.02, -0.34), Color3.fromRGB(58, 30, 14))
	elseif issue == "TARTARO" then
		deco(Vector3.new(0.8, 0.58, 0.2), CFrame.new(0, -0.42, -0.33), Color3.fromRGB(170, 150, 58), Enum.Material.Slate)
		deco(Vector3.new(0.74, 0.24, 0.22), CFrame.new(0, -0.1, -0.34), Color3.fromRGB(148, 128, 46), Enum.Material.Slate)
		deco(Vector3.new(0.32, 0.42, 0.7), CFrame.new(0.34, -0.35, 0), Color3.fromRGB(156, 136, 50), Enum.Material.Slate)
	elseif issue == "FRATURA" then
		part.Size = Vector3.new(0.98, 0.72, 0.76)
		deco(Vector3.new(0.44, 0.26, 0.2), CFrame.new(0, 0.52, -0.3), Color3.fromRGB(28, 14, 8))
		deco(Vector3.new(0.14, 0.5, 0.16), CFrame.new(0.14, 0.2, -0.36), Color3.fromRGB(22, 10, 6))
	elseif issue == "ABSCESS" then
		deco(Vector3.new(0.56, 0.56, 0.56), CFrame.new(0.42, -0.5, -0.2), Color3.fromRGB(186, 222, 64),
			Enum.Material.Neon, Enum.PartType.Ball)
		deco(Vector3.new(0.36, 0.36, 0.36), CFrame.new(-0.28, -0.72, -0.1), Color3.fromRGB(154, 196, 52),
			Enum.Material.Neon, Enum.PartType.Ball)
		deco(Vector3.new(0.2, 0.55, 0.18), CFrame.new(0.1, -0.62, -0.34), Color3.fromRGB(214, 214, 120))
	end
end

local function cleanTooth(name)
	local info = world.toothInfo[name]
	if not info then return end
	clearDeco(name)
	info.part.Size = info.baseSize
	info.part.Color = Color3.fromRGB(246, 244, 236)
end

local function setMessage(text, kind)
	if type(text) ~= "string" then return end
	msgId = msgId + 1
	state.msgId = msgId
	state.msg = text
	state.msgKind = kind or "info"
end

local function shuffle(t)
	for i = #t, 2, -1 do
		local j = math.random(i)
		t[i], t[j] = t[j], t[i]
	end
end

local function generateTeeth(patient, upg)
	local list = {}
	for _, name in ipairs(TEETH_NAMES) do
		cleanTooth(name)
		list[name] = {issue = nil, hidden = false, revealed = true, fixed = false, progress = 0, exam = 0}
	end
	local count = math.min(3 + patient, 10)
	local pool = {}
	for _, n in ipairs(TEETH_NAMES) do table.insert(pool, n) end
	shuffle(pool)

	local issues = {}
	if patient == 1 then
		issues = {"CARIE", "TARTARO", "FRATURA", "ABSCESS"}
	else
		local weights = {{"CARIE", 0.34}, {"TARTARO", 0.26}, {"FRATURA", 0.22}, {"ABSCESS", 0.18}}
		for i = 1, count do
			local r = math.random()
			local acc = 0
			local pick = "CARIE"
			for _, w in ipairs(weights) do
				acc = acc + w[2]
				if r <= acc then
					pick = w[1]
					break
				end
			end
			issues[i] = pick
		end
		local hasAbscess = false
		for _, v in ipairs(issues) do
			if v == "ABSCESS" then hasAbscess = true end
		end
		if not hasAbscess then issues[count] = "ABSCESS" end
	end

	local hiddenChance = math.min(0.10 + 0.05 * (patient - 1), 0.45)
	local noHidden = patient == 1 or ((upg.reveal or 0) > 0)
	for i = 1, count do
		local toothName = pool[i]
		local rec = list[toothName]
		rec.issue = issues[i] or "CARIE"
		rec.hidden = (not noHidden) and (math.random() < hiddenChance)
		rec.revealed = not rec.hidden
		if not rec.hidden then addDeco(toothName, rec.issue) end
	end
	return list
end

local function resetTools()
	local s = state
	local charge = 1 + 0.30 * (upgrades.battery or 0)
	s.tools.syringe = 4 + 2 * (upgrades.doses or 0)
	s.tools.drill = 100 * charge
	s.tools.saw = 100 * charge
	s.tools.pliers = 100
	s.tools.mirror = 100
end

local function startPatient(patient)
	local s = state
	s.patient = patient
	s.toothList = generateTeeth(patient, upgrades)
	s.total = 0
	for _, rec in pairs(s.toothList) do
		if rec.issue then s.total = s.total + 1 end
	end
	s.fixed = 0
	s.stress = 0
	s.anesthesia = clamp(42 + 5 * (upgrades.bonus or 0), 0, 100)
	s.oxygen = 97
	s.pulse = 56
	s.treating = nil
	s.oxygenHeld = false
	s.jawTarget = 0
	s.thrash = 0
	s.jamTool = nil
	s.jamUntil = 0
	s.blackout = false
	s.blackoutUntil = 0
	s.eventGap = math.max(8.5, 17 - patient)
	s.nextEventAt = os.clock() + s.eventGap + math.random() * 4
	s.rewardCards = nil
	s.deathReason = nil
	s.phase = "playing"
	s.phaseId = (s.phaseId or 0) + 1
	resetTools()
	setMessage("Paciente #" .. patient .. " na cadeira. " .. s.total .. " dentes precisam de tratamento.", "info")
end

local function finishTooth(name, tool)
	local s = state
	local rec = s.toothList[name]
	if not rec or rec.fixed then
		s.treating = nil
		return
	end
	rec.fixed = true
	rec.progress = 1
	rec.exam = 1
	rec.hidden = false
	rec.revealed = true
	s.fixed = s.fixed + 1
	s.treating = nil
	s.stress = clamp(s.stress + (tool == "pliers" and 5 or 2), 0, 100)
	cleanTooth(name)
	setMessage("Dente " .. name .. " tratado! (" .. s.fixed .. "/" .. s.total .. ")", "good")
end

local function die(reason)
	local s = state
	if s.phase ~= "playing" then return end
	s.phase = "dead"
	s.phaseId = (s.phaseId or 0) + 1
	s.deathReason = reason
	s.treating = nil
	s.stress = 100
	s.jawTarget = 1
	s.thrash = 1.6
	s.oxygenHeld = false
	s.blackout = false
	s.jamTool = nil
	local plr = s.player
	if plr and plr.Character then
		local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			hrp.Anchored = true
			local goal = CFrame.lookAt(Vector3.new(0, 6.2, -1.6), Vector3.new(0, 7.6, 4))
			local tw = TweenService:Create(hrp, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {CFrame = goal})
			tw:Play()
		end
	end
	msgId = msgId + 1
	s.msgId = msgId
	s.msg = reason
	s.msgKind = "bad"
end

local UPGRADES = {
	{id = "doses", name = "Caixa de anestesia", desc = "+2 seringas por paciente", max = 3},
	{id = "battery", name = "Bateria reforçada", desc = "+30% de carga na broca e na serra", max = 3},
	{id = "calm", name = "Mãos firmes", desc = "-15% de dor/estresse ao tratar", max = 3},
	{id = "o2", name = "Máscara melhor", desc = "Oxigênio cai 20% mais devagar e enche 25% mais rápido", max = 3},
	{id = "speed", name = "Ferramentas afiadas", desc = "+15% de velocidade de tratamento", max = 3},
	{id = "reveal", name = "Olho clínico", desc = "Revela todos os problemas ocultos ao começar cada paciente", max = 1},
}

local function pickRewards()
	local pool = {}
	for _, u in ipairs(UPGRADES) do
		if (upgrades[u.id] or 0) < u.max then table.insert(pool, u) end
	end
	shuffle(pool)
	local cards = {}
	for i = 1, math.min(3, #pool) do
		local u = pool[i]
		table.insert(cards, {id = u.id, name = u.name, desc = u.desc, lvl = (upgrades[u.id] or 0) + 1})
	end
	while #cards < 3 do
		table.insert(cards, {id = "bonus", name = "Café forte", desc = "Começa cada paciente com +5 de anestesia", lvl = (upgrades.bonus or 0) + 1})
	end
	return cards
end

local function winPatient()
	local s = state
	if s.phase ~= "playing" then return end
	s.phase = "reward"
	s.phaseId = (s.phaseId or 0) + 1
	s.treating = nil
	s.oxygenHeld = false
	s.rewardId = (s.rewardId or 0) + 1
	s.rewardCards = pickRewards()
	if s.patient > (s.best or 0) then s.best = s.patient end
	setMessage("Todos os dentes tratados! O paciente está estável. Escolha uma melhoria.", "good")
end

local function applyUpgrade(id)
	local s = state
	if s.phase ~= "reward" or not s.rewardCards then return end
	local found = false
	for _, c in ipairs(s.rewardCards) do
		if c.id == id then found = true end
	end
	if not found then return end
	if id == "bonus" then
		upgrades.bonus = (upgrades.bonus or 0) + 1
	else
		upgrades[id] = (upgrades[id] or 0) + 1
	end
	startPatient(s.patient + 1)
end

local function triggerEvent(now)
	local s = state
	local patient = s.patient
	local events = {"PAIN", "JAM", "BLACKOUT", "BREATH", "SPASM"}
	local pick = events[math.random(1, #events)]
	if pick == "PAIN" then
		s.thrash = 1.3
		if s.treating and s.treating.kind == "treat" then
			local rec = s.toothList[s.treating.tooth]
			if rec then rec.progress = math.max(0, (rec.progress or 0) - 0.25) end
			s.treating = nil
			s.stress = clamp(s.stress + 18 + 2 * math.min(patient, 6), 0, 99)
			setMessage("PICO DE DOR! O tubarão se debateu, você perdeu o ritmo. Aplique anestesia!", "bad")
		else
			s.stress = clamp(s.stress + 12 + 2 * math.min(patient, 6), 0, 99)
			setMessage("PICO DE DOR! O tubarão se debateu na cadeira.", "bad")
		end
	elseif pick == "JAM" then
		local tool = (math.random() < 0.6) and "drill" or "saw"
		if s.tools[tool] <= 0 then tool = (tool == "drill") and "saw" or "drill" end
		s.jamTool = tool
		s.jamUntil = now + 4.5
		if s.treating and s.treating.tool == tool then s.treating = nil end
		setMessage(TOOL_LABEL[tool] .. " travou! Não use até destravar.", "bad")
	elseif pick == "BLACKOUT" then
		s.blackout = true
		s.blackoutUntil = now + 3.5
		setMessage("Queda de energia! As luzes apagaram — trate no escuro e o estresse sobe.", "bad")
	elseif pick == "BREATH" then
		s.oxygen = clamp(s.oxygen - 15, 0, 100)
		setMessage("O paciente parou de respirar! Segure E / O2 para bombear oxigênio.", "bad")
	else
		s.thrash = 1.0
		s.anesthesia = clamp(s.anesthesia - 7, 0, 100)
		s.stress = clamp(s.stress + 4, 0, 99)
		setMessage("Espasmo! A anestesia está sumindo mais rápido.", "bad")
	end
end

local function tickGame(dt)
	local s = state
	local now = os.clock()
	if s.jamTool and now >= s.jamUntil then
		s.jamTool = nil
	end
	if s.blackout and now >= s.blackoutUntil then
		s.blackout = false
	end
	if s.phase ~= "playing" then return end

	local patient = s.patient
	local chargeMult = 1 + 0.30 * (upgrades.battery or 0)
	local speedMult = 1 + 0.15 * (upgrades.speed or 0)
	local painMult = math.pow(0.85, upgrades.calm or 0)
	local o2DecayMult = math.pow(0.80, upgrades.o2 or 0)
	local o2GainMult = 1 + 0.25 * (upgrades.o2 or 0)

	-- anestesia decai com o tempo
	s.anesthesia = clamp(s.anesthesia - (0.42 + 0.07 * math.min(patient, 9)) * dt, 0, 100)

	-- oxigenio
	local drain = 0.34 * o2DecayMult
	if s.anesthesia > 82 then drain = drain + 1.05 end
	if s.stress > 65 then drain = drain + 0.55 end
	if s.oxygenHeld then
		s.oxygen = clamp(s.oxygen + (13.0 * o2GainMult - drain) * dt, 0, 100)
	else
		s.oxygen = clamp(s.oxygen - drain * dt, 0, 100)
	end

	local tr = s.treating
	local treatingActive = tr ~= nil and tr.kind == "treat"
	local stressRate = 0
	if treatingActive then
		local tool = tr.tool
		local anes = s.anesthesia
		local factor = (anes >= 60 and 0.35) or (anes >= 35 and 0.70) or 1.35
		stressRate = stressRate + (TOOL_PAIN[tool] or 0) * factor * painMult
		if s.blackout then stressRate = stressRate + 3.0 end
		if tool == "saw" then stressRate = stressRate + 0.4 end
		if s.oxygen < 70 then stressRate = stressRate + 0.8 end
	else
		if s.anesthesia >= 22 and s.oxygen >= 78 then
			stressRate = stressRate - 0.85 * (s.oxygen < 85 and 0.5 or 1)
		else
			stressRate = stressRate - 0.18
		end
	end
	if s.oxygen < 70 then
		stressRate = stressRate + (70 - s.oxygen) * 0.045
	end
	s.stress = clamp(s.stress + stressRate * dt, 0, 100)

	-- pulso
	local target = 52 + s.stress * 0.55 + (patient - 1) * 3
	if s.anesthesia > 85 then target = target - 9 end
	if s.oxygen < 75 then target = target + (75 - s.oxygen) * 0.8 end
	s.pulse = clamp(s.pulse + (target - s.pulse) * math.min(1, dt * 1.6), 32, 190)

	-- tratamento em andamento
	if tr then
		local rec = s.toothList[tr.tooth]
		if not rec or rec.fixed or not rec.issue then
			s.treating = nil
		elseif tr.kind == "examine" then
			rec.exam = (rec.exam or 0) + dt * 1.7
			tr.progress = rec.exam
			if rec.exam >= 1 then
				rec.hidden = false
				rec.revealed = true
				rec.exam = 1
				addDeco(tr.tooth, rec.issue)
				s.treating = nil
				setMessage("O espelho revelou: " .. ISSUE_LABEL[rec.issue] .. " no dente " .. tr.tooth .. ".", "good")
			end
		else
			local tool = tr.tool
			local ok = true
			if s.jamTool == tool then
				ok = false
				setMessage(TOOL_LABEL[tool] .. " travou! Espere destravar.", "bad")
			end
			if ok and (tool == "drill" or tool == "saw") then
				if s.tools[tool] <= 0 then
					ok = false
					s.tools[tool] = 0
					setMessage("A carga da " .. TOOL_LABEL[tool]:lower() .. " acabou!", "bad")
				else
					s.tools[tool] = math.max(0, s.tools[tool] - (TOOL_DRAIN[tool] or 0) * dt)
				end
			end
			if ok then
				local spd = (TOOL_SPEED[tool] or 0.5) * speedMult / (1 + 0.05 * (patient - 1))
				tr.progress = clamp((tr.progress or 0) + dt * spd, 0, 1)
				rec.progress = tr.progress
				if tr.progress >= 1 then
					finishTooth(tr.tooth, tool)
				end
			else
				s.treating = nil
			end
		end
	end

	-- eventos aleatorios
	if now >= s.nextEventAt then
		s.nextEventAt = now + s.eventGap * (0.75 + math.random() * 0.5)
		triggerEvent(now)
	end

	if s.stress >= 100 then
		die("O tubarão acordou e te devorou.")
		return
	end
	if s.total > 0 and s.fixed >= s.total then
		winPatient()
	end
end

local function resetRun()
	upgrades = {}
	startPatient(1)
end

-- ============================================================
-- SNAPSHOT + REDE
-- ============================================================
local function buildSnapshot()
	local s = state
	local teeth = {}
	for name, rec in pairs(s.toothList or {}) do
		if rec.issue then
			local hidden = rec.hidden == true and rec.fixed ~= true
			teeth[name] = {
				issue = hidden and "???" or rec.issue,
				hidden = hidden,
				fixed = rec.fixed == true,
				progress = rec.fixed and 1 or (rec.progress or 0),
			}
		end
	end
	local treating = nil
	if s.treating then
		treating = {tooth = s.treating.tooth, tool = s.treating.tool, kind = s.treating.kind, progress = s.treating.progress or 0}
	end
	local tools = {
		syringe = math.floor(s.tools.syringe),
		drill = math.floor(s.tools.drill),
		saw = math.floor(s.tools.saw),
		pliers = 100,
		mirror = 100,
	}
	return {
		phase = s.phase, phaseId = s.phaseId,
		patient = s.patient, total = s.total, fixed = s.fixed, best = s.best or 0,
		stress = s.stress, anesthesia = s.anesthesia, oxygen = s.oxygen, pulse = s.pulse,
		tools = tools,
		treating = treating,
		teeth = teeth,
		jamTool = s.jamTool, blackout = s.blackout == true,
		msg = s.msg, msgId = s.msgId, msgKind = s.msgKind,
		rewardCards = s.rewardCards, rewardId = s.rewardId,
		deathReason = s.deathReason,
		thrash = s.thrash or 0,
		oxygenHeld = s.oxygenHeld == true,
		upgrades = upgrades,
	}
end

local function broadcastState()
	if not state or not state.toothList then return end
	StateRemote:FireAllClients(buildSnapshot())
end

-- ============================================================
-- JOGADOR / SPAWN
-- ============================================================
local function placePlayer(plr)
	local char = plr.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		hrp = char:WaitForChild("HumanoidRootPart", 5)
	end
	if not hrp then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
		hum.AutoRotate = false
	end
	hrp.Anchored = false
	char:PivotTo(CFrame.lookAt(Vector3.new(0, 5.45, -10.5), Vector3.new(0, 7.3, 3)))
	hrp.Anchored = true
	hrp.CanCollide = false
	hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
end

local function onPlayer(plr)
	state.player = plr
	task.spawn(function()
		placePlayer(plr)
		task.wait(0.5)
		StateRemote:FireClient(plr, buildSnapshot())
	end)
	plr.CharacterAdded:Connect(function()
		task.wait(0.15)
		placePlayer(plr)
	end)
end

-- ============================================================
-- AÇÕES DO CLIENTE
-- ============================================================
ActionRemote.OnServerEvent:Connect(function(player, action, a, b)
	if type(action) ~= "string" then return end
	local s = state
	if action == "oxygen" then
		if s.phase == "playing" then s.oxygenHeld = (a == true) end
		return
	elseif action == "upgrade" then
		if type(a) == "string" then applyUpgrade(a) end
		return
	elseif action == "restart" then
		if s.phase == "dead" then
			resetRun()
			task.spawn(function()
				task.wait(0.1)
				placePlayer(player)
			end)
		end
		return
	elseif action == "stop" then
		if s.treating then s.treating = nil end
		return
	elseif action ~= "start" then
		return
	end

	if s.phase ~= "playing" then return end
	local tool = a
	local toothName = b
	local validTool = false
	for _, t in ipairs(TOOL_ORDER) do
		if t == tool then validTool = true end
	end
	if not validTool then return end
	s.treating = nil

	-- seringa: drena abscesso revelado ou aplica dose anestésica
	if tool == "syringe" then
		if type(toothName) == "string" then
			local rec = s.toothList[toothName]
			if rec and rec.issue == "ABSCESS" and not rec.fixed and not rec.hidden then
				s.treating = {kind = "treat", tool = "syringe", tooth = toothName, progress = rec.progress or 0}
				return
			end
		end
		if s.tools.syringe <= 0 then
			setMessage("Sem seringas! Guarde para abscessos e dose com cuidado.", "bad")
			return
		end
		s.tools.syringe = s.tools.syringe - 1
		s.anesthesia = clamp(s.anesthesia + 24, 0, 100)
		s.stress = clamp(s.stress - 5, 0, 100)
		local note = ""
		if s.anesthesia > 90 then
			note = " CUIDADO: risco de overdose — o oxigênio vai despencar."
		end
		setMessage("Dose aplicada. Anestesia: " .. math.floor(s.anesthesia) .. "%." .. note, s.anesthesia > 90 and "bad" or "info")
		return
	end

	if type(toothName) ~= "string" then return end
	local rec = s.toothList[toothName]
	if not rec or not rec.issue or rec.fixed then return end

	if tool == "mirror" then
		if rec.hidden then
			s.treating = {kind = "examine", tool = "mirror", tooth = toothName, progress = rec.exam or 0}
		end
		return
	end

	-- tentou tratar um problema oculto sem espelho: revela agora
	if rec.hidden then
		rec.hidden = false
		rec.revealed = true
		addDeco(toothName, rec.issue)
		setMessage("Problema escondido revelado: " .. ISSUE_LABEL[rec.issue] .. " (" .. toothName .. ").", "info")
	end

	if ISSUE_TOOL[rec.issue] ~= tool then
		local pen = 8 + math.min(s.patient, 8) * 0.5
		s.stress = clamp(s.stress + pen, 0, 100)
		s.thrash = math.max(s.thrash or 0, 0.5)
		setMessage("Ferramenta errada! " .. ISSUE_LABEL[rec.issue] .. " precisa de: " .. TOOL_LABEL[ISSUE_TOOL[rec.issue]] .. ".", "bad")
		-- se o stress estourou, morre aqui mesmo
		if s.stress >= 100 then die("Uma escolha errada de ferramenta foi a gota d'água.") end
		return
	end
	if s.jamTool == tool then
		s.stress = clamp(s.stress + 5, 0, 100)
		setMessage(TOOL_LABEL[tool] .. " está travada! Espere destravar.", "bad")
		if s.stress >= 100 then die("O tubarão acordou com o barulho da ferramenta travada.") end
		return
	end
	if (tool == "drill" or tool == "saw") and s.tools[tool] <= 0 then
		setMessage("Sem carga na " .. TOOL_LABEL[tool]:lower() .. "!", "bad")
		return
	end
	s.treating = {kind = "treat", tool = tool, tooth = toothName, progress = rec.progress or 0}
end)

-- ============================================================
-- LOOPS
-- ============================================================
state = {
	phase = "boot", phaseId = 0, patient = 0, total = 0, fixed = 0,
	stress = 0, anesthesia = 42, oxygen = 97, pulse = 56,
	tools = {syringe = 0, drill = 0, saw = 0, pliers = 100, mirror = 100},
	toothList = {}, treating = nil, jawClose = 0, jawTarget = 0, thrash = 0,
	msg = "", msgId = 0, msgKind = "info", rewardId = 0, best = 0,
}

local lastFrame = os.clock()
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local dt = math.min(0.05, now - lastFrame)
	lastFrame = now
	local s = state

	-- mandíbula: fecha rápido na mordida, abre devagar
	local target = s.jawTarget or 0
	local cur = s.jawClose or 0
	local spd = (target > cur) and 8 or 2.4
	cur = cur + clamp(target - cur, -spd * dt, spd * dt)
	s.jawClose = cur
	local thr = s.thrash or 0
	if thr > 0 then s.thrash = math.max(0, thr - dt * 0.85) end

	local t = now
	local closeAngle = math.rad(13) * cur
	local idle = math.rad(0.55) * math.sin(t * 1.4)
	local shakeAngle = thr * math.sin(t * 37) * math.rad(2.6)
	local shakeRoll = thr * math.sin(t * 31 + 1.3) * math.rad(1.3)
	if world.jawModel then
		world.jawModel:PivotTo(world.hingeCF * CFrame.Angles(closeAngle + shakeAngle + idle, 0, shakeRoll))
	end

	-- luzes (piscam; apagam no evento de queda de energia)
	local lightsOn = not s.blackout
	for _, L in ipairs(world.lights) do
		if L.light then
			L.light.Enabled = lightsOn
			if lightsOn then
				local b = L.base
				if (L.flicker or 0) > 0 then
					local n = math.noise(t * 9 + L.base, 0.5)
					if n > 0.25 then
						b = L.base * (0.4 + 0.6 * (n - 0.25) / 0.75)
					else
						b = L.base * 0.4
					end
				end
				L.light.Brightness = b
			end
		end
	end

	-- monitor: pisca conforme o pulso
	local ml = world.monitorLights[1]
	if ml then
		local interval = 60 / math.max(36, s.pulse or 58)
		if now - (world.lastBeep or 0) >= interval then
			world.lastBeep = now
			ml.Brightness = 2.2
			if world.ecgFrame then
				world.ecgFrame.Position = UDim2.fromOffset(36 + math.random(-6, 6), 122 + math.random(-16, 16))
				world.ecgFrame.Size = UDim2.fromOffset(300 + math.random(-24, 24), 6)
			end
		else
			ml.Brightness = math.max(0.9, ml.Brightness - dt * 6)
		end
	end
end)

-- passo fixo da lógica (10 Hz)
local tickAcc = 0
local tickLast = os.clock()
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	tickAcc = tickAcc + math.min(0.1, now - tickLast)
	tickLast = now
	while tickAcc >= 0.1 do
		tickAcc = tickAcc - 0.1
		tickGame(0.1)
	end
end)

task.spawn(function()
	while true do
		task.wait(0.1)
		broadcastState()
	end
end)

-- inicia a primeira partida e conecta jogadores
resetRun()
Players.PlayerAdded:Connect(onPlayer)
for _, plr in ipairs(Players:GetPlayers()) do
	onPlayer(plr)
end
]====]

local CLIENT_SRC = [====[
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
]====]

local sps = StarterPlayer:WaitForChild("StarterPlayerScripts")

local function removeExisting(parent, name)
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
end

removeExisting(ServerScriptService, "SharkServer")
removeExisting(sps, "SharkClient")
removeExisting(ReplicatedStorage, "SharkDentist")
removeExisting(workspace, "SharkWorld")
removeExisting(workspace, "Baseplate")
removeExisting(workspace, "SpawnLocation")

local serverScript = Instance.new("Script")
serverScript.Name = "SharkServer"
serverScript.Source = SERVER_SRC
serverScript.Parent = ServerScriptService

local clientScript = Instance.new("LocalScript")
clientScript.Name = "SharkClient"
clientScript.Source = CLIENT_SRC
clientScript.Parent = sps

print("[Shark Dentist] instalado com sucesso: SharkServer + SharkClient. Aperte Play (F5).")
