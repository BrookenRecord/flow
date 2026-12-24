--- Trees for Flow's own conformance suite of details, which `lute run recordChrome` lays out in Chrome: small trees whose
--- layout depends on one step of an algorithm that larger ones reach without showing a mistake in it. Each was found by
--- making such a mistake and looking for a tree that shows it. Flow, Chrome and at least one of WebKit and Gecko agree on
--- them, unless a comment says otherwise.
---
--- Text is laid out as a block, and every other node as a flex container.

const harness = require("../harness")

type Style = { [string]: unknown }

const function box(style: Style, children: { harness.Input }): harness.Input
	return { style = style, children = children }
end

const function leaf(style: Style, text: string?): harness.Input
	return { style = style, text = text }
end

const trees: { harness.Tree } = {}

const function add(name: string, width: number, height: number, input: harness.Input)
	-- With the root in flow, as in a page, because Chrome sizes an absolute root with an aspect ratio differently.
	table.insert(
		trees,
		{ name = name, viewport = { width = width, height = height }, input = input, isRootInFlow = true }
	)
end

-- Sizes of items and containers.
add(
	"stretched_height_with_scrolled_text",
	150,
	80,
	box({ alignItems = "baseline", width = 0 }, { leaf({ height = "stretch", overflowX = "hidden" }, "H") })
)
add(
	"stretch_width_of_content_box",
	400,
	100,
	box({}, { leaf({ boxSizing = "content-box", width = "stretch", paddingTop = 10 }, "H") })
)
add(
	"stretch_height_of_content_box",
	150,
	80,
	box(
		{ flexWrap = "wrap", aspectRatio = 0.5, height = "50%" },
		{ leaf({ width = 10 }), leaf({ boxSizing = "content-box", width = 10, height = "stretch", paddingLeft = 10 }) }
	)
)
-- Only Chrome.
add(
	"width_around_item_that_cannot_shrink",
	400,
	400,
	box({}, { leaf({ flexGrow = 1, flexShrink = 0, flexBasis = 10 }) })
)
add("wrapping_width_around_negative_margin", 150, 80, box({ flexWrap = "wrap" }, { leaf({ marginRight = -40 }) }))
add(
	"space_between_one_item",
	400,
	100,
	box({ flexDirection = "column-reverse", justifyContent = "space-between", height = 10 }, { leaf({}) })
)
add(
	"auto_margin_without_room_rtl",
	400,
	400,
	box({ direction = "rtl", flexDirection = "column", width = 10 }, { leaf({ marginRight = "auto" }, "HH") })
)
add("maximum_below_minimum", 120, 400, box({ minWidth = "50%", maxWidth = 80 }, { leaf({ minWidth = 120 }) }))
add("text_without_room_below_border", 150, 80, box({ maxHeight = 10, borderTop = 10 }, { leaf({}, "H") }))

