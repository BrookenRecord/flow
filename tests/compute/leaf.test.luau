const Dispatch = require("../../src/compute/dispatch")
const Flow = require("../../src")
const test = require("@std/test")
const text = require("../support/text")

const Node = Flow.Node

type Node = Flow.Node

const function leaf(style: Flow.StyleInput, measure: Flow.MeasureFunction?): Node
	const node = Node.new(style)
	node:setMeasure(measure)
	return node
end

const function sizeOf(node: Node, options: Flow.LayoutOptions?): { number }
	Flow.computeLayout(node, options)
	return { node.layout.width, node.layout.height }
end

const function fixed(width: number, height: number): Flow.MeasureFunction
	return function()
		return width, height
	end
end

--- An image that keeps its proportions when one side is known.
const function image(width: number, height: number): Flow.MeasureFunction
	return function(knownWidth, knownHeight)
		if knownWidth then
			return knownWidth, knownHeight or knownWidth * height / width
		elseif knownHeight then
			return knownHeight * width / height, knownHeight
		end
		return width, height
	end
end

--- Returns a measure function with a fixed result, and a list that gains the arguments of every call as text.
const function recorder(width: number, height: number): (Flow.MeasureFunction, { string })
	const calls: { string } = {}
	const function measure(
		knownWidth: number?,
		knownHeight: number?,
		availableWidth: Flow.AvailableSpace,
		availableHeight: Flow.AvailableSpace
	): (number, number)
		table.insert(calls, `{knownWidth} {knownHeight} {availableWidth} {availableHeight}`)
		return width, height
	end
	return measure, calls
end

--- How far a scroll container can scroll on each axis, as Chrome reports it: the content's extent beyond the padding box.
const function scrollRange(node: Node): { number }
	const client = vector.max(node._size - node._borderStart - node._borderEnd - node._scrollbarSize, vector.zero)
	const range = if node._style.direction == "rtl"
		then vector.create(-node._overflowStart.x, node._overflowEnd.y - client.y)
		else node._overflowEnd - client
	return { math.max(range.x, 0), math.max(range.y, 0) }
end

type Properties = { read [string]: unknown }

const PADDING: Properties = { paddingTop = 2, paddingLeft = 8, paddingBottom = 6, paddingRight = 4 }
const BORDER: Properties = { borderTop = 1, borderLeft = 7, borderBottom = 5, borderRight = 3 }

type RecordedCase = {
	styles: { Properties },
	words: string?,
	options: Flow.LayoutOptions?,
	--- x, y, width, height.
	box: { number },
	--- The box when `boxSizing` is "content-box", if it differs.
	contentBox: { number }?,
	scroll: { number }?,
}

