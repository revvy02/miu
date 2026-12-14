--!optimize 2
local Miu = require("../miu")
local Element = Miu.Element

local Dimensions = require("./Dimensions")

local FULL_SIZE = UDim2.fromScale(1, 1)

local function getCachedRange(state, scrollAxis, windowAxis, windowSize, dataLength, dimensions, data, direction)
	if
		state.headOffset == nil
		or state.headOffset > scrollAxis
		or state.tailOffset < windowAxis + scrollAxis
		or state.prevWindowSize ~= windowSize
		or state.prevDataLen ~= dataLength
	then
		return nil, nil
	end

	-- Scalar zero-allocation verification of the cached range's current offsets.
	local headOffset, tailOffset =
		Dimensions.getRangeSpan(dimensions, data, state.cachedHead, state.cachedTail, windowSize, direction)
	if headOffset ~= state.headOffset or tailOffset ~= state.tailOffset then
		return nil, nil
	end

	return state.cachedHead, state.cachedTail
end

local function updateCache(state, head, tail, dimensions, data, windowSize, direction, dataLength)
	if head == 0 or tail == 0 then
		state.headOffset = 0
		state.tailOffset = 0
		state.cachedHead = 0
		state.cachedTail = 0
		state.prevWindowSize = windowSize
		state.prevDataLen = dataLength
		return
	end

	state.headOffset, state.tailOffset = Dimensions.getRangeSpan(dimensions, data, head, tail, windowSize, direction)
	state.cachedHead = head
	state.cachedTail = tail
	state.prevWindowSize = windowSize
	state.prevDataLen = dataLength
end

local function push(props, render)
	local data = props.data
	local dimensions = props.dimensions
	local direction = props.direction or "y"
	local isX = direction == "x"

	-- Outer container frame
	Element.push("Frame", {
		tags = props.tags,
		id = props.id,
		Size = props.Size or FULL_SIZE,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		ZIndex = props.ZIndex,
		LayoutOrder = props.LayoutOrder,
		Visible = props.Visible,
	})

	-- ScrollingFrame — scroll input + scrollbar, empty inside
	local scrollNode = Element("ScrollingFrame", {
		id = "scroll",
		tags = props.tags,
		Size = FULL_SIZE,
		BackgroundTransparency = props.BackgroundTransparency or 1,
		BackgroundColor3 = props.BackgroundColor3,
		ScrollBarThickness = props.ScrollBarThickness,
		ScrollBarImageTransparency = props.ScrollBarImageTransparency,
		ScrollingDirection = if isX then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y,
		BorderSizePixel = 0,
	})

	local scrollInstance = scrollNode.instance
	local canvasPosition = if scrollInstance then scrollInstance.CanvasPosition else Vector2.zero
	local scrollAxis = if isX then canvasPosition.X else canvasPosition.Y

	local windowSize = if scrollInstance then scrollInstance.AbsoluteWindowSize else Vector2.zero
	local overlayNode = Element.push("Frame", {
		id = "overlay",
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Size = UDim2.fromOffset(windowSize.X, windowSize.Y),
		ZIndex = 2,
	})

	local windowAxis = if isX then windowSize.X else windowSize.Y

	-- Only write CanvasSize when it actually changed
	if scrollInstance then
		local canvasSize = Dimensions.getCanvasSize(dimensions, data, windowSize, direction)
		if overlayNode._canvasSize ~= canvasSize then
			overlayNode._canvasSize = canvasSize
			scrollInstance.CanvasSize = canvasSize
		end
	end

	local dataLen = #data
	if dataLen == 0 or windowAxis == 0 then
		return
	end

	-- Compute visible range with offset boundary caching
	local head, tail =
		getCachedRange(overlayNode, scrollAxis, windowAxis, windowSize, dataLen, dimensions, data, direction)
	if head == nil then
		head, tail = Dimensions.getVisibleRange(dimensions, data, scrollAxis, windowAxis, windowSize, direction)
		updateCache(overlayNode, head, tail, dimensions, data, windowSize, direction, dataLen)
	end

	head = math.max(1, head)
	tail = math.min(dataLen, tail)

	-- Hoist constant layout parameters outside the visible-item loop (zero intermediate tables/UDim2)
	local dtype = dimensions.type
	local measureFirst = dimensions._measureFirstItem == true
		and (not dimensions._measured or overlayNode._measuredWindow ~= windowSize)

	if dtype == "consistentSize" or (dtype == "spaced" and dimensions.inner.type == "consistentSize") then
		local itemSz = if dtype == "spaced" then dimensions.inner.size else dimensions.size
		local step = if dtype == "spaced" then itemSz + dimensions.spacing else itemSz
		local sizeUdim = if isX then UDim2.new(0, itemSz, 1, 0) else UDim2.new(1, 0, 0, itemSz)

		for i = head, tail do
			local offset = step * (i - 1) - scrollAxis
			local pos = if isX then UDim2.fromOffset(offset, 0) else UDim2.fromOffset(0, offset)
			Element.push("Frame", {
				id = i,
				BackgroundTransparency = 1,
				Size = sizeUdim,
				Position = pos,
			})
			render(data[i], i)

			if i == head and measureFirst then
				local itemNode = Miu.peek()
				for _, child in itemNode.children do
					if child.instance then
						local measured = if isX then child.instance.AbsoluteSize.X else child.instance.AbsoluteSize.Y
						if measured > 0 then
							dimensions.size = measured
							dimensions._measured = true
							overlayNode._measuredWindow = windowSize
						end
						break
					end
				end
			end

			Element.pop()
		end
	elseif dtype == "consistentUDim2" or (dtype == "spaced" and dimensions.inner.type == "consistentUDim2") then
		local cellUdim = if dtype == "spaced" then dimensions.inner.udim2 else dimensions.udim2
		local spacing = if dtype == "spaced" then dimensions.spacing else 0
		local cols = Dimensions.getAmountPerNonDominant(cellUdim, windowSize, direction)
		local ux, uy = cellUdim.X, cellUdim.Y
		local uxScale, uxOff = ux.Scale, ux.Offset
		local uyScale, uyOff = uy.Scale, uy.Offset
		local step = (if isX then uxOff else uyOff) + spacing

		for i = head, tail do
			local idx0 = i - 1
			local minor = idx0 % cols
			local major = idx0 // cols
			local pos = if isX
				then UDim2.new(0, major * step - scrollAxis, uyScale * minor, uyOff * minor)
				else UDim2.new(uxScale * minor, uxOff * minor, 0, major * step - scrollAxis)
			Element.push("Frame", {
				id = i,
				BackgroundTransparency = 1,
				Size = cellUdim,
				Position = pos,
			})
			render(data[i], i)
			Element.pop()
		end
	else
		local cb = dimensions.callback
		for i = head, tail do
			local rect = cb(data[i], i)
			local adjustedPosition = Dimensions.adjustForScroll(rect.position, scrollAxis, direction)
			Element.push("Frame", {
				id = i,
				BackgroundTransparency = 1,
				Size = rect.size,
				Position = adjustedPosition,
			})
			render(data[i], i)
			Element.pop()
		end
	end
end

local function pop()
	Element.pop() -- overlay
	Element.pop() -- outer container
end

return setmetatable({
	push = push,
	pop = pop,
}, {
	__call = function(_, props, render)
		push(props, render)
		pop()
	end,
})