-- Aspect ratios, with the padding, limits and percentages that count in them. A root without a size also takes one from
-- its ratio.
add(
	"percentage_in_ratio_height_of_content_box",
	400,
	400,
	box({}, {
		box(
			{ flexWrap = "wrap", boxSizing = "content-box", aspectRatio = 2, maxWidth = "10%", paddingLeft = 12 },
			{ leaf({ maxHeight = "50%" }, "HHH HH") }
		),
	})
)
add(
	"ratio_height_below_content_box_maximum",
	400,
	400,
	box({ alignItems = "flex-start" }, {
		box({ alignItems = "flex-start" }, {
			box({
				alignItems = "flex-start",
				boxSizing = "content-box",
				aspectRatio = 10,
				width = 100,
				maxHeight = 15,
				paddingTop = 10,
			}, { leaf({ width = 5, height = "50%" }), leaf({ width = 5, height = 40 }) }),
		}),
	})
)
add("ratio_of_padding", 150, 80, box({}, { leaf({ aspectRatio = 2, paddingRight = 10 }) }))
add(
	"minimum_height_through_ratio_of_content_box",
	400,
	400,
	box(
		{},
		{ leaf({ boxSizing = "content-box", aspectRatio = 2, minHeight = 10, overflowY = "hidden", paddingLeft = 10 }) }
	)
)
add(
	"maximum_height_through_ratio_of_content_box",
	120,
	400,
	box(
		{ height = "50%" },
		{ leaf({ boxSizing = "content-box", aspectRatio = 2, minWidth = 10, maxHeight = "50%", paddingLeft = 10 }) }
	)
)
add(
	"nested_ratio_in_content_box",
	400,
	100,
	box({}, {
		box({ boxSizing = "content-box", aspectRatio = 2, width = 10, paddingTop = 10 }, { leaf({ aspectRatio = 2 }) }),
	})
)
add(
	"root_height_with_percentage_padding",
	400,
	100,
	box({ boxSizing = "content-box", aspectRatio = 2, height = 10, paddingRight = "50%" }, { leaf({}) })
)
add(
	"root_height_above_maximum",
	400,
	400,
	box({ aspectRatio = 2, height = "50%", maxHeight = 10 }, { leaf({ aspectRatio = 2, minHeight = 40 }) })
)
add(
	"root_ratio_around_ratio",
	400,
	400,
	box({ aspectRatio = 2, height = 10, paddingRight = "50%" }, { leaf({ aspectRatio = 2 }) })
)
add(
	"root_height_of_content_box",
	150,
	80,
	box({ boxSizing = "content-box", aspectRatio = 2, height = 10, paddingTop = 10 }, { leaf({}) })
)
add(
	"root_minimum_height_of_content_box",
	400,
	400,
	box({ boxSizing = "content-box", aspectRatio = 2, minHeight = "50%", paddingRight = 10 }, { leaf({}) })
)
add(
	"root_maximum_height_of_content_box",
	120,
	400,
	box({ boxSizing = "content-box", aspectRatio = 2, maxHeight = 10, paddingTop = 10 }, { leaf({ width = 80 }) })
)
add(
	"root_minimum_height_with_lines",
	120,
	400,
	box(
		{ flexWrap = "wrap", aspectRatio = 0.5, minHeight = 150 },
		{ leaf({ aspectRatio = 2, height = 60 }), box({}, { leaf({ paddingLeft = 10 }) }) }
	)
)
add(
	"root_maximum_height_around_text",
	400,
	100,
	box({ boxSizing = "content-box", aspectRatio = 1, maxHeight = "50%", paddingLeft = 10 }, { leaf({}, "HHH H HH") })
)
add(
	"percentage_gap_in_ratio_column",
	400,
	400,
	box({ flexDirection = "column", gap = "50%", aspectRatio = 2 }, { leaf({}), leaf({}, "H") })
)
-- Chrome and Gecko. The width is asked for again once the height of the item is known.
add(
	"keyword_width_at_known_height",
	400,
	400,
	box({ flexDirection = "column" }, {
		box({ width = "max-content", flexBasis = 10 }, { leaf({ aspectRatio = 2, height = 40, maxHeight = "50%" }) }),
	})
)

-- Where lines break.
add(
	"item_too_wide_by_one_unit",
	400,
	400,
	box({ flexWrap = "wrap", width = 100 }, { leaf({ width = 50, height = 10 }), leaf({ width = 50.02, height = 10 }) })
)
add(
	"column_breaks_at_content_box_maximum",
	400,
	100,
	box(
		{ flexDirection = "column", flexWrap = "wrap", boxSizing = "content-box", maxHeight = 10, paddingTop = 10 },
		{ leaf({}), leaf({ aspectRatio = 2, minWidth = 10 }) }
	)
)
add(
	"column_breaks_at_height_below_maximum",
	120,
	400,
	box({ flexDirection = "column", maxHeight = 10 }, {
		box(
			{ flexDirection = "column", flexWrap = "wrap", height = 100, maxWidth = 10, maxHeight = 60 },
			{ leaf({ paddingBottom = 20 }, "HHHH HHH HH H"), leaf({ height = 20 }) }
		),
	})
)
add(
	"column_breaks_at_ratio_height_of_content_box",
	120,
	400,
	box({ flexDirection = "column" }, {
		box({
			flexDirection = "column",
			flexWrap = "wrap",
			boxSizing = "content-box",
			aspectRatio = 2,
			borderTop = 10,
		}, { leaf({ minHeight = 10 }), leaf({}, "HH") }),
	})
)
add(
	"column_breaks_at_maximum_beside_padding",
	400,
	100,
	box(
		{ flexDirection = "column", flexWrap = "wrap", maxHeight = "50%", paddingLeft = "50%" },
		{ leaf({}, "H"), leaf({}) }
	)
)
-- Only Chrome balances lines.
add(
	"balanced_width_of_second_line",
	400,
	400,
	box({ alignItems = "flex-start" }, {
		box({ flexWrap = "balance", flexLineCount = 2 }, {
			leaf({ width = 40, height = 10 }),
			leaf({ width = 30, height = 10 }),
			leaf({ width = 30, height = 10 }),
		}),
	})
)
add(
	"column_without_definite_height_in_column",
	400,
	100,
	box({ flexDirection = "column" }, {
		box(
			{ flexDirection = "column", flexWrap = "wrap", flexBasis = "50%", height = 10 },
			{ leaf({}), leaf({ minHeight = 20 }, "H") }
		),
	})
)
add(
	"column_as_wide_as_widest_item",
	120,
	400,
	box(
		{ flexDirection = "column", flexWrap = "wrap", alignItems = "baseline", borderLeft = 35 },
		{ leaf({ width = 100 }), leaf({ marginLeft = 10 }) }
	)
)
add(
	"wrapping_column_within_its_height",
	120,
	400,
	box({}, {
		box({ flexDirection = "column" }, {
			box(
				{ flexDirection = "column", flexWrap = "wrap", flexBasis = 10, height = 60, maxHeight = 100 },
				{ leaf({ aspectRatio = 1, width = 40 }), leaf({ height = 30 }) }
			),
		}),
	})
)

