--- A minimal algorithm that stacks children from top to bottom, for testing nested layout through the contract. It
--- supports margins, padding, borders and fixed sizes, and nothing else. Register it with
--- `Dispatch.algorithms.flex = stack`. Lute loads modules afresh for each test file, so other files do not see it.

const Contract = require("../../src/compute/contract")
const Dispatch = require("../../src/compute/dispatch")
const Length = require("../../src/style/length")
const Node = require("../../src/tree/node")

const function stack(
	node: Node.Node,
	request: Contract.Request,
	ignoreSizeStyles: boolean,
	knownWidth: number?,
	knownHeight: number?,
	parentWidth: number?,
	parentHeight: number?,
	availableWidth: number,
	_availableHeight: number
): vector
	const style = node._style
	const paddingStart = Length.resolvePair(style.paddingLeft, style.paddingTop, parentWidth)
	const paddingEnd = Length.resolvePair(style.paddingRight, style.paddingBottom, parentWidth)
	const borderStart = Length.resolvePair(style.borderLeft, style.borderTop, parentWidth)
	const borderEnd = Length.resolvePair(style.borderRight, style.borderBottom, parentWidth)
	const start = paddingStart + borderStart
	const inset = start + paddingEnd + borderEnd

	local width, height = knownWidth, knownHeight
	if not ignoreSizeStyles then
		width = width or Length.resolve(style.width, parentWidth)
		height = height or Length.resolve(style.height, parentHeight)
	end
	const contentWidth = width and width - inset.x
	const contentHeight = height and height - inset.y
	const available = contentWidth or availableWidth - inset.x

	local widest = contentWidth or 0
	if not contentWidth then
		for _, child in node._children do
			const childStyle = child._style
			const margin = Length.resolvePair(childStyle.marginLeft, childStyle.marginTop, nil)
				+ Length.resolvePair(childStyle.marginRight, childStyle.marginBottom, nil)
			const size = Dispatch.compute(
				child,
				"measureWidth",
				false,
				nil,
				nil,
				nil,
				contentHeight,
				available - margin.x,
				math.huge
			)
			widest = math.max(widest, size.x + margin.x)
		end
	end

	local y = start.y
	for _, child in node._children do
		const childStyle = child._style
		const marginStart = Length.resolvePair(childStyle.marginLeft, childStyle.marginTop, widest)
		const marginEnd = Length.resolvePair(childStyle.marginRight, childStyle.marginBottom, widest)
		const size = Dispatch.compute(
			child,
			if request == "layout" then "layout" else "measureHeight",
			false,
			nil,
			nil,
			widest,
			contentHeight,
			widest - marginStart.x - marginEnd.x,
			math.huge
		)
		if childStyle.display ~= "none" then
			if request == "layout" then
				child._position = vector.create(start.x + marginStart.x, y + marginStart.y)
				child._marginStart = marginStart
				child._marginEnd = marginEnd
			end
			y += marginStart.y + size.y + marginEnd.y
		end
	end

	const size = vector.create(width or widest + inset.x, height or y + paddingEnd.y + borderEnd.y)
	if request == "layout" then
		node._size = size
		node._paddingStart = paddingStart
		node._paddingEnd = paddingEnd
		node._borderStart = borderStart
		node._borderEnd = borderEnd
		node._scrollbarSize = vector.zero
		node._overflowStart = vector.zero
		node._overflowEnd = vector.zero
	end
	return size
end

return stack
