--- Trees for Flow's own conformance suite of roots, which `lute run recordChrome` lays out in Chrome. Text is laid out as a
--- block, and every other node as a flex container.

const harness = require("../harness")

const trees: { harness.Tree } = {}

-- A root without a width is as wide as its content, and percentages and `stretch` in its items resolve against that
-- width once it is known. The same trees one level down, in a parent with a definite width, show that the root does not
-- differ from a node with a parent.
const WIDE: harness.Input = { style = { width = 100, height = 10 } }
type Style = { read [string]: unknown }
const shapes: { { read name: string, read style: Style, read item: harness.Input } } = {
	{ name = "column_width", style = { flexDirection = "column" }, item = { style = { width = "50%", height = 10 } } },
	{ name = "row_width", style = {}, item = { style = { width = "50%", height = 10 } } },
	{
		name = "column_min_width",
		style = { flexDirection = "column", alignItems = "flex-start" },
		item = { style = { minWidth = "50%", height = 10 } },
	},
	{
		name = "column_max_width",
		style = { flexDirection = "column", alignItems = "flex-start" },
		item = { style = { width = 80, maxWidth = "50%", height = 10 } },
	},
	{
		name = "column_margin",
		style = { flexDirection = "column" },
		item = { style = { marginLeft = "10%", height = 10 } },
	},
	{
		name = "column_padding",
		style = { flexDirection = "column" },
		item = { style = { paddingLeft = "10%", height = 10 } },
	},
	{ name = "row_basis", style = {}, item = { style = { flexBasis = "50%", height = 10 } } },
	{
		name = "column_stretch",
		style = { flexDirection = "column", alignItems = "flex-start" },
		item = { style = { width = "stretch", height = 10 } },
	},
	{ name = "row_stretch", style = {}, item = { style = { width = "stretch", height = 10 } } },
	{
		name = "column_text_width",
		style = { flexDirection = "column", alignItems = "flex-start" },
		item = { style = { width = "50%" }, text = "HHHH HHHH" },
	},
}
for _, shape in shapes do
	const root: harness.Input = {
		style = shape.style,
		children = { WIDE, shape.item },
	}
	table.insert(trees, { name = `{shape.name}_root`, viewport = { width = 400, height = 400 }, input = root })
	table.insert(trees, {
		name = `{shape.name}_nested`,
		viewport = { width = 400, height = 400 },
		input = { style = { width = 400, alignItems = "flex-start" }, children = { root } },
	})
end

-- A percentage in an item of an item: it resolves against the width of the item, which resolves against the root.
table.insert(trees, {
	name = "column_nested_percentage_root",
	viewport = { width = 400, height = 400 },
	input = {
		style = { flexDirection = "column", alignItems = "flex-start" },
		children = {
			WIDE,
			{ style = { width = "50%", height = 10 }, children = { { style = { width = "50%", height = 10 } } } },
		},
	},
})

return trees
