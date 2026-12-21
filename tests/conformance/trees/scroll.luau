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

-- What sticks out before the side that a box is scrolled from does not count. For a scroll container that is where its
-- first item is placed, and for other boxes the side where lines start.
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
