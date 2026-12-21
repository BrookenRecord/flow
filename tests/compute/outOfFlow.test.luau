const Contract = require("../../src/compute/contract")
const Flow = require("../../src")
const compute = require("../support/compute")
const test = require("@std/test")
const text = require("../support/text")

const Node = Flow.Node

type Node = Flow.Node

const UNROUNDED: Flow.LayoutOptions = { rounding = false }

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

test.suite("Out-of-flow boxes", function(suite)
	suite:case("are placed in the padding box of the nearest positioned ancestor", function(assert)
		const box = Node.new({ position = "absolute", left = "10%", top = "10%", width = "50%", height = "50%" })
		const middle = Node.new({ margin = 7, padding = 3 }, { box })
		const root = Node.new(
			{ position = "relative", width = 204, height = 104, border = 2, padding = 30 },
			{ middle }
		)
		Flow.computeLayout(root)
		-- The padding box is 200 by 100 and starts 2 pixels in. The middle node starts at 39.
		assert.eq(boxOf(box), { 22 - 39, 12 - 39, 100, 50 })
	end)

	suite:case("take their static position from the alignment of their parent", function(assert)
		const box = Node.new({ position = "absolute", width = 10, height = 10 })
		const parent = Node.new(
			{ width = 100, height = 100, padding = 5, justifyContent = "center", alignItems = "flex-end" },
			{ box }
		)
		const root = Node.new({ position = "relative" }, { parent })
		Flow.computeLayout(root)
		assert.eq(boxOf(box), { 45, 85, 10, 10 })

		parent:setStyle({ width = 100, height = 100, flexDirection = "column-reverse", alignItems = "center" })
		Flow.computeLayout(root)
		assert.eq(boxOf(box), { 45, 90, 10, 10 })
	end)

	suite:case("align themselves safely only where asked to", function(assert)
		const alignments: { index<Flow.StyleInput, "alignSelf"> } = { "safe end", "unsafe end", "end" }
		const expected = { 0, -50, -50 }
		for index, alignSelf in alignments do
			const box = Node.new({ position = "absolute", width = 10, height = 150, alignSelf = alignSelf })
			const root = Node.new({ position = "relative", width = 100, height = 100 }, { box })
			Flow.computeLayout(root)
			assert.eq(box.layout.y, expected[index], alignSelf)
		end
	end)

	suite:case("follow insets, auto margins and stretching", function(assert)
		const root = Node.new({ position = "relative", width = 100, height = 60 })
		const function place(style: Flow.StyleInput): { number }
			const box = Node.new(style)
			root:setChildren({ box })
			Flow.computeLayout(root)
			return boxOf(box)
		end
		const absolute: Flow.StyleInput = { position = "absolute" }
		assert.eq(place({ position = "absolute", right = 5, bottom = 0, width = 10, height = 10 }), { 85, 50, 10, 10 })
		assert.eq(place({ position = "absolute", left = 5, right = 15, top = 1, bottom = 2 }), { 5, 1, 80, 57 })
		assert.eq(
			place({ position = "absolute", inset = 0, width = 20, height = 10, margin = "auto" }),
			{ 40, 25, 20, 10 }
		)
		assert.eq(place({ position = "absolute", inset = 0, height = 10, alignSelf = "center" }), { 0, 25, 100, 10 })
		assert.eq(place(absolute), { 0, 0, 0, 0 })
	end)

	suite:case("start on the right in a right-to-left containing block", function(assert)
		const root = Node.new({ position = "relative", direction = "rtl", width = 100, height = 60 })
		const function place(style: Flow.StyleInput): { number }
			const box = Node.new(style)
			root:setChildren({ box })
			Flow.computeLayout(root)
			return boxOf(box)
		end
		assert.eq(place({ position = "absolute", width = 10, height = 10 }), { 90, 0, 10, 10 })
		assert.eq(place({ position = "absolute", right = 5, width = 10, height = 10 }), { 85, 0, 10, 10 })
		-- Auto margins that are too small make the box overflow at the end of the line, which is the left.
		assert.eq(
			place({
				position = "absolute",
				left = 0,
				right = 0,
				width = 120,
				height = 10,
				marginLeft = "auto",
				marginRight = "auto",
			}),
			{ -20, 0, 120, 10 }
		)
	end)

	suite:case("size their content within their containing block", function(assert)
		const box = label({ position = "absolute", left = 30 }, "HHH HHH HHH")
		const root = Node.new({ position = "relative", width = 100, height = 60 }, { box })
		Flow.computeLayout(root)
		assert.eq(boxOf(box), { 30, 0, 70, 20 })
	end)

	suite:case("get their height at the width that they get", function(assert)
		-- The item with a percentage takes room from the text only once the width is known, as in Chrome.
		const box = Node.new({ position = "absolute" }, { label(nil, "H H H H H"), Node.new({ width = "33%" }) })
		Flow.computeLayout(Node.new({ position = "relative", width = 333 }, { box }))
		assert.eq(box.layout.height, 20)
	end)

	suite:case("are placed by their own containing block at every level", function(assert)
		local box = Node.new({ position = "absolute", left = 1, top = 2, width = 5, height = 5 })
		const chain = { box }
		for _ = 1, 4 do
			box = Node.new({ position = "absolute", left = 1, top = 2, border = 1, padding = 3 }, { box })
			table.insert(chain, box)
		end
		const root = Node.new({ position = "relative", width = 100, height = 100 }, { box })
		Flow.computeLayout(root)
		for index, node in chain do
			-- Each box is inside the border of its parent, but not its padding.
			const inset = if index == #chain then 0 else 1
			assert.eq({ node.layout.x, node.layout.y }, { 1 + inset, 2 + inset }, `level {index}`)
		end
		root:setStyle({ position = "relative", width = 80, height = 100 })
		Flow.computeLayout(root)
		const fresh = copy(root)
		Flow.computeLayout(fresh)
		assert.eq(boxesOf(root), boxesOf(fresh))
	end)

	suite:case("that are fixed belong to the window, whatever is positioned above them", function(assert)
		const box = Node.new({ position = "fixed", left = "10%", top = 4, width = 5, height = 5 })
		const relative = Node.new({ position = "relative", margin = 10, width = 50, height = 50 }, { box })
		const root = Node.new({ position = "relative", padding = 5, width = 100, height = 100 }, { relative })
		Flow.computeLayout(root, { width = 200, height = 150 })
		assert.eq(boxOf(box), { 20 - 15, 4 - 15, 5, 5 })
		-- Without a window, the padding box of the root takes its place.
		Flow.computeLayout(root)
		assert.eq(boxOf(box), { 10 - 15, 4 - 15, 5, 5 })
	end)

	suite:case("without a positioned ancestor belong to the window", function(assert)
		const box = Node.new({ position = "absolute", right = 0, bottom = 0, width = 5, height = 5 })
		const root = Node.new({ margin = 10, width = 50, height = 50 }, { Node.new({ padding = 2 }, { box }) })
		Flow.computeLayout(root, { width = 200, height = 150 })
		-- The window is measured from the corner of the space for the tree, outside the root's margin.
		assert.eq(boxOf(box), { 195 - 10, 145 - 10, 5, 5 })
	end)

	suite:case("include a root that is out of flow, in a known window", function(assert)
		const root = Node.new({ position = "absolute", right = 10, bottom = 10, width = 50, height = 20 })
		Flow.computeLayout(root, { width = 200, height = 100 })
		assert.eq(boxOf(root), { 140, 70, 50, 20 })
		Flow.computeLayout(root, { width = 200 })
		assert.eq(boxOf(root), { 0, 0, 50, 20 })
	end)

	suite:case("follow the root when it moves in a window that keeps its key", function(assert)
		-- Both windows are 80 wide in 32 bits, so the root comes from the cache, but its right edge is not as far in 64.
		const box = Node.new({ position = "absolute", width = 60, height = 10 })
		const root = Node.new({ direction = "rtl", width = 26.4 }, { box })
		Flow.computeLayout(root, { width = 80.00000001, height = 50, rounding = false })
		Flow.computeLayout(root, { width = 80, height = 50, rounding = false })
		const fresh = copy(root)
		Flow.computeLayout(fresh, { width = 80, height = 50, rounding = false })
		assert.eq(boxesOf(root), boxesOf(fresh))
	end)

	suite:case("move when only their containing block changes", function(assert)
		const box = Node.new({ position = "absolute", bottom = 0, width = 10, height = 10 })
		const inner = Node.new({ width = 20, height = 20 }, { box })
		const middle = Node.new({ width = 30, height = 30 }, { inner })
		const root = Node.new({ position = "relative", width = 50, height = 100 }, { middle })
		Flow.computeLayout(root)
		Flow.computeLayout(root)
		assert.eq(box.layout.y, 90)
		-- Nothing changes for the nodes in between, which the cache could answer for.
		root:setStyle({ position = "relative", width = 50, height = 80 })
		Flow.computeLayout(root)
		assert.eq(box.layout.y, 70)
		Flow.computeLayout(root, UNROUNDED)
		assert.eq(box.layout.y, 70)
	end)

	suite:case("change their containing block with the position of an ancestor", function(assert)
		const box = Node.new({ position = "absolute", left = 0, top = 0, width = 5, height = 5 })
		const middle = Node.new({ marginLeft = 20, width = 50, height = 50 }, { box })
		const root = Node.new({ padding = 10, width = 100, height = 100 }, { middle })
		const positions: { index<Flow.StyleInput, "position"> } = { "static", "relative", "static", "sticky" }
		for _, position in positions do
			middle:setStyle({ position = position, marginLeft = 20, width = 50, height = 50 })
			Flow.computeLayout(root)
			const expected = if position == "static" then { -30, -10 } else { 0, 0 }
			assert.eq({ box.layout.x, box.layout.y }, expected, position)
		end
	end)

	suite:case("move to another tree", function(assert)
		const box = Node.new({ position = "absolute", right = 0, width = 10, height = 10 })
		const middle = Node.new({ width = 30, height = 30 }, { box })
		const first = Node.new({ position = "relative", width = 100, height = 100 }, { middle })
		Flow.computeLayout(first)
		assert.eq(box.layout.x, 90)
		const second = Node.new({ position = "relative", width = 60, height = 60 }, { Node.new() })
		second._children[1]:insertChild(box)
		Flow.computeLayout(second)
		Flow.computeLayout(first)
		assert.eq(box.layout.x, 50)
		assert.eq(first._outOfFlow == nil or #first._outOfFlow == 0, true)
	end)

	suite:case("leave the size and baseline of their parent alone", function(assert)
		const function tree(withBox: boolean): Node
			const children = { label({ paddingTop = 5 }, "HH") }
			if withBox then
				table.insert(children, 1, label({ position = "absolute", top = 40, width = 300 }, "H"))
			end
			return Node.new({ alignItems = "baseline", padding = 1 }, children)
		end
		for _, request in { "measureWidth", "measureHeight", "measureBoth", "measureBaseline" } :: { Contract.Request } do
			const with, without = tree(true), tree(false)
			assert.eq(
				compute(with, request, false, nil, nil, true, nil, nil, 50, 80),
				compute(without, request, false, nil, nil, true, nil, nil, 50, 80),
				request
			)
		end
		const with, without = tree(true), tree(false)
		Flow.computeLayout(with)
		Flow.computeLayout(without)
		assert.eq(boxOf(with), boxOf(without))
		assert.eq(with._baseline, 14)
	end)

	suite:case("are not written by measurements", function(assert)
		-- Each fits on one line when it is placed, but not in the room that the measurements give.
		const box = label({ position = "absolute", left = 5, top = 5 }, "H H H H")
		const deeper = label({ position = "absolute", right = 0 }, "H H")
		const root = Node.new(
			{ position = "relative", width = 100, height = 100, padding = 2 },
			{ box, Node.new({ padding = 1 }, { deeper }) }
		)
		Flow.computeLayout(root, { width = 100, height = 100 })
		const function fields(): { vector }
			const result: { vector } = {}
			for _, node in { box, deeper } do
				for _, value in { node._size, node._position, node._marginStart, node._overflowEnd } do
					table.insert(result, value)
				end
			end
			return result
		end
		const before = fields()
		for _, request in { "measureWidth", "measureHeight", "measureBoth", "measureBaseline" } :: { Contract.Request } do
			compute(root, request, true, nil, nil, true, nil, nil, 7, math.huge)
			assert.eq(fields(), before, request)
		end
	end)

	suite:case("are zeroed and not placed while hidden", function(assert)
		const box = Node.new({ position = "absolute", left = 5, top = 5, width = 10, height = 10 })
		const parent = Node.new({ padding = 1 }, { box })
		const root = Node.new({ position = "relative", width = 50, height = 50 }, { parent })
		Flow.computeLayout(root)
		assert.eq(boxOf(box), { 5, 5, 10, 10 })
		parent:setStyle({ display = "none", padding = 1 })
		Flow.computeLayout(root)
		assert.eq(boxOf(box), { 0, 0, 0, 0 })
		-- A hidden node keeps no boxes that its ancestors could find.
		assert.eq(#(parent._outOfFlow :: { Node }), 0)
		parent:setStyle({ padding = 1 })
		Flow.computeLayout(root)
		assert.eq(boxOf(box), { 5, 5, 10, 10 })
		box:setStyle({ display = "none", position = "absolute", left = 5 })
		Flow.computeLayout(root)
		assert.eq(boxOf(box), { 0, 0, 0, 0 })
	end)

	suite:case("count towards the overflow of their containing block as children in flow do", function(assert)
		for _, style in
			{
				{ position = "relative", width = 50, height = 50 },
				{ position = "relative", width = 50, height = 50, direction = "rtl" },
				{ position = "relative", width = 50, height = 50, overflow = "scroll", scrollbarWidth = 4 },
				{ position = "relative", width = 50, height = 50, overflow = "hidden", direction = "rtl", border = 2 },
				{
					position = "relative",
					width = 50,
					height = 50,
					overflow = "scroll",
					flexDirection = "column-reverse",
				},
			} :: { Flow.StyleInput }
		do
			const function tree(childStyle: Flow.StyleInput): Node
				const inner = Node.new({ width = 5, height = 90, marginLeft = -20 })
				return Node.new(style, { Node.new(childStyle, { inner }) })
			end
			const inFlow = tree({ width = 80, height = 10, flexShrink = 0 })
			Flow.computeLayout(inFlow, UNROUNDED)
			-- The same place for a box out of flow, whose insets are measured from the padding box.
			const scrollbar = inFlow._scrollbarSize
			const areaStart = inFlow._borderStart
				+ vector.create(if style.direction == "rtl" then scrollbar.x else 0, 0)
			const inset = inFlow._children[1]._position - areaStart
			const outOfFlow = tree({ position = "absolute", left = inset.x, top = inset.y, width = 80, height = 10 })
			Flow.computeLayout(outOfFlow, UNROUNDED)
			assert.eq(outOfFlow._children[1]._position, inFlow._children[1]._position)
			assert.eq(
				{ outOfFlow._overflowStart, outOfFlow._overflowEnd },
				{ inFlow._overflowStart, inFlow._overflowEnd },
				`{style.direction} {style.overflow} {style.flexDirection}`
			)
		end
	end)

	suite:case("allocate nothing when laid out again", function(assert)
		const box = label({ position = "absolute", right = 0 }, "HH")
		const fixed = label({ position = "fixed", bottom = 0 }, "H")
		const root = Node.new({ width = 100 }, { Node.new({ padding = 1 }, { box, Node.new({}, { fixed }) }) })
		const options: { Flow.LayoutOptions } = {}
		for width = 100, 120 do
			table.insert(options, { width = width, height = 200 })
		end
		for _, option in options do
			Flow.computeLayout(root, option)
		end
		const before = gcinfo()
		for _ = 1, 3 do
			for _, option in options do
				Flow.computeLayout(root, option)
			end
		end
		assert.eq(gcinfo() - before, 0)
	end)
end)
