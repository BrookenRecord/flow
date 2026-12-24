--- Out-of-flow positioning: boxes with `position = "absolute"` or `"fixed"`. They take no part in the layout of their
--- parent. Their containing block sizes and places them once its own layout is done, against its padding box.
--- https://www.w3.org/TR/css-position-3/#abspos-layout
---
--- Any container can be a containing block, so this is a pass around the algorithms rather than part of one. The
--- dispatcher runs `place` after the full layout of every node with children:
---
--- - A box is found by the full layout of its parent. Each full layout collects the boxes of its children and those that
---   its children left, in tree order, places those that it is the containing block for, and keeps the others in
---   `_outOfFlow` for its own parent. A full layout that comes from the cache keeps its list too.
--- - The containing block of an absolutely positioned box is its nearest ancestor whose `position` is not `static`, and
---   that of a fixed box is the initial one, which the root places with `placeInInitialContainingBlock`. So is that of an
---   absolutely positioned box without such an ancestor. https://www.w3.org/TR/css-position-3/#def-cb
--- - Positions are stored, as all others, relative to the parent of the box. The parents in between have their layouts
---   already, so their positions say where the parent is in the containing block.
--- - A box's position is a write below the nodes in between, which they did not make. Their stored layouts stay, because
---   a box never changes the size or the layout of its parent, and its containing block places it again after each of its
---   own full layouts. The containing block makes the publish walk go through them, as `Contract.Algorithm` requires.
---
--- Sections without a name are from CSS Positioned Layout 3. Horizontal positions are in pixels from the left, also in a
--- right-to-left containing block, where the inline axis starts at the right.

const Alignment = require("../style/alignment")
const Content = require("./content")
const Contract = require("./contract")
const Length = require("../style/length")
const Node = require("../tree/node")
const Style = require("../style/style")

type Algorithm = Contract.Algorithm
type Display = index<Style.Style, "display">
type Node = Node.Node
type Style = Style.Style

const AUTO = Length.AUTO
const MIN_CONTENT = Length.MIN_CONTENT
const MAX_CONTENT = Length.MAX_CONTENT
const FIT_CONTENT = Length.FIT_CONTENT
const STRETCH = Length.STRETCH
const KEYWORDS = Alignment.KEYWORDS
const IS_SAFE = Alignment.IS_SAFE

--- 3.5.2. The Static Position Rectangle: where a child of `parent` would be if it were in flow, which places a box
--- whose insets on an axis are both `auto`. https://www.w3.org/TR/css-position-3/#staticpos-rect
---
--- Returns the start and the end of the rectangle, measured from the corner of the parent's border box; on each axis,
--- where the box is aligned in it, as a fraction of the space that it leaves: 0 at the left or top, 0.5 in the center, 1
--- at the right or bottom; and the same for a box that is larger than the rectangle, which a `safe` alignment puts at the
--- start. Reads only the styles of both and the layout that the parent stored.
export type StaticPosition = (parent: Node, child: Node) -> (vector, vector, vector, vector)

--- By the `display` of the parent. Algorithms are added here rather than required, as in `Dispatch.algorithms`.
const staticPositions: { [Display]: StaticPosition } = {}

--- The self-alignment of a box, with `self-start` and `self-end` already resolved: logical, so `start` is on the right
--- of a right-to-left axis.
type SelfAlignment = "normal" | "stretch" | "start" | "center" | "end"
--- What happens to a box that its inset-modified containing block is too small for.
--- https://www.w3.org/TR/css-align-3/#overflow-values
type Safety = "safe" | "unsafe" | "default"

const function clamp(size: number, minimum: number, maximum: number): number
	return math.max(minimum, math.min(size, maximum))
end

const function isScrollContainer(style: Style): boolean
	const x, y = style.overflowX, style.overflowY
	return x == "hidden" or x == "scroll" or y == "hidden" or y == "scroll"
end

--- Whether a box can be scrolled on an axis with this overflow.
const function scrolls(overflow: index<Style, "overflowX">): boolean
	return overflow == "hidden" or overflow == "scroll"
end

--- A margin in pixels, or nil for `auto`. Percentages of margins resolve against the width of the containing block.
const function marginOf(length: Length.Length, width: number): number?
	return if length == AUTO then nil else Length.resolve(length, width) or 0
end

--- Converts a height to a width with the aspect ratio, which applies to the box inside `inset`.
--- https://www.w3.org/TR/css-sizing-4/#aspect-ratio
const function toWidth(height: number, ratio: number, inset: vector): number
	return (height - inset.y) * ratio + inset.x
