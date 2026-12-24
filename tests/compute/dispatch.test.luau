const Dispatch = require("../../src/compute/dispatch")
const Flow = require("../../src")
const compute = require("../support/compute")
const test = require("@std/test")
const text = require("../support/text")

const Node = Flow.Node

type Node = Flow.Node

const function label(style: Flow.StyleInput, words: string): Node
	const node = Node.new(style)
	node:setMeasure(text(words))
	return node
end

const function boxOf(node: Node): { number }
	const layout = node.layout
	return { layout.x, layout.y, layout.width, layout.height }
end

--- Everything a layout stores on a node, except for what hosts read and the key it can be found under.
const function stored(node: Node): { [string]: vector }
	const fields: { [string]: vector } = {}
	-- The checker iterates over maps only, not over tables with named fields.
	for name, value in node :: { read [string]: unknown } do
		if type(value) == "vector" and name ~= "_layoutSpace" and name ~= "_layoutParentSize" then
			fields[name] = value
		end
	end
	return fields
end

test.suite("Nested layout", function(suite)
	suite:case("sizes and places children through the contract", function(assert)
		const title = label({ margin = 2 }, "HHH")
		const body = label({ padding = 5 }, "HH HH HH")
		const inner = Node.new({ flexDirection = "column", border = 1 }, { body })
		const root = Node.new({ flexDirection = "column", padding = 3, width = 46 }, { title, inner })
		Flow.computeLayout(root)
		-- Stretched to the width inside the root, less its margins.
		assert.eq(boxOf(title), { 5, 5, 36, 10 })
		-- 40 wide inside the root, 38 inside the border and 28 inside the padding: one word for each line.
		assert.eq(boxOf(inner), { 3, 17, 40, 42 })
		assert.eq(boxOf(body), { 1, 1, 38, 40 })
		assert.eq(boxOf(root), { 0, 0, 46, 62 })
	end)

	suite:case("gives hidden children no space and zeroes their subtree", function(assert)
		const deep = label({
			direction = "rtl",
			width = 18,
			margin = 1,
			padding = 2,
			border = 1,
			overflow = "scroll",
			scrollbarWidth = 2,
		}, "HH")
		const hidden = Node.new({ flexDirection = "column", margin = 4, padding = 4 }, { deep })
		const after = label({}, "HH")
		const root = Node.new({ flexDirection = "column" }, { hidden, after })
		Flow.computeLayout(root)
		for name in stored(deep) do
			-- Only a container has the margin areas of items.
			const owner = if string.match(name, "^_marginArea") then stored(hidden) else stored(deep)
			assert.that(owner[name] ~= vector.zero or name == "_marginAreaStart", name)
		end
		-- Stretched to the root, which is as wide as `hidden`.
		assert.eq(boxOf(after), { 0, 36, 36, 10 })
		hidden:setStyle({ margin = 4, padding = 4, display = "none" })
		Flow.computeLayout(root)
		assert.eq(boxOf(after), { 0, 0, 20, 10 })
		for _, node in { hidden, deep } do
			assert.eq(boxOf(node), { 0, 0, 0, 0 })
			for name, value in stored(node) do
				assert.that(value == vector.zero, name)
			end
			assert.that(not node:isDirty())
		end
	end)

	suite:case("stores nothing while measuring", function(assert)
		const hidden = Node.new({ width = 5, padding = 1 })
		const child = label({ padding = 1, border = 1, margin = 1 }, "HH HH")
		const root = Node.new({ flexDirection = "column", padding = 1 }, { hidden, child })
		Flow.computeLayout(root)
		hidden:setStyle({ display = "none" })
		child:setStyle({ padding = 9, border = 9, margin = 9 })
		const nodes = { root, hidden, child }
		const before = { stored(root), stored(hidden), stored(child) }
		for _, request in { "measureWidth" :: "measureWidth", "measureHeight", "measureBoth" } do
			compute(root, request, false, nil, nil, true, nil, nil, 30, math.huge)
			for index, node in nodes do
				assert.eq(stored(node), before[index], request)
				assert.that(node:isDirty())
			end
		end
	end)

	suite:case("leaves position and margin to the parent", function(assert)
		const node = label({ padding = 1, border = 2, margin = 3, position = "relative", left = 4 }, "HH")
		const size = Dispatch.compute(node, "layout", false, nil, nil, true, nil, nil, math.huge, math.huge)
		-- The result has the baseline of the text in `z`, below the padding and border.
		assert.that(node._size == vector.create(26, 16) and size == vector.create(26, 16, 11))
		assert.eq(node._baseline, 11)
		assert.that(node._paddingEnd == vector.create(1, 1) and node._borderStart == vector.create(2, 2))
		for _, value in { node._position, node._marginStart, node._marginEnd } do
			assert.that(value == vector.zero)
		end
	end)

	suite:case("keeps the previous layout when a measure function raises, then recovers", function(assert)
		local fails = false
		const function flaky(): (number, number)
			if fails then
				error("no font", 0)
			end
			return 10, 10
		end
		const first = label({}, "HH HH")
		const second = Node.new()
		second:setMeasure(flaky)
		const root = Node.new({ flexDirection = "column" }, { first, second })
		const nodes = { root, first, second }
		const function boxes(): { { number } }
			return { boxOf(root), boxOf(first), boxOf(second) }
		end

		Flow.computeLayout(root)
		const before = boxes()
		assert.eq(before, { { 0, 0, 40, 20 }, { 0, 0, 40, 10 }, { 0, 10, 40, 10 } })

		fails = true
		first:setStyle({ padding = 5 })
		second:markDirty()
		const succeeded, message = pcall(function()
			Flow.computeLayout(root, { width = 30 })
		end)
		assert.that(not succeeded)
		assert.eq(tostring(message), "no font")
		assert.eq(boxes(), before)
		for _, node in nodes do
			assert.that(node:isDirty())
		end

		fails = false
		Flow.computeLayout(root, { width = 30 })
		assert.eq(boxes(), { { 0, 0, 30, 40 }, { 0, 0, 30, 30 }, { 0, 30, 30, 10 } })
		for _, node in nodes do
			assert.that(not node:isDirty())
		end
	end)

	suite:case("dirties a clean root when its layout fails", function(assert)
		const node = label({}, "HH")
		local fails = false
		node:setMeasure(function()
			if fails then
				error("no font", 0)
			end
			return 10, 10
		end)
		Flow.computeLayout(node)
		fails = true
		assert.that(not node:isDirty())
		const succeeded = pcall(function()
			Flow.computeLayout(node, { width = 5 })
		end)
		assert.that(not succeeded)
		assert.that(node:isDirty())
	end)

	suite:case("does not wrap text again at the width it asked for", function(assert)
		for _, padding in { 0, 0.3, 1 / 3 } do
			for step = 1, 300 do
				const node = Node.new({ padding = padding })
				node:setMeasure(text("HH HHH H", 7 + step / 997))
				const inner = Node.new({ flexDirection = "column", padding = padding, margin = padding }, { node })
				const root = Node.new(
					{ flexDirection = "column", padding = padding },
					{ inner, Node.new({ width = 5 }) }
				)
				Flow.computeLayout(root, { rounding = false })
				const lines = node.layout.height - 2 * padding
				assert.that(math.abs(lines - 10) < 0.001, `padding {padding}, step {step}: {lines} high`)
			end
		end
	end)
end)

