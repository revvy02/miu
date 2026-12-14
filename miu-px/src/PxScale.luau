--!optimize 2
local Miu = require("../miu")
local PxCanvas = require("./PxCanvas")

local setCanvasScale = PxCanvas._setScale
local scale = 1
local scaleStack: { number } = {}
local depth = 0

local function push(factor: number)
	depth += 1
	scaleStack[depth] = scale
	scale *= factor
	setCanvasScale(scale)
end

local function pop()
	if depth > 0 then
		scale = scaleStack[depth]
		scaleStack[depth] = nil
		depth -= 1
	else
		scale = 1
	end
	setCanvasScale(scale)
end

local function peek(): number
	return scale
end

return (
	setmetatable({
		push = push,
		pop = pop,
		peek = peek,
	}, {
		__call = function(_, factor: number, render: (scale: number) -> ()): number
			if factor == nil and render == nil then
				return scale
			end
			push(factor)
			render(scale)
			pop()
			return factor
		end,
	})
) :: Miu.Context<number>