--- The shapes in Taffy's `tests/xml/leaf`, with the results recorded from Chrome.
const RECORDED: { [string]: RecordedCase } = {
	["scrollbars affect available space, x"] = {
		styles = { { overflowX = "scroll", scrollbarWidth = 15, width = 45, height = 45, position = "absolute" } },
		words = string.rep("H", 21),
		box = { 0, 0, 45, 45 },
		scroll = { 165, 0 },
	},
	["scrollbars affect available space, y"] = {
		styles = { { overflowY = "scroll", scrollbarWidth = 15, width = 45, height = 45, position = "absolute" } },
		words = string.rep("H", 21),
		box = { 0, 0, 45, 45 },
		scroll = { 180, 0 },
	},
	["scrollbars overridden by max size"] = {
		styles = { { overflow = "scroll", scrollbarWidth = 15, maxWidth = 2, maxHeight = 4 } },
		box = { 0, 0, 2, 4 },
		scroll = { 0, 0 },
	},
	["scrollbars overridden by size"] = {
		styles = { { overflow = "scroll", scrollbarWidth = 15, width = 2, height = 4 } },
		box = { 0, 0, 2, 4 },
		scroll = { 0, 0 },
	},
	["scrollbars take up space, both"] = {
		styles = { { overflow = "scroll", scrollbarWidth = 15 } },
		words = "HH",
		box = { 0, 0, 35, 25 },
		scroll = { 0, 0 },
	},
	["scrollbars take up space, x"] = {
		styles = { { overflowX = "scroll", scrollbarWidth = 15 } },
		words = "HH",
		box = { 0, 0, 20, 25 },
		scroll = { 0, 0 },
	},
	["scrollbars take up space, y"] = {
		styles = { { overflowY = "scroll", scrollbarWidth = 15 } },
		words = "HH",
		box = { 0, 0, 35, 10 },
		scroll = { 0, 0 },
	},
	["padding and border override max size"] = {
		styles = { { maxWidth = 12, maxHeight = 12 }, PADDING, BORDER },
		box = { 0, 0, 22, 14 },
	},
	["padding and border override min size"] = {
		styles = { { minWidth = 0, minHeight = 0 }, PADDING, BORDER },
		box = { 0, 0, 22, 14 },
	},
	["padding and border override size"] = {
		styles = { { width = 12, height = 12 }, PADDING, BORDER },
		box = { 0, 0, 22, 14 },
		contentBox = { 0, 0, 34, 26 },
	},
	["shrink to fit excludes margin"] = {
		styles = { { position = "relative", marginLeft = 20 } },
		words = "HH HH HH HH HH HH HH HH HH HH",
		options = { width = 100 },
		box = { 20, 0, 80, 30 },
	},
	["content and border"] = {
		styles = { { borderTop = 2, borderLeft = 8, borderBottom = 6, borderRight = 4 } },
		words = "HHHH",
		box = { 0, 0, 52, 18 },
	},
	["content and padding"] = {
		styles = { PADDING },
		words = "HHHH",
		box = { 0, 0, 52, 18 },
	},
	["content, padding and border"] = {
		styles = { PADDING, BORDER },
		words = "HHHH",
		box = { 0, 0, 62, 24 },
	},
}

test.suite("Leaf conformance", function(suite)
	for name, case in RECORDED do
		suite:case(name, function(assert)
			for _, boxSizing in { "border-box", "content-box" } do
				for _, direction in { "ltr", "rtl" } do
					const style: { [string]: unknown } = { boxSizing = boxSizing, direction = direction }
					for _, properties in case.styles do
						for property, value in properties do
							style[property] = value
						end
					end
					-- Built one property at a time, which the type of a style does not allow. `Node.new` validates it.
					const words = case.words
					const node = leaf(style :: Flow.StyleInput, if words then text(words) else nil)
					Flow.computeLayout(node, case.options)
					const label = `{boxSizing} {direction}`
					const layout = node.layout
					const expected = if boxSizing == "content-box" then case.contentBox or case.box else case.box
					assert.eq({ layout.x, layout.y, layout.width, layout.height }, expected, label)
					if case.scroll then
						assert.eq(scrollRange(node), case.scroll, label)
					end
				end
			end
		end)
	end
end)

