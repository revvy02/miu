--!optimize 2
local Element = require("../miu").Element
local Portal = require("../miu").Portal

local EPSILON = 0.03
local WHITE = Color3.new(1, 1, 1)
local FULL_SIZE = UDim2.fromScale(1, 1)

local FRAME_PROPS = table.freeze({
	id = "Frame",
	BackgroundTransparency = 1,
	Size = FULL_SIZE,
	Visible = true,
})

local FRAME_HIDDEN_PROPS = table.freeze({
	id = "Frame",
	BackgroundTransparency = 1,
	Size = FULL_SIZE,
	Visible = false,
})

local CANVAS_HIDDEN_PROPS = table.freeze({
	id = "Canvas",
	BackgroundTransparency = 1,
	Size = FULL_SIZE,
	Visible = false,
})

local function push(props)
	local transparency = props.groupTransparency or 0
	local groupColor = props.groupColor
	local needsCanvas = transparency > EPSILON or (groupColor ~= nil and groupColor ~= WHITE)

	local container = Element.push("Frame", {
		id = props.id,
		BackgroundTransparency = 1,
		Size = props.size or FULL_SIZE,
		AutomaticSize = props.automaticSize,
		Position = props.position,
		AnchorPoint = props.anchorPoint,
		LayoutOrder = props.layoutOrder,
		ZIndex = props.zIndex,
	})

	local targetInstance
	if needsCanvas then
		container._hasCanvas = true
		local canvas = Element("CanvasGroup", {
			id = "Canvas",
			BackgroundTransparency = 1,
			GroupTransparency = transparency,
			GroupColor3 = groupColor or WHITE,
			Size = FULL_SIZE,
			Visible = true,
		})
		Element("Frame", FRAME_HIDDEN_PROPS)
		targetInstance = canvas.instance
	else
		if container._hasCanvas then
			Element("CanvasGroup", CANVAS_HIDDEN_PROPS)
		end
		local frame = Element("Frame", FRAME_PROPS)
		targetInstance = frame.instance
	end

	Portal.push(targetInstance, "Portal")

	return container
end

local function pop()
	Portal.pop()
	Element.pop()
end

return setmetatable({
	push = push,
	pop = pop,
}, {
	__call = function(_, props, fn)
		local node = push(props)
		if fn then
			fn(node)
		end
		pop()
		return node
	end,
})
