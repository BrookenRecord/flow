--- CSS lengths: a number of pixels, a percentage, `auto`, or a keyword that sizes a box by its content or its container.
---
--- A parsed length is one `vector`, so it costs no allocation and two lengths compare with `==`.
--- `x` is the percentage, `y` is the pixel offset and `z` is the kind. Percentages are stored as written
--- (50, not 0.5) because whole numbers are exact in a vector's 32-bit parts and most fractions are not.
---
--- Keywords have neither a percentage nor pixels. Only the parent of a box knows what they come to, so `resolve` gives
--- nothing for them, as for `auto`, and the box treats them as `auto` unless its parent decides its size.

export type Length = vector

--- What a style accepts: pixels as a number, `"50%"`, or `"auto"`.
export type LengthInput = number | string

const KIND_PIXELS = 0
const KIND_PERCENT = 1
const KIND_AUTO = 2
const KIND_MIN_CONTENT = 3
const KIND_MAX_CONTENT = 4
const KIND_FIT_CONTENT = 5
const KIND_STRETCH = 6
const KIND_CONTENT = 7

const AUTO: Length = vector.create(0, 0, KIND_AUTO)

--- Sizing keywords: https://www.w3.org/TR/css-sizing-3/#sizing-values
--- The smallest size that the content fits in, and the size that it takes without any limit.
const MIN_CONTENT: Length = vector.create(0, 0, KIND_MIN_CONTENT)
const MAX_CONTENT: Length = vector.create(0, 0, KIND_MAX_CONTENT)
--- The max-content size, but no more than the room there is, unless the min-content size is more.
const FIT_CONTENT: Length = vector.create(0, 0, KIND_FIT_CONTENT)
--- As large as the room there is, margins included. https://www.w3.org/TR/css-sizing-4/#stretch-fit-sizing
const STRETCH: Length = vector.create(0, 0, KIND_STRETCH)
--- A flex basis from the size of the content, whatever the main size in the style.
--- https://www.w3.org/TR/css-flexbox-1/#valdef-flex-basis-content
const CONTENT: Length = vector.create(0, 0, KIND_CONTENT)

--- The keywords that preferred sizes accept, by how a style writes them.
const keywords: { [string]: Length } = {
	["min-content"] = MIN_CONTENT,
	["max-content"] = MAX_CONTENT,
	["fit-content"] = FIT_CONTENT,
	stretch = STRETCH,
}
const SIZING_KEYWORDS: { read [string]: Length } = table.freeze(keywords)

const PERCENTAGE = "^([+-]?%d*%.?%d+)%%$"

--- Converts a style value to a length, or returns nil when it is not a valid one.
const function tryParse(input: unknown): Length?
	local length: Length? = nil
	if type(input) == "number" then
		length = vector.create(0, input, KIND_PIXELS)
	elseif input == "auto" then
		length = AUTO
	elseif type(input) == "string" then
		const digits = string.match(input, PERCENTAGE)
		if const percent = tonumber(digits) then
			length = vector.create(percent, 0, KIND_PERCENT)
		end
	end
	-- Checked on the vector because converting to 32 bits turns very large numbers into infinity.
	return if length and math.isfinite(length.x) and math.isfinite(length.y) then length else nil
end

--- Converts a style value to a length. Errors, blaming the caller, when the value is not a valid length.
const function parse(input: LengthInput): Length
	if const length = tryParse(input) then
		return length
	elseif type(input) == "number" or (type(input) == "string" and string.match(input, PERCENTAGE)) then
		error(`Length {input} is not a finite number`, 2)
	end
	const got = if type(input) == "string" then `"{input}"` else type(input)
	error(`Expected a length such as 12, "50%" or "auto", got {got}`, 2)
end

const function isAuto(length: Length): boolean
	return length.z == KIND_AUTO
end

const function isPercentage(length: Length): boolean
	return length.z == KIND_PERCENT
end

--- Whether the length is one of the sizing keywords, which the parent of a box resolves.
const function isSizingKeyword(length: Length): boolean
	return length.z >= KIND_MIN_CONTENT
end

--- Returns the length in pixels, or nil when it has no definite size: `auto`, a keyword, or a percentage (even 0%) of a
--- basis that is unknown (nil) or unbounded (infinite).
const function resolve(length: Length, basis: number?): number?
	const kind = length.z
	if kind == KIND_PIXELS then
		return length.y
	elseif kind ~= KIND_PERCENT or basis == nil or math.abs(basis) == math.huge then
		return nil
	end
	return length.x * basis / 100 + length.y
end

--- Resolves the lengths of two sides, either left and top or right and bottom. As CSS requires for margins and padding,
--- percentages on either axis resolve against a width. A side that has no definite size counts as 0.
const function resolvePair(horizontal: Length, vertical: Length, basis: number?): vector
	return vector.create(resolve(horizontal, basis) or 0, resolve(vertical, basis) or 0)
end

--- Whether a value is a number of pixels that can be a size: not negative, and finite as 32 bits.
const function isPixels(value: unknown): boolean
	return type(value) == "number" and value >= 0 and math.isfinite(vector.create(value, 0).x)
end

return table.freeze({
	AUTO = AUTO,
	MIN_CONTENT = MIN_CONTENT,
	MAX_CONTENT = MAX_CONTENT,
	FIT_CONTENT = FIT_CONTENT,
	STRETCH = STRETCH,
	CONTENT = CONTENT,
	SIZING_KEYWORDS = SIZING_KEYWORDS,
	parse = parse,
	tryParse = tryParse,
	isAuto = isAuto,
	isPercentage = isPercentage,
	isSizingKeyword = isSizingKeyword,
	resolve = resolve,
	resolvePair = resolvePair,
	isPixels = isPixels,
})
