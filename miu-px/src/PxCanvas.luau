--!optimize 2
local Miu = require("../miu")
local curve = require("./curve")
local presets = require("./presets")

type Curve = curve.Curve

export type Config = {
	holder: GuiObject?,
	curve: Curve?,
	factor: number?,
}

-- Shared 1-slot table holding (currentCanvas or viewportScale) * PxScale so every px()
-- call reads one array element with zero function calls and zero multiplies.
local activeFactor: { number } = { 1 }
local scaleMultiplier = 1

-- Cached so unscoped px() and non-holder push() calls don't pay Instance property reads;
-- re-hooked on CurrentCamera replacement (respawn, streaming) so it never goes stale.
local viewportSize = Vector2.zero
local viewportScale = 1
local viewportConnection: RBXScriptConnection? = nil

local canvasStack: { number } = {}
local depth = 0
local currentCanvas: number? = nil

local function syncFactor()
	activeFactor[1] = (currentCanvas or viewportScale) * scaleMultiplier
end

local function watchCamera()
	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	viewportSize = camera.ViewportSize
	viewportScale = presets.default(viewportSize)
	syncFactor()
	viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		viewportSize = camera.ViewportSize
		viewportScale = presets.default(viewportSize)
		syncFactor()
	end)
end

watchCamera()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)

local function setScale(s: number)
	scaleMultiplier = s
	activeFactor[1] = (currentCanvas or viewportScale) * s
end

local function pushFactor(factor: number)
	depth += 1
	canvasStack[depth] = factor
	currentCanvas = factor
	activeFactor[1] = factor * scaleMultiplier
end

-- Factors are computed once at push time; immediate mode re-pushes every
-- frame, so holder sizes never go stale. Curves cache their own lastX -> factor.
local function push(config: Config)
	local factor = config.factor
	if not factor then
		local size = if config.holder then config.holder.AbsoluteSize else viewportSize
		factor = (config.curve or presets.default)(size)
	end
	depth += 1
	canvasStack[depth] = factor
	currentCanvas = factor
	activeFactor[1] = factor * scaleMultiplier
end

local function pop()
	if depth > 0 then
		canvasStack[depth] = nil
		depth -= 1
		currentCanvas = canvasStack[depth]
		activeFactor[1] = (currentCanvas or viewportScale) * scaleMultiplier
	end
end

-- The screen is the canvas when none is pushed.
local function peek(): number
	return currentCanvas or viewportScale
end

local PxCanvas = setmetatable({
	push = push,
	pushFactor = pushFactor,
	pop = pop,
	peek = peek,
	_factor = activeFactor,
	_setScale = setScale,
}, {
	__call = function(_, config: Config, fn: (scale: number) -> ()): Config
		if config == nil and fn == nil then
			return (currentCanvas or viewportScale) :: any
		end
		push(config)
		fn(currentCanvas or viewportScale)
		pop()
		return config
	end,
}) :: Miu.Context<Config, number> & {
	pushFactor: (factor: number) -> (),
	_factor: { number },
	_setScale: (scale: number) -> (),
}

return PxCanvas
