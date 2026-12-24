--- Rounding to whole pixels. Rounds the edges of boxes rather than their sizes, so that boxes that touch leave no gap.
--- Half a pixel rounds up, and so does an edge that is just below it.

const Content = require("./content")
const Node = require("../tree/node")

--- Two ways to work out the same edge, such as the bottom of one box and the top of the next, differ by a tiny 32-bit
--- error. Around half a pixel, that error would send them to different pixels. Every edge is therefore rounded to the
--- nearest 1/64 of a pixel first, Chrome's unit. Adding half of that unit along with the half pixel has the same effect.
const ROUNDING_OFFSET = vector.create(0.5 + 1 / 128, 0.5 + 1 / 128)

--- Rounds to the nearest whole pixel, and halves up, also for negative numbers: -1.5 becomes -1. Moving a box by whole
--- pixels therefore never changes its size. The result is never -0.
---
--- The offset is added to the fraction alone. From 8,388,608 pixels, 32-bit numbers have no fractions, and adding it to
--- the whole edge would move some edges by a pixel.
const function roundEdges(edges: vector): vector
	const whole = vector.floor(edges)
	return whole + vector.floor(edges - whole + ROUNDING_OFFSET)
end

--- Writes a node's rounded layout to the table that hosts read, and leaves the unrounded one as it is.
---
--- Each edge is rounded where it is on the page, and a size is the distance between two rounded edges. Boxes that touch
--- therefore still touch afterwards, whatever their parents.
---
--- `parentFraction` is what rounding took off the position of the parent's top left corner on the page, and the result is
--- the same for this node. Whole pixels do not affect rounding, so this says as much as the whole position. It stays
--- small, and so precise in 32 bits, however deep the node is and however far from the origin.
const function round(node: Node.Node, parentFraction: vector): vector
	const layout = node._layout
	-- Measured from the parent's rounded corner, so the rounded start is the position to publish.
	const exactStart = parentFraction + node._position
	const exactEnd = exactStart + node._size
	const roundedStart, roundedEnd = roundEdges(exactStart), roundEdges(exactEnd)
	const size = roundedEnd - roundedStart
	layout.x, layout.y = roundedStart.x, roundedStart.y
	layout.width, layout.height = size.x, size.y

	const paddingStart = roundEdges(exactStart + node._paddingStart) - roundedStart
	const paddingEnd = roundedEnd - roundEdges(exactEnd - node._paddingEnd)
	layout.paddingLeft, layout.paddingTop = paddingStart.x, paddingStart.y
	layout.paddingRight, layout.paddingBottom = paddingEnd.x, paddingEnd.y

	const borderStart = roundEdges(exactStart + node._borderStart) - roundedStart
	const borderEnd = roundedEnd - roundEdges(exactEnd - node._borderEnd)
	layout.borderLeft, layout.borderTop = borderStart.x, borderStart.y
	layout.borderRight, layout.borderBottom = borderEnd.x, borderEnd.y

	-- By its edges too, so that the area ends where the rounded box of the content does. Chrome 156, WebKit and Gecko all
	-- round the size, which can leave a pixel of the last box out of reach, or let scrolling go a pixel past it.
	const scrollStart, scrollEnd = Content.scrollEdges(node, exactStart, exactEnd)
	const scrollSize = roundEdges(scrollEnd) - roundEdges(scrollStart)
	layout.scrollWidth, layout.scrollHeight = scrollSize.x, scrollSize.y

	-- From the edge of the content box to that of the content, so that content that stays keeps an offset of 0.
	local offset = node._paddingStart.z
	if offset ~= 0 then
		const boxStart = exactStart + node._borderStart + node._paddingStart
		offset = (roundEdges(boxStart + vector.create(0, offset)) - roundEdges(boxStart)).y
	end
	if layout.contentOffsetY ~= offset then
		-- Only then, because the first write enlarges the table: see `LAYOUT_DEFAULTS` in `node.luau`.
		layout.contentOffsetY = offset
	end

	return exactStart - roundedStart
end

return round
