const Dispatch = require("../../src/compute/dispatch")
const Flow = require("../../src")
const test = require("@std/test")
const text = require("../support/text")

const Node = Flow.Node

type Node = Flow.Node

-- The signatures reject the mistakes that these tests make on purpose.
const function untyped<T>(value: unknown): T
	return value :: T
end

const function positionOf(style: Flow.StyleInput, options: Flow.LayoutOptions?): { number }
	const node = Node.new(style)
	Flow.computeLayout(node, options)
	return { node.layout.x, node.layout.y }
end

--- The layout of every node in a tree, parents first.
const function boxesOf(root: Node): { { number } }
	const boxes: { { number } } = {}
	const function visit(node: Node)
		const layout = node.layout
		table.insert(boxes, { layout.x, layout.y, layout.width, layout.height })
		for _, child in node._children do
			visit(child)
		end
	end
	visit(root)
	return boxes
end

test.suite("Flow.computeLayout", function(suite)
	suite:case("starts every node with a layout of zeros", function(assert)
		const expected = {
			x = 0,
			y = 0,
			width = 0,
			height = 0,
			paddingTop = 0,
			paddingRight = 0,
			paddingBottom = 0,
			paddingLeft = 0,
			borderTop = 0,
			borderRight = 0,
			borderBottom = 0,
			borderLeft = 0,
			unroundedContentWidth = 0,
			unroundedContentHeight = 0,
			scrollWidth = 0,
			scrollHeight = 0,
		}
		const node = Node.new({ width = 10, padding = 1 })
		assert.eq(node.layout, expected)
	end)

	suite:case("updates one layout table with sizes and resolved edges", function(assert)
		const node = Node.new({
			width = "50%",
			height = 40,
			marginLeft = 3,
			marginTop = "1%",
			paddingTop = 1,
			paddingRight = "2%",
			paddingBottom = 3,
			paddingLeft = 4,
			borderTop = 5,
			borderRight = 6,
			borderBottom = 7,
			borderLeft = 8,
		})
		const layout = node.layout
		Flow.computeLayout(node, { width = 200 })
		assert.that(node.layout == layout)
		assert.eq(layout, {
			x = 3,
			y = 2,
			width = 100,
			height = 40,
			paddingTop = 1,
			paddingRight = 4,
			paddingBottom = 3,
			paddingLeft = 4,
			borderTop = 5,
			borderRight = 6,
			borderBottom = 7,
			borderLeft = 8,
			unroundedContentWidth = 78,
			unroundedContentHeight = 24,
			scrollWidth = 86,
			scrollHeight = 28,
		})
		assert.that(node._marginStart == vector.create(3, 2) and node._marginEnd == vector.zero)
		node:setStyle({ width = 30 })
		Flow.computeLayout(node)
		assert.that(node.layout == layout)
		assert.eq({ layout.x, layout.width, layout.height, layout.paddingLeft, layout.borderTop }, { 0, 30, 0, 0, 0 })
	end)

	suite:case("defaults both options to max-content", function(assert)
		const function sized(options: Flow.LayoutOptions?): { number }
			const node = Node.new()
			node:setMeasure(text("HH HH"))
			Flow.computeLayout(node, options)
			return { node.layout.width, node.layout.height }
		end
		assert.eq(sized(), { 40, 10 })
		assert.eq(sized({}), { 40, 10 })
		assert.eq(sized({ width = "max-content" }), { 40, 10 })
		assert.eq(sized({ width = "min-content" }), { 20, 20 })
		assert.eq(sized({ width = 0 }), { 20, 20 })
	end)

	suite:case("places an RTL root against the right edge of a known width", function(assert)
		const style: Flow.StyleInput = { direction = "rtl", width = 30, marginLeft = 4, marginRight = 5, marginTop = 6 }
		assert.eq(positionOf(style, { width = 100 }), { 65, 6 })
		assert.eq(positionOf(style), { 4, 6 })
	end)

	suite:case("takes margins from the available space and resolves them against the width", function(assert)
		const node = Node.new({ marginLeft = 1, marginTop = "2%", marginRight = "10%", marginBottom = "5%" })
		-- The width is measured first, in the available space.
		local space: string? = nil
		node:setMeasure(function(_, _, availableWidth, availableHeight)
			space = space or `{availableWidth} {availableHeight}`
			return 0, 0
		end)
		Flow.computeLayout(node, { width = 200, height = 100 })
		assert.eq(space, "179 86")
		assert.that(node._marginStart == vector.create(1, 4) and node._marginEnd == vector.create(20, 10))
	end)

	suite:case("offsets only a relative root by its insets", function(assert)
		const known: Flow.LayoutOptions = { width = 100, height = 200 }
		const function offset(direction: "ltr" | "rtl", left: (number | string)?, right: (number | string)?): number
			const node = Node.new({ position = "relative", direction = direction, left = left, right = right })
			Flow.computeLayout(node, known)
			return node.layout.x
		end
		assert.eq(offset("ltr", "10%", 3), 10)
		assert.eq(offset("ltr", nil, 3), -3)
		assert.eq(offset("ltr", nil, nil), 0)
		assert.eq(offset("rtl", 10, 3), 97)
		assert.eq(offset("rtl", 10, nil), 110)
		assert.eq(positionOf({ position = "relative", top = "10%", bottom = 5 }, known), { 0, 20 })
		assert.eq(positionOf({ position = "relative", bottom = 5 }, known), { 0, -5 })
		assert.eq(positionOf({ position = "relative", left = "10%", top = "10%", margin = 2 }), { 2, 2 })
		assert.eq(positionOf({ left = 10, top = 10 }, known), { 0, 0 })
	end)

	suite:case("cleans the tree, hidden subtrees included", function(assert)
		const inner = Node.new()
		const root = Node.new({ flexDirection = "column", display = "none" }, { inner })
		Flow.computeLayout(root)
		assert.that(not root:isDirty() and not inner:isDirty())
	end)

	suite:case("leaves out the margin of a hidden root", function(assert)
		const node = Node.new({ margin = 5, padding = 5, width = 10 })
		Flow.computeLayout(node)
		node:setStyle({ margin = 5, padding = 5, width = 10, display = "none" })
		Flow.computeLayout(node)
		const layout = node.layout
		assert.eq({ layout.x, layout.y, layout.width, layout.height, layout.paddingLeft }, { 0, 0, 0, 0, 0 })
		assert.that(node._marginStart == vector.zero)
	end)

	suite:case("stays dirty when a measure function changes the tree", function(assert)
		const node = Node.new({ width = 10 })
		local changes = 1
		node:setMeasure(function()
			if changes > 0 then
				changes -= 1
				node:setStyle({ width = 20 })
			end
			return 0, 0
		end)
		Flow.computeLayout(node)
		assert.that(node:isDirty())
		Flow.computeLayout(node)
		assert.that(not node:isDirty())
		assert.eq(node.layout.width, 20)
	end)

	suite:case("can lay out a separate tree from a measure function", function(assert)
		const inner = Node.new({ width = 30, height = 12 })
		const outer = Node.new({ padding = 1 })
		outer:setMeasure(function()
			Flow.computeLayout(inner)
			return inner.layout.width, inner.layout.height
		end)
		Flow.computeLayout(outer)
		assert.eq({ outer.layout.width, outer.layout.height }, { 32, 14 })
		assert.that(not outer:isDirty() and not inner:isDirty())
	end)
end)

