-- Shark Dentist — servidor autoritativo (Roblox) — v2: visual arredondado + animacoes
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

local cylinderPool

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
	if props.Transparency then p.Transparency = props.Transparency end
	p.Parent = props.Parent
	return p
end

-- helpers arredondados
local function ball(parent, name, size, cf, color, material, transparency)
	return newPart({Name = name, Shape = Enum.PartType.Ball, Size = size, CFrame = cf, Color = color,
		Material = material or Enum.Material.SmoothPlastic, Parent = parent, CanCollide = false, Transparency = transparency})
end
-- cilindro com eixo X por padrao; use cf com giro para Y (Z 90) ou Z (Y 90)
local function cyl(parent, name, length, dia, cf, color, material, transparency)
	return newPart({Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(length, dia, dia), CFrame = cf,
		Color = color, Material = material or Enum.Material.SmoothPlastic, Parent = parent, CanCollide = false, Transparency = transparency})
end
local function vcyl(parent, name, length, dia, pos, color, material, transparency)
	-- cilindro em pe (eixo Y)
	return cyl(parent, name, length, dia, CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, material, transparency)
end
local function zcyl(parent, name, length, dia, cf, color, material, transparency)
	-- cilindro apontando para Z (eixo Z)
	return cyl(parent, name, length, dia, cf * CFrame.Angles(0, math.rad(90), 0), color, material, transparency)
end

-- ============================================================
-- MUNDO: clinica subterranea + tubarao gigante
-- ============================================================
local world = {}
world.lights = {}
world.monitorLights = {}
world.toothParts = {}
world.toothInfo = {}
world.eyeLights = {}

local SKIN = Color3.fromRGB(86, 98, 106)
local SKIN_DARK = Color3.fromRGB(56, 66, 74)
local BELLY = Color3.fromRGB(190, 190, 178)
local GUM = Color3.fromRGB(152, 74, 84)
local GUM_LIGHT = Color3.fromRGB(178, 100, 104)
local TEETH = Color3.fromRGB(238, 231, 210)
local MOUTH_DARK = Color3.fromRGB(40, 10, 12)
local TOOTH_SIZE = Vector3.new(0.82, 1.35, 0.62)

local function toothArc(i, count, zBase, zDepth, radius)
	local t = (i - 0.5) / count
	local ang = math.rad(-58 + 116 * t)
	local x = math.sin(ang) * radius
	local z = zBase - math.cos(ang) * zDepth
	return x, z, ang
end

