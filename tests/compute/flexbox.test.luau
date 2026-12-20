const Contract = require("../../src/compute/contract")
const Flow = require("../../src")
const compute = require("../support/compute")
const test = require("@std/test")
const text = require("../support/text")

const Node = Flow.Node

type Node = Flow.Node
type Direction = index<Flow.StyleInput, "flexDirection">

const function label(style: Flow.StyleInput?, words: string): Node
	const node = Node.new(style)
	node:setMeasure(text(words))
	return node
end

const function boxOf(node: Node): { number }
	const layout = node.layout
	return { layout.x, layout.y, layout.width, layout.height }
end

--- A copy of a tree that shares no node with it.
const function copy(node: Node): Node
	const children: { Node } = {}
	for index, child in node._children do
		children[index] = copy(child)
	end
	const result = Node.new(nil, children)
	result._style = node._style
	result._measure = node._measure
	return result
end

--- The layout of every node in a tree, parents first.
const function boxesOf(root: Node): { { number } }
	const boxes: { { number } } = {}
	const function visit(node: Node)
		table.insert(boxes, boxOf(node))
		for _, child in node._children do
			visit(child)
		end
	end
	visit(root)
	return boxes
end

-- Each expected height is Chrome's.
test.suite("Flexbox percentages of heights", function(suite)
	--- The height of `probe` after a layout of `root`.
	const function heightIn(root: Node, probe: Node): number
		Flow.computeLayout(root)
		return probe.layout.height
	end

	suite:case("resolve against a column only if its height is definite", function(assert)
		local probe = Node.new({ width = 10, height = "50%" }, { Node.new({ height = 7 }) })
		assert.eq(heightIn(Node.new({ flexDirection = "column", width = 100 }, { probe }), probe), 7, "auto height")
		probe = Node.new({ height = "50%" })
		assert.eq(heightIn(Node.new({ flexDirection = "column", height = 100 }, { probe }), probe), 50)
	end)

	suite:case("resolve against a flexed item of a column with a definite height", function(assert)
		const probe = Node.new({ width = 5, height = "50%" })
		const root = Node.new(
			{ flexDirection = "column", width = 100, height = 100 },
			{ Node.new({ flexGrow = 1 }, { probe }), Node.new({ height = 20 }) }
		)
		assert.eq(heightIn(root, probe), 40)
	end)

	suite:case("resolve against an item of a column with a definite height or flex basis", function(assert)
		for _, style in { { height = 40 }, { flexBasis = 40 } } :: { Flow.StyleInput } do
			const probe = Node.new({ width = 5, height = "50%" })
			const root = Node.new({ flexDirection = "column", width = 100 }, { Node.new(style, { probe }) })
			assert.eq(heightIn(root, probe), 20)
		end
	end)

	suite:case("resolve against a stretched item, even in a row of a height from content", function(assert)
		local probe = Node.new({ width = 5, height = "50%" })
		local root = Node.new({ width = 100 }, { Node.new({ width = 10 }, { probe }), Node.new({ height = 50 }) })
		assert.eq(heightIn(root, probe), 25)
		probe = Node.new({ width = 5, height = "50%" })
		root = Node.new({ width = 100, height = 100 }, { Node.new({ width = 10 }, { probe }) })
		assert.eq(heightIn(root, probe), 50)
	end)

	suite:case("not resolve against an item that is not stretched in a row of a height from content", function(assert)
		const probe = Node.new({ width = 5, height = "50%" })
		const root = Node.new(
			{ width = 100 },
			{ Node.new({ width = 10, alignSelf = "flex-start" }, { probe }), Node.new({ height = 50 }) }
		)
		assert.eq(heightIn(root, probe), 0)
	end)

	suite:case("tell a known height that is definite from one that came from content", function(assert)
		-- The cache must not give the answer for one to the other.
		for _, order in { { true, false }, { false, true } } do
			const node = Node.new({ flexDirection = "column" }, { Node.new({ width = 5, height = "50%" }) })
			const heights: { [boolean]: number } = {}
			for _, isDefinite in order do
				compute(node, "layout", false, 20, 100, isDefinite, nil, nil, 20, 100)
				heights[isDefinite] = node._children[1]._size.y
			end
			assert.eq({ heights[true], heights[false] }, { 50, 0 })
		end
	end)
end)

