--!optimize 2
local Element = require("../miu").Element
local Miu = require("../miu")

local Float = require("./Float")
local LazyCanvas = require("./LazyCanvas")
local cubicOut = require("./utils/cubicOut")

local CENTER = UDim2.fromScale(0.5, 0.5)
local CENTER_ANCHOR = Vector2.new(0.5, 0.5)
local DECAY = 12
local IN_DIRECTION = UDim2.fromScale(-1.5, -0.5)
local OUT_DIRECTION = UDim2.fromScale(1.5, -0.5)
local FULL_SIZE = UDim2.fromScale(1, 1)
local FLOAT_OVERSIZE = UDim2.fromScale(3, 3)
local FLOAT_INNER_SIZE = UDim2.fromScale(1 / 3, 1 / 3)
local FLOAT_INNER_PROPS = table.freeze({
	BackgroundTransparency = 1,
	Size = FLOAT_INNER_SIZE,
	Position = CENTER,
	AnchorPoint = CENTER_ANCHOR,
})

local PRESETS = {
	slideDiagonal = table.freeze({
		animateDirection = true,
		animateInDirection = IN_DIRECTION,
		animateOutDirection = OUT_DIRECTION,
		animateTransparency = true,
	}),
	slideDown = table.freeze({
		animateDirection = true,
		animateInDirection = UDim2.fromScale(0.5, 0),
		animateOutDirection = UDim2.fromScale(0.5, 0),
		animateTransparency = true,
	}),
	fade = table.freeze({
		animateDirection = false,
		animateTransparency = true,
	}),
	collapseHeight = table.freeze({
		animateDirection = false,
		animateTransparency = true,
		animateHeightTransform = true,
	}),
	collapseWidth = table.freeze({
		animateDirection = false,
		animateTransparency = true,
		animateWidthTransform = true,
	}),
	collapseBoth = table.freeze({
		animateDirection = false,
		animateTransparency = true,
		animateWidthTransform = true,
		animateHeightTransform = true,
	}),
}
local NO_PRESET = table.freeze({})

-- Precedence: explicit prop > preset value > built-in default. Booleans need
-- the nil checks — an explicit false must beat a preset's true.
local function resolve(explicit, presetValue, default)
	if explicit ~= nil then
		return explicit
	end
	if presetValue ~= nil then
		return presetValue
	end
	return default
end

local function Transition(props, fn)
	local preset = if props.preset ~= nil
		then PRESETS[props.preset] or error(`Transition: unknown preset "{props.preset}"`, 2)
		else NO_PRESET

	local show = props.show
	local decay = resolve(props.decay, preset.decay, DECAY)
	local animateDirection = resolve(props.animateDirection, preset.animateDirection, true)
	local animateInDirection = resolve(props.animateInDirection, preset.animateInDirection, IN_DIRECTION)
	local animateOutDirection = resolve(props.animateOutDirection, preset.animateOutDirection, OUT_DIRECTION)
	local animateTransparency = resolve(props.animateTransparency, preset.animateTransparency, true)
	local animateWidthTransform = resolve(props.animateWidthTransform, preset.animateWidthTransform, false)
	local animateHeightTransform = resolve(props.animateHeightTransform, preset.animateHeightTransform, false)
	local mapTransparency = resolve(props.mapTransparency, preset.mapTransparency, cubicOut)

	local state = Miu(props.id)

	if state.alpha == nil then
		state.alpha = 1
		state.targetPosition = if show then animateInDirection else animateOutDirection
	end

	if show and state.alpha >= 1 then
		state.targetPosition = animateInDirection
	end

	local targetAlpha = if show then 0 else 1
	local targetPosition = if show then (props.contentPosition or CENTER) else animateOutDirection
	local alpha = state.alpha

	local needsAlpha = alpha ~= targetAlpha
	local needsPos = animateDirection and state.targetPosition ~= targetPosition

	if needsAlpha or needsPos then
		local now = os.clock()
		local prevTime = state.time
		state.time = now
		local dt = if prevTime then (now - prevTime) else 0
		local expFactor = math.exp(-decay * dt)

		if needsAlpha then
			local nextAlpha = targetAlpha + (alpha - targetAlpha) * expFactor
			if math.abs(targetAlpha - nextAlpha) < 0.01 then
				alpha = targetAlpha
			else
				alpha = nextAlpha
			end
			state.alpha = alpha
		end

		if needsPos then
			if alpha == targetAlpha then
				state.targetPosition = targetPosition
			else
				state.targetPosition = state.targetPosition:Lerp(targetPosition, 1 - expFactor)
			end
		end
	else
		state.time = nil
	end

	local baseTransparency = props.groupTransparency or 0
	local animTransparency = if animateTransparency then (if alpha == 0 then 0 else mapTransparency(alpha)) else 0
	local groupTransparency = math.max(baseTransparency, animTransparency)

	local renderFloatingChildren = props.renderFloatingChildren
	if renderFloatingChildren then
		local origFloating = renderFloatingChildren
		renderFloatingChildren = function()
			LazyCanvas.push({
				groupTransparency = groupTransparency,
				groupColor = props.groupColor,
				size = FLOAT_OVERSIZE,
				automaticSize = Enum.AutomaticSize.XY,
				position = CENTER,
				anchorPoint = CENTER_ANCHOR,
			})
			Element.push("Frame", FLOAT_INNER_PROPS)
			origFloating()
			Element.pop()
			LazyCanvas.pop()
		end
	end

	local visible = alpha < 1

	Float({
		id = props.id,
		widthTransform = props.widthTransform or (if animateWidthTransform then (1 - alpha) else 1),
		heightTransform = props.heightTransform or (if animateHeightTransform then (1 - alpha) else 1),
		scale = props.scale,

		size = props.size,
		automaticSize = props.automaticSize,
		position = props.position,
		anchorPoint = props.anchorPoint,
		rotation = props.rotation,
		backgroundColor3 = props.backgroundColor3,
		backgroundTransparency = props.backgroundTransparency or 1,
		clipsDescendants = props.clipsDescendants,
		visible = props.visible,
		zIndex = props.zIndex,
		layoutOrder = props.layoutOrder,
		tags = props.tags,
		contentAnchorPoint = CENTER_ANCHOR,
		contentPosition = if animateDirection then state.targetPosition else props.contentPosition,
		renderFloatingChildren = renderFloatingChildren,
	}, function()
		LazyCanvas.push({
			groupTransparency = groupTransparency,
			groupColor = props.groupColor,
			size = FULL_SIZE,
		})
		if fn then
			fn(visible)
		end
		LazyCanvas.pop()
	end)

	return visible
end

return Transition
