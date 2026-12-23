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
	-- Limits that pass through the ratio are part of a base size that the content decides, and leave a definite one alone.
	{
		name = "basis_over_max_height",
		viewport = VIEWPORT,
		input = {
			style = { width = 100 },
			children = { { style = { aspectRatio = 2, flexBasis = 50, maxHeight = 10 } } },
		},
	},
	{
		name = "basis_over_max_height_text",
		viewport = VIEWPORT,
		input = {
			style = { width = 100 },
			children = { { style = { aspectRatio = 2, flexBasis = 50, maxHeight = 10 }, text = "HHH HHHH H HHH" } },
		},
	},
	{
		name = "basis_over_max_height_zero",
		viewport = VIEWPORT,
		input = {
			style = { width = 10 },
			children = { { style = { aspectRatio = 2, flexBasis = 10, maxHeight = 0 } } },
		},
	},
	{
		name = "basis_over_max_height_rtl",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", width = 400 },
			children = {
				{
					style = { direction = "rtl", width = 100 },
					children = { { style = { aspectRatio = 2, flexBasis = 50, maxHeight = 10 } } },
				},
			},
		},
	},
	{
		name = "basis_over_max_height_wrap",
		viewport = VIEWPORT,
		input = {
			style = { flexWrap = "wrap", width = 100 },
			children = {
				{ style = { aspectRatio = 2, flexBasis = 70, maxHeight = 10 } },
				{ style = { height = 10, width = 40 } },
			},
		},
	},
	{
		name = "basis_over_max_height_padding_left",
		viewport = VIEWPORT,
		input = {
			style = { width = 100 },
			children = {
				{
					style = {
						aspectRatio = 2,
						boxSizing = "content-box",
						flexBasis = 50,
						maxHeight = 10,
						paddingLeft = 10,
					},
				},
			},
		},
	},
	{
		name = "basis_over_max_height_padding_top",
		viewport = VIEWPORT,
		input = {
			style = { width = 100 },
			children = {
				{
					style = {
						aspectRatio = 2,
						boxSizing = "content-box",
						flexBasis = 50,
						maxHeight = 10,
						paddingTop = 10,
					},
				},
			},
		},
	},
	{
		name = "basis_over_min_height",
		viewport = VIEWPORT,
		input = {
			style = { width = 100 },
			children = { { style = { aspectRatio = 2, flexBasis = 10, minHeight = 10, minWidth = 0 } } },
		},
	},
	{
		name = "basis_over_min_height_automatic_minimum",
		viewport = VIEWPORT,
		input = {
			style = { width = 100 },
			children = { { style = { aspectRatio = 2, flexBasis = 10, minHeight = 10 } } },
		},
	},
	{
		name = "basis_over_padding",
		viewport = VIEWPORT,
		input = {
			style = { width = 50 },
			children = { { style = { aspectRatio = 2, flexBasis = 10, minWidth = 0, paddingTop = 20 } } },
		},
	},
	{
		name = "basis_over_padding_percentage",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", width = 10 },
			children = {
				{
					style = {},
					children = {
						{ style = { aspectRatio = 2, flexBasis = 0, overflow = "hidden", paddingBottom = "50%" } },
					},
				},
			},
		},
	},
	{
		name = "shrink_from_min_height",
		viewport = VIEWPORT,
		input = {
			style = { width = 10 },
			children = { { style = { aspectRatio = 2, minHeight = 10, minWidth = 10 } } },
		},
	},
	{
		name = "shrink_from_min_height_rtl",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", width = 400 },
			children = {
				{
					style = { direction = "rtl", width = 10 },
					children = { { style = { aspectRatio = 2, minHeight = 10, minWidth = 10 } } },
				},
			},
		},
	},
	{
		name = "shrink_from_min_height_two",
		viewport = VIEWPORT,
		input = {
			style = { width = 30 },
			children = { { style = { aspectRatio = 2, minHeight = 10, minWidth = 0 } }, { style = { width = 20 } } },
		},
	},
	{
		name = "shrink_from_min_height_scroller",
		viewport = VIEWPORT,
		input = {
			style = { width = 5 },
			children = {
				{
					style = { aspectRatio = 2, minHeight = 10, overflow = "hidden" },
					children = { { style = { height = 5, width = 5 } } },
				},
			},
		},
	},
	{
		name = "shrink_from_min_height_padding_left",
		viewport = VIEWPORT,
		input = {
			style = { width = 10 },
			children = {
				{
					style = {
						aspectRatio = 2,
						boxSizing = "content-box",
						minHeight = 10,
						minWidth = 10,
						paddingLeft = 5,
					},
				},
			},
		},
	},
	{
		name = "shrink_from_min_height_padding_top",
		viewport = VIEWPORT,
		input = {
			style = { width = 10 },
			children = {
				{
					style = {
						aspectRatio = 2,
						boxSizing = "content-box",
						minHeight = 10,
						minWidth = 10,
						paddingTop = 5,
					},
				},
			},
		},
	},
	{
		name = "shrink_from_max_height",
		viewport = VIEWPORT,
		input = {
			style = { width = 50 },
			children = {
				{ style = { aspectRatio = 2, maxHeight = 20, minWidth = 0 }, text = "H H H H H H H H H H" },
				{ style = { width = 50 } },
			},
		},
	},
	{
		name = "shrink_from_max_height_min_width",
		viewport = VIEWPORT,
		input = {
			style = { width = 100 },
			children = {
				{
					style = { aspectRatio = 2, maxHeight = 30, minWidth = 30 },
					children = { { style = { width = 100 } } },
				},
				{ style = { width = 100 } },
			},
		},
	},
	{
		name = "shrink_from_max_height_below_min_width",
		viewport = VIEWPORT,
		input = {
			style = { width = 100 },
			children = {
				{
					style = { aspectRatio = 2, maxHeight = 10, minWidth = 30 },
					children = { { style = { width = 100 } } },
				},
				{ style = { width = 100 } },
			},
		},
	},
	{
		name = "shrink_from_min_above_max_height",
		viewport = VIEWPORT,
		input = {
			style = { width = 60 },
			children = {
				{
					style = { aspectRatio = 2, maxHeight = 10, minHeight = 20, minWidth = 0 },
					children = { { style = { width = 100 } } },
				},
				{ style = { width = 60 } },
			},
		},
	},
	{
		name = "grow_from_max_height",
		viewport = VIEWPORT,
		input = {
			style = { width = 120 },
			children = { { style = { aspectRatio = 2, flexGrow = 1, maxHeight = 10 }, text = "HH HH" } },
		},
	},
	{
		name = "grow_from_max_height_two",
		viewport = VIEWPORT,
		input = {
			style = { width = 120 },
			children = {
				{ style = { aspectRatio = 2, flexGrow = 1, maxHeight = 10 }, text = "HH HH" },
				{ style = { flexGrow = 1, width = 10 } },
			},
		},
	},
	{
		name = "grow_from_max_height_wrap",
		viewport = VIEWPORT,
		input = {
			style = { flexWrap = "wrap", width = 120 },
			children = { { style = { aspectRatio = 2, flexGrow = 1, maxHeight = 10 }, text = "HH HH" } },
		},
	},
	{
		name = "grow_from_max_height_max_content",
		viewport = VIEWPORT,
		input = {
			style = { width = 60 },
			children = {
				{
					style = { aspectRatio = 2, flexBasis = "max-content", flexGrow = 1, maxHeight = 10 },
					text = "H H H H H",
				},
			},
		},
	},
	{
		name = "grow_from_min_height",
		viewport = VIEWPORT,
		input = {
			style = { width = 200 },
			children = {
				{
					style = { aspectRatio = 2, flexGrow = 1, minHeight = 20, minWidth = 30 },
					children = { { style = { width = 5 } } },
				},
				{ style = { flexGrow = 1 } },
			},
		},
	},
	{
		name = "grow_from_min_height_padding",
		viewport = VIEWPORT,
		input = {
			style = { width = 200 },
			children = {
				{ style = { aspectRatio = 2, flexGrow = 1, minHeight = 10, paddingTop = 20 } },
				{ style = { flexGrow = 1 } },
			},
		},
	},
}

return trees
