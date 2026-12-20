const Alignment = require("../../src/style/alignment")
const test = require("@std/test")

const CONTENT_POSITIONS = { "start", "end", "flex-start", "flex-end", "center" }
const SELF_POSITIONS = { "start", "end", "flex-start", "flex-end", "self-start", "self-end", "center" }

test.suite("Alignment", function(suite)
	suite:case("finds the keyword and the safety of every value", function(assert)
		const keywords: { [string]: string } = {}
		const safety: { [string]: boolean } = {}
		for _, keyword in { "normal", "stretch", "baseline", "space-between", "space-around", "space-evenly" } do
			keywords[keyword], safety[keyword] = keyword, false
		end
		for _, position in SELF_POSITIONS do
			keywords[position], safety[position] = position, false
			keywords[`safe {position}`], safety[`safe {position}`] = position, true
			keywords[`unsafe {position}`], safety[`unsafe {position}`] = position, false
		end
		assert.eq(Alignment.KEYWORDS, keywords)
		assert.eq(Alignment.IS_SAFE, safety)
	end)

	suite:case("lets only positions be safe or unsafe", function(assert)
		const function sorted(keywords: { string }, positions: { string }): { string }
			const values = table.clone(keywords)
			for _, position in positions do
				table.insert(values, position)
				table.insert(values, `safe {position}`)
				table.insert(values, `unsafe {position}`)
			end
			table.sort(values)
			return values
		end
		const distributions = { "normal", "stretch", "space-between", "space-around", "space-evenly" }
		assert.eq(sorted(Alignment.CONTENT_ALIGNMENTS, {}), sorted(distributions, CONTENT_POSITIONS))
		assert.eq(sorted(Alignment.ITEM_ALIGNMENTS, {}), sorted({ "normal", "stretch", "baseline" }, SELF_POSITIONS))
	end)
end)
