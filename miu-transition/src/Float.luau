--!optimize 2
local Element = require("../miu").Element
local defer = require("../miu").defer

local PIXEL_BIAS = 0.975 -- helps with the 1 pixel stuttering when animations converge, as UDim2 offset rounds to nearest pixel
local DEFAULT_SIZE = UDim2.new()
local DEFAULT_CENTER = UDim2.fromScale(0.5, 0.5)
local DEFAULT_ANCHOR = Vector2.new(0.5, 0.5)
local FULL_SIZE = UDim2.fromScale(1, 1)

local RULER_PROPS = table.freeze({
	id = "UIScaleDeriver",
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(-100, 0),
	Size = UDim2.fromOffset(100, 0),
	ZIndex = -1,
})

local function applyTransform(size: UDim2, widthTransform, heightTransform): UDim2
	local x, y = size.X, size.Y
	local xo, yo = x.Offset, y.Offset

	-- UDim transforms: affine on offset only, scale passes through
	if typeof(widthTransform) == "UDim" then
		local newXOffset = xo * widthTransform.Scale + widthTransform.Offset
		local newYOffset = if typeof(heightTransform) == "UDim"
			then yo * heightTransform.Scale + heightTransform.Offset
			else yo * heightTransform
		local newYScale = if typeof(heightTransform) == "UDim" then y.Scale else y.Scale * heightTransform
		return UDim2.new(x.Scale, newXOffset + PIXEL_BIAS, newYScale, newYOffset + PIXEL_BIAS)
	elseif typeof(heightTransform) == "UDim" then
		local newYOffset = yo * heightTransform.Scale + heightTransform.Offset
		return UDim2.new(x.Scale * widthTransform, xo * widthTransform + PIXEL_BIAS, y.Scale, newYOffset + PIXEL_BIAS)
	end

	-- Numeric transforms: multiply both scale and offset. The bias scales with the
	-- transform so a zero transform is EXACTLY zero: a flat bias leaves a collapsed
	-- row ~1px tall until its removal lifetime expires, and that pixel popping out
	-- at unmount reads as a one-frame flicker at the end of the exit animation.
	return UDim2.new(
		x.Scale * widthTransform,
		xo * widthTransform + PIXEL_BIAS * widthTransform,
		y.Scale * heightTransform,
		yo * heightTransform + PIXEL_BIAS * heightTransform
	)
end

local function computeContentSize(size: UDim2, automaticSize: Enum.AutomaticSize?): UDim2
	if automaticSize == nil then
		return FULL_SIZE
	end
	local sx, sy = size.X, size.Y
	if automaticSize == Enum.AutomaticSize.Y then
		return UDim2.new(sx.Scale, sx.Offset, 0, sy.Offset)
	elseif automaticSize == Enum.AutomaticSize.X then
		return UDim2.new(0, sx.Offset, sy.Scale, sy.Offset)
	elseif automaticSize == Enum.AutomaticSize.XY then
		return UDim2.fromOffset(sx.Offset, sy.Offset)
	else
		return FULL_SIZE
	end
end

local function computeContainerSize(
	size: UDim2,
	contentAbsoluteSize: Vector2,
	automaticSize: Enum.AutomaticSize?
): UDim2
	if automaticSize == Enum.AutomaticSize.Y then
		return UDim2.new(size.X.Scale, size.X.Offset, 0, contentAbsoluteSize.Y)
	elseif automaticSize == Enum.AutomaticSize.X then
		return UDim2.new(0, contentAbsoluteSize.X, size.Y.Scale, size.Y.Offset)
	elseif automaticSize == Enum.AutomaticSize.XY then
		return UDim2.fromOffset(contentAbsoluteSize.X, contentAbsoluteSize.Y)
	else
		return size
	end
end

local function Float(props, renderChildren)
	local size = props.size or DEFAULT_SIZE
	local automaticSize = props.automaticSize
	local contentPosition = props.contentPosition or DEFAULT_CENTER
	local contentAnchorPoint = props.contentAnchorPoint or DEFAULT_ANCHOR
	local widthTransform = props.widthTransform or 1
	local heightTransform = props.heightTransform or 1

	local node = Element.push("Frame", {
		id = props.id,
		BackgroundTransparency = props.backgroundTransparency or 1,
		BackgroundColor3 = props.backgroundColor3,
		Position = props.position,
		AnchorPoint = props.anchorPoint,
		Rotation = props.rotation,
		ClipsDescendants = props.clipsDescendants,
		Visible = props.visible,
		ZIndex = props.zIndex,
		LayoutOrder = props.layoutOrder,
	})

	local content = Element("Frame", {
		tags = props.tags,
		id = "Content",
		BackgroundTransparency = 1,
		AutomaticSize = automaticSize,
		AnchorPoint = contentAnchorPoint,
		Position = contentPosition,
		Size = computeContentSize(size, automaticSize),
		ZIndex = props.contentZIndex or 2,
	}, renderChildren)

	local derivedScale = props.scale
	if derivedScale == nil then
		derivedScale = 1
		if automaticSize or props.renderFloatingChildren then
			local ruler = Element("Frame", RULER_PROPS)
			derivedScale = ruler.instance.AbsoluteSize.X / 100
		end
	end

	local containerSize
	if automaticSize and content.instance and derivedScale > 0 then
		local measured = content.instance.AbsoluteSize / derivedScale
		containerSize =
			computeContainerSize(size, Vector2.new(math.round(measured.X), math.round(measured.Y)), automaticSize)
	else
		containerSize = size
	end

	if props.renderFloatingChildren then
		local parentSize = if node.instance.Parent ~= nil and derivedScale > 0
			then node.instance.Parent.AbsoluteSize / derivedScale
			else Vector2.zero
		local cx, cy = containerSize.X, containerSize.Y
		local untransformedX = cx.Scale * parentSize.X + cx.Offset
		local untransformedY = cy.Scale * parentSize.Y + cy.Offset

		Element("Frame", {
			id = "FloatingChildren",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(untransformedX, untransformedY),
			Position = contentPosition,
			AnchorPoint = contentAnchorPoint,
			ZIndex = 1,
		}, props.renderFloatingChildren)
	end

	local transformedSize = applyTransform(containerSize, widthTransform, heightTransform)
	Element.pop()

	-- Deferred to the scope Float was called in, so it lands with its siblings' (see the header).
	-- Skipped when the computed size matches the last written value.
	if node._floatSize ~= transformedSize then
		node._floatSize = transformedSize
		defer(function()
			node.instance.Size = transformedSize
		end)
	end
	return node :: any
end

return Float