-- Baselines, of items that are stretched, measured or without one.
add(
	"stretched_width_in_baseline_column",
	150,
	80,
	box({ flexDirection = "column", alignItems = "baseline" }, { leaf({ width = "stretch" }, "H") })
)
add(
	"stretched_height_below_margin",
	400,
	400,
	box({}, { leaf({ alignSelf = "baseline", height = "stretch", marginTop = 10 }) })
)
add(
	"baseline_of_item_at_end",
	400,
	400,
	box({ alignItems = "baseline" }, { box({ alignItems = "end", height = 10 }, { leaf({}) }), leaf({}) })
)
add(
	"baseline_of_item_below_margin",
	400,
	400,
	box({ alignItems = "baseline" }, { leaf({}), box({}, { leaf({ marginTop = 10 }) }) })
)
add(
	"baseline_of_scrolled_item",
	400,
	100,
	box({ alignItems = "baseline" }, { box({ height = "stretch" }, { leaf({ height = 10, overflowY = "hidden" }) }) })
)
add(
	"measured_baseline_of_wrapped_items",
	400,
	400,
	box({ alignItems = "flex-start" }, {
		box({ alignItems = "baseline" }, {
			leaf({ width = 5, height = 60 }),
			box({ flexDirection = "row", alignItems = "flex-start", width = 60 }, {
				box(
					{ flexWrap = "wrap", alignContent = "flex-end", width = 60, height = 50 },
					{ leaf({ width = 30, height = 10 }), leaf({ width = 30, height = 10 }) }
				),
			}),
		}),
	})
)
add(
	"baseline_below_padding",
	120,
	400,
	box({ alignItems = "baseline" }, { box({ height = "stretch", paddingTop = 10 }, { leaf({}) }) })
)
add(
	"baseline_without_items",
	400,
	400,
	box({}, { box({ alignSelf = "baseline", height = "stretch", paddingLeft = 10 }, { leaf({ position = "fixed" }) }) })
)

