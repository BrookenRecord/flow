--- A measure function for text in a font whose every letter is 10 by 10 pixels. Follows Taffy's measurer for the recorded
--- Chrome cases: text with more than one line is as wide as the space it wrapped in. Lines of vertical text run from top
--- to bottom, so there the height takes that role, and every line makes the text wider.
---
--- Horizontal text has its first baseline 8 pixels below the top, where that of the first line is in the font. Vertical
--- text returns no baseline, as in Taffy's measurer: a row cannot line up its horizontal baselines, so Chrome aligns
--- it by the bottom of its border box.

const Flow = require("../../src")

const LINE_HEIGHT = 10
--- The ascent of the font: how far the baseline of a line is below its top.
const ASCENT = 8

--- `words` are separated by spaces, which are where lines may break. The spaces themselves take no room.
const function text(words: string, letterWidth: number?, writingMode: "vertical-lr"?): Flow.MeasureFunction
	const widths: { number } = {}
	local longestWord, allWords = 0, 0
	for word in string.gmatch(words, "%S+") do
		const width = #word * (letterWidth or 10)
		table.insert(widths, width)
		longestWord = math.max(longestWord, width)
		allWords += width
	end
	const isVertical = writingMode == "vertical-lr"
	return function(knownWidth, knownHeight, availableWidth, availableHeight)
		const space = if isVertical then knownHeight or availableHeight else knownWidth or availableWidth
		const limit = if space == "max-content"
			then allWords
			elseif space == "min-content" then longestWord
			else math.min(allWords, space)
		const length = math.max(limit, longestWord)
		local line, lines = 0, 1
		for _, word in widths do
			-- Not `length`: in less room than the longest word takes, a word that does not fit still gets its own line.
			if line > 0 and line + word > limit then
				lines += 1
				line = 0
			end
			line += word
		end
		const thickness = lines * LINE_HEIGHT
		if isVertical then
			return thickness, length
		end
		return length, thickness, ASCENT
	end
end

return text
