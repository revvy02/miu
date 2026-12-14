-- Builds a clean tag array, filtering nil/false values.
-- Usage: tags("text", "label", isSelected and "selected", onPath and "on-path")
return function(...): { string }
	local n = select("#", ...)
	local result = table.create(n)
	local len = 0
	for i = 1, n do
		local v = select(i, ...)
		if v then
			len += 1
			result[len] = v
		end
	end
	return result
end
