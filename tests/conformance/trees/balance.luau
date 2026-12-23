--- Trees for Flow's own conformance suite of balanced lines, which `lute run recordChrome` lays out in Chrome. Text is laid
--- out as a block, and every other node as a flex container.

const harness = require("../harness")

const trees: { harness.Tree } = {}

-- `flexLineCount` shares the cross space for measuring items between the lines only where they balance, in Chrome.
-- Percentages resolve against the whole inner width in every case.
for _, wrap in { "wrap", "wrap-reverse", "balance", "wrap-reverse balance" } do
	table.insert(trees, {
		name = `line_count_cross_space_{string.gsub(wrap, "[- ]", "_")}`,
		viewport = { width = 400, height = 400 },
		input = {
			style = {
				position = "relative",
				flexDirection = "column",
				flexWrap = wrap,
				flexLineCount = 2,
				columnGap = 10,
				width = 110,
				alignItems = "flex-start",
				alignContent = "flex-start",
			},
			children = {
				{ style = { position = "relative" }, text = "HHHH HHHH" },
				{ style = { position = "relative", width = "50%", height = 10 } },
			},
		},
	})
end

-- A row that is as wide as its items has them on one line, also where the padding leaves less precision for its width.
-- `trees/root.luau` has the same row with `wrap`.
const items: { harness.Input } = {}
for _, width in
	{
		7.901524688810587,
		12.843972298946579,
		2.879749898739856,
		19.010793836923728,
		18.059009180402494,
		2.3440128690509807,
	}
do
	table.insert(items, { style = { width = width, height = 10, flexShrink = 0 } })
end
const row: harness.Input = { style = { flexWrap = "balance", paddingLeft = 5.728883222755211 }, children = items }
table.insert(trees, { name = "fractions_that_fit_root", viewport = { width = 400, height = 400 }, input = row })
table.insert(trees, {
	name = "fractions_that_fit_nested",
	viewport = { width = 400, height = 400 },
	input = { style = { alignItems = "flex-start" }, children = { row } },
})

return trees