test.suite("Leaf measuring", function(suite)
	suite:case("wraps padded text inside its padding", function(assert)
		-- 50 wide leaves 30 for text, so the third word needs a second line.
		assert.eq(sizeOf(leaf({ width = 50, padding = 10 }, text("H HH H"))), { 50, 40 })
		assert.eq(sizeOf(leaf({ padding = 10 }, text("H HH H")), { width = 50 }), { 50, 40 })
	end)

	suite:case("keeps an image's proportions when the style fixes one side", function(assert)
		assert.eq(sizeOf(leaf({ width = 50 }, image(200, 100))), { 50, 25 })
		assert.eq(sizeOf(leaf({ height = 50 }, image(200, 100))), { 100, 50 })
	end)

	suite:case("passes decided sizes as known, of the content box and after clamping", function(assert)
		const function argumentsFor(style: Flow.StyleInput, options: Flow.LayoutOptions?): { string }
			const measure, calls = recorder(1, 1)
			Flow.computeLayout(leaf(style, measure), options)
			return calls
		end
		assert.eq(argumentsFor({}), { "nil nil max-content max-content" })
		assert.eq(argumentsFor({}, { width = "min-content", height = 70 }), { "nil nil min-content 70" })
		assert.eq(argumentsFor({ width = 100, maxWidth = 80, minHeight = 60, height = 5 }), { "80 60 80 60" })
		const padded: Flow.StyleInput =
			{ width = 100, padding = 10, border = 2, overflowY = "scroll", scrollbarWidth = 6 }
		assert.eq(argumentsFor(padded, { height = 50 }), { "70 nil 70 26" })
	end)

	suite:case("never passes negative sizes", function(assert)
		const measure, calls = recorder(0, 0)
		Flow.computeLayout(leaf({ width = 5, overflow = "scroll", scrollbarWidth = 15 }, measure), { height = 5 })
		Flow.computeLayout(leaf({ height = 5, overflow = "scroll", scrollbarWidth = 15 }, measure))
		assert.eq(calls, { "0 nil 0 0", "nil 0 max-content 0" })
	end)

	suite:case("limits definite space to the node's minimum and maximum", function(assert)
		assert.eq(sizeOf(leaf({ maxWidth = 30 }, text("HH HH")), { width = 100 }), { 30, 20 })
		const measure, calls = recorder(0, 0)
		const limits: Flow.StyleInput = { minWidth = 70, minHeight = 60, maxWidth = 90, maxHeight = 80 }
		for _, space in { { 40, 30 }, { 75, 65 }, { 100, 100 } } do
			Flow.computeLayout(leaf(limits, measure), { width = space[1], height = space[2] })
		end
		assert.eq(calls, { "nil nil 70 60", "nil nil 75 65", "nil nil 90 80" })
	end)

	suite:case("lets the minimum beat the maximum for the space too", function(assert)
		const measure, calls = recorder(0, 0)
		const limits: Flow.StyleInput = { minWidth = 100, maxWidth = 50, minHeight = 80, maxHeight = 40 }
		for _, space in { 30, 70, 200 } do
			Flow.computeLayout(leaf(limits, measure), { width = space, height = space })
		end
		Flow.computeLayout(leaf(limits, measure))
		assert.eq(calls, table.create(4, "nil nil 100 80"))
	end)

	suite:case("lets the maximum replace max-content", function(assert)
		const words = "HH HH HH HH"
		assert.eq(sizeOf(leaf({ maxWidth = 50 }, text(words))), { 50, 20 })
		assert.eq(sizeOf(leaf({ maxWidth = 50, padding = 10 }, text(words))), { 50, 60 })
		const measure, calls = recorder(0, 0)
		Flow.computeLayout(leaf({ maxHeight = 50, padding = 10 }, measure))
		Flow.computeLayout(leaf({ maxWidth = 5, minHeight = 50, padding = 10 }, measure))
		assert.eq(calls, { "nil nil max-content 30", "nil nil 0 max-content" })
	end)

	suite:case("lets a minimum larger than the insets replace min-content", function(assert)
		const smallest: Flow.LayoutOptions = { width = "min-content", height = "min-content" }
		assert.eq(sizeOf(leaf({ minWidth = 70 }, text("HH HH HH HH")), smallest), { 70, 20 })
		const measure, calls = recorder(0, 0)
		Flow.computeLayout(leaf({ minHeight = 50, padding = 10 }, measure), smallest)
		Flow.computeLayout(leaf({ minWidth = 20, maxHeight = 50, padding = 10 }, measure), smallest)
		assert.eq(calls, { "nil nil min-content 30", "nil nil min-content min-content" })
	end)

	suite:case("compares each side's minimum with the insets of that side", function(assert)
		const smallest: Flow.LayoutOptions = { width = "min-content", height = "min-content" }
		const measure, calls = recorder(0, 0)
		-- 30 exceeds the insets of only one side: the vertical ones first, then the horizontal ones.
		for _, padding in { { 20, 5 }, { 5, 20 } } do
			const style: Flow.StyleInput = {
				minWidth = 30,
				minHeight = 30,
				paddingLeft = padding[1],
				paddingRight = padding[1],
				paddingTop = padding[2],
				paddingBottom = padding[2],
			}
			Flow.computeLayout(leaf(style, measure), smallest)
		end
		assert.eq(calls, { "nil nil min-content 20", "nil nil 20 min-content" })
	end)

	suite:case("rounds results up, and the sizes it passes to the nearest, to 1/64", function(assert)
		const exact: Flow.LayoutOptions = { rounding = false }
		assert.eq(sizeOf(leaf({}, fixed(10 + 1 / 1000, 1 / 128)), exact), { 10 + 1 / 64, 1 / 64 })
		assert.eq(sizeOf(leaf({}, fixed(10 + 3 / 64, 7)), exact), { 10 + 3 / 64, 7 })
		const measure, calls = recorder(0, 0)
		Flow.computeLayout(leaf({ width = 10.01, maxHeight = 10.02 }, measure))
		Flow.computeLayout(leaf({ height = 10.01 }, measure), { width = 10.02 })
		assert.eq(calls, { "10.015625 nil 10.015625 10.015625", "nil 10.015625 10.015625 10.015625" })
	end)

	suite:case("keeps the known size for the box and the real one for overflow", function(assert)
		const node = leaf({ width = 50, height = 20, padding = 5 }, fixed(120, 80))
		assert.eq(sizeOf(node), { 50, 20 })
		assert.that(node._overflowStart == vector.zero)
		assert.that(node._overflowEnd == vector.create(125, 85))
	end)

	suite:case("measures overflow to the left in RTL", function(assert)
		const node =
			leaf({ direction = "rtl", width = 50, height = 20, paddingLeft = 5, paddingRight = 3 }, fixed(120, 8))
		Flow.computeLayout(node)
		assert.that(node._overflowStart == vector.create(-73, 0))
		assert.that(node._overflowEnd == vector.create(50, 8))
	end)

	suite:case("includes the padding after the content in a scroll container's overflow", function(assert)
		const function overflow(axes: Flow.StyleInput, direction: "ltr" | "rtl"): Node
			const node = leaf({
				direction = direction,
				overflowX = axes.overflowX,
				overflowY = axes.overflowY,
				width = 50,
				paddingLeft = 5,
				paddingRight = 3,
				paddingBottom = 7,
			}, fixed(120, 8))
			Flow.computeLayout(node)
			return node
		end
		const containers: { Flow.StyleInput } =
			{ { overflowX = "hidden" }, { overflowX = "scroll" }, { overflowY = "hidden" }, { overflowY = "scroll" } }
		for _, axes in containers do
			const label = `{axes.overflowX} {axes.overflowY}`
			assert.that(overflow(axes, "ltr")._overflowEnd == vector.create(128, 15), label)
			assert.that(overflow(axes, "rtl")._overflowStart == vector.create(-78, 0), label)
			assert.that(overflow(axes, "rtl")._overflowEnd == vector.create(50, 15), label)
		end
		assert.that(overflow({ overflow = "clip" }, "ltr")._overflowEnd == vector.create(125, 8))
	end)

	suite:case("has no overflow to the left in RTL when the content fits", function(assert)
		const node = leaf({ direction = "rtl", width = 50 }, fixed(10, 8))
		Flow.computeLayout(node)
		assert.that(node._overflowStart == vector.zero)
		assert.that(node._overflowEnd == vector.create(50, 8))
	end)

	suite:case("rejects unusable results and points at the measure function", function(assert)
		const function returning(width: unknown, height: unknown): Flow.MeasureFunction
			return function()
				-- The signature rejects the mistakes that this test makes on purpose.
				return width :: number, height :: number
			end
		end
		const measures: { [string]: Flow.MeasureFunction } = {
			["1 and nil"] = returning(1, nil),
			["nil and nil"] = returning(nil, nil),
			["nan and 1"] = returning(math.nan, 1),
			["1 and inf"] = returning(1, math.huge),
			["-1 and 1"] = returning(-1, 1),
			["1 and 1e+300"] = returning(1, 1e300),
			['"1" and 1'] = returning("1", 1),
		}
		for got, measure in measures do
			const node = leaf({}, measure)
			const succeeded, message = pcall(function()
				Flow.computeLayout(node)
			end)
			assert.that(not succeeded, got)
			const source, line = debug.info(measure, "sl")
			const expected = "a width and a height, both non-negative finite numbers"
			assert.eq(
				tostring(message),
				`{source}:{line}: Expected the measure function to return {expected}, got {got}`
			)
		end
	end)
end)

