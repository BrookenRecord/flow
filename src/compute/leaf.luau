--- Layout for nodes without children: their style and their measure function decide their size.

const Alignment = require("../style/alignment")
const Content = require("./content")
const Contract = require("./contract")
const Counters = require("../tree/counters")
const Length = require("../style/length")
const Node = require("../tree/node")
const Style = require("../style/style")
const describe = require("../describe")

type AvailableSpace = Node.AvailableSpace
type ContentAlignment = Alignment.ContentAlignment
type MeasureFunction = Node.MeasureFunction
type Node = Node.Node
type Style = Style.Style

const AUTO = Length.AUTO
const MIN_CONTENT = Length.MIN_CONTENT
const MAX_CONTENT = Length.MAX_CONTENT
const FIT_CONTENT = Length.FIT_CONTENT
const KEYWORDS = Alignment.KEYWORDS
const IS_SAFE = Alignment.IS_SAFE

const function clamp(size: number, minimum: number, maximum: number): number
	return math.max(minimum, math.min(size, maximum))
end

const function isScrollContainer(style: Style): boolean
	const x, y = style.overflowX, style.overflowY
	return x == "hidden" or x == "scroll" or y == "hidden" or y == "scroll"
end

--- CSS Box Alignment 3, 5.1.1. Block Containers: how far `alignContent` moves the content down, as a unit, in a content box
--- that has `freeSpace` left below it. `normal` and `stretch` leave it at the top, and the values that share out space act
--- as their fallbacks: `space-between` as `safe start`, and the other two as `safe center`.
--- https://www.w3.org/TR/css-align-3/#distribution-block
---
--- Content that does not fit stays at the top, unless the value is `unsafe`. The specification makes an exception for
--- scroll containers, which would show such content from where it is aligned and scroll up to the rest. Chrome 156 and
--- Gecko keep it at the top there too, and so does Flow: hosts can then show every box from the start of its
--- content, unless the value is `unsafe`.
const function contentOffset(alignContent: ContentAlignment, freeSpace: number): number
	const keyword = KEYWORDS[alignContent]
	if freeSpace < 0 and (keyword == alignContent or IS_SAFE[alignContent]) then
		return 0
	elseif keyword == "center" or keyword == "space-around" or keyword == "space-evenly" then
		return freeSpace / 2
	elseif keyword == "end" or keyword == "flex-end" then
		return freeSpace
	end
	return 0
end

--- Converts available space to the form a measure function takes. `limited` is that space within the node's minimum and
--- maximum, and `content` is what `inset` leaves of it. As in Chrome, a maximum limits unlimited space and a minimum limits
--- min-content, so that text wraps at the size its box will have.
const function contentSpace(available: number, limited: number, inset: number, content: number): AvailableSpace
	if limited == math.huge then
		return "max-content"
	elseif available == -math.huge and limited <= inset then
		return "min-content"
	end
	return content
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

--- Rejects a baseline that layout cannot use. A baseline may lie anywhere, but it has to be a number.
const function rejectBaseline(measure: MeasureFunction, baseline: unknown): never
	const source, line = debug.info(measure, "sl")
	const got = describe(baseline)
	error(
		`{source}:{line}: Expected the measure function to return a baseline that is a finite number, or none, got {got}`,
		0
	)
end

