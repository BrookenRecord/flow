--- Trees for Flow's own conformance suite of `order`, which `lute run recordChrome` lays out in Chrome. Text is laid out
--- as a block, and every other node as a flex container. The items of most trees have sizes that tell them apart, and
--- orders that put them in another order than that of the children.

const harness = require("../harness")

type Style = { [string]: unknown }

const VIEWPORT = { width = 400, height = 400 }

const trees: { harness.Tree } = {}

const function add(name: string, input: harness.Input)
	table.insert(trees, { name = name, viewport = VIEWPORT, input = input })
end

--- Items with the given main sizes and orders, 10 on the other axis, each with more style if given.
const function itemsOf(isRow: boolean, sizes: { number }, orders: { number }, extra: { Style }?): { harness.Input }
	const items: { harness.Input } = {}
	for index, size in sizes do
		const style: Style = if isRow then { width = size, height = 10 } else { width = 10, height = size }
		if orders[index] ~= 0 then
			style.order = orders[index]
		end
		for property, value in (extra and extra[index]) or {} do
			style[property] = value
		end
		table.insert(items, { style = style })
	end
	return items
end

-- Items are placed by ascending order, and reversed directions reverse that order.
for _, direction in { "row", "row-reverse", "column", "column-reverse" } do
	const isRow = direction == "row" or direction == "row-reverse"
	add(`{string.gsub(direction, "-", "_")}`, {
		style = { flexDirection = direction, width = 100, height = 100 },
		children = itemsOf(isRow, { 10, 20, 30 }, { 2, 0, 1 }),
	})
end

-- A right-to-left row starts at the right with the first item in order.
add("row_rtl", {
	style = { width = 200, height = 200, alignItems = "flex-start" },
	children = {
		{
			style = { direction = "rtl", width = 100, height = 100 },
			children = itemsOf(true, { 10, 20, 30 }, { 2, 0, 1 }),
		},
	},
})

-- Negative orders come first, and items of the same order keep the order of the children.
add("negative_and_ties", {
	style = { width = 100, height = 100 },
	children = itemsOf(true, { 10, 12, 14, 16, 18 }, { 1, 0, 1, 0, -2 }),
})

-- Lines break in order: 30, 20 | 30 rather than 30 | 30, 20. The second line has room for its item to grow.
for _, wrap in { "wrap", "wrap-reverse" } do
	add(`lines_{string.gsub(wrap, "-", "_")}`, {
		style = { flexWrap = wrap, width = 50, height = 100, alignContent = "flex-start" },
		children = itemsOf(true, { 30, 30, 20 }, { 1, 0, 0 }, { { flexGrow = 1 }, {}, {} }),
	})
end

-- Balancing shares the items between the lines in order: 40 | 20, 20, where wrapping makes 40, 20 | 20.
add("lines_balance", {
	style = { flexWrap = "balance", width = 70, height = 100, alignContent = "flex-start" },
	children = itemsOf(true, { 20, 20, 40 }, { 0, 0, -1 }),
})

-- Free space goes between the items in order, and an auto margin follows its item.
add("space_between_gaps", {
	style = { width = 100, height = 100, justifyContent = "space-between", columnGap = 3 },
	children = itemsOf(true, { 10, 20, 30, 5 }, { 3, -1, 0, 0 }),
})
add("auto_margin", {
	style = { width = 100, height = 100 },
	children = itemsOf(true, { 10, 20, 30 }, { 0, -1, 1 }, { { marginRight = "auto" }, {}, {} }),
})

-- Items that align by the baseline line up wherever they are, and the baseline of a row that has none comes from its
-- first item in order. The texts start at different depths, so the item that gives the baseline shows.
add("baseline_row", {
	style = { width = 200, height = 100, alignItems = "baseline" },
	children = {
		{ style = { paddingTop = 15, order = 1 }, text = "HH" },
		{ style = { paddingTop = 5 }, text = "H" },
		{ style = { order = -1, alignSelf = "flex-start" }, text = "HHH" },
	},
})
for _, direction in { "row", "column" } do
	add(`container_baseline_{direction}`, {
		style = { width = 200, height = 100, alignItems = "baseline" },
		children = {
			{
				style = { flexDirection = direction, alignItems = "flex-start" },
				children = {
					{ style = { paddingTop = 20 }, text = "H" },
					{ style = { paddingTop = 5, order = -1 }, text = "H" },
				},
			},
			{ style = {}, text = "HH" },
		},
	})
end

-- Out-of-flow children are not items: their orders move nothing, and the static position is that of a sole item.
add("out_of_flow", {
	style = { position = "relative", width = 100, height = 100, justifyContent = "center", alignItems = "flex-end" },
	children = {
		{ style = { position = "absolute", width = 7, height = 7, order = -3 } },
		{ style = { width = 10, height = 10, order = 2 } },
		{ style = { width = 20, height = 20 } },
	},
})

return trees
