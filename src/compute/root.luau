--- Layout of a whole tree: what a host calls.

const Cache = require("../tree/cache")
const Content = require("./content")
const Counters = require("../tree/counters")
const Dispatch = require("./dispatch")
const Length = require("../style/length")
const Node = require("../tree/node")
const describe = require("../describe")
const flexbox = require("./flexbox")
const outOfFlow = require("./outOfFlow")
const round = require("./round")

type AvailableSpace = Node.AvailableSpace
type Node = Node.Node

Dispatch.algorithms.flex = flexbox.compute
outOfFlow.staticPositions.flex = flexbox.staticPosition
Content.scrollOrigins.flex = flexbox.scrollOrigin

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

--- The sizes that the root's sizing keywords come to, which no parent decides for it: `stretch` fills the space for the
--- tree on an axis where that is a number, and the other keywords size the width by the content, in the space they ask
--- for. A height from content is the same under any constraint, so those keywords act as `auto` on that axis.
--- https://www.w3.org/TR/css-sizing-3/#sizing-values https://www.w3.org/TR/css-sizing-4/#stretch-fit-sizing
---
--- `availableWidth` and `availableHeight` are the space for the root without its margins.
const function keywordSizes(
	root: Node,
	parentWidth: number?,
	parentHeight: number?,
	availableWidth: number,
	availableHeight: number
): (number?, number?)
	const style = root._style
	const height = if style.height == Length.STRETCH and math.isfinite(availableHeight) then availableHeight else nil
	const sizing = style.width
	if sizing == Length.STRETCH then
		return if math.isfinite(availableWidth) then availableWidth else nil, height
	end
	local space = availableWidth
	if sizing == Length.MIN_CONTENT then
		space = -math.huge
	elseif sizing == Length.MAX_CONTENT then
		space = math.huge
	elseif sizing ~= Length.FIT_CONTENT then
		return nil, height
	end
	const width = Dispatch.compute(
		root,
		"measureWidth",
		false,
		nil,
		height,
		true,
		parentWidth,
		parentHeight,
		space,
		availableHeight
	).x
	return width, height
end

--- Whether an item of the root resolves something against the root's width. The answer holds while the root stays
--- clean and has no parent: a layout of a dirty root and `orphan` in `node.luau` drop it. It is kept so that a layout of
--- a clean tree does not look at every child.
const function needsWidthFirst(root: Node): boolean
	const known = root._widthFirst
	if known ~= nil then
		return known
	end
	local result = false
	for _, child in root._children do
		if child._style.dependsOnParentWidth then
			result = true
			break
		end
	end
	root._widthFirst = result
	return result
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

	const scrollStart, scrollEnd = Content.scrollEdges(node, vector.zero, node._size)
	const scrollSize = scrollEnd - scrollStart + vector.zero
	layout.scrollWidth, layout.scrollHeight = scrollSize.x, scrollSize.y
end

--- Stands in for the fraction passed to children when rounding is off. Real fractions have no `z`.
const NOT_ROUNDED = vector.create(0, 0, 1)

