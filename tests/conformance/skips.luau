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
-- CSS Sizing 4, 4.3: the automatic minimum size is the min-content size, capped by the maximum size of the same axis alone,
-- so a maximum height does not limit it. Gecko does the same, but gives an item inside with only an aspect ratio and
-- padding no width in the content width of the box, where Chrome and Flow give it the width that its padding has through
-- the ratio. So Flow's box is 70 wide, Gecko's 68, and Chrome's and WebKit's 60. An item with a base size of zero grows into
-- the last pixels in Flow alone. In the browsers it has no width, so its height does not count in the scroll size of the
-- root.
-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-minimum
const RATIO_CONTENT_WIDTH = "Flow follows CSS Sizing 4, 4.3, as Gecko does, and lets the content of a box with an aspect "
	.. "ratio make it wider than its maximum height allows, while Chrome 156 and WebKit do not. That content includes the "
	.. "width that padding gives an item through its ratio, as in Chrome, which Gecko leaves out"
-- CSS Sizing 4, 4.4: a definite minimum or maximum height passes through the aspect ratio to the limits of the width, which
-- CSS Flexbox 1, 9.4, step 11, keeps a stretched width within.
-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-size-transfers https://www.w3.org/TR/css-flexbox-1/#algo-stretch
const RATIO_STRETCHED_WIDTH = "Flow follows CSS Sizing 4, 4.4, as WebKit and Gecko do, and passes the minimum and maximum "
	.. "height of an item through its aspect ratio to the width that it stretches to, while Chrome 156 does not"
-- The same section makes no exception for an item that is taller than its minimum height.
const RATIO_STRETCHED_GROWN = "Flow follows CSS Sizing 4, 4.4, as Gecko does, and passes the minimum height of an item "
	.. "that is taller through its aspect ratio to the width that it stretches to. Chrome 156 passes nothing, and WebKit "
	.. "the height that the item has"
-- CSS Box Alignment 3 and CSS Flexbox 1, 4.1: the static position of an absolute child is where it would be as the sole
-- item, so `safe` in `justify-content` keeps one that overflows at the start. WebKit does the same, and Gecko does not.
-- https://www.w3.org/TR/css-align-3/#overflow-values https://www.w3.org/TR/css-flexbox-1/#abspos-items
const STATIC_SAFE = "Flow follows CSS Box Alignment 3, as WebKit does, and honours safe in justify-content for a static "
	.. "position, while Chrome 156 and Gecko ignore it"
-- The same specification lets `safe` in `align-items` count for the children whose `align-self` is `auto`.
-- https://www.w3.org/TR/css-align-3/#align-items-property
const STATIC_SAFE_ITEMS = "Flow follows CSS Box Alignment 3, as WebKit and Gecko do, and honours safe in align-items for "
	.. "a static position, while Chrome 156 honours it only in align-self"
-- CSS Box Alignment 3, 5.3: a scroll container can be scrolled up to content that its alignment places above the top.
-- https://www.w3.org/TR/css-align-3/#overflow-scroll-position
const UNSAFE_SCROLL_AREA = "Flow scrolls every box from the top, as Gecko does, and leaves out content that an unsafe "
	.. "alignment moves above it, while Chrome 156 follows CSS Box Alignment 3, 5.3, and counts it"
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
-- A height from a width of 40 and an aspect ratio of 3 is not a whole number of units. Chrome floors it, and lays out the
-- text in the width that comes back from it, which is less than 40.
const TRUNCATED_TEXT = "Needs Chrome's flooring of each derived size to its unit, which leaves text less room than it "
	.. "asked for, so that it wraps. WebKit and Gecko do not wrap it"
-- See `src/compute/round.luau`. Flow rounds boxes to whole pixels, which browsers do not.
const SCROLL_ROUNDING = "Flow rounds the edges of the scrollable area as those of boxes, so that it ends where a rounded "
	.. "box does, while Chrome 156, WebKit and Gecko all round its size"