test.suite("Leaf sizing", function(suite)
	suite:case("applies sizes to the border box or the content box", function(assert)
		const function sized(boxSizing: "border-box" | "content-box"): { number }
			return sizeOf(leaf({ boxSizing = boxSizing, width = 100, minHeight = 30, padding = 10, border = 1 }))
		end
		assert.eq(sized("border-box"), { 100, 30 })
		assert.eq(sized("content-box"), { 122, 52 })
	end)

	suite:case("resolves percentages of a known parent and ignores them otherwise", function(assert)
		const style: Flow.StyleInput = { width = "50%", minHeight = "25%", maxHeight = "40%", padding = "10%" }
		assert.eq(sizeOf(leaf(style), { width = 200, height = 100 }), { 100, 40 })
		assert.eq(sizeOf(leaf(style), { width = 200 }), { 100, 40 })
		assert.eq(sizeOf(leaf(style, fixed(7, 90)), { width = 200, height = 150 }), { 100, 60 })
		assert.eq(sizeOf(leaf(style, fixed(7, 9))), { 7, 9 })
		assert.eq(sizeOf(leaf(style, fixed(7, 9)), { width = "min-content" }), { 7, 9 })
	end)

	suite:case("lets the minimum beat the maximum", function(assert)
		const style: Flow.StyleInput = { width = 10, minWidth = 50, maxWidth = 30, minHeight = 40, maxHeight = 20 }
		assert.eq(sizeOf(leaf(style)), { 50, 40 })
	end)

	suite:case("clamps content to the minimum and maximum", function(assert)
		const style: Flow.StyleInput = { minWidth = 20, maxWidth = 40, minHeight = 20, maxHeight = 40 }
		assert.eq(sizeOf(leaf(style, fixed(10, 100))), { 20, 40 })
	end)

	-- The shapes and results of the unit tests in Taffy's `compute/leaf.rs`.
	suite:case("works out a missing side from the aspect ratio", function(assert)
		assert.eq(sizeOf(leaf({ width = 100, height = 20, aspectRatio = 2 })), { 100, 20 })
		assert.eq(sizeOf(leaf({ width = 100, aspectRatio = 2 })), { 100, 50 })
		assert.eq(sizeOf(leaf({ height = 100, aspectRatio = 2 })), { 200, 100 })
		assert.eq(sizeOf(leaf({ height = 100, maxHeight = 25, aspectRatio = 2 })), { 50, 25 })
		assert.eq(sizeOf(leaf({ width = 100, maxHeight = 25, aspectRatio = 2 })), { 100, 25 })
		assert.eq(sizeOf(leaf({ minWidth = 100, aspectRatio = 2 })), { 100, 50 })
		assert.eq(sizeOf(leaf({ minHeight = 50, aspectRatio = 2 })), { 100, 50 })
		assert.eq(sizeOf(leaf({ minWidth = 100, height = 20, aspectRatio = 2 })), { 100, 50 })
		assert.eq(sizeOf(leaf({ minWidth = 100, minHeight = 10, height = 20, aspectRatio = 2 })), { 100, 20 })
	end)

	suite:case("applies the aspect ratio to the box that `boxSizing` names", function(assert)
		const function sized(maxWidth: number?): { number }
			return sizeOf(leaf({
				boxSizing = "content-box",
				width = 80,
				maxWidth = maxWidth,
				paddingRight = 20,
				borderTop = 4,
				aspectRatio = 2,
			}))
		end
		assert.eq(sized(), { 100, 44 })
		assert.eq(sized(60), { 80, 34 })
		const fromHeight: Flow.StyleInput =
			{ boxSizing = "content-box", height = 40, paddingRight = 20, borderTop = 4, aspectRatio = 2 }
		assert.eq(sizeOf(leaf(fromHeight)), { 100, 44 })
		const function around(boxSizing: "border-box" | "content-box"): { number }
			return sizeOf(leaf({ boxSizing = boxSizing, padding = 10, aspectRatio = 2 }, fixed(100, 10)))
		end
		assert.eq(around("border-box"), { 120, 60 })
		assert.eq(around("content-box"), { 120, 70 })
	end)

	suite:case("never makes content shorter than the aspect ratio asks, but lets it grow", function(assert)
		assert.eq(sizeOf(leaf({ aspectRatio = 2 }, fixed(100, 10))), { 100, 50 })
		assert.eq(sizeOf(leaf({ aspectRatio = 2 }, fixed(100, 80))), { 100, 80 })
		assert.eq(sizeOf(leaf({ aspectRatio = 2, maxHeight = 25 }, fixed(100, 10))), { 100, 25 })
	end)
end)

