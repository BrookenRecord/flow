const Flow = require("../../src")
const test = require("@std/test")

const Node = Flow.Node

type Node = Flow.Node

const function contentOf(node: Node): { number }
	return { node.layout.unroundedContentWidth, node.layout.unroundedContentHeight }
end

const function sized(style: Flow.StyleInput, children: { Node }?): { number }
	const node = Node.new(style, children)
	Flow.computeLayout(node)
	return contentOf(node)
end

--- Returns a function that counts the lines of random words in a given width, and returns the widest line too. With
--- `exact`, every width is a multiple of 1/64, so rounding up leaves the text no room to spare.
const function randomText(exact: boolean): (number) -> (number, number)
	const words: { number } = {}
	for _ = 1, math.random(1, 12) do
		table.insert(words, if exact then math.random(320, 2880) / 64 else 5 + math.random() * 40)
	end
	return function(space)
		local lines, line, widest = 1, words[1], words[1]
		for index = 2, #words do
			const longer = line + 4.25 + words[index]
			if longer > space then
				lines += 1
				line = words[index]
			else
				line = longer
			end
			widest = math.max(widest, line)
		end
		return lines, widest
	end
end

test.suite("Unrounded content size", function(suite)
	suite:case("is what text asked for, whatever the rounding", function(assert)
		const node = Node.new({ padding = 5.6 })
		node:setMeasure(function()
			return 100.4, 20
		end)
		for _, rounding in { true, false, true } do
			Flow.computeLayout(node, { rounding = rounding })
			assert.eq(contentOf(node), { 100.40625, 20 }, `rounding {rounding}`)
		end
		assert.eq({ node.layout.width, node.layout.paddingLeft, node.layout.paddingRight }, { 112, 6, 6 })
	end)

	suite:case("leaves out padding, border and scrollbars", function(assert)
		const function inside(
			boxSizing: "border-box" | "content-box",
			overflowX: "scroll"?,
			overflowY: "scroll"?
		): { number }
			return sized({
				boxSizing = boxSizing,
				width = 100.25,
				height = 50.5,
				paddingTop = 1,
				paddingRight = 2,
				paddingBottom = 3,
				paddingLeft = 4,
				borderTop = 5,
				borderRight = 6,
				borderBottom = 7,
				borderLeft = 8,
				overflowX = overflowX,
				overflowY = overflowY,
				scrollbarWidth = 10,
			})
		end
		assert.eq(inside("border-box"), { 80.25, 34.5 })
		assert.eq(inside("content-box"), { 100.25, 50.5 })
		assert.eq(inside("border-box", "scroll"), { 80.25, 24.5 })
		assert.eq(inside("border-box", nil, "scroll"), { 70.25, 34.5 })
		assert.eq(inside("content-box", "scroll", "scroll"), { 90.25, 40.5 })
	end)

	suite:case("is set on containers too", function(assert)
		const child = Node.new({ width = 30.5, height = 12.25 })
		assert.eq(sized({ padding = 1.5, border = 0.25 }, { child }), { 30.5, 12.25 })
		assert.eq(contentOf(child), { 30.5, 12.25 })
	end)

	suite:case("is 0, and not negative, when there is no room for content", function(assert)
		-- The container keeps its size, which is smaller than its padding.
		const container: Flow.StyleInput = { width = 5, height = 5, padding = 10 }
		assert.eq(sized(container, { Node.new() }), { 0, 0 })
		assert.eq(sized({ width = 5, height = 5, overflow = "scroll", scrollbarWidth = 15 }), { 0, 0 })
		for _, size in sized({ width = -0, height = -0, padding = -0 }) do
			assert.eq(1 / size, math.huge)
		end
	end)

	suite:case("returns to 0 in hidden subtrees", function(assert)
		const child = Node.new({ width = 30.5, height = 12 })
		const parent = Node.new({ flexDirection = "column" }, { child })
		const root = Node.new({ flexDirection = "column" }, { parent })
		Flow.computeLayout(root)
		assert.eq(contentOf(child), { 30.5, 12 })
		parent:setStyle({ display = "none" })
		Flow.computeLayout(root)
		assert.eq(contentOf(child), { 0, 0 })
		assert.eq(contentOf(parent), { 0, 0 })
	end)

	suite:case("equals the known size of a measure function", function(assert)
		math.randomseed(1)
		for trial = 1, 2000 do
			-- Odd multiples of 1/128 are the hardest: the slightest error rounds them to another 1/64.
			const style: Flow.StyleInput = {
				boxSizing = if trial % 2 == 0 then "content-box" else "border-box",
				width = 100 + math.random(0, 12800) / 128,
				height = 100 + math.random(0, 12800) / 128,
				padding = math.random(0, 100) / 10,
				borderLeft = math.random(0, 100) / 30,
				borderTop = math.random(0, 100) / 30,
				overflow = if trial % 3 == 0 then "scroll" else "visible",
				scrollbarWidth = math.random(0, 100) / 10,
			}
			const node = Node.new(style)
			local width: number?, height: number? = nil, nil
			node:setMeasure(function(knownWidth, knownHeight)
				width, height = knownWidth, knownHeight
				return 0, 0
			end)
			Flow.computeLayout(node)
			assert.eq(contentOf(node), { width, height }, `trial {trial}`)
		end
	end)

	suite:case("stays finite for very large sizes", function(assert)
		const node = Node.new({ width = 1e37, height = 1e37 })
		local width: number?, height: number? = nil, nil
		node:setMeasure(function(knownWidth, knownHeight)
			width, height = knownWidth, knownHeight
			return 0, 0
		end)
		Flow.computeLayout(node)
		for _, size in { width or math.huge, height or math.huge, contentOf(node)[1], contentOf(node)[2] } do
			assert.that(math.isfinite(size) and size > 0.9e37, tostring(size))
		end
	end)

	suite:case("never gives text less than it asked for, up to 262,144 pixels", function(assert)
		math.randomseed(1)
		for trial = 1, 500 do
			const asked = math.random(131_072 * 64, 262_000 * 64) / 64
			-- Multiples of 1/128 put the sums halfway between two multiples of 1/64.
			const node =
				Node.new({ paddingLeft = math.random(0, 1280) / 128, paddingRight = math.random(0, 1280) / 128 })
			node:setMeasure(function()
				return asked, 10
			end)
			Flow.computeLayout(node)
			const extra = node.layout.unroundedContentWidth - asked
			assert.that(extra >= 0 and extra <= 1 / 64, `trial {trial}: {extra} more than {asked}`)
		end
	end)

	suite:case("never adds a line to text that is wrapped again", function(assert)
		math.randomseed(1)
		const function fraction(maximum: number): number
			return math.random() * maximum
		end
		for trial = 1, 3000 do
			const wrap = randomText(trial % 2 == 0)
			const label = Node.new({
				boxSizing = if math.random() < 0.5 then "content-box" else "border-box",
				width = if math.random() < 0.3 then 30 + fraction(200) else nil,
				minWidth = if math.random() < 0.2 then fraction(150) else nil,
				maxWidth = if math.random() < 0.3 then 30 + fraction(200) else nil,
				paddingLeft = fraction(10),
				paddingRight = fraction(10),
				border = fraction(3),
				overflowY = if math.random() < 0.3 then "scroll" else "visible",
				scrollbarWidth = fraction(12),
			})
			local lines = 0
			label:setMeasure(function(knownWidth, _, availableWidth)
				const space = knownWidth
					or if type(availableWidth) == "number"
						then availableWidth
						elseif availableWidth == "min-content" then 0
						else math.huge
				const count, widest = wrap(space)
				lines = count
				return widest, count * 12.3
			end)
			local root = label
			for _ = 1, math.random(0, 5) do
				root = Node.new({ flexDirection = "column", padding = fraction(10), margin = fraction(5) }, { root })
			end
			const width: Flow.AvailableSpace = if math.random() < 0.3 then "max-content" else 50 + fraction(400)
			Flow.computeLayout(root, { width = width })
			const linesAgain = wrap(label.layout.unroundedContentWidth)
			assert.that(linesAgain <= lines, `trial {trial}: {lines} became {linesAgain}`)
		end
	end)
end)

