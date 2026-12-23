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
	-- The items of a column flex from their widths without the heights in their styles.
	{
		name = "column_shrink",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column", height = 10 },
			children = { { style = { aspectRatio = 2, height = 40 }, text = "HH" } },
		},
	},
	{
		name = "column_shrink_rtl",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", width = 400 },
			children = {
				{
					style = { alignItems = "flex-start", direction = "rtl", flexDirection = "column", height = 10 },
					children = { { style = { aspectRatio = 2, height = 40 }, text = "HH" } },
				},
			},
		},
	},
	{
		name = "column_shrink_child",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column", height = 10 },
			children = {
				{ style = { aspectRatio = 2, height = 40 }, children = { { style = { height = 30, width = 10 } } } },
			},
		},
	},
	{
		name = "column_shrink_nested",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column", height = 10 },
			children = {
				{
					style = { aspectRatio = 2, flexDirection = "column", height = 40 },
					children = { { style = { aspectRatio = 1, height = 30 } } },
				},
			},
		},
	},
	{
		name = "column_shrink_percentage",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column", height = 5 },
			children = {
				{
					style = { aspectRatio = 0.5, height = 40 },
					children = { { style = { height = "50%", width = 5 } }, { style = { height = 30, width = 5 } } },
				},
			},
		},
	},
	{
		name = "column_shrink_min_height",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column", height = 5 },
			children = { { style = { aspectRatio = 2, height = 40, minHeight = 0 }, text = "HH HH HH" } },
		},
	},
	{
		name = "column_shrink_min_width",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column", height = 5 },
			children = { { style = { aspectRatio = 0.5, height = 40, minWidth = 30 }, text = "HH HH HH" } },
		},
	},
	{
		name = "column_shrink_max_height",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column", height = 5 },
			children = { { style = { aspectRatio = 2, height = 40, maxHeight = 20 }, text = "HH HH HH" } },
		},
	},
	{
		name = "column_shrink_padding_top",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column", height = 10 },
			children = {
				{ style = { aspectRatio = 2, boxSizing = "content-box", height = 40, paddingTop = 10 }, text = "HH" },
			},
		},
	},
	{
		name = "column_shrink_padding_left",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column", height = 10 },
			children = {
				{ style = { aspectRatio = 2, boxSizing = "content-box", height = 40, paddingLeft = 10 }, text = "HH" },
			},
		},
	},
	-- WebKit makes this item wider.
	{
		name = "column_shrink_child_percentage",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", height = 10, width = 10 },
			children = {
				{
					style = { height = 50, marginRight = "auto" },
					children = { { style = { aspectRatio = 2, flexBasis = "stretch", height = "100%" } } },
				},
			},
		},
	},
	{
		name = "column_basis",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column" },
			children = { { style = { aspectRatio = 2, flexBasis = 0, height = 40 } } },
		},
	},
	{
		name = "column_basis_text",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column", height = 10 },
			children = { { style = { aspectRatio = 2, flexBasis = 0, height = 40 }, text = "HH" } },
		},
	},
	{
		name = "column_basis_content",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column" },
			children = { { style = { aspectRatio = 2, flexBasis = "content", height = 40 } } },
		},
	},
	{
		name = "column_basis_content_min_width",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column" },
			children = { { style = { aspectRatio = 2, flexBasis = "content", height = 40, minWidth = 30 } } },
		},
	},
	-- A column without a width takes the width that the ratio gives an item from its height, not that of its content.
	{
		name = "column_width",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = { { style = { aspectRatio = 0.5, height = 120 }, text = "HHHH HHH" } },
		},
	},
	{
		name = "column_width_min_content",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = { { style = { aspectRatio = 2, height = 10 }, text = "HH H H" } },
		},
	},
	{
		name = "column_width_min_width",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = { { style = { aspectRatio = 2, height = 10, minWidth = 10 }, text = "HHH HHHH HHH HHH" } },
		},
	},
	{
		name = "column_width_min_width_zero",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = { { style = { aspectRatio = 1, height = 10, minWidth = 0 }, text = "HHHHH" } },
		},
	},
	{
		name = "column_width_min_width_child",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = {
				{ style = { aspectRatio = 1, height = 10, minWidth = 10 }, children = { { style = { width = 50 } } } },
			},
		},
	},
	{
		name = "column_width_scroller",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = { { style = { aspectRatio = 2, height = 10, overflow = "hidden" }, text = "HHH HHHH HHH HHH" } },
		},
	},
	{
		name = "column_width_min_height",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = { { style = { aspectRatio = 2, height = 10, minHeight = 20 }, text = "H H H H H" } },
		},
	},
	{
		name = "column_width_rtl",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", width = 400 },
			children = {
				{
					style = { alignItems = "flex-start", direction = "rtl", flexDirection = "column" },
					children = { { style = { aspectRatio = 2, height = 10 }, text = "HH H" } },
				},
			},
		},
	},
	{
		name = "column_width_nested",
		viewport = VIEWPORT,
		input = {
			style = {},
			children = {
				{
					style = { flexDirection = "column" },
					children = {
						{
							style = { aspectRatio = 2, flexDirection = "column", height = 10 },
							children = { { style = { aspectRatio = 2, height = 10 }, text = "HH H" } },
						},
					},
				},
			},
		},
	},
	{
		name = "column_width_padding_left",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = {
				{
					style = { aspectRatio = 2, boxSizing = "content-box", height = 10, minWidth = 0, paddingLeft = 10 },
					text = "HHH H",
				},
			},
		},
	},
	{
		name = "column_width_padding_top",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = {
				{
					style = { aspectRatio = 2, boxSizing = "content-box", height = 10, minWidth = 0, paddingTop = 10 },
					text = "HHH H",
				},
			},
		},
	},
	{
		name = "column_width_definite_height",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = { { style = { height = 40 }, children = { { style = { aspectRatio = 3, height = "50%" } } } } },
		},
	},
	{
		name = "column_width_definite_height_nested",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = {
				{
					style = { flexDirection = "column" },
					children = {
						{
							style = { flexDirection = "column", height = 40 },
							children = { { style = { aspectRatio = 2, height = "50%" } } },
						},
					},
				},
			},
		},
	},
	-- A column that wraps gets its width from its items before they flex, even where the ratio then makes them wider.
	{
		name = "wrap_text",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap" },
			children = { { style = { aspectRatio = 2 }, text = "H" } },
		},
	},
	{
		name = "wrap_padding_left",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap" },
			children = { { style = { aspectRatio = 2, boxSizing = "content-box", paddingLeft = 5 }, text = "H" } },
		},
	},
	{
		name = "wrap_padding_top",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap" },
			children = { { style = { aspectRatio = 2, boxSizing = "content-box", paddingTop = 5 }, text = "H" } },
		},
	},
	{
		name = "wrap_basis",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap" },
			children = { { style = { aspectRatio = 2, flexBasis = 10 } } },
		},
	},
	{
		name = "wrap_basis_height",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap" },
			children = { { style = { aspectRatio = 2, flexBasis = 0, height = 10 } } },
		},
	},
	{
		name = "wrap_grow",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap", height = 40 },
			children = { { style = { aspectRatio = 2, flexGrow = 1 } }, { style = { height = 10, width = 10 } } },
		},
	},
	{
		name = "wrap_grow_rtl",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", width = 400 },
			children = {
				{
					style = { direction = "rtl", flexDirection = "column", flexWrap = "wrap", height = 40 },
					children = {
						{ style = { aspectRatio = 2, flexGrow = 1 } },
						{ style = { height = 30, width = 10 } },
					},
				},
			},
		},
	},
	{
		name = "wrap_grow_child",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start" },
			children = {
				{
					style = { flexDirection = "column", flexWrap = "wrap", height = 20 },
					children = { { style = { aspectRatio = 2, flexGrow = 1, minHeight = 0 }, text = "H" } },
				},
			},
		},
	},
	{
		name = "wrap_shrink",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", width = 300 },
			children = {
				{
					style = { flexDirection = "column", flexWrap = "wrap", height = 10 },
					children = { { style = { aspectRatio = 2, height = 60, minHeight = 10 } } },
				},
			},
		},
	},
	{
		name = "wrap_absolute",
		viewport = VIEWPORT,
		input = {
			style = { position = "relative" },
			children = {
				{
					style = { flexDirection = "column", flexWrap = "wrap", position = "absolute" },
					children = { { style = { aspectRatio = 2 }, text = "H" } },
				},
			},
		},
	},
	{
		name = "wrap_nested",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap", height = 20 },
			children = {
				{
					style = { flexDirection = "column", flexWrap = "wrap", minHeight = 0 },
					children = { { style = { height = 30, width = 10 } }, { style = { height = 30, width = 10 } } },
				},
			},
		},
	},
	{
		name = "wrap_nested_basis",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap" },
			children = {
				{
					style = { flexBasis = 60, flexDirection = "column", flexWrap = "wrap", minHeight = 120 },
					children = {
						{ style = { height = 50, width = 40 } },
						{ style = { minHeight = 120 }, text = "H" },
					},
				},
			},
		},
	},
}

return trees
