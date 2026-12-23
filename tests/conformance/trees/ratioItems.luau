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
	-- An item that is a scroll container or has a minimum width gets no automatic minimum, so its content does not widen a row.
	{
		name = "row_scroller",
		viewport = VIEWPORT,
		input = {
			style = {},
			children = { { style = { aspectRatio = 2, height = 10, overflow = "hidden" }, text = "HHH H" } },
		},
	},
	{
		name = "row_scroller_stretched",
		viewport = VIEWPORT,
		input = {
			style = { height = 10 },
			children = { { style = { aspectRatio = 0.5, overflow = "hidden" }, text = "H" } },
		},
	},
	{
		name = "row_min_width",
		viewport = VIEWPORT,
		input = {
			style = {},
			children = { { style = { aspectRatio = 2, height = 10, minWidth = 10 }, text = "HHH H" } },
		},
	},
	{
		name = "row_min_width_zero",
		viewport = VIEWPORT,
		input = {
			style = {},
			children = { { style = { aspectRatio = 2, height = 10, minWidth = 0 }, text = "HHH H" } },
		},
	},
	{
		name = "row_min_width_percentage",
		viewport = VIEWPORT,
		input = {
			style = {},
			children = { { style = { aspectRatio = 2, height = 10, minWidth = "10%" }, text = "HHH H" } },
		},
	},
	{
		name = "row_min_width_child",
		viewport = VIEWPORT,
		input = {
			style = {},
			children = {
				{ style = { aspectRatio = 2, height = 10, minWidth = 10 }, children = { { style = { width = 60 } } } },
			},
		},
	},
	{
		name = "row_min_width_nested",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start" },
			children = {
				{
					style = {},
					children = { { style = { aspectRatio = 2, height = 10, minWidth = 10 }, text = "HHH H" } },
				},
			},
		},
	},
	{
		name = "row_min_width_rtl",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", width = 400 },
			children = {
				{
					style = { direction = "rtl" },
					children = { { style = { aspectRatio = 2, height = 10, minWidth = 10 }, text = "HHH H" } },
				},
			},
		},
	},
	{
		name = "row_min_width_min_content",
		viewport = VIEWPORT,
		input = {
			style = { width = "min-content" },
			children = { { style = { aspectRatio = 2, height = 10, minWidth = 10 }, text = "HHH H" } },
		},
	},
	{
		name = "row_min_width_min_content_wrap",
		viewport = VIEWPORT,
		input = {
			style = { flexWrap = "wrap", width = "min-content" },
			children = { { style = { aspectRatio = 2, height = 10, minWidth = 10 }, text = "HHH H" } },
		},
	},
	{
		name = "row_min_width_max_content_wrap",
		viewport = VIEWPORT,
		input = {
			style = { flexWrap = "wrap", width = "max-content" },
			children = { { style = { aspectRatio = 2, height = 10, minWidth = 10 }, text = "HHH H" } },
		},
	},
	{
		name = "row_scroller_padding_left",
		viewport = VIEWPORT,
		input = {
			style = {},
			children = {
				{
					style = {
						aspectRatio = 2,
						boxSizing = "content-box",
						height = 10,
						overflow = "hidden",
						paddingLeft = 5,
					},
					text = "HHH H",
				},
			},
		},
	},
	-- WebKit makes this item narrower.
	{
		name = "row_scroller_padding_top",
		viewport = VIEWPORT,
		input = {
			style = {},
			children = {
				{
					style = {
						aspectRatio = 2,
						boxSizing = "content-box",
						height = 10,
						overflow = "hidden",
						paddingTop = 5,
					},
					text = "HHH H",
				},
			},
		},
	},
}

return trees