end

--- Converts a width to a height with the aspect ratio, as `toWidth` does the other way.
const function toHeight(width: number, ratio: number, inset: vector): number
	return (width - inset.x) / ratio + inset.y
end

--- Whether a size in the style is a sizing keyword that the content decides.
const function isContentSized(sizing: Length.Length): boolean
	return sizing == MIN_CONTENT or sizing == MAX_CONTENT or sizing == FIT_CONTENT
end

--- The room to measure a box in for a size in the style that `isContentSized`: none for `min-content`, any for
--- `max-content`, and `room` for `fit-content`. https://www.w3.org/TR/css-sizing-3/#sizing-values
const function contentRoom(sizing: Length.Length, room: number): number
	if sizing == MIN_CONTENT then
		return -math.huge
	elseif sizing == MAX_CONTENT then
		return math.huge
	end
	return room
end

--- The start of a box of `size` that is aligned between `start` and `finish` at `fraction`: 0, 0.5 or 1. Either end may be
--- infinite, but only where the box is aligned to the other one.
const function alignIn(start: number, finish: number, size: number, fraction: number): number
	if fraction == 0 then
		return start
	elseif fraction == 1 then
		return finish - size
	end
	return (start + finish - size) / 2
end

--- `alignSelf`, which aligns the box itself on the vertical axis. For the actual position of an absolutely positioned
--- box, `auto` behaves as `normal`. The axis is never reversed, so `self-start` is `start`.
--- https://www.w3.org/TR/css-align-3/#align-self-property
const function verticalAlignmentOf(style: Style): (SelfAlignment, Safety)
	const value = style.item.alignSelf
	if value == "auto" then
		return "normal", "default"
	end
	const keyword = KEYWORDS[value]
	-- `unsafe` is spelled out where the keyword differs from the value, which `IS_SAFE` does not tell apart.
	const safety: Safety = if IS_SAFE[value] then "safe" elseif keyword ~= value then "unsafe" else "default"
	if keyword == "normal" or keyword == "stretch" or keyword == "center" then
		return keyword, safety
	elseif keyword == "end" or keyword == "flex-end" or keyword == "self-end" then
		return "end", safety
	end
	-- That includes `baseline`, whose fallback alignment is `start`.
	return "start", safety
end

--- 3.5.1. Resolving Insets: the inset-modified containing block on one axis, which runs from 0 to `size`. Returns its start
--- and end. `isReversed` says that the axis starts at its end, as the inline axis of a right-to-left containing block
--- does. https://www.w3.org/TR/css-position-3/#resolving-insets
const function insetModified(
	size: number,
	insetStart: number?,
	insetEnd: number?,
	staticStart: number,
	staticEnd: number,
	staticAlignment: number,
	isReversed: boolean
): (number, number)
	local start, finish = 0, size
	-- An inset that is `auto` is the weaker one, or else the one at the logical end. It gives way where the two overlap.
	-- With both `auto`, which one gives way makes no difference: the length is 0 either way, and the position of the box
	-- comes from its static position rectangle instead.
	local isStartWeaker = isReversed
	if insetStart and insetEnd then
		start, finish = insetStart, size - insetEnd
	elseif insetStart then
		start, isStartWeaker = insetStart, false
	elseif insetEnd then
		finish, isStartWeaker = size - insetEnd, true
	elseif staticAlignment == 0 then
		-- Both are `auto`: the static position takes the place of the inset on the side that the box is aligned to, and
		-- the other is 0. Aligned to the center, the box gets as much room on both sides as there is on the nearer one.
		start = staticStart
	elseif staticAlignment == 1 then
		finish = staticEnd
	else
		const center = (staticStart + staticEnd) / 2
		if math.abs(center) <= math.abs(size - center) then
			finish = 2 * center
		else
			start = 2 * center - size
		end
	end
	if finish < start then
		if isStartWeaker then
			start = finish
		else
			finish = start
		end
	end
	return start, finish
end

