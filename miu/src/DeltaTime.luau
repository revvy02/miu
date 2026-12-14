--!optimize 2
local scope = require("./scope")

-- Seconds since this call site last ran, kept on its own persistent node so
-- every caller measures its own cadence.
local function DeltaTime(id): number
	local node = scope(id)

	local now = os.clock()
	local prev = node.time
	node.time = now
	if not prev then
		return 0
	end

	return now - prev
end

return DeltaTime
