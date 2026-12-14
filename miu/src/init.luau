--!optimize 2
local Context = require("@self/Context")
local DeltaTime = require("@self/DeltaTime")
local Element = require("@self/Element")
local Portal = require("@self/Portal")
local Smooth = require("@self/Smooth")
local scope = require("@self/scope")

export type MiuNode<T = {}> = scope.MiuNode<T>
export type Context<In, Out = In> = Context.Context<In, Out>

-- Uses retained-scope's keep() when available, with a fallback for older retained-scope releases.
local keep = scope.keep
	or function(id: (string | number)?): any
		local node = scope.peek()
		local children = node.children
		if id ~= nil then
			local child = children[id]
			if child then
				child.visited = true
			end
			return child
		end
		for _, child in children do
			child.visited = true
		end
		return nil
	end

local Miu = setmetatable({
	push = scope.push,
	pop = scope.pop,
	peek = scope.peek,
	defer = scope.defer,
	keep = keep,
	root = scope.root,
	Context = Context,
	DeltaTime = DeltaTime,
	Element = Element,
	Portal = Portal,
	Smooth = Smooth,
}, {
	__call = function(_, id, fn)
		return scope(id, fn)
	end,
})

return Miu
