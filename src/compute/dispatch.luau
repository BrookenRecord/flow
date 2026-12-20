--- Hands each node to the code that lays it out. Parents size and lay out their children through `compute`, so no
--- algorithm needs to know which kind of child it has.

const Contract = require("./contract")
const Node = require("../tree/node")
const Style = require("../style/style")
const hidden = require("./hidden")
const leaf = require("./leaf")

type Algorithm = Contract.Algorithm
type Display = index<Style.Style, "display">
type Node = Node.Node
type Request = Contract.Request

--- The algorithm for nodes with children, by `display`. Algorithms are added here rather than required above, because
--- each one requires this module to reach its children.
const algorithms: { [Display]: Algorithm } = {}

--- Sizes or lays out a node. See `Contract.Algorithm` for the parameters.
const function compute(
	node: Node,
	request: Request,
	ignoreSizeStyles: boolean,
	knownWidth: number?,
	knownHeight: number?,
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

	const algorithm = if #node._children == 0 then leaf else algorithms[display]
	if algorithm == nil then
		-- Level 0, because the line to blame is any number of calls away.
		error(`Cannot lay out a node with children: no algorithm for display "{display}"`, 0)
	end
	return algorithm(
		node,
		request,
		ignoreSizeStyles,
		knownWidth,
		knownHeight,
		parentWidth,
		parentHeight,
		availableWidth,
		availableHeight
	)
end

return table.freeze({
	algorithms = algorithms,
	compute = compute,
})
