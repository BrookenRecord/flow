--- Layout for `display = "none"`: the node and everything below it take no space.

const Cache = require("../tree/cache")
const Node = require("../tree/node")

--- Zeroes the stored layout of a node and its descendants, whatever their own `display`.
const function hidden(node: Node.Node)
	-- Also because these nodes are marked clean without anyone asking for their size, after changes they may have had.
	Cache.clear(node)
	node._position = vector.zero
	node._size = vector.zero
	node._marginStart = vector.zero
	node._marginEnd = vector.zero
	node._paddingStart = vector.zero
	node._paddingEnd = vector.zero
	node._borderStart = vector.zero
	node._borderEnd = vector.zero
	node._scrollbarSize = vector.zero
	node._overflowStart = vector.zero
	node._overflowEnd = vector.zero
	node._marginAreaStart = vector.zero
	node._marginAreaEnd = vector.zero
	node._baseline = 0
	-- A hidden node places nothing, and leaves nothing for its ancestors to place.
	if const boxes = node._outOfFlow then
		table.clear(boxes)
	end
	for _, child in node._children do
		hidden(child)
	end
end

return hidden