--- Hands a finished layout to the host. `clean` says that no node changed since the layout began, and marks the nodes
--- clean. See `round` for `parentFraction`, which only matters with `rounding`.
const function publish(node: Node, rounding: boolean, clean: boolean, parentFraction: vector)
	local fraction = NOT_ROUNDED
	if rounding then
		fraction = round(node, parentFraction)
	else
		copy(node)
	end

	-- Added up in the same order as in the leaf pass, so that both round the same number.
	const borderSum = node._borderStart + node._borderEnd
	const inset = node._paddingStart + node._paddingEnd + borderSum + node._scrollbarSize
	const layout = node._layout
	layout.unroundedContentWidth, layout.unroundedContentHeight = Content.sizeInside(node._size, inset)

	const children = node._children
	-- What hosts see below this node depends only on the private fields there and on `fraction`. If the same fraction was
	-- used since those fields were last computed (see `_publishedWith`), everything below is as this walk would leave it:
	-- - The fields are the same. A changed node dirties the ones above it, and whatever else may overwrite fields rules out
	--   the stored layouts. Either way this layout computed this node again, which cleared `_publishedWith`.
	-- - The nodes are clean. A dirty one would have dirtied this node, with the same effect.
	-- A change during this layout can come after this node was computed or taken from the cache, hence `clean`.
	-- The node itself is always written, because its parent may have moved it.
	if #children > 0 and not (clean and node._publishedWith == fraction) then
		-- The walk can stop halfway, when the stack overflows. Until it is done, this node claims nothing about its
		-- descendants: neither what they were published with, nor, below, that they are clean.
		node._publishedWith = nil
		for _, child in children do
			publish(child, rounding, clean, fraction)
		end
		node._publishedWith = fraction
	end
	if clean then
		node._dirty = false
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
	if root._dirty then
		root._widthFirst = nil
	end
	-- In case this layout fails. The cache is claimed before that, while it still shows whether the root has changed.
	Cache.claim(root)
	root._dirty = true

	const parentWidth = if math.isfinite(width) then width else nil
	const parentHeight = if math.isfinite(height) then height else nil
	const style = root._style
	const positionBefore = root._position
	if style.display == "none" then
		Dispatch.compute(root, "layout", false, nil, nil, true, parentWidth, parentHeight, width, height)
	elseif (style.position == "absolute" or style.position == "fixed") and parentWidth and parentHeight then
		-- A root that is out of flow is positioned in the window, if both of its sides are known.
		outOfFlow.placeInWindow(root, Dispatch.compute, parentWidth, parentHeight)
	else
		const marginStart = Length.resolvePair(style.marginLeft, style.marginTop, parentWidth)
		const marginEnd = Length.resolvePair(style.marginRight, style.marginBottom, parentWidth)
		const margin = marginStart + marginEnd
		const availableWidth, availableHeight = withoutMargin(width, margin.x), withoutMargin(height, margin.y)
		local knownWidth, knownHeight = nil, nil
		if style.hasSizingKeyword then
			knownWidth, knownHeight = keywordSizes(root, parentWidth, parentHeight, availableWidth, availableHeight)
		end
		-- CSS Sizing 3, 5.2.1: percentages and `stretch` in the items of a root whose width comes from its content act
		-- as `auto` while it is measured, and resolve against its width in its layout, as a parent does for a child by
		-- measuring it first. Chrome agrees. Items that resolve nothing against the width do not need the extra
		-- measurement. Neither does a percentage gap of the root itself, which flexbox already resolves once the width
		-- is known.
		-- https://www.w3.org/TR/css-sizing-3/#percentage-sizing
		if not knownWidth and not Length.resolve(style.width, parentWidth) and needsWidthFirst(root) then
			knownWidth = Dispatch.compute(
				root,
				"measureWidth",
				false,
				nil,
				knownHeight,
				true,
				parentWidth,
				parentHeight,
				availableWidth,
				availableHeight
			).x
		end
		Dispatch.compute(
			root,
			"layout",
			false,
			knownWidth,
			knownHeight,
			true,
			parentWidth,
			parentHeight,
			availableWidth,
			availableHeight
		)
		place(root, parentWidth, parentHeight, marginStart, marginEnd)
	end
	-- The boxes that the root left belong to the initial containing block. A layout from the cache has placed them
	-- already, unless the root has moved: its key holds the window in 32 bits, and its position comes from all 64. One
	-- that was computed has stored its number, or none if a newer layout has taken over the cache.
	const stored = root._layoutStoredBy
	const isComputed = stored == 0 or stored == Counters.running
	if style.display ~= "none" and (isComputed or root._position ~= positionBefore) then
		if not isComputed then
			-- The walk that publishes the layout would otherwise skip the boxes that this moves.
			root._publishedWith = nil
		end
		outOfFlow.placeInInitialContainingBlock(root, Dispatch.compute, parentWidth, parentHeight)
	end
	const unchanged = Counters.edits == editsBefore
	if not unchanged then
		-- A layout that ran in the meantime may have marked the tree clean. Done first, because the walk can stop halfway.
		root:markDirty()
	end
	publish(root, rounding, unchanged, vector.zero)
end

return table.freeze({
	computeLayout = computeLayout,
})
