--- Trees for Flow's own conformance suite of scroll sizes, which `lute run recordChrome` lays out in Chrome. Text is laid
--- out as a block, and every other node as a flex container. Each tree has something stick out of a box of 50 by 20, in
--- one of the ways that decide what counts towards `scrollWidth` and `scrollHeight`.

const harness = require("../harness")

type Style = { [string]: unknown }

const VIEWPORT = { width = 400, height = 400 }

--- A box that does not shrink, so that it sticks out of its parent.
const function rigid(width: number, height: number, extra: Style?): harness.Input
	const style: Style = { width = width, height = height, flexShrink = 0 }
	for property, value in extra or {} do
		style[property] = value
	end
	return { style = style }
end

--- A container of 50 by 20, with more style.
const function box(extra: Style, children: { harness.Input }): harness.Input
	const style: Style = { width = 50, height = 20 }
	for property, value in extra do
		style[property] = value
	end
	return { style = style, children = children }
end

const trees: { harness.Tree } = {}

--- Adds a tree whose root holds `input`, so that the box can also be right-to-left and have margins.
const function add(name: string, input: harness.Input)
	const root: harness.Input =
		{ style = { width = 200, height = 200, alignItems = "flex-start" }, children = { input } }
	table.insert(trees, { name = name, viewport = VIEWPORT, input = root })
end

-- Only a scroll container can be scrolled to the padding after its content.
for _, overflow in { "visible", "clip", "hidden", "scroll" } do
	add(`padding_{overflow}`, box({ overflow = overflow, scrollbarWidth = 15, padding = 5 }, { rigid(80, 30) }))
end

-- Borders and scrollbars are outside the area that is scrolled, and a vertical scrollbar is on the left in a right-to-left
-- box.
for _, direction in { "ltr", "rtl" } do
	add(
		`border_scrollbar_{direction}`,
		box(
			{ direction = direction, overflow = "scroll", scrollbarWidth = 15, border = 3, padding = 2, height = 40 },
			{ rigid(80, 10) }
		)
	)
end

-- What sticks out before the side that a box is scrolled from does not count: where its content starts. Chrome takes
-- that side from `direction` alone in boxes that are not scroll containers, and Flow from the flex direction too.
for _, overflow in { "visible", "hidden" } do
	add(
		`negative_margins_{overflow}`,
		box({ overflow = overflow }, { rigid(30, 10, { marginLeft = -20, marginTop = -5 }) })
	)
	add(`rtl_{overflow}`, box({ overflow = overflow, direction = "rtl", padding = 5 }, { rigid(80, 10) }))
	add(`row_reverse_{overflow}`, box({ overflow = overflow, flexDirection = "row-reverse" }, { rigid(80, 10) }))
	add(`column_reverse_{overflow}`, box({ overflow = overflow, flexDirection = "column-reverse" }, { rigid(10, 80) }))
	add(
		`row_reverse_rtl_{overflow}`,
		box({ overflow = overflow, flexDirection = "row-reverse", direction = "rtl" }, { rigid(80, 10) })
	)
end

-- `wrap-reverse` moves the cross-start, which a scroll container is scrolled from, to the other side.
for _, overflow in { "visible", "hidden" } do
	for _, case in
		{
			{ "row", "ltr" },
			{ "column", "ltr" },
			{ "column", "rtl" },
			{ "row-reverse", "ltr" },
			{ "column-reverse", "rtl" },
		}
	do
		const direction, textDirection = case[1], case[2]
		add(
			`wrap_reverse_{string.gsub(direction, "-", "_")}_{textDirection}_{overflow}`,
			box(
				{ overflow = overflow, flexWrap = "wrap-reverse", flexDirection = direction, direction = textDirection },
				{ rigid(80, 60) }
			)
		)
	end
end

-- An item that sticks out before the corner that a scroll container is scrolled from counts from the corner on.
for _, overflow in { "hidden", "scroll" } do
	add(
		`before_corner_left_{overflow}`,
		box({ overflow = overflow, scrollbarWidth = 15 }, { rigid(30, 30, { marginLeft = -40 }) })
	)
	add(
		`before_corner_row_reverse_{overflow}`,
		box(
			{ overflow = overflow, scrollbarWidth = 15, flexDirection = "row-reverse" },
			{ rigid(30, 30, { marginRight = -40 }) }
		)
	)
	add(
		`before_corner_wrap_reverse_{overflow}`,
		box(
			{ overflow = overflow, scrollbarWidth = 15, flexWrap = "wrap-reverse" },
			{ rigid(80, 10, { marginBottom = -30 }) }
		)
	)
end

-- A vertical scrollbar on the left of a right-to-left box takes no more room there than the box has inside its border.
-- That moves the padding box that absolutely positioned boxes are placed in.
for _, insets in { { left = 0 }, { right = 0 }, {} } :: { { [string]: number } } do
	const style: Style = { position = "absolute", width = 30, height = 5 }
	local name = "static"
	for side, value in insets do
		style[side] = value
		style.top = 0
		name = side
	end
	add(
		`narrow_rtl_scrollbar_{name}`,
		box({
			position = "relative",
			overflow = "scroll",
			scrollbarWidth = 15,
			direction = "rtl",
			width = 10,
			height = 40,
		}, { { style = style } })
	)