test.suite("Repeated layouts", function(suite)
	--- A number that no layout gives.
	const MARK = 12345

	--- Replaces a number that hosts read, so that it shows whether a layout writes the node.
	const function mark(...: Node)
		for _, node in { ... } do
			node._layout.y = MARK
		end
	end

	const function isWritten(node: Node): boolean
		return node.layout.y ~= MARK
	end

	--- Compares a tree with a new one that has the same styles, node by node.
	const function matches(node: Node, expected: Node): boolean
		const numbers = expected.layout :: { read [string]: unknown }
		for name, value in node.layout :: { read [string]: unknown } do
			if numbers[name] ~= value then
				return false
			end
		end
		for index, child in node._children do
			if not matches(child, expected._children[index]) then
				return false
			end
		end
		return node:isDirty() == expected:isDirty() and #node._children == #expected._children
	end

	suite:case("skip everything below a node whose layout is already published", function(assert)
		const a, b = Node.new({ height = 5.3 }), Node.new({ height = 5.3 })
		const left, right = Node.new({ flexDirection = "column" }, { a }), Node.new({ flexDirection = "column" }, { b })
		const root = Node.new({ flexDirection = "column", width = 50 }, { left, right })
		Flow.computeLayout(root)

		mark(root, left, a, right, b)
		Flow.computeLayout(root)
		assert.that(isWritten(root))
		for _, node in { left, a, right, b } do
			assert.that(not isWritten(node))
		end

		-- Only the path to a change is written, along with the nodes beside it, which it may have moved.
		a:setStyle({ height = 7.3 })
		Flow.computeLayout(root)
		assert.that(isWritten(left) and isWritten(a) and isWritten(right) and not isWritten(b))
		assert.eq(right.layout.y, 7)

		for _, rounding in { false, true } do
			mark(root, left, a, right, b)
			Flow.computeLayout(root, { rounding = rounding })
			for _, node in { root, left, a, right, b } do
				assert.that(isWritten(node))
			end
		end
	end)

	suite:case("round everything again below a node that moved by part of a pixel", function(assert)
		const function branch(): (Node, Node)
			const last = Node.new({ height = 3.3 })
			return Node.new({ flexDirection = "column" }, { Node.new({ height = 3.3 }), last }), last
		end
		const moving, last = branch()
		-- Published on its own first, at a whole pixel.
		Flow.computeLayout(moving)
		const root = Node.new({ flexDirection = "column" }, { moving })
		-- Fractions that are exact in 32 bits, so that they come back the same.
		for _, padding in { 0.375, 0, 0.25, 0.75 } do
			root:setStyle({ paddingTop = padding })
			Flow.computeLayout(root)
			const expected = Node.new({ flexDirection = "column", paddingTop = padding }, { (branch()) })
			Flow.computeLayout(expected)
			assert.that(matches(root, expected), `{padding}`)
			-- Whole pixels change nothing below.
			mark(moving, last)
			root:setStyle({ paddingTop = padding + 2 })
			Flow.computeLayout(root)
			assert.that(isWritten(moving) and not isWritten(last))
			last._layout.y = expected._children[1]._children[2].layout.y
		end
	end)

	suite:case("publish a node that a measure function moved into a finished parent", function(assert)
		const moved = Node.new({ height = 7.4 })
		Flow.computeLayout(Node.new({ flexDirection = "column" }, { moved }), { rounding = false })
		assert.that(moved.layout.height ~= 7)

		const parent = Node.new({ flexDirection = "column" }, { Node.new({ height = 5 }) })
		local moves = false
		const last = Node.new()
		last:setMeasure(function()
			if moves then
				parent:insertChild(moved)
			end
			return 10, 10
		end)
		const root = Node.new({ flexDirection = "column" }, { parent, last })
		Flow.computeLayout(root)
		moves = true
		last:markDirty()
		Flow.computeLayout(root)
		-- This layout did not lay out `moved`, but it is in the tree, so it has been rounded with the rest.
		assert.eq(moved.layout.height, 7)
		assert.that(root:isDirty() and parent:isDirty())

		Flow.computeLayout(root)
		assert.eq({ moved.layout.y, parent.layout.height }, { 5, 12 })
		assert.that(not root:isDirty() and not parent:isDirty() and not moved:isDirty())
	end)

	suite:case("publish again what a disturbed layout published in another way", function(assert)
		const box = Node.new({ height = 7.4 })
		local changes = false
		const last = Node.new()
		last:setMeasure(function()
			if changes then
				Node.new():markDirty()
			end
			return 10, 10
		end)
		const root = Node.new({ flexDirection = "column" }, { Node.new({}, { box }), last })
		Flow.computeLayout(root)
		changes = true
		last:markDirty()
		Flow.computeLayout(root, { rounding = false })
		assert.that(root:isDirty() and box.layout.height ~= 7)
		changes = false
		Flow.computeLayout(root)
		assert.eq(box.layout.height, 7)
		assert.that(not root:isDirty())
	end)

	suite:case("publish what a failed one had already laid out", function(assert)
		local fails = false
		const last = Node.new({ height = 5 })
		last:setMeasure(function()
			if fails then
				error("no font", 0)
			end
			return 0, 0
		end)
		const half = Node.new({ width = "50%" })
		const root = Node.new(
			{ flexDirection = "column", width = "100%" },
			{ Node.new({ width = "100%" }, { half }), last }
		)
		Flow.computeLayout(root, { width = 200 })
		fails = true
		const succeeded = pcall(function()
			Flow.computeLayout(root, { width = 80 })
		end)
		assert.that(not succeeded)
		assert.eq(half.layout.width, 100)
		fails = false
		Flow.computeLayout(root, { width = 80 })
		assert.eq(half.layout.width, 40)
		assert.that(not root:isDirty())
	end)

	-- Laying out a level of the chain takes a few nested calls, and publishing it takes one, so the layout fits on the
	-- stack where publishing with only half of it left does not.
	const CHAIN = 3000

	--- A chain of nodes that is far deeper than the rest of a tree: its first node and its last.
	const function chain(): (Node, Node)
		const last = Node.new({ marginTop = 0.3, height = 5 })
		local node = last
		for _ = 1, CHAIN do
			node = Node.new({ flexDirection = "column" }, { node })
		end
		return node, last
	end

	--- Runs `callback` with room left on the stack for only half as many calls as publishing `chain` takes. Sizes from the
	--- cache need far fewer.
	const function callDeep(callback: () -> ())
		local room = 0
		const function fill(): number
			room += 1
			return fill() + 1
		end
		pcall(fill)
		const function call(depth: number): number
			if depth == 0 then
				callback()
				return 0
			end
			return call(depth - 1) + 1
		end
		call(room - CHAIN // 2)
	end

	--- Whether `run` overflows the stack while it publishes a chain: after its first node, and before its last.
	const function stopsHalfway(first: Node, last: Node, run: () -> ()): boolean
		const before = last.layout.y
		mark(first, last)
		const succeeded, message = pcall(run)
		const isHalfway = isWritten(first) and not isWritten(last)
		last._layout.y = before
		return isHalfway and not succeeded and string.find(tostring(message), "stack overflow", 1, true) ~= nil
	end

	const function layOutDeep(root: Node, options: Flow.LayoutOptions): () -> ()
		return function()
			callDeep(function()
				Flow.computeLayout(root, options)
			end)
		end
	end

	suite:case("publish in full after a walk that stopped halfway", function(assert)
		const root, last = chain()
		Flow.computeLayout(root)
		assert.eq(last.layout.y, 0)
		assert.that(stopsHalfway(root, last, layOutDeep(root, { rounding = false })))
		assert.that(root:isDirty())
		Flow.computeLayout(root, { rounding = false })
		assert.that(math.abs(last.layout.y - 0.3) < 0.001, "with the new options")

		-- A node near the top is written before the walk stops, so it has to go back.
		const reached = root._children[1]._children[1]
		assert.that(stopsHalfway(root, last, layOutDeep(root, {})))
		assert.eq(reached.layout.height, 5)
		Flow.computeLayout(root, { rounding = false })
		assert.that(math.abs(reached.layout.height - 5.3) < 0.001, "with the options from before")
	end)

	suite:case("notice changes after a walk that stopped halfway", function(assert)
		const deep, last = chain()
		const changed = Node.new({ height = 10 })
		const root = Node.new({ flexDirection = "column" }, { deep, changed })
		Flow.computeLayout(root)
		changed:setStyle({ height = 20 })
		-- The walk stops in `deep`, before it gets to `changed`.
		assert.that(stopsHalfway(deep, last, layOutDeep(root, { rounding = false })))
		assert.that(changed:isDirty() and root:isDirty())
		changed:setStyle({ height = 30 })
		Flow.computeLayout(root, { rounding = false })
		assert.eq(changed.layout.height, 30)
		assert.that(not changed:isDirty())
	end)

	suite:case("leave a tree dirty that an older layout stopped halfway in", function(assert)
		const deep, last = chain()
		-- Its size is known and its minimum height is not automatic, so only a full layout measures it, after that of `deep`.
		const waiting = Node.new({ width = 10, height = 10, minHeight = 0 })
		local waits = false
		waiting:setMeasure(function()
			if waits then
				coroutine.yield()
			end
			return 10, 10
		end)
		const box = Node.new({ flexDirection = "column" }, { deep, waiting })
		Flow.computeLayout(box)
		waits = true
		waiting:markDirty()
		const older = coroutine.create(layOutDeep(box, { rounding = false }))
		assert.that(coroutine.resume(older))
		assert.eq(coroutine.status(older), "suspended")

		box:removeChild(waiting)
		const outer = Node.new({ flexDirection = "column" }, { box })
		Flow.computeLayout(outer)
		assert.eq(box.layout.height, 5)
		assert.that(not outer:isDirty())

		assert.that(stopsHalfway(deep, last, function()
			const succeeded, message = coroutine.resume(older)
			if not succeeded then
				error(message, 0)
			end
		end))
		assert.that(box.layout.height ~= 5, "the older layout wrote this")
		assert.that(outer:isDirty())
		Flow.computeLayout(outer)
		assert.eq(box.layout.height, 5)
		assert.that(not outer:isDirty())
	end)

	suite:case("zero and clean nodes that join a hidden one", function(assert)
		const hidden = Node.new({ flexDirection = "column", display = "none" }, { Node.new() })
		const root = Node.new({ flexDirection = "column" }, { hidden })
		Flow.computeLayout(root)
		const joining = Node.new({ width = 5, height = 5 })
		Flow.computeLayout(joining)
		hidden:insertChild(joining)
		Flow.computeLayout(root)
		assert.eq({ joining.layout.width, joining.layout.height }, { 0, 0 })
		assert.that(not joining:isDirty() and not root:isDirty())
		joining:markDirty()
		Flow.computeLayout(root)
		assert.that(not joining:isDirty())
	end)
end)

test.suite("Flow.computeLayout errors", function(suite)
	suite:case("name the problem, blame the host's line and leave the tree dirty", function(assert)
		const function options(value: unknown): () -> ()
			return function()
				Flow.computeLayout(Node.new(), untyped<<Flow.LayoutOptions>>(value))
			end
		end
		const child = Node.new()
		Node.new({ flexDirection = "column" }, { child })
		const spaces = 'a non-negative finite number, "min-content" or "max-content"'
		const mistakes: { [string]: () -> () } = {
			["Expected the root to be a node, got table"] = function()
				Flow.computeLayout(untyped<<Flow.Node>>({}))
			end,
			["Expected the root to be a node, got nil"] = function()
				Flow.computeLayout(untyped<<Flow.Node>>(nil))
			end,
			["Cannot lay out a node that has a parent: lay out the root of its tree"] = function()
				Flow.computeLayout(child)
			end,
			["Expected the layout options to be a table, got number"] = options(12),
			['Unknown layout option "depth"'] = options({ width = 1, depth = 1 }),
			["Unknown layout option 1"] = options({ 5 }),
			[`Expected width to be {spaces}, got -1`] = options({ width = -1 }),
			[`Expected width to be {spaces}, got nan`] = options({ width = math.nan }),
			[`Expected height to be {spaces}, got inf`] = options({ height = math.huge }),
			[`Expected height to be {spaces}, got 1e+300`] = options({ height = 1e300 }),
			[`Expected height to be {spaces}, got "50%"`] = options({ height = "50%" }),
			[`Expected width to be {spaces}, got boolean`] = options({ width = false }),
			['Expected rounding to be a boolean, got "no"'] = options({ rounding = "no" }),
			["Expected rounding to be a boolean, got 0"] = options({ rounding = 0 }),
		}
		for message, callback in mistakes do
			const succeeded, raised = pcall(callback)
			assert.that(not succeeded, message)
			const line = debug.info(callback, "l") + 1
			const position = string.match(tostring(raised), "root%.test%.luau:%d+: .*$")
			assert.eq(position, `root.test.luau:{line}: {message}`)
		end
		assert.that(child:isDirty())
	end)

	suite:case("say when no algorithm can lay out the children", function(assert)
		const root = Node.new({}, { Node.new() })
		const flex = Dispatch.algorithms.flex
		Dispatch.algorithms.flex = nil
		const succeeded, message = pcall(function()
			Flow.computeLayout(root)
		end)
		Dispatch.algorithms.flex = flex
		assert.that(not succeeded)
		assert.eq(tostring(message), 'Cannot lay out a node with children: no algorithm for display "flex"')
		assert.that(root:isDirty())
	end)
end)

-- Each expected layout is Chrome's, for a root that is positioned at the corner of the window.
test.suite("Root sizing keywords", function(suite)
	const function label(style: Flow.StyleInput?, words: string): Node
		const node = Node.new(style)
		node:setMeasure(text(words))
		return node
	end

	suite:case("size a root of width min-content by its content", function(assert)
		const root = Node.new({ width = "min-content" }, { label({}, "HH HH") })
		Flow.computeLayout(root, { width = 100, height = 100, rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 20, 20 }, { 0, 0, 20, 20 } })
	end)

	suite:case("size a root of width max-content by its content, even beyond the window", function(assert)
		const root = Node.new({ width = "max-content" }, { label({}, "HH HH HHH") })
		Flow.computeLayout(root, { width = 30, height = 100, rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 70, 10 }, { 0, 0, 70, 10 } })
	end)

	suite:case("fit a root of width fit-content in the window", function(assert)
		const root = Node.new({ width = "fit-content" }, { label({}, "HH HH HHH") })
		Flow.computeLayout(root, { width = 50, height = 100, rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 50, 20 }, { 0, 0, 50, 20 } })
	end)

	suite:case("stretch a root to fill the window, inside its margins, with a definite height", function(assert)
		const root = Node.new(
			{ width = "stretch", height = "stretch", margin = 5 },
			{ Node.new({ height = "50%", width = "50%" }) }
		)
		Flow.computeLayout(root, { width = 100, height = 80, rounding = false })
		assert.eq(boxesOf(root), { { 5, 5, 90, 70 }, { 0, 0, 45, 35 } })
	end)

	suite:case("size a root of height max-content by its content, which is not definite", function(assert)
		const root = Node.new({ height = "max-content", flexDirection = "column" }, { label({ height = "50%" }, "HH") })
		Flow.computeLayout(root, { width = 100, height = 80, rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 20, 10 }, { 0, 0, 20, 10 } })
	end)

	suite:case("resolve percentages in a root of width max-content against that width", function(assert)
		const root = Node.new({ width = "max-content" }, { label({}, "HHHH"), label({ width = "50%" }, "HH") })
		Flow.computeLayout(root, { width = 100, height = 80, rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 60, 10 }, { 0, 0, 40, 10 }, { 40, 0, 20, 10 } })
	end)

	suite:case("stretch a root with percentage padding in a window of known size", function(assert)
		const root = Node.new(
			{ width = "stretch", height = "stretch", padding = "10%" },
			{ label({ flexGrow = 1 }, "HH") }
		)
		Flow.computeLayout(root, { width = 40, height = 40, rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 40, 40 }, { 4, 4, 32, 32 } })
	end)

	suite:case("resolve percentages against a root whose width is fit-content", function(assert)
		const root = Node.new(
			{ width = "fit-content", height = 20 },
			{ label({}, "HHHH"), Node.new({ width = "50%", height = 10, flexShrink = 0 }) }
		)
		Flow.computeLayout(root, { rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 40, 20 }, { 0, 0, 40, 20 }, { 40, 0, 20, 10 } })
	end)
