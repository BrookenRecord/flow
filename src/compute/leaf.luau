--- Layout for nodes without children: their style and their measure function decide their size.

const Contract = require("./contract")
const Counters = require("../tree/counters")
const Length = require("../style/length")
const Node = require("../tree/node")
const describe = require("../describe")

type AvailableSpace = Node.AvailableSpace
type MeasureFunction = Node.MeasureFunction
type Node = Node.Node

const function clamp(size: number, minimum: number, maximum: number): number
	return math.max(minimum, math.min(size, maximum))
end

--- Sizes pass through 32-bit vectors and have padding added and removed, so they come back very slightly different. Text
--- that got back less than it asked for would wrap again. Measured sizes are therefore rounded up to a multiple of 1/64,
--- and the sizes passed to a measure function to the nearest one, which undoes the error. Multiples of 1/64 are exact in
--- 32 bits below 262,144 pixels. Chrome's unit is also 1/64 of a pixel.
const UNITS_PER_PIXEL = 64

const function roundUp(size: number): number
	return math.ceil(size * UNITS_PER_PIXEL) / UNITS_PER_PIXEL
end

--- Converts a size of the border box to one of the content box, as a measure function takes it. `inset` is what
--- surrounds the content.
const function contentSize(size: number, inset: number): number
	return math.round(math.max(size - inset, 0) * UNITS_PER_PIXEL) / UNITS_PER_PIXEL
end

--- Converts available space to the form a measure function takes. As in Chrome, but not Taffy, a maximum limits unlimited
--- space and a minimum limits min-content, so that text wraps at the size its box will have.
const function contentSpace(available: number, minimum: number, maximum: number, inset: number): AvailableSpace
	const limited = clamp(available, minimum, maximum)
	if limited == math.huge then
		return "max-content"
	elseif available == -math.huge and limited <= inset then
		return "min-content"
	end
	return contentSize(limited, inset)
end

--- Rejects a result that layout cannot use, pointing at the measure function because no caller is at fault.
const function rejectMeasured(measure: MeasureFunction, width: unknown, height: unknown): never
	const source, line = debug.info(measure, "sl")
	const got = `{describe(width)} and {describe(height)}`
	error(
		`{source}:{line}: Expected the measure function to return a width and a height, both non-negative finite numbers, got {got}`,
		0
	)
end

--- Raises when the node's tree was laid out while its measure function ran, or is still being laid out in another
--- coroutine. Both layouts store their sizes on the same nodes, so this one has to stop before it stores any more.
const function rejectOverlap(node: Node, measure: MeasureFunction, layoutsBefore: number)
	local root = node
	while const parent = root._parent do
		root = parent
	end
	if const latest = root._layoutNumber then
		if latest > layoutsBefore then
			root._dirty = true
			const source, line = debug.info(measure, "sl")
			error(
				`{source}:{line}: The tree was laid out again while this measure function ran, which stopped the first layout`,
				0
			)
		end
	end
end