--- Raises when the node's tree was laid out while its measure function ran, or is still being laid out in another
--- coroutine. Both layouts store their sizes on the same nodes, so this one, which has the number `layout`, has to stop
--- before it stores any more.
const function rejectOverlap(node: Node, measure: MeasureFunction, layout: number)
	local root = node
	while const parent = root._parent do
		root = parent
	end
	if const latest = root._layoutNumber then
		if latest > layout then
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
	_isKnownHeightDefinite: boolean,
	parentWidth: number?,
	parentHeight: number?,
	availableWidth: number,
	availableHeight: number
): vector
	const style = node._style
	const paddingStart = Length.resolvePair(style.paddingLeft, style.paddingTop, parentWidth)
	const paddingEnd = Length.resolvePair(style.paddingRight, style.paddingBottom, parentWidth)
	const borderStart, borderEnd = style.borderStart, style.borderEnd
	const borderSum = borderStart + borderEnd
	const paddingBorder = paddingStart + paddingEnd + borderSum

	-- From here on, sizes are of the border box. `sizingInset` converts the node's own size properties, and is also what
	-- surrounds the box that the aspect ratio applies to.
	const sizingInset = if style.boxSizing == "content-box" then paddingBorder else vector.zero
	local width, height = knownWidth, knownHeight
	-- A box is never smaller than its padding and border, even when its maximum is.
	local minimum = paddingBorder
	local maximum = vector.create(math.huge, math.huge)
	-- An aspect ratio, and the limits that come through it from the other axis, which apply before the axis's own.
	local ratio: number? = nil
	local transferredMinimum, transferredMaximum = vector.zero, maximum
	-- Whether the content may make a size that comes from the aspect ratio larger.
	local growsX, growsY = false, false
	if not ignoreSizeStyles then
		minimum = vector.max(
			minimum,
			vector.create(
				Length.resolve(style.minWidth, parentWidth) or 0,
				Length.resolve(style.minHeight, parentHeight) or 0
			) + sizingInset
		)
		maximum = sizingInset
			+ vector.create(
				Length.resolve(style.maxWidth, parentWidth) or math.huge,
				Length.resolve(style.maxHeight, parentHeight) or math.huge
			)
		const styleWidth = Length.resolve(style.width, parentWidth)
		const styleHeight = Length.resolve(style.height, parentHeight)
		width = width or (styleWidth and styleWidth + sizingInset.x)
		height = height or (styleHeight and styleHeight + sizingInset.y)

		-- CSS Sizing 4, 4.2. Effects on Automatic Sizes: a side without a size of its own, the ratio-dependent axis, gets
		-- one from the other side, within that side's limits.
		-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-automatic
		ratio = style.aspectRatio
		if ratio then
			-- 4.3. Automatic Content-based Minimum Sizes: content that cannot be scrolled may make the ratio-dependent axis
			-- larger, up to its maximum, unless the style sets a minimum there.
			-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-minimum
			const canGrow = not isScrollContainer(style)
			if height then
				-- A width of its own leaves no ratio-dependent axis, so the content cannot make it wider (4.2).
				-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-automatic
				-- Chrome 156 takes the width to be ratio-dependent wherever the height is definite, and widens it.
				-- Flow follows the specification, so that a box keeps its own width. The guard is on any known width,
				-- also one from the parent, because a known size is the size the node gets.
				growsX = canGrow and style.minWidth == AUTO and not width
				if not width then
					width = (clamp(height, minimum.y, maximum.y) - sizingInset.y) * ratio + sizingInset.x
				end
			else
				-- A height of `min-content`, `max-content` or `fit-content` acts as `auto`, as in Chrome. A percentage
				-- that nothing resolves does not let the content grow the box.
				const heightStyle = style.height
				growsY = canGrow
					and style.minHeight == AUTO
					and (
						heightStyle == AUTO
						or heightStyle == MIN_CONTENT
						or heightStyle == MAX_CONTENT
						or heightStyle == FIT_CONTENT
					)
				if width then
					height = (clamp(width, minimum.x, maximum.x) - sizingInset.x) / ratio + sizingInset.y
				else
					-- The width comes from the content, and the height from the width. 4.4. Min/Max Size Transfers: the
					-- limits of the height pass to the width, and apply before its own, which win.
					-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-size-transfers
					transferredMinimum = vector.create((minimum.y - sizingInset.y) * ratio + sizingInset.x, 0)
					transferredMaximum = vector.create((maximum.y - sizingInset.y) * ratio + sizingInset.x, math.huge)
				end
			end
		end
	end
	-- The width from the ratio where the content may add to it, which then counts as room rather than as a size.
	local ratioWidth: number? = nil
	if growsX then
		ratioWidth, width = width, nil
	elseif growsY then
		height = nil
	end
	width = width and clamp(width, minimum.x, maximum.x)
	height = height and clamp(height, minimum.y, maximum.y)

	-- Only a measure function knows where a baseline is.
	const needsContent = request == "layout" or (request == "measureBaseline" and node._measure ~= nil)
	if width and height and not needsContent then
		return vector.create(width, height, height)
	end

	-- A vertical scrollbar takes up width, and a horizontal one takes up height.
	const scrollbarSize = vector.create(
		if style.overflowY == "scroll" then style.scrollbarWidth else 0,
		if style.overflowX == "scroll" then style.scrollbarWidth else 0
	)
	const contentInset = paddingBorder + scrollbarSize

	local contentWidth, contentHeight = 0, 0
	local contentBaseline: number? = nil
	if const measure = node._measure then
		const layout, editsAtStart = Counters.running, Counters.editsAtStart
		-- A size from the aspect ratio that the content may add to is the room for the content, not a size it must have.
		const space = vector.create(width or ratioWidth or availableWidth, height or availableHeight)
		const transferred = if ratio
			then vector.max(transferredMinimum, vector.min(space, transferredMaximum))
			else space
		const limited = vector.max(minimum, vector.min(transferred, maximum))
		const insideWidth, insideHeight = Content.sizeInside(limited, contentInset)
		const measuredWidth, measuredHeight, measuredBaseline = measure(
			-- A known size is within its limits already.
			width and insideWidth,
			height and insideHeight,
			contentSpace(space.x, limited.x, contentInset.x, insideWidth),
			contentSpace(space.y, limited.y, contentInset.y, insideHeight)
		)
		if Counters.running ~= layout then
			rejectOverlap(node, measure, layout)
			Counters.running = layout
			Counters.editsAtStart = editsAtStart
			if Counters.edits ~= editsAtStart then
				-- The node may have left the tree since this layout began, which hides an overlap. The edits already leave
				-- this layout's tree dirty. This layout may go on to overwrite sizes that newer ones stored. Counting an
				-- edit leaves the trees of those still running dirty, and `lastDisturbed` keeps full layouts stored by any of
				-- them from being used again.
				Counters.edits += 1
				Counters.lastDisturbed = Counters.layouts
			end
		end
		if not (Length.isPixels(measuredWidth) and Length.isPixels(measuredHeight)) then
			rejectMeasured(measure, measuredWidth, measuredHeight)
		end
		if measuredBaseline ~= nil then
			if not (type(measuredBaseline) == "number" and math.isfinite(measuredBaseline)) then
				rejectBaseline(measure, measuredBaseline)
			end
			-- To the nearest 1/64, the unit of `Content`. Written out because a call to another module is not inlined.
			contentBaseline = math.floor(measuredBaseline * 64 + 0.5) / 64
		end
		contentWidth = Content.roundUp(measuredWidth)
		contentHeight = Content.roundUp(measuredHeight)
	end

	local naturalWidth = contentWidth + contentInset.x
	if ratio then
		naturalWidth = clamp(naturalWidth, transferredMinimum.x, transferredMaximum.x)
		if ratioWidth then
			naturalWidth = math.max(ratioWidth, math.min(naturalWidth, maximum.x))
		end
	end
	const usedWidth = width or clamp(naturalWidth, minimum.x, maximum.x)
	local naturalHeight = contentHeight + contentInset.y
	if ratio and not height then
		const fromRatio = (usedWidth - sizingInset.x) / ratio + sizingInset.y
		naturalHeight = if growsY then math.max(fromRatio, math.min(naturalHeight, maximum.y)) else fromRatio
	end
	const usedHeight = height or clamp(naturalHeight, minimum.y, maximum.y)
	const size = vector.create(usedWidth, usedHeight)
	local offset = 0
	const alignContent = style.container.alignContent
	if alignContent ~= "normal" and node._measure then
		-- From the content box that hosts see. Its height and that of the content are multiples of 1/64, so that no
		-- offset comes from the error of a sum.
		-- It stops at 0 where a scrollbar is higher than the room for it. In Chrome 156 and WebKit it becomes negative
		-- there, and `unsafe` moves the content further up.
		const _, insideHeight = Content.sizeInside(size, contentInset)
		offset = contentOffset(alignContent, insideHeight - contentHeight)
	end
	-- Without a baseline from the content, the bottom of the border box stands in for it.
	const baseline = if contentBaseline then contentBaseline + offset + paddingStart.y + borderStart.y else usedHeight
	const result = vector.create(usedWidth, usedHeight, baseline)
	if request ~= "layout" then
		return result
	end

	node._size = size
	-- With the precision of a result, so that it is the baseline that a measurement gives.
	node._baseline = result.z
	node._paddingStart = vector.create(paddingStart.x, paddingStart.y, offset)
	node._paddingEnd = paddingEnd
	node._borderStart = borderStart
	node._borderEnd = borderEnd
	node._scrollbarSize = scrollbarSize
	node._marginAreaStart = vector.zero
	node._marginAreaEnd = vector.zero

	-- Content starts after the padding on the side where its lines start. Only a scroll container can also be scrolled to
	-- the padding after the content.
	const isRtl = style.direction == "rtl"
	const isScrollContainer = style.overflowX == "hidden"
		or style.overflowX == "scroll"
		or style.overflowY == "hidden"
		or style.overflowY == "scroll"
	local extentX = contentWidth + (if isRtl then paddingEnd.x else paddingStart.x)
	-- What `unsafe` moves above the top is out of reach. Chrome 156 and Gecko agree on that, but in a scroll container
	-- Chrome counts it and can scroll up to it, as in CSS Box Alignment 3, 5.3. Flow keeps to one rule for all boxes, as
	-- Gecko does: they are scrolled from the top. https://www.w3.org/TR/css-align-3/#overflow-scroll-position
	local extentY = contentHeight + offset + paddingStart.y
	if isScrollContainer then
		extentX += if isRtl then paddingStart.x else paddingEnd.x
		extentY += paddingEnd.y
	end
	-- The boxes around this one still count that part, as in all three browsers, unless this one clips it.
	const overflowTop = if isScrollContainer then 0 else math.min(offset + paddingStart.y, 0)
	if isRtl then
		-- Content that does not fit sticks out on the left.
		const clientWidth = math.max(usedWidth - borderSum.x - scrollbarSize.x, 0)
		node._overflowStart = vector.create(math.min(clientWidth - extentX, 0), overflowTop)
		node._overflowEnd = vector.create(clientWidth, extentY)
	else
		node._overflowStart = vector.create(0, overflowTop)
		node._overflowEnd = vector.create(extentX, extentY)
	end
	return result
end

return leaf
