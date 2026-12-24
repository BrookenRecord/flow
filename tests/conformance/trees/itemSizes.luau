--- Trees for Flow's own conformance suite of the sizes and lines of flex items, which `lute run recordChrome` lays out in
--- Chrome: columns that wrap, and items that flex by very little.

const harness = require("../harness")

const VIEWPORT = { width = 400, height = 400 }

const trees: { harness.Tree } = {}

const function add(name: string, input: harness.Input)
	table.insert(trees, { name = name, viewport = VIEWPORT, input = input })
end

-- An item whose content decides its width, in a line that is wider or narrower than the container.
for _, width in { 40, 80 } do
	add(`wrapping_column_width_{width}`, {
		style = { flexDirection = "column", flexWrap = "wrap", alignItems = "flex-start", width = 50, height = 100 },
		children = {
			{ style = { width = width, height = 10 } },
			{ style = {}, children = { { style = { flexGrow = 1, height = 10 }, text = "HHHH HHHH" } } },
		},
	})
end

-- The percentage height of the inner column does not add a line to it: its height comes from its content.
add("nested_wrapping_columns", {
	style = { width = 200, alignItems = "flex-start" },
	children = {
		{
			style = { flexDirection = "column", flexWrap = "wrap" },
			children = {
				{
					style = { flexDirection = "column", flexWrap = "wrap", flexBasis = 60, minHeight = 120 },
					children = {
						{ style = { width = 50, height = 40 } },
						{ style = { minHeight = 120 }, text = "H" },
					},
				},
			},
		},
	},
})

-- The items fit together, though the first two alone are taller than the column. That matters where the height is
-- definite, and not where it comes from the content.
for _, height in { "auto", 20 } do
	add(`negative_margin_height_{height}`, {
		style = { width = 200, alignItems = "flex-start" },
		children = {
			{
				style = { flexDirection = "column", flexWrap = "wrap", height = height },
				children = {
					{ style = { width = 10, height = 20 } },
					{ style = { width = 15, height = 10 } },
					{ style = { width = 5, height = 0, marginTop = -10 } },
				},
			},
		},
	})
end

-- The padding of the second item is as large as the size that it shrinks to, up to the precision of its sizes.
add("minimum_at_flexed_size", {
	style = { columnGap = 5, paddingRight = 1, width = 10 },
	children = {
		{ style = { flexShrink = 0.25, width = "50%" } },
		{ style = { paddingRight = "10%", width = "10%" } },
	},
})

return trees