local function buildShark(parent)
	local shark = Instance.new("Model")
	shark.Name = "Shark"
	shark.Parent = parent
	world.shark = shark

	-- corpo animado (respira / balanca / estremece). A mandibula fica fora desse modelo.
	local body = Instance.new("Model")
	body.Name = "SharkBody"
	body.Parent = shark
	local BODY_PIVOT = CFrame.new(0, 11.8, 12)
	body.WorldPivot = BODY_PIVOT
	world.bodyModel = body
	world.bodyPivot = BODY_PIVOT

	-- === corpo ===
	zcyl(body, "Torso", 27.5, 15.2, CFrame.new(0, 11.4, 24.2), SKIN, Enum.Material.SmoothPlastic)
	ball(body, "Shoulder", Vector3.new(16.8, 15.6, 16.0), CFrame.new(0, 11.4, 11.6), SKIN)
	ball(body, "Belly", Vector3.new(14.6, 7.4, 20.0), CFrame.new(0, 6.0, 21.8), BELLY)
	ball(body, "TailTaper", Vector3.new(10.5, 9.2, 11.0), CFrame.new(0, 11.2, 36.4), SKIN)
	ball(body, "DorsalFin", Vector3.new(1.6, 7.8, 9.4), CFrame.new(0, 18.9, 21.8) * CFrame.Angles(math.rad(-20), 0, 0), SKIN_DARK)
	ball(body, "DorsalFin2", Vector3.new(1.2, 3.2, 4.0), CFrame.new(0, 16.0, 33.6) * CFrame.Angles(math.rad(-16), 0, 0), SKIN_DARK)
	ball(body, "TailUpper", Vector3.new(1.5, 7.8, 7.0), CFrame.new(0, 17.0, 40.0) * CFrame.Angles(math.rad(28), 0, 0), SKIN_DARK)
	ball(body, "TailLower", Vector3.new(1.3, 5.0, 5.0), CFrame.new(0, 11.0, 40.6) * CFrame.Angles(math.rad(-32), 0, 0), SKIN_DARK)
	for _, side in ipairs({-1, 1}) do
		ball(body, "PectoralFin", Vector3.new(7.8, 1.7, 5.6),
			CFrame.new(side * 8.6, 8.2, 12.0) * CFrame.Angles(math.rad(-8), math.rad(side * 22), math.rad(side * 34)), SKIN_DARK)
		ball(body, "PelvicFin", Vector3.new(4.6, 1.2, 3.4),
			CFrame.new(side * 5.6, 6.6, 27.0) * CFrame.Angles(0, math.rad(side * 14), math.rad(side * 26)), SKIN_DARK)
	end

	-- === cabeca ===
	ball(body, "Head", Vector3.new(17.2, 10.6, 16.6), CFrame.new(0, 12.6, 4.6), SKIN)
	ball(body, "Snout", Vector3.new(14.2, 6.0, 9.8), CFrame.new(0, 11.35, -1.6), SKIN)
	ball(body, "SnoutTip", Vector3.new(10.6, 4.2, 6.0), CFrame.new(0, 10.9, -4.8), SKIN)
	for _, side in ipairs({-1, 1}) do
		ball(body, "LipPad", Vector3.new(4.8, 2.2, 7.4), CFrame.new(side * 4.7, 9.85, 1.6), SKIN_DARK)
		ball(body, "Nostril", Vector3.new(0.46, 0.32, 0.46), CFrame.new(side * 1.15, 11.25, -7.45), Color3.fromRGB(24, 26, 30))
		-- olhos
		ball(body, "Eye", Vector3.new(1.55, 1.55, 1.55), CFrame.new(side * 7.5, 12.7, 1.15), Color3.fromRGB(6, 7, 9))
		local pupil = ball(body, "Pupil", Vector3.new(0.56, 0.56, 0.56), CFrame.new(side * 8.12, 12.78, 0.72),
			Color3.fromRGB(255, 226, 170), Enum.Material.Neon)
		local el = Instance.new("PointLight")
		el.Color = Color3.fromRGB(255, 190, 120)
		el.Brightness = 0.35
		el.Range = 6
		el.Shadows = false
		el.Parent = pupil
		table.insert(world.eyeLights, el)
		-- "sobrancelha" arredondada (deixa a cara brava)
		ball(body, "Brow", Vector3.new(2.1, 0.85, 1.7),
			CFrame.new(side * 7.5, 13.55, 1.05) * CFrame.Angles(0, 0, math.rad(-side * 20)), SKIN_DARK)
		-- guelras
		for g = 1, 4 do
			ball(body, "Gill" .. g, Vector3.new(0.26, 2.7, 0.55),
				CFrame.new(side * 7.35, 11.7, 9.7 + g * 1.05) * CFrame.Angles(0, 0, math.rad(side * 6)), Color3.fromRGB(28, 34, 40))
		end
	end

	-- === boca ===
	ball(body, "MouthCavity", Vector3.new(13.4, 8.4, 14.2), CFrame.new(0, 7.4, 7.6), MOUTH_DARK)
	ball(body, "Throat", Vector3.new(8.6, 5.4, 4.6), CFrame.new(0, 7.1, 14.2), Color3.fromRGB(6, 4, 5))
	-- lingua fica na mandibula (ver abaixo)

	-- === dentes ===
	local teethFolder = Instance.new("Folder")
	teethFolder.Name = "Teeth"
	teethFolder.Parent = body

	local jaw = Instance.new("Model")
	jaw.Name = "LowerJawModel"
	jaw.Parent = shark
	local hingeCF = CFrame.new(0, 5.4, 11.4)
	world.hingeCF = hingeCF
	world.jawModel = jaw

	local function addTooth(name, cf, holderModel)
		local p = newPart({Name = "Tooth_" .. name, Size = TOOTH_SIZE, CFrame = cf,
			Color = TEETH, Parent = holderModel, CanCollide = false})
		p:SetAttribute("IsTooth", true)
		p:SetAttribute("ToothName", name)
		world.toothParts[p] = true
		world.toothInfo[name] = {part = p, baseCF = cf, baseSize = TOOTH_SIZE,
			broken = false, deco = {}, decoRel = {}, holder = holderModel}
		return p
	end

	-- gengiva superior (bolinhas ao redor da arcada) + dentes U1..U10
	local count = 10
	for i = 1, count do
		local x, z, ang = toothArc(i, count, 3.55, 3.0, 6.15)
		ball(body, "UpperGum" .. i, Vector3.new(1.42, 1.15, 1.42),
			CFrame.new(x * 0.96, 9.05, z + 0.42), GUM)
		local upperCF = CFrame.new(x, 8.05, z) * CFrame.Angles(math.rad(7), math.rad((x / 6.15) * 16), math.rad(45))
		addTooth("U" .. i, upperCF, teethFolder)
	end

	-- === mandibula inferior arredondada ===
	ball(jaw, "JawHinge", Vector3.new(8.4, 4.8, 5.2), CFrame.new(0, 4.75, 9.9), SKIN_DARK)
	zcyl(jaw, "JawTube", 17.6, 3.0, CFrame.new(0, 4.55, 4.3), SKIN_DARK)
	ball(jaw, "Chin", Vector3.new(11.4, 4.2, 6.6), CFrame.new(0, 4.85, -3.4), SKIN)
	ball(jaw, "JawBelly", Vector3.new(10.2, 2.1, 12.2), CFrame.new(0, 3.25, 4.5), BELLY)
	ball(jaw, "Tongue", Vector3.new(8.8, 1.35, 8.4), CFrame.new(0, 5.9, 6.9), Color3.fromRGB(126, 50, 60))
	for i = 1, count do
		local xl, zl = toothArc(i, count, 4.15, 3.15, 5.85)
		ball(jaw, "LowerGum" .. i, Vector3.new(1.38, 1.1, 1.38),
			CFrame.new(xl * 0.96, 6.2, zl + 0.42), GUM_LIGHT)
		local lowCF = CFrame.new(xl, 6.55, zl) * CFrame.Angles(math.rad(173), math.rad((-xl / 5.85) * 14), math.rad(45))
		addTooth("L" .. i, lowCF, jaw)
	end
	jaw.WorldPivot = hingeCF

	-- correntes arredondadas do teto ate o tubarao (esta no buildRoom tambem; aqui os ganchos)
	return shark, teethFolder
end

