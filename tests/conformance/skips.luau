--- Cases that Flow is known to fail, by suite, and what each one needs. Never add a case to hide a wrong result. Where
--- Flow follows a specification or other browsers rather than Chrome, the reason says so instead.
---
--- `scrollSizes` lists cases whose scroll sizes alone differ, in the same form: the rest of each case is still compared,
--- and its scroll sizes must still differ.
---
--- A name without an ending such as `__border_box_ltr` stands for a whole group: the same tree recorded with both box
--- sizings and both directions. A case that needs several things is listed under the last of these reasons that applies.

const BLOCK = "Needs block layout"
const GRID = "Needs grid layout"
--- The reasons for which Flow has to reject a case's style. Under any other reason a case has to lay out.
const UNSUPPORTED: { [string]: boolean } = { [BLOCK] = true, [GRID] = true }

-- Chrome recorded the text of these cases in a flex container, where it is an anonymous item that stretches to the height
-- from the aspect ratio. A leaf with an aspect ratio grows with its content instead, as a block does.
const TEXT_ITEM = "Needs the text node to be a flex container, whose text stretches to the height from the aspect ratio"
const RATIO_STRETCH = "Needs a line height from a stretch that did not change the container's size to count as indefinite "
	.. "for items with an aspect ratio, so that percentages resolve against the height from the ratio"
-- CSS Flexbox 2, 6.1: `flexLineCount` shares the definite cross space between the lines of any container that wraps.
-- https://drafts.csswg.org/css-flexbox-2/#flex-line-count-property
const LINE_COUNT_WRAP = "Flow follows CSS Flexbox 2 and divides the cross space by flexLineCount under any wrap, while "
	.. "Chrome 156 does so only under balance"
-- CSS Sizing 4, 4.2 and 4.3: a box whose width and height are both definite has no ratio-dependent axis, so its content
-- cannot make it wider than its width. https://www.w3.org/TR/css-sizing-4/#aspect-ratio-minimum
const RATIO_OWN_WIDTH = "Flow follows CSS Sizing 4, where a box with an aspect ratio and a definite height keeps its "
	.. "own width, while Chrome 156 lets its content make it wider"
-- CSS Sizing 4, 4.4: the definite minimum and maximum sizes in the style pass through the aspect ratio. Padding and border
-- are neither. WebKit and Gecko leave them out of the flex base size as well.
-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-size-transfers
const RATIO_PADDING_BASE = "Flow follows CSS Sizing 4, 4.4, where only minimum and maximum sizes pass through the "
	.. "aspect ratio, while Chrome 156 also passes padding and border into the flex base size"
-- CSS Box Alignment 3 and CSS Flexbox 1, 4.1: the static position of an absolute child is where it would be as the sole
-- item, so `safe` in `justify-content` keeps one that overflows at the start. WebKit does the same, and Gecko does not.
-- https://www.w3.org/TR/css-align-3/#overflow-values https://www.w3.org/TR/css-flexbox-1/#abspos-items
const STATIC_SAFE = "Flow follows CSS Box Alignment 3, as WebKit does, and honours safe in justify-content for a static "
	.. "position, while Chrome 156 and Gecko ignore it"
-- The same specification lets `safe` in `align-items` count for the children whose `align-self` is `auto`.
-- https://www.w3.org/TR/css-align-3/#align-items-property
const STATIC_SAFE_ITEMS = "Flow follows CSS Box Alignment 3, as WebKit and Gecko do, and honours safe in align-items for "
	.. "a static position, while Chrome 156 honours it only in align-self"
-- CSS Box Alignment 3, 4.4.1.2, compares the box with its inset-modified containing block, which can be much larger than
-- its static-position rectangle. https://www.w3.org/TR/css-align-3/#auto-safety-position
const STATIC_SAFE_AREA = "Flow follows WebKit and Gecko, where a safe alignment keeps a box in its static-position "
	.. "rectangle, while Chrome 156 follows CSS Box Alignment 3, 4.4.1.2, and keeps it in its containing block"
-- CSS Flexbox 1, 9.4, step 11: an item that does not stretch keeps its hypothetical cross size, which step 7 finds in the
-- room of the container. https://www.w3.org/TR/css-flexbox-1/#algo-stretch
const WRAPPED_COLUMN_WIDTH = "Flow follows CSS Flexbox 1, 9.4, as WebKit and Gecko do, and keeps the width that an item "
	.. "of a wrapping column has in the container, while Chrome 156 fits it into its line"
