--!native
--!optimize 2
export type Knot = { number }
export type Curve = (Vector2) -> number

local function curve(knots: { Knot }): Curve
	local amount = #knots
	assert(amount > 0, "curve: at least one knot required")

	local sorted = table.clone(knots)
	table.sort(sorted, function(a: Knot, b: Knot)
		return a[1] < b[1]
	end)

	if amount == 1 then
		local value = sorted[1][2]
		return function()
			return value
		end
	end

	if amount == 2 then
		local x0, y0 = sorted[1][1], sorted[1][2]
		local slope = (sorted[2][2] - y0) / (sorted[2][1] - x0)
		local lastX = -1
		local lastResult = 0
		return function(size: Vector2): number
			local x = math.min(size.X, size.Y)
			if x == lastX then
				return lastResult
			end
			lastX = x
			lastResult = y0 + (x - x0) * slope
			return lastResult
		end
	end

	local xs = table.create(amount)
	local ys = table.create(amount)
	local slopes = table.create(amount - 1)
	for k = 1, amount do
		xs[k] = sorted[k][1]
		ys[k] = sorted[k][2]
	end
	for k = 1, amount - 1 do
		slopes[k] = (ys[k + 1] - ys[k]) / (xs[k + 1] - xs[k])
	end

	local lastX = -1
	local lastResult = 0
	return function(size: Vector2): number
		local x = math.min(size.X, size.Y)
		if x == lastX then
			return lastResult
		end
		local i = amount - 1
		for j = 1, amount - 2 do
			if x < xs[j + 1] then
				i = j
				break
			end
		end
		lastX = x
		lastResult = ys[i] + (x - xs[i]) * slopes[i]
		return lastResult
	end
end

return curve