--- 4.2. Auto Margins of Absolutely-Positioned Boxes: shares out the room that the box leaves in its inset-modified
--- containing block, which may be negative. Returns both margins. https://www.w3.org/TR/css-position-3/#abspos-margins
const function resolveMargins(
	start: number,
	finish: number,
	size: number,
	marginStart: number?,
	marginEnd: number?,
	hasBothInsets: boolean,
	isInline: boolean,
	isReversed: boolean
): (number, number)
	if marginStart and marginEnd then
		return marginStart, marginEnd
	elseif not hasBothInsets then
		return marginStart or 0, marginEnd or 0
	end
	const freeSpace = finish - start - size
	if marginStart then
		return marginStart, freeSpace - marginStart
	elseif marginEnd then
		return freeSpace - marginEnd, marginEnd
	elseif freeSpace < 0 and isInline then
		-- On the inline axis, the margin at the logical end takes what does not fit.
		return if isReversed then freeSpace else 0, if isReversed then 0 else freeSpace
	end
	return freeSpace / 2, freeSpace / 2
end

--- 5. Absolute Positioning Alignment: the start of the border box on one axis.
--- https://www.w3.org/TR/css-position-3/#abspos-alignment
---
--- `size` is the length of the axis of the containing block, and `start` and `finish` are the inset-modified containing
--- block on it.
const function position(
	size: number,
	start: number,
	finish: number,
	boxSize: number,
	marginStart: number,
	marginEnd: number,
	insetStart: number?,
	insetEnd: number?,
	hasAutoMargin: boolean,
	staticStart: number,
	staticEnd: number,
	staticAlignment: number,
	staticOverflowAlignment: number,
	alignment: SelfAlignment,
	safety: Safety,
	isReversed: boolean,
	isScrollAxis: boolean
): number
	const marginBox = boxSize + marginStart + marginEnd
	const room = finish - start
	-- Where the logical start of the axis is, as a fraction.
	const startFraction = if isReversed then 1 else 0
	if not insetStart and not insetEnd then
		-- The box is aligned in its static position rectangle, which is also what a safe alignment keeps it in, as in
		-- WebKit and Gecko. CSS Box Alignment 3 and Chrome 156 keep it in its inset-modified containing block instead.
		-- https://www.w3.org/TR/css-align-3/#auto-safety-position
		const overflows = marginBox > staticEnd - staticStart
		const fraction = if overflows then staticOverflowAlignment else staticAlignment
		return alignIn(staticStart, staticEnd, marginBox, fraction) + marginStart
	elseif not insetEnd then
		-- With one inset `auto`, against the edge of the other.
		return start + marginStart
	elseif not insetStart then
		return finish - boxSize - marginEnd
	elseif hasAutoMargin then
		-- Auto margins have taken up all the room.
		return start + marginStart
	end

	-- Otherwise the self-alignment of the box decides. `normal` and `stretch` align it to the start.
	local fraction = startFraction
	if alignment == "center" then
		fraction = 0.5
	elseif alignment == "end" then
		fraction = 1 - startFraction
	end
	if safety == "unsafe" or marginBox <= room then
		return alignIn(start, finish, marginBox, fraction) + marginStart
	elseif safety == "safe" then
		return alignIn(start, finish, marginBox, startFraction) + marginStart
	elseif alignment == "normal" then
		return alignIn(start, finish, marginBox, fraction) + marginStart
	end
	-- Without `safe` or `unsafe`, a box that does not fit stays within both the inset-modified containing block and the
	-- containing block, as far as it can, and then at the start of that area. A scroll container can be scrolled to what
	-- overflows its end. https://www.w3.org/TR/css-align-3/#auto-safety-position
	local limitStart, limitEnd = math.min(start, 0), math.max(finish, size)
	if isScrollAxis then
		if isReversed then
			limitStart = -math.huge
		else
			limitEnd = math.huge
		end
	end
	if marginBox <= limitEnd - limitStart then
		const aligned = alignIn(start, finish, marginBox, fraction)
		return math.max(math.min(aligned, limitEnd - marginBox), limitStart) + marginStart
	end
	return alignIn(limitStart, limitEnd, marginBox, startFraction) + marginStart
end

