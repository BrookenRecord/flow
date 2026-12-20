--- The same tree without and with rounding. Edges that touch in the first one have to touch in the second.

const Dispatch = require("../../src/compute/dispatch")
const Flow = require("../../src")
const printTree = require("../support/printTree")
const stack = require("../support/stack")
const text = require("../support/text")

const Node = Flow.Node

Dispatch.algorithms.flex = stack

const label = Node.new({ padding = 0.5, border = 1.25 })
label:setMeasure(text("HH HHH", 6.7))

const function thirds(count: number): { Flow.Node }
	const boxes: { Flow.Node } = {}
	for _ = 1, count do
		table.insert(boxes, Node.new({ width = 50.5, height = 100 / 3 }))
	end
	return boxes
end

const root = Node.new({ width = 100.6, marginLeft = -20.5, marginTop = 0.3 }, {
	Node.new({}, thirds(3)),
	Node.new({ padding = 0.4, marginLeft = 10.2 }, thirds(2)),
	Node.new({ display = "none", padding = 0.4 }, thirds(1)),
	label,
})

for _, rounding in { false, true } do
	print(`rounding = {rounding}`)
	Flow.computeLayout(root, { rounding = rounding })
	printTree(root)
end
