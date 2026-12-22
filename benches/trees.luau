--- The trees that the benchmarks lay out, each of about 1,000 nodes.

const Contract = require("../src/compute/contract")
const Dispatch = require("../src/compute/dispatch")
const Flow = require("../src")
const flexbox = require("../src/compute/flexbox").compute
const text = require("../tests/support/text")

type Node = Flow.Node

--- Both follow the width of the window, in two ways. Boxes and their containers are percentages of it, so
--- their parents know their widths. Text and its containers fit their content, so their parents measure them first.
--- Containers are flexbox columns.
export type Content = "boxes" | "text"
export type Tree = {
	read root: Node,
	read containers: number,
	read leaves: { Node },
	--- Changes the content or the style of the last leaf, so that its height and that of the root change too.
	read change: () -> (),
}

--- What layouts have done since the last call of `reset`. Shows whether a benchmark did the work it claims.
const work = {
	--- Containers sized or laid out, rather than taken from the cache.
	containers = 0,
	--- Calls of measure functions.
	measured = 0,
}

const function reset()
	work.containers = 0
	work.measured = 0
end

const function countingFlexbox(
	node: Node,
	request: Contract.Request,
	ignoreSizeStyles: boolean,
	knownWidth: number?,
	knownHeight: number?,
	isKnownHeightDefinite: boolean,
	parentWidth: number?,
	parentHeight: number?,
	width: number,
	height: number
): vector
	work.containers += 1
	return flexbox(
		node,
		request,
		ignoreSizeStyles,
		knownWidth,
		knownHeight,
		isKnownHeightDefinite,
		parentWidth,
		parentHeight,
		width,
		height
	)
end

Dispatch.algorithms.flex = countingFlexbox

const CONTAINER_STYLES: { [Content]: Flow.StyleInput } = {
	boxes = { flexDirection = "column", paddingTop = 1, paddingLeft = 0.5, width = "100%" },
	text = { flexDirection = "column", paddingTop = 1, paddingLeft = 0.5 },
}
const LEAF_STYLES: { [Content]: Flow.StyleInput } = {
	boxes = { padding = 2, width = "50%", height = 20 },
	text = { padding = 2 },
}
const CHANGED_BOX: Flow.StyleInput = { padding = 2, width = "50%", height = 30 }

-- Between 120 and 180 pixels wide on one line, with words of up to 40. They wrap at all the widths that are used.
const SHORT = text("HH HHH H HHHH HH")
const LONG = text("HH HHH H HHHH HH HHHH HH")

const function build(shape: (addLeaf: () -> Node, addContainer: ({ Node }) -> Node) -> Node, content: Content): Tree
	const leaves: { Node } = {}
	local containers = 0
	local isChanged = false

	const root = shape(function()
		const leaf = Flow.Node.new(LEAF_STYLES[content])
		const index = #leaves + 1
		leaves[index] = leaf
		if content == "text" then
			leaf:setMeasure(function(...)
				work.measured += 1
				const measure = if isChanged and index == #leaves then LONG else SHORT
				return measure(...)
			end)
		end
		return leaf
	end, function(children)
		containers += 1
		return Flow.Node.new(CONTAINER_STYLES[content], children)
	end)

	const function change()
		isChanged = not isChanged
		if content == "text" then
			leaves[#leaves]:markDirty()
		else
			leaves[#leaves]:setStyle(if isChanged then CHANGED_BOX else LEAF_STYLES.boxes)
		end
	end
	return { root = root, containers = containers, leaves = leaves, change = change }
end

--- Three levels of containers with ten children each.
const function nested(content: Content): Tree
	return build(function(addLeaf, addContainer)
		const function level(depth: number): Node
			const children: { Node } = {}
			for index = 1, 10 do
				children[index] = if depth == 1 then addLeaf() else level(depth - 1)
			end
			return addContainer(children)
		end
		return level(3)
	end, content)
end

--- A hundred containers inside each other, each with nine leaves as well. The changed leaf is in the innermost one.
const function deep(content: Content): Tree
	return build(function(addLeaf, addContainer)
		const function level(depth: number): Node
			const children: { Node } = {}
			for index = 1, 9 do
				children[index] = addLeaf()
			end
			if depth > 1 then
				table.insert(children, level(depth - 1))
			end
			return addContainer(children)
		end
		return level(100)
	end, content)
end

--- One container with a thousand leaves.
const function flat(content: Content): Tree
	return build(function(addLeaf, addContainer)
		const children: { Node } = {}
		for index = 1, 1000 do
			children[index] = addLeaf()
		end
		return addContainer(children)
	end, content)
end

return table.freeze({
	shapes = {
		{ name = "nested", build = nested },
		{ name = "deep", build = deep },
		{ name = "flat", build = flat },
	},
	work = work,
	reset = reset,
})
