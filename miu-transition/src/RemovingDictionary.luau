--!optimize 2
local Miu = require("../miu")

-- Its state is a miu node in the scope it's called from: the next in call order, or the one named
-- `id` (pass one for a dictionary that's called conditionally or in a loop).
local function RemovingDictionary(dict, lifetime, id)
	lifetime = lifetime or 1

	local state = Miu(id)
	local merged, removing = state.merged, state.removing

	if not merged then
		merged = {}
		removing = {}
		state.merged = merged
		state.removing = removing
		state.mergedCount = 0
		state.removingCount = 0
	end

	local mergedCount = state.mergedCount
	local removingCount = state.removingCount
	local seen = 0

	for k, v in dict do
		seen += 1
		local prev = merged[k]
		if prev == nil then
			merged[k] = v
			mergedCount += 1
		elseif prev ~= v then
			merged[k] = v
		end
		if removingCount > 0 and removing[k] then -- cancel removal
			removing[k] = nil
			removingCount -= 1
		end
	end

	local t0: number? = nil
	if seen < mergedCount then
		t0 = os.clock()
		for k in merged do
			if dict[k] == nil and not removing[k] then -- item k is removed from dict
				removing[k] = t0
				removingCount += 1
			end
		end
	end

	if removingCount > 0 then
		if not t0 then
			t0 = os.clock()
		end
		for k, t1 in removing do
			if (t0 :: number) - t1 >= lifetime then -- complete removal
				merged[k] = nil
				removing[k] = nil
				mergedCount -= 1
				removingCount -= 1
			end
		end
	end

	state.mergedCount = mergedCount
	state.removingCount = removingCount

	return merged, removing
end

return RemovingDictionary
