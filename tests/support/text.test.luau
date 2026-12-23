const test = require("@std/test")
const text = require("./text")

test.suite("Text measuring", function(suite)
	suite:case("gives every word that does not fit its own line", function(assert)
		const measure = text("H H HHH H")
		const function sizeIn(width: number | "min-content" | "max-content"): { number }
			const measuredWidth, measuredHeight = measure(nil, nil, width, "max-content")
			return { measuredWidth, measuredHeight }
		end
		assert.eq(sizeIn("max-content"), { 60, 10 })
		assert.eq(sizeIn("min-content"), { 30, 30 })
		assert.eq(sizeIn(30), { 30, 30 })
		-- Room for two of the short words, but not for the longest word, which sticks out.
		assert.eq(sizeIn(20), { 30, 30 })
		-- Not even room for two short words. They do not share a line because the longest word is wider.
		assert.eq(sizeIn(19), { 30, 40 })
		assert.eq(sizeIn(0), { 30, 40 })
	end)
end)
