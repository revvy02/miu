--!native
--!optimize 2
local Miu = require("../miu")

export type UDimRect = {
	size: UDim2,
	position: UDim2,
}

export type Dimensions =
	{ type: "consistentSize", size: number }
	| { type: "consistentUDim2", udim2: UDim2 }
	| { type: "getter", callback: (value: any, index: number) -> UDimRect }
	| { type: "spaced", spacing: number, inner: Dimensions }

local ZERO_UDIM2 = UDim2.new()

-- Constructors ----------------------------------------------------------------

local Dimensions = {}

function Dimensions.consistentSize(size: number): Dimensions
	return {
		type = "consistentSize",
		size = size,
	}
end

function Dimensions.cachedFirstAbsoluteSize(fallback: number): Dimensions
	local state = Miu()
	if not state.dimensions then
		state.dimensions = {
			type = "consistentSize",
			size = fallback,
			_measureFirstItem = true,
		}
	end
	return state.dimensions
end

function Dimensions.consistentUDim2(udim2: UDim2): Dimensions
	return {
		type = "consistentUDim2",
		udim2 = udim2,
	}
end

function Dimensions.getter(callback: (value: any, index: number) -> UDimRect): Dimensions
	return {
		type = "getter",
		callback = callback,
	}
end

function Dimensions.withSpacing(inner: Dimensions, spacing: number): Dimensions
	assert(
		inner.type ~= "getter",
		"withSpacing does not support getter. Instead, include your padding as part of your returned position."
	)

	-- Flatten nested spaced
	if inner.type == "spaced" then
		return Dimensions.withSpacing(inner.inner, spacing)
	end

	return {
		type = "spaced",
		spacing = spacing,
		inner = inner,
	}
end

-- Methods ---------------------------------------------------------------------

