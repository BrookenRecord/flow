--- Hands each node to the code that lays it out. Parents size and lay out their children through `compute`, so no
--- algorithm needs to know which kind of child it has, or that earlier results are reused.

const Cache = require("../tree/cache")
const Contract = require("./contract")
const Node = require("../tree/node")
const Style = require("../style/style")
const hidden = require("./hidden")
const leaf = require("./leaf")
const outOfFlow = require("./outOfFlow")

type Algorithm = Contract.Algorithm
type Display = index<Style.Style, "display">
type Node = Node.Node
type Request = Contract.Request

--- The algorithm for nodes with children, by `display`. Algorithms are added here rather than required above, because
--- each one requires this module to reach its children.
const algorithms: { [Display]: Algorithm } = {}

--- Sizes or lays out a node. See `Contract.Algorithm` for the parameters. A full layout of a node with children ends with
--- the out-of-flow pass, which places the boxes that the node is the containing block for.
const function compute(
	node: Node,
	request: Request,
	ignoreSizeStyles: boolean,
	knownWidth: number?,
	knownHeight: number?,
	isKnownHeightDefinite: boolean,
	parentWidth: number?,
	parentHeight: number?,
	availableWidth: number,
	availableHeight: number
): vector
	const display = node._style.display
	if display == "none" then
		if request == "layout" then
			hidden(node)
		end
		return vector.zero
	end

	-- Only percentages in children depend on this. Dropping it elsewhere lets the cache answer more often.
	const hasChildren = #node._children > 0
	const isDefinite = isKnownHeightDefinite or knownHeight == nil or not hasChildren
	const space, parentSize = Cache.toKey(
		request,
		ignoreSizeStyles,
		knownWidth,
		knownHeight,
		isDefinite,
		parentWidth,
		parentHeight,
		availableWidth,
		availableHeight
	)
	if const size = Cache.find(node, request, space, parentSize) then
		return size
	end

	const algorithm = if hasChildren then algorithms[display] else leaf
	if algorithm == nil then
		-- Level 0, because the line to blame is any number of calls away.
		error(`Cannot lay out a node with children: no algorithm for display "{display}"`, 0)
	end
	-- The numbers come from the key. Calls with equal keys are then the same call, even where 64-bit numbers differed.
	const size = algorithm(
		node,
		request,
		ignoreSizeStyles,
		knownWidth and space.x,
		knownHeight and space.y,
		isDefinite,
		parentWidth and parentSize.x,
		parentHeight and parentSize.y,
		space.x,
		space.y
	)
	if request == "layout" then
		if hasChildren then
			-- The pass gets this function rather than requiring this module, which would be a cyclic require.
			outOfFlow.place(node, compute)
		elseif const boxes = node._outOfFlow then
			-- Left from when the node had children.
			table.clear(boxes)
		end
	end
	Cache.store(node, request, space, parentSize, size)
	return size
end

return table.freeze({
	algorithms = algorithms,
	compute = compute,
})
