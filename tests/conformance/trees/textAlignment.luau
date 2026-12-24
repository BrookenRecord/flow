--- Trees for Flow's own conformance suite of `alignContent` on text, which `lute run recordChrome` lays out in Chrome. Text
--- is laid out as a block, which `alignContent` moves up or down in its box. No recorded size shows that, but the baseline
--- of the text moves along, and with it the empty box before it. Chrome, WebKit and Gecko agree on these trees, unless a
--- comment says otherwise.

const harness = require("../harness")

type Style = { read [string]: unknown }

const trees: { harness.Tree } = {}

--- Adds a row of an empty box and a text of 10 by 10 pixels, aligned by their baselines.
const function add(name: string, style: Style, words: string?, row: Style?)
	const rowStyle: { [string]: unknown } = { width = 200, alignItems = "baseline" }
	for property, value in row or {} do
		rowStyle[property] = value
	end
	table.insert(trees, {
		name = (string.gsub(name, "[- ]", "_")),
		viewport = { width = 400, height = 400 },
		input = {
			style = rowStyle,
			children = { { style = { width = 5 } }, { style = style, text = words or "H" } },
		},
	})
end

const ALIGNMENTS =
	{ "stretch", "start", "center", "end", "flex-end", "space-between", "space-around", "space-evenly", "safe end" }

for _, alignContent in ALIGNMENTS do
	add(`room_{alignContent}`, { height = 50, alignContent = alignContent })
	add(`no_room_{alignContent}`, { height = 4, alignContent = alignContent })
end

-- Without room, `unsafe` moves text above the top. WebKit counts the part up there in the scroll size, also in
-- `maximum_height` below.
for _, alignContent in { "unsafe center", "unsafe end" } do
	add(`room_{alignContent}`, { height = 50, alignContent = alignContent })
	add(`no_room_{alignContent}`, { height = 4, alignContent = alignContent })
end

-- Scroll containers. In the one without room, WebKit moves the text above the top. It also leaves baselines outside the
-- box where they are, and Gecko's scrollbar here takes no room. In the last, Chrome alone can be scrolled up to the part
-- above the top, and counts it.
add("scroll_container_with_room", { height = 40, overflow = "hidden", alignContent = "center" })
add("scroll_container_with_scrollbar", {
	width = 60,
	height = 60,
	overflow = "scroll",
	scrollbarWidth = 15,
	alignContent = "end",
})
add("scroll_container_without_room", { height = 9, overflow = "hidden", alignContent = "end" })
add("scroll_container_unsafe_center", { height = 4, overflow = "hidden", alignContent = "unsafe center" })

-- The room is that inside padding and border, in the height that the box ends up with.
add("padding_and_border", { height = 60, paddingTop = 3, paddingBottom = 6, borderTop = 1, alignContent = "center" })
add("padding_without_room", { height = 14, paddingTop = 3, paddingBottom = 6, borderTop = 1, alignContent = "end" })
add("content_box", { height = 30, padding = 5, boxSizing = "content-box", alignContent = "end" })
add("minimum_height", { minHeight = 34, alignContent = "center" })
add("maximum_height", { maxHeight = 6, alignContent = "unsafe center" })
add("height_from_ratio", { aspectRatio = 0.5, alignContent = "center" })
add("percentage_height", { height = "50%", alignContent = "end" }, nil, { height = 100 })
add("percentage_of_unknown_height", { height = "50%", alignContent = "end" })
add("two_lines", { width = 20, height = 46, alignContent = "center" }, "HH HH")

--- Adds a container around a text, whose scroll size shows how much of the text sticks out of it.
const function addAround(name: string, container: Style, text: harness.Input, isNested: boolean?)
	const outer: harness.Input = { style = container, children = { text } }
	table.insert(trees, {
		name = name,
		viewport = { width = 400, height = 400 },
		input = if isNested then { style = { width = 60, height = 60 }, children = { outer } } else outer,
	})
end

-- Text above the top of its box counts in the boxes around it, unless its box clips it.
const ABOVE: Style = { width = 20, height = 0, alignContent = "unsafe end" }
const TALL: Style = { width = 30, height = 30, flexShrink = 0, alignContent = "unsafe end" }
const LINES = "HHH HHH HHH HHH HHH HHH"
const PLAIN: Style = { width = 60, height = 60, alignItems = "flex-start" }
addAround("above_the_top", PLAIN, { style = ABOVE, text = "HHHHHHHHH" })
addAround("above_the_top_rtl", { width = 60, height = 60, alignItems = "flex-start", direction = "rtl" }, {
	style = { width = 20, height = 0, alignContent = "unsafe end", direction = "rtl" },
	text = "HHHHHHHHH",
}, true)
addAround("above_the_top_nested", PLAIN, { style = ABOVE, text = "HHHHHHHHH" }, true)
addAround("above_the_top_absolute", { width = 60, height = 60, position = "relative" }, {
	style = { position = "absolute", left = 0, top = 0, width = 20, height = 0, alignContent = "unsafe end" },
	text = "HHHHHHHHH",
})
addAround("above_the_top_clip", PLAIN, {
	style = { width = 20, height = 0, alignContent = "unsafe end", overflow = "clip" },
	text = "HHHHHHHHH",
})
addAround("above_the_top_padding", PLAIN, {
	style = { width = 20, paddingTop = 4, borderTop = 2, height = 6, alignContent = "unsafe end" },
	text = "HHHHHHHHH",
})
addAround(
	"above_the_top_column_reverse",
	{ width = 60, height = 40, flexDirection = "column-reverse", overflow = "hidden" },
	{ style = TALL, text = LINES }
)
addAround(
	"above_the_top_wrap_reverse",
	{ width = 60, height = 40, flexWrap = "wrap-reverse", overflow = "hidden" },
	{ style = TALL, text = LINES }
)

return trees
