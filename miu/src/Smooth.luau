local scope = require("./scope")

local SETTLE_EPS = 1e-4
local SETTLE_DECAY = 12 -- e^-12 ~= 6e-6 residual

-- Framerate-independent easing toward `goal`, stored on a persistent miu node. Numbers ease
-- exponentially; any Lerp-able value (Color3, UDim2, Vector2/3, CFrame, …) eases via :Lerp with
-- the equivalent alpha (1 - e^(-rate·dt)), so every type animates identically.
--
-- `id` is optional: without one the node comes from the auto-cursor, so the value is keyed by
-- evaluation order within the enclosing scope. Pass an id whenever that order isn't fixed — a
-- conditional call, a call inside a loop, or sibling Smooth calls in one props table (fields
-- evaluate in source order, so reordering two of them would swap their state silently).
local function Smooth(goal, rate, id)
	local node = scope(id)
	local val = node.value
	if val == nil then
		node.value = goal
		node.goal = goal
		node.time = nil
		return goal
	end

	if val == goal then
		node.time = nil
		return goal
	end

	local now = os.clock()
	local prevTime = node.time
	node.time = now
	local dt = if prevTime then math.min(now - prevTime, 0.1) else (1 / 60)

	local r = rate or 12
	if node.goal ~= goal then
		node.goal = goal
		node.elapsed = 0
	end
	local elapsed = (node.elapsed or 0) + dt
	node.elapsed = elapsed

	if r * elapsed >= SETTLE_DECAY then
		node.value = goal
		node.time = nil
		return goal
	end

	local decay = math.exp(-r * dt)
	if type(goal) == "number" then
		local nextVal = goal + (val - goal) * decay
		if math.abs(goal - nextVal) < SETTLE_EPS then
			nextVal = goal
			node.time = nil
		end
		node.value = nextVal
		return nextVal
	else
		local nextVal = (val :: any):Lerp(goal, 1 - decay)
		node.value = nextVal
		return nextVal
	end
end

return Smooth
