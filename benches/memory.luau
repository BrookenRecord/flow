--- Prints the memory that nodes take. `lute run bench` runs this. Each line has a name and a number of bytes, separated
--- by a tab.
---
--- Lute cannot collect garbage on request, so a result is how much the heap grows while many nodes are made that all stay
--- in use. That is exact only for work that leaves nothing behind to collect.

const Flow = require("../src")
const Trees = require("./trees")

type Node = Flow.Node

const COUNT = 20000

--- Many, because the size of the heap is only known in whole kilobytes.
const RELAYOUTS = 100

const STYLES: { { read name: string, read style: Flow.StyleInput } } = {
	{ name = "node with a style", style = { padding = 2 } },
	{ name = "node with container properties", style = { padding = 2, gap = 4 } },
	{ name = "node with item properties", style = { padding = 2, flexGrow = 1 } },
	{ name = "node with container and item properties", style = { padding = 2, gap = 4, flexGrow = 1 } },
}

--- Every node made here, so that none is collected.
const kept: { Node } = table.create<<Node>>(COUNT * (#STYLES + 1) + 1)

--- Prints how many bytes `work` adds to the heap for each of `count` nodes.
const function report(name: string, count: number, work: () -> ())
	const before = gcinfo()
	work()
	print(`{name}\t{(gcinfo() - before) * 1024 / count}`)
end

--- Makes a root with `COUNT` children that have a measure function.
const function build(): Node
	const children: { Node } = table.create<<Node>>(COUNT)
	for index = 1, COUNT do
		const child = Flow.Node.new()
		child:setMeasure(function()
			return 10, 10
		end)
		children[index] = child
	end
	const root = Flow.Node.new(nil, children)
	table.insert(kept, root)
	return root
end

report("node without a style", COUNT, function()
	for _ = 1, COUNT do
		table.insert(kept, Flow.Node.new())
	end
end)
for _, case in STYLES do
	report(case.name, COUNT, function()
		for _ = 1, COUNT do
			table.insert(kept, Flow.Node.new(case.style))
		end
	end)
end
const root = build()
report("added to each child by the first layout", COUNT, function()
	Flow.computeLayout(root, { width = 100 })
end)
report("added to each child by 20 more window sizes", COUNT, function()
	for width = 101, 120 do
		Flow.computeLayout(root, { width = width })
	end
end)

--- Prints how many bytes a relayout of a tree allocates for each node, after `change` has run.
const function reportRelayout(name: string, tree: Trees.Tree, change: () -> ())
	Flow.computeLayout(tree.root)
	local allocated = 0
	for _ = 1, RELAYOUTS do
		change()
		const before = gcinfo()
		Flow.computeLayout(tree.root)
		-- Added up one by one, so that a collection in between cannot hide anything.
		allocated += math.max(gcinfo() - before, 0)
	end
	print(`{name}\t{allocated * 1024 / RELAYOUTS / (#tree.leaves + tree.containers)}`)
end

for _, shape in Trees.shapes do
	const tree = shape.build("text")
	reportRelayout(`{shape.name}: allocated by a clean relayout`, tree, function() end)
	reportRelayout(`{shape.name}: allocated after one leaf changed`, tree, tree.change)
end