-- Chrome floors each derived size to its unit: in these trees 6.6640625, then 1.6640625 for a percentage of it, then
-- 2.4921875 from the aspect ratio. The unit is 1/64 of a device pixel, and these were recorded at a device pixel ratio of
-- 2. Chrome reports scroll sizes in whole pixels, so a box that small decides them.
const TRUNCATION = "Needs Chrome's flooring of each derived size to its unit: the 2.5 that Flow computes is 2.4921875 "
	.. "there and rounds to 2"
-- CSS Overflow 3 puts the scroll origin of a flex container at its main-start cross-start corner, which the flex
-- direction and `wrap-reverse` decide: https://www.w3.org/TR/css-overflow-3/#scroll-origin. Chrome 156 does so in
-- scroll containers, but counts the overflow of other boxes from the corner that `direction` alone gives. Flow follows
-- the specification in every box. See `scrollEdges` in `src/compute/content.luau`.
const FLEX_SCROLL_ORIGIN = "Flow follows CSS Overflow 3 and counts the overflow of every flex container from its "
	.. "main-start cross-start corner, while Chrome 156 uses only direction in boxes that are not scroll containers"
-- CSS Overflow 3, 2.2: the scrollable overflow area takes in the margin areas of flex items. It leaves out border boxes
-- with zero area, but not margin areas, so an empty item counts too. Chrome 156 counts margin areas only in scroll
-- containers. Flow follows the specification in every box. See `scrollableOverflow` in `src/compute/flexbox.luau`.
-- https://www.w3.org/TR/css-overflow-3/#scrollable
const FLEX_MARGIN_AREA = "Flow follows CSS Overflow 3 and counts the margin area of every flex item, also an empty one, "
	.. "in every box, while Chrome 156 does so only in scroll containers"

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

		absolute_safe_justify_content_end_overflow = STATIC_SAFE,
	},
	alignment = {
		static_items_safe_flex_end_parent = STATIC_SAFE_ITEMS,
		static_items_safe_flex_end_root = STATIC_SAFE_ITEMS,
		static_safe_flex_end_row = STATIC_SAFE,
		static_self_safe_center_root = STATIC_SAFE_AREA,
		static_self_safe_flex_end_root = STATIC_SAFE_AREA,
	},
	aspectRatio = {
		random_2103_2 = RATIO_STRETCH,

		random_84_1 = RATIO_OWN_WIDTH,
		random_113_1 = RATIO_OWN_WIDTH,
		random_234_1 = RATIO_OWN_WIDTH,
		random_265_1 = RATIO_OWN_WIDTH,
		random_343_1 = RATIO_OWN_WIDTH,
		random_349_1 = RATIO_OWN_WIDTH,
		random_389_1 = RATIO_OWN_WIDTH,
		random_406_1 = RATIO_OWN_WIDTH,
		random_557_1 = RATIO_OWN_WIDTH,
		random_636_1 = RATIO_OWN_WIDTH,
		random_677_1 = RATIO_OWN_WIDTH,
		random_926_1 = RATIO_OWN_WIDTH,
		random_1028_1 = RATIO_OWN_WIDTH,
		random_1146_1 = RATIO_OWN_WIDTH,
		random_1152_1 = RATIO_OWN_WIDTH,
		random_1239_1 = RATIO_OWN_WIDTH,
		random_1318_1 = RATIO_OWN_WIDTH,
		random_1385_1 = RATIO_OWN_WIDTH,
		random_1399_1 = RATIO_OWN_WIDTH,
		random_1489_1 = RATIO_OWN_WIDTH,
		random_1502_1 = RATIO_OWN_WIDTH,
		random_1571_1 = RATIO_OWN_WIDTH,
		random_1745_1 = RATIO_OWN_WIDTH,
		random_1793_1 = RATIO_OWN_WIDTH,
		random_1821_1 = RATIO_OWN_WIDTH,
		random_1874_1 = RATIO_OWN_WIDTH,
		random_1990_1 = RATIO_OWN_WIDTH,
		random_2007_1 = RATIO_OWN_WIDTH,
		random_2056_1 = RATIO_OWN_WIDTH,
		random_2094_1 = RATIO_OWN_WIDTH,
		random_2104_1 = RATIO_OWN_WIDTH,
		random_2235_1 = RATIO_OWN_WIDTH,
		random_2253_1 = RATIO_OWN_WIDTH,
		random_2270_1 = RATIO_OWN_WIDTH,
		random_2291_1 = RATIO_OWN_WIDTH,
		random_2294_1 = RATIO_OWN_WIDTH,
		random_2433_1 = RATIO_OWN_WIDTH,
		random_2622_1 = RATIO_OWN_WIDTH,
		random_2679_1 = RATIO_OWN_WIDTH,
		random_2902_1 = RATIO_OWN_WIDTH,
		random_2941_1 = RATIO_OWN_WIDTH,
		random_2983_1 = RATIO_OWN_WIDTH,
		random_2989_1 = RATIO_OWN_WIDTH,
		random_3066_1 = RATIO_OWN_WIDTH,
		random_3146_1 = RATIO_OWN_WIDTH,
		random_3291_1 = RATIO_OWN_WIDTH,
		random_3309_1 = RATIO_OWN_WIDTH,
		random_3321_1 = RATIO_OWN_WIDTH,
		random_3380_1 = RATIO_OWN_WIDTH,
		random_3511_1 = RATIO_OWN_WIDTH,
		random_3525_1 = RATIO_OWN_WIDTH,
		random_3587_1 = RATIO_OWN_WIDTH,
		random_3592_1 = RATIO_OWN_WIDTH,
		random_3639_1 = RATIO_OWN_WIDTH,
		random_3817_1 = RATIO_OWN_WIDTH,
		random_3946_1 = RATIO_OWN_WIDTH,
		random_3978_1 = RATIO_OWN_WIDTH,
		abs_width_both_wide = RATIO_OWN_WIDTH,

		random_1614_1 = TRUNCATION,
		random_2243_1 = TRUNCATION,
		random_1553_1 = RATIO_PADDING_BASE,
	},
	balance = {
		line_count_cross_space_wrap = LINE_COUNT_WRAP,
		line_count_cross_space_wrap_reverse = LINE_COUNT_WRAP,
	},
	itemSizes = {
		wrapping_column_width_80 = WRAPPED_COLUMN_WIDTH,
	},
	ratioItems = {
		grow_from_border = RATIO_PADDING_BASE,
	},
}

