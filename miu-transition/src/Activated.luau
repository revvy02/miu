--!optimize 2
local Miu = require("../miu")

local function Activated(cooldown, instance)
	instance = instance or Miu.peek().instance

	local node = Miu()

	local pressed = instance.GuiState == Enum.GuiState.Press
	local wasPressed = node.pressed or false

	node.pressed = pressed

	-- Rising edge + cooldown (only read os.clock() on an actual rising edge)
	if pressed and not wasPressed then
		local cd = cooldown or 0
		if cd <= 0 then
			return true
		end
		local now = os.clock()
		if now - (node.lastActivated or 0) >= cd then
			node.lastActivated = now
			return true
		end
	end

	return false
end

return Activated
