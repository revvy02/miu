--!optimize 2
export type Context<In, Out = In> = typeof(setmetatable(
	{} :: {
		push: (value: In) -> (),
		pop: () -> (),
		peek: () -> Out,
	},
	{} :: {
		__call: ((self: unknown) -> Out) & ((self: unknown, value: In, fn: (value: Out) -> ()) -> In),
	}
))

local function Context<T>(default: T): Context<T>
	local top: T = default
	local depth = 0
	local stack: { T } = {}

	local function push(value: T)
		depth += 1
		stack[depth] = top
		top = value
	end

	local function pop()
		if depth > 0 then
			top = stack[depth]
			stack[depth] = nil :: any
			depth -= 1
		else
			top = default
		end
	end

	local function peek(): T
		return top
	end

	local function scope(value: T, fn: (T) -> ()): T
		depth += 1
		stack[depth] = top
		top = value
		fn(value)
		top = stack[depth]
		stack[depth] = nil :: any
		depth -= 1
		return value
	end

	return (
		setmetatable({
			push = push,
			pop = pop,
			peek = peek,
		}, {
			__call = function(_, value: T, fn: (T) -> ()): T
				if value == nil and fn == nil then
					return top
				else
					return scope(value, fn)
				end
			end,
		})
	) :: Context<T>
end

return Context
