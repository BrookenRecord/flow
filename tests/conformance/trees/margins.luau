--- Trees for Flow's own conformance suite of used margins, which `lute run recordChrome` lays out in Chrome: those of
--- absolutely positioned boxes between insets, `auto` margins at the end of each axis of a flex container, and negative
--- margins that take more than the content has.

const harness = require("../harness")

type Style = { read [string]: unknown }
type Named = { read name: string, read style: Style }

const VIEWPORT = { width = 400, height = 400 }

const trees: { harness.Tree } = {}

--- Adds trees with a box in a container of 100 by 60, for both directions.
const function add(name: string, container: Style, box: Style)
	for _, direction in { "ltr", "rtl" } do
		const style: { [string]: unknown } = { direction = direction, width = 100, height = 60 }
		for property, value in container do
			style[property] = value
		end
		const input: harness.Input = { style = style, children = { { style = box } } }
		table.insert(trees, {
			name = `{name}_{direction}`,
			viewport = VIEWPORT,
			input = { style = { width = 200, height = 200 }, children = { input } },
		})
	end
end

--- The margins of an absolute box of the given size with all of its insets set.
const function addAbsolute(name: string, width: number, height: number, margins: Style)
	const style: { [string]: unknown } =
		{ position = "absolute", left = 2, right = 4, top = 3, bottom = 7, width = width, height = height }
	for property, value in margins do
		style[property] = value
	end
	add(`absolute_{name}`, { position = "relative" }, style)
end

const AUTO: Style = { margin = "auto" }
addAbsolute("fixed", 20, 10, { marginLeft = 5, marginRight = 9, marginTop = 6, marginBottom = 8 })
addAbsolute("auto", 20, 10, AUTO)
addAbsolute("auto_start", 20, 10, { marginLeft = "auto", marginRight = 9, marginTop = "auto", marginBottom = 8 })
addAbsolute("auto_end", 20, 10, { marginLeft = 5, marginRight = "auto", marginTop = 6, marginBottom = "auto" })
-- The room is negative here, which the two axes share out differently.
addAbsolute("auto_overflow", 120, 80, AUTO)

const ENDS: { Named } = {
	{ name = "right", style = { marginLeft = 5, marginRight = "auto" } },
	{ name = "bottom", style = { marginTop = 6, marginBottom = "auto" } },
	{ name = "both", style = { margin = "auto" } },
}
for _, flexDirection in { "row", "column" } do
	for _, ends in ENDS do
		const style: { [string]: unknown } = { width = 20, height = 10 }
		for property, value in ends.style do
			style[property] = value
		end
		add(`{flexDirection}_auto_{ends.name}`, { flexDirection = flexDirection }, style)
	end
end

-- The content is no smaller than nothing, so the scrollbars and the padding keep their room.
for _, flexDirection in { "row", "column" } do
	for _, flexWrap in { "nowrap", "wrap" } do
		const style: Style = {
			flexDirection = flexDirection,
			flexWrap = flexWrap,
			overflow = "scroll",
			scrollbarWidth = 15,
			padding = 3,
			maxHeight = 60,
		}
		const item: Style = { width = 20, height = 20, flexShrink = 0, marginRight = -30, marginBottom = -30 }
		table.insert(trees, {
			name = `negative_{flexDirection}_{flexWrap}`,
			viewport = VIEWPORT,
			input = {
				style = { width = 200, height = 200, alignItems = "flex-start" },
				children = { { style = style, children = { { style = item } } } },
			},
		})
	end
end

return trees