--- Cases whose scroll sizes alone are known to differ from Chrome's, in the same form. The harness compares everything
--- else about them as usual.
const scrollSizes: { [string]: { [string]: string } } = {
	aspectRatio = {
		random_65_1 = FLEX_SCROLL_ORIGIN,
		random_92_1 = FLEX_MARGIN_AREA,
		random_519_2 = FLEX_MARGIN_AREA,
		random_694_2 = FLEX_MARGIN_AREA,
		random_872_1 = FLEX_SCROLL_ORIGIN,
		random_980_1 = FLEX_SCROLL_ORIGIN,
		random_1117_2 = FLEX_SCROLL_ORIGIN,
		random_1559_1 = FLEX_SCROLL_ORIGIN,
		random_1977_1 = FLEX_SCROLL_ORIGIN,
		random_2024_1 = FLEX_SCROLL_ORIGIN,
		random_2391_1 = FLEX_MARGIN_AREA,
		random_2400_2 = FLEX_MARGIN_AREA,
		random_2432_1 = FLEX_MARGIN_AREA,
		random_3251_1 = FLEX_SCROLL_ORIGIN,
		random_3356_1 = FLEX_MARGIN_AREA,
		random_3571_1 = FLEX_MARGIN_AREA,
		random_3884_1 = FLEX_SCROLL_ORIGIN,
	},
	balance = {
		line_count_cross_space_wrap_reverse_balance = FLEX_SCROLL_ORIGIN,
	},
	scroll = {
		column_reverse_visible = FLEX_SCROLL_ORIGIN,
		empty_item_margin_visible = FLEX_MARGIN_AREA,
		empty_item_visible = FLEX_MARGIN_AREA,
		row_reverse_rtl_visible = FLEX_SCROLL_ORIGIN,
		row_reverse_visible = FLEX_SCROLL_ORIGIN,
		wrap_reverse_column_ltr_visible = FLEX_SCROLL_ORIGIN,
		wrap_reverse_column_reverse_rtl_visible = FLEX_SCROLL_ORIGIN,
		wrap_reverse_column_rtl_visible = FLEX_SCROLL_ORIGIN,
		wrap_reverse_row_ltr_visible = FLEX_SCROLL_ORIGIN,
		wrap_reverse_row_reverse_ltr_visible = FLEX_SCROLL_ORIGIN,
	},
}

return table.freeze({
	cases = skips,
	scrollSizes = scrollSizes,
	unsupported = UNSUPPORTED,
})