end)

test.suite("Roots without a width", function(suite)
	suite:case("resolve percentages and stretch against a root without a width once it is known", function(assert)
		-- CSS Sizing 3, 5.2.1: the percentage acts as auto while the root's width comes from its content, and then
		-- resolves against that width, as in Chrome and as in a node whose parent measured it first.
		const root = Node.new({ flexDirection = "column", alignItems = "flex-start" }, {
			Node.new({ width = 100, height = 10 }),
			Node.new({ width = "50%", marginLeft = "10%", height = 10 }),
			Node.new({ width = "stretch", height = 10 }),
		})
		Flow.computeLayout(root, { width = 400, height = 400, rounding = false })
		assert.eq(boxesOf(root), { { 0, 0, 100, 30 }, { 0, 0, 100, 10 }, { 10, 10, 50, 10 }, { 0, 20, 100, 10 } })
	end)

	suite:case("notice a percentage that an item of a root without a width gets later", function(assert)
		const item = Node.new({ width = 10, height = 10 })
		const root = Node.new({ flexDirection = "column", alignItems = "flex-start" }, {
			Node.new({ width = 100, height = 10 }),
			item,
		})
		Flow.computeLayout(root, { width = 400, height = 400, rounding = false })
		item:setStyle({ width = "50%", height = 10 })
		Flow.computeLayout(root, { width = 400, height = 400, rounding = false })
		assert.eq(item.layout.width, 50)
		item:setStyle({ width = 10, height = 10 })
		Flow.computeLayout(root, { width = 400, height = 400, rounding = false })
		assert.eq(item.layout.width, 10)
	end)
end)
