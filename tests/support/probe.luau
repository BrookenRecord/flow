--- An algorithm that asks its children for sizes in every way the contract allows, so that a wrong cached answer changes
--- the result. It stacks them from top to bottom, but its layout means nothing otherwise. Being so thorough, it takes
--- time exponential in the depth of the tree when nothing is cached.

const Contract = require("../../src/compute/contract")
const Dispatch = require("../../src/compute/dispatch")
const Length = require("../../src/style/length")
const Node = require("../../src/tree/node")

const function probe(
	node: Node.Node,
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
	const start = Length.resolvePair(style.paddingLeft, style.paddingTop, parentWidth)
	const finish = Length.resolvePair(style.paddingRight, style.paddingBottom, parentWidth)
	local width, height = knownWidth, knownHeight
	if not ignoreSizeStyles then
		width = width or Length.resolve(style.width, parentWidth)
		height = height or Length.resolve(style.height, parentHeight)
	end
	const inWidth = width and math.max(width - start.x - finish.x, 0)
	const inHeight = height and math.max(height - start.y - finish.y, 0)
	const roomX = inWidth or availableWidth
	const roomY = inHeight or availableHeight

	local widest, y = 0, start.y
	for index, child in node._children do
		const variant = index % 4
		const narrow =
			Dispatch.compute(child, "measureWidth", variant == 0, nil, nil, true, inWidth, inHeight, -math.huge, roomY)
		const wide = Dispatch.compute(child, "measureWidth", false, nil, nil, true, inWidth, nil, roomX, roomY)
		const tall =
			Dispatch.compute(child, "measureHeight", false, narrow.x, nil, true, inWidth, inHeight, roomX, math.huge)
		const both = Dispatch.compute(
			child,
			"measureBoth",
			variant == 1,
			nil,
			tall.y,
			variant ~= 2,
			nil,
			inHeight,
			roomX,
			-math.huge
		)
		widest = math.max(widest, narrow.x, wide.x, both.x)
		if request == "layout" then
			Dispatch.compute(
				child,
				"layout",
				variant == 3,
				if variant > 1 then widest else nil,
				if variant > 2 then tall.y else nil,
				index % 3 == 0,
				inWidth,
				if variant == 0 then nil else inHeight,
				roomX,
				roomY
			)
			if child._style.display ~= "none" then
				child._position = vector.create(start.x + both.x, y)
				child._marginStart = vector.create(wide.x, tall.y)
				child._marginEnd = vector.create(both.y, narrow.x)
			end
		end
		y += tall.y + both.y
	end

	const usedWidth, usedHeight = width or widest + start.x + finish.x, height or y + finish.y
	if request == "measureWidth" then
		-- The contract allows anything here on the side that was not asked for.
		return vector.create(usedWidth, usedWidth + 1000)
	elseif request == "measureHeight" then
		return vector.create(usedHeight + 1000, usedHeight)
	end
	const size = vector.create(usedWidth, usedHeight)
	if request == "layout" then
		node._size = size
		node._paddingStart = start
		node._paddingEnd = finish
		node._borderStart = vector.zero
		node._borderEnd = vector.zero
		node._scrollbarSize = vector.zero
		node._overflowStart = vector.zero
		node._overflowEnd = size
	end
	return size
end

return probe