--- Sizes and lays out a box in a containing block whose padding box has the size `area`, and returns where its border box
--- goes, measured from the corner of that padding box. Stores the margins of the box, but not its position. The static
--- position is measured from the same corner. `isRtl` is the direction of the containing block, and `scrollsX` and
--- `scrollsY` say whether it is a scroll container that scrolls on that axis.
const function layOutBox(
	compute: Algorithm,
	box: Node,
	area: vector,
	staticStart: vector,
	staticEnd: vector,
	staticAlignment: vector,
	staticOverflowAlignment: vector,
	isRtl: boolean,
	scrollsX: boolean,
	scrollsY: boolean
): vector
	const style = box._style
	const areaWidth, areaHeight = area.x, area.y

	-- Percentages of insets resolve against the side of the containing block on their axis.
	-- https://www.w3.org/TR/css-position-3/#insets
	const left, right = Length.resolve(style.left, areaWidth), Length.resolve(style.right, areaWidth)
	const top, bottom = Length.resolve(style.top, areaHeight), Length.resolve(style.bottom, areaHeight)
	const marginLeft, marginRight = marginOf(style.marginLeft, areaWidth), marginOf(style.marginRight, areaWidth)
	const marginTop, marginBottom = marginOf(style.marginTop, areaWidth), marginOf(style.marginBottom, areaWidth)
	const paddingBorder = Length.resolvePair(style.paddingLeft, style.paddingTop, areaWidth)
		+ Length.resolvePair(style.paddingRight, style.paddingBottom, areaWidth)
		+ (style.borderStart + style.borderEnd)
	const sizingInset = if style.boxSizing == "content-box" then paddingBorder else vector.zero

	-- The sizes in the style, of the border box. A box is never smaller than its padding and border.
	local width, height = Length.resolve(style.width, areaWidth), Length.resolve(style.height, areaHeight)
	const hasOwnWidth = width ~= nil
	const minWidth, minHeight = Length.resolve(style.minWidth, areaWidth), Length.resolve(style.minHeight, areaHeight)
	const maxWidth, maxHeight = Length.resolve(style.maxWidth, areaWidth), Length.resolve(style.maxHeight, areaHeight)
	const minimumX = math.max(if minWidth then minWidth + sizingInset.x else 0, paddingBorder.x)
	const minimumY = math.max(if minHeight then minHeight + sizingInset.y else 0, paddingBorder.y)
	const maximumX = if maxWidth then maxWidth + sizingInset.x else math.huge
	const maximumY = if maxHeight then maxHeight + sizingInset.y else math.huge
	width = width and clamp(width + sizingInset.x, minimumX, maximumX)
	height = height and clamp(height + sizingInset.y, minimumY, maximumY)
	-- The aspect ratio applies to the box that `boxSizing` names. https://www.w3.org/TR/css-sizing-4/#aspect-ratio
	const ratio = style.aspectRatio

	-- Flow has no `justifySelf`, so the box is aligned as `normal` on the horizontal axis.
	const alignmentX: SelfAlignment, safetyX: Safety = "normal", "default"
	const alignmentY, safetyY = verticalAlignmentOf(style)
	const startX, endX = insetModified(areaWidth, left, right, staticStart.x, staticEnd.x, staticAlignment.x, isRtl)
	const startY, endY = insetModified(areaHeight, top, bottom, staticStart.y, staticEnd.y, staticAlignment.y, false)

	-- The room that the box can fill, without its margins: the stretch-fit size on each axis.
	-- https://www.w3.org/TR/css-sizing-4/#stretch-fit-sizing
	const stretchX = math.max(endX - startX - (marginLeft or 0) - (marginRight or 0), 0)
	const stretchY = math.max(endY - startY - (marginTop or 0) - (marginBottom or 0), 0)
	const availableWidth = clamp(stretchX, minimumX, maximumX)
	const availableHeight = clamp(stretchY, minimumY, maximumY)

	-- Sizing keywords take the place of sizes in the style, before the automatic sizes below. `stretch` is the
	-- stretch-fit size, and on the horizontal axis the others measure the content in the room that they ask for, or
	-- with an aspect ratio and a height take the width that the ratio gives, as in `flexbox.luau`. The height of content
	-- is the same under any constraint, so there the other keywords act as `auto`, except that they do not stretch the
	-- box. https://www.w3.org/TR/css-sizing-3/#sizing-values
	const hasSizingKeyword = style.hasSizingKeyword
	if hasSizingKeyword then
		if not height and style.height == STRETCH then
			height = availableHeight
		end
		const sizingX = style.width
		-- With an aspect ratio and no height, a keyword that the content decides acts as `auto` below.
		if not width and (sizingX == STRETCH or (isContentSized(sizingX) and (height or not ratio))) then
			local decided = availableWidth
			if ratio and height and sizingX ~= STRETCH then
				decided = clamp(toWidth(height, ratio, sizingInset), minimumX, maximumX)
			elseif sizingX ~= STRETCH then
				const room = contentRoom(sizingX, availableWidth)
				const measured =
					compute(box, "measureWidth", true, nil, height, true, areaWidth, areaHeight, room, availableHeight)
				decided = clamp(measured.x, minimumX, maximumX)
			end
			width = decided
		end
	end

	-- 4.1. Automatic Sizes of Absolutely-Positioned Boxes: a box without a size of its own fills its inset-modified
	-- containing block if neither inset is `auto` and it is aligned as `normal` or `stretch`. Otherwise it gets its
	-- fit-content size in the same room. https://www.w3.org/TR/css-position-3/#abspos-auto-size
	-- A side that is stretched passes through the aspect ratio to the other, unless both are stretched explicitly.
	-- A sizing keyword has decided the width already. One that the content decides keeps a height from stretching.
	const stretchesX = left ~= nil
		and right ~= nil
		and not (hasSizingKeyword and isContentSized(style.width))
		and (alignmentX == "normal" or alignmentX == "stretch")
	const stretchesY = top ~= nil
		and bottom ~= nil
		and not (hasSizingKeyword and isContentSized(style.height))
		and (alignmentY == "normal" or alignmentY == "stretch")
	const stretchRatio = if alignmentX == "stretch" and alignmentY == "stretch" then nil else ratio
	if not width and stretchesX and not (height and stretchRatio) then
		width = availableWidth
		if ratio then
			-- The limits of the height pass through the ratio to an automatic width that fills the room, too, and apply
			-- before its own. Padding and border are no such limit where the style sets no minimum, as in WebKit and
			-- Gecko. Chrome passes them as well.
			-- The specification also passes limits of the width to a height that fills the room, and so do Chrome and
			-- Gecko. Flow keeps the height that the insets give, as WebKit does.
			-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-size-transfers
			const lowest = if minHeight then toWidth(minimumY, ratio, sizingInset) else 0
			const highest = toWidth(math.max(maximumY, minimumY), ratio, sizingInset)
			width = clamp(clamp(stretchX, lowest, highest), minimumX, maximumX)
		end
	end
	if not height and stretchesY and not (width and stretchRatio) then
		height = availableHeight
	end

	-- Percentages in the box resolve against a height that does not come from its content. One that the content made
	-- larger than the ratio gives is not definite, and they resolve against the height from the ratio instead, as in
	-- flexbox, Chrome, WebKit and Gecko.
	local isGrownByContent = false

	-- CSS Sizing 4, 4.2. Effects on Automatic Sizes: a side without a size of its own gets one from the other through the
	-- aspect ratio. Where neither has one, the width comes from the content, within the limits that pass to it from the
	-- height (4.4) and apply before its own. https://www.w3.org/TR/css-sizing-4/#aspect-ratio-automatic
	-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-size-transfers
	--
	-- 4.3. Automatic Content-based Minimum Sizes: content that cannot be scrolled may make the side that comes from the
	-- ratio larger, up to its maximum, unless the style sets a minimum there. A width of its own leaves no such side
	-- (4.2). https://www.w3.org/TR/css-sizing-4/#aspect-ratio-minimum
	-- As in `leaf.luau`, Chrome 156 takes the width to be that side wherever the height is definite, and widens it.
	-- Flow follows the specification, so that a box keeps its own width. A width from the insets is automatic, so it
	-- does not count.
	if ratio then
		const canGrow = not isScrollContainer(style)
		if not width and not height then
			const transferredMinimum = toWidth(minimumY, ratio, sizingInset)
			const transferredMaximum = toWidth(maximumY, ratio, sizingInset)
			const sizingX = style.width
			const asked = if hasSizingKeyword and isContentSized(sizingX)
				then contentRoom(sizingX, availableWidth)
				else availableWidth
			const room = clamp(clamp(asked, transferredMinimum, transferredMaximum), minimumX, maximumX)
			const measured =
				compute(box, "measureWidth", true, nil, nil, true, areaWidth, areaHeight, room, availableHeight)
			width = clamp(clamp(measured.x, transferredMinimum, transferredMaximum), minimumX, maximumX)
		end
		if height then
			local fromRatio = width or clamp(toWidth(height, ratio, sizingInset), minimumX, maximumX)
			if canGrow and style.minWidth == AUTO and not hasOwnWidth then
				const measured = compute(
					box,
					"measureWidth",
					true,
					nil,
					height,
					true,
					areaWidth,
					areaHeight,
					fromRatio,
					availableHeight
				)
				fromRatio = clamp(math.max(fromRatio, math.min(measured.x, maximumX)), minimumX, maximumX)
			end
			width = fromRatio
		elseif const decided = width then
			local fromRatio = clamp(toHeight(decided, ratio, sizingInset), minimumY, maximumY)
			const heightStyle = style.height
			if canGrow and style.minHeight == AUTO and (heightStyle == AUTO or isContentSized(heightStyle)) then
				-- With its size styles, so that a box that lays out children stretches them into the height from the
				-- ratio, and their content does not count, as in Chrome and Gecko.
				const measured = compute(
					box,
					"measureHeight",
					false,
					decided,
					nil,
					true,
					areaWidth,
					areaHeight,
					decided,
					availableHeight
				)
				const grown = clamp(math.max(fromRatio, math.min(measured.y, maximumY)), minimumY, maximumY)
				isGrownByContent = grown > fromRatio
				fromRatio = grown
			end
			height = fromRatio
		end
	end
	const isHeightDefinite = height ~= nil and not isGrownByContent

	-- The width comes first, because the height can depend on it, as that of text or of percentages in the content does.
	if not width then
		const measured = compute(
			box,
			"measureWidth",
			true,
			nil,
			height,
			true,
			areaWidth,
			areaHeight,
			availableWidth,
			availableHeight
		)
		width = clamp(measured.x, minimumX, maximumX)
	end
	if not height then
		const measured = compute(
			box,
			"measureHeight",
			true,
			width,
			nil,
			true,
			areaWidth,
			areaHeight,
			availableWidth,
			availableHeight
		)
		height = clamp(measured.y, minimumY, maximumY)
	end
	const usedWidth, usedHeight = width :: number, height :: number
	compute(
		box,
		"layout",
		true,
		usedWidth,
		usedHeight,
		isHeightDefinite,
		areaWidth,
		areaHeight,
		availableWidth,
		availableHeight
	)

	const hasInsetsX, hasInsetsY = left ~= nil and right ~= nil, top ~= nil and bottom ~= nil
	const leftMargin, rightMargin =
		resolveMargins(startX, endX, usedWidth, marginLeft, marginRight, hasInsetsX, true, isRtl)
	const topMargin, bottomMargin =
		resolveMargins(startY, endY, usedHeight, marginTop, marginBottom, hasInsetsY, false, false)
	box._marginStart = vector.create(leftMargin, topMargin)
	box._marginEnd = vector.create(rightMargin, bottomMargin)
	return vector.create(
		position(
			areaWidth,
			startX,
			endX,
			usedWidth,
			leftMargin,
			rightMargin,
			left,
			right,
			marginLeft == nil or marginRight == nil,
			staticStart.x,
			staticEnd.x,
			staticAlignment.x,
			staticOverflowAlignment.x,
			alignmentX,
			safetyX,
			isRtl,
			scrollsX
		),
		position(
			areaHeight,
			startY,
			endY,
			usedHeight,
			topMargin,
			bottomMargin,
			top,
			bottom,
			marginTop == nil or marginBottom == nil,
			staticStart.y,
			staticEnd.y,
			staticAlignment.y,
			staticOverflowAlignment.y,
			alignmentY,
			safetyY,
			false,
			scrollsY
		)
	)
