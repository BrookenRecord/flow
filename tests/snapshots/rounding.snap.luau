--- The same tree without and with rounding. Edges that touch in the first one have to touch in the second.

const Flow = require("../../src")
const printTree = require("../support/printTree")
const text = require("../support/text")

const Node = Flow.Node

const label = Node.new({ padding = 0.5, border = 1.25 })
label:setMeasure(text("HH HHH", 6.7))
-- Its text sits at the bottom of the box.
const lowered = Node.new({ height = 24.6, paddingBottom = 0.7, alignContent = "end" })
lowered:setMeasure(text("HH"))

const function thirds(count: number): { Flow.Node }
	const boxes: { Flow.Node } = {}
	for _ = 1, count do
		table.insert(boxes, Node.new({ width = 50.5, height = 100 / 3 }))
	end
	return boxes
end

-- Children keep their own widths, which put their edges at more fractions than stretching would.
const root = Node.new(
	{ flexDirection = "column", alignItems = "flex-start", width = 100.6, marginLeft = -20.5, marginTop = 0.3 },
	{
		Node.new({ flexDirection = "column" }, thirds(3)),
		Node.new({ flexDirection = "column", padding = 0.4, marginLeft = 10.2 }, thirds(2)),
		Node.new({ flexDirection = "column", display = "none", padding = 0.4 }, thirds(1)),
		label,
		lowered,
	}
)

for _, rounding in { false, true } do
	print(`rounding = {rounding}`)
	Flow.computeLayout(root, { rounding = rounding })
	printTree(root)
end