-- corrente de elos arredondados entre dois pontos
local function buildChain(parent, name, top, bottom, linkColor)
	local dir = top - bottom
	local len = dir.Magnitude
	local n = math.max(2, math.floor(len / 0.72))
	local color = linkColor or Color3.fromRGB(64, 64, 72)
	for i = 1, n do
		local p = bottom + dir * ((i - 0.5) / n)
		local link = if i % 2 == 0
			then cyl(parent, name .. "_" .. i, 0.95, 0.24, CFrame.new(p), color, Enum.Material.Metal)
			else cyl(parent, name .. "_" .. i, 0.95, 0.24, CFrame.new(p) * CFrame.Angles(0, math.rad(90), 0), color, Enum.Material.Metal)
		link.CanCollide = false
	end
	ball(parent, name .. "_Hook", Vector3.new(0.7, 0.7, 0.7), CFrame.new(bottom), color, Enum.Material.Metal)
end

local function buildRoom(parent)
	local old = Workspace:FindFirstChild(WORLD_NAME)
	if old then old:Destroy() end
	for _, n in ipairs({"Baseplate", "SpawnLocation"}) do
		local o = Workspace:FindFirstChild(n)
		if o then o:Destroy() end
	end
	local root = Instance.new("Folder")
	root.Name = WORLD_NAME
	root.Parent = Workspace

	-- teto/chao/paredes
	newPart({Name = "Floor", Size = Vector3.new(46, 1, 48), CFrame = CFrame.new(0, -0.5, 8),
		Color = Color3.fromRGB(42, 40, 38), Material = Enum.Material.Concrete, Parent = root, CanCollide = true, CastShadow = false})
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

	-- rodape arredondado nas paredes
	for _, side in ipairs({-1, 1}) do
		vcyl(root, "CoveSide", 1.3, 0.6, Vector3.new(side * 21.65, 0.55, 8), Color3.fromRGB(34, 32, 30), Enum.Material.Concrete)
	end
	-- rejuntes do piso (lajotas 6x6)
	for i = -3, 3 do
		newPart({Name = "GroutX", Size = Vector3.new(46, 0.04, 0.1), CFrame = CFrame.new(0, 0.02, i * 6),
			Color = Color3.fromRGB(18, 17, 16), Parent = root, CastShadow = false})
		newPart({Name = "GroutZ", Size = Vector3.new(0.1, 0.04, 48), CFrame = CFrame.new(i * 6.5, 0.02, 8),
			Color = Color3.fromRGB(18, 17, 16), Parent = root, CastShadow = false})
	end

	-- sangue e poco d'agua (elipses arredondadas)
	local bloods = {{-4.5, -7.0, 3.2, 2.4}, {3.8, -5.5, 2.2, 1.7}, {1.5, -1.5, 4.2, 3.0}, {-2.2, 1.2, 2.6, 2.0}, {7.5, 3.5, 3.0, 2.2}, {-8.5, 2.0, 2.0, 1.5}}
	for i, b in ipairs(bloods) do
		cylinderPool(root, "Blood" .. i, b[3], b[4], b[1], b[2], Color3.fromRGB(62, 9, 9), Enum.Material.SmoothPlastic, 0.15)
	end
	for i, b in ipairs({{-6.5, -2.0, 3.4, 2.2}, {4.5, -11.5, 2.6, 1.8}, {-1.0, 5.5, 4.0, 2.6}}) do
		cylinderPool(root, "Puddle" .. i, b[3], b[4], b[1], b[2], Color3.fromRGB(24, 26, 24), Enum.Material.Glass, 0.55)
	end
	-- dreno redondo com grade
	vcyl(root, "Drain", 0.12, 2.6, Vector3.new(0.5, 0.06, -3.5), Color3.fromRGB(18, 18, 20), Enum.Material.Metal)
	for i = -1, 1 do
		cyl(root, "DrainBar" .. i, 2.1, 0.12, CFrame.new(0.5, 0.12, -3.5 + i * 0.55), Color3.fromRGB(46, 46, 50), Enum.Material.Metal)
	end

	-- paineis enferrujados arredondados na parede do fundo + rebites
	for i, x in ipairs({-14, -5, 6, 15}) do
		ball(root, "RustPanel" .. i, Vector3.new(7.6, 8.4, 0.8), CFrame.new(x, 12 + (i % 2) * 2, 30.7),
			Color3.fromRGB(78, 48, 32), Enum.Material.CorrodedMetal)
		for _, dx in ipairs({-2.6, 2.6}) do
			for _, dy in ipairs({-2.6, 2.6}) do
				ball(root, "Rivet", Vector3.new(0.34, 0.34, 0.34), CFrame.new(x + dx, 12 + (i % 2) * 2 + dy, 30.2),
					Color3.fromRGB(120, 96, 78), Enum.Material.Metal)
			end
		end
	end

	-- tubulacoes arredondadas com flanges, curvas e valvula
	local pipeMat = Enum.Material.Metal
	local pipeCol = Color3.fromRGB(72, 56, 44)
	cyl(root, "PipeA", 45, 0.72, CFrame.new(0, 21.6, 30.3), pipeCol, pipeMat)
	cyl(root, "PipeB", 45, 0.46, CFrame.new(0, 20.3, 30.3), Color3.fromRGB(52, 60, 62), pipeMat)
	local flangeX = {-18, -12, -6, 0, 6, 12, 18}
	for i, x in ipairs(flangeX) do
		cyl(root, "FlangeA" .. i, 0.34, 1.05, CFrame.new(x, 21.6, 30.3), Color3.fromRGB(92, 74, 58), pipeMat)
		cyl(root, "FlangeB" .. i, 0.28, 0.72, CFrame.new(x + 3, 20.3, 30.3), Color3.fromRGB(78, 84, 86), pipeMat)
	end
	for i, x in ipairs({-19.5, -9, 9, 19.5}) do
		vcyl(root, "PipeV" .. i, 25, 0.52, Vector3.new(x, 12.5, 30.2), pipeCol, pipeMat)
		ball(root, "PipeElbow" .. i, Vector3.new(0.9, 0.9, 0.9), CFrame.new(x, 21.6, 30.25), Color3.fromRGB(86, 68, 54), pipeMat)
		vcyl(root, "PipeFlangeV" .. i, 0.3, 0.85, Vector3.new(x, 17.0, 30.2), Color3.fromRGB(92, 74, 58), pipeMat)
	end
	-- valvula (roda) na parede do fundo
	local vx, vy, vz = -9, 15.5, 29.85
	ball(root, "ValveHub", Vector3.new(0.7, 0.7, 0.7), CFrame.new(vx, vy, vz + 0.25), Color3.fromRGB(110, 40, 34), pipeMat)
	for i = 0, 5 do
		cyl(root, "ValveSpoke" .. i, 1.6, 0.13,
			CFrame.new(vx, vy, vz + 0.15) * CFrame.Angles(0, 0, math.rad(i * 60)), Color3.fromRGB(128, 44, 38), pipeMat)
	end

	-- correntes do teto ate o tubarao + 2 correntes soltas com gancho
	buildChain(root, "ChainA", Vector3.new(-4.4, 25.0, 7.0), Vector3.new(-4.4, 17.2, 7.0))
	buildChain(root, "ChainB", Vector3.new(4.4, 25.0, 7.0), Vector3.new(4.4, 17.2, 7.0))
	buildChain(root, "ChainC", Vector3.new(-4.4, 25.0, 16.5), Vector3.new(-4.4, 17.9, 16.5))
	buildChain(root, "ChainD", Vector3.new(4.4, 25.0, 16.5), Vector3.new(4.4, 17.9, 16.5))
	buildChain(root, "ChainLoose1", Vector3.new(-17.5, 25.0, -2.0), Vector3.new(-17.5, 20.4, -2.0))
	buildChain(root, "ChainLoose2", Vector3.new(16.8, 25.0, 4.0), Vector3.new(16.8, 19.6, 4.0))
	for _, p in ipairs({{-4.4, 16.8, 7.0}, {4.4, 16.8, 7.0}, {-4.4, 17.55, 16.5}, {4.4, 17.55, 16.5}}) do
		ball(root, "ChainCollar", Vector3.new(1.1, 0.7, 1.1), CFrame.new(p[1], p[2], p[3]), Color3.fromRGB(70, 70, 78), pipeMat)
	end

	-- lampadas industriais redondas (piscam)
	local fixturePos = {{-11, 6}, {11, 6}, {-11, -7}, {11, -7}}
	for i, p in ipairs(fixturePos) do
		local x, z = p[1], p[2]
		ball(root, "Canopy" .. i, Vector3.new(1.3, 0.4, 1.3), CFrame.new(x, 24.95, z), Color3.fromRGB(30, 30, 34), pipeMat)
		vcyl(root, "LampRod" .. i, 1.9, 0.14, Vector3.new(x, 24.1, z), Color3.fromRGB(38, 38, 42), pipeMat)
		vcyl(root, "LampShade" .. i, 0.5, 2.7, Vector3.new(x, 23.45, z), Color3.fromRGB(34, 34, 38), pipeMat)
		vcyl(root, "LampShadeLip" .. i, 0.16, 2.95, Vector3.new(x, 23.22, z), Color3.fromRGB(52, 52, 56), pipeMat)
		local bulb = ball(root, "Lamp" .. i, Vector3.new(1.35, 1.35, 1.35), CFrame.new(x, 23.05, z),
			Color3.fromRGB(206, 224, 198), Enum.Material.Neon)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(200, 224, 194)
		pl.Brightness = 1.5
		pl.Range = 30
		pl.Shadows = false
		pl.Parent = bulb
		table.insert(world.lights, {light = pl, base = 1.5, bar = bulb, flicker = i == 2 and 0.5 or 0})
	end

	-- luminaria cirurgica redonda sobre a boca (disco + anel de bolinhas + lente)
	ball(root, "SurgMount", Vector3.new(1.6, 0.5, 1.6), CFrame.new(0, 24.95, 2.8), Color3.fromRGB(40, 40, 44), pipeMat)
	vcyl(root, "SurgArm", 1.7, 0.2, Vector3.new(0, 24.1, 2.8), Color3.fromRGB(42, 42, 46), pipeMat)
	ball(root, "SurgJoint", Vector3.new(0.85, 0.85, 0.85), CFrame.new(0, 23.3, 2.8), Color3.fromRGB(64, 64, 70), pipeMat)
	vcyl(root, "SurgicalLamp", 0.7, 4.7, Vector3.new(0, 23.0, 2.8), Color3.fromRGB(52, 52, 56), pipeMat)
	vcyl(root, "SurgRing", 0.32, 4.1, Vector3.new(0, 22.62, 2.8), Color3.fromRGB(86, 86, 92), pipeMat)
	local lens = vcyl(root, "SurgicalLens", 0.2, 3.1, Vector3.new(0, 22.42, 2.8), Color3.fromRGB(255, 244, 222), Enum.Material.Neon)
	for i = 0, 5 do
		local a = math.rad(i * 60)
		ball(root, "SurgBulb" .. i, Vector3.new(0.5, 0.36, 0.5),
			CFrame.new(math.cos(a) * 1.55, 22.4, 2.8 + math.sin(a) * 1.55), Color3.fromRGB(255, 250, 235), Enum.Material.Neon)
	end
	local spot = Instance.new("SpotLight")
	spot.Angle = 86
	spot.Range = 48
	spot.Brightness = 2.9
	spot.Color = Color3.fromRGB(255, 242, 218)
	spot.Face = Enum.NormalId.Bottom
	spot.Shadows = true
	spot.Parent = lens
	table.insert(world.lights, {light = spot, base = 2.9, bar = lens, flicker = 0})

	-- monitor cardiaco redondo (CRT) com ECG via SurfaceGui
	local mcf = CFrame.lookAt(Vector3.new(-13.5, 6.2, -4.5), Vector3.new(0, 6.2, -10))
	ball(root, "MonitorBody", Vector3.new(4.9, 3.6, 1.5), mcf, Color3.fromRGB(30, 30, 34), Enum.Material.SmoothPlastic)
	ball(root, "MonitorBack", Vector3.new(3.4, 2.6, 1.4), mcf * CFrame.new(0, 0, 0.85), Color3.fromRGB(24, 24, 28), Enum.Material.SmoothPlastic)
	local screen = newPart({Name = "MonitorScreen", Size = Vector3.new(3.55, 2.25, 0.12),
		CFrame = mcf * CFrame.new(0, 0, -0.68), Color = Color3.fromRGB(6, 18, 10),
		Material = Enum.Material.Neon, Parent = root, CanCollide = false, CastShadow = false})
	for _, dx in ipairs({-1.68, 1.68}) do
		for _, dy in ipairs({-1.03, 1.03}) do
			ball(root, "ScreenCorner", Vector3.new(0.5, 0.5, 0.5), mcf * CFrame.new(dx, dy, -0.66), Color3.fromRGB(30, 30, 34))
		end
	end
	-- botoes/knobs no painel de baixo
	for i, dx in ipairs({-1.2, -0.7, 0.9, 1.35}) do
		ball(root, "Knob" .. i, Vector3.new(0.3, 0.3, 0.3), mcf * CFrame.new(dx, -1.42, -0.72), Color3.fromRGB(56, 56, 62))
	end
	ball(root, "MonitorLed", Vector3.new(0.24, 0.24, 0.24), mcf * CFrame.new(0.45, -1.42, -0.76), Color3.fromRGB(90, 255, 150), Enum.Material.Neon)
	ball(root, "MonitorJoint", Vector3.new(0.9, 0.9, 0.9), CFrame.new(-13.3, 5.2, -4.1), Color3.fromRGB(50, 50, 56), pipeMat)
	vcyl(root, "MonitorPole", 5.0, 0.3, Vector3.new(-13.3, 2.6, -4.1), Color3.fromRGB(42, 42, 46), pipeMat)
	vcyl(root, "MonitorBase", 0.3, 2.7, Vector3.new(-13.3, 0.18, -4.1), Color3.fromRGB(36, 36, 40), pipeMat)

	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(355, 225)
	sg.LightInfluence = 0
	sg.Parent = screen
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(4, 14, 8)
	bg.BorderSizePixel = 0
	bg.Parent = sg
	for i = 1, 4 do
		local scan = Instance.new("Frame")
		scan.Size = UDim2.new(1, 0, 0, 1)
		scan.Position = UDim2.new(0, 0, 0.22 * i, 0)
		scan.BackgroundColor3 = Color3.fromRGB(20, 70, 40)
		scan.BackgroundTransparency = 0.5
		scan.BorderSizePixel = 0
		scan.Parent = bg
	end
	local ecg = Instance.new("Frame")
	ecg.Size = UDim2.fromOffset(285, 6)
	ecg.Position = UDim2.fromOffset(35, 112)
	ecg.BackgroundColor3 = Color3.fromRGB(90, 255, 150)
	ecg.BorderSizePixel = 0
	ecg.Parent = sg
	world.ecgFrame = ecg
	world.lastPulse = 58
	local bpm = Instance.new("TextLabel")
	bpm.Size = UDim2.fromOffset(140, 26)
	bpm.Position = UDim2.fromOffset(12, 8)
	bpm.BackgroundTransparency = 1
	bpm.Font = Enum.Font.Code
	bpm.TextSize = 20
	bpm.TextColor3 = Color3.fromRGB(120, 255, 170)
	bpm.TextXAlignment = Enum.TextXAlignment.Left
	bpm.Text = "BPM 58"
	bpm.Parent = sg
	world.bpmLabel = bpm
	local ml = Instance.new("PointLight")
	ml.Color = Color3.fromRGB(70, 255, 140)
	ml.Brightness = 1.1
	ml.Range = 18
	ml.Parent = screen
	table.insert(world.monitorLights, ml)

	-- carrinho de instrumentos redondo (bandeja circular + rodinhas)
	local tx, tz = 10.5, -6.5
	vcyl(root, "TrolleyTop", 0.34, 4.6, Vector3.new(tx, 4.1, tz), Color3.fromRGB(70, 74, 78), pipeMat)
	vcyl(root, "TrolleyLip", 0.16, 4.9, Vector3.new(tx, 3.98, tz), Color3.fromRGB(50, 54, 58), pipeMat)
	vcyl(root, "TrolleyShelf", 0.24, 3.6, Vector3.new(tx, 2.15, tz), Color3.fromRGB(58, 62, 66), pipeMat)
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local lx, lz = tx + math.cos(a) * 1.75, tz + math.sin(a) * 1.75
		vcyl(root, "TrolleyLeg" .. i, 3.55, 0.24, Vector3.new(lx, 2.05, lz), Color3.fromRGB(46, 50, 54), pipeMat)
		ball(root, "TrolleyWheel" .. i, Vector3.new(0.62, 0.62, 0.62), CFrame.new(lx, 0.38, lz), Color3.fromRGB(18, 18, 20), Enum.Material.SmoothPlastic)
	end
	for i = 0, 11 do
		local a = math.rad(i * 30)
		ball(root, "TrolleyBead" .. i, Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(tx + math.cos(a) * 2.28, 4.26, tz + math.sin(a) * 2.28), Color3.fromRGB(120, 124, 128), pipeMat)
	end
	-- instrumentos de enfeite na bandeja (arredondados)
	cyl(root, "TraySyringe", 1.5, 0.24, CFrame.new(tx - 1.0, 4.42, tz - 0.35) * CFrame.Angles(0, math.rad(25), 0), Color3.fromRGB(170, 220, 235), Enum.Material.SmoothPlastic)
	cyl(root, "TrayNeedle", 0.8, 0.06, CFrame.new(tx - 0.25, 4.42, tz - 0.7) * CFrame.Angles(0, math.rad(25), 0), Color3.fromRGB(210, 210, 215), pipeMat)
	ball(root, "TrayPlunger", Vector3.new(0.3, 0.3, 0.3), CFrame.new(tx - 1.8, 4.42, tz - 0.02), Color3.fromRGB(120, 190, 210))
	cyl(root, "TrayMirrorHandle", 1.3, 0.18, CFrame.new(tx + 0.9, 4.4, tz + 0.55) * CFrame.Angles(0, math.rad(-30), 0), Color3.fromRGB(190, 195, 200), pipeMat)
	vcyl(root, "TrayMirrorHead", 0.12, 0.85, Vector3.new(tx + 0.35, 4.42, tz + 0.85), Color3.fromRGB(210, 225, 240), pipeMat)
	cyl(root, "TrayDrillBody", 1.15, 0.38, CFrame.new(tx + 0.2, 4.42, tz - 0.55) * CFrame.Angles(0, math.rad(-65), 0), Color3.fromRGB(230, 160, 80), Enum.Material.SmoothPlastic)
	cyl(root, "TrayDrillBit", 0.7, 0.09, CFrame.new(tx + 0.78, 4.42, tz - 0.32) * CFrame.Angles(0, math.rad(-65), 0), Color3.fromRGB(200, 200, 205), pipeMat)

	-- suporte de soro (bolsa arredondada translucida)
	local ix, iz = -7.2, -8.6
	vcyl(root, "IvBase", 0.24, 1.9, Vector3.new(ix, 0.14, iz), Color3.fromRGB(50, 52, 56), pipeMat)
	vcyl(root, "IvPole", 5.8, 0.16, Vector3.new(ix, 3.1, iz), Color3.fromRGB(72, 76, 80), pipeMat)
	ball(root, "IvTop", Vector3.new(0.42, 0.42, 0.42), CFrame.new(ix, 6.05, iz), Color3.fromRGB(90, 94, 98), pipeMat)
	cyl(root, "IvHook", 0.9, 0.1, CFrame.new(ix + 0.42, 6.0, iz), Color3.fromRGB(90, 94, 98), pipeMat)
	ball(root, "IvBag", Vector3.new(1.15, 1.75, 0.6), CFrame.new(ix + 0.85, 5.15, iz), Color3.fromRGB(120, 200, 150), Enum.Material.Glass, 0.25)
	vcyl(root, "IvDrip", 0.45, 0.34, Vector3.new(ix + 0.85, 4.15, iz), Color3.fromRGB(180, 240, 200), Enum.Material.Glass, 0.3)
	for i = 0, 3 do
		ball(root, "IvTube" .. i, Vector3.new(0.12, 0.12, 0.12),
			CFrame.new(ix + 0.85 - i * 0.18, 3.85 - i * 0.55, iz + i * 0.12), Color3.fromRGB(190, 230, 205), Enum.Material.SmoothPlastic, 0.3)
	end

	-- ventilacoes redondas nas paredes laterais (grade de barras)
	for _, side in ipairs({-1, 1}) do
		for k = 0, 1 do
			local vy = 15.5
			local vz = 2 + k * 12
			local vcx = side * 21.75
			cyl(root, "Vent" .. side .. "_" .. k, 0.5, 4.6, CFrame.new(vcx, vy, vz) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(22, 22, 26), pipeMat)
			for j = -1, 1 do
				cyl(root, "VentBar" .. side .. "_" .. k .. "_" .. j, 4.3, 0.18, CFrame.new(vcx - side * 0.12, vy, vz + j * 1.1), Color3.fromRGB(64, 64, 70), pipeMat)
			end
		end
	end

	-- plataforma redonda do dentista + spawn invisivel
	vcyl(root, "Platform", 2.35, 10.4, Vector3.new(0, 1.12, -10.5), Color3.fromRGB(44, 44, 48), Enum.Material.DiamondPlate)
	vcyl(root, "PlatformTrim", 0.16, 9.4, Vector3.new(0, 2.33, -10.5), Color3.fromRGB(64, 64, 70), pipeMat)
	for i = 0, 15 do
		local a = math.rad(i * 22.5)
		ball(root, "PlatformStrip" .. i, Vector3.new(0.34, 0.14, 0.34),
			CFrame.new(math.cos(a) * 4.95, 2.3, -10.5 + math.sin(a) * 4.95),
			(i % 2 == 0) and Color3.fromRGB(190, 160, 40) or Color3.fromRGB(26, 26, 28))
	end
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