end

--- Places a box whose containing block is `container`, and returns where its border box is in the padding box of the
--- containing block, which has the size `area` and starts at `areaStart` in the border box. Returns nil for a box that is
--- no longer below the containing block.
const function placeBox(
	compute: Algorithm,
	container: Node,
	box: Node,
	area: vector,
	areaStart: vector,
	isRtl: boolean,
	scrollsX: boolean,
	scrollsY: boolean
): vector?
	const parent = box._parent
	-- Where the parent is in the containing block. The nodes in between have their final positions. The walk that
	-- publishes the layout would skip the box below them if they still had what it last published.
	local offset = vector.zero
	local between = parent
	while between ~= container do
		if between == nil then
			-- A measure function took the box out from below the containing block during this layout, which leaves the
			-- tree dirty. Its new place is not known yet.
			return nil
		end
		offset += between._position
		between._publishedWith = nil
		between = between._parent
	end
	const shift = offset - areaStart

	const parentNode = parent :: Node
	const display = parentNode._style.display
	const staticPosition = staticPositions[display]
	if staticPosition == nil then
		-- The same goes for a parent that a measure function has hidden.
		if display == "none" then
			return nil
		end
		error(`Cannot place an out-of-flow box: no static position for display "{display}"`, 0)
	end
	const staticStart, staticEnd, staticAlignment, staticOverflowAlignment = staticPosition(parentNode, box)
	const location = layOutBox(
		compute,
		box,
		area,
		staticStart + shift,
		staticEnd + shift,
		staticAlignment,
		staticOverflowAlignment,
		isRtl,
		scrollsX,
		scrollsY
	)
	box._position = location - shift
	return location
