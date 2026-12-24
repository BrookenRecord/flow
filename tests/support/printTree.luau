--- Prints a laid-out tree for snapshots: one line for each node, with its `layout`. Sides are in CSS order: top, right,
--- bottom, left. Padding and borders that are all 0 are left out, and fractions end after three decimals. Only nodes with
--- a measure function show their unrounded content size, and `at` with the offset of content that `alignContent` moves.

const Flow = require("../../src")

const function format(value: number): string
	-- Adding zero turns -0 into 0.
	return tostring(math.round(value * 1000) / 1000 + 0)
end

const function sides(name: string, top: number, right: number, bottom: number, left: number): string
	if top == 0 and right == 0 and bottom == 0 and left == 0 then
		return ""
	end
	return `  {name} {format(top)} {format(right)} {format(bottom)} {format(left)}`
end

const function printNode(node: Flow.Node, fork: string, indent: string)
	const layout = node.layout
	const box = `x {format(layout.x)}  y {format(layout.y)}  {format(layout.width)} x {format(layout.height)}`
	const padding = sides("padding", layout.paddingTop, layout.paddingRight, layout.paddingBottom, layout.paddingLeft)
	const border = sides("border", layout.borderTop, layout.borderRight, layout.borderBottom, layout.borderLeft)
	const content = if node._measure
		then `  content {format(layout.unroundedContentWidth)} x {format(layout.unroundedContentHeight)}`
		else ""
	const offset = if layout.contentOffsetY == 0 then "" else `  at {format(layout.contentOffsetY)}`
	print(`{fork}{box}{padding}{border}{content}{offset}`)
	for index, child in node._children do
		const isLast = index == #node._children
		printNode(
			child,
			indent .. (if isLast then "└── " else "├── "),
			indent .. (if isLast then "    " else "│   ")
		)
	end
end

const function printTree(root: Flow.Node)
	printNode(root, "", "")
end

return printTree
