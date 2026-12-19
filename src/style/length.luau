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

const function requireFinite(length: Length, input: LengthInput): Length
	-- Checked on the vector because converting to 32 bits turns very large numbers into infinity.
	if not (math.isfinite(length.x) and math.isfinite(length.y)) then
		error(`Length {input} is not a finite number`, 3)
	end
	return length
end

--- Converts a style value to a length. Errors, blaming the caller, when the value is not a valid length.
const function parse(input: LengthInput): Length
	if type(input) == "number" then
		return requireFinite(vector.create(0, input, KIND_PIXELS), input)
	elseif input == "auto" then
		return AUTO
	end

	local got: string = type(input)
	if type(input) == "string" then
		const digits = string.match(input, "^([+-]?%d*%.?%d+)%%$")
		if const percent = tonumber(digits) then
			return requireFinite(vector.create(percent, 0, KIND_PERCENT), input)
		end
		got = `"{input}"`
	end
	error(`Expected a length such as 12, "50%" or "auto", got {got}`, 2)
end

const function isAuto(length: Length): boolean
	return length.z == KIND_AUTO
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

return table.freeze({
	AUTO = AUTO,
	parse = parse,
	isAuto = isAuto,
	resolve = resolve,
})
