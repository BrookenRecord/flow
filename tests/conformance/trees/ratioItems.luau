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
		name = "row_min_width",
		viewport = VIEWPORT,
		input = {
			style = {},
			children = { { style = { aspectRatio = 2, height = 10, minWidth = 10 }, text = "HHH H" } },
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
		name = "row_min_width_min_content_wrap",
		viewport = VIEWPORT,
		input = {
			style = { flexWrap = "wrap", width = "min-content" },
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
		name = "basis_over_min_height_automatic_minimum",
		viewport = VIEWPORT,
		input = {
			style = { width = 100 },
			children = { { style = { aspectRatio = 2, flexBasis = 10, minHeight = 10 } } },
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
		name = "grow_from_max_height",
		viewport = VIEWPORT,
		input = {
			style = { width = 120 },
			children = { { style = { aspectRatio = 2, flexGrow = 1, maxHeight = 10 }, text = "HH HH" } },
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
	-- Padding and border are part of the base size only where the style sets a minimum. Chrome always counts them, and gives
	-- the first item 60 rather than 50 pixels.
	{
		name = "grow_from_border",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", height = 50, width = 100 },
			children = {
				{ style = { aspectRatio = 2, borderBottom = 10, flexGrow = 1 } },
				{ style = { flexGrow = 1 } },
			},
		},
	},
	{
		name = "grow_from_border_min_height",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", height = 50, width = 100 },
			children = {
				{ style = { aspectRatio = 2, borderBottom = 10, flexGrow = 1, minHeight = 1 } },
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
		name = "column_width_scroller",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = { { style = { aspectRatio = 2, height = 10, overflow = "hidden" }, text = "HHH HHHH HHH HHH" } },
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
		name = "column_width_fit_content",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = { { style = { aspectRatio = 2, height = 10, width = "fit-content" }, text = "HH HH" } },
		},
	},
	{
		name = "column_width_padding_over_height",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = { { style = { aspectRatio = 2, height = 5, minWidth = 0, paddingTop = 10 } } },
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
		name = "wrap_basis_content",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap", maxHeight = 30 },
			children = {
				{ style = { aspectRatio = 1, flexBasis = "content", height = 20 }, text = "HH HH" },
				{ style = { width = 10 } },
			},
		},
	},
	{
		name = "wrap_basis_content_min_width_zero",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap", height = 30 },
			children = {
				{ style = { aspectRatio = 1, flexBasis = "content", height = 10, minWidth = 0 }, text = "H HH" },
				{ style = {}, text = "H" },
			},
		},
	},
	{
		name = "wrap_basis_content_lines",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", flexWrap = "wrap", height = 50 },
			children = {
				{ style = { height = "50%" }, text = "H" },
				{ style = { aspectRatio = 2, flexBasis = "content", height = "50%" }, text = "HHH H HH" },
			},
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
	-- A width of `fit-content` keeps to a maximum height through the ratio, even where a word needs more.
	{
		name = "column_keyword_max_height",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", width = 100 },
			children = { { style = { aspectRatio = 0.5, maxHeight = 20, width = "fit-content" }, text = "HHH HHH H" } },
		},
	},
	-- Content that can be scrolled does not widen an item past its ratio. WebKit gives it 70 pixels.
	{
		name = "column_keyword_scroller",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", height = 15, width = 100 },
			children = {
				{ style = { aspectRatio = 2, overflow = "hidden", width = "max-content" }, text = "HHH HHH H" },
			},
		},
	},
	-- The lines that the item breaks into at its height do not widen it.
	{
		name = "column_keyword_lines",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column" },
			children = {
				{
					style = {
						aspectRatio = 0.5,
						flexDirection = "column",
						flexWrap = "wrap",
						width = "max-content",
					},
					children = { { style = { height = "60%", width = 5 } }, { style = { height = "60%", width = 6 } } },
				},
			},
		},
	},
	-- A percentage of an unknown height is not a height of `auto` here: a word widens the item. WebKit gives it 5 pixels.
	{
		name = "column_keyword_percentage_height",
		viewport = VIEWPORT,
		input = {
			style = { flexDirection = "column", width = 100 },
			children = {
				{
					style = { aspectRatio = 0.5, height = "50%", maxHeight = 10, width = "max-content" },
					text = "HH HHH H",
				},
			},
		},
	},
	-- The min-content width adds to the width from the ratio, unless the item has a minimum or can be scrolled. WebKit takes
	-- the width of the text whatever the ratio.
	{
		name = "row_keyword_basis",
		viewport = VIEWPORT,
		input = {
			style = { height = 40, width = 100 },
			children = {
				{ style = { aspectRatio = 2, flexBasis = "max-content", maxHeight = 4 }, text = "HH HHH" },
				{ style = { width = 20 } },
			},
		},
	},
	{
		name = "row_keyword_basis_min_content",
		viewport = VIEWPORT,
		input = {
			style = { height = 40, width = 100 },
			children = {
				{ style = { aspectRatio = 2, flexBasis = "min-content", maxHeight = 4 }, text = "HH HHH" },
				{ style = { width = 20 } },
			},
		},
	},
	{
		name = "row_keyword_basis_no_minimum",
		viewport = VIEWPORT,
		input = {
			style = { height = 40, width = 100 },
			children = {
				{
					style = { aspectRatio = 2, flexBasis = "min-content", maxHeight = 4, minWidth = 0 },
					text = "HH HHH",
				},
				{
					style = { aspectRatio = 2, flexBasis = "min-content", maxHeight = 4, overflow = "hidden" },
					text = "HH HHH",
				},
			},
		},
	},
	-- The padding of a content box does not pass through the ratio with a minimum height.
	{
		name = "minimum_height_content_box",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start", flexDirection = "column" },
			children = {
				{ style = { boxSizing = "content-box", aspectRatio = 2, minHeight = 10, paddingTop = 20 } },
				{ style = { boxSizing = "border-box", aspectRatio = 2, minHeight = 10, paddingTop = 20 } },
			},
		},
	},
	-- A minimum width does not pass through the ratio to the height that the item stretches to. Chrome and Gecko. WebKit
	-- makes the item higher. The root is in flow, where it takes a width from its own ratio.
	{
		name = "stretched_minimum_width",
		viewport = VIEWPORT,
		isRootInFlow = true,
		input = { style = { aspectRatio = 2 }, children = { { style = { aspectRatio = 0.5, minWidth = 10 } } } },
	},
	-- All three agree on the size of the root here, and in the next tree.
	{
		name = "stretched_minimum_width_above_maximum",
		viewport = VIEWPORT,
		isRootInFlow = true,
		input = {
			style = { aspectRatio = 2, maxWidth = 30 },
			children = { { style = { aspectRatio = 2, maxWidth = 20, minWidth = 40 } } },
		},
	},
	{
		name = "stretched_minimum_width_percentage",
		viewport = { width = 150, height = 80 },
		isRootInFlow = true,
		input = {
			style = { aspectRatio = 3, width = 10, maxWidth = 10 },
			children = { { style = { aspectRatio = 1, minWidth = "50%" } } },
		},
	},
	-- In a column that does not wrap, limits of the height pass through the ratio to the width that an item stretches to, also
	-- where the item has a height or is shorter than its maximum. Chrome gives these items the width of the column.
	{
		name = "stretched_width_minimum_height",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start" },
			children = {
				{
					style = { flexDirection = "column", width = 30 },
					children = { { style = { aspectRatio = 10, minHeight = 20 } } },
				},
			},
		},
	},
	{
		name = "stretched_width_maximum_height",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start" },
			children = {
				{
					style = { flexDirection = "column", width = 200 },
					children = { { style = { aspectRatio = 2, maxHeight = 20 } } },
				},
			},
		},
	},
	{
		name = "stretched_width_minimum_above_height",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start" },
			children = {
				{
					style = { flexDirection = "column", width = 30 },
					children = { { style = { aspectRatio = 10, height = 10, minHeight = 20 } } },
				},
			},
		},
	},
	{
		name = "stretched_width_maximum_above_height",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start" },
			children = {
				{
					style = { flexDirection = "column", width = 200 },
					children = { { style = { aspectRatio = 2, height = 10, maxHeight = 20 } } },
				},
			},
		},
	},
	{
		name = "stretched_width_maximum_below_padding",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start" },
			children = {
				{
					style = { flexDirection = "column", width = 200 },
					children = { { style = { aspectRatio = 2, maxHeight = 10, paddingTop = 30 } } },
				},
			},
		},
	},
	-- They do not replace limits that the width has itself. Chrome and WebKit. Gecko makes the first item 200 wide, and the
	-- second one 40.
	{
		name = "stretched_width_own_minimum",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start" },
			children = {
				{
					style = { flexDirection = "column", width = 30 },
					children = { { style = { aspectRatio = 10, minHeight = 20, minWidth = 40 } } },
				},
			},
		},
	},
	{
		name = "stretched_width_own_maximum",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start" },
			children = {
				{
					style = { flexDirection = "column", width = 200 },
					children = { { style = { aspectRatio = 2, maxHeight = 20, maxWidth = 100 } } },
				},
			},
		},
	},
	-- A minimum counts also where the item is taller. Gecko makes the item 200 wide. WebKit passes its used height through
	-- the ratio and makes it 600 wide, and Chrome gives it the width of the column.
	{
		name = "stretched_width_grown",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start" },
			children = {
				{
					style = { flexDirection = "column", width = 30, height = 60 },
					children = { { style = { aspectRatio = 10, flexGrow = 1, minHeight = 20 } } },
				},
			},
		},
	},
	-- A maximum does not count in a column that wraps. Chrome and Gecko. WebKit makes the item 40 wide.
	{
		name = "stretched_width_wrapping",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start" },
			children = {
				{
					style = { flexDirection = "column", width = 200, flexWrap = "wrap" },
					children = { { style = { aspectRatio = 2, flexBasis = 30, maxHeight = 20 } } },
				},
			},
		},
	},
	-- Nor do limits with a width of `stretch`. Chrome alone: WebKit and Gecko make the item 40 wide.
	{
		name = "stretched_width_keyword",
		viewport = VIEWPORT,
		input = {
			style = { alignItems = "flex-start" },
			children = {
				{
					style = { flexDirection = "column", width = 200 },
					children = { { style = { aspectRatio = 2, width = "stretch", maxHeight = 20 } } },
				},
			},
		},
	},
}

return trees