test.suite("Overlapping layouts", function(suite)
	const function calling(callback: () -> ()): Node
		const node = Node.new()
		node:setMeasure(function()
			callback()
			return 10, 10
		end)
		return node
	end

	--- A tree that runs `callback` each time its last node, which is not a child of the root, is measured.
	const function build(callback: () -> ()): (Node, Node, Node)
		const half = Node.new({ width = "50%" })
		const content = calling(callback)
		return Node.new({ flexDirection = "column", width = "100%" }, { half, Node.new({}, { content }) }),
			half,
			content
	end

	const function isOverlap(message: unknown): boolean
		return string.find(
			tostring(message),
			"dispatch%.test%.luau:%d+: The tree was laid out again while this measure function ran"
		) ~= nil
	end

	suite:case("stop the outer layout when a measure function lays out its own tree", function(assert)
		local nested = false
		local root: Node
		local half: Node
		root, half = build(function()
			if not nested then
				nested = true
				Flow.computeLayout(root, { width = 40 })
				assert.that(not root:isDirty())
			end
		end)
		const succeeded, message = pcall(function()
			Flow.computeLayout(root, { width = 200 })
		end)
		assert.that(not succeeded)
		assert.that(isOverlap(message), tostring(message))
		assert.eq({ root.layout.width, half.layout.width }, { 40, 20 })
		assert.that(root:isDirty())

		Flow.computeLayout(root, { width = 200 })
		assert.eq({ root.layout.width, half.layout.width }, { 200, 100 })
		assert.that(not root:isDirty())
	end)

	suite:case("leave the tree dirty when the measured node left it first", function(assert)
		local root: Node
		local _half: Node
		local content: Node
		root, _half, content = build(function()
			if const parent = content._parent then
				parent:removeChild(content)
				Flow.computeLayout(root, { width = 40 })
			end
		end)
		Flow.computeLayout(root, { width = 200 })
		assert.that(root:isDirty())
	end)

	suite:case("leave a tree dirty that the root joined meanwhile", function(assert)
		const outer = Node.new()
		local root: Node
		local _half: Node
		local content: Node
		root, _half, content = build(function()
			if const parent = content._parent then
				parent:removeChild(content)
				outer:insertChild(root)
				Flow.computeLayout(outer)
			end
		end)
		Flow.computeLayout(root)
		assert.that(root:isDirty() and outer:isDirty())
	end)

	suite:case("leave the tree dirty when nodes left it while their measure functions yielded", function(assert)
		-- The nodes leave during the same pause in which the newer layout starts, or during the one before.
		for _, leaveEarly in { true, false } do
			const half = Node.new({ width = "50%" })
			local pausedIn: Node? = nil
			const function pausing(): Node
				local node: Node
				node = calling(function()
					pausedIn = node
					coroutine.yield()
				end)
				return node
			end
			const first, second, last = pausing(), pausing(), pausing()
			const root = Node.new({ flexDirection = "column", width = "100%" }, { first, second, half, last })
			const function start(width: number): thread
				const thread = coroutine.create(function()
					Flow.computeLayout(root, { width = width })
				end)
				coroutine.resume(thread)
				return thread
			end

			const older = start(200)
			if leaveEarly then
				root:setChildren({ half, pausing() })
			end
			coroutine.resume(older)
			if not leaveEarly then
				root:setChildren({ half, pausing() })
			end
			const newer = start(40)
			-- The newer layout gets as far as laying out `half`. Flexbox measures every item before it lays out any.
			while half._size.x ~= 20 and coroutine.status(newer) == "suspended" do
				coroutine.resume(newer)
			end
			-- The older layout, still going through the old children, overwrites the size of `half` and waits in `last`.
			repeat
				coroutine.resume(older)
			until pausedIn == last and half._size.x == 100 or coroutine.status(older) == "dead"
			while coroutine.status(newer) == "suspended" do
				coroutine.resume(newer)
			end
			assert.eq({ coroutine.status(older), coroutine.status(newer) }, { "suspended", "dead" })
			assert.eq(half.layout.width, 100)
			assert.that(root:isDirty())
		end
	end)

	suite:case("stop the older layout when measure functions yield", function(assert)
		-- The newer layout finishes first, or is itself still waiting when the older one continues.
		for _, newerFinishesFirst in { true, false } do
			const root, half = build(coroutine.yield)
			const results: { [string]: { unknown } } = {}
			const function start(name: string, width: number): thread
				const thread = coroutine.create(function()
					results[name] = {
						pcall(function()
							Flow.computeLayout(root, { width = width })
						end),
					}
				end)
				coroutine.resume(thread)
				return thread
			end
			const function finish(thread: thread)
				while coroutine.status(thread) == "suspended" do
					coroutine.resume(thread)
				end
			end

			const older = start("older", 200)
			const newer = start("newer", 40)
			assert.that(coroutine.status(older) == "suspended" and coroutine.status(newer) == "suspended")
			if newerFinishesFirst then
				finish(newer)
			end
			finish(older)
			finish(newer)

			assert.that(isOverlap(results.older[2]), tostring(results.older[2]))
			assert.that(results.newer[1])
			assert.eq({ root.layout.width, half.layout.width }, { 40, 20 })
			assert.eq(root:isDirty(), newerFinishesFirst)
		end
	end)
end)
