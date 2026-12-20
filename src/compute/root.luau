--- Layout of a whole tree: what a host calls.

const Cache = require("../tree/cache")
const Content = require("./content")
const Counters = require("../tree/counters")
const Dispatch = require("./dispatch")
const Length = require("../style/length")
const Node = require("../tree/node")
const describe = require("../describe")
const round = require("./round")

type AvailableSpace = Node.AvailableSpace
type Node = Node.Node

--- How to lay out a tree.
export type LayoutOptions = {
	--- The space for the tree, usually the size of the window. Percentages in the root's style resolve against it. Both
	--- sides default to `"max-content"`.
	read width: AvailableSpace?,
	read height: AvailableSpace?,
	--- Whether to move every edge to a whole pixel, so that boxes look sharp and the ones that touch leave no gap. This
	--- can make a box up to a pixel smaller or larger. Only `node.layout` is rounded: layout itself, measure functions
	--- included, uses the exact sizes. Wrap text at `unroundedContentWidth`, which this does not change. Defaults to true.
	read rounding: boolean?,
}

--- Converts an option to the number that layout uses, or returns what is wrong with it.
const function readSpace(name: string, value: unknown): (number, string?)
	if value == nil or value == "max-content" then
		return math.huge, nil
	elseif value == "min-content" then
		return -math.huge, nil
	elseif type(value) == "number" and Length.isPixels(value) then
		return value, nil
	end
	return 0,
		`Expected {name} to be a non-negative finite number, "min-content" or "max-content", got {describe(value)}`
end

const function readOptions(options: LayoutOptions): (number, number, boolean, string?)
	if type(options) ~= "table" then
		return 0, 0, true, `Expected the layout options to be a table, got {type(options)}`
	end
	-- The checker iterates over maps only, not over tables with named fields.
	for name in options :: { read [string]: unknown } do
		if name ~= "width" and name ~= "height" and name ~= "rounding" then
			return 0, 0, true, `Unknown layout option {describe(name)}`
		end
	end
	const width, widthProblem = readSpace("width", options.width)
	const height, heightProblem = readSpace("height", options.height)
	const rounding = if options.rounding == nil then true else options.rounding
	const roundingProblem = if type(rounding) ~= "boolean"
		then `Expected rounding to be a boolean, got {describe(rounding)}`
		else nil
	return width, height, rounding, widthProblem or heightProblem or roundingProblem
end

--- Takes the root's margin out of the available space. The space for content sizes is not a number, so it stays.
const function withoutMargin(available: number, margin: number): number
	return if math.isfinite(available) then math.max(available - margin, 0) else available
end

--- The root's margin box sits at the origin, or against the right edge of a known width in a right-to-left root.
const function place(root: Node, parentWidth: number?, parentHeight: number?, marginStart: vector, marginEnd: vector)
	const style = root._style
	const isRtl = style.direction == "rtl"
	local position = marginStart
	if isRtl and parentWidth then
		position = vector.create(parentWidth - root._size.x - marginEnd.x, marginStart.y)
	end
	if style.position == "relative" then
		const left = Length.resolve(style.left, parentWidth)
		const right = Length.resolve(style.right, parentWidth)
		-- When both sides are set, the one where lines start wins.
		const x = if left and not (isRtl and right) then left else -(right or 0)
		const y = Length.resolve(style.top, parentHeight) or -(Length.resolve(style.bottom, parentHeight) or 0)
		position += vector.create(x, y)
	end
	root._position = position
	root._marginStart = marginStart
	root._marginEnd = marginEnd
end

--- Writes a node's layout to the table that hosts read, without rounding. Adding zero turns -0 into 0.
const function copy(node: Node)
	const layout = node._layout
	const position, size = node._position + vector.zero, node._size + vector.zero
	layout.x, layout.y = position.x, position.y
	layout.width, layout.height = size.x, size.y

	const paddingStart, paddingEnd = node._paddingStart + vector.zero, node._paddingEnd + vector.zero
	layout.paddingLeft, layout.paddingTop = paddingStart.x, paddingStart.y
	layout.paddingRight, layout.paddingBottom = paddingEnd.x, paddingEnd.y

	const borderStart, borderEnd = node._borderStart + vector.zero, node._borderEnd + vector.zero
	layout.borderLeft, layout.borderTop = borderStart.x, borderStart.y
	layout.borderRight, layout.borderBottom = borderEnd.x, borderEnd.y
end

--- Hands a finished layout to the host, and marks the nodes clean if `clean` is set. See `round` for `parentFraction`,
--- which only matters with `rounding`.
const function publish(node: Node, rounding: boolean, clean: boolean, parentFraction: vector)
	local fraction = vector.zero
	if rounding then
		fraction = round(node, parentFraction)
	else
		copy(node)
	end

	-- Added up in the same order as in the leaf pass, so that both round the same number.
	const borderSum = node._borderStart + node._borderEnd
	const inset = node._paddingStart + node._paddingEnd + borderSum + node._scrollbarSize
	const layout, size = node._layout, node._size
	layout.unroundedContentWidth = Content.sizeInside(size.x, inset.x)
	layout.unroundedContentHeight = Content.sizeInside(size.y, inset.y)

	if clean then
		node._dirty = false
	end
	for _, child in node._children do
		publish(child, rounding, clean, fraction)
	end
end

--- Lays out a tree and updates the `layout` of every node in it. Only the root of a tree can be laid out.
---
--- If a measure function raises an error, no node's `layout` changes and the tree stays dirty. A layout also
--- raises an error, and leaves every `layout` as it is, when another one of the same tree starts while a measure function
--- runs. The newer layout is not affected.
const function computeLayout(root: Node, options: LayoutOptions?)
	if type(root) ~= "table" or getmetatable(root) ~= Node then
		error(`Expected the root to be a node, got {type(root)}`, 2)
	elseif root._parent then
		error("Cannot lay out a node that has a parent: lay out the root of its tree", 2)
	end
	local width, height, rounding = math.huge, math.huge, true
	if options ~= nil then
		local problem: string?
		width, height, rounding, problem = readOptions(options)
		if problem then
			error(problem, 2)
		end
	end

	const editsBefore = Counters.edits
	Counters.layouts += 1
	Counters.running = Counters.layouts
	Counters.editsAtStart = editsBefore
	root._layoutNumber = Counters.layouts
	-- In case this layout fails. The cache is claimed before that, while it still shows whether the root has changed.
	Cache.claim(root)
	root._dirty = true

	const parentWidth = if math.isfinite(width) then width else nil
	const parentHeight = if math.isfinite(height) then height else nil
	const style = root._style
	const marginStart = Length.resolvePair(style.marginLeft, style.marginTop, parentWidth)
	const marginEnd = Length.resolvePair(style.marginRight, style.marginBottom, parentWidth)
	const margin = marginStart + marginEnd
	Dispatch.compute(
		root,
		"layout",
		false,
		nil,
		nil,
		parentWidth,
		parentHeight,
		withoutMargin(width, margin.x),
		withoutMargin(height, margin.y)
	)
	if style.display ~= "none" then
		place(root, parentWidth, parentHeight, marginStart, marginEnd)
	end
	const unchanged = Counters.edits == editsBefore
	publish(root, rounding, unchanged, vector.zero)
	if not unchanged then
		-- A layout that ran in the meantime may have marked the tree clean.
		root:markDirty()
	end
end

return table.freeze({
	computeLayout = computeLayout,
})