-- helper de poco/sangue (elipse deitada, levemente irregular)
cylinderPool = function(parent, name, dx, dz, x, z, color, material, transparency)
	local p = newPart({Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.06, dx * 2, dz * 2),
		CFrame = CFrame.new(x, 0.04, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color, Material = material or Enum.Material.SmoothPlastic, Parent = parent,
		CanCollide = false, CastShadow = false})
	p.Transparency = transparency or 0
	return p
end

local function setupLighting()
	Lighting.ClockTime = 0
	Lighting.Brightness = 0.62
	Lighting.Ambient = Color3.fromRGB(20, 16, 15)
	Lighting.OutdoorAmbient = Color3.fromRGB(10, 9, 9)
	Lighting.FogColor = Color3.fromRGB(7, 8, 7)
	Lighting.FogStart = 22
	Lighting.FogEnd = 90
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.18
	Lighting.EnvironmentSpecularScale = 0.1
	for _, e in ipairs(Lighting:GetChildren()) do
		if e:IsA("PostEffect") then
			e:Destroy()
		end
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "SharkCC"
	cc.Brightness = -0.01
	cc.Contrast = 0.15
	cc.Saturation = -0.22
	cc.TintColor = Color3.fromRGB(236, 238, 226)
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "SharkBloom"
	bloom.Intensity = 0.55
	bloom.Size = 24
	bloom.Threshold = 0.9
	bloom.Parent = Lighting
	local depth = Instance.new("DepthOfFieldEffect")
	depth.Name = "SharkDOF"
	depth.FarIntensity = 0.12
	depth.FocusDistance = 16
	depth.InFocusRadius = 14
	depth.NearIntensity = 0.08
	depth.Parent = Lighting
