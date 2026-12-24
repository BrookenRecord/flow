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

--- Lays out small trees that balance no lines, as often as the pools take to drop the sets that other trees left. Cases
--- about the pools call it first, so that they do not depend on what the cases before them left there, also when one of
--- those failed midway.
const function settlePools()
	for _ = 1, 10 do
		Flow.computeLayout(Node.new({ width = 10 }, { Node.new({ width = 5, height = 5 }) }))
	end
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
			const baseline = label({ alignSelf = "baseline", paddingTop = 3 }, "H")
			-- A container that wraps gets several lines from the room for 30 pixels, or a height of 30.
			const root = Node.new(
				{ flexDirection = direction, flexWrap = wrap, padding = 1, maxHeight = 30, alignContent = "center" },
				{ child, other, last, baseline }
			)
			Flow.computeLayout(root, { width = 100 })
			const function fields(): { vector }
				const result: { vector } = {}
				for _, node in { root, child, other, last, baseline } do
					for _, value in { node._size, node._position, node._marginStart, node._marginEnd, node._paddingEnd } do
						table.insert(result, value)
					end
				end
				return result
			end
			const before = fields()
			for _, request in { "measureWidth" :: Contract.Request, "measureHeight", "measureBoth", "measureBaseline" } do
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
		settlePools()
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
		settlePools()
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

	suite:case("make a container that fits its content no narrower than an item that can only grow", function(assert)
		const function row(flexGrow: number): { { number } }
			const item: Spec =
				{ style = { flexBasis = 10, flexGrow = flexGrow, flexShrink = 0, minWidth = 0 }, words = "HHH" }
			return layOut({ style = { width = 300 }, children = { { children = { item } } } })
		end
		assert.eq(row(1), { { 0, 0, 300, 10 }, { 0, 0, 30, 10 }, { 0, 0, 30, 10 } })
		-- One that can neither grow nor shrink keeps its flex basis.
		assert.eq(row(0), { { 0, 0, 300, 10 }, { 0, 0, 10, 10 }, { 0, 0, 10, 10 } })
	end)

	suite:case("take the margins out of the space that flex factors below 1 share", function(assert)
		-- The factors add up to a half, so the items take half of the free space, which the margins are not part of.
		const function sizes(isRow: boolean, size: number, grow: number, shrink: number): { { number } }
			const items = {
				Node.new({
					flexBasis = size,
					flexGrow = grow,
					flexShrink = shrink,
					marginLeft = if isRow then 10 else 0,
					marginTop = if isRow then 0 else 10,
				}),
				Node.new({
					flexBasis = size,
					flexGrow = grow,
					flexShrink = shrink,
					marginRight = if isRow then 6 else 0,
					marginBottom = if isRow then 0 else 6,
				}),
			}
			const direction: Direction = if isRow then "row" else "column"
			Flow.computeLayout(
				Node.new({ flexDirection = direction, width = 100, height = 100 }, items),
				{ rounding = false }
			)
			const result: { { number } } = {}
			for index, item in items do
				const layout = item.layout
				result[index] = if isRow then { layout.x, layout.width } else { layout.y, layout.height }
			end
			return result
		end
		for _, isRow in { true, false } do
			assert.eq(sizes(isRow, 20, 0.25, 0), { { 10, 31 }, { 41, 31 } })
			assert.eq(sizes(isRow, 80, 0, 0.25), { { 10, 61 }, { 71, 61 } })
		end
		-- The margins of an item that does not flex count too.
		assert.eq(
			layOut({
				style = { width = 100, height = 10 },
				children = {
					{ style = { flexBasis = 20, marginLeft = 10 } },
					{ style = { flexBasis = 20, flexGrow = 0.5 } },
				},
			}),
			{ { 0, 0, 100, 10 }, { 10, 0, 20, 10 }, { 30, 0, 45, 10 } }
		)
	end)

	suite:case("give auto margins at the end of the cross axis the space that is left", function(assert)
		-- Hosts see no margins, so this reads the private fields.
		const function margins(isRow: boolean, style: Flow.StyleInput): { number }
			const item = Node.new(style, { Node.new({ width = 10, height = 10 }) })
			const direction: Direction = if isRow then "row" else "column"
			Flow.computeLayout(
				Node.new({ flexDirection = direction, width = 60, height = 50 }, { item }),
				{ rounding = false }
			)
			const first, last = item._marginStart, item._marginEnd
			return { first.x, first.y, last.x, last.y }
		end
		assert.eq(margins(true, { marginBottom = "auto" }), { 0, 0, 0, 40 })
		assert.eq(margins(true, { marginTop = 4, marginBottom = "auto" }), { 0, 4, 0, 36 })
		assert.eq(margins(true, { marginTop = "auto", marginBottom = "auto" }), { 0, 20, 0, 20 })
		assert.eq(margins(false, { marginRight = "auto" }), { 0, 0, 50, 0 })
		assert.eq(margins(false, { marginLeft = 3, marginRight = "auto" }), { 3, 0, 47, 0 })
		assert.eq(margins(false, { marginLeft = "auto", marginRight = "auto" }), { 25, 0, 25, 0 })
		-- An item that overflows has none.
		assert.eq(margins(false, { width = 80, marginLeft = "auto", marginRight = "auto" }), { 0, 0, 0, 0 })
	end)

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
		-- As in Chrome, WebKit and Gecko. The specification falls back to `safe flex-start`, which would give 0.
		const function positionsIn(
			direction: Direction,
			justifyContent: index<Flow.StyleInput, "justifyContent">,
			count: number
		): { number }
			const children: { Spec } = {}
			for index = 1, count do
				children[index] = { style = { width = 80 / count, height = 80 / count, flexShrink = 0 } }
			end
			const layout = layOut({
				style = { flexDirection = direction, justifyContent = justifyContent, width = 50, height = 50 },
				children = children,
			})
			const positions: { number } = {}
			for index = 2, count + 1 do
				table.insert(positions, layout[index][if direction == "row-reverse" then 1 else 2])
			end
			return positions
		end
		for _, direction in { "row-reverse", "column-reverse" } :: { Direction } do
			assert.eq(positionsIn(direction, "space-between", 1), { -30 }, direction)
			assert.eq(positionsIn(direction, "space-between", 2), { 10, -30 }, direction)
			-- Asking for `safe` keeps the start of the container.
			assert.eq(positionsIn(direction, "safe flex-start", 1), { 0 }, direction)
		end
	end)

	suite:case("not take the precision of a size for one that its minimum changed", function(assert)
		-- The padding of the second item, which it cannot shrink below, is its width, but for the 32 bits of the padding.
		-- Were it frozen before the first, that would have a flex factor of 0.25 to itself, and shrink by less.
		const row = layOut({
			style = { columnGap = 5, paddingRight = 1, width = 10 },
			children = {
				{ style = { flexShrink = 0.25, width = "50%" } },
				{ style = { paddingRight = "10%", width = "10%" } },
			},
		})
		assert.eq({ math.round(row[2][3] * 1000), math.round(row[3][3] * 1000) }, { 3100, 900 })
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

	suite:case("resolve a percentage flex basis against the width that a parent found for a row", function(assert)
		const item: Spec = { style = { width = 30, flexBasis = "50%", height = 10 } }
		assert.eq(
			layOut({ style = { width = 150 }, children = { { style = { flexShrink = 0 }, children = { item } } } }),
			{ { 0, 0, 150, 10 }, { 0, 0, 30, 10 }, { 0, 0, 15, 10 } }
		)
	end)

	suite:case("resolve a percentage flex basis against the width that a root found from its items", function(assert)
		-- The basis acts as `content` while the root measures its width, 20, and then resolves against it: 10, below the
		-- automatic minimum of 20, as in Chrome.
		assert.eq(
			layOut({
				style = {},
				children = { { style = { width = 20, flexBasis = "50%", flexShrink = 0.5 }, words = "HHHHHH" } },
			}),
			{ { 0, 0, 20, 10 }, { 0, 0, 20, 10 } }
		)
	end)

	suite:case("size a percentage flex basis of an unknown height by the content, not by the height", function(assert)
		-- A percentage flex basis of an indefinite main size acts as `content`, so the item is as tall as its text, 10,
		-- rather than the 30 of its height. https://www.w3.org/TR/css-flexbox-1/#flex-basis-property
		const root = build({
			style = { flexDirection = "column", alignItems = "flex-start" },
			children = { { style = { height = 30, flexBasis = "50%", width = 20 }, words = "HH" } },
		})
		Flow.computeLayout(root, { width = 400, height = 400, rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 20, 10 }, { 0, 0, 20, 10 } })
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
	suite:case("size a column from its items before step 7 widens them, whatever measures it", function(assert)
		-- The item gets 90 at its height of 60, through the aspect ratio below it, but the column stays as wide as the item
		-- was before. Chrome gives the same: 60, with the item stretched back to that.
		const function column(alignItems: index<Flow.StyleInput, "alignItems">): (Node, Node)
			const leaf = Node.new({ aspectRatio = 1.5 })
			leaf:setMeasure(text("HHHHHH"))
			const item = Node.new({ flexBasis = 60 }, { leaf })
			return Node.new({ flexDirection = "column-reverse", alignItems = alignItems }, { item }), item
		end
		for _, request in { "measureWidth", "measureBoth", "measureBaseline", "layout" } :: { Contract.Request } do
			assert.eq(compute(column("stretch"), request, true, nil, nil, true, 0, 120, 80, 80).x, 60, request)
		end
		const container, item = column("flex-start")
		Flow.computeLayout(Node.new({ alignItems = "flex-start" }, { container }))
		assert.eq({ container.layout.width, item.layout.width }, { 60, 90 })
	end)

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

	suite:case(
		"give an item a width of a sizing keyword from the content, or through the ratio in a row",
		function(assert)
			-- In a row with a definite height, `max-content` acts as the width that the ratio gives, as for a replaced element
			-- without a natural size. A flex basis of `content` still takes the content.
			const function row(style: Flow.StyleInput, direction: index<Flow.StyleInput, "flexDirection">?): number
				return layOut({
					style = { width = 200, alignItems = "flex-start", flexDirection = direction },
					children = { { style = style, words = "HHHHHH" } },
				})[2][3]
			end
			assert.eq(row({ height = 10, width = "max-content", aspectRatio = 1 }), 10)
			assert.eq(row({ height = 10, flexBasis = "content", aspectRatio = 1 }), 60)
			assert.eq(row({ height = 10, width = "max-content", aspectRatio = 1 }, "column"), 60)
		end
	)

	suite:case("size an item of a column from its content, not from its flex basis through the ratio", function(assert)
		const function nested(style: Flow.StyleInput): { { number } }
			return layOut({
				style = { width = 200, alignItems = "flex-start" },
				children = { { style = { flexDirection = "column" }, children = { { style = style, words = "H" } } } },
			})
		end
		assert.eq(
			nested({ flexBasis = 30, aspectRatio = 2 }),
			{ { 0, 0, 200, 30 }, { 0, 0, 10, 30 }, { 0, 0, 10, 30 } }
		)
		assert.eq(nested({ aspectRatio = 1.5 }), { { 0, 0, 200, 10 }, { 0, 0, 10, 10 }, { 0, 0, 10, 10 } })
	end)

	suite:case("stretch the items of a container into the height that its ratio gives", function(assert)
		-- Stretched text does not make the container taller. An item that is not stretched, or has a height, does.
		const function container(style: Flow.StyleInput, child: Spec): { { number } }
			return layOut({
				style = { width = 200, alignItems = "flex-start" },
				children = { { style = style, children = { child } } },
			})
		end
		const words: Spec = { words = "H" }
		assert.eq(container({ aspectRatio = 2 }, words), { { 0, 0, 200, 5 }, { 0, 0, 10, 5 }, { 0, 0, 10, 5 } })
		assert.eq(
			container({ aspectRatio = 2, alignItems = "flex-start" }, words),
			{ { 0, 0, 200, 10 }, { 0, 0, 10, 10 }, { 0, 0, 10, 10 } }
		)
		assert.eq(
			container({ aspectRatio = 2 }, { style = { width = 10, height = 20 } }),
			{ { 0, 0, 200, 20 }, { 0, 0, 10, 20 }, { 0, 0, 10, 20 } }
		)
		-- A stretched container takes its width from its parent and its height from that.
		assert.eq(
			layOut({
				style = { width = 200, height = 50 },
				children = { { style = { aspectRatio = 2 }, children = { words } } },
			}),
			{ { 0, 0, 200, 50 }, { 0, 0, 100, 50 }, { 0, 0, 10, 50 } }
		)
	end)

	suite:case("resolve percentages of items against a height from the ratio", function(assert)
		assert.eq(
			layOut({ style = { aspectRatio = 2 }, children = { { style = { width = 100, height = "50%" } } } }),
			{ { 0, 0, 100, 50 }, { 0, 0, 100, 25 } }
		)
	end)

	suite:case("let content widen a container with a definite height only where it has no width", function(assert)
		-- CSS Sizing 4, 4.3: with a definite height, the width is the side that the ratio decides, which the content
		-- can make larger. A width of its own leaves no such side (4.2), so the item shrinks. Chrome 156 makes the
		-- second container 60 wide, and the item with it.
		assert.eq(
			layOut({
				style = { height = 10, aspectRatio = 1 },
				children = { { style = { width = 60, height = 5 } } },
			}),
			{ { 0, 0, 60, 10 }, { 0, 0, 60, 5 } }
		)
		assert.eq(
			layOut({
				style = { width = 30, height = 10, aspectRatio = 1 },
				children = { { style = { width = 60, height = 5 } } },
			}),
			{ { 0, 0, 30, 10 }, { 0, 0, 30, 5 } }
		)
	end)

	suite:case("let content grow an item past a maximum that passes through the ratio", function(assert)
		assert.eq(
			layOut({
				style = { width = 300 },
				children = { { style = { aspectRatio = 2, maxWidth = 30 }, words = "HH HHH H" } },
			}),
			{ { 0, 0, 300, 30 }, { 0, 0, 30, 30 } }
		)
	end)

	suite:case("clamp the content size suggestion by limits of the cross axis through the ratio", function(assert)
		-- The minimum height of 50 makes the suggestion 100, so the specified width of 60 is the automatic minimum.
		assert.eq(
			layOut({
				style = { width = 120 },
				children = {
					{ style = { width = 60, minHeight = 50, aspectRatio = 2 } },
					{ style = { width = "100%" } },
				},
			}),
			{ { 0, 0, 120, 50 }, { 0, 0, 60, 50 }, { 60, 0, 60, 50 } }
		)
	end)

	suite:case("pass a maximum on the cross axis through the ratio of the content box", function(assert)
		-- The maximum of 30 limits what the content asks for to 15. The column is too short for more.
		assert.eq(
			layOut({
				style = { width = 300, height = 5, flexDirection = "column", alignItems = "flex-start" },
				children = {
					{
						style = { boxSizing = "content-box", paddingLeft = 10, maxWidth = 30, aspectRatio = 2 },
						children = { { style = { width = 200, height = 200 } } },
					},
				},
			}),
			{ { 0, 0, 300, 5 }, { 0, 0, 40, 15 }, { 10, 0, 30, 200 } }
		)
	end)

	suite:case("pass a minimum on the cross axis through the ratio of the content box", function(assert)
		-- The padding is on one axis only, so taking it for that of the other axis would change the size.
		assert.eq(
			layOut({
				style = { width = 300 },
				children = {
					{ style = { boxSizing = "content-box", paddingTop = 5, minHeight = 30, aspectRatio = 2 } },
				},
			}),
			{ { 0, 0, 300, 35 }, { 0, 0, 60, 35 } }
		)
		assert.eq(
			layOut({
				style = { width = 300, flexDirection = "column", alignItems = "flex-start" },
				children = {
					{ style = { boxSizing = "content-box", paddingLeft = 10, minWidth = 30, aspectRatio = 2 } },
				},
			}),
			{ { 0, 0, 300, 15 }, { 0, 0, 40, 15 } }
		)
	end)

	suite:case("measure the width of an item of a column without its height", function(assert)
		-- At its height of 10, the item would shrink its own child to 20 by 10 before it measures its width.
		const item: Spec = {
			style = { flexDirection = "column", flexWrap = "wrap", height = 10 },
			children = { { style = { height = 60, minHeight = 10, aspectRatio = 2 } } },
		}
		const box = { 0, 0, 120, 10 }
		assert.eq(
			layOut({
				style = { width = 300 },
				children = { { style = { flexDirection = "column" }, children = { item } } },
			}),
			{ { 0, 0, 300, 10 }, box, box, box }
		)
	end)

	suite:case("grow an item from its padding and border through the ratio only if it has a minimum", function(assert)
		const function row(minHeight: number?): Spec
			const item: Spec = { style = { aspectRatio = 2, borderBottom = 10, flexGrow = 1, minHeight = minHeight } }
			return {
				style = { width = 100, height = 50, alignItems = "flex-start" },
				children = { item, { style = { flexGrow = 1 } } },
			}
		end
		-- As in WebKit and Gecko. Chrome gives the first item 60 without a minimum too.
		assert.eq(layOut(row()), { { 0, 0, 100, 50 }, { 0, 0, 50, 25 }, { 50, 0, 50, 0 } })
		assert.eq(layOut(row(1)), { { 0, 0, 100, 50 }, { 0, 0, 60, 30 }, { 60, 0, 40, 0 } })
	end)

	suite:case("measure items with ratios no more often the deeper they are nested", function(assert)
		--- The measure calls of a leaf below this many containers with the style.
		const function callsIn(depth: number, style: Flow.StyleInput): number
			local calls = 0
			const words = text("HHH HHHH HH")
			local node = Node.new()
			node:setMeasure(function(knownWidth, knownHeight, availableWidth, availableHeight)
				calls += 1
				return words(knownWidth, knownHeight, availableWidth, availableHeight)
			end)
			for _ = 1, depth do
				node = Node.new(style, { node })
			end
			Flow.computeLayout(Node.new(nil, { node }), { width = 400, height = 400 })
			return calls
		end
		for name, style in
			{
				row = { aspectRatio = 2, height = 50 },
				column = { aspectRatio = 2, height = 50, flexDirection = "column", alignItems = "flex-start" },
				wrappingColumn = { aspectRatio = 2, flexDirection = "column", flexWrap = "wrap" },
			} :: { [string]: Flow.StyleInput }
		do
			assert.eq(callsIn(12, style), callsIn(6, style), name)
		end
	end)

	suite:case("measure the width of a column from the heights of its items before they grow", function(assert)
		const item: Spec = { style = { aspectRatio = 1, flexGrow = 1 } }
		const column: Spec = { style = { height = 220, flexDirection = "column" }, children = { item } }
		assert.eq(
			layOut({ style = { width = 300 }, children = { { children = { column } } } }),
			{ { 0, 0, 300, 220 }, { 0, 0, 0, 220 }, { 0, 0, 0, 220 }, { 0, 0, 0, 220 } }
		)
	end)

	suite:case("resolve percentages against the ratio in an item whose content made it taller", function(assert)
		-- CSS Sizing 4, 4.2: the height from the ratio is definite, as the width it comes from is. The content then makes
		-- the item 55 tall (4.3), but the percentage resolves against the 30 from the ratio, as in Chrome.
		assert.eq(
			layOut({
				style = { width = 300, alignItems = "flex-start" },
				children = {
					{
						style = { width = 60, aspectRatio = 2, flexDirection = "column" },
						children = { { style = { width = 5, height = "50%" } }, { style = { width = 5, height = 40 } } },
					},
				},
			}),
			{ { 0, 0, 300, 55 }, { 0, 0, 60, 55 }, { 0, 0, 5, 15 }, { 0, 15, 5, 40 } }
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
	suite:case("give a wrapping column its widest item as min-content width, whatever measures it", function(assert)
		-- 9.9.2: the min-content cross size of a multi-line container is the largest min-content contribution of its
		-- items, even where each item has a line of its own. Chrome agrees.
		for _, request in { "measureWidth", "measureBoth", "measureBaseline", "layout" } :: { Contract.Request } do
			const first, second = Node.new(), Node.new()
			first:setMeasure(text("HH HHH H"))
			second:setMeasure(text("HH HHH H"))
			const container = Node.new(
				{ flexDirection = "column-reverse", flexWrap = "wrap-reverse" },
				{ first, second }
			)
			assert.eq(compute(container, request, true, nil, 0, true, nil, 0, -math.huge, 0).x, 30, request)
		end
	end)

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
			-- `safe flex-start`. Chrome 156 lets the lines overflow at the end: { 0, 20, 10, -10 }.
			{ value = "space-between", tops = { 0, 20, 20, 0 } },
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

	suite:case("keep the width that an item of a wrapping column has in the container", function(assert)
		-- As in WebKit and Gecko, and in the specification. Chrome 156 makes the first item 60 wide, as its line has room
		-- for that.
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
				{ 0, 0, 50, 20 },
				{ 0, 0, 30, 10 },
				{ 0, 10, 30, 10 },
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

-- Each expected position is Chrome's, with text in a font whose letters are 10 by 10 pixels and whose baseline is 8
-- pixels below the top of a line.
test.suite("Flexbox baselines", function(suite)
	--- The positions of the children of `root` after a layout, each as `{ x, y }`.
	const function positionsIn(root: Node, options: Flow.LayoutOptions?): { { number } }
		Flow.computeLayout(root, options)
		const positions: { { number } } = {}
		for _, child in root._children do
			table.insert(positions, { child.layout.x, child.layout.y })
		end
		return positions
	end

	suite:case("line up the baselines of the items of a row, and size the line to fit them", function(assert)
		const root = Node.new(
			{ alignItems = "baseline", width = 100 },
			{ label({ paddingTop = 10 }, "H"), label(nil, "H"), Node.new({ width = 5, height = 4 }) }
		)
		-- The box without a baseline sits on it with its bottom edge.
		assert.eq(positionsIn(root), { { 0, 0 }, { 10, 10 }, { 20, 14 } })
		assert.eq(root.layout.height, 20)
	end)

	suite:case("put the baselines at the bottom with wrap-reverse", function(assert)
		const root = Node.new(
			{ alignItems = "baseline", flexWrap = "wrap-reverse", width = 100, height = 50 },
			{ label({ height = 0 }, "HH"), label({ height = 5 }, "H") }
		)
		-- Both baselines are 8 below the top of the item, so the taller one decides.
		assert.eq(positionsIn(root), { { 0, 45 }, { 20, 45 } })
	end)

	suite:case("let baselines lie above the items", function(assert)
		-- The specification lines up negative baselines like any others, and so does Chrome.
		const root = Node.new({ alignItems = "baseline", width = 100 }, {
			Node.new({ marginTop = -20, width = 10, height = 10 }),
			Node.new({ marginTop = -25, width = 10, height = 10 }),
		})
		assert.eq(positionsIn(root), { { 0, -20 }, { 10, -20 } })
		assert.eq(root.layout.height, 0)
	end)

	suite:case("keep the baseline of a scroll container within its border box", function(assert)
		const root = Node.new(
			{ alignItems = "baseline", width = 100 },
			{ label({ height = 4, overflow = "hidden" }, "HH"), label({ height = 20 }, "H") }
		)
		assert.eq(positionsIn(root), { { 0, 4 }, { 20, 0 } })
		assert.eq(root.layout.height, 20)
	end)

	suite:case("treat a box that scrolls on either axis as a scroll container", function(assert)
		-- Overflow on one axis that is not visible or clip turns visible on the other into auto, so the box scrolls on both.
		for _, style in
			{
				{ overflowX = "hidden" },
				{ overflowX = "scroll" },
				{ overflowY = "hidden" },
				{ overflowY = "scroll" },
				{ overflowX = "clip" },
				{ overflowY = "clip" },
			} :: { Flow.StyleInput }
		do
			const scrolls = style.overflowX ~= "clip" and style.overflowY ~= "clip"
			const item: { [string]: unknown } = { height = 5 }
			for name, value in style :: { [string]: unknown } do
				item[name] = value
			end
			const root = Node.new(
				{ alignItems = "baseline", width = 200 },
				{ label(item :: Flow.StyleInput, "HH"), label(nil, "HH") }
			)
			-- The baseline 8 below the top of the text is kept at 5, the bottom of the box.
			assert.eq(positionsIn(root)[1][2], if scrolls then 3 else 0)
		end
	end)

	suite:case("take the baseline of a container from the items that align by it", function(assert)
		const inner = Node.new({ alignItems = "baseline" }, { label({ paddingTop = 6 }, "H"), label(nil, "HH") })
		const root = Node.new({ alignItems = "baseline", width = 100 }, { inner, label({ paddingTop = 2 }, "H") })
		assert.eq(positionsIn(root), { { 0, 0 }, { 30, 4 } })
	end)

	suite:case("take the baseline of a reversed row from its item at the inline-start", function(assert)
		-- That is the last item, on the left. The first item would give the bottom edge of its margin box, at 12.
		local inner = Node.new({ flexDirection = "row-reverse" }, { Node.new({ margin = 6 }), Node.new() })
		local root = Node.new({ alignItems = "baseline", width = 333, height = 80 }, { inner, Node.new() })
		assert.eq(positionsIn(root)[2][2], 12)
		inner = Node.new({ flexDirection = "row-reverse" }, { Node.new(), label(nil, "HH HHH H") })
		root = Node.new({ alignItems = "baseline", width = 333, height = 150 }, { inner, Node.new() })
		assert.eq(positionsIn(root)[2][2], 8)
	end)

	suite:case("take the baseline of a container from the top of its items, without relative offsets", function(assert)
		const shifted = Node.new({ position = "relative", top = 7 }, { label(nil, "H") })
		local root = Node.new({ alignItems = "baseline", width = 100 }, { shifted, label({ marginTop = 3 }, "H") })
		assert.eq(positionsIn(root), { { 0, 10 }, { 10, 3 } })
		assert.eq(root.layout.height, 13)

		const column = Node.new(
			{ flexDirection = "column" },
			{ label({ position = "relative", top = 7, padding = 2 }, "H") }
		)
		root = Node.new({ alignItems = "baseline", width = 100 }, { column, label({ marginTop = 3 }, "H") })
		assert.eq(positionsIn(root), { { 0, 1 }, { 14, 3 } })
		assert.eq(root.layout.height, 15)
	end)

	suite:case("give a container without items the bottom of its border box as its baseline", function(assert)
		const empty = Node.new({ width = 10, height = 30 }, { Node.new({ display = "none" }) })
		const root = Node.new({ alignItems = "baseline", width = 100 }, { empty, label(nil, "H") })
		assert.eq(positionsIn(root), { { 0, 0 }, { 10, 22 } })
	end)

	--- A column 200 wide, whose first item has a margin on the left.
	const function column(style: Flow.StyleInput, extra: Node?): Node
		const container: { [string]: unknown } = { flexDirection = "column", alignItems = "baseline", width = 200 }
		for name, value in style :: { [string]: unknown } do
			container[name] = value
		end
		const children =
			{ Node.new({ marginLeft = 6, width = 10, height = 10 }), Node.new({ width = 20, height = 10 }) }
		if extra then
			table.insert(children, extra)
		end
		return Node.new(container :: Flow.StyleInput, children)
	end

	suite:case("line up the items of a column by their left edges, as Chrome does", function(assert)
		-- The specification lines up only items whose text runs along the main axis. Chrome lines up those of a column
		-- too, by baselines that it synthesizes on the left edges of their border boxes.
		assert.eq(positionsIn(column({})), { { 6, 0 }, { 6, 10 } })
		assert.eq(positionsIn(column({ direction = "rtl" })), { { 180, 0 }, { 180, 10 } })
		assert.eq(positionsIn(column({ flexWrap = "wrap" })), { { 6, 0 }, { 6, 10 } })
		assert.eq(positionsIn(column({ flexWrap = "wrap", direction = "rtl" })), { { 180, 0 }, { 180, 10 } })
		assert.eq(positionsIn(column({ flexWrap = "wrap-reverse" })), { { 180, 0 }, { 180, 10 } })
		assert.eq(positionsIn(column({ flexWrap = "wrap-reverse", direction = "rtl" })), { { 6, 0 }, { 6, 10 } })
		-- A single item goes to the cross-start of its line.
		const single = Node.new(
			{ flexDirection = "column", alignItems = "baseline", width = 200, direction = "rtl", flexWrap = "wrap" },
			{ Node.new({ width = 10, height = 10 }) }
		)
		assert.eq(positionsIn(single), { { 190, 0 } })
	end)

	suite:case("size the lines of a wrapping column by baselines, but not a column that does not wrap", function(assert)
		local root = column({ width = "auto" })
		positionsIn(root, { width = "max-content" })
		-- Chrome makes the column only as wide as its widest item, which the other then overflows.
		assert.eq({ root.layout.width, root._children[2].layout.x }, { 20, 6 })

		root = column({ width = "auto", flexWrap = "wrap", height = 20 }, Node.new({ width = 5, height = 10 }))
		assert.eq(positionsIn(root, { width = "max-content" }), { { 6, 0 }, { 6, 10 }, { 26, 0 } })
		assert.eq(root.layout.width, 31)
		-- Its min-content width is still that of its widest item.
		root = column({ width = "auto", flexWrap = "wrap", height = 100 })
		assert.eq(compute(root, "measureWidth", false, nil, nil, true, nil, nil, -math.huge, math.huge).x, 20)
		positionsIn(root, { width = "max-content" })
		assert.eq(root.layout.width, 26)
	end)

	suite:case(
		"keep the items of a wrapping column in one line if negative margins make them fit its height",
		function(assert)
			const function place(
				outer: Flow.StyleInput,
				height: number?,
				maxHeight: number?,
				first: number
			): { { number } }
				const style: Flow.StyleInput = {
					flexDirection = "column",
					flexWrap = "wrap",
					alignContent = "flex-start",
					height = height,
					maxHeight = maxHeight,
				}
				return layOut({
					style = { width = 200, height = 200, alignItems = "flex-start" },
					children = {
						{
							style = outer,
							children = {
								{
									style = style,
									children = {
										{ style = { width = 10, height = first } },
										{ style = { width = 5, height = 8 } },
										{ style = { width = 7, height = 0, marginTop = -10 } },
									},
								},
							},
						},
					},
				})
			end
			-- The height comes from the content, and the first two items alone are taller than that. As in Chrome, WebKit and
			-- Gecko.
			const together = { { 0, 0, 10, 10 }, { 0, 10, 5, 8 }, { 0, 8, 7, 0 } }
			for _, flexDirection in { "row", "column" } :: { Direction } do
				const layout = place({ flexDirection = flexDirection, alignItems = "flex-start" }, nil, nil, 10)
				assert.eq(layout[3], { 0, 0, 10, 8 }, flexDirection)
				assert.eq(table.move(layout, 4, 6, 1, {}), together, flexDirection)
			end
			-- A definite height breaks them, and so does a maximum that the first two do not fit in.
			const definite = place({ alignItems = "flex-start" }, 8, nil, 10)
			assert.eq(definite[5], { 10, 0, 5, 8 })
			const limited = place({ alignItems = "flex-start" }, nil, 45, 45)
			assert.eq(limited[5], { 10, 0, 5, 8 })
		end
	)

	suite:case(
		"count the gaps when negative margins make the items of a wrapping column fit its height",
		function(assert)
			-- The items are 20 tall together, and 44 with the gaps. As in Chrome, WebKit and Gecko.
			const layout = layOut({
				style = { flexDirection = "column", alignItems = "flex-start", maxHeight = 30 },
				children = {
					{
						style = { flexDirection = "column", flexWrap = "wrap", rowGap = 12, minHeight = 0 },
						children = {
							{ style = { width = 10, height = 30 } },
							{ style = { width = 15, height = 20 } },
							{ style = { width = 5, height = 0, marginTop = -30 } },
						},
					},
				},
			})
			assert.eq(table.move(layout, 3, 5, 1, {}), { { 0, 0, 10, 30 }, { 10, 0, 15, 20 }, { 10, 2, 5, 0 } })
		end
	)

	suite:case("balance a column that negative margins make fit its height as it was measured", function(assert)
		-- As in Chrome 156, the only browser that balances lines.
		const function place(lineCount: number?, marginTop: number): { { number } }
			const layout = layOut({
				style = { alignItems = "flex-start" },
				children = {
					{
						style = { flexDirection = "column", flexWrap = "balance", flexLineCount = lineCount },
						children = {
							{ style = { width = 10, height = 10 } },
							{ style = { width = 15, height = 8 } },
							{ style = { width = 20, height = 6 } },
							{ style = { width = 7, height = 0, marginTop = marginTop } },
						},
					},
				},
			})
			return table.move(layout, 2, 6, 1, {})
		end
		assert.eq(
			place(nil, -10),
			{ { 0, 0, 20, 14 }, { 0, 0, 10, 10 }, { 0, 10, 15, 8 }, { 0, 18, 20, 6 }, { 0, 14, 7, 0 } }
		)
		assert.eq(
			place(2, -18),
			{ { 0, 0, 30, 10 }, { 0, 0, 10, 10 }, { 10, 0, 15, 8 }, { 10, 8, 20, 6 }, { 10, -4, 7, 0 } }
		)
	end)

	suite:case("line up an item of a wrapping column that is narrower than its line", function(assert)
		const wrapping = Node.new(
			{ flexDirection = "column", flexWrap = "wrap-reverse", width = 33 },
			{ label({ alignSelf = "baseline" }, "HHH HH"), label(nil, "HHHHHH") }
		)
		const root = Node.new({ width = 50, height = 300 }, { wrapping })
		Flow.computeLayout(root)
		assert.eq(boxesOf(wrapping), { { 0, 0, 33, 300 }, { 0, 0, 33, 20 }, { -27, 20, 60, 10 } })
	end)

	suite:case("lay out an item that aligns by its baseline only once", function(assert)
		const function callsFor(alignment: index<Flow.StyleInput, "alignItems">): number
			local calls = 0
			const measure = text("HH")
			const counted = Node.new()
			counted:setMeasure(function(...)
				calls += 1
				return measure(...)
			end)
			Flow.computeLayout(Node.new({ alignItems = alignment, width = 100 }, { counted, label(nil, "H") }))
			return calls
		end
		-- Its baseline comes from the layout that places it, not from a measurement of its own.
		assert.eq(callsFor("baseline"), callsFor("flex-start"))
	end)

	suite:case("break columns into the same lines to measure their baseline as to lay them out", function(assert)
		const huge = math.huge
		for _, isDefinite in { true, false } do
			-- The first line is at the end of the content, so its position depends on whether the items share it.
			const column = Node.new(
				{ flexDirection = "column", flexWrap = "wrap", justifyContent = "flex-end" },
				{ Node.new({ width = 5, height = 20 }), Node.new({ width = 5, height = 15 }) }
			)
			const function baselineOf(request: Contract.Request): number
				return compute(column, request, true, 80, 30, isDefinite, 80, nil, 80, huge).z
			end
			assert.eq(baselineOf("measureBaseline"), 30)
			assert.eq(baselineOf("layout"), 30)
		end
		-- The items fit a height from the content together, because of the margin, but break at a definite one.
		for _, isDefinite in { true, false } do
			const column = Node.new({ flexDirection = "column", flexWrap = "wrap", justifyContent = "flex-end" }, {
				Node.new({ width = 5, height = 20 }),
				Node.new({ width = 5, height = 15 }),
				Node.new({ width = 5, height = 0, marginTop = -20 }),
			})
			for _, request in { "measureBaseline", "layout" } :: { Contract.Request } do
				const baseline = compute(column, request, true, 80, 18, isDefinite, 80, nil, 80, huge).z
				assert.eq(baseline, if isDefinite then 18 else 23, request)
			end
		end
	end)

	suite:case("measure a container for its baseline without writing to any node", function(assert)
		const inner = Node.new(
			{ alignItems = "baseline", flexWrap = "wrap" },
			{ label({ paddingTop = 4 }, "HH HH"), label(nil, "HHH"), label({ margin = 2 }, "H") }
		)
		const root = Node.new({ alignItems = "baseline" }, { inner, label({ paddingTop = 1 }, "H") })
		Flow.computeLayout(root, { width = 100 })
		const function fields(): { unknown }
			const result: { unknown } = {}
			for _, node in { root, inner, inner._children[1], inner._children[2], inner._children[3] } do
				for _, value in { node._size, node._position, node._marginStart, node._overflowEnd, node._baseline } do
					table.insert(result, value)
				end
			end
			return result
		end
		const before = fields()
		const expected = boxesOf(root)
		-- At another width, which wraps the lines differently.
		const measured = compute(root, "measureBaseline", false, 30, nil, true, nil, nil, 30, math.huge)
		assert.eq(fields(), before)
		assert.eq(measured.x, 30)
		-- The old width, which the cache still has a layout for. The rounding changes so that every node is published.
		Flow.computeLayout(root, { width = 100, rounding = false })
		assert.eq(boxesOf(root), expected)
		assert.eq(fields(), before)
	end)
end)

-- Each expected layout is Chrome's.
test.suite("Flexbox sizing keywords", function(suite)
	--- Chrome keeps lengths in whole 1/64 px, so its fractions can be that far from Flow's.
	const function assertNear(actual: { { number } }, expected: { { number } })
		assert(#actual == #expected, `{#actual} boxes, expected {#expected}`)
		for index, box in expected do
			for side, value in box do
				const got = actual[index][side]
				assert(math.abs(got - value) < 1 / 64, `box {index}, value {side}: {got}, expected {value}`)
			end
		end
	end

	suite:case("keep the cross size of items whose height is a content keyword, as `auto` would not", function(assert)
		const root = Node.new({ width = 200, height = 50 }, {
			label({ height = "max-content" }, "HH HH"),
			label({ height = "min-content" }, "HH HH"),
			label({ height = "fit-content" }, "HH HH"),
			label({}, "HH HH"),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(
			boxesOf(root),
			{ { 0, 0, 200, 50 }, { 0, 0, 40, 10 }, { 40, 0, 40, 10 }, { 80, 0, 40, 10 }, { 120, 0, 40, 50 } }
		)
	end)

	suite:case(
		"stretch items whose height is stretch, whatever their alignment and their auto margins",
		function(assert)
			const root = Node.new({ width = 120, height = 60, alignItems = "flex-start" }, {
				Node.new({ width = 20, height = "stretch" }),
				Node.new({ width = 20, height = "stretch", alignSelf = "center", marginTop = 5 }),
				Node.new({ width = 20, height = "stretch", marginTop = "auto" }),
				label({ width = 20, height = "stretch", alignSelf = "baseline" }, "HH"),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(
				boxesOf(root),
				{ { 0, 0, 120, 60 }, { 0, 0, 20, 60 }, { 20, 5, 20, 55 }, { 40, 0, 20, 60 }, { 60, 0, 20, 60 } }
			)
		end
	)

	suite:case("size items of a column by their width keywords", function(assert)
		const root = Node.new({ flexDirection = "column", width = 200, height = 100 }, {
			label({ width = "min-content" }, "HH HH"),
			label({ width = "max-content" }, "HH HH"),
			label({ width = "fit-content" }, "HH HH"),
			Node.new({ width = "stretch", marginLeft = 10 }),
			Node.new({ width = "stretch", alignSelf = "center", marginRight = 30 }),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), {
			{ 0, 0, 200, 100 },
			{ 0, 0, 20, 20 },
			{ 0, 20, 40, 10 },
			{ 0, 30, 40, 10 },
			{ 10, 40, 190, 0 },
			{ 0, 40, 170, 0 },
		})
	end)

	suite:case(
		"let min-content and max-content widths overflow a column, and fit fit-content ones in it",
		function(assert)
			const root = Node.new({ flexDirection = "column", width = 30, height = 100, alignItems = "flex-start" }, {
				label({ width = "min-content" }, "HH HHH"),
				label({ width = "max-content" }, "HH HHH"),
				label({ width = "fit-content" }, "HH HHH"),
				label({}, "HH HHH"),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(
				boxesOf(root),
				{ { 0, 0, 30, 100 }, { 0, 0, 30, 20 }, { 0, 20, 50, 10 }, { 0, 30, 30, 20 }, { 0, 50, 30, 20 } }
			)
		end
	)

	suite:case("give items of a row the base size that their width keyword asks for", function(assert)
		const root = Node.new({ width = 30, height = 100, alignItems = "flex-start" }, {
			label({ width = "min-content", flexShrink = 0 }, "HH HHH"),
			label({ width = "max-content", flexShrink = 0 }, "HH HHH"),
			label({ width = "fit-content", flexShrink = 0 }, "HH HHH"),
			label({ flexShrink = 0 }, "HH HHH"),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(
			boxesOf(root),
			{ { 0, 0, 30, 100 }, { 0, 0, 30, 20 }, { 30, 0, 50, 10 }, { 80, 0, 30, 20 }, { 110, 0, 50, 10 } }
		)
	end)

	suite:case("take the flex basis keyword over the width, and content over a width in pixels", function()
		const root = Node.new({ width = 200, height = 50 }, {
			label({ flexBasis = "min-content", width = 100 }, "HH HH"),
			label({ flexBasis = "max-content", width = 10 }, "HH HH"),
			label({ flexBasis = "content", width = 10 }, "HH HH"),
			label({ flexBasis = "fit-content" }, "HH HH HH HH HH HH HH HH HH HH"),
		})
		Flow.computeLayout(root, { rounding = false })
		assertNear(boxesOf(root), {
			{ 0, 0, 200, 50 },
			{ 0, 0, 20, 50 },
			{ 20, 0, 25.71875, 50 },
			{ 45.71875, 0, 25.7109375, 50 },
			{ 71.4296875, 0, 128.5703125, 50 },
		})
	end)

	suite:case("resolve percentages against a stretch height, but not against a height from content", function(assert)
		const root = Node.new({ width = 200, height = 100, alignItems = "flex-start" }, {
			Node.new({ width = 40, height = "stretch" }, { label({ height = "50%" }, "HH") }),
			Node.new({ width = 40, height = "max-content" }, { label({ height = "50%" }, "HH") }),
			Node.new({ width = 40, height = "fit-content" }, { label({ height = "50%" }, "HH") }),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), {
			{ 0, 0, 200, 100 },
			{ 0, 0, 40, 100 },
			{ 0, 0, 20, 50 },
			{ 40, 0, 40, 10 },
			{ 0, 0, 20, 10 },
			{ 80, 0, 40, 10 },
			{ 0, 0, 20, 10 },
		})
	end)

	suite:case("make a stretch flex basis definite where the column is", function(assert)
		const root = Node.new(
			{ flexDirection = "column", width = 100, height = 100 },
			{ Node.new({ flexBasis = "stretch", flexShrink = 0 }, { label({ height = "50%" }, "HH") }) }
		)
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 100, 100 }, { 0, 0, 100, 100 }, { 0, 0, 20, 50 } })
	end)

	suite:case("treat stretch as auto where the container's main size is not known", function(assert)
		const root = Node.new({ flexDirection = "column", width = 100 }, {
			Node.new({ flexBasis = "stretch" }, { label({ height = "50%" }, "HH") }),
			Node.new({ height = "stretch" }, { label({ height = "50%" }, "HH") }),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(
			boxesOf(root),
			{ { 0, 0, 100, 20 }, { 0, 0, 100, 10 }, { 0, 0, 20, 10 }, { 0, 10, 100, 10 }, { 0, 0, 20, 10 } }
		)
	end)

	suite:case("resolve stretch against a container that got its width from its content", function(assert)
		const root = Node.new(
			{ width = 300, flexDirection = "column", alignItems = "flex-start" },
			{ Node.new({}, { label({ width = "stretch" }, "HH HH"), Node.new({ width = 30 }) }) }
		)
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 300, 10 }, { 0, 0, 70, 10 }, { 0, 0, 49, 10 }, { 49, 0, 21, 10 } })
	end)

	suite:case(
		"apply the limits and the box sizing to a stretch size, which includes padding and border",
		function(assert)
			const root = Node.new({ width = 200, height = 100 }, {
				Node.new({
					width = "stretch",
					maxWidth = 50,
					height = "stretch",
					minHeight = 120,
					boxSizing = "content-box",
					padding = 5,
				}),
				Node.new({
					width = "stretch",
					height = "stretch",
					maxHeight = 30,
					boxSizing = "content-box",
					padding = 5,
					margin = 3,
				}),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 200, 100 }, { 0, 0, 60, 130 }, { 63, 3, 134, 40 } })
		end
	)

	suite:case("give an item of a column with a definite height the stretch height as its flex basis", function()
		const root = Node.new({ flexDirection = "column", width = 100, height = 100 }, {
			Node.new({ height = "stretch", marginTop = 10 }, { label({ height = "50%" }, "H") }),
			Node.new({ height = 20 }),
		})
		Flow.computeLayout(root, { rounding = false })
		assertNear(boxesOf(root), {
			{ 0, 0, 100, 100 },
			{ 0, 10, 100, 73.6328125 },
			{ 0, 0, 10, 36.8125 },
			{ 0, 83.6328125, 100, 16.3671875 },
		})
	end)

	suite:case("pass a stretch size through the aspect ratio to the other axis", function(assert)
		const root = Node.new({ width = 200, height = 100, alignItems = "flex-start" }, {
			Node.new({ width = "stretch", aspectRatio = 4, flexShrink = 0 }),
			Node.new({ height = "stretch", aspectRatio = 0.5 }),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 200, 100 }, { 0, 0, 200, 50 }, { 200, 0, 50, 100 } })
	end)

	suite:case("pass a stretch or keyword width of a column item through its aspect ratio", function(assert)
		const root = Node.new({ width = 200, height = 300, flexDirection = "column", alignItems = "flex-start" }, {
			Node.new({ width = "stretch", aspectRatio = 4, flexShrink = 0 }),
			label({ width = "min-content", aspectRatio = 0.5 }, "HH HH"),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 200, 300 }, { 0, 0, 200, 50 }, { 0, 50, 20, 40 } })
	end)

	suite:case("size a column that fits its content by the keyword widths of its items", function(assert)
		const root = Node.new({ flexDirection = "column" }, {
			label({ width = "min-content" }, "HH HH HH"),
			label({ width = "max-content" }, "H H"),
			label({ width = "stretch" }, "H"),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 20, 50 }, { 0, 0, 20, 30 }, { 0, 30, 20, 10 }, { 0, 40, 20, 10 } })
	end)

	suite:case(
		"size a row under min-content with the constraint that each item's width keyword asks for",
		function(assert)
			const root = Node.new(
				{ width = "min-content", height = 30 },
				{ label({ width = "max-content" }, "HH HH"), label({}, "HH HH") }
			)
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 60, 30 }, { 0, 0, 30, 30 }, { 30, 0, 30, 30 } })
		end
	)

	suite:case("size a row under max-content with min-content items at their min-content widths", function(assert)
		const root = Node.new(
			{ width = "max-content", height = 30 },
			{ label({ width = "min-content" }, "HH HH"), label({ width = "fit-content" }, "HH HH") }
		)
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 60, 30 }, { 0, 0, 20, 30 }, { 20, 0, 40, 30 } })
	end)

	suite:case(
		"size a wrapping row under min-content by the widest contribution, max-content items included",
		function(assert)
			const root = Node.new(
				{ width = "min-content", height = 30, flexWrap = "wrap" },
				{ label({ width = "max-content" }, "HH HH"), label({}, "HHH HH") }
			)
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 40, 30 }, { 0, 0, 40, 10 }, { 0, 10, 40, 20 } })
		end
	)

	suite:case("size a column under min-content by the min-content widths of fit-content items", function(assert)
		const root = Node.new(
			{ width = "min-content", flexDirection = "column" },
			{ label({ width = "fit-content" }, "HH HHH"), label({ width = "max-content" }, "HH HH") }
		)
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 40, 30 }, { 0, 0, 40, 20 }, { 0, 20, 40, 10 } })
	end)

	suite:case("size containers whose width is a keyword by their own items", function(assert)
		const root = Node.new({ width = 300, height = 100, alignItems = "flex-start" }, {
			Node.new(
				{ width = "max-content", flexWrap = "wrap" },
				{ Node.new({ width = 50, height = 10 }), Node.new({ width = 50, height = 10 }) }
			),
			Node.new(
				{ width = "min-content", flexWrap = "wrap" },
				{ Node.new({ width = 50, height = 10 }), Node.new({ width = 40, height = 10 }) }
			),
			Node.new(
				{ width = "fit-content", flexDirection = "column" },
				{ label({}, "HH HH"), label({ width = "50%" }, "H") }
			),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), {
			{ 0, 0, 300, 100 },
			{ 0, 0, 100, 10 },
			{ 0, 0, 50, 10 },
			{ 50, 0, 50, 10 },
			{ 100, 0, 50, 20 },
			{ 0, 0, 50, 10 },
			{ 0, 10, 40, 10 },
			{ 150, 0, 40, 20 },
			{ 0, 0, 40, 10 },
			{ 0, 10, 20, 10 },
		})
	end)

	suite:case("give stretch items of a wrapping row the height of the container before their line", function(assert)
		const root = Node.new({ width = 100, height = 100, flexWrap = "wrap", alignContent = "flex-start" }, {
			Node.new({ width = 60, height = "stretch", marginBottom = 10 }),
			label({ width = 60 }, "HH"),
			label({ width = 60, height = "max-content" }, "HH"),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 100, 100 }, { 0, 0, 60, 90 }, { 0, 100, 60, 10 }, { 0, 110, 60, 10 } })
	end)

	suite:case(
		"keep min-content and max-content widths in a wrapping column, and fit fit-content ones to the line",
		function(assert)
			const root = Node.new(
				{ flexDirection = "column", flexWrap = "wrap", width = 100, height = 30, alignContent = "flex-start" },
				{
					label({ width = "min-content", height = 20 }, "HH HH"),
					Node.new({ width = 70, height = 20 }),
					label({ width = "max-content", height = 20 }, "H H"),
					label({ width = "fit-content", height = 20 }, "H H"),
				}
			)
			Flow.computeLayout(root, { rounding = false })
			assert.eq(
				boxesOf(root),
				{ { 0, 0, 100, 30 }, { 0, 0, 20, 20 }, { 20, 0, 70, 20 }, { 90, 0, 20, 20 }, { 110, 0, 20, 20 } }
			)
		end
	)

	suite:case("stretch stretch items of a wrapping column to their line", function(assert)
		const root = Node.new({ flexDirection = "column", flexWrap = "wrap", width = 100, height = 40 }, {
			Node.new({ width = "stretch", height = 20, marginLeft = 10 }),
			Node.new({ width = 30, height = 20 }),
			Node.new({ width = "stretch", height = 30 }),
			Node.new({ width = 130, height = 5 }),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(
			boxesOf(root),
			{ { 0, 0, 100, 40 }, { 10, 0, 90, 20 }, { 0, 20, 30, 20 }, { 100, 0, 130, 30 }, { 100, 30, 130, 5 } }
		)
	end)

	suite:case("line up the baseline of an item with a stretch height with the others", function(assert)
		const root = Node.new(
			{ width = 200, height = 60, alignItems = "baseline" },
			{ label({ height = "stretch", paddingTop = 20 }, "HH"), label({}, "HH"), label({ paddingTop = 5 }, "HH") }
		)
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 200, 60 }, { 0, 0, 20, 60 }, { 20, 20, 20, 10 }, { 40, 15, 20, 15 } })
	end)
	suite:case("treat a stretch height as auto in a row whose height is known but not definite", function(assert)
		const root = Node.new({ flexDirection = "column", width = 100 }, {
			Node.new(
				{ flexWrap = "wrap", alignContent = "flex-start" },
				{ label({ width = 100, height = "stretch" }, "H"), Node.new({ width = 100, height = 30 }) }
			),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 100, 40 }, { 0, 0, 100, 40 }, { 0, 0, 100, 10 }, { 0, 10, 100, 30 } })
	end)

	suite:case("line up an item with a stretch height by its baseline at that height", function(assert)
		const root = Node.new({ width = 200, height = 60, alignItems = "baseline" }, {
			Node.new(
				{ height = "stretch", flexDirection = "column", justifyContent = "flex-end" },
				{ label({}, "HH") }
			),
			label({}, "HH"),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 200, 60 }, { 0, 0, 20, 60 }, { 0, 50, 20, 10 }, { 20, 50, 20, 10 } })
	end)

	suite:case(
		"fit fit-content and auto widths in a wrapping column into their line, but not min-content or max-content ones",
		function(assert)
			const root = Node.new({
				flexDirection = "column",
				flexWrap = "wrap",
				width = 50,
				height = 30,
				alignContent = "flex-start",
				alignItems = "flex-start",
			}, {
				label({ width = "min-content", height = 10 }, "HH HH"),
				Node.new({ width = 80, height = 10 }),
				label({ height = 10 }, "HH HH"),
				label({ width = "fit-content", height = 10 }, "HH HH"),
				label({ width = "max-content", height = 10 }, "H H"),
				Node.new({ width = 80, height = 10 }),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), {
				{ 0, 0, 50, 30 },
				{ 0, 0, 20, 10 },
				{ 0, 10, 80, 10 },
				{ 0, 20, 40, 10 },
				{ 80, 0, 40, 10 },
				{ 80, 10, 20, 10 },
				{ 80, 20, 80, 10 },
			})
		end
	)

	suite:case(
		"stretch an item whose height is stretch to a line of no definite height, counting its auto margins as 0",
		function(assert)
			const root = Node.new({ width = 200, flexWrap = "nowrap", alignItems = "stretch" }, {
				Node.new({ width = 30, height = 30 }),
				label({ width = 30, height = "stretch", marginTop = "auto", marginBottom = "auto" }, "H"),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 200, 30 }, { 0, 0, 30, 30 }, { 30, 0, 30, 30 } })
		end
	)

	suite:case(
		"stretch an item whose height is stretch whatever its alignment, though an auto margin would take the room",
		function(assert)
			const root = Node.new({ width = 200, flexWrap = "nowrap", alignItems = "center" }, {
				Node.new({ width = 30, height = 30 }),
				label({ width = 30, height = "stretch", marginBottom = "auto" }, "H"),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 200, 30 }, { 0, 0, 30, 30 }, { 30, 0, 30, 30 } })
		end
	)

	suite:case(
		"stretch an item whose height is stretch to its line in a container that wraps, despite an auto margin",
		function(assert)
			const root = Node.new({ width = 200, flexWrap = "wrap", alignItems = "stretch" }, {
				Node.new({ width = 30, height = 30 }),
				label({ width = 30, height = "stretch", marginTop = "auto" }, "H"),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 200, 30 }, { 0, 0, 30, 30 }, { 30, 0, 30, 30 } })
		end
	)

	suite:case(
		"take the contribution of an item whose flex basis is a keyword from its width, not its base size",
		function(assert)
			const root = Node.new({ width = "min-content", height = 50, flexWrap = "nowrap" }, {
				label({ flexBasis = "fit-content", flexGrow = 0, flexShrink = 1, width = 60 }, "H H H H H"),
				Node.new({ width = 15 }),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 75, 50 }, { 0, 0, 50, 50 }, { 50, 0, 15, 50 } })
		end
	)

	suite:case(
		"take the contribution of an item from the keyword in its width where its flex basis has another",
		function(assert)
			const root = Node.new({ width = "min-content", height = 50, flexWrap = "nowrap" }, {
				label({ flexBasis = "min-content", flexGrow = 0, flexShrink = 1, width = "max-content" }, "H H H H H"),
				Node.new({ width = 15 }),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 65, 50 }, { 0, 0, 10, 50 }, { 10, 0, 15, 50 } })
		end
	)

	suite:case(
		"let the width of an item contribute more than the base size that the content keyword gives it",
		function(assert)
			const root = Node.new({ width = "max-content", height = 50, flexWrap = "nowrap" }, {
				label({ flexBasis = "content", flexGrow = 0, flexShrink = 1, width = 60 }, "H H H H H"),
				Node.new({ width = 15 }),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 75, 50 }, { 0, 0, 50, 50 }, { 50, 0, 15, 50 } })
		end
	)

	suite:case(
		"not keep the contribution of an item that cannot shrink at a base size that its content decides",
		function(assert)
			const root = Node.new({ width = "min-content", height = 50, flexWrap = "nowrap" }, {
				label({ flexBasis = "max-content", flexGrow = 0, flexShrink = 0 }, "H H H H H"),
				Node.new({ width = 15 }),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 25, 50 }, { 0, 0, 50, 50 }, { 50, 0, 0, 50 } })
		end
	)

	suite:case(
		"not keep a min-content width at the larger base size that content gives, in a max-content row",
		function(assert)
			const root = Node.new({ width = "max-content", height = 50, flexWrap = "nowrap" }, {
				label({ flexBasis = "content", flexGrow = 0, flexShrink = 0, width = "min-content" }, "H H H H H"),
				Node.new({ width = 15 }),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 25, 50 }, { 0, 0, 50, 50 }, { 50, 0, 0, 50 } })
		end
	)

	suite:case(
		"take the contribution of an item from its width in a row that wraps, whatever its flex basis",
		function(assert)
			const root = Node.new({ width = "max-content", height = 50, flexWrap = "wrap" }, {
				label({ flexBasis = "min-content", flexGrow = 0, flexShrink = 1, width = 60 }, "H H H H H"),
				Node.new({ width = 15 }),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 75, 50 }, { 0, 0, 10, 50 }, { 10, 0, 15, 50 } })
		end
	)

	suite:case("keep the contribution of an item that cannot grow at a definite flex basis", function(assert)
		const root = Node.new({ width = "min-content", height = 50, flexWrap = "nowrap" }, {
			label({ flexBasis = 20, flexGrow = 0, flexShrink = 1, width = 60 }, "H H H H H"),
			Node.new({ width = 15 }),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 35, 50 }, { 0, 0, 20, 50 }, { 20, 0, 15, 50 } })
	end)

	suite:case(
		"line up an item stretched by its height of stretch by its baseline at the stretched height",
		function(assert)
			const root = Node.new({ width = 200, alignItems = "baseline" }, {
				label({ width = 30, height = 100 }, "H"),
				Node.new(
					{ width = 40, height = "stretch", flexDirection = "column", justifyContent = "flex-end" },
					{ label({ height = 20, flexShrink = 0 }, "HHH"), Node.new({ height = 10, flexShrink = 0 }) }
				),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(
				boxesOf(root),
				{ { 0, 0, 200, 100 }, { 0, 0, 30, 100 }, { 30, -70, 40, 100 }, { 0, 70, 40, 20 }, { 0, 90, 40, 10 } }
			)
		end
	)

	suite:case(
		"move an item stretched by its height of stretch by its baseline, also alone in its line",
		function(assert)
			const root = Node.new({ width = 200, flexWrap = "nowrap" }, {
				Node.new({ width = 30, height = 80 }),
				Node.new({
					flexDirection = "column",
					justifyContent = "flex-end",
					width = 40,
					height = "stretch",
					alignSelf = "baseline",
				}, { label({ height = 20, flexShrink = 0 }, "HHH"), Node.new({ height = 10, flexShrink = 0 }) }),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(
				boxesOf(root),
				{ { 0, 0, 200, 80 }, { 0, 0, 30, 80 }, { 30, -50, 40, 80 }, { 0, 50, 40, 20 }, { 0, 70, 40, 10 } }
			)
		end
	)

	suite:case(
		"move an item stretched by its height of stretch by its baseline from the end of a line that wraps in reverse",
		function(assert)
			const root = Node.new({ width = 200, flexWrap = "wrap-reverse" }, {
				Node.new({ width = 30, height = 80 }),
				Node.new({
					flexDirection = "column",
					justifyContent = "flex-end",
					width = 40,
					height = "stretch",
					alignSelf = "baseline",
				}, { label({ height = 20, flexShrink = 0 }, "HHH"), Node.new({ height = 10, flexShrink = 0 }) }),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(
				boxesOf(root),
				{ { 0, 0, 200, 80 }, { 0, 0, 30, 80 }, { 30, 0, 40, 80 }, { 0, 50, 40, 20 }, { 0, 70, 40, 10 } }
			)
		end
	)

	suite:case("take the margins out of a flex basis of stretch", function(assert)
		const root = Node.new(
			{ width = 200, height = 20 },
			{ Node.new({ flexBasis = "stretch", flexShrink = 0, marginLeft = 10, marginRight = 20 }) }
		)
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 200, 20 }, { 10, 0, 170, 20 } })
	end)

	suite:case("take the margins out of the room for a flex basis of fit-content", function(assert)
		const root = Node.new(
			{ width = 100, height = 20 },
			{ label({ flexBasis = "fit-content", flexShrink = 0, marginLeft = 30 }, "HHHH HHHH") }
		)
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 100, 20 }, { 30, 0, 70, 20 } })
	end)

	suite:case(
		"measure the baseline of an item stretched by its height of stretch as of a definite height",
		function(assert)
			-- The height becomes definite once the item is stretched, which lets its first child take the whole height, and
			-- so makes a new line in the column for the second.
			const root = Node.new({ width = 200, height = "max-content" }, {
				Node.new({
					flexDirection = "column-reverse",
					flexWrap = "wrap",
					alignSelf = "baseline",
					height = "stretch",
					minWidth = "30%",
				}, { Node.new({ flexBasis = "stretch" }), label({}, "H") }),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 200, 10 }, { 0, -2, 60, 10 }, { 0, 0, 25, 10 }, { 25, 0, 35, 10 } })
		end
	)

	suite:case("measure widths in the room of a column that wraps, not of the line", function(assert)
		-- A box that fills whatever room it is measured in, and is 20 wide in content sizes, shows which room that was.
		const function fill(): Node
			const node = Node.new({})
			node:setMeasure(function(knownWidth, _knownHeight, availableWidth)
				return knownWidth or (if type(availableWidth) == "number" then availableWidth else 20), 10
			end)
			return node
		end
		const auto, minContent, maxContent = fill(), fill(), fill()
		minContent:setStyle({ width = "min-content" })
		maxContent:setStyle({ width = "max-content" })
		const root = Node.new(
			{ flexDirection = "column", flexWrap = "wrap", alignItems = "flex-start", width = 50, height = 100 },
			{ Node.new({ width = 80, height = 10 }), auto, minContent, maxContent }
		)
		Flow.computeLayout(root, { rounding = false })
		assert.eq(
			boxesOf(root),
			{ { 0, 0, 50, 100 }, { 0, 0, 80, 10 }, { 0, 10, 50, 10 }, { 0, 20, 20, 10 }, { 0, 30, 20, 10 } }
		)
	end)
