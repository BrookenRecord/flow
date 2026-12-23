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

-- Roots whose layout depends on their own width in other ways, below their items too. Each differs when the root is laid
-- out in the space for it rather than at the width that its content gives.
const WINDOW = { width = 400, height = 400 }
const lateWidths: { harness.Tree } = {
	{
		name = "ratio_item_beside_text",
		viewport = WINDOW,
		input = {
			style = { flexDirection = "column" },
			children = { { style = {}, text = "HHHH" }, { style = { aspectRatio = 2 } } },
		},
	},
	{
		name = "percentage_width_in_nested_row",
		viewport = WINDOW,
		input = {
			style = { flexDirection = "column" },
			children = {
				{ style = {}, children = { { style = { width = "50%" }, text = "HH HH" } } },
				{ style = { width = 80, height = 10 } },
			},
		},
	},
	{
		name = "percentage_margin_in_nested_row",
		viewport = WINDOW,
		input = {
			style = { flexDirection = "column" },
			children = {
				{ style = {}, children = { { style = { marginTop = "50%", height = 10 } } } },
				{ style = { width = 40, height = 10 } },
			},
		},
	},
	{
		name = "percentage_gap_between_wrapped_columns",
		viewport = WINDOW,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap", columnGap = "50%", minWidth = 100, height = 10 },
			children = { { style = { width = 40, height = 10 } }, { style = { width = 40, height = 10 } } },
		},
	},
	{
		name = "fit_content_basis",
		viewport = WINDOW,
		input = {
			style = {},
			children = {
				{ style = { flexBasis = "fit-content", width = 40 }, text = "HHHH H" },
				{ style = { width = 5, height = 10 } },
			},
		},
	},
	{
		name = "fit_content_basis_beyond_max_width",
		viewport = WINDOW,
		input = {
			style = { maxWidth = 10 },
			children = { { style = { flexBasis = "fit-content", flexShrink = 0 }, text = "HHHH HH" } },
		},
	},
	{
		name = "padded_text_beyond_max_width",
		viewport = WINDOW,
		input = {
			style = { flexDirection = "column", maxWidth = 30 },
			children = { { style = { paddingLeft = 5 }, text = "HHH H HH" } },
		},
	},
	-- The first word widens the root to 60, which then has room for both of the others on one line.
	{
		name = "text_beside_longer_word",
		viewport = { width = 50, height = 400 },
		input = { style = {}, text = "HHHHHH HH HHHH" },
	},
}
table.move(lateWidths, 1, #lateWidths, #trees + 1, trees)

-- A wrapping row that is as wide as its items has them on one line, also where the padding leaves less precision for its
-- width.
const items: { harness.Input } = {}
for _, width in
	{
		7.901524688810587,
		12.843972298946579,
		2.879749898739856,
		19.010793836923728,
		18.059009180402494,
		2.3440128690509807,
	}
do
	table.insert(items, { style = { width = width, height = 10, flexShrink = 0 } })
end
const row: harness.Input = { style = { flexWrap = "wrap", paddingLeft = 5.728883222755211 }, children = items }
table.insert(trees, { name = "fractions_that_fit_root", viewport = WINDOW, input = row })
table.insert(trees, {
	name = "fractions_that_fit_nested",
	viewport = WINDOW,
	input = { style = { alignItems = "flex-start" }, children = { row } },
})

return trees
