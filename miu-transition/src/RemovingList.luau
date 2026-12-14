--!optimize 2
local Miu = require("../miu")

local function byIndexThenSeq(a, b)
	if a.index ~= b.index then
		return a.index < b.index
	end
	return a.seq < b.seq
end

local function RemovingList(items, keyer, lifetime, id)
	lifetime = lifetime or 1

	local state = Miu(id)
	local records, removing, entries = state.records, state.removing, state.entries

	if not records then
		records = {}
		removing = {}
		entries = {}
		state.records = records
		state.removing = removing
		state.entries = entries
		state.recordCount = 0
		state.removingCount = 0
	end

	local frame = (state.frame or 0) + 1
	state.frame = frame

	local recordCount = state.recordCount
	local removingCount = state.removingCount
	local steadyOrder = removingCount == 0
	local t0: number? = nil
	local seen = 0

	-- Refresh records in place; allocate only for first-seen keys
	for i, item in items do
		local key = if keyer then keyer(item) else item.id
		local record = records[key]
		if record then
			record.index = i
			record.value = item
			if record.stamp ~= frame then
				record.stamp = frame
				seen += 1
			end
		else
			if not t0 then
				t0 = os.clock()
			end
			local seq = (state.seq or 0) + 1
			state.seq = seq
			record = { index = i, key = key, value = item, timestamp = t0, seq = seq, stamp = frame }
			records[key] = record
			recordCount += 1
			seen += 1
		end
		if removingCount > 0 and removing[key] then -- cancel removal
			removing[key] = nil
			removingCount -= 1
		end
		if steadyOrder then
			entries[i] = record
		end
	end

	-- Only scan records for departures when fewer distinct keys were seen than tracked
	if seen < recordCount then
		if not t0 then
			t0 = os.clock()
		end
		for key, record in records do
			if record.stamp ~= frame and not removing[key] then
				removing[key] = t0
				removingCount += 1
			end
		end
	end

	-- Complete removals past their lifetime
	if removingCount > 0 then
		if not t0 then
			t0 = os.clock()
		end
		for key, t1 in removing do
			if (t0 :: number) - t1 >= lifetime then
				records[key] = nil
				removing[key] = nil
				recordCount -= 1
				removingCount -= 1
			end
		end
	end

	state.recordCount = recordCount
	state.removingCount = removingCount

	-- Steady state (no exiting items at start or end): entries[1..#items] was populated in exact order
	if steadyOrder and removingCount == 0 then
		local nItems = #items
		local nEntries = #entries
		if nEntries > nItems then
			for i = nItems + 1, nEntries do
				entries[i] = nil
			end
		end
	elseif removingCount == 0 then
		-- All removals just finished/canceled this frame: populate directly by index without sorting
		table.clear(entries)
		for _, record in records do
			entries[record.index] = record
		end
	else
		table.clear(entries)
		local len = 0
		for _, record in records do
			len += 1
			entries[len] = record
		end
		table.sort(entries, byIndexThenSeq)
	end

	return entries, removing
end

return RemovingList