end

--- The padding box of a node, which an out-of-flow box is placed in: its size, and where it starts in the border box.
const function paddingBoxOf(container: Node): (vector, vector)
	const scrollbar, borderStart = container._scrollbarSize, container._borderStart
	const size = vector.max(container._size - borderStart - container._borderEnd - scrollbar, vector.zero)
	return size, borderStart + vector.create(Content.scrollbarOnLeft(container), 0)
end

--- Adds the area that a box placed at `location` covers to the scrollable overflow of its containing block. Counted as
--- for a child in flow, but without its margins, and without the padding of the container after it. A box that is
--- empty does not count, even in a scroll container, where an empty item in flow does: CSS Overflow 3 ignores border
--- boxes with zero area, and counts margin areas only of flex and grid items. Chrome 156 agrees.
--- https://www.w3.org/TR/css-overflow-3/#scrollable
const function addOverflow(container: Node, box: Node, location: vector, area: vector)
	const style = box._style
	const size = box._size
	local boxStart, boxEnd = vector.zero, size
	if not isScrollContainer(style) then
		-- What sticks out of the box counts too, except on an axis that the box clips.
		const visible =
			vector.create(if style.overflowX == "visible" then 1 else 0, if style.overflowY == "visible" then 1 else 0)
		boxStart = vector.min((box._overflowStart + box._borderStart) * visible, vector.zero)
		boxEnd = vector.max((box._overflowEnd + box._borderStart) * visible, size)
	end
	if boxEnd.x <= boxStart.x or boxEnd.y <= boxStart.y then
		return
	end
	boxStart += location
	boxEnd += location
	const containerStyle = container._style
	-- A container that a measure function has hidden during its layout has no scroll origin. Its tree is dirty.
	const scrollOrigin = Content.scrollOrigins[containerStyle.display]
	if scrollOrigin and isScrollContainer(containerStyle) then
		-- No one can scroll to a box that is entirely before the corner that the container is scrolled from.
		const isFromRight, isFromBottom = scrollOrigin(container)
		if
			(if isFromRight then boxStart.x >= area.x else boxEnd.x <= 0)
			or (if isFromBottom then boxStart.y >= area.y else boxEnd.y <= 0)
		then
			return
		end
	end
	container._overflowStart = vector.min(container._overflowStart, boxStart)
	container._overflowEnd = vector.max(container._overflowEnd, boxEnd)
