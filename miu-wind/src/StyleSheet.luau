local Element = require("../miu").Element

local EMPTY_PROPS = table.freeze({})

local function StyleSheet(fn)
	return Element("StyleSheet", EMPTY_PROPS, fn).instance
end

return StyleSheet
