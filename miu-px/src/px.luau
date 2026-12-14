--!optimize 2
local PxCanvas = require("./PxCanvas")
local _PxScale = require("./PxScale")

local activeFactor = PxCanvas._factor

-- Scale components pass through untouched; only Offset lives in pixel space.
local px = setmetatable({
	factor = function(): number
		return activeFactor[1]
	end,
	even = function(value: number): number
		return math.round(value * activeFactor[1] * 0.5) * 2
	end,
	scale = function(value: number): number
		return value * activeFactor[1]
	end,
	floor = function(value: number): number
		return math.floor(value * activeFactor[1])
	end,
	ceil = function(value: number): number
		return math.ceil(value * activeFactor[1])
	end,
	offset = function(x: number, y: number): UDim2
		local s = activeFactor[1]
		if s == 1 then
			return UDim2.fromOffset(math.round(x), math.round(y))
		end
		return UDim2.fromOffset(math.round(x * s), math.round(y * s))
	end,
	udim2 = function(xs: number, xo: number, ys: number, yo: number): UDim2
		local s = activeFactor[1]
		if s == 1 then
			return UDim2.new(xs, math.round(xo), ys, math.round(yo))
		end
		return UDim2.new(xs, math.round(xo * s), ys, math.round(yo * s))
	end,
	udim = function(sc: number, off: number): UDim
		local s = activeFactor[1]
		if s == 1 then
			return UDim.new(sc, math.round(off))
		end
		return UDim.new(sc, math.round(off * s))
	end,
	vec2 = function(x: number, y: number): Vector2
		local s = activeFactor[1]
		if s == 1 then
			return Vector2.new(math.round(x), math.round(y))
		end
		return Vector2.new(math.round(x * s), math.round(y * s))
	end,
}, {
	__call = function(_, value)
		local s = activeFactor[1]
		if type(value) == "number" then
			return math.round(value * s)
		end
		local t = typeof(value)
		if t == "UDim2" then
			if s == 1 then
				return value
			end
			local vx, vy = value.X, value.Y
			return UDim2.new(vx.Scale, math.round(vx.Offset * s), vy.Scale, math.round(vy.Offset * s))
		elseif t == "UDim" then
			if s == 1 then
				return value
			end
			return UDim.new(value.Scale, math.round(value.Offset * s))
		elseif t == "Vector2" then
			return Vector2.new(math.round(value.X * s), math.round(value.Y * s))
		end
		error(`px: cannot scale a {t}`)
	end,
})

return px