-- What counts towards the scroll size, and what a scroll container or a clipped box leaves out.
add(
	"wrap_reverse_from_bottom_padding",
	400,
	100,
	box({ flexWrap = "wrap-reverse", height = 0, overflowY = "hidden", paddingTop = 10 }, { leaf({}, "H") })
)
add(
	"text_out_of_scrolled_item",
	150,
	80,
	box({}, { leaf({ width = 0, overflow = "hidden", overflowX = "visible" }, "H") })
)
add(
	"insets_of_static_item",
	400,
	400,
	box({}, { box({ width = 50, height = 50 }, { leaf({ top = -45, left = -20, width = 40, height = 10 }) }) })
)
add(
	"item_above_its_container",
	120,
	400,
	box({}, { box({ maxWidth = 10 }, { leaf({ minWidth = 40, marginTop = -20 }) }) })
)
add("margin_above_item_rtl", 120, 400, box({ direction = "rtl", overflowY = "hidden" }, { leaf({ marginTop = 10 }) }))
add(
	"relative_item_without_area",
	150,
	80,
	box({}, { leaf({ position = "relative", top = 10, height = 10, marginRight = 10 }) })
)
add(
	"border_on_the_right_rtl",
	400,
	100,
	box({ direction = "rtl", flexDirection = "row-reverse", borderRight = 10 }, { leaf({}) })
)
add(
	"absolute_text_before_the_left",
	400,
	100,
	box({}, {
		box({ position = "absolute", overflowY = "hidden" }, { leaf({ position = "absolute", left = -30 }, "HHH HH") }),
	})
)
add(
	"absolute_box_beyond_right_rtl",
	150,
	80,
	box({}, {
		box(
			{ position = "fixed", direction = "rtl", justifyContent = "flex-end", overflowX = "hidden" },
			{ leaf({ position = "absolute", paddingLeft = 10, paddingTop = 10 }) }
		),
	})
)
add(
	"scrolled_absolute_box",
	400,
	400,
	box({}, {
		box({ position = "relative", width = 20, height = 20 }, {
			box(
				{ position = "absolute", width = 40, height = 10, overflowX = "hidden" },
				{ leaf({ flexShrink = 0, width = 5, height = 60 }) }
			),
		}),
	})
)
add(
	"absolute_text_beside_border_rtl",
	150,
	80,
	box({}, {
		box(
			{ position = "absolute", direction = "rtl" },
			{ leaf({ position = "absolute", direction = "rtl", maxWidth = "50%", borderLeft = 10 }, "H") }
		),
	})
)
add(
	"clipped_absolute_box_without_height",
	400,
	400,
	box({}, {
		box({ position = "relative", width = 20, height = 20 }, {
			box(
				{ position = "absolute", width = 60, height = 0, overflowY = "clip" },
				{ leaf({ flexShrink = 0, width = 10, height = 10, marginLeft = -20 }) }
			),
		}),
	})
)
add(
	"absolute_text_beside_border",
	150,
	80,
	box(
		{},
		{ box({ position = "absolute" }, { leaf({ position = "absolute", width = "50%", borderLeft = 10 }, "H") }) }
	)
)
add(
	"absolute_text_in_scroll_container_rtl",
	150,
	80,
	box({}, {
		box(
			{ position = "absolute", direction = "rtl", minWidth = "50%", overflow = "hidden" },
			{ leaf({ position = "absolute" }, "H") }
		),
	})
)

-- Sizes of out-of-flow boxes.
add(
	"absolute_ratio_with_padding_on_the_left",
	150,
	80,
	box({}, {
		leaf({
			position = "absolute",
			boxSizing = "content-box",
			aspectRatio = 2,
			minHeight = 10,
			paddingLeft = 10,
		}),
	})
)
add(
	"absolute_ratio_with_padding_at_the_top",
	150,
	80,
	box({}, {
		leaf(
			{ position = "absolute", boxSizing = "content-box", aspectRatio = 2, minHeight = 10, paddingTop = 10 },
			"HH H"
		),
	})
)
add(
	"auto_margin_without_insets",
	150,
	80,
	box({}, { leaf({ position = "absolute", marginLeft = 10, marginRight = "auto" }) })
)
add(
	"absolute_minimum_width_of_content_box",
	400,
	400,
	box({}, { leaf({ position = "absolute", boxSizing = "content-box", minWidth = 10, paddingRight = 10 }) })
)
add(
	"absolute_minimum_height_of_content_box",
	400,
	100,
	box({}, { leaf({ position = "absolute", boxSizing = "content-box", minHeight = "50%", borderBottom = 10 }) })
)
add(
	"absolute_maximum_height_of_content_box",
	150,
	80,
	box(
		{},
		{ leaf({ position = "absolute", boxSizing = "content-box", height = 33.3, maxHeight = 10, paddingLeft = 10 }) }
	)
)
add(
	"absolute_stretch_height_above_margin",
	400,
	100,
	box({}, { leaf({ position = "absolute", height = "stretch", marginBottom = 10 }) })
)
add(
	"absolute_height_definite_for_width_keyword",
	400,
	400,
	box({}, { box({ position = "absolute", width = "max-content", height = 10 }, { leaf({ aspectRatio = 2 }) }) })
)
add(
	"absolute_width_between_insets_and_height_keyword",
	400,
	400,
	box({}, { leaf({ position = "fixed", right = 10, left = "50%", height = "min-content" }) })
)
add(
	"absolute_stretch_with_ratio",
	400,
	400,
	box(
		{},
		{ leaf({ position = "absolute", right = 0, left = 0, alignSelf = "stretch", aspectRatio = 2, height = "10%" }) }
	)
)
add(
	"absolute_height_definite_for_ratio",
	400,
	100,
	box({}, { box({ position = "fixed", aspectRatio = 2, height = 10 }, { leaf({ aspectRatio = 3 }) }) })
)
add(
	"absolute_minimum_height_through_ratio",
	150,
	80,
	box({}, { box({ position = "absolute", aspectRatio = 3, minHeight = 7.3 }, { leaf({ aspectRatio = 2 }) }) })
)
add(
	"absolute_height_from_ratio_definite",
	120,
	400,
	box({}, { box({ position = "absolute", aspectRatio = 2, width = 10 }, { leaf({ aspectRatio = 2 }) }) })
)
add(
	"absolute_height_definite",
	400,
	100,
	box({}, { box({ position = "absolute", height = 10 }, { leaf({ aspectRatio = 2 }) }) })
)