--- See `Contract.Algorithm`.
const function leaf(
	node: Node,
	request: Contract.Request,
	ignoreSizeStyles: boolean,
	knownWidth: number?,
	knownHeight: number?,
	parentWidth: number?,
	parentHeight: number?,
	availableWidth: number,
	availableHeight: number
): vector
	const style = node._style
	const paddingStart = Length.resolvePair(style.paddingLeft, style.paddingTop, parentWidth)
	const paddingEnd = Length.resolvePair(style.paddingRight, style.paddingBottom, parentWidth)
	const borderStart = Length.resolvePair(style.borderLeft, style.borderTop, parentWidth)
	const borderEnd = Length.resolvePair(style.borderRight, style.borderBottom, parentWidth)
	const borderSum = borderStart + borderEnd
	const paddingBorder = paddingStart + paddingEnd + borderSum

	-- From here on, sizes are of the border box. `sizingInset` converts the node's own size properties, and is also what
	-- surrounds the box that the aspect ratio applies to.
	const sizingInset = if style.boxSizing == "content-box" then paddingBorder else vector.zero
	const ratio = if ignoreSizeStyles then nil else style.aspectRatio
	local width, height = knownWidth, knownHeight
	-- A box is never smaller than its padding and border, even when its maximum is.
	local minimum = paddingBorder
	local maximum = vector.create(math.huge, math.huge)
	if not ignoreSizeStyles then
		local minWidth = Length.resolve(style.minWidth, parentWidth)
		local minHeight = Length.resolve(style.minHeight, parentHeight)
		if ratio and minWidth and not minHeight then
			minHeight = minWidth / ratio
		elseif ratio and minHeight and not minWidth then
			minWidth = minHeight * ratio
		end
		minimum = vector.max(minimum, vector.create(minWidth or 0, minHeight or 0) + sizingInset)
		maximum = sizingInset
			+ vector.create(
				Length.resolve(style.maxWidth, parentWidth) or math.huge,
				Length.resolve(style.maxHeight, parentHeight) or math.huge
			)

		const styleWidth = Length.resolve(style.width, parentWidth)
		const styleHeight = Length.resolve(style.height, parentHeight)
		width = width or (styleWidth and styleWidth + sizingInset.x)
		height = height or (styleHeight and styleHeight + sizingInset.y)
		-- The side that the ratio starts from is clamped first. A side known only to the parent does not decide the
		-- other one here: it sets a floor for the content further down.
		if ratio and width and not height and styleWidth then
			height = (clamp(width, minimum.x, maximum.x) - sizingInset.x) / ratio + sizingInset.y
		elseif ratio and height and not width and styleHeight then
			width = (clamp(height, minimum.y, maximum.y) - sizingInset.y) * ratio + sizingInset.x
		end
	end
	width = width and clamp(width, minimum.x, maximum.x)
	height = height and clamp(height, minimum.y, maximum.y)

	if width and height and request ~= "layout" then
		return vector.create(width, height)
	end

	-- A vertical scrollbar takes up width, and a horizontal one takes up height.
	const scrollbarSize = vector.create(
		if style.overflowY == "scroll" then style.scrollbarWidth else 0,
		if style.overflowX == "scroll" then style.scrollbarWidth else 0
	)
	const contentInset = paddingBorder + scrollbarSize

	local contentWidth, contentHeight = 0, 0
	if const measure = node._measure then
		const layoutsBefore, editsAtStart = Counters.layouts, Counters.editsAtStart
		const measuredWidth, measuredHeight = measure(
			width and contentSize(width, contentInset.x),
			height and contentSize(height, contentInset.y),
			contentSpace(width or availableWidth, minimum.x, maximum.x, contentInset.x),
			contentSpace(height or availableHeight, minimum.y, maximum.y, contentInset.y)
		)
		if Counters.layouts ~= layoutsBefore then
			rejectOverlap(node, measure, layoutsBefore)
			if Counters.edits ~= editsAtStart then
				-- The node may have left the tree since this layout began, which hides an overlap. The edits already leave
				-- this layout's tree dirty. Counting one more does the same for newer layouts, whose sizes it may overwrite.
				-- It also keeps the edits visible here after later calls, when `editsAtStart` is that of a newer layout.
				Counters.edits += 1
			end
		end
		if not (Length.isPixels(measuredWidth) and Length.isPixels(measuredHeight)) then
			rejectMeasured(measure, measuredWidth, measuredHeight)
		end
		contentWidth = roundUp(measuredWidth)
		contentHeight = roundUp(measuredHeight)
	end

	const usedWidth = width or clamp(contentWidth + contentInset.x, minimum.x, maximum.x)
	local naturalHeight = contentHeight + contentInset.y
	if ratio then
		naturalHeight = math.max(naturalHeight, (usedWidth - sizingInset.x) / ratio + sizingInset.y)
	end
	const usedHeight = height or clamp(naturalHeight, minimum.y, maximum.y)
	const size = vector.create(usedWidth, usedHeight)
	if request ~= "layout" then
		return size
	end

	node._size = size
	node._paddingStart = paddingStart
	node._paddingEnd = paddingEnd
	node._borderStart = borderStart
	node._borderEnd = borderEnd
	node._scrollbarSize = scrollbarSize

	-- Content starts after the padding on the side where its lines start. Only a scroll container can also be scrolled to
	-- the padding after the content.
	const isRtl = style.direction == "rtl"
	const isScrollContainer = style.overflowX == "hidden"
		or style.overflowX == "scroll"
		or style.overflowY == "hidden"
		or style.overflowY == "scroll"
	local extentX = contentWidth + (if isRtl then paddingEnd.x else paddingStart.x)
	local extentY = contentHeight + paddingStart.y
	if isScrollContainer then
		extentX += if isRtl then paddingStart.x else paddingEnd.x
		extentY += paddingEnd.y
	end
	if isRtl then
		-- Content that does not fit sticks out on the left.
		const clientWidth = math.max(usedWidth - borderSum.x - scrollbarSize.x, 0)
		node._overflowStart = vector.create(math.min(clientWidth - extentX, 0), 0)
		node._overflowEnd = vector.create(clientWidth, extentY)
	else
		node._overflowStart = vector.zero
		node._overflowEnd = vector.create(extentX, extentY)
	end
	return size
end

return leaf
