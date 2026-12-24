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

--- What a layout of a node without children first passes to its measure function, as text. A root without a width is
--- then measured again, at the width that this one gave.
const function firstCall(style: Flow.StyleInput, options: Flow.LayoutOptions?): string
	const measure, calls = recorder(1, 1)
	Flow.computeLayout(leaf(style, measure), options)
	return calls[1]
end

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
		assert.eq(firstCall({}), "nil nil max-content max-content")
		assert.eq(firstCall({}, { width = "min-content", height = 70 }), "nil nil min-content 70")
		assert.eq(firstCall({ width = 100, maxWidth = 80, minHeight = 60, height = 5 }), "80 60 80 60")
		const padded: Flow.StyleInput =
			{ width = 100, padding = 10, border = 2, overflowY = "scroll", scrollbarWidth = 6 }
		assert.eq(firstCall(padded, { height = 50 }), "70 nil 70 26")
	end)

	suite:case("reserves no room for scrollbars when overflow is hidden", function(assert)
		const style: Flow.StyleInput = { overflow = "hidden", scrollbarWidth = 15 }
		assert.eq(sizeOf(leaf(style, fixed(10, 10)), { width = 100, height = 100 }), { 10, 10 })
		assert.eq(firstCall(style, { width = 100, height = 100 }), "nil nil 100 100")
	end)

	suite:case("never passes negative sizes", function(assert)
		const measure, calls = recorder(0, 0)
		Flow.computeLayout(leaf({ width = 5, overflow = "scroll", scrollbarWidth = 15 }, measure), { height = 5 })
		Flow.computeLayout(leaf({ height = 5, overflow = "scroll", scrollbarWidth = 15 }, measure))
		assert.eq(calls, { "0 nil 0 0", "nil 0 max-content 0", "0 0 0 0" })
	end)

	suite:case("measures a root without a width in the available space, then at the width that gives", function(assert)
		const measure, calls = recorder(30, 10)
		Flow.computeLayout(leaf({ padding = 5 }, measure), { width = 100, height = 50 })
		assert.eq(calls, { "nil nil 90 40", "30 nil 30 40" })
	end)

	suite:case("limits definite space to the node's minimum and maximum", function(assert)
		assert.eq(sizeOf(leaf({ maxWidth = 30 }, text("HH HH")), { width = 100 }), { 30, 20 })
		const limits: Flow.StyleInput = { minWidth = 70, minHeight = 60, maxWidth = 90, maxHeight = 80 }
		assert.eq(firstCall(limits, { width = 40, height = 30 }), "nil nil 70 60")
		assert.eq(firstCall(limits, { width = 75, height = 65 }), "nil nil 75 65")
		assert.eq(firstCall(limits, { width = 100, height = 100 }), "nil nil 90 80")
	end)

	suite:case("lets the minimum beat the maximum for the space too", function(assert)
		const limits: Flow.StyleInput = { minWidth = 100, maxWidth = 50, minHeight = 80, maxHeight = 40 }
		for _, space in { 30, 70, 200 } do
			assert.eq(firstCall(limits, { width = space, height = space }), "nil nil 100 80")
		end
		assert.eq(firstCall(limits), "nil nil 100 80")
	end)

	suite:case("lets the maximum replace max-content", function(assert)
		const words = "HH HH HH HH"
		assert.eq(sizeOf(leaf({ maxWidth = 50 }, text(words))), { 50, 20 })
		assert.eq(sizeOf(leaf({ maxWidth = 50, padding = 10 }, text(words))), { 50, 60 })
		assert.eq(firstCall({ maxHeight = 50, padding = 10 }), "nil nil max-content 30")
		assert.eq(firstCall({ maxWidth = 5, minHeight = 50, padding = 10 }), "nil nil 0 max-content")
	end)

	suite:case("lets a minimum larger than the insets replace min-content", function(assert)
		const smallest: Flow.LayoutOptions = { width = "min-content", height = "min-content" }
		assert.eq(sizeOf(leaf({ minWidth = 70 }, text("HH HH HH HH")), smallest), { 70, 20 })
		assert.eq(firstCall({ minHeight = 50, padding = 10 }, smallest), "nil nil min-content 30")
		assert.eq(
			firstCall({ minWidth = 20, maxHeight = 50, padding = 10 }, smallest),
			"nil nil min-content min-content"
		)
	end)

	suite:case("compares each side's minimum with the insets of that side", function(assert)
		const smallest: Flow.LayoutOptions = { width = "min-content", height = "min-content" }
		const calls: { string } = {}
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
			table.insert(calls, firstCall(style, smallest))
		end
		assert.eq(calls, { "nil nil min-content 20", "nil nil 20 min-content" })
	end)

	suite:case("rounds results up, and the sizes it passes to the nearest, to 1/64", function(assert)
		const exact: Flow.LayoutOptions = { rounding = false }
		assert.eq(sizeOf(leaf({}, fixed(10 + 1 / 1000, 1 / 128)), exact), { 10 + 1 / 64, 1 / 64 })
		assert.eq(sizeOf(leaf({}, fixed(10 + 3 / 64, 7)), exact), { 10 + 3 / 64, 7 })
		assert.eq(firstCall({ width = 10.01, maxHeight = 10.02 }), "10.015625 nil 10.015625 10.015625")
		assert.eq(firstCall({ height = 10.01 }, { width = 10.02 }), "nil 10.015625 10.015625 10.015625")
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

		const bordered = leaf({ direction = "rtl", width = 50, borderLeft = 4, borderRight = 2 }, fixed(120, 8))
		Flow.computeLayout(bordered)
		assert.that(bordered._overflowStart == vector.create(-76, 0))
		assert.that(bordered._overflowEnd == vector.create(44, 8))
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

test.suite("Leaf baselines", function(suite)
	--- The baseline of a leaf whose measure function gives `baseline`, from the top of its border box.
	const function baselineOf(style: Flow.StyleInput, baseline: number?): number
		const node = leaf(style, function()
			return 20, 10, baseline
		end)
		const huge = math.huge
		const measured = Dispatch.compute(node, "measureBaseline", false, nil, nil, true, nil, nil, huge, huge).z
		Dispatch.compute(node, "layout", false, nil, nil, true, nil, nil, huge, huge)
		assert(node._baseline == measured, "a full layout and a measurement differ")
		return measured
	end

	suite:case("adds the padding and border above the content to the baseline", function(assert)
		assert.eq(baselineOf({}, 8), 8)
		assert.eq(baselineOf({ paddingTop = 3, borderTop = 2, padding = 1 }, 8), 8 + 3 + 2)
		-- Below the content, and the sides, do not count.
		assert.eq(baselineOf({ paddingBottom = 30, paddingLeft = 30, borderBottom = 4 }, 8), 8)
	end)

	suite:case("uses the bottom of the border box without a baseline", function(assert)
		-- CSS synthesizes the baseline of a flex item there.
		assert.eq(baselineOf({ padding = 2, border = 1 }, nil), 16)
		assert.eq(baselineOf({ height = 40, paddingBottom = 5 }, nil), 40)
		const empty = Node.new({ height = 7, width = 3 })
		const size = Dispatch.compute(empty, "measureBaseline", false, nil, nil, true, nil, nil, 50, 50)
		assert.eq(size.z, 7)
	end)

	suite:case("keeps a baseline outside the box", function(assert)
		-- Such as that of text above or below a box too small for it.
		assert.eq(baselineOf({ height = 4 }, 8), 8)
		assert.eq(baselineOf({ paddingTop = 2 }, -5), -3)
	end)

	suite:case("rounds the baseline to the nearest 1/64", function(assert)
		assert.eq(baselineOf({}, 8.3), math.floor(8.3 * 64 + 0.5) / 64)
		assert.eq(baselineOf({}, 1 / 128 - 1e-9), 0)
	end)

	suite:case("calls the measure function for a baseline even when both sides are known", function(assert)
		local calls = 0
		const node = leaf({ width = 30, height = 20 }, function()
			calls += 1
			return 5, 5, 4
		end)
		const huge = math.huge
		assert.eq(Dispatch.compute(node, "measureBoth", false, nil, nil, true, nil, nil, huge, huge).y, 20)
		assert.eq(calls, 0)
		assert.eq(Dispatch.compute(node, "measureBaseline", false, nil, nil, true, nil, nil, huge, huge).z, 4)
		assert.eq(calls, 1)
	end)

	suite:case("rejects a baseline that is not a finite number, and points at the measure function", function(assert)
		for _, baseline in { math.nan, math.huge, -math.huge, "8", true } :: { unknown } do
			const function measure(): (number, number, number?)
				-- The signature rejects the mistake that this test makes on purpose.
				return 10, 10, baseline :: number
			end
			const node = leaf({}, measure)
			const succeeded, message = pcall(function()
				Flow.computeLayout(node)
			end)
			assert.that(not succeeded)
			const source, line = debug.info(measure, "sl")
			const got = if type(baseline) == "boolean"
				then "boolean"
				elseif type(baseline) == "string" then `"{baseline}"`
				else tostring(baseline)
			assert.eq(
				tostring(message),
				`{source}:{line}: Expected the measure function to return a baseline that is a finite number, or none, got {got}`
			)
			assert.that(node:isDirty())
		end
	end)
end)

--- Values from Chrome 156, WebKit and Gecko, which agree on them unless a comment says otherwise.
test.suite("Leaf content alignment", function(suite)
	const SCREEN = { width = 200, height = 100, rounding = false }

	--- A node with content of 10 by 10 pixels, laid out as the second item of a row, and how far the baseline moves the
	--- empty item before it.
	const function aligned(style: Flow.StyleInput, rowStyle: Flow.StyleInput?): (Node, number)
		const node = leaf(style, text("H"))
		const empty = Node.new({ width = 5 })
		const row = Node.new(rowStyle or { width = 200, alignItems = "baseline" }, { empty, node })
		Flow.computeLayout(row, SCREEN)
		return node, empty.layout.y
	end

	const function offsetOf(style: Flow.StyleInput, rowStyle: Flow.StyleInput?): number
		return (aligned(style, rowStyle)).layout.contentOffsetY
	end

	suite:case("moves content and its baseline in a box with room to spare", function(assert)
		const offsets: { [string]: number } = {
			normal = 0,
			stretch = 0,
			start = 0,
			["flex-start"] = 0,
			["space-between"] = 0,
			["safe start"] = 0,
			["unsafe start"] = 0,
			center = 20,
			["space-around"] = 20,
			["space-evenly"] = 20,
			["safe center"] = 20,
			["unsafe center"] = 20,
			["end"] = 40,
			["flex-end"] = 40,
			["safe end"] = 40,
			["safe flex-end"] = 40,
			["unsafe end"] = 40,
			["unsafe flex-end"] = 40,
		}
		for value, offset in offsets do
			for _, overflow in { "visible", "hidden" } :: { "visible" | "hidden" } do
				-- The checker knows a key of a map only as a string.
				const alignContent = value :: "center"
				const node, neighbour = aligned({ height = 50, overflow = overflow, alignContent = alignContent })
				assert.eq({ node.layout.contentOffsetY, neighbour }, { offset, 8 + offset })
				assert.eq({ node.layout.height, node.layout.scrollHeight }, { 50, 50 })
			end
		end
	end)

	suite:case("keeps content that does not fit at the top, unless the value is unsafe", function(assert)
		for _, value in { "normal", "center", "end", "space-around", "space-between", "safe center", "safe end" } do
			const alignContent = value :: "center"
			const node, neighbour = aligned({ height = 4, alignContent = alignContent })
			assert.eq({ node.layout.contentOffsetY, neighbour, node.layout.scrollHeight }, { 0, 8, 10 })
			-- Chrome and Gecko. The baseline of a scroll container stays within its box. WebKit moves the content.
			const scrolled, below = aligned({ height = 4, overflow = "hidden", alignContent = alignContent })
			assert.eq({ scrolled.layout.contentOffsetY, below, scrolled.layout.scrollHeight }, { 0, 4, 10 })
		end
	end)

	suite:case("leaves what an unsafe value moves above the top out of the scroll size", function(assert)
		-- Chrome and Gecko. WebKit counts all of the content.
		const centred, belowCentre = aligned({ height = 4, alignContent = "unsafe center" })
		assert.eq({ centred.layout.contentOffsetY, belowCentre, centred.layout.scrollHeight }, { -3, 5, 7 })
		const ended, belowEnd = aligned({ height = 4, alignContent = "unsafe end" })
		assert.eq({ ended.layout.contentOffsetY, belowEnd, ended.layout.scrollHeight }, { -6, 2, 4 })
		-- Gecko alone. The other two count all of the content, and Chrome can scroll up to it.
		const scrolled = aligned({ height = 4, overflow = "hidden", alignContent = "unsafe center" })
		assert.eq({ scrolled.layout.contentOffsetY, scrolled.layout.scrollHeight }, { -3, 7 })
		-- All three, with room inside the padding. A scroll container scrolls to the padding after its content.
		const padded = aligned({
			height = 14,
			paddingTop = 3,
			paddingBottom = 6,
			borderTop = 1,
			overflow = "hidden",
			alignContent = "unsafe center",
		})
		assert.eq({ padded.layout.contentOffsetY, padded.layout.scrollHeight }, { -3, 16 })
	end)

	suite:case("keeps what an unsafe value moves above the top for the boxes around it", function(assert)
		const function scrollSizeAround(style: Flow.StyleInput, container: Flow.StyleInput): { number }
			const parent = Node.new(container, { leaf(style, text("HHHHHHHHH")) })
			Flow.computeLayout(Node.new({ width = 60, height = 60 }, { parent }))
			return { parent.layout.scrollWidth, parent.layout.scrollHeight }
		end
		const above: Flow.StyleInput = { width = 20, height = 0, alignContent = "unsafe end" }
		assert.eq(scrollSizeAround(above, { width = 60, height = 60, alignItems = "flex-start" }), { 90, 60 })
		const reverse: Flow.StyleInput = { width = 60, height = 5, flexDirection = "column-reverse" }
		assert.eq(scrollSizeAround(above, reverse), { 90, 10 })
		-- A box that clips the text leaves nothing for them.
		const clipped: Flow.StyleInput = { width = 20, height = 0, overflow = "clip", alignContent = "unsafe end" }
		assert.eq(scrollSizeAround(clipped, reverse), { 60, 5 })
	end)

	suite:case("shares out the room inside padding, border and scrollbar", function(assert)
		const node, neighbour = aligned({
			height = 60,
			paddingTop = 3,
			paddingBottom = 6,
			borderTop = 1,
			alignContent = "center",
		})
		assert.eq({ node.layout.contentOffsetY, neighbour }, { 20, 32 })
		const contentBox = { boxSizing = "content-box", height = 30, padding = 5, alignContent = "end" }
		assert.eq(offsetOf(contentBox :: Flow.StyleInput), 20)
		-- Chrome and WebKit. Scrollbars take no room in this Gecko.
		const scrolled = { width = 60, height = 60, overflow = "scroll", scrollbarWidth = 15, alignContent = "end" }
		assert.eq(offsetOf(scrolled :: Flow.StyleInput), 35)
	end)

	suite:case("follows the height that the box gets, however it gets it", function(assert)
		assert.eq(offsetOf({ minHeight = 33, alignContent = "center" }), 11.5)
		assert.eq(offsetOf({ aspectRatio = 0.5, alignContent = "center" }), 5)
		assert.eq(offsetOf({ width = 40, aspectRatio = 0.5, alignContent = "end" }), 70)
		assert.eq(offsetOf({ width = 40, aspectRatio = 10, minHeight = 0, alignContent = "center" }), 0)
		assert.eq(offsetOf({ maxHeight = 6, alignContent = "unsafe center" }), -2)
		assert.eq(offsetOf({ height = "50%", alignContent = "end" }, { height = 100 }), 40)
		-- A percentage of a height that is not known acts as `auto`, which leaves no room.
		assert.eq(offsetOf({ height = "50%", alignContent = "end" }), 0)
		assert.eq(offsetOf({ alignContent = "center" }, { height = 70 }), 30)
	end)

	suite:case("moves content without a baseline, whose box still aligns by its bottom", function(assert)
		const node = leaf({ height = 30, alignContent = "center" }, fixed(20, 10))
		const empty = Node.new({ width = 5 })
		Flow.computeLayout(Node.new({ alignItems = "baseline" }, { empty, node }))
		assert.eq({ node.layout.contentOffsetY, empty.layout.y }, { 10, 30 })
	end)

	suite:case("measures the baseline that a full layout has", function(assert)
		math.randomseed(1)
		const values: { index<Flow.StyleInput, "alignContent"> } = { "center", "end", "unsafe center", "unsafe end" }
		for _ = 1, 500 do
			const style: Flow.StyleInput = {
				height = math.random() * 60,
				paddingTop = math.random() * 5,
				borderBottom = math.random() * 5,
				alignContent = values[math.random(#values)],
			}
			const height, baseline = math.random() * 30, math.random() * 30
			const node = leaf(style, function()
				return 10, height, baseline
			end)
			const huge = math.huge
			const measured = Dispatch.compute(node, "measureBaseline", false, nil, nil, true, nil, nil, huge, huge)
			const laidOut = Dispatch.compute(node, "layout", false, nil, nil, true, nil, nil, huge, huge)
			assert.that(measured == laidOut and node._baseline == measured.z)
			const free = math.floor((node._size.y - node._paddingStart.y - node._borderEnd.y) * 64 + 0.5) / 64
				- math.ceil(height * 64) / 64
			const share = if style.alignContent == "center" or style.alignContent == "unsafe center" then 0.5 else 1
			const isSafe = style.alignContent == "center" or style.alignContent == "end"
			Flow.computeLayout(node, { rounding = false })
			assert.eq(node.layout.contentOffsetY, if isSafe then math.max(free, 0) * share else free * share)
		end
	end)

	suite:case("never publishes an offset of an earlier layout", function(assert)
		const node = leaf({ height = 50 }, text("H"))
		const empty = Node.new({ width = 5 })
		const root = Node.new({ alignItems = "baseline" }, { empty, node })
		const function expect(offset: number, neighbour: number)
			assert.that(root:isDirty())
			Flow.computeLayout(root)
			assert.eq({ node.layout.contentOffsetY, empty.layout.y }, { offset, neighbour })
		end
		expect(0, 8)
		node:setStyle({ height = 50, alignContent = "center" })
		expect(20, 28)
		node:setStyle({ height = 50, alignContent = "end" })
		expect(40, 48)
		node:setStyle({ height = 30, alignContent = "end" })
		expect(20, 28)
		node:setStyle({ height = 50, alignContent = "start" })
		expect(0, 8)
		node:setStyle({ height = 50, alignContent = "end", display = "none" })
		expect(0, 0)
		node:setStyle({ height = 50, alignContent = "end" })
		expect(40, 48)
		root:setStyle({ alignItems = "baseline", display = "none" })
		expect(0, 0)
		root:setStyle({ alignItems = "baseline" })
		expect(40, 48)
		-- Without a measure function there is no content to move, and with children they are what `alignContent` moves.
		node:setMeasure(nil)
		expect(0, 50)
		node:setMeasure(text("H"))
		expect(40, 48)
		node:setMeasure(nil)
		node:insertChild(leaf({}, text("H")))
		expect(0, 8)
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

	-- The shapes of the unit tests in Taffy's `compute/leaf.rs`, with Chrome's results where they differ.
	suite:case("works out a missing side from the aspect ratio", function(assert)
		assert.eq(sizeOf(leaf({ width = 100, height = 20, aspectRatio = 2 })), { 100, 20 })
		assert.eq(sizeOf(leaf({ width = 100, aspectRatio = 2 })), { 100, 50 })
		assert.eq(sizeOf(leaf({ height = 100, aspectRatio = 2 })), { 200, 100 })
		assert.eq(sizeOf(leaf({ height = 100, maxHeight = 25, aspectRatio = 2 })), { 50, 25 })
		assert.eq(sizeOf(leaf({ width = 100, maxHeight = 25, aspectRatio = 2 })), { 100, 25 })
		assert.eq(sizeOf(leaf({ minWidth = 100, aspectRatio = 2 })), { 100, 50 })
		assert.eq(sizeOf(leaf({ minHeight = 50, aspectRatio = 2 })), { 100, 50 })
		-- A definite height takes no minimum from the width. Chrome gives 100 by 20.
		assert.eq(sizeOf(leaf({ minWidth = 100, height = 20, aspectRatio = 2 })), { 100, 20 })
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
		-- The maximum height passes to the width, whose size comes from the content. Chrome gives 50 by 25.
		assert.eq(sizeOf(leaf({ aspectRatio = 2, maxHeight = 25 }, fixed(100, 10))), { 50, 25 })
	end)

	-- The cases below are Chrome's results for a `<div>` with the same style and Ahem text.
	suite:case("lets content widen a box with a definite height and no width of its own", function(assert)
		const function sized(style: Flow.StyleInput, words: string?): { number }
			return sizeOf(leaf(style, text(words or "HHHHHH")))
		end
		assert.eq(sized({ height = 10, aspectRatio = 1 }), { 60, 10 })
		assert.eq(sized({ height = 10, aspectRatio = 1, maxWidth = 40 }), { 40, 10 })
		-- Not where the style sets a minimum width, or the content scrolls.
		assert.eq(sized({ height = 10, aspectRatio = 1, minWidth = 0 }), { 10, 10 })
		assert.eq(sized({ height = 10, aspectRatio = 1, overflow = "hidden" }), { 10, 10 })
		-- With a width of its own, neither side depends on the ratio (CSS Sizing 4, 4.2), so the content does not widen
		-- the box. Chrome 156 makes it 60 wide.
		assert.eq(sized({ width = 30, height = 10, aspectRatio = 1 }), { 30, 10 })
		-- Nor does it make the box taller.
		assert.eq(sized({ width = 30, height = 10, aspectRatio = 1 }, "HH HH HH HH"), { 30, 10 })
	end)

	suite:case("passes no limit through the aspect ratio to a side that has a size", function(assert)
		assert.eq(sizeOf(leaf({ width = 40, minHeight = 25, aspectRatio = 2 }, text("HH HH HH HH HH HH"))), { 40, 25 })
		assert.eq(sizeOf(leaf({ height = 20, minWidth = 50, aspectRatio = 2 }, text("H"))), { 50, 20 })
	end)

	suite:case("passes limits of the height to a width from content, before the width's own", function(assert)
		assert.eq(sizeOf(leaf({ maxHeight = 5, aspectRatio = 1 }, text("HH HH"))), { 5, 5 })
		assert.eq(sizeOf(leaf({ maxWidth = 20, maxHeight = 10, aspectRatio = 1 }, text("HHH"))), { 10, 10 })
		assert.eq(sizeOf(leaf({ minWidth = 20, maxHeight = 10, aspectRatio = 1 }, text("H"))), { 20, 10 })
	end)

	suite:case("treats a height that the content decides as auto beside an aspect ratio", function(assert)
		assert.eq(
			sizeOf(leaf({ width = 30, height = "max-content", aspectRatio = 1 }, text("HH HH HH HH"))),
			{ 30, 40 }
		)
		assert.eq(sizeOf(leaf({ height = "max-content", aspectRatio = 2 }, text("HH HH"))), { 40, 20 })
	end)
end)

test.suite("Leaf requests", function(suite)
	suite:case("prefer known sizes to the style, within the minimum and maximum", function(assert)
		const function sized(style: Flow.StyleInput, width: number?, height: number?): vector
			const huge = math.huge
			const size = Dispatch.compute(leaf(style), "measureBoth", false, width, height, true, nil, nil, huge, huge)
			return vector.create(size.x, size.y)
		end
		assert.that(sized({ width = 100, height = 20, aspectRatio = 2 }, 120) == vector.create(120, 20))
		assert.that(sized({ width = 100, aspectRatio = 2 }, 120) == vector.create(120, 60))
		assert.that(sized({ aspectRatio = 2 }, 100, 20) == vector.create(100, 20))
		assert.that(sized({ maxWidth = 80, padding = 5 }, 120, 0) == vector.create(80, 10))
	end)

	suite:case("let content outgrow the aspect ratio when only the parent knows a side", function(assert)
		const node = leaf({ aspectRatio = 2 }, fixed(120, 80))
		const size = Dispatch.compute(node, "measureBoth", false, 100, nil, true, nil, nil, math.huge, math.huge)
		assert.eq({ size.x, size.y }, { 100, 80 })
		const tall = Dispatch.compute(node, "measureBoth", false, nil, 20, true, nil, nil, math.huge, math.huge)
		assert.eq({ tall.x, tall.y }, { 120, 20 })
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
		const size = Dispatch.compute(node, "measureBoth", true, nil, nil, true, nil, nil, 40, math.huge)
		assert.eq({ size.x, size.y }, { 17, 15 })
		assert.eq(calls, { "nil nil 30 max-content" })
	end)

	suite:case("call the measure function only when something is left to find out", function(assert)
		const measure, calls = recorder(7, 9)
		const node = leaf({ width = 100, height = 20 }, measure)
		Dispatch.compute(node, "measureBoth", false, nil, nil, true, nil, nil, math.huge, math.huge)
		assert.eq(#calls, 0)
		Dispatch.compute(node, "measureHeight", true, 100, nil, true, nil, nil, math.huge, math.huge)
		assert.eq(#calls, 1)
		-- A full layout needs the content's real size for its overflow.
		Dispatch.compute(node, "layout", false, nil, nil, true, nil, nil, math.huge, math.huge)
		assert.eq(#calls, 2)
	end)
end)