function Dimensions.getAmountPerNonDominant(udim2: UDim2, windowSize: Vector2, direction: string): number
	if direction == "x" then
		local y = udim2.Y
		return math.max(1, windowSize.Y // (y.Offset + y.Scale * windowSize.Y))
	else
		local x = udim2.X
		return math.max(1, windowSize.X // (x.Offset + x.Scale * windowSize.X))
	end
end

local function getDominantAxis(vector: Vector2, direction: string): number
	if direction == "x" then
		return vector.X
	else
		return vector.Y
	end
end

local function getUDimSizeForConsistentSize(size: number, direction: string): UDim2
	if direction == "x" then
		return UDim2.new(0, size, 1, 0)
	else
		return UDim2.new(1, 0, 0, size)
	end
end

local function getPositionForConsistentSize(size: number, index: number, direction: string): UDim2
	if direction == "x" then
		return UDim2.fromOffset(size * (index - 1), 0)
	else
		return UDim2.fromOffset(0, size * (index - 1))
	end
end

local function getPositionForConsistentUDim2(udim2: UDim2, index: number, windowSize: Vector2, direction: string): UDim2
	local amountPerNonDominant = Dimensions.getAmountPerNonDominant(udim2, windowSize, direction)
	local idx0 = index - 1
	local minor = idx0 % amountPerNonDominant
	local major = idx0 // amountPerNonDominant

	if direction == "x" then
		local ux, uy = udim2.X, udim2.Y
		return UDim2.new(0, major * ux.Offset, uy.Scale * minor, uy.Offset * minor)
	else
		local ux, uy = udim2.X, udim2.Y
		return UDim2.new(ux.Scale * minor, ux.Offset * minor, 0, major * uy.Offset)
	end
end

-- Zero-allocation scalar span along the scroll axis for range boundary & canvas checks.
function Dimensions.getRangeSpan(
	dimensions: Dimensions,
	data: { any },
	head: number,
	tail: number,
	windowSize: Vector2,
	direction: string
): (number, number)
	local dtype = dimensions.type
	if dtype == "consistentSize" then
		local sz = (dimensions :: any).size
		return sz * (head - 1), sz * tail
	elseif dtype == "spaced" then
		local inner = (dimensions :: any).inner
		local spacing = (dimensions :: any).spacing
		if inner.type == "consistentSize" then
			local sz = inner.size
			local step = sz + spacing
			return step * (head - 1), step * (tail - 1) + sz
		elseif inner.type == "consistentUDim2" then
			local u = inner.udim2
			local cols = Dimensions.getAmountPerNonDominant(u, windowSize, direction)
			local dom = if direction == "x" then u.X.Offset else u.Y.Offset
			local step = dom + spacing
			return ((head - 1) // cols) * step, ((tail - 1) // cols) * step + dom
		end
	elseif dtype == "consistentUDim2" then
		local u = (dimensions :: any).udim2
		local cols = Dimensions.getAmountPerNonDominant(u, windowSize, direction)
		local dom = if direction == "x" then u.X.Offset else u.Y.Offset
		return ((head - 1) // cols) * dom, ((tail - 1) // cols) * dom + dom
	elseif dtype == "getter" then
		local cb = (dimensions :: any).callback
		local headRect = cb(data[head], head)
		local tailRect = cb(data[tail], tail)
		if direction == "x" then
			return headRect.position.X.Offset, tailRect.position.X.Offset + tailRect.size.X.Offset
		else
			return headRect.position.Y.Offset, tailRect.position.Y.Offset + tailRect.size.Y.Offset
		end
	end
	error("Unknown dimension type: " .. tostring(dtype))
end

function Dimensions.getUDimRect(
	dimensions: Dimensions,
	item: any,
	index: number,
	windowSize: Vector2,
	direction: string
): UDimRect
	if dimensions.type == "consistentSize" then
		return {
			size = getUDimSizeForConsistentSize(dimensions.size, direction),
			position = getPositionForConsistentSize(dimensions.size, index, direction),
		}
	elseif dimensions.type == "consistentUDim2" then
		return {
			size = dimensions.udim2,
			position = getPositionForConsistentUDim2(dimensions.udim2, index, windowSize, direction),
		}
	elseif dimensions.type == "getter" then
		return dimensions.callback(item, index)
	elseif dimensions.type == "spaced" then
		if dimensions.inner.type == "consistentSize" then
			return {
				size = getUDimSizeForConsistentSize(dimensions.inner.size, direction),
				position = getPositionForConsistentSize(dimensions.inner.size + dimensions.spacing, index, direction),
			}
		elseif dimensions.inner.type == "consistentUDim2" then
			local u = dimensions.inner.udim2
			local cols = Dimensions.getAmountPerNonDominant(u, windowSize, direction)
			local idx0 = index - 1
			local minor = idx0 % cols
			local major = idx0 // cols
			local ux, uy = u.X, u.Y
			local pos = if direction == "x"
				then UDim2.new(0, major * (ux.Offset + dimensions.spacing), uy.Scale * minor, uy.Offset * minor)
				else UDim2.new(ux.Scale * minor, ux.Offset * minor, 0, major * (uy.Offset + dimensions.spacing))
			return {
				size = u,
				position = pos,
			}
		else
			error("Unsupported spaced dimensions")
		end
	else
		error("Unknown dimension type: " .. tostring(dimensions.type))
	end
end

function Dimensions.getCanvasSize(dimensions: Dimensions, data: { any }, windowSize: Vector2, direction: string): UDim2
	local n = #data
	if n == 0 then
		return ZERO_UDIM2
	end
	local _, tailEnd = Dimensions.getRangeSpan(dimensions, data, n, n, windowSize, direction)
	if direction == "x" then
		return UDim2.fromOffset(tailEnd, 0)
	else
		return UDim2.fromOffset(0, tailEnd)
	end
end

-- Visible range calculation ---------------------------------------------------

local function getVisibleRangeConsistentSize(
	scrollAxis: number,
	windowAxis: number,
	size: number,
	dataLength: number
): (number, number)
	local head = 1 + scrollAxis // size
	local tail = 1 + (scrollAxis + windowAxis) // size
	return math.max(1, head), math.min(dataLength, tail)
end

local function getVisibleRangeGrid(
	scrollAxis: number,
	windowAxis: number,
	udim2: UDim2,
	spacing: number,
	windowSize: Vector2,
	direction: string,
	dataLength: number
): (number, number)
	local amountPerNonDominant = Dimensions.getAmountPerNonDominant(udim2, windowSize, direction)
	local dominantSize = (if direction == "x" then udim2.X.Offset else udim2.Y.Offset) + spacing
	local head = 1 + (scrollAxis // dominantSize) * amountPerNonDominant
	local tail = (1 + (scrollAxis + windowAxis) // dominantSize) * amountPerNonDominant
	return math.max(1, head), math.min(dataLength, tail)
end

local function compareInView(udimRect: UDimRect, scrollAxis: number, windowEnd: number, isX: boolean): number
	local position = if isX then udimRect.position.X.Offset else udimRect.position.Y.Offset
	local size = if isX then udimRect.size.X.Offset else udimRect.size.Y.Offset
	if position + size < scrollAxis then
		return -1 -- before
	elseif position > windowEnd then
		return 1 -- after
	else
		return 0 -- inside
	end
end

local function getVisibleRangeGetter(
	data: { any },
	getUDimRect: (value: any, index: number) -> UDimRect,
	scrollAxis: number,
	windowAxis: number,
	direction: string
): (number, number)
	local isX = direction == "x"
	local windowEnd = scrollAxis + windowAxis
	local low = 1
	local high = #data

	while low <= high do
		local mid = (low + high) // 2
		local comparison = compareInView(getUDimRect(data[mid], mid), scrollAxis, windowEnd, isX)

		if comparison == 1 then
			high = mid - 1
		elseif comparison == -1 then
			low = mid + 1
		else
			local min = mid
			while min > 1 do
				if compareInView(getUDimRect(data[min - 1], min - 1), scrollAxis, windowEnd, isX) ~= 0 then
					break
				end
				min -= 1
			end

			local max = mid
			while max < #data do
				if compareInView(getUDimRect(data[max + 1], max + 1), scrollAxis, windowEnd, isX) ~= 0 then
					break
				end
				max += 1
			end

			return min, max
		end
	end

	return 0, 0
end

function Dimensions.getVisibleRange(
	dimensions: Dimensions,
	data: { any },
	scrollAxis: number,
	windowAxis: number,
	windowSize: Vector2,
	direction: string
): (number, number)
	if dimensions.type == "consistentSize" then
		return getVisibleRangeConsistentSize(scrollAxis, windowAxis, dimensions.size, #data)
	elseif dimensions.type == "consistentUDim2" then
		return getVisibleRangeGrid(scrollAxis, windowAxis, dimensions.udim2, 0, windowSize, direction, #data)
	elseif dimensions.type == "getter" then
		return getVisibleRangeGetter(data, dimensions.callback, scrollAxis, windowAxis, direction)
	elseif dimensions.type == "spaced" then
		if dimensions.inner.type == "consistentSize" then
			return getVisibleRangeConsistentSize(
				scrollAxis,
				windowAxis,
				dimensions.inner.size + dimensions.spacing,
				#data
			)
		elseif dimensions.inner.type == "consistentUDim2" then
			return getVisibleRangeGrid(
				scrollAxis,
				windowAxis,
				dimensions.inner.udim2,
				dimensions.spacing,
				windowSize,
				direction,
				#data
			)
		else
			error("Unsupported spaced dimensions")
		end
	else
		error("Unknown dimension type: " .. tostring(dimensions.type))
	end
end

function Dimensions.adjustForScroll(position: UDim2, scrollAxis: number, direction: string): UDim2
	local px, py = position.X, position.Y
	if direction == "x" then
		return UDim2.new(0, px.Offset - scrollAxis, py.Scale, py.Offset)
	else
		return UDim2.new(px.Scale, px.Offset, 0, py.Offset - scrollAxis)
	end
end

Dimensions.getDominantAxis = getDominantAxis

return Dimensions