test.suite("Flexbox children", function(suite)
	suite:case("give hidden children no space and no gap, in both directions", function(assert)
		for _, direction in { "row", "column" } :: { Direction } do
			const hidden = label({ display = "none", margin = 5 }, "HH")
			const before, after = Node.new({ width = 10, height = 10 }), Node.new({ width = 10, height = 10 })
			const root = Node.new({ flexDirection = direction, gap = 3 }, { before, hidden, after })
			Flow.computeLayout(root)
			const offset = if direction == "row" then after.layout.x else after.layout.y
			assert.eq(offset, 13, direction)
			assert.eq(boxOf(hidden), { 0, 0, 0, 0 })
			assert.that(not hidden:isDirty())
		end
	end)

	suite:case("leave out-of-flow children out of the line", function(assert)
		const absolute = Node.new({ position = "absolute", width = 30, height = 30, marginLeft = 2, marginTop = 1 })
		const item = Node.new({ width = 10, height = 10 })
		const root = Node.new({ padding = 4, border = 1, width = 50 }, { absolute, item })
		Flow.computeLayout(root)
		assert.eq(boxOf(item), { 5, 5, 10, 10 })
		-- At the start of the content box, with its own size, as in Chrome.
		assert.eq(boxOf(absolute), { 7, 6, 30, 30 })
		assert.eq(boxOf(root), { 0, 0, 50, 20 })
	end)

	suite:case("measure without writing to any node", function(assert)
		for _, direction in { "row", "column", "row-reverse", "column-reverse" } :: { Direction } do
			const child = label({ margin = 1, flexGrow = 1 }, "HH HH")
			const other = label({ padding = 2, alignSelf = "center" }, "HHH")
			const root = Node.new({ flexDirection = direction, padding = 1 }, { child, other })
			Flow.computeLayout(root, { width = 100 })
			const function fields(): { vector }
				const result: { vector } = {}
				for _, node in { root, child, other } do
					for _, value in { node._size, node._position, node._marginStart, node._marginEnd, node._paddingEnd } do
						table.insert(result, value)
					end
				end
				return result
			end
			const before = fields()
			for _, request in { "measureWidth" :: Contract.Request, "measureHeight", "measureBoth" } do
				compute(root, request, false, nil, nil, true, nil, nil, 30, math.huge)
				assert.eq(fields(), before, `{direction}, {request}`)
			end
		end
	end)
end)

test.suite("Flexbox items in pools", function(suite)
	--- A row whose first item measures itself with `measure`. The others have other sizes.
	const function row(measure: Flow.MeasureFunction, count: number): Node
		const first = Node.new({ flexGrow = 1 })
		first:setMeasure(measure)
		const children = { first }
		for index = 2, count do
			table.insert(
				children,
				Node.new({ width = 3 * index, height = index, flexShrink = index, margin = index % 3 })
			)
		end
		return Node.new({ width = 80, alignItems = "center" }, children)
	end

	suite:case("keep apart the items of layouts that overlap", function(assert)
		local waits = true
		const function pausing(): (number, number)
			if waits then
				coroutine.yield()
			end
			return 20, 10
		end
		const older = row(pausing, 3)
		const thread = coroutine.create(function()
			Flow.computeLayout(older)
		end)
		assert.that(coroutine.resume(thread))
		assert.eq(coroutine.status(thread), "suspended")
		-- Other containers take items from the pool and give them back while the older layout waits.
		const newer = row(text("HH HH"), 12)
		Flow.computeLayout(newer)
		Flow.computeLayout(row(text("H"), 2))
		waits = false
		while coroutine.status(thread) == "suspended" do
			assert.that(coroutine.resume(thread))
		end
		const expected = copy(older)
		Flow.computeLayout(expected)
		assert.eq(boxesOf(older), boxesOf(expected))
		const fresh = copy(newer)
		Flow.computeLayout(fresh)
		assert.eq(boxesOf(newer), boxesOf(fresh))
	end)

	suite:case("work on after a layout that raised in the middle", function(assert)
		local fails = true
		const function flaky(): (number, number)
			if fails then
				error("no font", 0)
			end
			return 20, 10
		end
		const root = row(flaky, 6)
		const succeeded, message = pcall(function()
			Flow.computeLayout(root)
		end)
		assert.eq({ succeeded, message }, { false, "no font" } :: { unknown })
		fails = false
		for _, count in { 2, 6, 9 } do
			const tree = row(flaky, count)
			Flow.computeLayout(tree)
			const expected = copy(tree)
			Flow.computeLayout(expected)
			assert.eq(boxesOf(tree), boxesOf(expected))
		end
	end)

	suite:case("keep no node alive", function(assert)
		const weak: { [Node]: boolean } = setmetatable({}, { __mode = "k" })
		do
			const tree = row(text("HH"), 5)
			Flow.computeLayout(tree)
			for _, child in tree._children do
				weak[child] = true
			end
		end
		-- Lute cannot collect garbage on request, but making enough of it gets a collection going.
		for _ = 1, 1000 do
			if next(weak) == nil then
				break
			end
			for _ = 1, 10000 do
				const _ = { 1, 2, 3, 4 }
			end
		end
		assert.eq(next(weak), nil)
	end)

	suite:case("use no value of the items of an earlier layout", function(assert)
		-- A container with many items fills the pool, and one with fewer must not see what is left there.
		Flow.computeLayout(row(text("HH HH HH"), 20))
		const small = row(text("HH"), 2)
		Flow.computeLayout(small)
		const expected = copy(small)
		Flow.computeLayout(expected)
		assert.eq(boxesOf(small), boxesOf(expected))
		-- 50 pixels left over go to the first item. The second is centred on a line of 10.
		assert.eq(boxOf(small._children[2]), { 72, 4, 6, 2 })
	end)
end)
