--!optimize 2
local Miu = require("../miu")

local RemovingList = require("./RemovingList")
local Transition = require("./Transition")

local DEFAULT_TRAIL_DELAY = 0.1

local function TransitionList(props, render)
	-- The list's own node, open while its state is worked out: its RemovingList and its trail
	-- are kept under it. The rows are rendered after it closes, into the caller's scope.
	-- props.id is read here, before the per-row loop reuses props as each Transition's props.
	local list = Miu.push(props.id)

	local entries, removing = RemovingList(props.items, props.keyer)
	local count = #entries

	-- Read before the per-row loop reuses props as each Transition's props table.
	local listShown = if props.show ~= nil then props.show else count > 0

	-- Without a trail all rows toggle together; with one, the trail alpha gates
	-- how many rows are revealed.
	local trailIndex = if listShown then count else 0
	local hasTrail = props.animateTrailDelay ~= nil or props.animateTrailDuration ~= nil

	if hasTrail then
		if count == 0 then
			-- Empty: the next population staggers from the start.
			list.trailAlpha = 1
			list.trailTime = nil
		else
			local totalDuration = props.animateTrailDuration
				or (count - 1) * (props.animateTrailDelay or DEFAULT_TRAIL_DELAY)
			local alpha = list.trailAlpha or 1
			local target = if listShown then 0 else 1

			if alpha ~= target then
				if totalDuration > 0 then
					local now = os.clock()
					local prevTime = list.trailTime
					list.trailTime = now
					local dt = if prevTime then (now - prevTime) else 0
					local step = dt / totalDuration
					alpha = if alpha > target then math.max(target, alpha - step) else math.min(target, alpha + step)
				else
					alpha = target
				end
				list.trailAlpha = alpha
			else
				list.trailTime = nil
			end

			trailIndex = math.ceil((1 - alpha) * count)
		end
	end

	Miu.pop()

	local anyVisible = false

	-- Iterate all entries, pass props directly to Transition. Removed rows
	-- animate out via show=false and unmount when their lifetime expires.
	for i, record in entries do
		local isRemoving = removing[record.key] ~= nil

		props.id = record.key
		props.show = not isRemoving and i <= trailIndex
		props.layoutOrder = i

		local visible = Transition(props, function(rowVisible)
			if rowVisible then
				render(record.key, record.value, isRemoving)
			end
		end)

		anyVisible = anyVisible or visible
	end

	return anyVisible
end

return TransitionList
