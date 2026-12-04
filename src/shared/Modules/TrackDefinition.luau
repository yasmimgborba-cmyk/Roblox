-- Candy Kingdom: traçado definido por pontos de controle + spline Catmull-Rom.
-- Servidor (construção do mapa, checkpoints, IA) e cliente (minimapa) usam os
-- mesmos dados, calculados de forma determinística.
local Track = {}

local SCALE = 1.4
local SUBDIV = 12

Track.Name = "Candy Kingdom"
Track.Width = 44
Track.CheckpointStep = 8

-- {x, y, z} (x/z antes da escala). y > 0 = ponte de biscoito sobre o rio de calda.
local RAW = {
	{ 0, 0, 0 }, -- largada
	{ 150, 0, 0 },
	{ 300, 0, -20 },
	{ 400, 0, -100 },
	{ 420, 0, -230 }, -- túnel de chocolate
	{ 340, 0, -330 },
	{ 200, 0, -340 },
	{ 120, 2, -260 }, -- chicane
	{ 20, 10, -300 }, -- ponte
	{ -120, 10, -380 },
	{ -260, 2, -330 },
	{ -320, 0, -200 },
	{ -280, 0, -80 },
	{ -150, 0, 0 },
}

local control = {}
for i, p in RAW do
	control[i] = Vector3.new(p[1] * SCALE, p[2], p[3] * SCALE)
end
Track.ControlPoints = control

local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
end

local positions = {}
local n = #control
for i = 1, n do
	local p0 = control[(i - 2) % n + 1]
	local p1 = control[i]
	local p2 = control[i % n + 1]
	local p3 = control[(i + 1) % n + 1]
	for s = 0, SUBDIV - 1 do
		table.insert(positions, catmull(p0, p1, p2, p3, s / SUBDIV))
	end
end

local N = #positions
Track.SampleCount = N
Track.Samples = {}

local total = 0
for i = 1, N do
	local prev = positions[(i - 2) % N + 1]
	local nxt = positions[i % N + 1]
	local tangent = (nxt - prev).Unit
	local flat = Vector3.new(tangent.X, 0, tangent.Z).Unit
	local right = flat:Cross(Vector3.yAxis).Unit
	Track.Samples[i] = {
		Index = i,
		Position = positions[i],
		Tangent = tangent,
		Flat = flat,
		Right = right,
		IsBridge = positions[i].Y > 6,
	}
	total += (nxt - positions[i]).Magnitude
end
Track.Length = total
Track.SegmentLength = total / N

-- Checkpoints (o 1º é a linha de largada/chegada)
Track.Checkpoints = {}
for i = 1, N, Track.CheckpointStep do
	table.insert(Track.Checkpoints, Track.Samples[i])
end

-- Centro aproximado (para cenário)
local sum = Vector3.zero
for _, p in positions do
	sum += p
end
Track.Centroid = Vector3.new(sum.X / N, 0, sum.Z / N)

Track.Features = {
	ItemBoxes = { 22, 60, 82, 128, 152 },
	BoostPads = { { Index = 30, Offset = 0 }, { Index = 135, Offset = -8 } },
	Goo = { { Index = 70, Offset = 10 }, { Index = 145, Offset = -11 } },
	Tunnel = { First = 39, Last = 47 },
	RiverIndex = 103,
	Castle = Vector3.new(40 * SCALE, 0, -170 * SCALE),
	Lobby = Vector3.new(0, 0, 120),
}

function Track.Wrap(i: number): number
	return (i - 1) % N + 1
end

-- Procura o sample mais próximo perto de um índice conhecido (barato)
function Track.AdvanceIndex(pos: Vector3, idx: number): number
	local best, bestDist = idx, math.huge
	for j = idx - 3, idx + 12 do
		local k = Track.Wrap(j)
		local p = Track.Samples[k].Position
		local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
		if d < bestDist then
			best, bestDist = k, d
		end
	end
	return best
end

function Track.NearestIndex(pos: Vector3): number
	local best, bestDist = 1, math.huge
	for i = 1, N do
		local d = (Track.Samples[i].Position - pos).Magnitude
		if d < bestDist then
			best, bestDist = i, d
		end
	end
	return best
end

function Track.DistanceToTrack(pos: Vector3): number
	local bestDist = math.huge
	for i = 1, N, 2 do
		local p = Track.Samples[i].Position
		local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
		bestDist = math.min(bestDist, d)
	end
	return bestDist
end

-- Grid de largada em fileiras de 2, atrás da linha
function Track.GetGridCFrames(count: number): { CFrame }
	local s = Track.Samples[1]
	local result = {}
	for i = 1, count do
		local row = math.floor((i - 1) / 2)
		local col = (i - 1) % 2
		local back = 14 + row * 14 + col * 6
		local side = col == 0 and -8 or 8
		local pos = s.Position - s.Flat * back + s.Right * side + Vector3.new(0, 2.5, 0)
		result[i] = CFrame.lookAt(pos, pos + s.Flat)
	end
	return result
end

return Track