end)

test.suite("Flexbox balanced lines", function(suite)
	--- The specification's search, by brute force: for each number of lines and each first item, every end of the first
	--- line. Returns the number of items in each line.
	const function exhaustive(input: { number }, limit: number, gap: number, fewestLines: number): { number }
		const count = #input
		const sums, isZero = {}, {}
		local sum = 0
		for index, size in input do
			const floored = math.max(size, 0)
			sum += floored + gap
			sums[index] = sum
			isZero[index] = floored == 0
		end
		const function length(first: number, last: number): number
			return sums[last] - (if first > 1 then sums[first - 1] else 0) - gap
		end
		const function fits(first: number, last: number): boolean
			-- As in `src/compute/flexbox.luau`: a line may be too long by less than half of 1/64 px.
			return last == first or length(first, last) - limit < 1 / 128
		end
		const function cost(first: number, last: number): number
			return if fits(first, last) then length(first, last) ^ 2 else math.huge
		end

		-- The lines of 9.3 step 5.
		local greedy, first = 0, 1
		while first <= count do
			local last = first
			while last < count and fits(first, last + 1) do
				last += 1
			end
			greedy += 1
			first = last + 1
		end
		const lineCount = math.max(greedy, math.min(fewestLines, count))

		-- `least[lines][first]`: the least sum of squared lengths of the items from `first` on in `lines` lines.
		const least: { { number } } = { {} }
		for start = 1, count do
			least[1][start] = cost(start, count)
		end
		-- Whether a line from `start` to `last` may end before the next item: not if that has size 0 and the line could
		-- take it, with a way to share the rest left.
		const function mayEnd(lines: number, start: number, last: number): boolean
			if not isZero[last + 1] then
				return true
			end
			for glued = last + 1, count - lines + 1 do
				if not fits(start, glued) then
					break
				end
				if least[lines - 1][glued + 1] < math.huge then
					return false
				end
			end
			return true
		end
		for lines = 2, lineCount do
			least[lines] = {}
			for start = 1, count do
				local best = math.huge
				for last = start, count - lines + 1 do
					if cost(start, last) == math.huge then
						break
					end
					if mayEnd(lines, start, last) then
						best = math.min(best, cost(start, last) + least[lines - 1][last + 1])
					end
				end
				least[lines][start] = best
			end
		end

		-- The largest end that adds up to the least sum, line by line.
		const counts: { number } = {}
		local start = 1
		for after = lineCount - 1, 0, -1 do
			const target = least[after + 1][start]
			local last = count - after
			while true do
				if cost(start, last) < math.huge and (after == 0 or mayEnd(after + 1, start, last)) then
					const rest = if after == 0 then 0 else least[after][last + 1]
					if cost(start, last) + rest == target then
						break
					end
				end
				assert(last > start, "no way found")
				last -= 1
			end
			table.insert(counts, last - start + 1)
			start = last + 1
		end
		return counts
	end

	suite:case("match an exhaustive search on random items", function(assert)
		-- A 32-bit xorshift, so that every run tries the same items.
		local state = 0x243F6A88
		const function random(bound: number): number
			state = bit32.bxor(state, bit32.lshift(state, 13))
			state = bit32.bxor(state, bit32.rshift(state, 17))
			state = bit32.bxor(state, bit32.lshift(state, 5))
			return state % bound
		end
		for case = 1, 5000 do
			-- Mostly few items, whose sizes are multiples of 25 so that ties are common, and some more for the halving.
			const count = if case % 20 == 0 then random(60) + 1 else random(15) + 1
			const sizes: { number } = {}
			for index = 1, count do
				const kind = random(8)
				sizes[index] = if kind <= 1 then 0 elseif kind == 2 then -10 else random(8) * 25
			end
			const limit = if random(5) == 0 then math.huge else random(10) * 30
			const gap = random(4) * 5
			const fewestLines = random(count + 1) + 1
			const expected = exhaustive(sizes, limit, gap, fewestLines)
			const actual = Flexbox.balanceSizes(sizes, limit, gap, fewestLines)
			assert.eq(
				actual,
				expected,
				`sizes {table.concat(sizes, ", ")}, limit {limit}, gap {gap}, {fewestLines} lines`
			)
		end
	end)

	suite:case("end lines after items of size 0 where they fit", function(assert)
		-- 70, 0 | 20 has lengths 80 and 20 with the gap, which sum to more squared than 70 | 0, 20 would.
		assert.eq(Flexbox.balanceSizes({ 70, 0, 20 }, 100, 10, 1), { 2, 1 })
		-- Not after an item that does not fit on its own.
		assert.eq(Flexbox.balanceSizes({ 150, 0, 30 }, 100, 0, 1), { 1, 2 })
		-- As far as the number of lines allows.
		assert.eq(Flexbox.balanceSizes({ 70, 0, 0 }, 100, 0, 2), { 2, 1 })
	end)

	--- The left and top of each child of `root` after its layout.
	const function positions(root: Node): { { number } }
		Flow.computeLayout(root)
		const result: { { number } } = {}
		for _, child in root._children do
			table.insert(result, { child.layout.x, child.layout.y })
		end
		return result
	end

	--- Items of the given widths and a height of 10.
	const function itemsOf(widths: { number }): { Node }
		const items: { Node } = {}
		for _, width in widths do
			table.insert(items, Node.new({ width = width, height = 10 }))
		end
		return items
	end

	suite:case("share the items of a row evenly between as many lines as wrapping makes", function(assert)
		-- Wrapping makes 50, 30, 30 | 30. Balancing makes 50, 30 | 30, 30.
		const widths = { 50, 30, 30, 30 }
		assert.eq(
			positions(Node.new({ width = 120, flexWrap = "wrap" }, itemsOf(widths))),
			{ { 0, 0 }, { 50, 0 }, { 80, 0 }, { 0, 10 } }
		)
		assert.eq(
			positions(Node.new({ width = 120, flexWrap = "balance" }, itemsOf(widths))),
			{ { 0, 0 }, { 50, 0 }, { 0, 10 }, { 30, 10 } }
		)
		assert.eq(
			positions(
				Node.new(
					{ width = 120, height = 30, flexWrap = "wrap-reverse balance", alignContent = "flex-start" },
					itemsOf(widths)
				)
			),
			{ { 0, 20 }, { 50, 20 }, { 0, 10 }, { 30, 10 } }
		)
	end)

	suite:case("make at least as many lines as flexLineCount, and no more than there are items", function(assert)
		const balanced = Node.new({ width = 120, flexWrap = "balance", flexLineCount = 3 }, itemsOf({ 20, 20, 20, 20 }))
		assert.eq(positions(balanced), { { 0, 0 }, { 20, 0 }, { 0, 10 }, { 0, 20 } })
		const few = Node.new({ width = 120, flexWrap = "balance", flexLineCount = 5 }, itemsOf({ 20, 20 }))
		assert.eq(positions(few), { { 0, 0 }, { 0, 10 } })
		-- Wrapping without balancing makes only the lines that it needs.
		const wrapped = Node.new({ width = 120, flexWrap = "wrap", flexLineCount = 3 }, itemsOf({ 20, 20, 20, 20 }))
		assert.eq(positions(wrapped), { { 0, 0 }, { 20, 0 }, { 40, 0 }, { 60, 0 } })
	end)

	suite:case("give a row that fits its content the width of its longest balanced line", function(assert)
		const row = Node.new({ flexWrap = "balance", flexLineCount = 2, columnGap = 5 }, itemsOf({ 20, 30, 40, 10 }))
		const root = Node.new({ width = 200, alignItems = "flex-start" }, { row })
		Flow.computeLayout(root)
		-- 20, 30 | 40, 10 are 55 and 55 long with the gaps.
		assert.eq(boxOf(row), { 0, 0, 55, 20 })
	end)

	suite:case("measure items in a share of the cross space wherever lines wrap", function(assert)
		-- (110 - 10) / 2 leaves the text 50 pixels, where it takes two lines, also without balancing. Chrome 156 divides
		-- only where lines balance. Percentages resolve against all 110.
		for _, wrap in { "wrap", "balance" } :: { index<Flow.StyleInput, "flexWrap"> } do
			const style: Flow.StyleInput = {
				flexDirection = "column",
				flexWrap = wrap,
				flexLineCount = 2,
				columnGap = 10,
				width = 110,
				alignItems = "flex-start",
				alignContent = "flex-start",
			}
			const words = label(nil, "HHHH HHHH")
			Flow.computeLayout(Node.new(style, { words }))
			assert.eq(boxOf(words), { 0, 0, 50, 20 }, wrap)
			const half = Node.new({ width = "50%", height = 10 })
			Flow.computeLayout(Node.new(style, { half }))
			assert.eq(boxOf(half), { 0, 0, 55, 10 }, wrap)
		end
		-- Without wrapping, the property does nothing.
		const words = label(nil, "HHHH HHHH")
		Flow.computeLayout(Node.new({
			flexDirection = "column",
			flexLineCount = 2,
			columnGap = 10,
			width = 110,
			alignItems = "flex-start",
		}, { words }))
		assert.eq(boxOf(words), { 0, 0, 80, 10 })
	end)

	suite:case("keep no working arrays for trees that are no longer laid out", function(assert)
		settlePools()
		assert.eq(#Flexbox.balancePool, 0)
		const tree = Node.new({ width = 120, flexWrap = "balance" }, itemsOf({ 50, 30, 30, 30 }))
		Flow.computeLayout(tree)
		assert.eq(#Flexbox.balancePool, 1)
		for _ = 1, 10 do
			Flow.computeLayout(Node.new({ width = 10 }, itemsOf({ 5 })))
		end
		assert.eq(#Flexbox.balancePool, 0)
	end)

	suite:case("drop working arrays that many lines made large, once small containers use them", function(assert)
		settlePools()
		const widths = table.create(40, 5)
		Flow.computeLayout(Node.new({ width = 400, flexWrap = "balance", flexLineCount = 20 }, itemsOf(widths)))
		-- 40 items in 20 lines fill 760 places of one array, though few items.
		const big = Flexbox.balancePool[1]
		assert.eq(big.capacity, 760)
		for _ = 1, 10 do
			Flow.computeLayout(Node.new({ width = 100, flexWrap = "balance" }, itemsOf({ 50, 30, 30, 30 })))
		end
		for _, balance in Flexbox.balancePool do
			assert.that(balance ~= big)
		end
	end)
end)

-- Each expected position is Chrome's, as for the trees in `tests/conformance/trees/order.luau`.
test.suite("Flexbox order", function(suite)
	--- Items of the given main sizes and orders, 10 on the other axis.
	const function itemsOf(isRow: boolean, sizes: { number }, orders: { number }): { Node }
		const items: { Node } = {}
		for index, size in sizes do
			const order = orders[index]
			table.insert(
				items,
				Node.new(
					if isRow
						then { width = size, height = 10, order = order }
						else { width = 10, height = size, order = order }
				)
			)
		end
		return items
	end

	--- The main position of each child after a layout of `root`.
	const function mainPositions(root: Node, isRow: boolean): { number }
		Flow.computeLayout(root)
		const positions: { number } = {}
		for _, child in root._children do
			table.insert(positions, if isRow then child.layout.x else child.layout.y)
		end
		return positions
	end

	suite:case("place items by ascending order in rows and columns", function(assert)
		for _, direction in { "row", "column" } :: { Direction } do
			const isRow = direction == "row"
			const root = Node.new(
				{ flexDirection = direction, width = 100, height = 100 },
				itemsOf(isRow, { 10, 20, 30 }, { 2, 0, 1 })
			)
			assert.eq(mainPositions(root, isRow), { 50, 0, 20 }, direction)
		end
	end)

	suite:case("reverse the order-modified order in reversed directions", function(assert)
		for _, direction in { "row-reverse", "column-reverse" } :: { Direction } do
			const isRow = direction == "row-reverse"
			const root = Node.new(
				{ flexDirection = direction, width = 100, height = 100 },
				itemsOf(isRow, { 10, 20, 30 }, { 2, 0, 1 })
			)
			assert.eq(mainPositions(root, isRow), { 40, 80, 50 }, direction)
		end
	end)

	suite:case("put negative orders before the others", function(assert)
		const root = Node.new({ width = 100 }, itemsOf(true, { 10, 20, 30 }, { 0, 0, -1 }))
		assert.eq(mainPositions(root, true), { 30, 40, 0 })
	end)

	suite:case("keep the order of the children between items of the same order", function(assert)
		const root = Node.new({ width = 100 }, itemsOf(true, { 10, 10, 10, 10, 10 }, { 1, 0, 1, 0, -2 }))
		assert.eq(mainPositions(root, true), { 30, 10, 40, 20, 0 })
	end)

	suite:case("sort many items as a stable sort would", function(assert)
		math.randomseed(7)
		const kinds: { [string]: (index: number) -> number } = {
			random = function()
				return math.random(-5, 5)
			end,
			descending = function(index)
				return -index
			end,
			["one moved"] = function(index)
				return if index == 150 then -1 else 0
			end,
			["runs of three"] = function(index)
				return index % 3
			end,
		}
		for kind, orderOf in kinds do
			const sizes: { number } = {}
			const orders: { number } = {}
			const expected: { number } = {}
			for index = 1, 201 do
				sizes[index] = index
				orders[index] = orderOf(index)
				expected[index] = index
			end
			table.sort(expected, function(a, b)
				return if orders[a] ~= orders[b] then orders[a] < orders[b] else a < b
			end)
			const root = Node.new({ width = 100000 }, itemsOf(true, sizes, orders))
			const positions = mainPositions(root, true)
			local main = 0
			for _, index in expected do
				assert.eq(positions[index], main, `{kind}: item {index}`)
				main += sizes[index]
			end
		end
	end)

	suite:case("break lines in the order-modified order", function(assert)
		-- In the order of the children, 30 | 30, 20. In order, 30, 20 | 30.
		const root = Node.new({ width = 50, flexWrap = "wrap" }, itemsOf(true, { 30, 30, 20 }, { 1, 0, 0 }))
		Flow.computeLayout(root)
		const children = root._children
		assert.eq({ boxOf(children[1]), boxOf(children[2]), boxOf(children[3]) }, {
			{ 0, 10, 30, 10 },
			{ 0, 0, 30, 10 },
			{ 30, 0, 20, 10 },
		})
	end)

	suite:case("take the baseline of a container from its first item in order", function(assert)
		const inner = Node.new(
			{ flexDirection = "column" },
			{ label({ paddingTop = 20 }, "H"), label({ order = -1 }, "H") }
		)
		const beside = label(nil, "H")
		const root = Node.new({ alignItems = "baseline", width = 100 }, { inner, beside })
		Flow.computeLayout(root)
		-- The baseline of the item at the top is 8 below it, as that of `beside` is.
		assert.eq(inner.layout.y, 0)
		assert.eq(beside.layout.y, 0)
	end)

	suite:case("give auto margins to items in their order", function(assert)
		const first = Node.new({ width = 10, height = 10, marginRight = "auto" })
		const last = Node.new({ width = 10, height = 10, order = -1 })
		const root = Node.new({ width = 100 }, { first, last })
		Flow.computeLayout(root)
		assert.eq(last.layout.x, 0)
		assert.eq(first.layout.x, 10)
	end)

	suite:case("leave out-of-flow and hidden children out of the order", function(assert)
		const box = Node.new({ position = "absolute", width = 5, height = 5, order = -5 })
		const hidden = Node.new({ display = "none", width = 5, order = -5 })
		const item = Node.new({ width = 10, height = 10, order = 3 })
		const other = Node.new({ width = 10, height = 10 })
		const root = Node.new(
			{ position = "relative", width = 100, justifyContent = "flex-end" },
			{ box, hidden, item, other }
		)
		Flow.computeLayout(root)
		assert.eq(boxOf(box), { 95, 0, 5, 5 })
		assert.eq(boxOf(other), { 80, 0, 10, 10 })
		assert.eq(boxOf(item), { 90, 0, 10, 10 })
	end)

	suite:case("keep no nodes in the pooled arrays after sorting", function(assert)
		Flow.computeLayout(Node.new({ width = 100 }, itemsOf(true, { 10, 20, 30, 40 }, { 3, -1, 2, 0 })))
		for _, items in Flexbox.pool do
			assert.eq(next(items.nodes), nil)
			assert.eq(next(items.sorting), nil)
		end
	end)

	suite:case("lay out the parent again when only the order of a child changes", function(assert)
		const items = itemsOf(true, { 10, 20, 30 }, {})
		const root = Node.new({ width = 100 }, items)
		assert.eq(mainPositions(root, true), { 0, 10, 30 })
		items[3]:setStyle({ width = 30, height = 10, order = -1 })
		assert.that(root:isDirty())
		assert.eq(mainPositions(root, true), { 30, 40, 0 })
		items[3]:setStyle({ width = 30, height = 10 })
		assert.eq(mainPositions(root, true), { 0, 10, 30 })
	end)

	suite:case("lay out items of one order as if they had none, to the last bit", function(assert)
		const function build(order: number?): Node
			const children: { Node } = {}
			for index = 1, 9 do
				table.insert(
					children,
					Node.new({
						order = order,
						flexGrow = index % 3,
						flexBasis = `{index * 7.3}%`,
						margin = index * 0.37,
						alignSelf = if index % 4 == 0 then "baseline" else "auto",
					}, { label({ padding = index * 0.13 }, string.rep("H ", index)) })
				)
			end
			return Node.new(
				{ width = 333.3, flexWrap = "wrap", gap = 1.7, alignItems = "center", justifyContent = "space-around" },
				children
			)
		end
		const plain, ordered = build(nil), build(4)
		Flow.computeLayout(plain, { rounding = false })
		Flow.computeLayout(ordered, { rounding = false })
		assert.eq(boxesOf(ordered), boxesOf(plain))
	end)
end)

test.suite("The scroll size of a flex container", function(suite)
	--- The scroll width and height of a box of 100 by 100 around `child`.
	const function scrollSize(overflow: "visible" | "hidden", child: Flow.Node): { number }
		const box = Node.new({ width = 100, height = 100, overflow = overflow, alignItems = "flex-start" }, { child })
		Flow.computeLayout(box)
		return { box.layout.scrollWidth, box.layout.scrollHeight }
	end

	-- All numbers are those of Chrome, WebKit and Gecko, which agree on them.
	suite:case("leaves out an item without an area, unless something sticks out of it", function(assert)
		const style: Flow.StyleInput = { width = 150, height = 0, flexShrink = 0, alignItems = "flex-start" }
		assert.eq(scrollSize("visible", Node.new(style)), { 100, 100 })
		assert.eq(scrollSize("visible", Node.new(style, { Node.new({ width = 10, height = 10 }) })), { 150, 100 })
	end)

	suite:case("counts the margin area of an item where it was before its relative offset", function(assert)
		const empty = Node.new({ width = 50, height = 0, position = "relative", top = 150 })
		assert.eq(scrollSize("hidden", empty), { 100, 100 })
		const moved = Node.new({
			width = 50,
			height = 10,
			flexShrink = 0,
			position = "relative",
			left = -20,
			marginRight = 60,
		})
		assert.eq(scrollSize("hidden", moved), { 110, 100 })
	end)

	suite:case("counts the padding after an item only where it was before its relative offset", function(assert)
		const function moved(marginRight: number, paddingRight: number, width: number): { number }
			const item = Node.new({
				width = width,
				height = 10,
				flexShrink = 0,
				position = "relative",
				left = 20,
				marginRight = marginRight,
			})
			const box = Node.new(
				{ width = 100, height = 100, overflow = "hidden", paddingRight = paddingRight },
				{ item }
			)
			Flow.computeLayout(box)
			return { box.layout.scrollWidth, box.layout.scrollHeight }
		end
		assert.eq(moved(0, 10, 90), { 110, 100 })
		assert.eq(moved(-7, 10, 110), { 130, 100 })
	end)

	-- Chrome, WebKit and Gecko.
	suite:case("leaves out an item without an area in a container without one", function(assert)
		const function sizeOf(style: Flow.StyleInput, child: Flow.StyleInput): { number }
			const box = Node.new(style, { Node.new(child) })
			Flow.computeLayout(Node.new({ alignItems = "flex-start" }, { box }))
			return { box.layout.scrollWidth, box.layout.scrollHeight }
		end
		assert.eq(sizeOf({ width = 0, height = 40, overflow = "hidden" }, { height = 60 }), { 0, 40 })
		assert.eq(sizeOf({ width = 10, overflow = "hidden" }, { minWidth = 120 }), { 10, 0 })
	end)

	-- Chrome, WebKit and Gecko.
	suite:case("counts an item without an area where its margin gives the container one", function(assert)
		const item = Node.new({ width = 0, height = 60, flexShrink = 0, marginLeft = 6 })
		const box = Node.new({ width = 0, height = 40, flexDirection = "row-reverse", overflow = "hidden" }, { item })
		Flow.computeLayout(box)
		assert.eq({ box.layout.scrollWidth, box.layout.scrollHeight }, { 6, 60 })
	end)

	-- Chrome and WebKit.
	suite:case("leaves out what sticks out of an item entirely before the corner", function(assert)
		const content = Node.new({ width = 10, height = 170, flexShrink = 0, marginLeft = -10 })
		assert.eq(scrollSize("hidden", Node.new({ width = 0, height = 160 }, { content })), { 100, 160 })
		-- Gecko counts what ends at the corner.
		const above = Node.new({ width = 170, height = 10, flexShrink = 0, marginTop = -10 })
		assert.eq(scrollSize("hidden", Node.new({ width = 5, height = 0 }, { above })), { 100, 100 })
		-- Chrome. WebKit and Gecko count it below a reversed column.
		const below = Node.new({ width = 170, height = 10, flexShrink = 0 })
		const reversed = Node.new({
			width = 100,
			height = 100,
			flexDirection = "column-reverse",
			alignItems = "flex-start",
			overflow = "hidden",
		}, { Node.new({ width = 5, height = 0 }, { below }) })
		Flow.computeLayout(reversed)
		assert.eq({ reversed.layout.scrollWidth, reversed.layout.scrollHeight }, { 100, 100 })
	end)

	-- Chrome and WebKit. Gecko does not count an item without an area at all.
	suite:case("ends the margin area of an item without an area where a negative margin puts it", function(assert)
		const empty = Node.new({ width = 130, height = 0, flexShrink = 0, marginRight = -20 })
		assert.eq(scrollSize("hidden", empty), { 110, 100 })
	end)

	suite:case("counts the margins of a relative item where its offset puts them, too", function(assert)
		-- WebKit and Gecko. Chrome counts them only where the item was.
		const right =
			Node.new({ width = 90, height = 10, flexShrink = 0, position = "relative", left = 20, marginRight = 7 })
		assert.eq(scrollSize("hidden", right), { 117, 100 })
		-- Gecko, which treats both sides alike.
		const left =
			Node.new({ width = 90, height = 10, flexShrink = 0, position = "relative", right = 20, marginLeft = 7 })
		const reversed = Node.new(
			{ width = 100, height = 100, flexDirection = "row-reverse", overflow = "hidden" },
			{ left }
		)
		Flow.computeLayout(reversed)
		assert.eq({ reversed.layout.scrollWidth, reversed.layout.scrollHeight }, { 117, 100 })
	end)

	suite:case("counts a relative item where it was, also without margins", function(assert)
		-- Gecko. Chrome and WebKit count only the box here, which its offset puts inside the container.
		const item = Node.new({ width = 200, height = 10, flexShrink = 0, position = "relative", left = -150 })
		assert.eq(scrollSize("visible", item), { 200, 100 })
	end)

	suite:case("counts the margins of every item, also next to a relative one", function(assert)
		for _, direction in { "ltr", "rtl" } :: { "ltr" | "rtl" } do
			const wide = Node.new({
				width = 30,
				height = 10,
				marginLeft = if direction == "rtl" then 90 else 0,
				marginRight = if direction == "ltr" then 90 else 0,
			})
			const moved = Node.new({ width = 10, height = 10, position = "relative", left = 1 })
			const box = Node.new({
				width = 100,
				height = 100,
				direction = direction,
				flexDirection = "column",
				alignItems = "flex-start",
				overflow = "hidden",
			}, { wide, moved })
			Flow.computeLayout(box)
			assert.eq({ box.layout.scrollWidth, box.layout.scrollHeight }, { 120, 100 })
		end
	end)

	suite:case("leaves out the margins of items further down", function(assert)
		for _, overflow in { "visible", "hidden" } :: { "visible" | "hidden" } do
			const item = Node.new({ width = 40, height = 10, flexShrink = 0, marginRight = 100 })
			const inner = Node.new({ width = 50, height = 50, flexShrink = 0 }, { item })
			assert.eq(scrollSize(overflow, inner), { 100, 100 })
		end
	end)

	-- Chrome and WebKit. Gecko was only seen with scrollbars that take no room.
	suite:case("leaves out padding that a scrollbar leaves no room for", function(assert)
		const child = Node.new({ position = "absolute", width = 5, height = 5 })
		const box = Node.new(
			{ width = 30, height = 30, paddingLeft = 20, paddingRight = 10, overflow = "scroll", scrollbarWidth = 15 },
			{ child }
		)
		Flow.computeLayout(box)
		assert.eq({ box.layout.scrollWidth, box.layout.scrollHeight }, { 15, 15 })
	end)

	suite:case("leaves out the scrollbar of a reversed right-to-left row", function(assert)
		const box = Node.new({
			width = 60,
			height = 50,
			direction = "rtl",
			flexDirection = "row-reverse",
			overflow = "scroll",
			scrollbarWidth = 15,
		}, { Node.new({ width = 10, height = 10 }) })
		Flow.computeLayout(box)
		assert.eq({ box.layout.scrollWidth, box.layout.scrollHeight }, { 45, 35 })
	end)

	suite:case("counts what sticks out of an absolute box without an area", function(assert)
		const content = Node.new({ width = 10, height = 10, flexShrink = 0, marginLeft = -140 })
		const empty = Node.new({ position = "absolute", left = 150, width = 0, height = 0 }, { content })
		const around = Node.new({ position = "relative", width = 20, height = 20 }, { empty })
		assert.eq(scrollSize("visible", around), { 150, 100 })
	end)
end)

test.suite("Flex containers with negative margins", function(suite)
	-- Chrome and WebKit.
	suite:case("keep the room of their scrollbars and padding", function(assert)
		for _, flexDirection in { "row", "column" } :: { "row" | "column" } do
			const item = Node.new({ width = 20, height = 20, flexShrink = 0, marginRight = -30, marginBottom = -30 })
			const box = Node.new(
				{ flexDirection = flexDirection, overflow = "scroll", scrollbarWidth = 15, padding = 3 },
				{ item }
			)
			Flow.computeLayout(Node.new({ alignItems = "flex-start" }, { box }))
			assert.eq({ box.layout.width, box.layout.height }, { 21, 21 })
		end
	end)
end)

test.suite("Flex items with an aspect ratio", function(suite)
	-- Chrome, WebKit and Gecko.
	suite:case("shrink from the width that a stretched height gives, whatever their maximum width", function(assert)
		const item = Node.new({ aspectRatio = 2, maxWidth = 50, minWidth = 0 })
		const other = Node.new({ width = 30 })
		Flow.computeLayout(Node.new({ width = 60, height = 40 }, { item, other }), { rounding = false })
		-- 50 at most, from a base of 80. Together with the 30 of the other item, that is 50 too much.
		assert.that(math.abs(item.layout.width - 480 / 11) < 1 / 64, `{item.layout.width}`)
	end)

	-- Chrome and Gecko. In WebKit the minimum passes through the ratio to the height, and both are 20 high.
	suite:case("stretch to a height that their minimum width does not raise", function(assert)
		const item = Node.new({ aspectRatio = 0.5, minWidth = 10 })
		const row = Node.new({ aspectRatio = 2 }, { item })
		Flow.computeLayout(row)
		assert.eq({ row.layout.width, row.layout.height }, { 10, 5 })
		assert.eq({ item.layout.width, item.layout.height }, { 10, 5 })
	end)

	--- The width of an item in a column of the given size.
	const function stretchedWidth(
		width: number,
		item: Flow.StyleInput,
		height: number?,
		flexWrap: index<Flow.StyleInput, "flexWrap">
	): number
		const node = Node.new(item)
		const column = Node.new(
			{ flexDirection = "column", width = width, height = height, flexWrap = flexWrap },
			{ node }
		)
		Flow.computeLayout(Node.new({ alignItems = "flex-start" }, { column }), { width = 400, height = 400 })
		return node.layout.width
	end

	-- WebKit and Gecko. In Chrome the items are as wide as the column.
	suite:case("stretch in a column within the limits of their height", function(assert)
		assert.eq(stretchedWidth(30, { aspectRatio = 10, minHeight = 20 }), 200)
		assert.eq(stretchedWidth(200, { aspectRatio = 2, maxHeight = 20 }), 40)
		-- A minimum wins over a maximum, also where the width has a minimum of its own.
		assert.eq(stretchedWidth(200, { aspectRatio = 2, minHeight = 30, maxHeight = 20 }), 60)
		assert.eq(stretchedWidth(200, { aspectRatio = 2, minHeight = 30, maxHeight = 20, minWidth = 10 }), 60)
		-- With a height in the style, whether the limits change it or not.
		assert.eq(stretchedWidth(30, { aspectRatio = 10, height = 10, minHeight = 20 }), 200)
		assert.eq(stretchedWidth(200, { aspectRatio = 2, height = 10, maxHeight = 20 }), 40)
		assert.eq(stretchedWidth(200, { aspectRatio = 2, flexBasis = 5, maxHeight = 20 }), 40)
		-- Percentages count if they resolve.
		assert.eq(stretchedWidth(200, { aspectRatio = 2, maxHeight = "20%" }, 100), 40)
		assert.eq(stretchedWidth(200, { aspectRatio = 2, maxHeight = "20%" }), 200)
	end)

	-- WebKit and Gecko. In Chrome the items are as wide as the column.
	suite:case("count padding and border in the limits of their height", function(assert)
		assert.eq(
			stretchedWidth(30, { aspectRatio = 2, boxSizing = "content-box", padding = 3, border = 2, minHeight = 20 }),
			50
		)
		assert.eq(
			stretchedWidth(200, { aspectRatio = 2, boxSizing = "content-box", padding = 3, border = 2, maxHeight = 20 }),
			50
		)
		assert.eq(stretchedWidth(200, { aspectRatio = 2, maxHeight = 10, paddingTop = 30 }), 60)
		assert.eq(stretchedWidth(30, { aspectRatio = 2, minHeight = 20, paddingTop = 30 }), 60)
		-- The height counts the padding at the top and bottom, and the width that on the left and right.
		const function uneven(minHeight: number?, maxHeight: number?): Flow.StyleInput
			return {
				aspectRatio = 2,
				boxSizing = "content-box",
				paddingTop = 10,
				paddingLeft = 7,
				borderBottom = 2,
				minHeight = minHeight,
				maxHeight = maxHeight,
			}
		end
		assert.eq(stretchedWidth(30, uneven(20)), 47)
		assert.eq(stretchedWidth(200, uneven(nil, 20)), 47)
	end)

	-- Chrome and Gecko. WebKit makes the item 60 wide.
	suite:case("ignore the ratio of a minimum height in a column that does not resolve", function(assert)
		assert.eq(stretchedWidth(30, { aspectRatio = 2, minHeight = "20%", paddingTop = 30 }), 30)
	end)

	suite:case("stretch in a column within limits of their width alone", function(assert)
		-- WebKit and Gecko: a limit that comes through the ratio stays within those of the width.
		assert.eq(stretchedWidth(30, { aspectRatio = 10, minHeight = 20, maxWidth = 80 }), 80)
		assert.eq(stretchedWidth(200, { aspectRatio = 2, maxHeight = 20, minWidth = 80 }), 80)
		-- Chrome and WebKit: it does not replace one of the same kind.
		assert.eq(stretchedWidth(30, { aspectRatio = 10, minHeight = 20, minWidth = 40 }), 40)
		assert.eq(stretchedWidth(200, { aspectRatio = 2, maxHeight = 20, maxWidth = 100 }), 100)
	end)

	-- Gecko. Chrome makes the items as wide as the column, and WebKit passes their used height through the ratio.
	suite:case("stretch in a column within their minimum height where they are higher", function(assert)
		const grown: Flow.StyleInput = { aspectRatio = 10, minHeight = 20, flexGrow = 1 }
		assert.eq(stretchedWidth(30, grown, 20), 200)
		assert.eq(stretchedWidth(30, grown, 21), 200)
		assert.eq(stretchedWidth(30, grown, 60), 200)
		assert.eq(stretchedWidth(30, { aspectRatio = 10, height = 30, minHeight = 20 }), 200)
	end)

	suite:case("fill their line in a column despite the limits of their height", function(assert)
		-- Chrome and Gecko. WebKit makes the item 40 wide.
		assert.eq(stretchedWidth(200, { aspectRatio = 2, flexBasis = 30, maxHeight = 20 }, nil, "wrap"), 200)
		-- Chrome. WebKit and Gecko make the item 40 wide.
		assert.eq(stretchedWidth(200, { aspectRatio = 2, width = "stretch", maxHeight = 20 }), 200)
	end)

	-- WebKit and Gecko.
	suite:case("are placed by the width that the limits of their height give", function(assert)
		const item = Node.new({ aspectRatio = 2, maxHeight = 20, marginLeft = 4, marginRight = 6 })
		Flow.computeLayout(Node.new({ direction = "rtl", flexDirection = "column", width = 200 }, { item }))
		assert.eq({ item.layout.x, item.layout.width }, { 154, 40 })
	end)

	-- WebKit and Gecko. Chrome gives the item the width that the ratio gives from its height.
	suite:case("keep a content width in a column where they shrink", function(assert)
		const item = label({ aspectRatio = 1, width = "max-content", minHeight = 0 }, "HHHHH")
		Flow.computeLayout(Node.new({ flexDirection = "column", width = 200, height = 20 }, { item }))
		assert.eq({ item.layout.width, item.layout.height }, { 50, 20 })
	end)
end)