test.suite("Leaf requests", function(suite)
	suite:case("prefer known sizes to the style, within the minimum and maximum", function(assert)
		const function sized(style: Flow.StyleInput, width: number?, height: number?): vector
			const huge = math.huge
			return Dispatch.compute(leaf(style), "measureBoth", false, width, height, nil, nil, huge, huge)
		end
		assert.that(sized({ width = 100, height = 20, aspectRatio = 2 }, 120) == vector.create(120, 20))
		assert.that(sized({ width = 100, aspectRatio = 2 }, 120) == vector.create(120, 60))
		assert.that(sized({ aspectRatio = 2 }, 100, 20) == vector.create(100, 20))
		assert.that(sized({ maxWidth = 80, padding = 5 }, 120, 0) == vector.create(80, 10))
	end)

	suite:case("let content outgrow the aspect ratio when only the parent knows a side", function(assert)
		const node = leaf({ aspectRatio = 2 }, fixed(120, 80))
		const size = Dispatch.compute(node, "measureBoth", false, 100, nil, nil, nil, math.huge, math.huge)
		assert.that(size == vector.create(100, 80))
		const tall = Dispatch.compute(node, "measureBoth", false, nil, 20, nil, nil, math.huge, math.huge)
		assert.that(tall == vector.create(120, 20))
	end)

	suite:case("can ignore the size styles, but not padding, border and scrollbars", function(assert)
		const measure, calls = recorder(7, 9)
		const node = leaf({
			width = 100,
			minHeight = 50,
			maxWidth = 5,
			aspectRatio = 0.5,
			padding = 2,
			border = 1,
			overflowY = "scroll",
			scrollbarWidth = 4,
		}, measure)
		const size = Dispatch.compute(node, "measureBoth", true, nil, nil, nil, nil, 40, math.huge)
		assert.that(size == vector.create(17, 15))
		assert.eq(calls, { "nil nil 30 max-content" })
	end)

	suite:case("call the measure function only when something is left to find out", function(assert)
		const measure, calls = recorder(7, 9)
		const node = leaf({ width = 100, height = 20 }, measure)
		Dispatch.compute(node, "measureBoth", false, nil, nil, nil, nil, math.huge, math.huge)
		assert.eq(#calls, 0)
		Dispatch.compute(node, "measureHeight", true, 100, nil, nil, nil, math.huge, math.huge)
		assert.eq(#calls, 1)
		-- A full layout needs the content's real size for its overflow.
		Dispatch.compute(node, "layout", false, nil, nil, nil, nil, math.huge, math.huge)
		assert.eq(#calls, 2)
	end)
end)
