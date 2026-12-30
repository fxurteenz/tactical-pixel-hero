--!strict
-- Reuses GuiObjects that appear and disappear many times per fight (effects, blood drops, damage numbers).

export type ObjectPool<T> = {
	Acquire: (self: ObjectPool<T>) -> T,
	Release: (self: ObjectPool<T>, object: T) -> (),
	Destroy: (self: ObjectPool<T>) -> (),
}

local ObjectPool = {}

function ObjectPool.new<T>(create: () -> T & GuiObject): ObjectPool<T & GuiObject>
	local all: { T & GuiObject } = {}
	local free: { T & GuiObject } = {}
	local pool = {}

	function pool.Acquire(_self: any): T & GuiObject
		local object = table.remove(free)
		if not object then
			object = create()
			table.insert(all, object :: any)
		end
		local acquired = object :: T & GuiObject
		acquired.Visible = true
		return acquired
	end

	function pool.Release(_self: any, object: T & GuiObject)
		object.Visible = false
		table.insert(free, object)
	end

	function pool.Destroy(_self: any)
		for _, object in ipairs(all) do
			object:Destroy()
		end
		table.clear(all)
		table.clear(free)
	end

	return pool :: any
end

return ObjectPool
