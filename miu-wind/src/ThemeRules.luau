local Miu = require("../miu")
local Portal = Miu.Portal
local StyleRule = require("./StyleRule")
local px = require("../miu_px").px

local getFactor = (px :: any).factor or function()
	return px.scale(1)
end

return function(palette, fonts)
	local p = palette.palette
	local parent = Miu.peek()
	local target = parent and parent.instance
	local factor = getFactor()

	local group = Portal.push(target, "__ThemeRules")
	if
		group._themeFactor == factor
		and group._themePalette == p
		and group._themeFonts == fonts
		and group._themeTarget == target
	then
		Miu.pop()
		return
	end
	group._themeFactor = factor
	group._themePalette = p
	group._themeFonts = fonts
	group._themeTarget = target

	-------------------------------------------------------
	-- TEXT BASE RESET (priority 0)
	-------------------------------------------------------

	StyleRule(".text", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		TextColor3 = p.text,
		TextXAlignment = Enum.TextXAlignment.Left,
	})

	-------------------------------------------------------
	-- TEXT ROLES (priority 0)
	-------------------------------------------------------

	StyleRule(".title", {
		FontFace = fonts.inter.bold,
		TextSize = px(20),
	})

	StyleRule(".heading", {
		FontFace = fonts.inter.bold,
		TextSize = px(15),
	})

	StyleRule(".label", {
		FontFace = fonts.inter.regular,
		TextSize = px(12),
	})

	StyleRule(".body", {
		FontFace = fonts.inter.regular,
		TextSize = px(14),
		TextWrapped = true,
	})

	StyleRule(".caption", {
		FontFace = fonts.inter.regular,
		TextSize = px(10),
		TextColor3 = p.subtext0,
	})

	StyleRule(".mono", {
		Font = Enum.Font.RobotoMono,
		TextSize = px(12),
	})

	StyleRule(".value", {
		Font = Enum.Font.RobotoMono,
		TextSize = px(12),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = p.green,
	})

	-------------------------------------------------------
	-- SURFACES (priority 0)
	-------------------------------------------------------

	StyleRule(".surface", {
		BackgroundColor3 = p.base,
		BackgroundTransparency = 0,
	})

	StyleRule(".surface-raised", {
		BackgroundColor3 = p.surface0,
		BackgroundTransparency = 0,
	})

	StyleRule(".surface-sunken", {
		BackgroundColor3 = p.mantle,
		BackgroundTransparency = 0,
	})

	StyleRule(".overlay", {
		BackgroundColor3 = p.crust,
		BackgroundTransparency = 0.1,
	})

	-------------------------------------------------------
	-- STATE MODIFIERS (priority 1 — override role colors)
	-------------------------------------------------------

	StyleRule(".selected", { TextColor3 = p.blue }, nil, 1)
	StyleRule(".expanded", { TextColor3 = p.green }, nil, 1)
	StyleRule(".on-path", { TextColor3 = p.yellow }, nil, 1)
	StyleRule(".muted", { TextColor3 = p.overlay1 }, nil, 1)
	StyleRule(".accent", { TextColor3 = p.sky }, nil, 1)
	StyleRule(".disabled", { TextColor3 = p.surface2 }, nil, 1)

	Portal.pop()
end
