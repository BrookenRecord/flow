--- A measure function for text in a font whose every letter is 10 by 10 pixels. Follows Taffy's measurer for the recorded
--- Chrome cases: text with more than one line is as wide as the space it wrapped in.

const Flow = require("../../src")

const LINE_HEIGHT = 10

--- `words` are separated by spaces, which are where lines may break. The spaces themselves take no room.
const function text(words: string, letterWidth: number?): Flow.MeasureFunction
	const widths: { number } = {}
	local longestWord, allWords = 0, 0
	for word in string.gmatch(words, "%S+") do
		const width = #word * (letterWidth or 10)
		table.insert(widths, width)
		longestWord = math.max(longestWord, width)
		allWords += width
	end
	return function(knownWidth, knownHeight, availableWidth)
		const space = knownWidth
			or if availableWidth == "max-content"
				then allWords
				elseif availableWidth == "min-content" then longestWord
				else math.min(allWords, availableWidth)
		const width = math.max(space, longestWord)
		local line, lines = 0, 1
		for _, word in widths do
			if line > 0 and line + word > width then
				lines += 1
				line = 0
			end
			line += word
		end
		return width, knownHeight or lines * LINE_HEIGHT
	end
end

return text
