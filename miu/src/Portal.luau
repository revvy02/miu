--!optimize 2
local miu = require("./scope")
local unmounting = require("./unmounting")

local MIU_PUSH = miu.push
local MIU_POP = miu.pop
local MIU_PEEK = miu.peek
local MIU_PRUNE = miu.prune

local function on_remove(_parent, _id, child)
	unmounting(child)
end

local function reactor_pop()
	local current = MIU_PEEK()
	if next(current.children) ~= nil then
		MIU_PRUNE(current, on_remove)
	end
	MIU_POP()
end

local function push(target, id)
	local node = MIU_PUSH(id)
	node.isPortal = true
	node.instance = target
	return node
end

local function pop()
	reactor_pop()
end

local function scope(target, id, fn)
	local node = push(target, id)
	if fn then
		fn(node)
	end
	if next(node.children) ~= nil then
		MIU_PRUNE(node, on_remove)
	end
	MIU_POP()
	return node
end

return setmetatable({
	push = push,
	pop = pop,
}, {
	__call = function(_, target, id, fn)
		return scope(target, id, fn)
	end,
})
