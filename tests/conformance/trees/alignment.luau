--- Trees for Flow's own conformance suite of alignment without room, which `lute run recordChrome` lays out in Chrome: the
--- items and absolute boxes that are larger than the space they are aligned in.

const harness = require("../harness")

type Style = { read [string]: unknown }

const VIEWPORT = { width = 400, height = 400 }

const trees: { harness.Tree } = {}

--- Adds a tree with a container of 50 by 40 in the middle of a larger one. It clips what overflows it, because Chrome
--- finds the scroll origin of a reversed container only in one that does.
const function add(name: string, container: Style, children: { harness.Input }, root: Style?)
	const style: { [string]: unknown } =
		{ width = 50, height = 40, marginLeft = 60, marginTop = 70, overflow = "hidden" }
	for property, value in container do
		style[property] = value
	end
	const rootStyle: { [string]: unknown } = { width = 200, height = 200, alignItems = "flex-start" }
	for property, value in root or {} do
		rootStyle[property] = value
	end
	table.insert(trees, {
		name = (string.gsub(name, "[- ]", "_")),
		viewport = VIEWPORT,
		input = { style = rootStyle, children = { { style = style, children = children } } },
	})
end

-- Two items that do not fit, in both directions of each axis.
for _, justifyContent in { "space-between", "space-around", "safe flex-end" } do
	for _, direction in { "row", "row-reverse", "column", "column-reverse" } do
		const item: Style = { width = 35, height = 35, flexShrink = 0 }
		add(
			`items_{justifyContent}_{direction}`,
			{ flexDirection = direction, justifyContent = justifyContent },
			{ { style = item }, { style = item } }
		)
	end
end

-- The static position of an absolute box that is larger than its parent, along the main axis.
for _, justifyContent in { "space-between", "space-around", "space-evenly", "safe flex-end" } do
	for _, direction in { "row", "row-reverse", "column-reverse" } do
		add(
			`static_{justifyContent}_{direction}`,
			{ position = "relative", flexDirection = direction, justifyContent = justifyContent },
			{ { style = { position = "absolute", width = 80, height = 60 } } }
		)
	end
end

-- The same along the cross axis, with the parent and with the root as the containing block. `alignItems` counts as the
-- box's own `alignSelf` does.
for _, containing in { "parent", "root" } do
	const isParent = containing == "parent"
	const container: Style = if isParent then { position = "relative" } else {}
	const root: Style = if isParent then {} else { position = "relative" }
	for _, alignment in { "flex-end", "safe flex-end", "safe center" } do
		add(
			`static_self_{alignment}_{containing}`,
			container,
			{ { style = { position = "absolute", width = 20, height = 60, alignSelf = alignment } } },
			root
		)
	end
	add(
		`static_items_safe_flex_end_{containing}`,
		{ position = container.position, alignItems = "safe flex-end" },
		{ { style = { position = "absolute", width = 20, height = 60 } } },
		root
	)
end

return trees