end

setupLighting()
local worldRoot = buildRoom(Workspace)
buildShark(worldRoot)
-- os dentes ficam dentro do corpo (superiores) e da mandibula (inferiores);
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
	info.decoRel = {}
end

local function addDeco(name, issue)
	local info = world.toothInfo[name]
	if not info then return end
	clearDeco(name)
	local part = info.part
	local cf = part.CFrame
	local function deco(size, rel, color, material, shape)
		local p = newPart({Name = "Deco", Size = size, CFrame = cf * rel, Color = color,
			Material = material or Enum.Material.SmoothPlastic, Parent = part, CanCollide = false, CastShadow = false,
			Shape = shape or Enum.PartType.Ball})
		table.insert(info.deco, p)
		table.insert(info.decoRel, rel)
		return p
	end
	if issue == "CARIE" then
		deco(Vector3.new(0.44, 0.4, 0.36), CFrame.new(0.05, 0.2, -0.33), Color3.fromRGB(44, 22, 10))
		deco(Vector3.new(0.32, 0.28, 0.32), CFrame.new(-0.12, -0.18, -0.33), Color3.fromRGB(30, 15, 8))
		deco(Vector3.new(0.24, 0.5, 0.3), CFrame.new(0.2, 0.02, -0.33), Color3.fromRGB(58, 30, 14))
	elseif issue == "TARTARO" then
		deco(Vector3.new(0.94, 0.64, 0.4), CFrame.new(0, -0.4, -0.28), Color3.fromRGB(170, 150, 58), Enum.Material.Slate)
		deco(Vector3.new(0.8, 0.3, 0.4), CFrame.new(0, -0.08, -0.3), Color3.fromRGB(148, 128, 46), Enum.Material.Slate)
		deco(Vector3.new(0.52, 0.58, 0.74), CFrame.new(0.3, -0.35, 0), Color3.fromRGB(156, 136, 50), Enum.Material.Slate)
	elseif issue == "FRATURA" then
		part.Size = Vector3.new(0.98, 0.72, 0.76)
		deco(Vector3.new(0.56, 0.3, 0.36), CFrame.new(0, 0.5, -0.26), Color3.fromRGB(28, 14, 8))
		deco(Vector3.new(0.22, 0.46, 0.28), CFrame.new(0.12, 0.18, -0.32), Color3.fromRGB(22, 10, 6))
	elseif issue == "ABSCESS" then
		deco(Vector3.new(0.62, 0.62, 0.62), CFrame.new(0.42, -0.5, -0.16), Color3.fromRGB(186, 222, 64), Enum.Material.Neon)
		deco(Vector3.new(0.4, 0.4, 0.4), CFrame.new(-0.28, -0.72, -0.08), Color3.fromRGB(154, 196, 52), Enum.Material.Neon)
		deco(Vector3.new(0.26, 0.56, 0.28), CFrame.new(0.1, -0.62, -0.3), Color3.fromRGB(214, 214, 120))
	end