end

-- An empty item counts in a scroll container, with its margins, and in no other box. It counts there only if the container
-- and the margin areas together have an area. Gecko does not count it at all.
for _, overflow in { "visible", "hidden" } do
	add(`empty_item_{overflow}`, box({ overflow = overflow, alignItems = "flex-start" }, { rigid(80, 0) }))
	add(
		`empty_item_margin_{overflow}`,
		box({ overflow = overflow, alignItems = "flex-start" }, { rigid(80, 0, { marginBottom = 30 }) })
	)
end

const EMPTY = { overflow = "hidden", width = 0, height = 40, alignItems = "flex-start" }
add("empty_item_no_width", box(EMPTY, { rigid(0, 60) }))
add("empty_item_no_height", box({ overflow = "hidden", height = "auto" }, { rigid(120, 0) }))
for _, style in { { direction = "rtl" }, { flexDirection = "column-reverse" } } :: { Style } do
	const reversed = table.clone(EMPTY) :: Style
	for property, value in style do
		reversed[property] = value
	end
	add(`empty_item_no_width_{if style.direction then "rtl" else "column_reverse"}`, box(reversed, { rigid(0, 60) }))
end
add(
	"empty_item_no_width_wrap_reverse_rtl",
	box({
		overflow = "hidden",
		direction = "rtl",
		flexWrap = "wrap-reverse",
		width = 0,
		height = 40,
	}, { rigid(0, 60) })
)
for _, flexDirection in { "row", "column-reverse" } do
	const flat =
		{ overflow = "hidden", width = 40, height = 0, alignItems = "flex-start", flexDirection = flexDirection }
	const name = string.gsub(flexDirection, "-", "_")
	add(`empty_item_wide_{name}`, box(flat, { rigid(60, 0) }))
	add(`empty_item_tall_{name}`, box(flat, { rigid(0, 20) }))
	add(`empty_items_wide_and_tall_{name}`, box(flat, { rigid(60, 0), rigid(0, 20) }))
end
add("empty_item_inset_static", box({ overflow = "hidden" }, { rigid(0, 10, { left = -80, top = -40 }) }))
add("empty_item_no_width_margin", box(EMPTY, { rigid(0, 60, { marginRight = 5 }) }))
add("empty_item_no_width_margin_left", box(EMPTY, { rigid(0, 60, { marginLeft = -5, marginRight = 5 }) }))

-- What sticks out of an empty item before the corner that a scroll container is scrolled from does not count.
const function emptyItem(style: Style, child: harness.Input): harness.Input
	return { style = style, children = { child } }
end
const CLIPPED = { overflow = "hidden", width = 40, height = 40, alignItems = "flex-start" }
add(
	"empty_item_content_left",
	box(CLIPPED, { emptyItem({ width = 0, height = 60 }, rigid(10, 70, { marginLeft = -10 })) })
)
add(
	"empty_item_content_above",
	box(CLIPPED, { emptyItem({ width = 60, height = 0, flexShrink = 0 }, rigid(70, 10, { marginTop = -10 })) })
)
add(
	"empty_item_content_right_rtl",
	box({ overflow = "hidden", direction = "rtl", width = 40, height = 40 }, {
		emptyItem({ width = 0, height = 60 }, rigid(10, 70, { marginRight = -10 })),
	})
)

add(
	"empty_item_content_above_corner_column_reverse",
	box({ overflow = "hidden", width = 20, height = 40, flexDirection = "column-reverse", alignItems = "flex-start" }, {
		emptyItem({ width = 5, height = 0, flexShrink = 0, marginBottom = 10 }, rigid(70, 10)),
	})
)

-- An absolutely positioned box counts in its containing block, and not in the boxes between.
for _, direction in { "ltr", "rtl" } do
	add(
		`absolute_{direction}`,
		box({ position = "relative", direction = direction }, {
			{ style = { position = "absolute", left = 30, top = 10, width = 40, height = 30 } },
			{ style = { position = "absolute", right = 30, top = -10, width = 40, height = 10 } },
			{
				style = { width = 30, height = 10 },
				children = { { style = { position = "absolute", left = 60, top = 15, width = 40, height = 10 } } },
			},
		})
	)
end

-- What sticks out of a child counts in its parent too, unless the child is a scroll container.
for _, overflow in { "visible", "clip", "hidden" } do
	add(`nested_{overflow}`, box({}, { box({ width = 30, height = 10, overflow = overflow }, { rigid(90, 5) }) }))
end

-- Text that does not fit sticks out of its block, and after the padding where lines start.
add("text", box({ height = "auto" }, { { style = { width = 30, padding = 3 }, text = "HHHHHH" } }))
add(
	"text_rtl",
	box(
		{ height = "auto" },
		{ { style = { width = 30, padding = 3, direction = "rtl", overflow = "hidden" }, text = "HHHHHH" } }
	)
)

-- Edges that are not whole pixels.
add(
	"fractions",
	box({ position = "relative", width = 50.25, height = 20.5, marginLeft = 0.375, marginTop = 0.25 }, {
		rigid(80.375, 10),
		{ style = { position = "absolute", left = 30.25, top = 10.125, width = 40.5, height = 30.75 } },
	})
)

return trees
