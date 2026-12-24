--- Sizes of a node's content: what is left of its box inside padding, border and scrollbars.
---
--- Sizes pass through 32-bit vectors and have padding added and removed, so they come back very slightly different. Text
--- that got back less than it asked for would wrap again. Measured sizes are therefore rounded up to a multiple of 1/64,
--- and the sizes given to hosts to the nearest one. In boxes up to 262,144 pixels, text then never gets less than it asked
--- for. Chrome's unit is also 1/64 of a pixel.

const Node = require("../tree/node")
const Style = require("../style/style")

type Display = index<Style.Style, "display">
type Node = Node.Node

--- Whether a container is scrolled from its right edge, and whether from its bottom edge, rather than from the left and
--- the top: from the corner where its content starts. That decides which overflow it clips, and which overflow counts
--- in its scroll size. https://www.w3.org/TR/css-overflow-3/#scroll-origin
export type ScrollOrigin = (container: Node) -> (boolean, boolean)

--- By the `display` of a node with children. Algorithms are added here rather than required, as in
--- `Dispatch.algorithms`. A node without children is scrolled from the right only in a right-to-left box.
const scrollOrigins: { [Display]: ScrollOrigin } = {}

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

--- The room that a vertical scrollbar takes on the left of a node: in a right-to-left box, where it is on the left, and
--- never more than the box has inside its border, as in Chrome. 0 in other boxes.
const function scrollbarOnLeft(node: Node): number
	if node._style.direction ~= "rtl" then
		return 0
	end
	const size, borderStart, borderEnd = node._size, node._borderStart, node._borderEnd
	return math.min(node._scrollbarSize.x, math.max(size.x - borderStart.x - borderEnd.x, 0))
end

--- Whether a node is scrolled from its right edge, and whether from its bottom edge. See `ScrollOrigin`.
const function scrollOriginOf(node: Node): (boolean, boolean)
	const style = node._style
	if #node._children > 0 then
		-- A node that a measure function has hidden during its layout has no scroll origin. Its tree is dirty.
		if const scrollOrigin = scrollOrigins[style.display] then
			return scrollOrigin(node)
		end
	end
	return style.direction == "rtl", false
end

--- The edges of the area that scrolling reaches in a node, from those of its border box: `start` is the left and top
--- edge, and `finish` the right and bottom one. As `scrollWidth` and `scrollHeight` in a browser, this is the scrollable
--- overflow, and at least the area inside the border and scrollbars. https://drafts.csswg.org/cssom-view/#dom-element-scrollwidth
---
--- What lies beyond the corner that the node is scrolled from does not count. The overflow of a scroll container already
--- leaves it out; that of other boxes keeps it, for their parents. Chrome 156 takes that corner from `direction` alone in
--- boxes that are not scroll containers, and so counts what a reversed flex direction or `wrap-reverse` places beyond
--- the left or the top. Flow takes it from the flex direction in every box, as Gecko does, so that hosts have one rule and
--- the corner stays where it is when a box becomes a scroll container.
const function scrollEdges(node: Node, start: vector, finish: vector): (vector, vector)
	const scrollbar = node._scrollbarSize
	const scrollbarStart = vector.create(scrollbarOnLeft(node), 0)
	const clientStart = start + node._borderStart + scrollbarStart
	-- Never before the start, as where the scrollbar is wider than the box.
	const clientEnd = vector.max(finish - node._borderEnd - (scrollbar - scrollbarStart), clientStart)

	const overflowStart = vector.min(node._overflowStart, node._marginAreaStart)
	const overflowEnd = vector.max(node._overflowEnd, node._marginAreaEnd)
	-- Where nothing sticks out, as in most boxes, the corner does not matter.
	if overflowStart == vector.zero and vector.min(overflowEnd, clientEnd - clientStart) == overflowEnd then
		return clientStart, clientEnd
	end
	const isFromRight, isFromBottom = scrollOriginOf(node)
	const before =
		vector.create(if isFromRight then overflowStart.x else 0, if isFromBottom then overflowStart.y else 0)
	const after = vector.create(if isFromRight then 0 else overflowEnd.x, if isFromBottom then 0 else overflowEnd.y)
	return clientStart + vector.min(before, vector.zero), vector.max(clientStart + after, clientEnd)
end

return table.freeze({
	roundUp = roundUp,
	scrollbarOnLeft = scrollbarOnLeft,
	scrollEdges = scrollEdges,
	scrollOrigins = scrollOrigins,
	sizeInside = sizeInside,
})
