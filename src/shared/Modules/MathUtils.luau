local MathUtils = {}

function MathUtils.moveToward(value: number, target: number, delta: number): number
	if value < target then
		return math.min(value + delta, target)
	end
	return math.max(value - delta, target)
end

-- Ângulo com sinal (em torno de Y) de `a` para `b`. Positivo = `b` está à direita.
function MathUtils.signedAngle(a: Vector3, b: Vector3): number
	local fa = Vector3.new(a.X, 0, a.Z)
	local fb = Vector3.new(b.X, 0, b.Z)
	if fa.Magnitude < 1e-4 or fb.Magnitude < 1e-4 then
		return 0
	end
	fa, fb = fa.Unit, fb.Unit
	return math.atan2(-fa:Cross(fb).Y, fa:Dot(fb))
end

function MathUtils.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function MathUtils.formatTime(seconds: number): string
	seconds = math.max(0, seconds)
	local m = math.floor(seconds / 60)
	local s = seconds - m * 60
	return string.format("%d:%05.2f", m, s)
end

function MathUtils.ordinal(n: number): string
	return tostring(n) .. "º"
end

return MathUtils
