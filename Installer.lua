--[[
  SHARK DENTIST — instalador para Roblox Studio (Command Bar) — v3.1.1
  Cole TODO este arquivo no Command Bar do Roblox Studio (View > Command Bar) e aperte Enter.
  Depois aperte F5 (Play) para jogar.

  O que este script faz:
    - instala ServerScriptService.SharkServer (tubarao voxel, mundo, regras, vitais, eventos)
    - instala StarterPlayer.StarterPlayerScripts.SharkClient (HUD, mira, telas, ferramentas na mao, animacoes)
    - limpa instalacoes antigas (SharkWorld / remotes / scripts)
  Nada e alterado fora do place aberto.
]]
local StarterPlayer = game:GetService("StarterPlayer")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SERVER_SRC = [====[
-- Shark Dentist — servidor autoritativo (Roblox) — v3.1: tubarao voxel detalhado + mundo realista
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

-- ============================================================
-- TUBARAO VOXEL v3.1 (cubos de 0.6): silhueta de tubarao branco real
-- ============================================================
local SHARK_ORIGIN = CFrame.new(0, 12.2, 3.0)
local VOX = 0.6
local GAPV = 0.028
local MOUTH_Y = -2.1
local HINGE_Z = 5.6
local GAPE = 2.5
local GAPE_LEN = 18.2
local JAW_Z_MIN = -9.4

-- perfil: {z, rx (meia largura), ry (meia altura), cy (centro vertical)}
local PROFILE = {
	{-12.6, 0.01, 0.01, 0.15},
	{-11.2, 2.0, 1.55, 0.10},
	{-9.6, 3.5, 2.65, 0.0},
	{-7.6, 4.9, 3.8, 0.0},
	{-5.0, 6.0, 4.75, 0.0},
	{-2.0, 6.9, 5.5, 0.0},
	{2.0, 7.2, 5.85, 0.0},
	{6.0, 6.9, 5.55, 0.05},
	{10.0, 6.0, 4.8, 0.10},
	{14.0, 4.4, 3.55, 0.15},
	{17.5, 2.8, 2.35, 0.20},
	{20.5, 1.6, 1.4, 0.25},
	{23.0, 0.85, 0.8, 0.30},
	{25.0, 0.42, 0.42, 0.30},
	{26.4, 0.01, 0.01, 0.30},
}

local function profileAt(z)
	local p = PROFILE
	if z <= p[1][1] or z >= p[#p][1] then return 0, 0, 0.3 end
	for i = 1, #p - 1 do
		local a, b = p[i], p[i + 1]
		if z <= b[1] then
			local t = (z - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t
		end
	end
	return 0, 0, 0.3
end

local function gapeAt(z)
	if z >= HINGE_Z then return 0 end
	local t = clamp((HINGE_Z - z) / GAPE_LEN, 0, 1)
	return GAPE * (t ^ 0.85)
end

local function inTri(px, py, ax, ay, bx, by, cx, cy)
	local d1 = (px - bx) * (ay - by) - (ax - bx) * (py - by)
	local d2 = (px - cx) * (by - cy) - (bx - cx) * (py - cy)
	local d3 = (px - ax) * (cy - ay) - (cx - ax) * (py - ay)
	local hasNeg = (d1 < 0) or (d2 < 0) or (d3 < 0)
	local hasPos = (d1 > 0) or (d2 > 0) or (d3 > 0)
	return not (hasNeg and hasPos)
end

local function triTipWeight(px, py, ax, ay, bx, by, cx, cy)
	local den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
	if den == 0 then return 0 end
	local wa = ((by - cy) * (px - cx) + (cx - bx) * (py - cy)) / den
	local wb = ((cy - ay) * (px - cx) + (ax - cx) * (py - cy)) / den
	return clamp(1 - wa - wb, 0, 1)
end

-- paleta por categoria (0-255)
local CAT_COLOR = {
	[1] = {52, 64, 76},      -- dorso escuro
	[2] = {72, 86, 98},      -- dorso medio
	[3] = {98, 112, 124},    -- flanco
	[4] = {132, 142, 150},   -- flanco claro
	[5] = {200, 203, 196},   -- barriga
	[6] = {176, 180, 174},   -- barriga sombra
	[7] = {148, 68, 76},     -- gengiva superior
	[8] = {166, 86, 92},     -- gengiva inferior
	[9] = {92, 28, 34},      -- parede interna da boca
	[10] = {16, 10, 12},     -- garganta / narina / orbita
	[11] = {18, 26, 34},     -- guelras
	[12] = {54, 66, 78},     -- nadadeira escura
	[13] = {88, 102, 114},   -- nadadeira media
	[14] = {150, 158, 164},  -- nadadeira clara (baixo)
}

local function finKind(x, y, z)
	local ax = math.abs(x)
	-- dorsal principal
	if inTri(z, y, 3.0, 4.4, 9.2, 4.2, 11.6, 11.2) then
		local v = triTipWeight(z, y, 3.0, 4.4, 9.2, 4.2, 11.6, 11.2)
		if ax <= 1.05 - 0.62 * v then return (v > 0.55) and 12 or 13 end
	end
	-- segunda dorsal
	if inTri(z, y, 15.2, 2.8, 18.4, 2.4, 19.6, 6.4) then
		local v = triTipWeight(z, y, 15.2, 2.8, 18.4, 2.4, 19.6, 6.4)
		if ax <= 0.85 - 0.45 * v then return (v > 0.55) and 12 or 13 end
	end
	-- lobo superior da cauda
	if inTri(z, y, 20.2, 0.8, 24.6, 0.5, 26.4, 9.0) then
		local v = triTipWeight(z, y, 20.2, 0.8, 24.6, 0.5, 26.4, 9.0)
		if ax <= 1.0 - 0.6 * v then return (v > 0.55) and 12 or 13 end
	end
	-- lobo inferior da cauda
	if inTri(z, y, 20.8, 0.4, 24.6, 0.2, 24.8, -4.6) then
		local v = triTipWeight(z, y, 20.8, 0.4, 24.6, 0.2, 24.8, -4.6)
		if ax <= 0.95 - 0.55 * v then return (v > 0.55) and 12 or 13 end
	end
	-- peitoral (varre para tras e para baixo)
	if ax > 5.2 and ax < 14.4 then
		local u = (ax - 5.2) / 9.2
		local zLead = 1.6 + 8.8 * u
		local chord = 4.8 - 3.9 * u
		if z <= zLead and z >= zLead - chord then
			local yc = -1.0 - 2.4 * u
			if math.abs(y - yc) <= 0.66 - 0.32 * u then
				return (y < yc) and 14 or 13
			end
		end
	end
	-- pelvica
	if ax > 2.1 and ax < 5.4 then
		local u = (ax - 2.1) / 3.3
		local zLead = 11.8 + 4.4 * u
		local chord = 2.7 - 2.0 * u
		if z <= zLead and z >= zLead - chord then
			local yc = -3.7 - 1.0 * u
			if math.abs(y - yc) <= 0.6 - 0.18 * u then
				return (y < yc) and 14 or 13
			end
		end
	end
	return nil
end

local function bodyCat(x, y, z, rx, ry, cy)
	local v = (y - cy) / ry
	local base
	if v > 0.62 then base = 1
	elseif v > 0.28 then base = 2
	elseif v > -0.04 then base = 3
	elseif v > -0.40 then base = 4
	elseif v > -0.74 then base = 6
	else base = 5 end
	-- linha lateral sutil (mancha mais escura no meio do flanco)
	if base == 3 and v > -0.12 and v < -0.02 then base = 2 end
	-- guelras: 5 riscos escuros nas laterais, atras do olho
	if math.abs(x) > rx * 0.72 and y > -2.6 and y < 1.9 and z > -2.4 and z < 4.4 then
		for gi = 0, 4 do
			local gz = -1.5 + gi * 1.15 - y * 0.08
			if math.abs(z - gz) < 0.31 then
				return 11
			end
		end
	end
	-- narinas (manchas escuras no focinho)
	if z > -11.4 and z < -10.3 and y > -0.8 and y < 0.1 and math.abs(x) > 0.25 and math.abs(x) < 1.05 then
		return 10
	end
	-- orbita escura em volta do olho
	do
		local ey, ez = 0.7, -4.6
		local r2 = (y - ey) * (y - ey) + (z - ez) * (z - ez)
		if r2 > 0.34 and r2 < 1.5 and math.abs(x) > rx * 0.74 then
			return 10
		end
	end
	return base
end

local function buildShark(parent)
	local shark = Instance.new("Model")
	shark.Name = "Shark"
	shark.Parent = parent
	world.shark = shark
	world.sharkOrigin = SHARK_ORIGIN

	local body = Instance.new("Model")
	body.Name = "SharkBody"
	body.Parent = shark

	local teethFolder = Instance.new("Folder")
	teethFolder.Name = "Teeth"
	teethFolder.Parent = body

	local jaw = Instance.new("Model")
	jaw.Name = "LowerJawModel"
	jaw.Parent = shark

	-- corpo fica estatico (milhares de voxels); a mandibula gira no cliente
	world.bodyModel = nil
	world.bodyPivot = nil

	-- ===== grade de voxels (cobre as nadadeiras peitorais ate |x| = 14.4) =====
	local X0, Y0, Z0 = -14.4, -7.2, -12.8
	local NX, NY, NZ = 49, 35, 67
	local grid = {}
	for iz = 1, NZ do
		local col = {}
		for iy = 1, NY do col[iy] = {} end
		grid[iz] = col
	end

	local function shadeOf(ix, iy, iz)
		local bx = math.floor((ix - 1) / 2)
		local by = math.floor((iy - 1) / 2)
		local bz = math.floor((iz - 1) / 2)
		local h = bit32.bxor(bx * 73856093, by * 19349663, bz * 83492791)
		return bit32.rshift(h, 3) % 6
	end

	for iz = 1, NZ do
		local z = Z0 + (iz - 1) * VOX
		local rx, ry, cy = profileAt(z)
		local g = gapeAt(z)
		local yUp = MOUTH_Y
		local yLo = MOUTH_Y - g
		local halfM = 0.45
		if rx > 0 then
			local q = 1 - ((yUp - cy) / ry) ^ 2
			if q < 0 then q = 0 end
			halfM = math.max(0.45, rx * math.sqrt(q) * 0.82)
		end
		local col = grid[iz]
		for iy = 1, NY do
			local y = Y0 + (iy - 1) * VOX
			local row = col[iy]
			for ix = 1, NX do
				local x = X0 + (ix - 1) * VOX
				local cell = 0
				local inBody = false
				if rx > 0 then
					local nx = x / rx
					local ny = (y - cy) / ry
					inBody = (nx * nx + ny * ny) <= 1.0
				end
				if inBody then
					local lower = false
					local cat = nil
					local ax = math.abs(x)
					if z <= HINGE_Z then
						local inCut = ax <= halfM
						if inCut and y < yUp then
							if y < yLo and z >= JAW_Z_MIN then
								lower = true
								if (yLo - y) <= 0.62 then
									cat = 8
								else
									cat = bodyCat(x, y, z, rx, ry, cy)
								end
							else
								cat = nil -- vao da boca
							end
						elseif inCut then
							if (y - yUp) <= 0.62 then
								cat = 7
							else
								cat = bodyCat(x, y, z, rx, ry, cy)
							end
						else
							-- parede interna da boca (carne) na quina do vao
							if ax <= halfM + VOX * 1.7 and z >= -12.0 and y < yUp then
								local mouthFloor = (z >= JAW_Z_MIN) and yLo or (yUp - 2.4)
								if y >= mouthFloor - 0.1 then
									cat = 9
								else
									cat = bodyCat(x, y, z, rx, ry, cy)
								end
							else
								cat = bodyCat(x, y, z, rx, ry, cy)
							end
						end
					else
						cat = bodyCat(x, y, z, rx, ry, cy)
					end
					if cat then
						local sh = shadeOf(ix, iy, iz)
						cell = cat * 8 + sh
						if lower then cell = cell + 1024 end
					end
				else
					local fc = finKind(x, y, z)
					if fc then
						local sh = shadeOf(ix, iy, iz)
						cell = fc * 8 + sh
					end
				end
				row[ix] = cell
			end
		end
	end

	-- remove voxels internos (so a casca)
	for iz = 1, NZ do
		for iy = 1, NY do
			local row = grid[iz][iy]
			for ix = 1, NX do
				if row[ix] ~= 0 then
					local xm = ix > 1 and grid[iz][iy][ix - 1] ~= 0
					local xp = ix < NX and grid[iz][iy][ix + 1] ~= 0
					local ym = iy > 1 and grid[iz][iy - 1][ix] ~= 0
					local yp = iy < NY and grid[iz][iy + 1][ix] ~= 0
					local zm = iz > 1 and grid[iz - 1][iy][ix] ~= 0
					local zp = iz < NZ and grid[iz + 1][iy][ix] ~= 0
					if xm and xp and ym and yp and zm and zp then
						row[ix] = 0
					end
				end
			end
		end
	end

	-- emite as pecas: junta sequencias no eixo X com mesmo tom
	local partCount = 0
	local function emit(target, cat, shade, cx, cy2, cz, len)
		local base = CAT_COLOR[cat] or CAT_COLOR[3]
		local f = 0.86 + shade * 0.035
		local p = Instance.new("Part")
		p.Name = "vox"
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Enum.Material.SmoothPlastic
		p.Size = Vector3.new(len - GAPV, VOX - GAPV, VOX - GAPV)
		p.Color = Color3.new(
			clamp(base[1] * f / 255, 0, 1),
			clamp(base[2] * f / 255, 0, 1),
			clamp(base[3] * f / 255, 0, 1))
		p.CFrame = CFrame.new(SHARK_ORIGIN * Vector3.new(cx, cy2, cz))
		p.Parent = target
		partCount = partCount + 1
	end

	for iz = 1, NZ do
		local lz = Z0 + (iz - 1) * VOX
		for iy = 1, NY do
			local ly = Y0 + (iy - 1) * VOX
			local row = grid[iz][iy]
			local start, runId, runLower = nil, 0, false
			for ix = 1, NX + 1 do
				local v = (ix <= NX) and row[ix] or 0
				local id, lower = 0, false
				if v > 0 then
					if v >= 1024 then lower = true; id = v - 1024 else id = v end
				end
				if v > 0 then
					if start == nil then
						start, runId, runLower = ix, id, lower
					elseif id ~= runId or lower ~= runLower then
						local n = ix - start
						local cx = X0 + (start - 1) * VOX + (n - 1) * VOX * 0.5
						emit(runLower and jaw or body, math.floor(runId / 8), runId % 8,
							cx, ly, lz, n * VOX)
						start, runId, runLower = ix, id, lower
					end
				elseif start ~= nil then
					local n = ix - start
					local cx = X0 + (start - 1) * VOX + (n - 1) * VOX * 0.5
					emit(runLower and jaw or body, math.floor(runId / 8), runId % 8,
						cx, ly, lz, n * VOX)
					start = nil
				end
			end
		end
	end
	grid = nil
	world.voxelCount = partCount

	-- ===== garganta escura + lingua =====
	newPart({Name = "Throat", Size = Vector3.new(6.4, 4.4, 0.6),
		CFrame = SHARK_ORIGIN * CFrame.new(0, -2.6, 4.7), Color = Color3.fromRGB(20, 7, 8),
		Material = Enum.Material.SmoothPlastic, Parent = body, CanCollide = false, CastShadow = false})
	ball(jaw, "Tongue", Vector3.new(3.8, 0.75, 6.4), SHARK_ORIGIN * CFrame.new(0, -3.05, -2.6),
		Color3.fromRGB(122, 52, 62))

	-- ===== olhos (esfera preta + brilho + luz que esquenta) =====
	for _, side in ipairs({-1, 1}) do
		local ez, ey = -4.6, 0.7
		local erx, ery, ecy = profileAt(ez)
		local ex = erx * math.sqrt(math.max(0, 1 - ((ey - ecy) / ery) ^ 2)) - 0.12
		local wp = SHARK_ORIGIN * Vector3.new(side * ex, ey, ez)
		local eye = ball(body, "Eye", Vector3.new(1.2, 1.2, 1.2), CFrame.new(wp), Color3.fromRGB(5, 6, 8))
		eye.Reflectance = 0.25
		local glint = ball(body, "EyeGlint", Vector3.new(0.26, 0.26, 0.26),
			CFrame.new(wp + Vector3.new(side * 0.38, 0.34, -0.3)), Color3.fromRGB(222, 232, 240), Enum.Material.Neon)
		local el = Instance.new("PointLight")
		el.Color = Color3.fromRGB(255, 190, 120)
		el.Brightness = 0.35
		el.Range = 6
		el.Shadows = false
		el.Parent = glint
		table.insert(world.eyeLights, el)
	end

	-- ===== dobradica da mandibula =====
	local hingeCF = SHARK_ORIGIN * CFrame.new(0, MOUTH_Y - 0.5, HINGE_Z - 0.3)
	world.hingeCF = hingeCF
	world.jawModel = jaw
	jaw.WorldPivot = hingeCF

	-- ===== dentes (diamantes brancos, interativos) =====
	local TOOTH_BASE = Vector3.new(0.66, 1.22, 0.5)
	local function addTooth(name, wcf, holder, size)
		local p = newPart({Name = "Tooth_" .. name, Size = size, CFrame = wcf,
			Color = Color3.fromRGB(244, 240, 226), Material = Enum.Material.SmoothPlastic,
			Parent = holder, CanCollide = false})
		p.Reflectance = 0.12
		p:SetAttribute("IsTooth", true)
		p:SetAttribute("ToothName", name)
		world.toothParts[p] = true
		world.toothInfo[name] = {part = p, baseCF = wcf, baseSize = size, deco = {}, decoRel = {},
			holder = holder}
		return p
	end

	for i = 1, 10 do
		local u = (i - 5.5) / 4.5
		local lx = u * 3.55
		local lz = -7.9 + 2.5 * (u * u)
		local ly = MOUTH_Y - 0.34
		local sc = 0.9 + 0.16 * math.abs(math.sin(i * 2.1))
		local cf = SHARK_ORIGIN * CFrame.new(lx, ly, lz)
			* CFrame.Angles(math.rad(4), math.rad(u * 20), math.rad(45))
		addTooth("U" .. i, cf, teethFolder, TOOTH_BASE * sc)
	end
	for i = 1, 9 do
		local u = (i - 5) / 4
		local lx = u * 3.05
		local lz = -5.9 + 2.1 * (u * u)
		local ly = (MOUTH_Y - gapeAt(lz)) + 0.3
		local sc = 0.86 + 0.14 * math.abs(math.sin(i * 1.7 + 1))
		local cf = SHARK_ORIGIN * CFrame.new(lx, ly, lz)
			* CFrame.Angles(math.rad(-4), math.rad(-u * 18), math.rad(45))
		addTooth("L" .. i, cf, jaw, TOOTH_BASE * sc)
	end

	return shark, teethFolder
end
-- corrente de elos arredondados entre dois pontos (com chapa de teto, olhal e gancho)
local function buildChain(parent, name, top, bottom, linkColor)
	local dir = top - bottom
	local len = dir.Magnitude
	local color = linkColor or Color3.fromRGB(64, 64, 72)
	-- chapa de fixacao no teto + 4 parafusos + olhal
	local plate = newPart({Name = name .. "_Plate", Size = Vector3.new(1.18, 0.18, 1.04),
		CFrame = CFrame.new(top + Vector3.new(0, -0.09, 0)), Color = Color3.fromRGB(44, 44, 50),
		Material = Enum.Material.Metal, Parent = parent, CanCollide = false})
	plate.CastShadow = false
	ball(parent, name .. "_Eye", Vector3.new(0.46, 0.46, 0.46), CFrame.new(top + Vector3.new(0, -0.38, 0)),
		Color3.fromRGB(78, 78, 86), Enum.Material.Metal)
	for k = 0, 3 do
		local bx = ((k % 2) == 0) and -0.44 or 0.44
		local bz = (k < 2) and -0.38 or 0.38
		vcyl(parent, name .. "_Bolt" .. k, 0.16, 0.2, top + Vector3.new(bx, -0.2, bz),
			Color3.fromRGB(112, 112, 120), Enum.Material.Metal)
	end
	-- elos alternando eixo X / Z, com variacao de tom
	local n = math.max(2, math.floor(len / 0.72))
	for i = 1, n do
		local p = bottom + dir * ((i - 0.5) / n)
		local c = color
		if i % 4 == 0 then c = color:Lerp(Color3.fromRGB(92, 76, 58), 0.35) end
		local link = if i % 2 == 0
			then cyl(parent, name .. "_" .. i, 0.95, 0.24, CFrame.new(p), c, Enum.Material.Metal)
			else cyl(parent, name .. "_" .. i, 0.95, 0.24, CFrame.new(p) * CFrame.Angles(0, math.rad(90), 0), c, Enum.Material.Metal)
		link.CanCollide = false
	end
	-- gancho inferior: olhal + gancho curvo em 2 segmentos
	ball(parent, name .. "_Hook", Vector3.new(0.7, 0.7, 0.7), CFrame.new(bottom), color, Enum.Material.Metal)
	cyl(parent, name .. "_HookNeck", 0.5, 0.17, CFrame.new(bottom + Vector3.new(0, -0.42, 0)),
		Color3.fromRGB(84, 84, 92), Enum.Material.Metal)
	ball(parent, name .. "_HookTip", Vector3.new(0.36, 0.36, 0.36),
		CFrame.new(bottom + Vector3.new(0.2, -0.72, 0)), Color3.fromRGB(96, 96, 104), Enum.Material.Metal)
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
	for i, x in ipairs({-14, -5, 5.5}) do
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
	buildChain(root, "ChainA", Vector3.new(-3.6, 25.0, 13.0), Vector3.new(-3.6, 17.1, 13.0))
	buildChain(root, "ChainB", Vector3.new(3.6, 25.0, 13.0), Vector3.new(3.6, 17.1, 13.0))
	buildChain(root, "ChainC", Vector3.new(-2.6, 25.0, 19.0), Vector3.new(-2.6, 15.1, 19.0))
	buildChain(root, "ChainD", Vector3.new(2.6, 25.0, 19.0), Vector3.new(2.6, 15.1, 19.0))
	buildChain(root, "ChainLoose1", Vector3.new(-17.5, 25.0, -2.0), Vector3.new(-17.5, 20.4, -2.0))
	buildChain(root, "ChainLoose2", Vector3.new(16.8, 25.0, 4.0), Vector3.new(16.8, 19.6, 4.0))
	for ci, p in ipairs({{-3.6, 17.0, 13.0}, {3.6, 17.0, 13.0}, {-2.6, 15.0, 19.0}, {2.6, 15.0, 19.0}}) do
		ball(root, "ChainCollar" .. ci, Vector3.new(1.1, 0.7, 1.1), CFrame.new(p[1], p[2], p[3]), Color3.fromRGB(70, 70, 78), pipeMat)
		vcyl(root, "ChainCollarBand" .. ci, 0.2, 1.24, Vector3.new(p[1], p[2], p[3]), Color3.fromRGB(48, 48, 54), Enum.Material.Metal)
		for k = 0, 3 do
			local ca = math.rad(k * 90 + 45)
			vcyl(root, "ChainCollarBolt" .. ci .. "_" .. k, 0.14, 0.18,
				Vector3.new(p[1] + math.cos(ca) * 0.64, p[2], p[3] + math.sin(ca) * 0.64),
				Color3.fromRGB(144, 144, 152), Enum.Material.Metal)
		end
	end

	-- ============================================================
	-- HELPERS DE DETALHE (caixas, esferas, cabos, segmentos)
	-- ============================================================
	local function pbox(name, size, cf, color, mat, trans, refl, parent)
		local p = newPart({Name = name, Size = size, CFrame = cf, Color = color,
			Material = mat or Enum.Material.Metal, Parent = parent or root, CanCollide = false})
		if trans then p.Transparency = trans end
		if refl then p.Reflectance = refl end
		return p
	end
	local function pball(name, size, cf, color, mat, trans, refl, parent)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = mat or Enum.Material.Metal
		p.Color = color
		p.Size = size
		p.CFrame = cf
		p.Name = name
		if trans then p.Transparency = trans end
		if refl then p.Reflectance = refl end
		p.Parent = parent or root
		return p
	end
	local function segBetween(name, a, b, dia, color, mat, trans, parent)
		local d = b - a
		local len = d.Magnitude
		if len < 0.02 then return nil end
		local cf = CFrame.lookAt((a + b) * 0.5, b) * CFrame.Angles(0, math.rad(90), 0)
		local p = newPart({Name = name, Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(len + 0.05, dia, dia), CFrame = cf, Color = color,
			Material = mat or Enum.Material.SmoothPlastic, Parent = parent or root,
			CanCollide = false, CastShadow = false})
		if trans then p.Transparency = trans end
		return p
	end
	local function cableRun(name, p0, p1, sag, n, dia, color, mat, trans, parent)
		local ctrl = (p0 + p1) * 0.5 - Vector3.new(0, sag, 0)
		local prev = p0
		for i = 1, n do
			local t = i / n
			local pt = p0:Lerp(ctrl, t):Lerp(ctrl:Lerp(p1, t), t)
			segBetween(name .. "_" .. i, prev, pt, dia, color, mat, trans, parent)
			prev = pt
		end
	end
	local function boltsAt(prefix, pts, dia, len, color)
		for i, v in ipairs(pts) do
			vcyl(root, prefix .. i, len, dia, v, color or Color3.fromRGB(104, 104, 110), Enum.Material.Metal)
		end
	end
	local DARK = Color3.fromRGB(32, 32, 36)
	local STEEL = Color3.fromRGB(118, 122, 128)
	local STEEL_L = Color3.fromRGB(168, 172, 176)
	local RUST = Color3.fromRGB(84, 56, 40)

	-- ============================================================
	-- LUZES INDUSTRIAIS (placa + haste + refletor + grade + bulbo)
	-- ============================================================
	local fixturePos = {{-11, 6}, {11, 6}, {-11, -7}, {11, -7}}
	for i, p in ipairs(fixturePos) do
		local x, z = p[1], p[2]
		pbox("LampPlate" .. i, Vector3.new(1.8, 0.18, 1.8), CFrame.new(x, 24.95, z), DARK)
		for _, q in ipairs({{-0.68, -0.68}, {0.68, -0.68}, {-0.68, 0.68}, {0.68, 0.68}}) do
			vcyl(root, "LampBolt" .. i, 0.12, 0.2, Vector3.new(x + q[1], 24.82, z + q[2]), Color3.fromRGB(90, 90, 96), Enum.Material.Metal)
		end
		vcyl(root, "LampRod" .. i, 1.45, 0.15, Vector3.new(x, 24.15, z), DARK)
		vcyl(root, "LampNeck" .. i, 0.26, 0.52, Vector3.new(x, 23.42, z), Color3.fromRGB(46, 46, 50))
		vcyl(root, "LampShadeHi" .. i, 0.26, 1.25, Vector3.new(x, 23.3, z), Color3.fromRGB(42, 42, 46))
		vcyl(root, "LampShadeMid" .. i, 0.34, 1.95, Vector3.new(x, 23.02, z), Color3.fromRGB(38, 38, 42))
		vcyl(root, "LampShadeLo" .. i, 0.3, 2.55, Vector3.new(x, 22.72, z), Color3.fromRGB(34, 34, 38))
		vcyl(root, "LampShadeLip" .. i, 0.14, 2.72, Vector3.new(x, 22.52, z), Color3.fromRGB(74, 74, 80), Enum.Material.Metal)
		vcyl(root, "LampReflector" .. i, 0.12, 2.42, Vector3.new(x, 22.47, z), Color3.fromRGB(198, 200, 196), Enum.Material.Metal)
		local bulb = pball("Lamp" .. i, Vector3.new(1.42, 1.28, 1.42), CFrame.new(x, 22.45, z),
			Color3.fromRGB(212, 228, 204), Enum.Material.Neon)
		-- grade de protecao de arame
		vcyl(root, "LampGuardRing" .. i, 0.07, 2.64, Vector3.new(x, 21.86, z), Color3.fromRGB(26, 26, 30))
		cyl(root, "LampGuardA" .. i, 2.58, 0.06, CFrame.new(x, 21.86, z), Color3.fromRGB(26, 26, 30))
		cyl(root, "LampGuardB" .. i, 2.58, 0.06, CFrame.new(x, 21.86, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(26, 26, 30))
		for k = 0, 3 do
			local a = math.rad(45 + k * 90)
			segBetween("LampGuardV" .. i .. "_" .. k,
				Vector3.new(x + math.cos(a) * 2.1, 22.4, z + math.sin(a) * 2.1),
				Vector3.new(x + math.cos(a) * 1.28, 21.86, z + math.sin(a) * 1.28), 0.05, Color3.fromRGB(26, 26, 30))
		end
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(200, 224, 194)
		pl.Brightness = 1.5
		pl.Range = 30
		pl.Shadows = false
		pl.Parent = bulb
		table.insert(world.lights, {light = pl, base = 1.5, bar = bulb, flicker = i == 2 and 0.5 or 0})
	end

	-- ============================================================
	-- LUMINARIA CIRURGICA ARTICULADA (2 bracos, cabecote, 8 poderes)
	-- ============================================================
	do
		local lx, lz = 0, -1.8
		pbox("SurgMountPlate", Vector3.new(2.4, 0.22, 2.4), CFrame.new(lx, 24.88, lz), DARK)
		boltsAt("SurgMountBolt", {
			Vector3.new(lx - 0.95, 24.74, lz - 0.95), Vector3.new(lx + 0.95, 24.74, lz - 0.95),
			Vector3.new(lx - 0.95, 24.74, lz + 0.95), Vector3.new(lx + 0.95, 24.74, lz + 0.95),
		}, 0.18, 0.14)
		-- braco 1: do teto para tras
		pbox("SurgArm1", Vector3.new(0.5, 0.34, 2.7), CFrame.new(lx, 24.3, lz - 1.3), Color3.fromRGB(58, 58, 64))
		vcyl(root, "SurgElbow1", 0.62, 0.62, Vector3.new(lx, 24.3, lz - 2.65), Color3.fromRGB(44, 44, 50), Enum.Material.Metal)
		boltsAt("SurgElbow1Bolt", {Vector3.new(lx - 0.34, 24.3, lz - 2.65), Vector3.new(lx + 0.34, 24.3, lz - 2.65)}, 0.2, 0.12)
		-- braco 2: do cotovelo ate o cabecote
		segBetween("SurgArm2", Vector3.new(lx, 24.3, lz - 2.65), Vector3.new(lx, 23.45, lz - 0.55), 0.34,
			Color3.fromRGB(58, 58, 64), Enum.Material.Metal)
		pball("SurgJointTop", Vector3.new(0.86, 0.86, 0.86), CFrame.new(lx, 23.45, lz - 0.55), Color3.fromRGB(70, 70, 76), Enum.Material.Metal)
		-- cabecote
		pball("SurgDome", Vector3.new(5.7, 1.15, 5.7), CFrame.new(lx, 23.12, lz), Color3.fromRGB(60, 60, 66), Enum.Material.Metal, nil, 0.08)
		vcyl(root, "SurgHousing", 0.6, 5.35, Vector3.new(lx, 22.9, lz), Color3.fromRGB(52, 52, 58), Enum.Material.Metal)
		vcyl(root, "SurgRimHi", 0.1, 5.5, Vector3.new(lx, 22.62, lz), Color3.fromRGB(96, 96, 104), Enum.Material.Metal)
		vcyl(root, "SurgReflector", 0.16, 4.7, Vector3.new(lx, 22.55, lz), Color3.fromRGB(206, 208, 204), Enum.Material.Metal)
		vcyl(root, "SurgLensRing", 0.1, 3.6, Vector3.new(lx, 22.45, lz), Color3.fromRGB(84, 84, 90), Enum.Material.Metal)
		local lens = vcyl(root, "SurgicalLens", 0.14, 3.0, Vector3.new(lx, 22.38, lz), Color3.fromRGB(255, 244, 222), Enum.Material.Neon)
		-- 8 poderes de luz com refletor e bulbo
		for i = 0, 7 do
			local a = math.rad(i * 45)
			local px, pz2 = lx + math.cos(a) * 1.82, lz + math.sin(a) * 1.82
			vcyl(root, "SurgPodRefl" .. i, 0.16, 0.82, Vector3.new(px, 22.5, pz2), Color3.fromRGB(176, 178, 176), Enum.Material.Metal)
			pball("SurgBulb" .. i, Vector3.new(0.46, 0.3, 0.46), CFrame.new(px, 22.38, pz2), Color3.fromRGB(255, 249, 232), Enum.Material.Neon)
		end
		-- alca esteril central + botao lateral + cabo
		vcyl(root, "SurgHandleStem", 0.55, 0.26, Vector3.new(lx, 22.05, lz), Color3.fromRGB(72, 72, 78), Enum.Material.Metal)
		pball("SurgHandleKnob", Vector3.new(0.62, 0.42, 0.62), CFrame.new(lx, 21.72, lz), Color3.fromRGB(92, 92, 98), Enum.Material.Metal)
		cyl(root, "SurgAdjustKnob", 0.5, 0.38, CFrame.new(lx + 2.95, 22.9, lz), Color3.fromRGB(120, 120, 126), Enum.Material.Metal)
		cableRun("SurgCable", Vector3.new(lx + 0.45, 24.4, lz - 1.2), Vector3.new(lx + 0.55, 23.25, lz + 0.2), 0.45, 6, 0.14,
			Color3.fromRGB(20, 20, 22), Enum.Material.SmoothPlastic)
		-- haste do foco sem rotacao (cilindro girado apontaria para o lado)
		local spotHost = newPart({Name = "SurgSpotHost", Size = Vector3.new(0.12, 0.12, 0.12),
			CFrame = CFrame.new(lx, 22.36, lz), Color = Color3.fromRGB(255, 244, 222),
			Material = Enum.Material.SmoothPlastic, Parent = root, CanCollide = false, CastShadow = false})
		spotHost.Transparency = 1
		local spot = Instance.new("SpotLight")
		spot.Angle = 86
		spot.Range = 48
		spot.Brightness = 2.9
		spot.Color = Color3.fromRGB(255, 242, 218)
		spot.Face = Enum.NormalId.Bottom
		spot.Shadows = true
		spot.Parent = spotHost
		table.insert(world.lights, {light = spot, base = 2.9, bar = lens, flicker = 0})
	end

	-- ============================================================
	-- MONITOR CARDIACO CRT (gabinete, moldura, botoes, pedestal, cabos)
	-- ============================================================
	do
		local mcf = CFrame.lookAt(Vector3.new(-13.5, 6.2, -4.5), Vector3.new(0, 6.4, -11.4))
		-- gabinete
		pbox("MonitorBody", Vector3.new(5.2, 3.9, 1.5), mcf, Color3.fromRGB(38, 38, 42))
		pbox("MonitorBack", Vector3.new(3.9, 3.0, 1.6), mcf * CFrame.new(0, 0.1, 0.95), Color3.fromRGB(30, 30, 34))
		pbox("MonitorNeck", Vector3.new(2.8, 2.1, 1.4), mcf * CFrame.new(0, 0.15, 1.85), Color3.fromRGB(26, 26, 30))
		-- moldura da tela (4 barras) + cantos, projetada a frente do gabinete
		pbox("MonBezelT", Vector3.new(5.1, 0.46, 0.24), mcf * CFrame.new(0, 1.74, -0.80), Color3.fromRGB(62, 62, 68))
		pbox("MonBezelB", Vector3.new(5.1, 0.46, 0.24), mcf * CFrame.new(0, -0.90, -0.80), Color3.fromRGB(62, 62, 68))
		pbox("MonBezelL", Vector3.new(0.5, 3.1, 0.24), mcf * CFrame.new(-2.06, 0.42, -0.80), Color3.fromRGB(62, 62, 68))
		pbox("MonBezelR", Vector3.new(0.5, 3.1, 0.24), mcf * CFrame.new(2.06, 0.42, -0.80), Color3.fromRGB(62, 62, 68))
		for _, c in ipairs({{-2.06, 1.74}, {2.06, 1.74}, {-2.06, -0.90}, {2.06, -0.90}}) do
			pball("MonCorner", Vector3.new(0.62, 0.62, 0.44), mcf * CFrame.new(c[1], c[2], -0.80), Color3.fromRGB(70, 70, 76))
		end
		-- tela CRT (fundo + vidro) na frente do gabinete
		local screen = newPart({Name = "MonitorScreen", Size = Vector3.new(3.42, 2.12, 0.12),
			CFrame = mcf * CFrame.new(0, 0.42, -0.82), Color = Color3.fromRGB(6, 18, 10),
			Material = Enum.Material.Neon, Parent = root, CanCollide = false, CastShadow = false})
		pbox("MonGlass", Vector3.new(3.54, 2.24, 0.08), mcf * CFrame.new(0, 0.42, -0.90), Color3.fromRGB(120, 190, 150),
			Enum.Material.Glass, 0.88, 0.35).CanQuery = false
		-- painel de controle inferior (na frente do gabinete, abaixo da moldura)
		pbox("MonPanel", Vector3.new(4.78, 0.62, 0.26), mcf * CFrame.new(0, -1.52, -0.82), Color3.fromRGB(48, 48, 54))
		for i, dx in ipairs({-1.95, -1.45, -0.95, 1.55, 1.95}) do
			cyl(root, "Knob" .. i, 0.22, 0.34, mcf * CFrame.new(dx, -1.52, -0.98) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(70, 70, 76), Enum.Material.Metal)
		end
		for i, b in ipairs({{-0.42, Color3.fromRGB(180, 52, 44)}, {-0.05, Color3.fromRGB(190, 150, 40)}, {0.32, Color3.fromRGB(70, 170, 90)}}) do
			pbox("MonBtn" .. i, Vector3.new(0.26, 0.18, 0.12), mcf * CFrame.new(b[1], -1.52, -0.98), b[2], Enum.Material.SmoothPlastic)
		end
		pball("MonitorLed", Vector3.new(0.2, 0.2, 0.12), mcf * CFrame.new(0.86, -1.42, -0.97), Color3.fromRGB(90, 255, 150), Enum.Material.Neon)
		pbox("MonBadge", Vector3.new(0.95, 0.2, 0.06), mcf * CFrame.new(-1.45, -1.40, -0.97), Color3.fromRGB(140, 140, 148), Enum.Material.SmoothPlastic)
		-- grade de ventilacao atras
		for i = 0, 7 do
			pbox("MonVent" .. i, Vector3.new(0.08, 1.6, 0.08), mcf * CFrame.new(-1.2 + i * 0.34, 0.5, 1.78), Color3.fromRGB(14, 14, 16), Enum.Material.SmoothPlastic)
		end
		-- pedestal: coluna, clamp, estrela de 5 pes com rodinhas
		pball("MonitorJoint", Vector3.new(0.8, 0.8, 0.8), CFrame.new(-13.4, 4.15, -4.2), Color3.fromRGB(56, 56, 62), Enum.Material.Metal)
		vcyl(root, "MonitorPole", 3.9, 0.28, Vector3.new(-13.4, 2.15, -4.2), Color3.fromRGB(64, 64, 70), Enum.Material.Metal)
		vcyl(root, "MonitorCollar", 0.22, 0.42, Vector3.new(-13.4, 3.2, -4.2), Color3.fromRGB(94, 94, 100), Enum.Material.Metal)
		cyl(root, "MonitorClamp", 0.36, 0.16, CFrame.new(-13.0, 3.2, -4.2), Color3.fromRGB(128, 128, 136), Enum.Material.Metal)
		vcyl(root, "MonitorHub", 0.3, 1.0, Vector3.new(-13.4, 0.32, -4.2), Color3.fromRGB(54, 54, 60), Enum.Material.Metal)
		for i = 0, 4 do
			local a = math.rad(i * 72 + 12)
			local dx, dz = math.cos(a), math.sin(a)
			local leg = pbox("MonitorLeg" .. i, Vector3.new(2.2, 0.16, 0.34),
				CFrame.new(-13.4 + dx * 1.15, 0.2, -4.2 + dz * 1.15) * CFrame.Angles(0, -a, 0), Color3.fromRGB(54, 54, 60))
			leg.CastShadow = false
			pball("MonitorCaster" .. i, Vector3.new(0.3, 0.3, 0.3),
				CFrame.new(-13.4 + dx * 2.2, 0.15, -4.2 + dz * 2.2), Color3.fromRGB(18, 18, 20), Enum.Material.SmoothPlastic)
		end
		cableRun("MonCableA", mcf * Vector3.new(1.4, -1.9, 0.9), Vector3.new(-12.2, 0.12, -3.2), 0.9, 8, 0.14,
			Color3.fromRGB(16, 16, 18), Enum.Material.SmoothPlastic)
		cableRun("MonCableB", mcf * Vector3.new(-1.5, -1.9, 0.9), Vector3.new(-15.2, 0.1, -2.0), 1.1, 8, 0.1,
			Color3.fromRGB(40, 44, 40), Enum.Material.SmoothPlastic)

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
	end

	-- ============================================================
	-- CARRINHO DE INSTRUMENTOS (inox, gavetas, rodizios, bandeja)
	-- ============================================================
	do
		local tx, tz = 10.5, -6.5
		-- bandeja superior com borda
		pbox("TrolleyTop", Vector3.new(5.0, 0.16, 3.0), CFrame.new(tx, 4.2, tz), Color3.fromRGB(120, 124, 128), Enum.Material.DiamondPlate)
		pbox("TrolleyLipF", Vector3.new(5.1, 0.2, 0.14), CFrame.new(tx, 4.36, tz - 1.5), STEEL)
		pbox("TrolleyLipB", Vector3.new(5.1, 0.2, 0.14), CFrame.new(tx, 4.36, tz + 1.5), STEEL)
		pbox("TrolleyLipL", Vector3.new(0.14, 0.2, 3.1), CFrame.new(tx - 2.5, 4.36, tz), STEEL)
		pbox("TrolleyLipR", Vector3.new(0.14, 0.2, 3.1), CFrame.new(tx + 2.5, 4.36, tz), STEEL)
		-- gavetas
		pbox("TrolleyDrawers", Vector3.new(4.5, 1.15, 2.5), CFrame.new(tx, 3.55, tz), Color3.fromRGB(74, 78, 82))
		for d = 0, 1 do
			local y = 3.3 + d * 0.54
			pbox("TrolleyDrawer" .. d, Vector3.new(4.36, 0.46, 0.1), CFrame.new(tx, y, tz - 1.29), Color3.fromRGB(92, 96, 100))
			cyl(root, "TrolleyHandle" .. d, 1.8, 0.1, CFrame.new(tx, y - 0.02, tz - 1.42), STEEL_L, Enum.Material.Metal)
			for _, dx in ipairs({-0.82, 0.82}) do
				cyl(root, "TrolleyHandlePost" .. d, 0.14, 0.09, CFrame.new(tx + dx, y - 0.02, tz - 1.37) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(130, 134, 140), Enum.Material.Metal)
			end
		end
		-- prateleiras
		pbox("TrolleyShelfMid", Vector3.new(4.7, 0.14, 2.8), CFrame.new(tx, 2.55, tz), Color3.fromRGB(96, 100, 104))
		pbox("TrolleyShelfLow", Vector3.new(4.7, 0.14, 2.8), CFrame.new(tx, 1.35, tz), Color3.fromRGB(96, 100, 104))
		for _, s in ipairs({{-1, -1}, {1, -1}, {-1, 1}, {1, 1}}) do
			pbox("TrolleyPost", Vector3.new(0.2, 4.0, 0.2),
				CFrame.new(tx + s[1] * 2.36, 2.25, tz + s[2] * 1.36), Color3.fromRGB(110, 114, 118))
			-- rodizio: chapa + garfo + roda + cubo
			local wx, wz = tx + s[1] * 2.36, tz + s[2] * 1.36
			pbox("TrolleyCasterPlate", Vector3.new(0.5, 0.1, 0.5), CFrame.new(wx, 0.62, wz), Color3.fromRGB(84, 88, 92))
			for _, dz in ipairs({-0.16, 0.16}) do
				pbox("TrolleyFork", Vector3.new(0.34, 0.34, 0.06), CFrame.new(wx, 0.36, wz + dz), Color3.fromRGB(96, 100, 104))
			end
			cyl(root, "TrolleyWheel", 0.3, 0.86, CFrame.new(wx, 0.43, wz), Color3.fromRGB(22, 22, 24), Enum.Material.SmoothPlastic)
			cyl(root, "TrolleyWheelHub", 0.36, 0.34, CFrame.new(wx, 0.43, wz), Color3.fromRGB(140, 144, 150), Enum.Material.Metal)
		end
		-- barra de empurrar
		for _, dx in ipairs({-2.2, 2.2}) do
			vcyl(root, "TrolleyPushPost", 0.75, 0.12, Vector3.new(tx + dx, 4.62, tz + 1.5), STEEL)
		end
		cyl(root, "TrolleyPushBar", 4.7, 0.16, CFrame.new(tx, 4.98, tz + 1.5), STEEL_L, Enum.Material.Metal)
		-- bandeja de inox + cuba rins
		pbox("TrolleyInoxTray", Vector3.new(2.9, 0.07, 1.9), CFrame.new(tx - 0.85, 4.34, tz), Color3.fromRGB(150, 154, 160), Enum.Material.Metal, nil, 0.25)
		pbox("TrolleyInoxTrayLipF", Vector3.new(2.94, 0.12, 0.06), CFrame.new(tx - 0.85, 4.39, tz - 0.95), Color3.fromRGB(178, 182, 188))
		pbox("TrolleyInoxTrayLipB", Vector3.new(2.94, 0.12, 0.06), CFrame.new(tx - 0.85, 4.39, tz + 0.95), Color3.fromRGB(178, 182, 188))
		vcyl(root, "TrolleyKidneyDish", 0.16, 1.25, Vector3.new(tx + 1.75, 4.46, tz + 0.7), Color3.fromRGB(156, 160, 166), Enum.Material.Metal)
		vcyl(root, "TrolleyKidneyDishIn", 0.12, 1.0, Vector3.new(tx + 1.75, 4.52, tz + 0.7), Color3.fromRGB(70, 74, 78), Enum.Material.Metal)
		-- instrumentos na bandeja: bisturi, tesoura, pinça, seringa, frascos
		local ty = 4.42
		pbox("TrayScalpelHandle", Vector3.new(0.85, 0.055, 0.13), CFrame.new(tx - 1.5, ty, tz - 0.3) * CFrame.Angles(0, math.rad(18), 0), Color3.fromRGB(150, 154, 160), Enum.Material.Metal, nil, 0.3)
		pbox("TrayScalpelBlade", Vector3.new(0.36, 0.03, 0.1), CFrame.new(tx - 0.92, ty + 0.01, tz - 0.47) * CFrame.Angles(0, math.rad(-8), 0), Color3.fromRGB(214, 218, 224), Enum.Material.Metal, nil, 0.5)
		for i, s in ipairs({{-1, 0.0}, {1, 0.06}}) do
			pbox("TrayScissorBlade" .. i, Vector3.new(0.9, 0.04, 0.1), CFrame.new(tx - 0.4, ty, tz + 0.25 + s[2] * 0.4) * CFrame.Angles(0, math.rad(s[1] * 8), 0), Color3.fromRGB(190, 194, 200), Enum.Material.Metal, nil, 0.35)
		end
		for i = 0, 1 do
			cyl(root, "TrayScissorRing" .. i, 0.1, 0.22, CFrame.new(tx + 0.15, ty, tz + 0.12 + i * 0.26), Color3.fromRGB(170, 174, 180), Enum.Material.Metal)
		end
		-- seringa de enfeite
		cyl(root, "TraySyringe", 0.85, 0.2, CFrame.new(tx + 0.55, ty + 0.03, tz - 0.45) * CFrame.Angles(0, math.rad(25), 0), Color3.fromRGB(196, 226, 240), Enum.Material.Glass, 0.35)
		cyl(root, "TraySyringeLiquid", 0.45, 0.15, CFrame.new(tx + 0.42, ty + 0.03, tz - 0.39) * CFrame.Angles(0, math.rad(25), 0), Color3.fromRGB(96, 206, 246), Enum.Material.Neon)
		cyl(root, "TrayNeedle", 0.5, 0.045, CFrame.new(tx + 1.06, ty + 0.03, tz - 0.68) * CFrame.Angles(0, math.rad(25), 0), Color3.fromRGB(214, 218, 224), Enum.Material.Metal)
		pbox("TrayPlungerRod", Vector3.new(0.42, 0.05, 0.05), CFrame.new(tx + 0.05, ty + 0.03, tz - 0.27) * CFrame.Angles(0, math.rad(25), 0), Color3.fromRGB(228, 232, 238))
		-- frascos de anestesico com tampa e rotulo
		for i, f in ipairs({{0.95, -0.05, Color3.fromRGB(120, 196, 160)}, {1.3, 0.3, Color3.fromRGB(230, 190, 90)}, {0.75, 0.55, Color3.fromRGB(170, 110, 200)}}) do
			local fx, fz = tx + f[1], tz + f[2]
			vcyl(root, "TrayVial" .. i, 0.42, 0.24, Vector3.new(fx, ty + 0.19, fz), Color3.fromRGB(206, 222, 214), Enum.Material.Glass, 0.35)
			vcyl(root, "TrayVialLiquid" .. i, 0.26, 0.18, Vector3.new(fx, ty + 0.13, fz), f[3], Enum.Material.SmoothPlastic)
			vcyl(root, "TrayVialCap" .. i, 0.12, 0.26, Vector3.new(fx, ty + 0.44, fz), STEEL_L, Enum.Material.Metal)
			vcyl(root, "TrayVialLabel" .. i, 0.14, 0.245, Vector3.new(fx, ty + 0.2, fz), Color3.fromRGB(232, 230, 220), Enum.Material.SmoothPlastic)
		end
		-- caixas na prateleira de baixo: luvas e descarte
		pbox("TrolleyGloveBox", Vector3.new(1.4, 0.5, 0.9), CFrame.new(tx - 1.0, 1.68, tz), Color3.fromRGB(60, 122, 150))
		pbox("TrolleyGloveBoxLid", Vector3.new(1.44, 0.08, 0.94), CFrame.new(tx - 1.0, 1.95, tz), Color3.fromRGB(86, 152, 180))
		pbox("TrolleyBioBox", Vector3.new(1.5, 0.75, 1.0), CFrame.new(tx + 1.0, 1.8, tz), Color3.fromRGB(190, 160, 40))
		pbox("TrolleyBioBoxLid", Vector3.new(1.54, 0.1, 1.04), CFrame.new(tx + 1.0, 2.2, tz), Color3.fromRGB(160, 130, 26))
		pbox("TrolleyBioStripe", Vector3.new(1.2, 0.2, 0.02), CFrame.new(tx + 1.0, 1.82, tz - 0.52), Color3.fromRGB(24, 22, 18), Enum.Material.SmoothPlastic)
	end

	-- ============================================================
	-- SUPORTE DE SORO (estrela, haste telescopica, bolsa, equipo, tubo)
	-- ============================================================
	do
		local ivx, ivz = -7.2, -8.6
		vcyl(root, "IvHub", 0.24, 0.6, Vector3.new(ivx, 0.3, ivz), Color3.fromRGB(56, 58, 62), Enum.Material.Metal)
		for i = 0, 4 do
			local a = math.rad(i * 72 + 30)
			local dx, dz = math.cos(a), math.sin(a)
			pbox("IvFoot" .. i, Vector3.new(1.9, 0.14, 0.28),
				CFrame.new(ivx + dx * 0.95, 0.16, ivz + dz * 0.95) * CFrame.Angles(0, -a, 0), Color3.fromRGB(60, 62, 66))
			pball("IvCaster" .. i, Vector3.new(0.26, 0.26, 0.26), CFrame.new(ivx + dx * 1.85, 0.14, ivz + dz * 1.85),
				Color3.fromRGB(20, 20, 22), Enum.Material.SmoothPlastic)
		end
		vcyl(root, "IvPoleLower", 3.1, 0.16, Vector3.new(ivx, 1.75, ivz), Color3.fromRGB(86, 90, 94), Enum.Material.Metal)
		vcyl(root, "IvClampCollar", 0.26, 0.28, Vector3.new(ivx, 3.32, ivz), Color3.fromRGB(120, 124, 130), Enum.Material.Metal)
		cyl(root, "IvClampKnob", 0.3, 0.16, CFrame.new(ivx + 0.22, 3.32, ivz), Color3.fromRGB(44, 46, 50), Enum.Material.SmoothPlastic)
		vcyl(root, "IvPoleUpper", 2.6, 0.11, Vector3.new(ivx, 4.65, ivz), Color3.fromRGB(150, 154, 160), Enum.Material.Metal)
		pball("IvTop", Vector3.new(0.34, 0.34, 0.34), CFrame.new(ivx, 6.0, ivz), Color3.fromRGB(104, 108, 112), Enum.Material.Metal)
		-- ganchos curvos
		for _, s in ipairs({-1, 1}) do
			segBetween("IvHookA" .. s, Vector3.new(ivx, 5.98, ivz), Vector3.new(ivx + s * 0.5, 6.02, ivz), 0.08, STEEL_L, Enum.Material.Metal)
			segBetween("IvHookB" .. s, Vector3.new(ivx + s * 0.5, 6.02, ivz), Vector3.new(ivx + s * 0.72, 5.86, ivz), 0.08, STEEL_L, Enum.Material.Metal)
			pball("IvHookTip" .. s, Vector3.new(0.13, 0.13, 0.13), CFrame.new(ivx + s * 0.74, 5.82, ivz), STEEL_L, Enum.Material.Metal)
		end
		-- bolsa: gancho, alca, casca translucida, liquido, rotulo, conector
		local bx, by, bz = ivx + 0.72, 5.12, ivz
		pbox("IvBagStrap", Vector3.new(0.08, 0.5, 0.08), CFrame.new(bx, 5.86, bz), Color3.fromRGB(206, 208, 204), Enum.Material.Fabric)
		pball("IvBagShell", Vector3.new(1.32, 1.9, 0.68), CFrame.new(bx, by, bz), Color3.fromRGB(196, 216, 208), Enum.Material.Glass, 0.5, 0.2)
		pball("IvBagLiquid", Vector3.new(1.08, 1.3, 0.5), CFrame.new(bx, by - 0.2, bz), Color3.fromRGB(96, 196, 150), Enum.Material.SmoothPlastic, 0.15)
		pbox("IvBagLabel", Vector3.new(0.62, 0.36, 0.04), CFrame.new(bx, by + 0.42, bz - 0.3), Color3.fromRGB(236, 234, 226), Enum.Material.SmoothPlastic)
		pbox("IvBagCrossA", Vector3.new(0.2, 0.06, 0.02), CFrame.new(bx - 0.14, by + 0.42, bz - 0.33), Color3.fromRGB(190, 50, 44), Enum.Material.SmoothPlastic)
		pbox("IvBagCrossB", Vector3.new(0.06, 0.2, 0.02), CFrame.new(bx - 0.14, by + 0.42, bz - 0.33), Color3.fromRGB(190, 50, 44), Enum.Material.SmoothPlastic)
		vcyl(root, "IvBagPort", 0.24, 0.16, Vector3.new(bx, 4.12, bz), Color3.fromRGB(206, 208, 212))
		-- camara de gotejamento + clamp + equipo
		vcyl(root, "IvDripShell", 0.62, 0.34, Vector3.new(bx, 3.68, bz), Color3.fromRGB(200, 220, 212), Enum.Material.Glass, 0.35, 0.15)
		vcyl(root, "IvDripLevel", 0.22, 0.22, Vector3.new(bx, 3.52, bz), Color3.fromRGB(110, 208, 164), Enum.Material.Neon, 0.2)
		pbox("IvRollerClamp", Vector3.new(0.28, 0.4, 0.2), CFrame.new(bx, 2.95, bz), Color3.fromRGB(206, 208, 212), Enum.Material.SmoothPlastic)
		cableRun("IvLine", Vector3.new(bx, 3.37, bz), Vector3.new(bx + 0.9, 1.0, bz - 1.1), 0.7, 12, 0.09,
			Color3.fromRGB(210, 236, 222), Enum.Material.Glass, 0.15)
		vcyl(root, "IvNeedleHub", 0.26, 0.14, Vector3.new(bx + 0.9, 0.96, bz - 1.1), Color3.fromRGB(232, 232, 228), Enum.Material.SmoothPlastic)
	end

	-- ============================================================
	-- VENTILACOES (moldura, aletas inclinadas, parafusos)
	-- ============================================================
	for _, side in ipairs({-1, 1}) do
		for k = 0, 1 do
			local vy = 15.5
			local vz = 2 + k * 12
			local vcx = side * 21.85
			cyl(root, "VentFrame" .. side .. k, 0.34, 5.2, CFrame.new(vcx - side * 0.05, vy, vz) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(64, 66, 72), Enum.Material.Metal)
			cyl(root, "Vent" .. side .. "_" .. k, 0.4, 4.6, CFrame.new(vcx - side * 0.12, vy, vz) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(12, 12, 14), Enum.Material.SmoothPlastic)
			for j = -2, 2 do
				local blade = pbox("VentBlade" .. side .. k .. j, Vector3.new(0.08, 4.2, 0.42),
					CFrame.new(vcx - side * 0.2, vy, vz + j * 0.84) * CFrame.Angles(math.rad(32), 0, 0), Color3.fromRGB(82, 84, 90))
				blade.CastShadow = false
			end
			pball("VentCore", Vector3.new(1.5, 0.5, 1.5), CFrame.new(vcx - side * 0.08, vy, vz) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(28, 28, 32), Enum.Material.Metal)
			for _, q in ipairs({{-2.3, -2.3}, {2.3, -2.3}, {-2.3, 2.3}, {2.3, 2.3}}) do
				cyl(root, "VentScrew", 0.1, 0.16, CFrame.new(vcx - side * 0.22, vy + q[1], vz + q[2]) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(120, 122, 128), Enum.Material.Metal)
			end
		end
	end

	-- ============================================================
	-- PLATAFORMA DO DENTISTA (base, coluna, tampo, faixa, guarda-corpo)
	-- ============================================================
	do
		local px, pz = 0, -10.3
		local foot = vcyl(root, "PlatFoot", 0.22, 6.6, Vector3.new(px, 0.11, pz), Color3.fromRGB(40, 42, 46), Enum.Material.Metal)
		foot.CanCollide = true
		vcyl(root, "PlatColumn", 1.86, 2.9, Vector3.new(px, 1.12, pz), Color3.fromRGB(48, 50, 54), Enum.Material.Metal)
		vcyl(root, "PlatKick", 0.34, 8.86, Vector3.new(px, 1.74, pz), Color3.fromRGB(34, 36, 40), Enum.Material.Metal)
		vcyl(root, "PlatRim", 0.44, 9.16, Vector3.new(px, 2.03, pz), Color3.fromRGB(74, 78, 84), Enum.Material.Metal)
		local top = vcyl(root, "Platform", 0.32, 9.0, Vector3.new(px, 2.14, pz), Color3.fromRGB(58, 60, 64), Enum.Material.DiamondPlate)
		top.CanCollide = true
		vcyl(root, "PlatTopInset", 0.08, 8.4, Vector3.new(px, 2.32, pz), Color3.fromRGB(70, 72, 76), Enum.Material.DiamondPlate)
		-- parafusos do aro
		for i = 0, 23 do
			local a = math.rad(i * 15)
			vcyl(root, "PlatBolt" .. i, 0.1, 0.2, Vector3.new(px + math.cos(a) * 4.32, 2.3, pz + math.sin(a) * 4.32),
				Color3.fromRGB(128, 130, 136), Enum.Material.Metal)
		end
		-- faixa de alerta pontilhada na borda
		for i = 0, 23 do
			local a = math.rad(i * 15)
			local c = (i % 2 == 0) and Color3.fromRGB(196, 164, 38) or Color3.fromRGB(22, 22, 24)
			pbox("PlatStripe" .. i, Vector3.new(0.62, 0.08, 0.3),
				CFrame.new(px + math.cos(a) * 4.44, 2.26, pz + math.sin(a) * 4.44) * CFrame.Angles(0, -a + math.rad(90), 0), c, Enum.Material.SmoothPlastic).CastShadow = false
		end
		-- guarda-corpo na metade de tras (lado da parede)
		local posts = {}
		for i = 0, 6 do
			local a = math.rad(185 + i * 28.3)
			local x, z = px + math.cos(a) * 4.3, pz + math.sin(a) * 4.3
			vcyl(root, "PlatRailPost" .. i, 2.1, 0.12, Vector3.new(x, 3.36, z), Color3.fromRGB(150, 154, 160), Enum.Material.Metal)
			pball("PlatRailCap" .. i, Vector3.new(0.22, 0.22, 0.22), CFrame.new(x, 4.44, z), Color3.fromRGB(176, 180, 186), Enum.Material.Metal)
			posts[i + 1] = Vector3.new(x, 0, z)
		end
		for i = 1, #posts - 1 do
			local a0, a1 = posts[i], posts[i + 1]
			segBetween("PlatRailTop" .. i, Vector3.new(a0.X, 4.38, a0.Z), Vector3.new(a1.X, 4.38, a1.Z), 0.1, Color3.fromRGB(160, 164, 170), Enum.Material.Metal)
			segBetween("PlatRailMid" .. i, Vector3.new(a0.X, 3.5, a0.Z), Vector3.new(a1.X, 3.5, a1.Z), 0.08, Color3.fromRGB(132, 136, 142), Enum.Material.Metal)
		end
	end

	-- ============================================================
	-- DETALHES DA SALA (vigas, juntas de parede, porta, extras)
	-- ============================================================
	do
		local BEAM = Color3.fromRGB(36, 34, 32)
		local BEAM_MAT = Enum.Material.CorrodedMetal
		-- vigas I do teto (transversais no eixo X)
		for i, z in ipairs({-9, 0, 9, 18, 27}) do
			pbox("BeamFlange" .. i, Vector3.new(45.4, 0.24, 1.3), CFrame.new(0, 24.24, z), BEAM, BEAM_MAT)
			pbox("BeamWeb" .. i, Vector3.new(45.4, 0.78, 0.18), CFrame.new(0, 24.74, z), BEAM, BEAM_MAT)
			for k = -2, 2 do
				pbox("BeamRib" .. i .. "_" .. k, Vector3.new(0.16, 0.5, 0.9), CFrame.new(k * 9.1, 24.6, z), Color3.fromRGB(48, 46, 44), BEAM_MAT)
			end
		end
		-- vigas longitudinais (eixo Z)
		for i, x in ipairs({-14, -6.5, 6.5, 14}) do
			pbox("BeamLFlange" .. i, Vector3.new(1.1, 0.22, 47.4), CFrame.new(x, 24.32, 8), BEAM, BEAM_MAT)
			pbox("BeamLWeb" .. i, Vector3.new(0.16, 0.6, 47.4), CFrame.new(x, 24.72, 8), BEAM, BEAM_MAT)
		end
		-- eletrocalha com feixes de cabos ao longo das paredes laterais
		for _, side in ipairs({-1, 1}) do
			local x = side * 20.6
			pbox("Tray" .. side, Vector3.new(0.9, 0.12, 44), CFrame.new(x, 22.4, 8), Color3.fromRGB(56, 56, 60), Enum.Material.Metal)
			for k, col in ipairs({Color3.fromRGB(20, 20, 22), Color3.fromRGB(70, 40, 34), Color3.fromRGB(28, 46, 60)}) do
				segBetween("TrayCable" .. side .. k, Vector3.new(x + (k - 2) * 0.22, 22.52, -14), Vector3.new(x + (k - 2) * 0.22, 22.52, 30.5), 0.14, col, Enum.Material.SmoothPlastic)
			end
			for i, z in ipairs({-12, -4, 4, 12, 20, 28}) do
				pbox("TrayBracket" .. side .. i, Vector3.new(0.8, 0.14, 0.5), CFrame.new(x + side * 0.2, 22.28, z), Color3.fromRGB(46, 46, 50))
				vcyl(root, "TrayRod" .. side .. i, 1.6, 0.08, Vector3.new(x + side * 0.5, 23.1, z), Color3.fromRGB(46, 46, 50))
			end
		end
		-- juntas verticais das paredes laterais e faixa horizontal
		for _, side in ipairs({-1, 1}) do
			local x = side * 21.76
			for i = 0, 10 do
				local z = -13 + i * 4.2
				pbox("WallSeam" .. side .. "_" .. i, Vector3.new(0.08, 24.4, 0.24), CFrame.new(x, 12.5, z), Color3.fromRGB(34, 32, 30), Enum.Material.Concrete, nil, nil, root).CastShadow = false
			end
			pbox("WallBand" .. side, Vector3.new(0.1, 0.4, 47.4), CFrame.new(x - side * 0.01, 8.4, 8), Color3.fromRGB(38, 36, 34), Enum.Material.Metal, nil, nil, root).CastShadow = false
			pbox("BaseBoardSide" .. side, Vector3.new(0.22, 1.1, 47.4), CFrame.new(side * 21.68, 0.62, 8), Color3.fromRGB(32, 30, 29), Enum.Material.Concrete, nil, nil, root).CastShadow = false
		end
		for i = 0, 10 do
			local x = -21 + i * 4.2
			pbox("FrontSeam" .. i, Vector3.new(0.24, 24.4, 0.08), CFrame.new(x, 12.5, -14.78), Color3.fromRGB(30, 28, 27), Enum.Material.Concrete, nil, nil, root).CastShadow = false
		end
		pbox("BaseBoardFront", Vector3.new(46, 1.1, 0.22), CFrame.new(0, 0.62, -14.72), Color3.fromRGB(32, 30, 29), Enum.Material.Concrete, nil, nil, root).CastShadow = false
		-- tubulacao de teto com abracadeiras
		cyl(root, "DuctA", 44, 0.7, CFrame.new(0, 23.6, -11.5), Color3.fromRGB(64, 62, 58), Enum.Material.CorrodedMetal)
		cyl(root, "DuctB", 44, 0.45, CFrame.new(0, 23.35, -11.0), Color3.fromRGB(50, 58, 60), Enum.Material.Metal)
		for i, x in ipairs({-18, -9, 0, 9, 18}) do
			vcyl(root, "DuctClamp" .. i, 0.18, 0.95, Vector3.new(x, 23.6, -11.5), Color3.fromRGB(40, 40, 44), Enum.Material.Metal)
			vcyl(root, "DuctClampB" .. i, 0.16, 0.68, Vector3.new(x + 3, 23.35, -11.0), Color3.fromRGB(40, 40, 44), Enum.Material.Metal)
		end
		-- porta de aco na parede do fundo
		local dx0, dy0, dz0 = 12.5, 5.4, 30.6
		pbox("DoorFrameL", Vector3.new(0.36, 9.4, 0.5), CFrame.new(dx0 - 2.9, 4.7, dz0), Color3.fromRGB(48, 46, 44), Enum.Material.CorrodedMetal)
		pbox("DoorFrameR", Vector3.new(0.36, 9.4, 0.5), CFrame.new(dx0 + 2.9, 4.7, dz0), Color3.fromRGB(48, 46, 44), Enum.Material.CorrodedMetal)
		pbox("DoorFrameT", Vector3.new(6.16, 0.36, 0.5), CFrame.new(dx0, 9.4, dz0), Color3.fromRGB(48, 46, 44), Enum.Material.CorrodedMetal)
		pbox("DoorSlab", Vector3.new(5.44, 9.1, 0.24), CFrame.new(dx0, 4.55, dz0), Color3.fromRGB(52, 56, 58), Enum.Material.DiamondPlate)
		pbox("DoorBrace", Vector3.new(5.0, 0.28, 0.12), CFrame.new(dx0, 4.55, dz0 - 0.18), Color3.fromRGB(40, 42, 44), Enum.Material.CorrodedMetal)
		for _, q in ipairs({{-2.5, 1.1}, {2.5, 1.1}, {-2.5, 8.0}, {2.5, 8.0}, {0, 1.1}, {0, 8.0}}) do
			pball("DoorRivet", Vector3.new(0.24, 0.24, 0.18), CFrame.new(dx0 + q[1], q[2], dz0 - 0.2), Color3.fromRGB(110, 112, 116), Enum.Material.Metal)
		end
		pbox("DoorHandlePlate", Vector3.new(0.8, 1.9, 0.16), CFrame.new(dx0 - 2.1, 4.6, dz0 - 0.2), Color3.fromRGB(110, 112, 116))
		cyl(root, "DoorHandle", 0.6, 0.16, CFrame.new(dx0 - 2.1, 4.6, dz0 - 0.42), Color3.fromRGB(170, 172, 178), Enum.Material.Metal)
		cyl(root, "DoorWheel", 0.2, 1.5, CFrame.new(dx0 + 0.4, 4.7, dz0 - 0.3) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(140, 50, 42), Enum.Material.Metal)
		for k = 0, 3 do
			cyl(root, "DoorWheelSpoke" .. k, 1.35, 0.1, CFrame.new(dx0 + 0.4, 4.7, dz0 - 0.3) * CFrame.Angles(0, math.rad(90), math.rad(k * 45)), Color3.fromRGB(140, 50, 42), Enum.Material.Metal)
		end
		for k = 0, 5 do
			local c = (k % 2 == 0) and Color3.fromRGB(190, 158, 36) or Color3.fromRGB(24, 24, 24)
			pbox("DoorStripe" .. k, Vector3.new(0.62, 0.5, 0.06), CFrame.new(dx0 - 2.25 + k * 0.9, 9.02, dz0 - 0.16) * CFrame.Angles(0, 0, math.rad(38)), c, Enum.Material.SmoothPlastic).CastShadow = false
		end
		-- armario de aço na parede esquerda
		local cabX, cabZ = -20.35, 6.0
		pbox("CabinetBody", Vector3.new(1.2, 6.2, 3.4), CFrame.new(cabX, 3.75, cabZ), Color3.fromRGB(66, 70, 72), Enum.Material.CorrodedMetal)
		pbox("CabinetTop", Vector3.new(1.34, 0.14, 3.54), CFrame.new(cabX, 6.92, cabZ), Color3.fromRGB(88, 92, 94), Enum.Material.Metal)
		for d = 0, 3 do
			local y = 5.9 - d * 1.36
			pbox("CabDrawer" .. d, Vector3.new(0.08, 1.2, 3.1), CFrame.new(cabX + 0.63, y, cabZ), Color3.fromRGB(82, 86, 88), Enum.Material.Metal)
			cyl(root, "CabHandle" .. d, 1.8, 0.11, CFrame.new(cabX + 0.72, y, cabZ), STEEL_L, Enum.Material.Metal)
			pbox("CabLabel" .. d, Vector3.new(0.03, 0.22, 0.6), CFrame.new(cabX + 0.68, y + 0.35, cabZ - 0.9), Color3.fromRGB(224, 220, 204), Enum.Material.SmoothPlastic, nil, nil, root).CastShadow = false
		end
		for _, z in ipairs({-1.0, 1.0}) do
			pbox("CabFoot", Vector3.new(1.3, 0.5, 0.4), CFrame.new(cabX, 0.45, cabZ + z), Color3.fromRGB(48, 50, 54))
		end
		-- relogio de parede na parede direita
		do
			local cy, cz, cx = 14.2, 8.0, 21.66
			cyl(root, "ClockRim", 0.26, 2.5, CFrame.new(cx, cy, cz) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(44, 44, 48), Enum.Material.Metal)
			cyl(root, "ClockFace", 0.1, 2.2, CFrame.new(cx - 0.1, cy, cz) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(224, 220, 204), Enum.Material.SmoothPlastic)
			for k = 0, 11 do
				local a = math.rad(k * 30)
				cyl(root, "ClockTick" .. k, 0.05, (k % 3 == 0) and 0.14 or 0.08,
					CFrame.new(cx - 0.18, cy + math.cos(a) * 0.9, cz + math.sin(a) * 0.9) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(34, 34, 36), Enum.Material.SmoothPlastic)
			end
			pbox("ClockHandH", Vector3.new(0.05, 0.62, 0.1), CFrame.new(cx - 0.2, cy + 0.22, cz - 0.12) * CFrame.Angles(math.rad(35), 0, 0), Color3.fromRGB(26, 26, 28), Enum.Material.SmoothPlastic)
			pbox("ClockHandM", Vector3.new(0.05, 0.9, 0.07), CFrame.new(cx - 0.22, cy - 0.33, cz + 0.2) * CFrame.Angles(math.rad(-48), 0, 0), Color3.fromRGB(26, 26, 28), Enum.Material.SmoothPlastic)
			cyl(root, "ClockPin", 0.1, 0.18, CFrame.new(cx - 0.26, cy, cz) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(140, 50, 42), Enum.Material.Metal)
		end
		-- extintor na parede direita
		do
			local ex, ey, ez = 21.15, 6.4, -1.5
			vcyl(root, "ExtBody", 1.7, 0.62, Vector3.new(ex, ey, ez), Color3.fromRGB(176, 42, 34), Enum.Material.Metal, nil)
			pball("ExtTop", Vector3.new(0.6, 0.4, 0.6), CFrame.new(ex, ey + 0.92, ez), Color3.fromRGB(176, 42, 34), Enum.Material.Metal)
			vcyl(root, "ExtValve", 0.26, 0.2, Vector3.new(ex, ey + 1.16, ez), Color3.fromRGB(60, 60, 64), Enum.Material.Metal)
			pbox("ExtLever", Vector3.new(0.5, 0.08, 0.16), CFrame.new(ex, ey + 1.36, ez - 0.08), Color3.fromRGB(34, 34, 38))
			cableRun("ExtHose", Vector3.new(ex, ey + 1.1, ez + 0.15), Vector3.new(ex, ey - 0.3, ez + 0.2), 0.55, 6, 0.12,
				Color3.fromRGB(20, 20, 22), Enum.Material.SmoothPlastic)
			pbox("ExtHorn", Vector3.new(0.2, 0.2, 0.62), CFrame.new(ex, ey - 0.42, ez + 0.42), Color3.fromRGB(28, 28, 32))
			pbox("ExtBracket", Vector3.new(0.6, 0.14, 0.8), CFrame.new(ex + 0.28, ey + 0.7, ez), Color3.fromRGB(56, 56, 60))
			pbox("ExtLabel", Vector3.new(0.02, 0.6, 0.42), CFrame.new(ex - 0.32, ey - 0.1, ez), Color3.fromRGB(232, 228, 214), Enum.Material.SmoothPlastic)
		end
		-- cilindros de oxigenio encostados na parede esquerda
		for i, z in ipairs({21.5, 23.2}) do
			local ox, oy = -20.3 + i * 0.2, 3.7
			vcyl(root, "O2Tank" .. i, 6.6, 1.2, Vector3.new(ox, oy, z), Color3.fromRGB(52, 122, 78), Enum.Material.Metal, nil)
			pball("O2Shoulder" .. i, Vector3.new(1.2, 0.7, 1.2), CFrame.new(ox, oy + 3.4, z), Color3.fromRGB(52, 122, 78), Enum.Material.Metal)
			vcyl(root, "O2Valve" .. i, 0.5, 0.3, Vector3.new(ox, oy + 3.95, z), Color3.fromRGB(150, 150, 156), Enum.Material.Metal)
			cyl(root, "O2Gauge" .. i, 0.16, 0.5, CFrame.new(ox + 0.35, oy + 4.05, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(224, 220, 204), Enum.Material.SmoothPlastic)
			pbox("O2Strap" .. i, Vector3.new(1.34, 0.22, 0.2), CFrame.new(ox, oy + 1.6, z), Color3.fromRGB(28, 28, 32), Enum.Material.Fabric)
			vcyl(root, "O2Cap" .. i, 0.4, 1.0, Vector3.new(ox, oy - 3.5, z), Color3.fromRGB(34, 34, 38), Enum.Material.Metal)
		end
		-- caixas de papelao e tambor no fundo
		pbox("CrateA", Vector3.new(2.6, 2.2, 2.4), CFrame.new(-16.4, 1.1, 26.2) * CFrame.Angles(0, math.rad(12), 0), Color3.fromRGB(94, 76, 52), Enum.Material.Wood)
		pbox("CrateB", Vector3.new(2.2, 1.8, 2.0), CFrame.new(-16.0, 3.1, 26.0) * CFrame.Angles(0, math.rad(-18), 0), Color3.fromRGB(110, 90, 62), Enum.Material.Wood)
		for k = -1, 1 do
			pbox("CrateBandA" .. k, Vector3.new(0.16, 2.26, 2.46), CFrame.new(-16.4 + k * 0.9, 1.1, 26.2) * CFrame.Angles(0, math.rad(12), 0), Color3.fromRGB(46, 42, 36))
		end
		vcyl(root, "Barrel", 3.1, 2.2, Vector3.new(15.8, 1.55, 25.2), Color3.fromRGB(38, 72, 96), Enum.Material.CorrodedMetal)
		for k = 0, 2 do
			cyl(root, "BarrelRib" .. k, 0.14, 2.3, CFrame.new(15.8, 0.55 + k * 1.0, 25.2) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(28, 54, 74), Enum.Material.Metal)
		end
		vcyl(root, "BarrelLid", 0.14, 2.16, Vector3.new(15.8, 3.14, 25.2), Color3.fromRGB(46, 84, 110), Enum.Material.Metal)
		-- bau de descarte infectante perto do carrinho
		pbox("BioBin", Vector3.new(1.8, 1.9, 1.5), CFrame.new(13.6, 0.95, -9.6), Color3.fromRGB(196, 168, 42), Enum.Material.SmoothPlastic)
		pbox("BioBinLid", Vector3.new(1.9, 0.16, 1.6), CFrame.new(13.6, 2.0, -9.6), Color3.fromRGB(170, 142, 30), Enum.Material.SmoothPlastic)
		pbox("BioBinLabel", Vector3.new(0.9, 0.62, 0.04), CFrame.new(13.6, 1.15, -10.37), Color3.fromRGB(30, 28, 22), Enum.Material.SmoothPlastic)
		for _, q in ipairs({{-0.7, -0.5}, {0.7, -0.5}, {-0.7, 0.5}, {0.7, 0.5}}) do
			pball("BioBinWheel", Vector3.new(0.28, 0.28, 0.28), CFrame.new(13.6 + q[1], 0.16, -9.6 + q[2]), Color3.fromRGB(20, 20, 22), Enum.Material.SmoothPlastic)
		end
		-- papeis e entulho no chao
		for i, d in ipairs({{-9.5, -6.0, 22}, {6.5, 2.5, -40}, {-2.5, 8.5, 70}, {14.5, -3.0, 15}, {8.5, -12.0, -60}}) do
			pbox("Paper" .. i, Vector3.new(0.62, 0.02, 0.86), CFrame.new(d[1], 0.03, d[2]) * CFrame.Angles(0, math.rad(d[3]), 0),
				Color3.fromRGB(206, 200, 184), Enum.Material.SmoothPlastic, nil, nil, root).CastShadow = false
		end
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "OperatorSpawn"
	spawn.Size = Vector3.new(6, 0.4, 5)
	spawn.CFrame = CFrame.new(0, 2.45, -11.4)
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
	char:PivotTo(CFrame.lookAt(Vector3.new(0, 5.5, -11.4), Vector3.new(0, 8.4, -3.5)))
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

	local t = now

	local stressN = clamp((s.stress or 0) / 100, 0, 1)
	local thr = s.thrash or 0
	if thr > 0 then s.thrash = math.max(0, thr - dt * 0.85) end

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
]====]

local CLIENT_SRC = [====[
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
removeExisting(workspace, "SharkViewModel")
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

print("[Shark Dentist] instalado com sucesso: SharkServer + SharkClient (v3.1). Aperte Play (F5).")
