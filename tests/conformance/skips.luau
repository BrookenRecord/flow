--- Cases that Flow is known to fail, by suite, and what each one needs. Never add a case to hide a wrong result. Where
--- Flow follows a specification that Chrome departs from, the reason says so instead.
---
--- A name without an ending such as `__border_box_ltr` stands for a whole group: the same tree recorded with both box
--- sizings and both directions. A case that needs several things is listed under the last of these reasons that applies.

const BLOCK = "Needs block layout"
const GRID = "Needs grid layout"
-- Chrome recorded the text of these cases in a flex container, where it is an anonymous item that stretches to the height
-- from the aspect ratio. A leaf with an aspect ratio grows with its content instead, as a block does.
const TEXT_ITEM = "Needs the text node to be a flex container, whose text stretches to the height from the aspect ratio"
-- Chrome resolves percentages in a box with an aspect ratio against the height from the ratio, also where the content made
-- the box taller. Flow takes that height as not definite, so they do not resolve. The unit tests "leave percentages
-- unresolved in an item whose content made it taller than its ratio", in `tests/compute/flexbox.test.luau`, and "leave
-- percentages unresolved in a box whose content made it taller than its ratio", in `tests/compute/outOfFlow.test.luau`,
-- pin what Flow does instead.
const RATIO_PERCENTAGE = "Needs percentages to resolve against the height from the aspect ratio of a box that grew"
const RATIO_STRETCH = "Needs a line height from a stretch that did not change the container's size to count as indefinite "
	.. "for items with an aspect ratio, so that percentages resolve against the height from the ratio"
-- CSS Flexbox 2, 6.1: `flexLineCount` shares the definite cross space between the lines of any container that wraps.
-- https://drafts.csswg.org/css-flexbox-2/#flex-line-count-property
const LINE_COUNT_WRAP = "Flow follows CSS Flexbox 2 and divides the cross space by flexLineCount under any wrap, while "
	.. "Chrome 156 does so only under balance"
-- Chrome cuts sizes down to a multiple of 1/64 px, so that a width of 2.5 from the aspect ratio becomes 2.4921875 and
-- rounds to 2 pixels rather than 3. Chrome reports scroll sizes in whole pixels, so a box that small decides them.
const TRUNCATION = "Needs sizes cut down to 1/64 px, as Chrome does, before scroll sizes are rounded"

const skips: { [string]: { [string]: string } } = {
	flex = {
		absolute_percent_child_of_auto_height_is_auto = BLOCK,
		absolute_safe_static_outer_cb_tentative = BLOCK,
		bevy_issue_10343_block = BLOCK,
		blitz_issue_88 = BLOCK,
		flex_min_height_percent_of_indefinite_basis_item_is_auto = BLOCK,
		flex_percent_child_of_align_start_row_flex_item_is_auto = BLOCK,
		flex_percent_child_of_aspect_ratio_stretched_item_resolves = BLOCK,
		flex_percent_child_of_auto_margin_row_flex_item_is_auto = BLOCK,
		flex_percent_child_of_definite_basis_item_resolves = BLOCK,
		flex_percent_child_of_definite_height_item_resolves = BLOCK,
		flex_percent_child_of_grown_item_in_definite_container_resolves = BLOCK,
		flex_percent_child_of_indefinite_basis_item_is_auto = BLOCK,
		flex_percent_child_of_stretched_block_item_in_auto_height_row_resolves = BLOCK,
		flex_percent_child_of_stretched_flex_item_in_auto_height_row_resolves = BLOCK,
		flex_percent_child_of_stretched_row_flex_item_resolves = BLOCK,
		flex_percent_propagates_through_nested_flex_container = BLOCK,
		flex_percent_width_child_of_align_start_column_flex_item_resolves = BLOCK,
		flex_percent_width_child_of_grown_item_in_indefinite_container_resolves = BLOCK,
		flex_percent_width_child_of_grown_item_in_min_width_container_resolves = BLOCK,
		overflow_start_edge_absolute_child = BLOCK,

		aspect_ratio_flex_column_fill_width_flex = GRID,
		aspect_ratio_flex_row_fill_width_flex = GRID,
		bevy_issue_10343_grid = GRID,
		bevy_issue_21240 = GRID,
		flex_column_align_start_shrink_to_fit_excludes_margin = GRID,
		flex_container_baseline_column_scroll_container_clamped = GRID,
		flex_percent_child_of_stretched_grid_item_in_auto_height_row_resolves = GRID,

		absolute_aspect_ratio_fill_max_height = TEXT_ITEM,
		aspect_ratio_flex_row_fill_max_height = TEXT_ITEM,
	},
	aspectRatio = {
		abs_grown_pct_col = RATIO_PERCENTAGE,
		abs_grown_pct_row = RATIO_PERCENTAGE,
		inflow_col_grown_pct = RATIO_PERCENTAGE,
		row_pct_in_ratio_item_tall = RATIO_PERCENTAGE,

		random_2103_2 = RATIO_STRETCH,

		random_1614_1 = TRUNCATION,
		random_2243_1 = TRUNCATION,
	},
	balance = {
		line_count_cross_space_wrap = LINE_COUNT_WRAP,
		line_count_cross_space_wrap_reverse = LINE_COUNT_WRAP,
	},
}

return skips