end

local function cleanTooth(name)
	local info = world.toothInfo[name]
	if not info then return end
	clearDeco(name)
	info.part.Size = info.baseSize
	info.part.Color = Color3.fromRGB(246, 244, 236)
	info.popAt = nil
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
	local info = world.toothInfo[name]
	if info then info.popAt = os.clock() end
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
local bodyPivotBase = world.bodyPivot
local hingeBase = world.hingeCF

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local dt = math.min(0.05, now - lastFrame)
	lastFrame = now
	local s = state
	local t = now

	local stressN = clamp((s.stress or 0) / 100, 0, 1)
	local alive = (s.phase == "playing") or (s.phase == "reward")
	local thr = s.thrash or 0
	if thr > 0 then s.thrash = math.max(0, thr - dt * 0.85) end

	-- ===== corpo do tubarao: respiracao, balanco e tremor =====
	local breatheSpeed = 0.85 + stressN * 1.5
	local bodyDelta = CFrame.new()
	if world.bodyModel and bodyPivotBase then
		local bobY = math.sin(t * breatheSpeed) * (0.14 + 0.16 * stressN)
		local pitch = math.sin(t * breatheSpeed - 0.6) * math.rad(0.5 + 0.35 * stressN)
		local roll = math.sin(t * 0.42) * math.rad(0.35)
		local yaw = math.sin(t * 0.31 + 1.2) * math.rad(0.4)
		if not alive then
			bobY = math.sin(t * 0.6) * 0.08
		end
		if thr > 0 then
			pitch = pitch + thr * math.sin(t * 43) * math.rad(1.5)
			roll = roll + thr * math.sin(t * 37 + 0.7) * math.rad(1.1)
			yaw = yaw + thr * math.sin(t * 47 + 2.1) * math.rad(0.9)
		end
		local bodyCF = bodyPivotBase * CFrame.new(math.sin(t * 0.5) * 0.07, bobY, 0)
			* CFrame.Angles(pitch, yaw, roll)
		world.bodyModel:PivotTo(bodyCF)
		bodyDelta = bodyCF * bodyPivotBase:Inverse()
	end

	-- ===== mandibula: fecha rapido na mordida, abre devagar; respira junto =====
	local target = s.jawTarget or 0
	local cur = s.jawClose or 0
	local spd = (target > cur) and 8 or 2.4
	cur = cur + clamp(target - cur, -spd * dt, spd * dt)
	s.jawClose = cur

	local closeAngle = math.rad(14) * cur
	local breathOpen = 0
	if alive then
		breathOpen = 0.012 + 0.025 * (0.5 + 0.5 * math.sin(t * breatheSpeed - 0.8)) * (0.5 + stressN * 1.3)
	end
	local idle = math.rad(0.5) * math.sin(t * 1.4) + breathOpen + math.rad(0.5) * stressN * math.sin(t * 6.7)
	local shakeAngle = thr * math.sin(t * 37) * math.rad(2.8)
	local shakeRoll = thr * math.sin(t * 31 + 1.3) * math.rad(1.4)
	local jawDelta = CFrame.new()
	if world.jawModel and hingeBase then
		local jawCF = hingeBase * CFrame.Angles(closeAngle + shakeAngle + idle, 0, shakeRoll)
		world.jawModel:PivotTo(jawCF)
		jawDelta = jawCF * hingeBase:Inverse()
	end

	-- ===== dente sendo tratado: treme, vibra, balanca =====
	local tr = s.treating
	if tr and tr.tooth then
		local info = world.toothInfo[tr.tooth]
		if info then
			local isJaw = (info.holder == world.jawModel)
			local base = (isJaw and jawDelta or bodyDelta) * info.baseCF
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
			local a = math.sin(t * speed) * amp * scale
			local b = math.cos(t * speed * 1.37 + 0.4) * amp * scale
			local wob = base * CFrame.new(a * 0.3, b * 0.22, 0)
				* CFrame.Angles(a * twist, b * twist * 0.9, a * twist * 0.7)
			info.part.CFrame = wob
			for i, d in ipairs(info.deco) do
				local rel = info.decoRel[i]
				if d and d.Parent and rel then
					d.CFrame = wob * rel
				end
			end
		end
	end

	-- ===== "pop" do dente tratado =====
	for _, name in ipairs(TEETH_NAMES) do
		local info = world.toothInfo[name]
		if info and info.popAt then
			local el = t - info.popAt
			if el >= 0.32 then
				info.popAt = nil
				if not (tr and tr.tooth == name) then info.part.Size = info.baseSize end
			elseif not (tr and tr.tooth == name) then
				local f = 1 + 0.2 * math.sin((el / 0.32) * math.pi)
				info.part.Size = info.baseSize * f
			end
		end
	end

	-- ===== olhos: esquentam conforme o estresse =====
	for _, el in ipairs(world.eyeLights) do
		local heat = clamp(stressN * 0.9 + thr * 0.6 + ((s.phase == "dead") and 1 or 0), 0, 1)
		el.Brightness = 0.3 + heat * 1.7
		el.Range = 5 + heat * 4
		el.Color = Color3.fromRGB(255, math.floor(205 - 155 * heat), math.floor(140 - 100 * heat))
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
				world.ecgFrame.Position = UDim2.fromOffset(35 + math.random(-6, 6), 112 + math.random(-16, 16))
				world.ecgFrame.Size = UDim2.fromOffset(285 + math.random(-24, 24), 6)
			end
		else
			ml.Brightness = math.max(0.9, ml.Brightness - dt * 6)
		end
		if world.bpmLabel then
			world.bpmLabel.Text = string.format("BPM %d", math.floor((s.pulse or 58) + 0.5))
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
