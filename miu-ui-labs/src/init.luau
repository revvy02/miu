local RunService = game:GetService("RunService")

local Miu = require("./miu")
local Portal = Miu.Portal
local PxCanvas = require("./miu_px").PxCanvas
local UILabs = require("./ui_labs")

-- Publish miu root to real _G so rodeo can access the live tree
-- (UI Labs sandboxes _G per-story, OriginalG is the unsandboxed one)
local realG = UILabs.Environment.OriginalG
realG._MIU_ROOT = Miu.root

local function MiuStory(config, render)
	return UILabs.CreateGenericStory({
		name = config.name,
		summary = config.summary,
		controls = config.controls,
	}, function(props)
		local controls = props.controls
		local target = props.target
		local canvasConfig = { holder = target }

		local unsubscribe = props.subscribe(function(values)
			controls = values
		end)

		local function drawStory()
			render(controls, target)
		end

		local function drawCanvas()
			-- Stories scale to the story canvas, not the monitor
			PxCanvas(canvasConfig, drawStory)
		end

		local connection = RunService.PreRender:Connect(function()
			Portal(target, "story", drawCanvas)
		end)

		return function()
			connection:Disconnect()
			unsubscribe()
			-- Final empty pass triggers prune → unmounts all miu nodes
			Portal(target, "story", function() end)
		end
	end)
end

return {
	MiuStory = MiuStory,
}
