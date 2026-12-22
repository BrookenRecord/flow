--- Sizes or lays out one node through the contract, as if a new layout had started. Takes the parameters of
--- `Contract.Algorithm`.

const Contract = require("../../src/compute/contract")
const Counters = require("../../src/tree/counters")
const Dispatch = require("../../src/compute/dispatch")
const Node = require("../../src/tree/node")

const function compute(
	node: Node.Node,
	request: Contract.Request,
	ignoreSizeStyles: boolean,
	knownWidth: number?,
	knownHeight: number?,
	isKnownHeightDefinite: boolean,
	parentWidth: number?,
	parentHeight: number?,
	availableWidth: number,
	availableHeight: number
): vector
	Counters.layouts += 1
	Counters.running = Counters.layouts
	if node._parent == nil then
		-- As `computeLayout` marks its root, whose full layouts are then stored.
		node._layoutNumber = Counters.layouts
	end
	return Dispatch.compute(
		node,
		request,
		ignoreSizeStyles,
		knownWidth,
		knownHeight,
		isKnownHeightDefinite,
		parentWidth,
		parentHeight,
		availableWidth,
		availableHeight
	)
end

return compute