end

--- Takes a box that the full layout of `container` found: places it if `container` is its containing block, or adds it to
--- `boxes`, which holds `count` boxes so far and is the list of `container`. Returns the list, which is new if there was
--- none, and the count.
const function offer(
	compute: Algorithm,
	container: Node,
	box: Node,
	isContainingBlock: boolean,
	boxes: { Node }?,
	count: number
): ({ Node }?, number)
	if isContainingBlock and box._style.position == "absolute" then
		const area, areaStart = paddingBoxOf(container)
		const style = container._style
		const location = placeBox(
			compute,
			container,
			box,
			area,
			areaStart,
			style.direction == "rtl",
			scrolls(style.overflowX),
			scrolls(style.overflowY)
		)
		if location == nil then
			return boxes, count
		end
		addOverflow(container, box, location, area)
		-- Boxes inside it that it is not the containing block for: fixed ones, which only the initial one places.
		if const inner = box._outOfFlow then
			for _, other in inner do
				boxes, count = offer(compute, container, other, isContainingBlock, boxes, count)
			end
		end
		return boxes, count
	end
	count += 1
	if boxes then
		boxes[count] = box
		return boxes, count
	end
	const created = { box }
	container._outOfFlow = created
	return created, count
end

--- Finishes the full layout of a node with children: finds the out-of-flow boxes of its children and below, places those
--- that it is the containing block for, and keeps the others in `_outOfFlow`. A node whose `position` is not `static`
--- is the containing block of the absolutely positioned boxes below it.
---
--- Allocates only the first time that a node finds a box it does not place.
const function place(container: Node, compute: Algorithm)
	const isContainingBlock = container._style.position ~= "static"
	local boxes = container._outOfFlow
	local count = 0
	const overflowStart, overflowEnd = container._overflowStart, container._overflowEnd
	for _, child in container._children do
		const style = child._style
		if style.display == "none" then
			continue
		end
		const position = style.position
		if position == "absolute" or position == "fixed" then
			boxes, count = offer(compute, container, child, isContainingBlock, boxes, count)
		elseif const found = child._outOfFlow then
			for _, box in found do
				boxes, count = offer(compute, container, box, isContainingBlock, boxes, count)
			end
		end
	end
	if boxes then
		-- The list never has gaps, so the type of its places has no nil. Cutting off the end is the one exception.
		const places = boxes :: { Node? }
		for index = #places, count + 1, -1 do
			places[index] = nil
		end
	end

	-- A scroll container cannot be scrolled past the corner that it is scrolled from, as for its children in flow.
	const style = container._style
	const scrollOrigin = Content.scrollOrigins[style.display]
	if
		scrollOrigin
		and isScrollContainer(style)
		and (container._overflowStart ~= overflowStart or container._overflowEnd ~= overflowEnd)
	then
		const isFromRight, isFromBottom = scrollOrigin(container)
		const area = paddingBoxOf(container)
		const start, finish = container._overflowStart, container._overflowEnd
		container._overflowStart =
			vector.create(if isFromRight then start.x else 0, if isFromBottom then start.y else 0)
		container._overflowEnd = vector.create(
			if isFromRight then math.min(finish.x, area.x) else finish.x,
			if isFromBottom then math.min(finish.y, area.y) else finish.y
		)
	end
