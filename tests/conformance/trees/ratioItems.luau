--- Trees for Flow's own conformance suite of items with aspect ratios and the containers around them, which
--- `lute run recordChrome` lays out in Chrome. WebKit and Gecko give them the same boxes, except where a comment says
--- otherwise. Text is laid out as a block, and every other node as a flex container.

const harness = require("../harness")

const VIEWPORT = { width = 400, height = 400 }

const trees: { harness.Tree } = {
	-- A row whose height comes from its content gives an item no width through the ratio: that height is not definite.
	{
		name = "row_height_from_content",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column" },
			children = {
				{
					style = {},
					children = { { style = { aspectRatio = 2 } }, { style = { height = 20, width = 10 } } },
				},
			},
		},
	},
	{
		name = "row_height_from_content_before_text",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column" },
			children = {
				{
					style = {},
					children = {
						{ style = { aspectRatio = 2 } },
						{ style = { height = 20, width = 10 } },
						{ style = {}, text = "H" },
					},
				},
			},
		},
	},
	{
		name = "row_height_from_content_text",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column" },
			children = {
				{
					style = {},
					children = {
						{ style = { aspectRatio = 2 }, text = "HH H" },
						{ style = { height = 20, width = 10 } },
					},
				},
			},
		},
	},
	{
		name = "row_height_from_content_wrap",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap" },
			children = {
				{
					style = {},
					children = { { style = { aspectRatio = 2 } }, { style = { height = 20, width = 10 } } },
				},
			},
		},
	},
	{
		name = "row_height_from_content_rtl",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", width = 400 },
			children = {
				{
					style = { alignItems = "flex-start", direction = "rtl", flexDirection = "column" },
					children = {
						{
							style = {},
							children = { { style = { aspectRatio = 2 } }, { style = { height = 20, width = 10 } } },
						},
					},
				},
			},
		},
	},
}

return trees
