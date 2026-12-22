--- CSS lengths: a number of pixels, a percentage, or `auto`.
---
--- A parsed length is one `vector`, so it costs no allocation and two lengths compare with `==`.
--- `x` is the percentage, `y` is the pixel offset and `z` is the kind. Percentages are stored as written
--- (50, not 0.5) because whole numbers are exact in a vector's 32-bit parts and most fractions are not.

export type Length = vector

--- What a style accepts: pixels as a number, `"50%"`, or `"auto"`.
export type LengthInput = number | string

const KIND_PIXELS = 0
const KIND_PERCENT = 1
const KIND_AUTO = 2

const AUTO: Length = vector.create(0, 0, KIND_AUTO)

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

--- Returns the length in pixels, or nil when it has no definite size: `auto`, or a percentage (even 0%) of a basis
--- that is unknown (nil) or unbounded (infinite).
const function resolve(length: Length, basis: number?): number?
	const kind = length.z
	if kind == KIND_PIXELS then
		return length.y
	elseif kind == KIND_AUTO or basis == nil or math.abs(basis) == math.huge then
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
	parse = parse,
	tryParse = tryParse,
	isAuto = isAuto,
	isPercentage = isPercentage,
	resolve = resolve,
	resolvePair = resolvePair,
	isPixels = isPixels,
})
