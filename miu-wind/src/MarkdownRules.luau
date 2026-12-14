local Miu = require("../miu")
local Portal = Miu.Portal
local StyleRule = require("./StyleRule")
local px = require("../miu_px").px

local getFactor = (px :: any).factor or function()
	return px.scale(1)
end

-- Markdown-like convenience aliases.
-- Each rule is self-contained (doesn't depend on ThemeRules tags).
-- State modifiers (selected, muted, etc.) from ThemeRules at priority 1
-- override these at priority 0.
return function(palette, fonts)
	local p = palette.palette
	local parent = Miu.peek()
	local target = parent and parent.instance
	local factor = getFactor()

	local group = Portal.push(target, "__MarkdownRules")
	if
		group._markdownFactor == factor
		and group._markdownPalette == p
		and group._markdownFonts == fonts
		and group._markdownTarget == target
	then
		Miu.pop()
		return
	end
	group._markdownFactor = factor
	group._markdownPalette = p
	group._markdownFonts = fonts
	group._markdownTarget = target

	local TEXT_RESET = {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = p.text,
	}

	local function textRule(selector, overrides)
		local props = table.clone(TEXT_RESET)
		for k, v in overrides do
			props[k] = v
		end
		StyleRule(selector, props)
	end

	textRule(".h1", { FontFace = fonts.inter.bold, TextSize = px(22) })
	textRule(".h2", { FontFace = fonts.inter.bold, TextSize = px(17) })
	textRule(".h3", { FontFace = fonts.inter.bold, TextSize = px(15) })

	textRule(".p", { FontFace = fonts.inter.regular, TextSize = px(16), TextWrapped = true })

	textRule(".code", { Font = Enum.Font.RobotoMono, TextSize = px(14) })

	Portal.pop()
end