end

--- Places a box and then the boxes inside it that it left, all in the initial containing block.
const function placeInitially(compute: Algorithm, root: Node, box: Node, area: vector, areaStart: vector)
	const style = root._style
	const location = placeBox(
		compute,
		root,
		box,
		area,
		areaStart,
		style.direction == "rtl",
		scrolls(style.overflowX),
		scrolls(style.overflowY)
	)
	if location == nil then
		return
	end
	if const inner = box._outOfFlow then
		for _, other in inner do
			placeInitially(compute, root, other, area, areaStart)
		end
	end
end

--- Places the boxes that the root's full layout left: those whose containing block is the initial containing block. It
--- has the size of the window and the corner of the space for the tree. On an axis where the window is not known, it is
--- the padding box of the root. https://www.w3.org/TR/css-position-3/#def-cb
---
--- The root's own scrollbars take room from it, but its scrollable overflow does not include these boxes, because it is
--- not their containing block.
const function placeInInitialContainingBlock(
	root: Node,
	compute: Algorithm,
	windowWidth: number?,
	windowHeight: number?
)
	const boxes = root._outOfFlow
	if boxes == nil or #boxes == 0 then
		return
	end
	const scrollbar = root._scrollbarSize
	const paddingBox, paddingStart = paddingBoxOf(root)
	-- In 32 bits, as in the root's key, so that windows that share a key give the same area.
	const window = vector.max(vector.create(windowWidth or 0, windowHeight or 0) - scrollbar, vector.zero)
	const area =
		vector.create(if windowWidth then window.x else paddingBox.x, if windowHeight then window.y else paddingBox.y)
	const areaStart = vector.create(
		if windowWidth then -root._position.x else paddingStart.x,
		if windowHeight then -root._position.y else paddingStart.y
	)
	for _, box in boxes do
		placeInitially(compute, root, box, area, areaStart)
	end
end

--- Lays out a root that is itself out of flow, in a window of the given size, which is its containing block. Its static
--- position is the corner of the window where lines start. Stores its position and margins.
const function placeInWindow(root: Node, compute: Algorithm, width: number, height: number)
	const isRtl = root._style.direction == "rtl"
	const corner = vector.create(if isRtl then width else 0, 0)
	const alignment = vector.create(if isRtl then 1 else 0, 0)
	root._position = layOutBox(
		compute,
		root,
		vector.create(width, height),
		corner,
		corner,
		alignment,
		alignment,
		isRtl,
		false,
		false
	)
end

return table.freeze({
	staticPositions = staticPositions,
	place = place,
	placeInInitialContainingBlock = placeInInitialContainingBlock,
	placeInWindow = placeInWindow,
	--- Only tests use this, to compare it with the overflow of children in flow.
	addOverflow = addOverflow,
})
