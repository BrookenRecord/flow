const Contract = require("../../src/compute/contract")
const Flexbox = require("../../src/compute/flexbox")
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
		for _, case in
			{
				{ "row", "nowrap" },
				{ "column", "nowrap" },
				{ "row-reverse", "wrap" },
				{ "column-reverse", "wrap-reverse" },
				{ "row", "wrap-reverse" },
			} :: { { string } }
		do
			const direction, wrap = case[1] :: Direction, case[2] :: index<Flow.StyleInput, "flexWrap">
			const child = label({ margin = 1, flexGrow = 1 }, "HH HH")
			const other = label({ padding = 2, alignSelf = "center" }, "HHH")
			const last = label({ alignSelf = "flex-start" }, "HH")
			-- A container that wraps gets several lines from the room for 30 pixels, or a height of 30.
			const root = Node.new(
				{ flexDirection = direction, flexWrap = wrap, padding = 1, maxHeight = 30, alignContent = "center" },
				{ child, other, last }
			)
			Flow.computeLayout(root, { width = 100 })
			const function fields(): { vector }
				const result: { vector } = {}
				for _, node in { root, child, other, last } do
					for _, value in { node._size, node._position, node._marginStart, node._marginEnd, node._paddingEnd } do
						table.insert(result, value)
					end
				end
				return result
			end
			const before = fields()
			for _, request in { "measureWidth" :: Contract.Request, "measureHeight", "measureBoth" } do
				compute(root, request, false, nil, nil, true, nil, nil, 30, math.huge)
				assert.eq(fields(), before, `{direction}, {wrap}, {request}`)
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

	--- A row that wraps onto several lines, whose first item measures itself with `measure`.
	const function lines(measure: Flow.MeasureFunction, count: number): Node
		const root = row(measure, count)
		root:setStyle({ width = 80, alignItems = "center", flexWrap = "wrap", alignContent = "space-between" })
		return root
	end

	suite:case("keep apart the lines of layouts that overlap", function(assert)
		-- The older layout pauses each time it measures its first item, also once its lines are collected, and other
		-- layouts with lines of their own run in between.
		local calls, waits = 0, true
		const function pausing(): (number, number)
			if waits then
				calls += 1
				coroutine.yield()
			end
			return 20, 10
		end
		const older = lines(pausing, 12)
		const thread = coroutine.create(function()
			Flow.computeLayout(older, { height = 100 })
		end)
		const others: { Node } = {}
		assert.that(coroutine.resume(thread))
		while coroutine.status(thread) == "suspended" do
			if #others < 6 then
				const other = lines(text("HH HH"), 3 + #others * 4)
				Flow.computeLayout(other)
				table.insert(others, other)
			end
			assert.that(coroutine.resume(thread))
		end
		assert.that(calls > 2)
		waits = false
		const expected = copy(older)
		Flow.computeLayout(expected, { height = 100 })
		assert.eq(boxesOf(older), boxesOf(expected))
		for _, other in others do
			const fresh = copy(other)
			Flow.computeLayout(fresh)
			assert.eq(boxesOf(other), boxesOf(fresh))
		end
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

	suite:case("work on after a layout with several lines that raised in the middle", function(assert)
		-- The item raises once the container has its lines, when it is measured for its height.
		const function flaky(knownWidth: number?): (number, number)
			if knownWidth then
				error("no font", 0)
			end
			return 20, 10
		end
		const succeeded = pcall(function()
			Flow.computeLayout(lines(flaky, 12))
		end)
		assert.that(not succeeded)
		for _, count in { 2, 7, 12, 15 } do
			const tree = lines(text("HH"), count)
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

	type Items = index<typeof(Flexbox.pool), number>

	--- Whether the pool holds `items`.
	const function pools(items: Items?): boolean
		for _, pooled in Flexbox.pool do
			if pooled == items then
				return true
			end
		end
		return false
	end

	--- The set in the pool that has held the most items.
	const function largest(): Items?
		local result: Items?, most = nil, -1
		for _, items in Flexbox.pool do
			if items.capacity > most then
				result, most = items, items.capacity
			end
		end
		return result
	end

	suite:case("drop the large sets of a tree after other trees are laid out a few times", function(assert)
		Flow.computeLayout(row(text("HH"), 200))
		const large = largest()
		assert.that(large ~= nil and large.capacity == 200)
		for _ = 1, 10 do
			Flow.computeLayout(row(text("HH"), 2))
		end
		assert.that(not pools(large))
	end)

	suite:case("drop the sets of a deep tree after other trees are laid out a few times", function(assert)
		local chain = Node.new({ width = 1, height = 1 })
		for _ = 1, 20 do
			chain = Node.new({ flexDirection = "column" }, { chain })
		end
		Flow.computeLayout(chain)
		assert.that(#Flexbox.pool >= 20)
		for _ = 1, 10 do
			Flow.computeLayout(row(text("HH"), 2))
		end
		assert.that(#Flexbox.pool <= 2)
	end)

	suite:case("keep the sets of a large tree that is laid out again", function(assert)
		const tree = row(text("HH"), 200)
		Flow.computeLayout(tree)
		const large = largest()
		assert.that(large ~= nil and large.capacity == 200)
		for _ = 1, 20 do
			tree._children[1]:markDirty()
			Flow.computeLayout(tree)
			Flow.computeLayout(row(text("HH"), 2))
			assert.eq(largest(), large)
		end
	end)
end)

--- A tree from nested tables: `style`, `words` for a measure function, and `children`.
type Spec = { style: Flow.StyleInput?, words: string?, children: { Spec }? }

const function build(spec: Spec): Node
	const children: { Node } = {}
	for index, child in spec.children or {} do
		children[index] = build(child)
	end
	const node = Node.new(spec.style, children)
	if const words = spec.words then
		node:setMeasure(text(words))
	end
	return node
end

--- The boxes of a tree built from `spec`, parents first, without rounding.
const function layOut(spec: Spec): { { number } }
	const root = build(spec)
	Flow.computeLayout(root, { rounding = false })
	return boxesOf(root)
end

-- Each expected layout is Chrome's. Where Chrome departs from the specification, the case says so.
test.suite("Flexbox details", function(suite)
	suite:case(
		"limit what an item adds to an automatic width by its base size first, then by its maximum",
		function(assert)
			const item: Spec = { style = { flexShrink = 0, flexBasis = 50, maxWidth = 20, height = 10 } }
			assert.eq(
				layOut({ style = { width = 150 }, children = { { style = { flexShrink = 0 }, children = { item } } } }),
				{ { 0, 0, 150, 10 }, { 0, 0, 20, 10 }, { 0, 0, 20, 10 } }
			)
		end
	)

	suite:case("let an item that cannot grow add no more than its base size to an automatic width", function(assert)
		const item: Spec = { style = { flexGrow = 0, flexBasis = 10, minWidth = 0 }, words = "HHH" }
		assert.eq(
			layOut({ style = { width = 150 }, children = { { style = { flexShrink = 0 }, children = { item } } } }),
			{ { 0, 0, 150, 10 }, { 0, 0, 10, 10 }, { 0, 0, 10, 10 } }
		)
	end)

	suite:case("fit an automatic width into the room, but not below the min-content width", function(assert)
		const function row(first: string, second: string): Spec
			return {
				style = { flexDirection = "column", width = 100, alignItems = "flex-start" },
				children = { { children = { { words = first }, { words = second } } } },
			}
		end
		-- 120 wide at most and 60 at least.
		assert.eq(layOut(row("HH HH HH", "HHHH"))[2], { 0, 0, 100, 10 })
		-- 120 wide at least.
		assert.eq(layOut(row("HHHHHH", "HHHHHH"))[2], { 0, 0, 120, 10 })
		-- 100 wide at most and 60 at least, in a column 70 wide.
		const centered: Spec = {
			style = { flexDirection = "column", width = 70 },
			children = { { style = { alignSelf = "safe center" }, children = { { words = "HHH HHHHHH" } } } },
		}
		assert.eq(layOut(centered)[2], { 0, 0, 70, 20 })
	end)

	suite:case("never make cross-axis auto margins negative", function(assert)
		-- The specification makes the margin on the other side negative instead. Chrome does not.
		assert.eq(
			layOut({
				style = { width = 40, height = 20 },
				children = {
					{ style = { width = 10, height = 30, marginTop = "auto" } },
					{ style = { width = 10, height = 30, marginTop = "auto", marginBottom = "auto" } },
				},
			}),
			{ { 0, 0, 40, 20 }, { 0, 0, 10, 30 }, { 10, 0, 10, 30 } }
		)
	end)

	suite:case("give main-axis auto margins no negative free space", function(assert)
		assert.eq(
			layOut({
				style = { width = 50, height = 10 },
				children = { { style = { width = 80, height = 10, flexShrink = 0, marginLeft = "auto" } } },
			})[2],
			{ 0, 0, 80, 10 }
		)
	end)

	suite:case("let space-between overflow at the end when there is no space to distribute", function(assert)
		-- The specification falls back to `safe flex-start`, which would keep the item at the start.
		assert.eq(
			layOut({
				style = { flexDirection = "row-reverse", justifyContent = "space-between", width = 50, height = 10 },
				children = { { style = { width = 80, height = 10, flexShrink = 0 } } },
			})[2],
			{ -30, 0, 80, 10 }
		)
	end)

	suite:case("treat a percentage minimum of an unknown size as 0", function(assert)
		assert.eq(
			layOut({
				style = { width = 100, alignItems = "flex-start" },
				children = {
					{
						style = { flexDirection = "column" },
						children = { { style = { flexBasis = 0, minHeight = "50%" }, words = "HH" } },
					},
				},
			}),
			{ { 0, 0, 100, 0 }, { 0, 0, 20, 0 }, { 0, 0, 20, 0 } }
		)
	end)

	suite:case("use the width for a percentage flex basis of a row of unknown width", function(assert)
		-- The specification uses the content instead, which is 0 here.
		const item: Spec = { style = { width = 30, flexBasis = "50%", height = 10 } }
		assert.eq(
			layOut({ style = { width = 150 }, children = { { style = { flexShrink = 0 }, children = { item } } } }),
			{ { 0, 0, 150, 10 }, { 0, 0, 30, 10 }, { 0, 0, 15, 10 } }
		)
	end)

	suite:case("not count a height that a minimum and an equal maximum decide as definite", function(assert)
		assert.eq(
			layOut({
				style = { width = 100, alignItems = "flex-start" },
				children = {
					{
						style = { flexDirection = "column", minHeight = 50, maxHeight = 50, width = 20 },
						children = { { style = { width = 10, height = "50%" }, words = "H" } },
					},
				},
			}),
			{ { 0, 0, 100, 50 }, { 0, 0, 20, 50 }, { 0, 0, 10, 10 } }
		)
	end)

	suite:case("resolve percentage gaps of a column only against a definite height", function(assert)
		const box: Spec = { style = { width = 10, height = 10 } }
		assert.eq(
			layOut({
				style = { width = 100, height = 100, alignItems = "flex-start" },
				children = { { style = { flexDirection = "column", rowGap = "50%" }, children = { box, box } } },
			}),
			{ { 0, 0, 100, 100 }, { 0, 0, 10, 20 }, { 0, 0, 10, 10 }, { 0, 10, 10, 10 } }
		)
		-- Laid out with the height it got from its content, which is known but not definite.
		assert.eq(
			layOut({
				style = { width = 100, flexDirection = "column", alignItems = "flex-start" },
				children = { { style = { flexDirection = "column", rowGap = "50%" }, children = { box, box } } },
			}),
			{ { 0, 0, 100, 20 }, { 0, 0, 10, 20 }, { 0, 0, 10, 10 }, { 0, 10, 10, 10 } }
		)
	end)

	suite:case("resolve no percentages against a height that only a minimum and an equal maximum give", function(assert)
		assert.eq(
			layOut({
				style = { width = 100, minHeight = 50, maxHeight = 50, alignItems = "flex-start" },
				children = { { style = { width = 10, height = "50%" }, words = "H" } },
			}),
			{ { 0, 0, 100, 50 }, { 0, 0, 10, 10 } }
		)
	end)
end)

test.suite("Flexbox aspect ratios", function(suite)
	suite:case("give an item with a ratio at least the width its padding and border make", function(assert)
		assert.eq(
			layOut({
				style = { width = 150 },
				children = { { style = { height = 0, borderBottom = 3, aspectRatio = 2 } } },
			}),
			{ { 0, 0, 150, 3 }, { 0, 0, 6, 3 } }
		)
		assert.eq(
			layOut({ style = { width = 150 }, children = { { style = { paddingBottom = 5, aspectRatio = 2 } } } }),
			{ { 0, 0, 150, 5 }, { 0, 0, 10, 5 } }
		)
	end)

	suite:case("let the minimum of a stretched item grow a container whose height comes from a ratio", function(assert)
		assert.eq(
			layOut({ style = { width = 130, aspectRatio = 2 }, children = { { style = { minHeight = 80 } } } }),
			{ { 0, 0, 130, 80 }, { 0, 0, 0, 80 } }
		)
		assert.eq(
			layOut({ style = { width = 130, aspectRatio = 2 }, children = { { style = { paddingTop = 80 } } } }),
			{ { 0, 0, 130, 80 }, { 0, 0, 0, 80 } }
		)
	end)

	suite:case("cap a minimum that passes through a ratio by the maximum of its axis", function(assert)
		assert.eq(
			layOut({
				style = { width = 150 },
				children = { { style = { minHeight = 70, maxWidth = 40, aspectRatio = 2 } } },
			}),
			{ { 0, 0, 150, 70 }, { 0, 0, 40, 70 } }
		)
	end)

	suite:case("let a minimum that passes through a ratio widen the container", function(assert)
		const item: Spec = { style = { minHeight = 20, aspectRatio = 3 } }
		assert.eq(
			layOut({ style = { width = 180 }, children = { { children = { item } } } }),
			{ { 0, 0, 180, 20 }, { 0, 0, 60, 20 }, { 0, 0, 60, 20 } }
		)
	end)

	suite:case("let content grow a height from a ratio only when the height is auto", function(assert)
		const item: Spec = { style = { width = 10, height = "50%", aspectRatio = 2 }, words = "HHHHHH HHHHHH" }
		assert.eq(layOut({ style = { width = 110 }, children = { item } }), { { 0, 0, 110, 5 }, { 0, 0, 10, 5 } })
	end)

	suite:case("let content widen an item of a column whose width is a percentage that acts as auto", function(assert)
		const item: Spec = {
			style = { height = 10, aspectRatio = 2, width = "50%", alignSelf = "flex-start" },
			words = "HHHH",
		}
		const column: Spec = { style = { flexDirection = "column" }, children = { item } }
		assert.eq(
			layOut({
				style = { width = 150 },
				children = { { style = { alignItems = "flex-start" }, children = { column } } },
			}),
			{ { 0, 0, 150, 10 }, { 0, 0, 40, 10 }, { 0, 0, 40, 10 }, { 0, 0, 20, 10 } }
		)
	end)

	suite:case("measure the width of a column from the heights of its items before they grow", function(assert)
		const item: Spec = { style = { aspectRatio = 1, flexGrow = 1 } }
		const column: Spec = { style = { height = 220, flexDirection = "column" }, children = { item } }
		assert.eq(
			layOut({ style = { width = 300 }, children = { { children = { column } } } }),
			{ { 0, 0, 300, 220 }, { 0, 0, 0, 220 }, { 0, 0, 0, 220 }, { 0, 0, 0, 220 } }
		)
	end)
end)

type AlignContent = index<Flow.StyleInput, "alignContent">
type Length = number | string

--- Items of the same size.
const function boxes(count: number, style: Flow.StyleInput): { Spec }
	const result: { Spec } = {}
	for index = 1, count do
		result[index] = { style = style }
	end
	return result
end

-- Each expected layout is Chrome's. Where Chrome departs from the specification, the case says so.
test.suite("Flexbox lines", function(suite)
	suite:case("never wrap the items of a container at its own max-content width", function(assert)
		-- These widths add up to a little more than the 32-bit number that the width of the row comes back as.
		const items: { Spec } = {}
		for _, width in { 10.1, 20.3, 33.7 } do
			table.insert(items, { style = { width = width, height = 10 } })
		end
		const result = layOut({
			style = { flexDirection = "column", alignItems = "flex-start" },
			children = { { style = { flexWrap = "wrap" }, children = items } },
		})
		assert.eq({ result[3][2], result[4][2], result[5][2] }, { 0, 0, 0 })
		assert.eq(result[2][4], 10)
	end)

	suite:case("start lines at the cross-end with wrap-reverse, in both directions", function(assert)
		const item: Flow.StyleInput = { width = 40, height = 10 }
		assert.eq(
			layOut({
				style = {
					width = 100,
					height = 50,
					flexWrap = "wrap-reverse",
					direction = "rtl",
					alignContent = "flex-start",
				},
				children = boxes(3, item),
			}),
			{ { 0, 0, 100, 50 }, { 60, 40, 40, 10 }, { 20, 40, 40, 10 }, { 60, 30, 40, 10 } }
		)
		-- In a right-to-left column, the cross-start is on the right, so the first line is on the left.
		const function column(alignItems: index<Flow.StyleInput, "alignItems">, alignContent: AlignContent?): Spec
			return {
				style = {
					flexDirection = "column",
					width = 100,
					height = 50,
					flexWrap = "wrap-reverse",
					direction = "rtl",
					alignItems = alignItems,
					alignContent = alignContent,
				},
				children = boxes(3, { width = 10, height = 20 }),
			}
		end
		assert.eq(layOut(column(nil)), { { 0, 0, 100, 50 }, { 0, 0, 10, 20 }, { 0, 20, 10, 20 }, { 50, 0, 10, 20 } })
		-- `flex-start` is the cross-end of a line too.
		assert.eq(
			layOut(column("flex-start")),
			{ { 0, 0, 100, 50 }, { 0, 0, 10, 20 }, { 0, 20, 10, 20 }, { 50, 0, 10, 20 } }
		)
		assert.eq(
			layOut(column("flex-start", "flex-start")),
			{ { 0, 0, 100, 50 }, { 0, 0, 10, 20 }, { 0, 20, 10, 20 }, { 10, 0, 10, 20 } }
		)
	end)

	suite:case("fall back from alignments that overflow the container", function(assert)
		-- Two lines 20 high in a container 30 high. The tops of both, for each value of `alignContent`, without and
		-- with wrap-reverse.
		const expected: { { value: AlignContent, tops: { number } } } = {
			{ value = "safe end", tops = { 0, 20, 20, 0 } },
			{ value = "end", tops = { -10, 10, 10, -10 } },
			{ value = "flex-end", tops = { -10, 10, 20, 0 } },
			{ value = "center", tops = { -5, 15, 15, -5 } },
			{ value = "safe center", tops = { 0, 20, 20, 0 } },
			-- The specification falls back to `safe flex-start`, which would keep the lines at the start.
			{ value = "space-between", tops = { 0, 20, 10, -10 } },
			{ value = "space-around", tops = { 0, 20, 20, 0 } },
			{ value = "space-evenly", tops = { 0, 20, 20, 0 } },
		}
		for _, case in expected do
			const value, tops = case.value, case.tops
			const actual: { number } = {}
			for _, wrap in { "wrap", "wrap-reverse" } :: { index<Flow.StyleInput, "flexWrap"> } do
				const layout = layOut({
					style = { width = 50, height = 30, flexWrap = wrap, alignContent = value },
					children = boxes(2, { width = 40, height = 20 }),
				})
				table.insert(actual, layout[2][2])
				table.insert(actual, layout[3][2])
			end
			assert.eq(actual, tops, value)
		end
	end)

	suite:case("fall back from distributing space when there is one line", function(assert)
		-- The top of a line with no height in a container 30 high, without and with wrap-reverse.
		const expected: { { value: AlignContent, tops: { number } } } = {
			{ value = "space-between", tops = { 0, 30 } },
			{ value = "space-around", tops = { 15, 15 } },
			{ value = "space-evenly", tops = { 15, 15 } },
			{ value = "flex-start", tops = { 0, 30 } },
		}
		for _, case in expected do
			const value, tops = case.value, case.tops
			const actual: { number } = {}
			for _, wrap in { "wrap", "wrap-reverse" } :: { index<Flow.StyleInput, "flexWrap"> } do
				const layout = layOut({
					style = { width = 50, height = 30, flexWrap = wrap, alignContent = value },
					children = boxes(1, { width = 40 }),
				})
				table.insert(actual, layout[2][2])
			end
			assert.eq(actual, tops, value)
		end
		-- `stretch` makes the one line fill the container, whose items stretch with it.
		for _, value in { "stretch", "normal" } :: { AlignContent } do
			assert.eq(
				layOut({
					style = { width = 50, height = 30, flexWrap = "wrap-reverse", alignContent = value },
					children = boxes(1, { width = 40 }),
				})[2],
				{ 0, 0, 40, 30 }
			)
		end
	end)

	suite:case("put gaps between lines", function(assert)
		assert.eq(
			layOut({
				style = { width = 50, flexWrap = "wrap", rowGap = 5, columnGap = 3 },
				children = boxes(3, { width = 20, height = 10 }),
			}),
			{ { 0, 0, 50, 25 }, { 0, 0, 20, 10 }, { 23, 0, 20, 10 }, { 0, 15, 20, 10 } }
		)
		assert.eq(
			layOut({
				style = { flexDirection = "column", height = 25, flexWrap = "wrap", rowGap = 2, columnGap = 4 },
				children = boxes(3, { width = 10, height = 10 }),
			}),
			{ { 0, 0, 24, 25 }, { 0, 0, 10, 10 }, { 0, 12, 10, 10 }, { 14, 0, 10, 10 } }
		)
		-- A percentage resolves against a definite height only.
		assert.eq(
			layOut({
				style = { width = 50, height = 100, flexWrap = "wrap", rowGap = "10%", alignContent = "flex-start" },
				children = boxes(3, { width = 20, height = 10 }),
			})[4],
			{ 0, 20, 20, 10 }
		)
		assert.eq(
			layOut({
				style = { width = 50, flexWrap = "wrap", rowGap = "10%" },
				children = boxes(3, { width = 20, height = 10 }),
			})[4],
			{ 0, 10, 20, 10 }
		)
	end)

	suite:case("make a column as tall as its longest line where its maximum height makes it wrap", function(assert)
		-- The specification keeps the maximum height.
		assert.eq(
			layOut({
				children = {
					{
						style = { flexDirection = "column", flexWrap = "wrap", maxHeight = 100 },
						children = boxes(3, { width = 10, height = 40 }),
					},
				},
			}),
			{ { 0, 0, 20, 80 }, { 0, 0, 20, 80 }, { 0, 0, 10, 40 }, { 0, 40, 10, 40 }, { 10, 0, 10, 40 } }
		)
	end)

	suite:case("wrap the lines of a column that is measured at the height in its style", function(assert)
		assert.eq(
			layOut({
				style = { flexDirection = "column", alignItems = "flex-start" },
				children = {
					{
						style = { flexDirection = "column", flexWrap = "wrap", height = 50 },
						children = boxes(3, { width = 10, height = 20 }),
					},
				},
			})[2],
			{ 0, 0, 20, 50 }
		)
	end)

	suite:case("wrap a column whose height came from its content at its maximum height", function(assert)
		assert.eq(
			layOut({
				style = { alignItems = "flex-start" },
				children = {
					{
						style = { flexDirection = "column", flexWrap = "wrap", maxHeight = 90 },
						children = {
							{ style = { width = 10, height = 50 } },
							{ style = { width = 10, minHeight = 42 } },
						},
					},
				},
			}),
			{ { 0, 0, 20, 50 }, { 0, 0, 20, 50 }, { 0, 0, 10, 50 }, { 10, 0, 10, 42 } }
		)
	end)

	suite:case("give a wrapping column its fit-content width", function(assert)
		const inner: Spec = {
			style = { flexDirection = "column", flexWrap = "wrap", height = 59 },
			children = { { style = { flexBasis = 38, width = 52 } }, { style = { height = 33, width = 49 } } },
		}
		assert.eq(
			layOut({ style = { flexDirection = "column", flexWrap = "wrap", width = 53 }, children = { inner } }),
			{ { 0, 0, 53, 59 }, { 0, 0, 53, 59 }, { 0, 0, 52, 38 }, { 52, 0, 49, 33 } }
		)
	end)

	suite:case("fit an item of a wrapping column into its line", function(assert)
		-- The specification keeps the width that the item had in the room of the container, 50.
		assert.eq(
			layOut({
				style = { flexDirection = "column", flexWrap = "wrap", width = 50, alignItems = "flex-start" },
				children = {
					{ style = { flexWrap = "wrap" }, children = boxes(2, { width = 30, height = 10 }) },
					{ style = { width = 80, height = 10 } },
				},
			}),
			{
				{ 0, 0, 50, 30 },
				{ 0, 0, 60, 20 },
				{ 0, 0, 30, 10 },
				{ 30, 0, 30, 10 },
				{ 0, 20, 80, 10 },
			}
		)
	end)

	suite:case("make a wrapping row at least as wide as an item before its flex factors cap it", function(assert)
		-- The specification lets the flex basis cap what each item adds.
		assert.eq(
			layOut({
				children = {
					{
						children = {
							{
								style = { flexWrap = "wrap" },
								children = boxes(1, { flexBasis = 39, flexShrink = 0, width = 45 }),
							},
						},
					},
				},
			})[3],
			{ 0, 0, 45, 0 }
		)
		assert.eq(
			layOut({
				children = {
					{
						style = { width = 30 },
						children = {
							{ style = { flexWrap = "wrap" }, children = boxes(1, { flexBasis = 4, width = 50 }) },
						},
					},
				},
			})[3],
			{ 0, 0, 50, 0 }
		)
	end)

	suite:case("make a wrapping row at least as wide as the min-content contribution of each item", function(assert)
		-- The text is 90 wide on one line and 10 on five. What each item asks for is its min-content size, within its
		-- limits, not its max-content size.
		const function row(item: Flow.StyleInput, words: string): { number }
			return layOut({
				style = { width = 333, alignItems = "flex-start" },
				children = {
					{ style = { flexWrap = "wrap", minWidth = 0 }, children = { { style = item, words = words } } },
				},
			})[2]
		end
		assert.eq(row({ flexBasis = 33 }, "H H H H H"), { 0, 0, 33, 20 })
		assert.eq(row({ flexBasis = 33, flexShrink = 0 }, "H H H H H"), { 0, 0, 33, 20 })
		assert.eq(row({ flexBasis = 33, minWidth = 40 }, "H H H H H"), { 0, 0, 40, 20 })
		-- The item adds nothing to the sum of the line, but the row still has room for its longest word, also without
		-- the minimum width that it would have from that.
		assert.eq(row({ flexBasis = 0, minWidth = 0 }, "HHH"), { 0, 0, 30, 10 })
	end)

	suite:case("break the lines of an item at percentages of the height of its container", function(assert)
		const function column(height: Length?, maxHeight: Length?): Spec
			return {
				style = { flexDirection = "column", flexWrap = "wrap", height = height, maxHeight = maxHeight },
				children = boxes(3, { width = 10, height = 20 }),
			}
		end
		const lines = { { 0, 0, 10, 20 }, { 0, 20, 10, 20 }, { 10, 0, 10, 20 } }
		const function inColumn(item: Spec): { { number } }
			return layOut({
				style = { width = 200, height = 100, flexDirection = "column", alignItems = "flex-start" },
				children = { item },
			})
		end
		assert.eq(inColumn(column("50%")), { { 0, 0, 200, 100 }, { 0, 0, 20, 50 }, table.unpack(lines) })
		assert.eq(
			layOut({
				style = { width = 200, height = 100, alignItems = "flex-start" },
				children = { column(nil, "50%") },
			}),
			{ { 0, 0, 200, 100 }, { 0, 0, 20, 40 }, table.unpack(lines) }
		)
		-- Chrome measures the height of an item in a column without the percentages in its style, so it is not as short
		-- as its longest line here, as it would be with `maxHeight = 50`.
		assert.eq(inColumn(column(nil, "50%")), { { 0, 0, 200, 100 }, { 0, 0, 20, 50 }, table.unpack(lines) })
		assert.eq(inColumn(column(nil, 50)), { { 0, 0, 200, 100 }, { 0, 0, 20, 40 }, table.unpack(lines) })
	end)

	suite:case("break the lines of an item of a column at the height that it grows to", function(assert)
		-- At its own height, 25, the item would have three lines.
		assert.eq(
			layOut({
				style = { width = 200, height = 100, flexDirection = "column", alignItems = "flex-start" },
				children = {
					{
						style = { flexDirection = "column", flexWrap = "wrap", height = "25%", flexGrow = 1 },
						children = boxes(3, { width = 10, height = 20 }),
					},
				},
			}),
			{ { 0, 0, 200, 100 }, { 0, 0, 10, 100 }, { 0, 0, 10, 20 }, { 0, 20, 10, 20 }, { 0, 40, 10, 20 } }
		)
		-- Percentages in the item resolve against its height when it is measured for its width.
		assert.eq(
			layOut({
				style = { width = 200, flexDirection = "column", flexWrap = "wrap", alignItems = "flex-start" },
				children = {
					{
						style = { flexDirection = "column", flexWrap = "wrap", height = 50 },
						children = {
							{ style = { width = 10, height = 20 } },
							{ style = { width = 10, height = "100%" } },
						},
					},
				},
			}),
			{ { 0, 0, 200, 50 }, { 0, 0, 20, 50 }, { 0, 0, 10, 20 }, { 10, 0, 10, 50 } }
		)
	end)

	suite:case("measure a wrapping column without a height that is not definite", function(assert)
		-- The middle row offers the column its own height, 50, which is not definite. Chrome lays the column out at that
		-- height, where its lines break, but measures its width without it.
		assert.eq(
			layOut({
				style = { width = 200, alignItems = "flex-start" },
				children = {
					{
						style = { maxHeight = 50 },
						children = {
							{
								style = { flexDirection = "column", flexWrap = "wrap", flexShrink = 0 },
								children = boxes(2, { width = 10, height = 40 }),
							},
						},
					},
				},
			}),
			{ { 0, 0, 200, 50 }, { 0, 0, 10, 50 }, { 0, 0, 10, 50 }, { 0, 0, 10, 40 }, { 10, 0, 10, 40 } }
		)
	end)

	suite:case("break the lines of a measured column within all of its limits", function(assert)
		const function measured(style: Flow.StyleInput, height: number): { { number } }
			return layOut({
				style = { width = 200, flexDirection = "column", alignItems = "flex-start" },
				children = { { style = style, children = boxes(3, { width = 10, height = height }) } },
			})
		end
		-- The minimum height wins over the maximum.
		assert.eq(
			measured({ flexDirection = "column", flexWrap = "wrap", maxHeight = 30, minHeight = 50 }, 20),
			{ { 0, 0, 200, 50 }, { 0, 0, 20, 50 }, { 0, 0, 10, 20 }, { 0, 20, 10, 20 }, { 10, 0, 10, 20 } }
		)
		-- Padding and border take room from the lines.
		assert.eq(
			measured({ flexDirection = "column", flexWrap = "wrap", maxHeight = 50, padding = 5, border = 2 }, 15),
			{ { 0, 0, 200, 44 }, { 0, 0, 34, 44 }, { 7, 7, 10, 15 }, { 7, 22, 10, 15 }, { 17, 7, 10, 15 } }
		)
	end)

	suite:case("keep start and end at the top and bottom of a line with wrap-reverse", function(assert)
		const function row(alignItems: index<Flow.StyleInput, "alignItems">): { { number } }
			return layOut({
				style = { width = 100, height = 50, flexWrap = "wrap-reverse", alignItems = alignItems },
				children = { { style = { width = 40, height = 10 } }, { style = { width = 40, height = 20 } } },
			})
		end
		assert.eq(row("start"), { { 0, 0, 100, 50 }, { 0, 0, 40, 10 }, { 40, 0, 40, 20 } })
		assert.eq(row("end"), { { 0, 0, 100, 50 }, { 0, 40, 40, 10 }, { 40, 30, 40, 20 } })
	end)

	suite:case("resolve gaps between lines against a height only where it is definite", function(assert)
		-- The minimum height makes the row 100 high, but its height is not definite, so the gap is 0. A flex basis makes
		-- it definite, in Chrome also in a container whose height is not.
		const function row(minHeight: Length?, flexBasis: Length?): { number }
			const style: Flow.StyleInput = {
				flexWrap = "wrap",
				width = 50,
				rowGap = "10%",
				alignContent = "flex-start",
				minHeight = minHeight,
				flexBasis = flexBasis,
			}
			return layOut({
				style = { width = 200, flexDirection = "column", alignItems = "flex-start" },
				children = { { style = style, children = boxes(3, { width = 20, height = 10 }) } },
			})[5]
		end
		assert.eq(row(100), { 0, 10, 20, 10 })
		assert.eq(row(nil, 100), { 0, 20, 20, 10 })
	end)

	suite:case("stretch lines to the minimum height of the container", function(assert)
		-- The specification stretches lines only in a container whose height is definite.
		assert.eq(
			layOut({
				style = { width = 200, alignItems = "flex-start" },
				children = {
					{
						style = { flexWrap = "wrap", width = 50, minHeight = 100 },
						children = boxes(3, { width = 20, height = 10 }),
					},
				},
			}),
			{ { 0, 0, 200, 100 }, { 0, 0, 50, 100 }, { 0, 0, 20, 10 }, { 20, 0, 20, 10 }, { 0, 50, 20, 10 } }
		)
	end)

	suite:case("keep the width of an item that is fitted to its line within its ratio and padding", function(assert)
		-- The wide item makes the line wider than the container. The first item is centred in it, by the width that
		-- comes from its height.
		assert.eq(
			layOut({
				style = {
					width = 50,
					height = 100,
					flexDirection = "column",
					flexWrap = "wrap",
					alignItems = "center",
				},
				children = { { style = { aspectRatio = 2, height = 10 } }, { style = { width = 80, height = 10 } } },
			}),
			{ { 0, 0, 50, 100 }, { 30, 0, 20, 10 }, { 0, 10, 80, 10 } }
		)
		-- An item is never narrower than its padding, even where its maximum width is.
		assert.eq(
			layOut({
				style = {
					width = 3,
					height = 100,
					flexDirection = "column",
					flexWrap = "wrap",
					alignItems = "center",
				},
				children = { { style = { maxWidth = 5, padding = 10 } }, { style = { width = 80, height = 10 } } },
			}),
			{ { 0, 0, 3, 100 }, { 30, 0, 20, 20 }, { 0, 20, 80, 10 } }
		)
	end)

	suite:case("measure the width of every item of a column again at its used height", function(assert)
		-- The measure function keeps a ratio of 2, as an image would. It is 20 wide by itself.
		const function image(knownWidth: number?, knownHeight: number?): (number, number)
			if knownWidth then
				return knownWidth, knownWidth / 2
			elseif knownHeight then
				return knownHeight * 2, knownHeight
			end
			return 20, 10
		end
		const function inColumn(style: Flow.StyleInput): { number }
			const item = Node.new(style)
			item:setMeasure(image)
			const root = Node.new(
				{ flexDirection = "column", alignItems = "flex-start", width = 200, height = 100 },
				{ item }
			)
			Flow.computeLayout(root, { rounding = false })
			return boxOf(item)
		end
		assert.eq(inColumn({ flexGrow = 1, minHeight = 0 }), { 0, 0, 200, 100 })
		assert.eq(inColumn({ height = 50 }), { 0, 0, 100, 50 })
	end)

	suite:case("break the lines of a column at a height that is not definite when it is laid out", function(assert)
		-- The container makes the column 50 high, which is not definite, and the column breaks its lines there. It was
		-- measured for its width without that height.
		assert.eq(
			layOut({
				style = { width = 200, flexDirection = "column", maxHeight = 50, alignItems = "flex-start" },
				children = {
					{
						style = { flexDirection = "column", flexWrap = "wrap", minHeight = 0 },
						children = boxes(2, { width = 10, height = 40 }),
					},
				},
			}),
			{ { 0, 0, 200, 50 }, { 0, 0, 10, 50 }, { 0, 0, 10, 40 }, { 10, 0, 10, 40 } }
		)
	end)

	suite:case("break the lines of an item at a percentage height when its container is measured", function(assert)
		-- The middle column is measured for its width, which is that of its item, with two lines.
		assert.eq(
			layOut({
				style = { width = 200, alignItems = "flex-start" },
				children = {
					{
						style = { flexDirection = "column", height = 100 },
						children = {
							{
								style = { flexDirection = "column", flexWrap = "wrap", height = "50%" },
								children = boxes(3, { width = 10, height = 20 }),
							},
						},
					},
				},
			}),
			{
				{ 0, 0, 200, 100 },
				{ 0, 0, 20, 100 },
				{ 0, 0, 20, 50 },
				{ 0, 0, 10, 20 },
				{ 0, 20, 10, 20 },
				{ 10, 0, 10, 20 },
			}
		)
	end)

	suite:case("break the lines of a measured column at its height, raised to its minimum", function(assert)
		-- The middle column is measured for its width, which is that of its item. The item is measured without a height,
		-- so it breaks its lines at the height in its style.
		assert.eq(
			layOut({
				style = { width = 200, alignItems = "flex-start" },
				children = {
					{
						style = { flexDirection = "column" },
						children = {
							{
								style = { flexDirection = "column", flexWrap = "wrap", height = 30, minHeight = 50 },
								children = boxes(3, { width = 10, height = 20 }),
							},
						},
					},
				},
			}),
			{
				{ 0, 0, 200, 50 },
				{ 0, 0, 20, 50 },
				{ 0, 0, 20, 50 },
				{ 0, 0, 10, 20 },
				{ 0, 20, 10, 20 },
				{ 10, 0, 10, 20 },
			}
		)
	end)

	suite:case("stretch the lines of a root to its minimum height", function(assert)
		-- The root is laid out without a known height.
		assert.eq(
			layOut({
				style = { flexWrap = "wrap", width = 50, minHeight = 100 },
				children = boxes(3, { width = 20, height = 10 }),
			}),
			{ { 0, 0, 50, 100 }, { 0, 0, 20, 10 }, { 20, 0, 20, 10 }, { 0, 50, 20, 10 } }
		)
	end)
end)