-- CSS Overflow 3 puts the scroll origin of a flex container at its main-start cross-start corner, which the flex
-- direction and `wrap-reverse` decide: https://www.w3.org/TR/css-overflow-3/#scroll-origin. Chrome 156 does so in
-- scroll containers, but counts the overflow of other boxes from the corner that `direction` alone gives. Flow follows
-- the specification in every box. See `scrollEdges` in `src/compute/content.luau`.
const FLEX_SCROLL_ORIGIN = "Flow follows CSS Overflow 3 and counts the overflow of every flex container from its "
	.. "main-start cross-start corner, while Chrome 156 uses only direction in boxes that are not scroll containers"
-- CSS Overflow 3, 2.2: the scrollable overflow area takes in the margin areas of flex items. Gecko counts them in every
-- box, and Chrome 156 and WebKit only in scroll containers. Flow follows the specification in every box. See
-- `scrollableOverflow` in `src/compute/flexbox.luau`. https://www.w3.org/TR/css-overflow-3/#scrollable
const FLEX_MARGIN_AREA = "Flow follows CSS Overflow 3, as Gecko does, and counts the margin area of flex items in every "
	.. "box, while Chrome 156 and WebKit do so only in scroll containers"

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

		aspect_ratio_flex_column_stretch_fill_max_width = RATIO_STRETCHED_WIDTH,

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
	random = {
		["base/1/14 399fed2c"] = WRAPPED_COLUMN_WIDTH,
		["column/1/3 f00f6886"] = WRAPPED_COLUMN_WIDTH,
		["ratio/1/20 4ba16008"] = RATIO_CONTENT_WIDTH,
		["ratio/1/33 0dc925d1"] = RATIO_PADDING_BASE,
		["mixed/1/46 3c06997b"] = RATIO_STRETCHED_WIDTH,
		["abs/1/51 cfa90092"] = STATIC_SAFE_AREA,
		["mixed/1/55 1a7e73ef"] = STATIC_SAFE,
	},
	ratioItems = {
		grow_from_border = RATIO_PADDING_BASE,
		stretched_width_grown = RATIO_STRETCHED_GROWN,
		stretched_width_maximum_above_height = RATIO_STRETCHED_WIDTH,
		stretched_width_maximum_below_padding = RATIO_STRETCHED_WIDTH,
		stretched_width_maximum_height = RATIO_STRETCHED_WIDTH,
		stretched_width_minimum_above_height = RATIO_STRETCHED_WIDTH,
		stretched_width_minimum_height = RATIO_STRETCHED_WIDTH,
	},
}

