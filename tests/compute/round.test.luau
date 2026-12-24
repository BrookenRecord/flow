const Flow = require("../../src")
const test = require("@std/test")

const Node = Flow.Node

type Node = Flow.Node
type Values = { [string]: number }

const function boxOf(node: Node): { number }
	const layout = node.layout
	return { layout.x, layout.y, layout.width, layout.height }
end

const function copyOf(node: Node): Values
	const copy: Values = {}
	-- The checker iterates over maps only, not over tables with named fields.
	for name, value in node.layout :: { read [string]: unknown } do
		copy[name] = value :: number
	end
	return copy
end

--- The layout of every node in a tree, parents first.
const function layoutsOf(root: Node): { Values }
	const layouts: { Values } = {}
	const function visit(node: Node)
		table.insert(layouts, copyOf(node))
		for _, child in node._children do
			visit(child)
		end
	end
	visit(root)
	return layouts
end

--- A tree with random edges. All are multiples of `unit`, and margins may be negative. Children are stacked in columns, so
--- that no flexing makes other fractions.
const function randomTree(depth: number, unit: number): Node
	const function pick(minimum: number, maximum: number): number
		return math.random(minimum // unit, maximum // unit) * unit
	end
	const style: Flow.StyleInput = {
		flexDirection = "column",
		width = pick(20, 60),
		marginTop = pick(-4, 9),
		marginLeft = pick(-4, 9),
		marginBottom = pick(0, 2),
		paddingTop = pick(0, 3),
		paddingRight = pick(0, 3),
		paddingBottom = pick(0, 3),
		paddingLeft = pick(0, 3),
		borderTop = pick(0, 3),
		borderRight = pick(0, 3),
		borderBottom = pick(0, 3),
		borderLeft = pick(0, 3),
	}
	const children: { Node } = {}
	if depth > 0 then
		for _ = 1, math.random(1, 3) do
			table.insert(children, randomTree(depth - 1, unit))
		end
	end
	return Node.new(style, children)
end

test.suite("Rounding", function(suite)
	suite:case("keeps touching boxes together", function(assert)
		const boxes = { Node.new({ height = 33.3 }), Node.new({ height = 33.3 }), Node.new({ height = 33.3 }) }
		const root = Node.new({ flexDirection = "column", width = 10.4 }, boxes)
		Flow.computeLayout(root)
		assert.eq(boxOf(root), { 0, 0, 10, 100 })
		assert.eq(boxOf(boxes[1]), { 0, 0, 10, 33 })
		assert.eq(boxOf(boxes[2]), { 0, 33, 10, 34 })
		assert.eq(boxOf(boxes[3]), { 0, 67, 10, 33 })
	end)

	suite:case("rounds where an edge is on the page, not in its parent", function(assert)
		const inner = Node.new({ margin = 0.4, width = 10, height = 10.4 })
		const middle = Node.new({ flexDirection = "column", margin = 0.4 }, { inner })
		const outer = Node.new({ flexDirection = "column", margin = 0.4 }, { middle })
		Flow.computeLayout(outer)
		-- On the page they start at 0.4, 0.8 and 1.2, and end at 12.4, 12 and 11.6 from the top.
		assert.eq(boxOf(outer), { 0, 0, 12, 12 })
		assert.eq(boxOf(middle), { 1, 1, 11, 11 })
		assert.eq(boxOf(inner), { 0, 0, 10, 11 })
	end)

	suite:case("follows Taffy's formulas on random trees", function(assert)
		const function round(value: number): number
			return math.floor(value + 0.5)
		end
		math.randomseed(1)
		for _ = 1, 50 do
			const root = randomTree(4, 1 / 64)
			Flow.computeLayout(root, { rounding = false })
			const exact = layoutsOf(root)
			Flow.computeLayout(root)
			local index = 0
			const function visit(node: Node, parentX: number, parentY: number)
				index += 1
				const own = exact[index]
				const left, top = parentX + own.x, parentY + own.y
				const right, bottom = left + own.width, top + own.height
				assert.eq(copyOf(node), {
					x = round(left) - round(parentX),
					y = round(top) - round(parentY),
					width = round(right) - round(left),
					height = round(bottom) - round(top),
					paddingTop = round(top + own.paddingTop) - round(top),
					paddingRight = round(right) - round(right - own.paddingRight),
					paddingBottom = round(bottom) - round(bottom - own.paddingBottom),
					paddingLeft = round(left + own.paddingLeft) - round(left),
					borderTop = round(top + own.borderTop) - round(top),
					borderRight = round(right) - round(right - own.borderRight),
					borderBottom = round(bottom) - round(bottom - own.borderBottom),
					borderLeft = round(left + own.borderLeft) - round(left),
					unroundedContentWidth = own.unroundedContentWidth,
					unroundedContentHeight = own.unroundedContentHeight,
					-- Scrolled from the corner inside the border, in these trees.
					scrollWidth = round(left + own.borderLeft + own.scrollWidth) - round(left + own.borderLeft),
					scrollHeight = round(top + own.borderTop + own.scrollHeight) - round(top + own.borderTop),
				})
				for _, child in node._children do
					visit(child, left, top)
				end
			end
			visit(root, 0, 0)
		end
	end)

	suite:case("leaves no gaps when edges fall on half a pixel, deep in a tree or far from the origin", function(assert)
		math.randomseed(1)
		for _, origin in { 0, 5000, 2_000_000 } do
			for trial = 1, 100 do
				const boxes: { Node } = {}
				for _ = 1, 10 do
					table.insert(boxes, Node.new({ height = math.random(0, 400) / 10 }))
				end
				const parent = Node.new({ flexDirection = "column" }, boxes)
				local root = parent
				for _ = 1, 5 do
					root = Node.new({ flexDirection = "column", paddingTop = math.random(0, 400) / 10 }, { root })
				end
				Flow.computeLayout(Node.new({ flexDirection = "column", marginTop = origin }, { root }))
				local y = 0
				for index, box in boxes do
					assert.eq(box.layout.y, y, `origin {origin}, trial {trial}, box {index}`)
					y += box.layout.height
				end
				assert.eq(parent.layout.height, y, `origin {origin}, trial {trial}`)
			end
		end
	end)

	suite:case("keeps right edges together that different sums put on half a pixel", function(assert)
		math.randomseed(1)
		for trial = 1, 200 do
			-- Every box reaches to the right edge of its parent.
			local root = Node.new({ width = math.random(0, 400) / 10 })
			const boxes = { root }
			for _ = 1, 5 do
				root = Node.new({ flexDirection = "column", paddingLeft = math.random(0, 400) / 10 }, { root })
				table.insert(boxes, root)
			end
			Flow.computeLayout(root)
			for index = 2, #boxes do
				const child, parent = boxes[index - 1].layout, boxes[index].layout
				assert.eq(child.x + child.width, parent.width, `trial {trial}, box {index}`)
			end
		end
	end)

	suite:case("rounds up from half of 1/64 below the half pixel", function(assert)
		const function edges(position: number): { number }
			const node = Node.new({ marginLeft = position, marginTop = position, width = 10, height = 10 })
			Flow.computeLayout(node)
			return boxOf(node)
		end
		const threshold = 0.5 - 1 / 128
		const below = threshold - 1 / 4096
		assert.eq(edges(threshold), { 1, 1, 10, 10 })
		assert.eq(edges(below), { 0, 0, 10, 10 })
		assert.eq(edges(threshold - 3), { -2, -2, 10, 10 })
		assert.eq(edges(below - 3), { -3, -3, 10, 10 })
	end)

	suite:case("keeps whole pixels where 32-bit numbers have no fractions", function(assert)
		for _, size in { 8_388_608, 8_388_609, 10_000_000 } do
			const first, second = Node.new({ width = size, height = size }), Node.new({ width = 10, height = 10 })
			const root = Node.new({ flexDirection = "column" }, { first, second })
			Flow.computeLayout(root)
			assert.eq(boxOf(root), { 0, 0, size, size + 10 })
			assert.eq(boxOf(first), { 0, 0, size, size })
			assert.eq(boxOf(second), { 0, size, 10, 10 })
			const moved = Node.new({ marginLeft = size, marginTop = size, width = 10, height = 10 })
			Flow.computeLayout(moved)
			assert.eq(boxOf(moved), { size, size, 10, 10 })
		end
	end)

	suite:case("rounds padding and borders from the edges of their box", function(assert)
		const node = Node.new({ marginLeft = 0.25, width = 20, height = 20, padding = 2.25, border = 0.5 })
		Flow.computeLayout(node)
		assert.eq(copyOf(node), {
			x = 0,
			y = 0,
			width = 20,
			height = 20,
			paddingTop = 2,
			paddingRight = 2,
			paddingBottom = 2,
			paddingLeft = 3,
			borderTop = 1,
			borderRight = 0,
			borderBottom = 0,
			borderLeft = 1,
			unroundedContentWidth = 14.5,
			unroundedContentHeight = 14.5,
			scrollWidth = 19,
			scrollHeight = 19,
		})
	end)

	suite:case(
		"rounds the offset of content between edges on the page, and never moves content that stays",
		function(assert)
			const function offsetAt(marginTop: number, style: Flow.StyleInput): number
				const node = Node.new(style)
				node:setMeasure(function()
					return 10, 10
				end)
				Flow.computeLayout(Node.new({}, { Node.new({ marginTop = marginTop }, { node }) }))
				return node.layout.contentOffsetY
			end
			-- The content starts at 11.5 below the top of the box. On the page that is 11.5, then 11.9, then 12.
			const centred: Flow.StyleInput = { height = 33, alignContent = "center" }
			assert.eq(offsetAt(0, centred), 12)
			assert.eq(offsetAt(0.4, centred), 12)
			assert.eq(offsetAt(0.5, centred), 11)
			-- From 0.6 + 0.6 to 5.2 more: 1.2 and 6.4. Padding and border are 1 pixel each once rounded, which is not where
			-- the content starts, and the offset does not make up for it.
			const inset: Flow.StyleInput = { height = 21.6, paddingTop = 0.6, borderTop = 0.6, alignContent = "center" }
			assert.eq(offsetAt(0, inset), 5)
			assert.eq(offsetAt(0, { height = 11.2, paddingTop = 0.6, borderTop = 0.6, alignContent = "end" }), 0)
			-- The same with a border alone: from 0.6 to 6.1. Without the border it would be from 0 to 5.5, which is 6.
			assert.eq(offsetAt(0, { height = 21.6, borderTop = 0.6, alignContent = "center" }), 5)
			-- Above the top: -2.5 rounds to -2, and from 0.5 it is 1 and -2.
			const unsafe: Flow.StyleInput = { height = 5, alignContent = "unsafe center" }
			assert.eq(offsetAt(0, unsafe), -2)
			assert.eq(offsetAt(0.5, unsafe), -3)
		end
	)

	suite:case("rounds halves up, also for negative positions", function(assert)
		const function edges(x: number): { number }
			const node = Node.new({ marginLeft = x, width = 10 })
			Flow.computeLayout(node)
			return { node.layout.x, node.layout.width }
		end
		assert.eq(edges(1.5), { 2, 10 })
		assert.eq(edges(1.25), { 1, 10 })
		assert.eq(edges(-0.5), { 0, 10 })
		assert.eq(edges(-1.5), { -1, 10 })
		assert.eq(edges(-1.75), { -2, 10 })
		assert.eq(edges(-20.25), { -20, 10 })
	end)

	suite:case("rounds an RTL root from the right edge", function(assert)
		const node = Node.new({ direction = "rtl", width = 30.2, marginRight = 1, paddingRight = 0.75 })
		Flow.computeLayout(node, { width = 100.5 })
		-- From 69.3 to 99.5, with padding from 98.75.
		assert.eq({ node.layout.x, node.layout.width, node.layout.paddingRight }, { 69, 31, 1 })
	end)

	suite:case("keeps hidden subtrees at zero when their parent has a fraction", function(assert)
		const deep = Node.new({ width = 3.7, padding = 0.6 })
		const hidden = Node.new({ flexDirection = "column", margin = 0.6, display = "none" }, { deep })
		Flow.computeLayout(Node.new({ flexDirection = "column", margin = 0.6, padding = 0.6 }, { hidden }))
		for _, node in { hidden, deep } do
			for name, value in copyOf(node) do
				assert.eq(value, 0, name)
			end
		end
	end)

	suite:case("changes only the published layout, so repeated layouts stay the same", function(assert)
		const function stored(node: Node): { vector }
			const values = {
				node._position,
				node._size,
				node._marginStart,
				node._marginEnd,
				node._paddingStart,
				node._paddingEnd,
				node._borderStart,
				node._borderEnd,
			}
			for _, child in node._children do
				for _, value in stored(child) do
					table.insert(values, value)
				end
			end
			return values
		end
		math.randomseed(2)
		const root = randomTree(4, 0.1)
		Flow.computeLayout(root, { rounding = false })
		const exact, exactFields = layoutsOf(root), stored(root)
		Flow.computeLayout(root)
		const rounded = layoutsOf(root)
		for _ = 1, 5 do
			assert.eq(stored(root), exactFields)
			Flow.computeLayout(root, { rounding = false })
			assert.eq(layoutsOf(root), exact)
			Flow.computeLayout(root, { rounding = true })
			assert.eq(layoutsOf(root), rounded)
		end
	end)

	suite:case("shows measure functions the exact sizes", function(assert)
		const node = Node.new({ width = 100.25, padding = 0.125 })
		local known: number? = nil
		node:setMeasure(function(knownWidth)
			known = knownWidth
			return 100, 10.5
		end)
		Flow.computeLayout(node)
		assert.eq(known, 100)
		assert.eq(boxOf(node), { 0, 0, 100, 11 })
		Flow.computeLayout(node, { rounding = false })
		assert.eq(boxOf(node), { 0, 0, 100.25, 10.75 })
	end)

	suite:case("never publishes -0", function(assert)
		const styles: { Flow.StyleInput } = {
			{ position = "relative", right = 0, bottom = 0 },
			{ position = "relative", left = -0.25, top = -0.5 },
			{ margin = -0, padding = -0, border = -0, width = -0, height = -0 },
		}
		for _, rounding in { true, false } do
			for index, style in styles do
				const inner = Node.new(style)
				const node = Node.new(table.clone(style), { inner })
				Flow.computeLayout(node, { width = 10, height = 10, rounding = rounding })
				for _, layout in layoutsOf(node) do
					for name, value in layout do
						assert.that(1 / value ~= -math.huge, `{name}, style {index}, rounding {rounding}`)
					end
				end
			end
		end
	end)
end)
