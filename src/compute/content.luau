--- Sizes of a node's content: what is left of its box inside padding, border and scrollbars.
---
--- Sizes pass through 32-bit vectors and have padding added and removed, so they come back very slightly different. Text
--- that got back less than it asked for would wrap again. Measured sizes are therefore rounded up to a multiple of 1/64,
--- and the sizes given to hosts to the nearest one. In boxes up to 262,144 pixels, text then never gets less than it asked
--- for. Chrome's unit is also 1/64 of a pixel.

const Node = require("../tree/node")

const UNITS_PER_PIXEL = 64

--- Rounds a measured size up.
const function roundUp(size: number): number
	return math.ceil(size * UNITS_PER_PIXEL) / UNITS_PER_PIXEL
end

--- Converts the size of the border box to the width and height of the content box, each rounded to the nearest 1/64 and
--- never negative. `inset` is what surrounds the content: the start and end of each axis added up. The results are never
--- -0, which `math.round` could give.
---
--- Takes vectors, so that everyone who asks about a box starts from the same 32-bit numbers and gets the same result. The
--- sums themselves are in 64 bits, which adds no error and cannot overflow.
const function sizeInside(size: vector, inset: vector): (number, number)
	const width = math.floor(math.max(size.x - inset.x, 0) * UNITS_PER_PIXEL + 0.5) / UNITS_PER_PIXEL
	const height = math.floor(math.max(size.y - inset.y, 0) * UNITS_PER_PIXEL + 0.5) / UNITS_PER_PIXEL
	return width, height
end

--- The edges of the area that scrolling reaches in a node, from those of its border box: `start` is the left and top
--- edge, and `finish` the right and bottom one. As `scrollWidth` and `scrollHeight` in a browser, this is the scrollable
--- overflow, and at least the area inside the border and scrollbars. https://drafts.csswg.org/cssom-view/#dom-element-scrollwidth
---
--- The overflow of a scroll container already leaves out what lies beyond the corner that it is scrolled from. That of
--- other boxes keeps all of it, for their parents. Chrome counts it only on the sides after the corner where lines start:
--- to the right and below, or to the left and below in a right-to-left box, even where a reversed flex direction places
--- the items from the other end.
const function scrollEdges(node: Node.Node, start: vector, finish: vector): (vector, vector)
	const style = node._style
	const overflowX, overflowY = style.overflowX, style.overflowY
	const isScrollContainer = overflowX == "hidden"
		or overflowX == "scroll"
		or overflowY == "hidden"
		or overflowY == "scroll"
	const isRtl = style.direction == "rtl"
	-- A vertical scrollbar is on the left in a right-to-left box.
	const scrollbar = node._scrollbarSize
	const scrollbarStart = if isRtl then vector.create(scrollbar.x, 0) else vector.zero
	const clientStart = start + node._borderStart + scrollbarStart
	-- Never before the start, as where the scrollbar is wider than the box.
	const clientEnd = vector.max(finish - node._borderEnd - (scrollbar - scrollbarStart), clientStart)

	const overflowStart, overflowEnd = node._overflowStart, node._overflowEnd
	const before = vector.create(
		if isScrollContainer or isRtl then overflowStart.x else 0,
		if isScrollContainer then overflowStart.y else 0
	)
	const after = vector.create(if isRtl and not isScrollContainer then 0 else overflowEnd.x, overflowEnd.y)
	return clientStart + vector.min(before, vector.zero), vector.max(clientStart + after, clientEnd)
end

return table.freeze({
	roundUp = roundUp,
	scrollEdges = scrollEdges,
	sizeInside = sizeInside,
})