--- Cases whose scroll sizes alone are known to differ from Chrome's, in the same form. The harness compares everything
--- else about them as usual.
const scrollSizes: { [string]: { [string]: string } } = {
	aspectRatio = {
		random_65_1 = FLEX_SCROLL_ORIGIN,
		random_872_1 = FLEX_SCROLL_ORIGIN,
		random_980_1 = FLEX_SCROLL_ORIGIN,
		random_1117_2 = FLEX_SCROLL_ORIGIN,
		random_1559_1 = FLEX_SCROLL_ORIGIN,
		random_1977_1 = FLEX_SCROLL_ORIGIN,
		random_2024_1 = FLEX_SCROLL_ORIGIN,
		random_3251_1 = FLEX_SCROLL_ORIGIN,
		random_3884_1 = FLEX_SCROLL_ORIGIN,
	},
	balance = {
		line_count_cross_space_wrap_reverse_balance = FLEX_SCROLL_ORIGIN,
	},
	textAlignment = {
		scroll_container_unsafe_center = UNSAFE_SCROLL_AREA,
	},
	random = {
		["simple/1/7 14d9afd3"] = FLEX_SCROLL_ORIGIN,
		["simple/1/14 5abc0b7d"] = FLEX_SCROLL_ORIGIN,
		["simple/1/18 a9d70cba"] = FLEX_SCROLL_ORIGIN,
		["simple/1/33 22fd643a"] = FLEX_SCROLL_ORIGIN,
		["simple/1/35 3861f50b"] = FLEX_SCROLL_ORIGIN,
		["simple/1/36 47fce156"] = FLEX_SCROLL_ORIGIN,
		["simple/1/37 56e01650"] = FLEX_SCROLL_ORIGIN,
		["simple/1/38 6202ae89"] = FLEX_SCROLL_ORIGIN,
		["simple/1/54 d941406e"] = SCROLL_ROUNDING,
		["base/1/2 bcdefb58"] = FLEX_SCROLL_ORIGIN,
		["base/1/4 bf25c4ab"] = FLEX_MARGIN_AREA,
		["base/1/5 9d04ff6f"] = FLEX_MARGIN_AREA,
		["base/1/11 1b757f87"] = FLEX_SCROLL_ORIGIN,
		["base/1/13 fd9b2d96"] = FLEX_SCROLL_ORIGIN,
		["base/1/17 8a64c261"] = FLEX_SCROLL_ORIGIN,
		["base/1/18 dbe93b6c"] = FLEX_SCROLL_ORIGIN,
		["base/1/22 15883649"] = FLEX_SCROLL_ORIGIN,
		["base/1/25 14154a3f"] = FLEX_SCROLL_ORIGIN,
		["base/1/34 affeb7b0"] = FLEX_SCROLL_ORIGIN,
		["base/1/35 cba7ea51"] = FLEX_SCROLL_ORIGIN,
		["base/1/36 737a9044"] = FLEX_SCROLL_ORIGIN,
		["base/1/39 ec6bddf3"] = FLEX_SCROLL_ORIGIN,
		["base/1/49 6bd1f213"] = SCROLL_ROUNDING,
		["base/1/53 3c255390"] = FLEX_SCROLL_ORIGIN,
		["base/1/54 17d54617"] = FLEX_MARGIN_AREA,
		["base/1/55 f88665ff"] = FLEX_SCROLL_ORIGIN,
		["base/1/56 5a42e80e"] = FLEX_SCROLL_ORIGIN,
		["wrap/1/1 a0fe2578"] = FLEX_SCROLL_ORIGIN,
		["wrap/1/4 99650b19"] = FLEX_SCROLL_ORIGIN,
		["wrap/1/8 db09cea6"] = FLEX_SCROLL_ORIGIN,
		["wrap/1/15 d27707e7"] = FLEX_SCROLL_ORIGIN,
		["wrap/1/18 329a5f79"] = FLEX_MARGIN_AREA,
		["wrap/1/19 3cdac6e0"] = FLEX_SCROLL_ORIGIN,
		["wrap/1/20 a59d77c2"] = FLEX_MARGIN_AREA,
		["wrap/1/31 1d6c073e"] = FLEX_SCROLL_ORIGIN,
		["wrap/1/35 58c475e2"] = FLEX_SCROLL_ORIGIN,
		["wrap/1/44 742196e9"] = FLEX_SCROLL_ORIGIN,
		["wrap/1/45 223acdee"] = FLEX_SCROLL_ORIGIN,
		["wrap/1/52 5ad96e94"] = FLEX_SCROLL_ORIGIN,
		["column/1/6 b703dcb0"] = FLEX_SCROLL_ORIGIN,
		["column/1/20 fa04ea3a"] = FLEX_SCROLL_ORIGIN,
		["column/1/29 bddc9879"] = SCROLL_ROUNDING,
		["column/1/32 8c4e40cf"] = FLEX_SCROLL_ORIGIN,
		["column/1/38 6cc2e90b"] = FLEX_SCROLL_ORIGIN,
		["column/1/41 4579c43b"] = FLEX_SCROLL_ORIGIN,
		["column/1/56 57c5afa7"] = FLEX_SCROLL_ORIGIN,
		["baseline/1/6 61fab4e8"] = SCROLL_ROUNDING,
		["baseline/1/16 2bf02db4"] = FLEX_MARGIN_AREA,
		["baseline/1/20 daf10e54"] = FLEX_SCROLL_ORIGIN,
		["baseline/1/24 1e4ff690"] = FLEX_SCROLL_ORIGIN,
		["baseline/1/31 509e151c"] = SCROLL_ROUNDING,
		["baseline/1/46 8295eb2f"] = FLEX_MARGIN_AREA,
		["baseline/1/50 06c560f8"] = FLEX_SCROLL_ORIGIN,
		["baseline/1/54 5c1c9be7"] = FLEX_SCROLL_ORIGIN,
		["baseline/1/55 db385561"] = FLEX_SCROLL_ORIGIN,
		["keywords/1/7 e93749b3"] = FLEX_MARGIN_AREA,
		["keywords/1/16 dac4d595"] = FLEX_SCROLL_ORIGIN,
		["keywords/1/22 b7d48c80"] = FLEX_SCROLL_ORIGIN,
		["keywords/1/29 9c47c8e7"] = FLEX_SCROLL_ORIGIN,
		["keywords/1/48 0f997c40"] = FLEX_SCROLL_ORIGIN,
		["keywords/1/55 5538711b"] = FLEX_SCROLL_ORIGIN,
		["ratio/1/16 3541e46c"] = SCROLL_ROUNDING,
		["ratio/1/25 369bec8b"] = SCROLL_ROUNDING,
		["ratio/1/27 135fd399"] = FLEX_SCROLL_ORIGIN,
		["ratio/1/29 1fcdadd6"] = FLEX_MARGIN_AREA,
		["ratio/1/30 49da1519"] = FLEX_SCROLL_ORIGIN,
		["ratio/1/36 cfc70243"] = FLEX_SCROLL_ORIGIN,
		["ratio/1/37 5ebdba81"] = FLEX_SCROLL_ORIGIN,
		["ratio/1/42 f953b693"] = FLEX_SCROLL_ORIGIN,
		["ratio/1/48 fc9181f7"] = FLEX_SCROLL_ORIGIN,
		["ratio/1/49 818383bc"] = FLEX_SCROLL_ORIGIN,
		["ratio/1/51 50904cc2"] = FLEX_SCROLL_ORIGIN,
		["ratio/1/54 8545fa33"] = FLEX_MARGIN_AREA,
		["ratio/1/55 6340fb29"] = FLEX_SCROLL_ORIGIN,
		["abs/1/12 aeb135db"] = FLEX_SCROLL_ORIGIN,
		["abs/1/14 fc4defd8"] = FLEX_SCROLL_ORIGIN,
		["abs/1/16 108398e7"] = FLEX_SCROLL_ORIGIN,
		["abs/1/17 2143768e"] = FLEX_SCROLL_ORIGIN,
		["abs/1/20 0111dc08"] = FLEX_SCROLL_ORIGIN,
		["abs/1/22 9dd1c6be"] = FLEX_SCROLL_ORIGIN,
		["abs/1/29 6aca2e91"] = SCROLL_ROUNDING,
		["abs/1/33 bc945b1c"] = FLEX_SCROLL_ORIGIN,
		["abs/1/34 cb761cbe"] = SCROLL_ROUNDING,
		["abs/1/36 15184048"] = FLEX_SCROLL_ORIGIN,
		["abs/1/39 c14b4f5e"] = FLEX_SCROLL_ORIGIN,
		["abs/1/41 8150345d"] = FLEX_SCROLL_ORIGIN,
		["abs/1/42 745b4bb8"] = FLEX_SCROLL_ORIGIN,
		["abs/1/54 20739f99"] = FLEX_SCROLL_ORIGIN,
		["mixed/1/2 bec42069"] = FLEX_SCROLL_ORIGIN,
		["mixed/1/9 8ff812c8"] = TRUNCATED_TEXT,
		["mixed/1/13 b2204dd8"] = FLEX_SCROLL_ORIGIN,
		["mixed/1/17 31d6ddec"] = FLEX_SCROLL_ORIGIN,
		["mixed/1/28 965de159"] = FLEX_SCROLL_ORIGIN,
		["mixed/1/31 8769e5ac"] = SCROLL_ROUNDING,
		["mixed/1/35 34d2f94c"] = FLEX_SCROLL_ORIGIN,
		["mixed/1/39 c86de682"] = FLEX_SCROLL_ORIGIN,
		["mixed/1/43 c219e0e1"] = FLEX_SCROLL_ORIGIN,
		["mixed/1/47 9e918daa"] = FLEX_SCROLL_ORIGIN,
		["mixed/1/51 91b927ca"] = FLEX_SCROLL_ORIGIN,
		["mixed/1/54 1247d6d5"] = FLEX_SCROLL_ORIGIN,
	},
	scroll = {
		column_reverse_visible = FLEX_SCROLL_ORIGIN,
		empty_item_margin_visible = FLEX_MARGIN_AREA,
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
