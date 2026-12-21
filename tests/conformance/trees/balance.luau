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

return trees