const function scrollOf(node: Node): { number }
	return { node.layout.scrollWidth, node.layout.scrollHeight }
end

--- A box of 50 by 20 with a border of 2 and a padding of 5, holding a child of 80 by 30 that does not shrink.
const function overflowing(style: Flow.StyleInput): (Node, Node)
	const full: Flow.StyleInput = { width = 50, height = 20, border = 2, padding = 5 }
	for property, value in style :: { read [string]: unknown } do
		(full :: { [string]: unknown })[property] = value
	end
	const child = Node.new({ width = 80, height = 30, flexShrink = 0 })
	return Node.new(full, { child }), child
end

test.suite("Scroll sizes", function(suite)
	suite:case(
		"are the size of the content inside the border, and at least the area it is seen through",
		function(assert)
			const function scrolled(style: Flow.StyleInput): { number }
				const box = overflowing(style)
				Flow.computeLayout(box)
				return scrollOf(box)
			end
			-- The padding before the child, the child, and in a scroll container the padding after it.
			assert.eq(scrolled({}), { 85, 35 })
			assert.eq(scrolled({ overflow = "clip" }), { 85, 35 })
			assert.eq(scrolled({ overflow = "hidden" }), { 90, 40 })
			assert.eq(scrolled({ overflow = "scroll", scrollbarWidth = 15 }), { 90, 40 })
			-- Content beyond the side that the box is scrolled from, where its content starts, does not count. Chrome takes
			-- that side from `direction` alone in boxes that are not scroll containers, and gives 46 for the row-reverse one.
			assert.eq(scrolled({ direction = "rtl" }), { 85, 35 })
			assert.eq(scrolled({ flexDirection = "row-reverse" }), { 85, 35 })
			assert.eq(scrolled({ flexDirection = "row-reverse", overflow = "hidden" }), { 90, 40 })
			assert.eq(scrolled({ flexDirection = "column-reverse", overflow = "hidden" }), { 90, 40 })
			-- `wrap-reverse` scrolls from the other side on the cross axis: from the bottom in a row, from the right in a column.
			assert.eq(scrolled({ flexWrap = "wrap-reverse", overflow = "hidden" }), { 90, 40 })
			assert.eq(
				scrolled({ flexWrap = "wrap-reverse", flexDirection = "column", overflow = "hidden" }),
				{ 90, 40 }
			)
			assert.eq(scrolled({ flexWrap = "wrap-reverse" }), { 85, 35 })

			const small = Node.new({ width = 50, height = 40, border = 2, overflow = "scroll", scrollbarWidth = 15 })
			Flow.computeLayout(small)
			assert.eq(scrollOf(small), { 31, 21 })
		end
	)

	suite:case("take in the margin areas of flex items in every box, as CSS Overflow 3 does", function(assert)
		const function scrolled(overflow: "visible" | "hidden", item: Flow.StyleInput): { number }
			const box = Node.new({ width = 50, height = 20, overflow = overflow, alignItems = "flex-start" }, {
				Node.new(item),
			})
			Flow.computeLayout(box)
			return scrollOf(box)
		end
		-- An item of 40 by 10 with margins that reach past the box. Chrome 156 counts them only in a scroll container,
		-- and gives 50 by 20 for the visible box.
		const item: Flow.StyleInput = { width = 40, height = 10, marginRight = 30, marginBottom = 25, flexShrink = 0 }
		assert.eq(scrolled("visible", item), { 70, 35 })
		assert.eq(scrolled("hidden", item), { 70, 35 })
		-- A border box with zero area does not count, but the margin area of an empty item does. Chrome 156 counts it
		-- only in a scroll container, and gives 50 by 20 for the visible box.
		const empty: Flow.StyleInput = { width = 80, height = 0, marginBottom = 30, flexShrink = 0 }
		assert.eq(scrolled("visible", empty), { 80, 30 })
		assert.eq(scrolled("hidden", empty), { 80, 30 })
	end)

	suite:case("are rounded by their edges, like the box", function(assert)
		math.randomseed(1)
		for _ = 1, 200 do
			const offset = math.random(0, 63) / 64
			const border = math.random(0, 63) / 64
			const width = 40 + math.random(0, 63) / 64
			const child = Node.new({ width = math.random(0, 3200) / 64, height = 1, flexShrink = 0 })
			const box = Node.new({ marginLeft = offset, width = width, height = 10, border = border }, { child })
			Flow.computeLayout(box)
			const layout = box.layout
			const inside = layout.width - layout.borderLeft - layout.borderRight
			-- Rounded where the edges are on the page, which `x` leaves out.
			const start = offset + border
			const finish = start + child.layout.unroundedContentWidth
			const expected = math.max(math.floor(finish + 0.5) - math.floor(start + 0.5), inside)
			assert.eq(layout.scrollWidth, expected)
		end

		-- The child's right edge is at 10.625 on the page, and rounds to 11. Chrome rounds the size, and gives 10.
		const box = Node.new(
			{ marginLeft = 0.375, width = 5 },
			{ Node.new({ width = 10.25, height = 1, flexShrink = 0 }) }
		)
		Flow.computeLayout(box)
		assert.eq(box.layout.scrollWidth, 11)
		Flow.computeLayout(box, { rounding = false })
		assert.eq(box.layout.scrollWidth, 10.25)

		-- In a right-to-left box the vertical scrollbar is on the left, so the area starts after it, at 16 on the page.
		const scroller =
			Node.new({ marginLeft = 0.5, width = 50, direction = "rtl", overflow = "scroll", scrollbarWidth = 15.5 })
		Flow.computeLayout(scroller)
		assert.eq(scroller.layout.scrollWidth, 35)
	end)

	suite:case("stay the same in a layout that finds nothing changed", function(assert)
		-- A scroll container, and a box that is positioned in a containing block above the nodes in between.
		const function build(): (Node, { Node })
			const box = overflowing({ overflow = "hidden" })
			const placed = Node.new({ position = "absolute", left = 30.5, top = 12.25, width = 40, height = 30 })
			const between = Node.new({ marginLeft = 0.25 }, { box, Node.new({}, { placed }) })
			const block = Node.new({ position = "relative", width = 60, height = 20.5 }, { between })
			const root = Node.new({ width = 200, padding = 0.5 }, { block })
			return root, { box, between, block, root }
		end
		const function scrollSizes(nodes: { Node }): { { number } }
			const sizes = {}
			for _, node in nodes do
				table.insert(sizes, scrollOf(node))
			end
			return sizes
		end
		const root, nodes = build()
		Flow.computeLayout(root)
		const before = scrollSizes(nodes)
		assert.eq(before, { { 90, 40 }, { 50, 20 }, { 70, 42 }, { 200, 43 } })
		Flow.computeLayout(root)
		assert.eq(scrollSizes(nodes), before)
		-- As a new tree would get them, after the walk publishes the nodes below the root again.
		Flow.computeLayout(root, { rounding = false })
		Flow.computeLayout(root)
		assert.eq(scrollSizes(nodes), before)
	end)

	suite:case("change when only the overflow of a node does", function(assert)
		const box, child = overflowing({})
		const middle = Node.new({ alignItems = "flex-start" }, { box })
		const root = Node.new({ width = 200 }, { middle })
		Flow.computeLayout(root)
		assert.eq(scrollOf(box), { 85, 35 })
		assert.eq(scrollOf(middle), { 87, 37 })
		box:setStyle({ width = 50, height = 20, border = 2, padding = 5, overflow = "hidden" })
		Flow.computeLayout(root)
		assert.eq(scrollOf(box), { 90, 40 })
		-- What sticks out of a scroll container does not count in its parent.
		assert.eq(scrollOf(middle), { 50, 20 })
		assert.eq({ child.layout.width, child.layout.height }, { 80, 30 })
	end)
end)
