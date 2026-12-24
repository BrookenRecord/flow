const Contract = require("../../src/compute/contract")
const Dispatch = require("../../src/compute/dispatch")
const Flow = require("../../src")
const compute = require("../support/compute")
const flexbox = require("../../src/compute/flexbox").compute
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
	-- Some cases wrap the algorithm for flex containers. This puts it back also when a layout in between raises.
	suite:afterEach(function()
		Dispatch.algorithms.flex = flexbox
	end)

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

	suite:case("take a size from the aspect ratio that the content can grow", function(assert)
		-- Chrome's results for a `<div>` with the same style and Ahem text.
		const function sized(style: Flow.StyleInput, words: string): { number }
			const box = label(style, words)
			Flow.computeLayout(Node.new({ position = "relative", width = 200, height = 200 }, { box }), UNROUNDED)
			return { box.layout.width, box.layout.height }
		end
		assert.eq(sized({ position = "absolute", aspectRatio = 2 }, "HHH"), { 30, 15 })
		assert.eq(sized({ position = "absolute", aspectRatio = 2, maxWidth = 20 }, "HH HH HH"), { 20, 30 })
		assert.eq(sized({ position = "absolute", aspectRatio = 2, width = 40 }, "HH HH HH HH HH HH"), { 40, 30 })
		-- Insets that stretch one side give the other through the ratio, also past the containing block.
		assert.eq(sized({ position = "absolute", aspectRatio = 2, left = 0, right = 0 }, "H"), { 200, 100 })
		assert.eq(sized({ position = "absolute", aspectRatio = 2, top = 0, bottom = 0 }, "H"), { 400, 200 })
		-- With a definite height, the content can widen the box, but not past a width of its own (CSS Sizing 4, 4.2).
		-- Chrome 156 makes the second box 60 wide.
		assert.eq(sized({ position = "absolute", aspectRatio = 1, height = 10 }, "HHHHHH"), { 60, 10 })
		assert.eq(sized({ position = "absolute", aspectRatio = 1, width = 30, height = 10 }, "HHHHHH"), { 30, 10 })
	end)

	suite:case("resolve percentages against the ratio in a box whose content made it taller", function(assert)
		-- CSS Sizing 4, 4.2: the height from the ratio is definite, so the percentage gives 15 of its 30, as in Chrome,
		-- although the content makes the box 55 tall.
		const first = Node.new({ width = 5, height = "50%" })
		const second = Node.new({ width = 5, height = 40 })
		const box = Node.new({ position = "absolute", width = 60, aspectRatio = 2, flexDirection = "column" }, {
			first,
			second,
		})
		Flow.computeLayout(Node.new({ position = "relative", width = 300, height = 300 }, { box }), UNROUNDED)
		assert.eq(
			{ box.layout.width, box.layout.height, first.layout.height, second.layout.y, second.layout.height },
			{ 60, 55, 15, 15, 40 }
		)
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

	suite:case("belong to the padding box of the root on an axis where the window is not known", function(assert)
		const box = Node.new({ position = "absolute", right = 0, bottom = 0, width = 5, height = 5 })
		const root = Node.new({ borderLeft = 4, borderTop = 2, width = 54, height = 32 }, { box })
		Flow.computeLayout(root, { width = 200 })
		assert.eq(boxOf(box), { 195, 27, 5, 5 })
		Flow.computeLayout(root, { height = 100 })
		assert.eq(boxOf(box), { 49, 95, 5, 5 })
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

	suite:case("leave the stored layouts of the nodes in between alone", function(assert)
		const box = Node.new({ position = "absolute", bottom = 0, width = 10, height = 10 })
		local between = Node.new({ width = 20, height = 20 }, { box })
		const path: { [Node]: boolean } = { [between] = true }
		for _ = 1, 5 do
			between = Node.new({ padding = 1 }, { between, Node.new({ width = 5, height = 5 }) })
			path[between] = true
		end
		-- The wrapper has a size of its own, so that a new height of the root changes nothing for the nodes inside it.
		const wrapper = Node.new({ width = 50, height = 50 }, { between })
		const root = Node.new({ position = "relative", width = 100, height = 100 }, { wrapper })
		local calls = 0
		Dispatch.algorithms.flex = function(node: Node, ...): vector
			if path[node] then
				calls += 1
			end
			return flexbox(node, ...)
		end
		Flow.computeLayout(root)
		calls = 0
		root:setStyle({ position = "relative", width = 100, height = 80 })
		Flow.computeLayout(root)
		Dispatch.algorithms.flex = flexbox
		assert.eq(calls, 0)
		const copied = copy(root)
		Flow.computeLayout(copied)
		assert.eq(boxesOf(root), boxesOf(copied))
	end)

	suite:case("are placed again in a part that leaves its tree", function(assert)
		-- The window is the containing block of the fixed box, and was the old root's. The part is laid out alone with the
		-- same key as before, which must not reuse what the old root wrote below it.
		const fixed = Node.new({ position = "fixed", right = 0, top = 0, width = 10, height = 10 })
		const part = Node.new(
			{ position = "absolute", left = 0, top = 0, width = 30, height = 20 },
			{ Node.new({}, { fixed }) }
		)
		const root = Node.new({ position = "relative", width = 100, height = 100 }, { part })
		Flow.computeLayout(root, { width = 300, height = 300 })
		assert.eq(fixed.layout.x, 290)
		root:removeChild(part)
		Flow.computeLayout(part, { width = 100, height = 100 })
		assert.eq(fixed.layout.x, 90)
	end)

	suite:case("are placed again in a part that a measure function takes out of its tree", function(assert)
		-- The part's own layout finishes after it has left, and must not be kept for its key, which the next layout asks.
		const fixed = Node.new({ position = "fixed", right = 0, top = 0, width = 10, height = 10 })
		local root: Node? = nil
		local armed = false
		const content = Node.new()
		content:setMeasure(function()
			if armed and root then
				armed = false
				root:removeChild(root._children[1])
			end
			return 5, 5
		end)
		const part = Node.new(
			{ position = "absolute", left = 0, top = 0, width = "30%", height = 20 },
			{ Node.new({ flexDirection = "column", width = "100%" }, { content, fixed }) }
		)
		const tree = Node.new({ position = "relative", width = 200, height = 200 }, { part })
		root = tree
		Flow.computeLayout(tree, { width = 300, height = 300 })
		assert.eq(fixed.layout.x, 290)
		tree:setStyle({ position = "relative", width = 100, height = 200 })
		armed = true
		Flow.computeLayout(tree, { width = 300, height = 300 })
		assert.eq(part._parent, nil)
		Flow.computeLayout(part, { width = 100, height = 200 })
		assert.eq(fixed.layout.x, 90)
	end)

	--- A part with a fixed box inside, laid out in its tree, which then shrinks while `takeOut` runs in a measure function
	--- of the part. Returns the fixed box and the part, laid out alone with the key that it had in the second layout.
	const function placeAfterTakingOut(
		takeOut: (tree: Node, part: Node) -> (),
		layOut: (tree: Node) -> ()
	): (Node, Node)
		const fixed = Node.new({ position = "fixed", right = 0, top = 0, width = 10, height = 10 })
		local armed = false
		local tree: Node? = nil
		local part: Node? = nil
		const content = Node.new()
		content:setMeasure(function()
			if armed and tree and part then
				armed = false
				takeOut(tree, part)
			end
			return 5, 5
		end)
		const box = Node.new(
			{ position = "absolute", left = 0, top = 0, width = "30%", height = 20 },
			{ Node.new({ flexDirection = "column", width = "100%" }, { content, fixed }) }
		)
		const root = Node.new({ position = "relative", width = 200, height = 200 }, { box })
		tree, part = root, box
		Flow.computeLayout(root, { width = 300, height = 300 })
		root:setStyle({ position = "relative", width = 100, height = 200 })
		armed = true
		layOut(root)
		Flow.computeLayout(box, { width = 100, height = 200 })
		return fixed, box
	end

	suite:case("are placed again in a part that setChildren drops during a layout", function(assert)
		const fixed, part = placeAfterTakingOut(function(tree)
			tree:setChildren({})
		end, function(tree)
			Flow.computeLayout(tree, { width = 300, height = 300 })
		end)
		assert.eq(part._parent, nil)
		assert.eq(fixed.layout.x, 90)
	end)

	suite:case("are placed again in a part taken out while a layout is paused", function(assert)
		const fixed = placeAfterTakingOut(function()
			coroutine.yield()
		end, function(tree)
			const thread = coroutine.create(Flow.computeLayout)
			coroutine.resume(thread, tree, { width = 300, height = 300 })
			tree:removeChild(tree._children[1])
			coroutine.resume(thread)
		end)
		assert.eq(fixed.layout.x, 90)
	end)

	suite:case("cost little when a measure function takes a node out", function(assert)
		-- Only the layout of the node that left is dropped, not those of the rest of its tree.
		local armed = false
		local victim: Node? = nil
		const rows: { Node } = {}
		for row = 1, 10 do
			const cells: { Node } = {}
			for cell = 1, 10 do
				const content = Node.new({ flexGrow = 1, padding = 1 })
				content:setMeasure(function()
					if armed and victim and victim._parent then
						armed = false
						(victim._parent :: Node):removeChild(victim)
					end
					return 10 + (row * cell) % 7, 8
				end)
				cells[cell] = Node.new({ padding = 1 }, { content })
			end
			rows[row] = Node.new({ flexWrap = "wrap" }, cells)
		end
		const root = Node.new({ flexDirection = "column", width = 300 }, rows)
		const first = rows[1]._children[1]._children[1]
		victim = first
		Flow.computeLayout(root)
		local calls = 0
		Dispatch.algorithms.flex = function(node: Node, ...): vector
			calls += 1
			return flexbox(node, ...)
		end
		first:markDirty()
		armed = true
		Flow.computeLayout(root)
		const during = calls
		calls = 0
		Flow.computeLayout(root)
		Dispatch.algorithms.flex = flexbox
		assert.eq(first._parent, nil)
		assert.that(during <= 10 and calls <= 10, `{during} and {calls} of 111 containers laid out again`)
	end)

	suite:case("are placed again in a part that setChildren drops", function(assert)
		const fixed = Node.new({ position = "fixed", right = 0, top = 0, width = 10, height = 10 })
		const part = Node.new(
			{ position = "absolute", left = 0, top = 0, width = 30, height = 20 },
			{ Node.new({}, { fixed }) }
		)
		const root = Node.new({ position = "relative", width = 100, height = 100 }, { part })
		Flow.computeLayout(root, { width = 300, height = 300 })
		root:setChildren({})
		Flow.computeLayout(part, { width = 100, height = 100 })
		assert.eq(fixed.layout.x, 90)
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
				{ position = "relative", width = 50, height = 50, overflow = "hidden", flexWrap = "wrap-reverse" },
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
	suite:case("survive a containing block that a measure function hides", function(assert)
		const box = Node.new({ position = "absolute" })
		const container = Node.new({ position = "relative", overflow = "scroll", width = 50, height = 50 }, { box })
		box:setMeasure(function()
			container:setStyle({ display = "none", overflow = "scroll", position = "relative" })
			return 10, 10
		end)
		const root = Node.new({}, { container })
		Flow.computeLayout(root)
		assert.eq(root:isDirty(), true)
		Flow.computeLayout(root)
		assert.eq(boxOf(container), { 0, 0, 0, 0 })
	end)

	suite:case("take safe alignment for their static position also from the parent's alignItems", function(assert)
		-- As in WebKit and Gecko. Chrome 156 takes `safe` only from the box's own `alignSelf`, and puts the box at -130.
		const box = Node.new({ position = "absolute", width = 10, height = 150 })
		const parent = Node.new({ height = 20, alignItems = "safe end" }, { box })
		const root = Node.new({ position = "relative", width = 300, height = 300, paddingTop = 100 }, { parent })
		Flow.computeLayout(root)
		assert.eq(box.layout.y, 0)
		box:setStyle({ position = "absolute", width = 10, height = 150, alignSelf = "end" })
		Flow.computeLayout(root)
		assert.eq(box.layout.y, -130)
	end)

	suite:case("are kept in their static position rectangle by safe alignment", function(assert)
		-- As in WebKit and Gecko. Chrome 156 keeps them in the containing block instead.
		const function place(
			containing: "parent" | "root" | "window",
			position: "absolute" | "fixed",
			parentStyle: { [string]: unknown },
			boxStyle: { [string]: unknown }
		): { number }
			const style: { [string]: unknown } =
				{ width = 50, height = 40, padding = 2, marginLeft = 30, marginTop = 35 }
			if containing == "parent" then
				style.position = "relative"
			end
			for property, value in parentStyle do
				style[property] = value
			end
			boxStyle.position = position
			const box = Node.new(boxStyle :: Flow.StyleInput)
			const parent = Node.new(style :: Flow.StyleInput, { box })
			const root = Node.new({
				width = 200,
				height = 200,
				alignItems = "flex-start",
				position = if containing == "root" then "relative" else "static",
			}, { parent })
			Flow.computeLayout(root, { width = 300, height = 300 })
			return { box.layout.x, box.layout.y }
		end
		const placements: { { "parent" | "root" | "window" | "absolute" | "fixed" } } =
			{ { "parent", "absolute" }, { "root", "absolute" }, { "window", "absolute" }, { "window", "fixed" } }
		for _, placement in placements do
			const containing = placement[1] :: "parent" | "root" | "window"
			const position = placement[2] :: "absolute" | "fixed"
			const label = `{position} in the {containing}`
			for _, alignment in { "safe end", "safe center" } do
				assert.eq(
					place(containing, position, {}, { width = 80, height = 80, alignSelf = alignment }),
					{ 2, 2 },
					label
				)
				-- A box larger than the rectangle, but not than the containing block.
				assert.eq(
					place(containing, position, {}, { width = 45, height = 45, alignSelf = alignment }),
					{ 2, 2 },
					label
				)
				-- The start of the rectangle is the one of the parent, which can be on the right.
				assert.eq(
					place(containing, position, { flexDirection = "column", direction = "rtl" }, {
						width = 80,
						height = 80,
						alignSelf = alignment,
					}),
					{ -32, 2 },
					label
				)
				-- `wrap-reverse` does not change where the start is, and the margin there keeps its size.
				assert.eq(
					place(containing, position, { flexWrap = "wrap-reverse" }, {
						width = 80,
						height = 80,
						marginTop = 5,
						marginBottom = -4,
						alignSelf = alignment,
					}),
					{ 2, 7 },
					label
				)
				-- As in WebKit. Chrome 156 and Gecko ignore `safe` in `justifyContent`.
				assert.eq(
					place(containing, position, { justifyContent = alignment }, { width = 80, height = 10 }),
					{ 2, 2 },
					label
				)
				assert.eq(
					place(containing, position, { justifyContent = alignment, flexDirection = "row-reverse" }, {
						width = 80,
						height = 10,
						marginLeft = 7,
						marginRight = 3,
					}),
					{ 9, 2 },
					label
				)
			end
			-- A box that fits only without its margins.
			assert.eq(
				place(containing, position, {}, {
					width = 20,
					height = 35,
					marginTop = 4,
					marginBottom = 9,
					alignSelf = "safe flex-end",
				}),
				{ 2, 6 },
				label
			)
			assert.eq(
				place(containing, position, {}, { width = 20, height = 10, alignSelf = "safe end" }),
				{ 2, 28 },
				label
			)
		end
	end)

	suite:case("start at the right of the window if they are a right-to-left root", function(assert)
		-- As in Chrome, WebKit and Gecko.
		for _, position in { "absolute", "fixed" } :: { "absolute" | "fixed" } do
			const root = Node.new({ position = position, direction = "rtl", width = 50, height = 10 })
			Flow.computeLayout(root, { width = 400, height = 300 })
			assert.eq({ root.layout.x, root.layout.y }, { 350, 0 }, position)
		end
	end)

	suite:case("overflow the start of their static position rectangle unless justifyContent is safe", function(assert)
		const function xIn(
			justifyContent: index<Flow.StyleInput, "justifyContent">,
			flexDirection: index<Flow.StyleInput, "flexDirection">
		): number
			const box = Node.new({ position = "absolute", width = 80, height = 10 })
			const root = Node.new({
				position = "relative",
				flexDirection = flexDirection,
				justifyContent = justifyContent,
				width = 50,
				height = 10,
			}, { box })
			Flow.computeLayout(root)
			return box.layout.x
		end
		-- As in Chrome, WebKit and Gecko. The specification makes the fallbacks of the distributions safe, which would
		-- give 0.
		assert.eq(xIn("space-between", "row"), 0)
		assert.eq(xIn("space-between", "row-reverse"), -30)
		assert.eq(xIn("space-around", "row"), -15)
		assert.eq(xIn("space-evenly", "row-reverse"), -15)
		assert.eq(xIn("flex-start", "row-reverse"), -30)
		-- As in WebKit. Chrome 156 and Gecko put it at -30.
		assert.eq(xIn("safe end", "row"), 0)
	end)

	suite:case("are not written by measurements", function(assert)
		const box = label({ position = "absolute", left = 5, top = 5 }, "H H H H")
		const deeper = label({ position = "absolute", right = 0 }, "H H")
		const root = Node.new(
			{ position = "relative", width = 100, height = 100, padding = 2 },
			{ box, Node.new({ padding = 1 }, { deeper }) }
		)
		Flow.computeLayout(root, { width = 100, height = 100 })
		-- Values that no placement gives, so that any write shows.
		const marker = vector.create(-1234, -1234)
		for _, node in { box, deeper } do
			node._position, node._marginStart, node._marginEnd = marker, marker, marker
		end
		for _, request in { "measureWidth", "measureHeight", "measureBoth", "measureBaseline" } :: { Contract.Request } do
			compute(root, request, true, nil, nil, true, nil, nil, 7, math.huge)
			for _, node in { box, deeper } do
				assert.eq({ node._position, node._marginStart, node._marginEnd }, { marker, marker, marker }, request)
			end
		end
	end)

	suite:case("are not placed again by a former parent that has no children left", function(assert)
		const box = Node.new({ position = "absolute", left = 0, top = 0, width = 10, height = 10 })
		const former = Node.new({}, { box })
		const holder = Node.new({})
		-- Its new containing block is 30 from the root's corner, where the old one would put it.
		const root = Node.new({ position = "relative", width = 100, height = 100, paddingLeft = 30 }, {
			former,
			Node.new({ position = "relative", padding = 10 }, { holder }),
		})
		Flow.computeLayout(root)
		holder:insertChild(box)
		Flow.computeLayout(root)
		assert.eq({ box.layout.x, box.layout.y }, { -10, -10 })
		const copied = copy(root)
		Flow.computeLayout(copied)
		assert.eq(boxesOf(root), boxesOf(copied))
	end)

	suite:case("leave their margins out of the room that they stretch into", function(assert)
		const box = Node.new({
			position = "absolute",
			left = 0,
			right = 0,
			top = 0,
			height = 5,
			marginLeft = 10,
			marginRight = 20,
		})
		Flow.computeLayout(Node.new({ position = "relative", width = 100, height = 100 }, { box }))
		assert.eq({ box.layout.x, box.layout.width }, { 10, 70 })
	end)

	suite:case("stay in their containing block when they are too big, unless unsafe", function(assert)
		const box = Node.new({ position = "absolute", top = 0, bottom = 50, height = 80, alignSelf = "end" })
		const root = Node.new({ position = "relative", width = 100, height = 100 }, { box })
		Flow.computeLayout(root)
		assert.eq(box.layout.y, 0)
		box:setStyle({ position = "absolute", top = 0, bottom = 50, height = 80, alignSelf = "unsafe end" })
		Flow.computeLayout(root)
		assert.eq(box.layout.y, -30)
	end)

	suite:case("get room on both sides as on the nearer one when centered", function(assert)
		-- The center of the static position is 20 from the left edge, so the box gets 40 to wrap in, not 360.
		const box = label({ position = "absolute" }, "HH HH HH")
		const parent = Node.new({ width = 40, height = 40, justifyContent = "center" }, { box })
		Flow.computeLayout(Node.new({ position = "relative", width = 200, height = 100 }, { parent }))
		assert.eq(boxOf(box), { 0, 0, 40, 20 })
	end)

	suite:case("add nothing to the overflow that cannot be scrolled to", function(assert)
		-- Left of the corner that the container is scrolled from, so its bottom edge does not count either.
		const box = Node.new({ position = "absolute", left = -50, top = 150, width = 20, height = 20 })
		const container = Node.new({ position = "relative", overflow = "scroll", width = 100, height = 100 }, { box })
		Flow.computeLayout(container)
		assert.eq(container._overflowEnd, vector.create(0, 0))
	end)

	suite:case("count only if they reach past the corner that their container is scrolled from", function(assert)
		const function scrollWidthWith(flexDirection: "row" | "column-reverse", left: number, top: number): number
			const box = Node.new({ position = "absolute", left = left, top = top, width = 90, height = 10 })
			const container = Node.new(
				{ position = "relative", flexDirection = flexDirection, overflow = "hidden", width = 50, height = 80 },
				{ box }
			)
			Flow.computeLayout(container)
			return container.layout.scrollWidth
		end
		-- Chrome and WebKit. Gecko counts a box that ends at the corner.
		assert.eq(scrollWidthWith("row", 0, -10), 50)
		assert.eq(scrollWidthWith("row", 0, -9), 90)
		-- Chrome. WebKit and Gecko count a box that starts at the corner.
		assert.eq(scrollWidthWith("column-reverse", 0, 80), 50)
		assert.eq(scrollWidthWith("column-reverse", 0, 60), 90)
		assert.eq(scrollWidthWith("column-reverse", 85, 60), 175)
	end)

	suite:case("resolve vertical margin percentages against the width", function(assert)
		const box = Node.new({ position = "absolute", top = 0, marginTop = "10%", width = 5, height = 5 })
		Flow.computeLayout(Node.new({ position = "relative", width = 200, height = 100 }, { box }))
		assert.eq(box.layout.y, 20)
	end)

	suite:case("give their own height to percentages inside", function(assert)
		const inner = Node.new({ height = "50%" })
		const box = Node.new({ position = "absolute", height = 100 }, { inner })
		Flow.computeLayout(Node.new({ position = "relative", width = 100, height = 300 }, { box }))
		assert.eq(inner.layout.height, 50)
	end)

	suite:case("are placed in the same window for windows that share a key", function(assert)
		-- 80.000003 and 80 are the same 32-bit number, but less the scrollbar they round apart.
		const box = Node.new({ position = "fixed", right = 0, width = 10, height = 10 })
		const root = Node.new({ width = 50, height = 50, overflowY = "scroll", scrollbarWidth = 15.3 }, { box })
		Flow.computeLayout(root, { width = 80.000003, height = 100, rounding = false })
		Flow.computeLayout(root, { width = 80, height = 100, rounding = false })
		const copied = copy(root)
		Flow.computeLayout(copied, { width = 80, height = 100, rounding = false })
		assert.eq(boxesOf(root), boxesOf(copied))
	end)

	suite:case("skip a box that a measure function moves away during the layout", function(assert)
		const box = Node.new({ position = "absolute", width = 10, height = 10 })
		const former = Node.new({}, { box })
		const elsewhere = Node.new({})
		const mover = Node.new({})
		local moved = false
		mover:setMeasure(function()
			if not moved and former._outOfFlow and #former._outOfFlow > 0 then
				moved = true
				elsewhere:insertChild(box)
			end
			return 10, 10
		end)
		const root = Node.new({ position = "relative", width = 100, height = 100 }, {
			former,
			Node.new({ flexDirection = "column" }, { mover }),
		})
		Flow.computeLayout(root)
		assert.eq(moved, true)
		assert.eq(root:isDirty(), true)
	end)

	suite:case("are placed in a content box that a wide scrollbar leaves empty", function(assert)
		-- As for an item in flow, the content box starts and ends at its padding, and is never negative.
		const style: Flow.StyleInput =
			{ flexWrap = "wrap-reverse", height = 12, width = 50, overflow = "scroll", scrollbarWidth = 15 }
		const box = Node.new({ position = "absolute", width = 5, height = 5 })
		const inFlow = Node.new({ width = 5, height = 5 })
		Flow.computeLayout(
			Node.new({ position = "relative" }, { Node.new(style, { box }), Node.new(style, { inFlow }) })
		)
		assert.eq(box.layout.y, inFlow.layout.y)
		assert.eq(box.layout.y, -5)

		const column: Flow.StyleInput = {
			flexDirection = "column",
			alignItems = "flex-end",
			width = 0,
			height = 50,
			overflow = "scroll",
			scrollbarWidth = 15,
		}
		const columnBox = Node.new({ position = "absolute", width = 5, height = 5 })
		const columnInFlow = Node.new({ width = 5, height = 5 })
		Flow.computeLayout(
			Node.new({ position = "relative" }, { Node.new(column, { columnBox }), Node.new(column, { columnInFlow }) })
		)
		assert.eq(columnBox.layout.x, columnInFlow.layout.x)
		assert.eq(columnBox.layout.x, -5)
	end)

	suite:case("are aligned in a static position rectangle before the containing block", function(assert)
		-- As in WebKit and Gecko. Chrome 156 puts the box below the rectangle, at 20.
		const box = Node.new({ position = "absolute", width = 10, height = 10, alignSelf = "safe end" })
		const parent = Node.new({ marginTop = -50, height = 20, width = 100 }, { box })
		Flow.computeLayout(Node.new({ position = "relative", width = 300, height = 300 }, { parent }))
		assert.eq(box.layout.y, 10)
	end)

	suite:case("leave the scrollbar of a right-to-left root out of the initial containing block", function(assert)
		const box = Node.new({ position = "fixed", left = 0, top = 0, width = 10, height = 10 })
		const root = Node.new(
			{ direction = "rtl", width = 100, height = 50, overflowY = "scroll", scrollbarWidth = 15 },
			{ box }
		)
		Flow.computeLayout(root)
		assert.eq(box.layout.x, 15)
	end)

	suite:case("leave the scrollbars of the root out of the window", function(assert)
		const box = Node.new({ position = "fixed", right = 0, bottom = 0, width = 10, height = 10 })
		const root = Node.new({ width = 100, height = 50, overflow = "scroll", scrollbarWidth = 15 }, { box })
		Flow.computeLayout(root, { width = 200, height = 100 })
		assert.eq(boxOf(box), { 175, 75, 10, 10 })
	end)
end)

-- Each expected layout is Chrome's.
test.suite("Out-of-flow boxes with sizing keywords", function(suite)
	suite:case(
		"resolve sizing keywords in their own styles, and stretch only an automatic size between insets",
		function(assert)
			const root = Node.new({ width = 120, height = 120, position = "relative" }, {
				label(
					{ position = "absolute", height = "max-content", top = 0, bottom = 0, left = 0, width = 20 },
					"HH"
				),
				label({ position = "absolute", width = "min-content", left = 0, right = 0, top = 30 }, "HH HH"),
				Node.new(
					{ position = "absolute", height = "stretch", top = 10, left = 40, width = 20 },
					{ Node.new({ height = "50%" }) }
				),
				Node.new(
					{ position = "absolute", height = "max-content", top = 10, left = 70, width = 20 },
					{ label({ height = "50%" }, "H") }
				),
				Node.new({ position = "absolute", width = "stretch", aspectRatio = 2, left = 10, top = 60 }),
				label({ position = "absolute", width = "min-content", aspectRatio = 0.5, left = 0, top = 70 }, "HH HH"),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), {
				{ 0, 0, 120, 120 },
				{ 0, 0, 20, 10 },
				{ 0, 30, 20, 20 },
				{ 40, 10, 20, 110 },
				{ 0, 0, 0, 55 },
				{ 70, 10, 20, 10 },
				{ 0, 0, 10, 10 },
				{ 10, 60, 110, 55 },
				{ 0, 70, 20, 40 },
			})
		end
	)

	suite:case("stretch to the containing block between insets that are both auto", function(assert)
		const root = Node.new(
			{ width = 120, height = 120, position = "relative", justifyContent = "center", alignItems = "center" },
			{
				Node.new({ position = "absolute", width = "stretch", height = "stretch" }),
				Node.new({ position = "absolute", width = "stretch", height = 20, left = 30 }),
			}
		)
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 120, 120 }, { 0, 0, 120, 120 }, { 30, 50, 90, 20 } })
	end)

	suite:case("stretch from the static position when both insets are auto", function(assert)
		const root = Node.new({
			width = 120,
			height = 120,
			position = "relative",
			justifyContent = "flex-end",
			alignItems = "center",
			padding = 10,
		}, {
			Node.new({ position = "absolute", width = "stretch", height = "stretch", marginLeft = 5 }),
			Node.new({ position = "absolute", width = "stretch", height = 10, top = 0 }),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 120, 120 }, { 5, 0, 105, 120 }, { 0, 0, 110, 10 } })
	end)

	suite:case("stretch and fit in a right-to-left containing block", function(assert)
		const root = Node.new({ width = 120, height = 120, position = "relative", direction = "rtl" }, {
			Node.new({ position = "absolute", width = "stretch", height = 10, marginRight = 7, direction = "rtl" }),
			label(
				{ position = "absolute", width = "fit-content", height = 10, top = 20, direction = "rtl" },
				"HH HH HH HH HH HH HH HH HH HH HH HH HH"
			),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 120, 120 }, { 0, 0, 113, 10 }, { 0, 20, 120, 10 } })
	end)
	suite:case("pass a stretch height through the aspect ratio to the width", function(assert)
		const root = Node.new(
			{ width = 120, height = 120, position = "relative" },
			{ Node.new({ position = "absolute", height = "stretch", aspectRatio = 0.5, top = 10, left = 0 }) }
		)
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 120, 120 }, { 0, 10, 55, 110 } })
	end)

	suite:case("pass padding through the aspect ratio to a width between insets only with a minimum", function(assert)
		const function boxes(minHeight: number?): { { number } }
			const root = Node.new({ width = 50, height = 100, position = "relative" }, {
				Node.new({
					position = "absolute",
					aspectRatio = 2,
					left = 0,
					right = 10,
					paddingBottom = 30,
					minHeight = minHeight,
				}),
			})
			Flow.computeLayout(root, { rounding = false })
			return boxesOf(root)
		end
		-- As in WebKit and Gecko. Chrome gives the box 60 pixels without a minimum too.
		assert.eq(boxes(), { { 0, 0, 50, 100 }, { 0, 0, 40, 30 } })
		assert.eq(boxes(1), { { 0, 0, 50, 100 }, { 0, 0, 60, 30 } })
	end)

	suite:case(
		"size out-of-flow boxes by their width keywords also where the content is wider than the containing block",
		function(assert)
			const root = Node.new({ width = 50, height = 50 }, {
				label({ position = "absolute", width = "max-content" }, "HHHH HHHH"),
				label({ position = "absolute", top = 20, width = "min-content" }, "HHHH HHHH"),
				label({ position = "absolute", top = 30, width = "fit-content" }, "HHHH HHHH"),
			})
			Flow.computeLayout(root, { rounding = false })
			assert.eq(boxesOf(root), { { 0, 0, 50, 50 }, { 0, 0, 80, 10 }, { 0, 20, 40, 20 }, { 0, 30, 50, 20 } })
		end
	)

	suite:case("keep the width that a keyword gives an out-of-flow box within its limits", function(assert)
		const root = Node.new({ width = 200, height = 50 }, {
			label({ position = "absolute", width = "min-content", minWidth = 60 }, "HH HH"),
			label({ position = "absolute", top = 20, width = "max-content", maxWidth = 30 }, "HH HH"),
			label({ position = "absolute", top = 40, width = "fit-content", maxWidth = 25, minWidth = 5 }, "HHHH"),
		})
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 200, 50 }, { 0, 0, 60, 10 }, { 0, 20, 30, 20 }, { 0, 40, 25, 10 } })
	end)

	-- Chrome, WebKit and Gecko.
	suite:case("give a centered box no room where its containing block has no size", function(assert)
		const box = label({ position = "absolute" }, "HH H")
		const item = Node.new({ marginLeft = 50, width = 20, flexShrink = 0, justifyContent = "center" }, { box })
		Flow.computeLayout(Node.new(nil, { Node.new({ position = "relative", width = 0, height = 0 }, { item }) }))
		assert.eq(boxOf(box), { 0, 0, 20, 20 })
	end)
end)