-- Alignment between two insets, also where the box or the insets leave no room.
add(
	"start_of_scrolled_area",
	150,
	80,
	box(
		{ overflow = "hidden" },
		{ leaf({ position = "absolute", top = "50%", bottom = 10, alignSelf = "flex-start", height = 100 }) }
	)
)
add(
	"stretch_too_high",
	120,
	400,
	box({}, {
		box({ position = "fixed" }, {
			leaf({
				position = "absolute",
				top = 10,
				bottom = 0,
				alignSelf = "stretch",
				minHeight = 10,
				marginTop = 10,
			}),
		}),
	})
)
add(
	"start_too_high",
	120,
	400,
	box({}, {
		box(
			{ position = "absolute" },
			{ leaf({ position = "absolute", top = 10, bottom = 10, alignSelf = "self-start", marginTop = 10 }) }
		),
	})
)
add(
	"end_in_scroll_container",
	400,
	100,
	box(
		{ overflowY = "hidden" },
		{ leaf({ position = "absolute", top = 40, bottom = "50%", alignSelf = "flex-end", marginTop = 10 }, "H") }
	)
)
add(
	"normal_fills_insets",
	400,
	400,
	box({}, { leaf({ position = "absolute", top = 10, bottom = "50%", alignSelf = "normal" }) })
)
add(
	"start_between_insets",
	150,
	80,
	box({}, { leaf({ position = "absolute", top = "50%", bottom = 40, alignSelf = "start", paddingTop = 10 }) })
)
add(
	"insets_that_overlap",
	150,
	80,
	box({}, { leaf({ position = "absolute", top = 90, bottom = 10, alignSelf = "flex-start" }) })
)
add(
	"insets_that_overlap_rtl",
	150,
	80,
	box({ direction = "rtl" }, { leaf({ position = "absolute", right = "50%", left = 90, marginLeft = "auto" }) })
)
add(
	"safe_center_without_room",
	150,
	80,
	box({}, { leaf({ position = "absolute", top = 90, bottom = 10, alignSelf = "safe center", marginTop = 10 }) })
)
add(
	"percentage_margin_between_insets",
	150,
	80,
	box({}, { leaf({ position = "fixed", top = 10, bottom = "50%", marginTop = "50%" }) })
)

-- Static positions.
add(
	"static_position_beside_scrollbar_rtl",
	400,
	400,
	box({}, {
		box({
			direction = "rtl",
			justifyContent = "end",
			width = 80,
			height = 60,
			overflow = "scroll",
			scrollbarWidth = 15,
		}, { leaf({ position = "absolute", width = 5, height = 5 }) }),
	})
)
add(
	"static_position_centered_in_rtl_window",
	400,
	100,
	box({ direction = "rtl" }, { box({ justifyContent = "center" }, { leaf({ position = "absolute" }, "HHH HH") }) })
)
add(
	"static_position_centered_nearer_to_right",
	400,
	400,
	box(
		{ direction = "rtl", justifyContent = "space-around", marginRight = "10%" },
		{ leaf({ position = "absolute" }, "HH H") }
	)
)
add(
	"static_position_at_bottom",
	150,
	80,
	box({}, {
		box(
			{ position = "absolute", top = 10, bottom = 10, flexDirection = "column-reverse" },
			{ leaf({ position = "absolute", height = "stretch" }) }
		),
	})
)

return trees
