const Flow = require("../../src")
const test = require("@std/test")
const text = require("../support/text")

const Node = Flow.Node

-- The signatures reject the mistakes that these tests make on purpose.
const function untyped<T>(value: unknown): T
	return value :: T
end

const function positionOf(style: Flow.StyleInput, options: Flow.LayoutOptions?): { number }
	const node = Node.new(style)
	Flow.computeLayout(node, options)
	return { node.layout.x, node.layout.y }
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
		local space = ""
		node:setMeasure(function(_, _, availableWidth, availableHeight)
			space = `{availableWidth} {availableHeight}`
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
		const root = Node.new({ display = "none" }, { inner })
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

test.suite("Flow.computeLayout errors", function(suite)
	suite:case("name the problem, blame the host's line and leave the tree dirty", function(assert)
		const function options(value: unknown): () -> ()
			return function()
				Flow.computeLayout(Node.new(), untyped<<Flow.LayoutOptions>>(value))
			end
		end
		const child = Node.new()
		Node.new({}, { child })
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
		const succeeded, message = pcall(function()
			Flow.computeLayout(root)
		end)
		assert.that(not succeeded)
		assert.eq(tostring(message), 'Cannot lay out a node with children: no algorithm for display "flex"')
		assert.that(root:isDirty())
	end)
end)
