--- Cases that Flow is known to fail, by suite, and what each one needs. Never add a case to hide a wrong result.

const FLEX_CHILD = "Needs flexbox: the root is a flex container with a growing child"

const skips: { [string]: { [string]: string } } = {
	leaf = {
		leaf_overflow_scrollbars_overridden_by_available_space__border_box_ltr = FLEX_CHILD,
		leaf_overflow_scrollbars_overridden_by_available_space__border_box_rtl = FLEX_CHILD,
		leaf_overflow_scrollbars_overridden_by_available_space__content_box_ltr = FLEX_CHILD,
		leaf_overflow_scrollbars_overridden_by_available_space__content_box_rtl = FLEX_CHILD,
	},
}

return skips
