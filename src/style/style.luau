--- Styles: the properties a host sets on a node, and the validated form that layout reads.

const Length = require("./length")
const describe = require("../describe")

type Length = Length.Length
type LengthInput = Length.LengthInput

type Display = "flex" | "none"
type BoxSizing = "border-box" | "content-box"
type Direction = "ltr" | "rtl"
type Position = "static" | "relative" | "absolute" | "fixed" | "sticky"
type Overflow = "visible" | "clip" | "hidden" | "scroll"

--- What a host writes. Omitted properties take their defaults. A longhand such as `paddingLeft` overrides its
--- shorthand.
export type StyleInput = {
	read display: Display?,
	read boxSizing: BoxSizing?,
	read direction: Direction?,
	read position: Position?,
	read overflow: Overflow?,
	read overflowX: Overflow?,
	read overflowY: Overflow?,
	--- Pixels reserved beside the content on each axis whose overflow is `"scroll"`.
	read scrollbarWidth: number?,

	read inset: LengthInput?,
	read top: LengthInput?,
	read right: LengthInput?,
	read bottom: LengthInput?,
	read left: LengthInput?,

	read width: LengthInput?,
	read height: LengthInput?,
	read minWidth: LengthInput?,
	read minHeight: LengthInput?,
	--- Omit a maximum for no limit. As in CSS, maximums do not accept `"auto"`.
	read maxWidth: LengthInput?,
	read maxHeight: LengthInput?,
	--- Width divided by height.
	read aspectRatio: number?,

	read margin: LengthInput?,
	read marginTop: LengthInput?,
	read marginRight: LengthInput?,
	read marginBottom: LengthInput?,
	read marginLeft: LengthInput?,

	read padding: LengthInput?,
	read paddingTop: LengthInput?,
	read paddingRight: LengthInput?,
	read paddingBottom: LengthInput?,
	read paddingLeft: LengthInput?,

	--- Border widths are always pixels. As in CSS, they do not accept percentages.
	read border: number?,
	read borderTop: number?,
	read borderRight: number?,
	read borderBottom: number?,
	read borderLeft: number?,
}

--- A parsed style: frozen, with shorthands expanded and defaults filled in. Lengths still need `Length.resolve`.
export type Style = {
	read display: Display,
	read boxSizing: BoxSizing,
	read direction: Direction,
	read position: Position,
	read overflowX: Overflow,
	read overflowY: Overflow,
	read scrollbarWidth: number,

	read top: Length,
	read right: Length,
	read bottom: Length,
	read left: Length,

	read width: Length,
	read height: Length,
	read minWidth: Length,
	read minHeight: Length,
	--- `auto` means no limit.
	read maxWidth: Length,
	read maxHeight: Length,
	read aspectRatio: number?,

	read marginTop: Length,
	read marginRight: Length,
	read marginBottom: Length,
	read marginLeft: Length,

	read paddingTop: Length,
	read paddingRight: Length,
	read paddingBottom: Length,
	read paddingLeft: Length,

	read borderTop: Length,
	read borderRight: Length,
	read borderBottom: Length,
	read borderLeft: Length,
}

type Rule = {
	--- Completes the sentence "Expected width to be ...".
	read expected: string,
	read accepts: (value: unknown) -> boolean,
}

const function oneOf<T>(keywords: { T }): Rule
	const names: { string } = {}
	const known: { [unknown]: boolean } = {}
	for _, keyword in keywords do
		table.insert(names, describe(keyword))
		known[keyword] = true
	end
	return {
		expected = table.concat(names, " or "),
		accepts = function(value)
			return known[value] == true
		end,
	}
end

const function isNonNegative(value: unknown): boolean
	const length = Length.tryParse(value)
	return length ~= nil and length.x >= 0 and length.y >= 0
end

--- Margins and insets.
const OFFSET: Rule = {
	expected = 'a finite number, a finite percentage such as "50%", or "auto"',
	accepts = function(value)
		return Length.tryParse(value) ~= nil
	end,
}
--- Preferred and minimum sizes.
const SIZE: Rule = {
	expected = 'a non-negative finite number, a non-negative finite percentage such as "50%", or "auto"',
	accepts = isNonNegative,
}
--- Maximum sizes and padding.
const EXTENT: Rule = {
	expected = 'a non-negative finite number or a non-negative finite percentage such as "50%"',
	accepts = function(value)
		return value ~= "auto" and isNonNegative(value)
	end,
}
--- Borders and scrollbars. Layout reads their pixels directly, so they must not accept percentages.
const PIXELS: Rule = {
	expected = "a non-negative finite number",
	accepts = Length.isPixels,
}
const RATIO: Rule = {
	expected = "a finite number above 0",
	accepts = function(value)
		if type(value) ~= "number" then
			return false
		end
		-- Checked as a 32-bit number because layout multiplies and divides 32-bit sizes by it.
		const ratio = vector.create(value, 0).x
		return ratio > 0 and math.isfinite(ratio)
	end,
}

--- The rule for each property a host may set.
const RULES: { [string]: Rule } = {}

const function addRule(rule: Rule, properties: { keyof<StyleInput> })
	for _, property in properties do
		RULES[property] = rule
	end
end

addRule(oneOf<<Display>>({ "flex", "none" }), { "display" })
addRule(oneOf<<BoxSizing>>({ "border-box", "content-box" }), { "boxSizing" })
addRule(oneOf<<Direction>>({ "ltr", "rtl" }), { "direction" })
addRule(oneOf<<Position>>({ "static", "relative", "absolute", "fixed", "sticky" }), { "position" })
addRule(oneOf<<Overflow>>({ "visible", "clip", "hidden", "scroll" }), { "overflow", "overflowX", "overflowY" })
addRule(OFFSET, { "inset", "top", "right", "bottom", "left" })
addRule(OFFSET, { "margin", "marginTop", "marginRight", "marginBottom", "marginLeft" })
addRule(SIZE, { "width", "height", "minWidth", "minHeight" })
addRule(EXTENT, { "maxWidth", "maxHeight" })
addRule(EXTENT, { "padding", "paddingTop", "paddingRight", "paddingBottom", "paddingLeft" })
addRule(PIXELS, { "border", "borderTop", "borderRight", "borderBottom", "borderLeft" })
addRule(PIXELS, { "scrollbarWidth" })
addRule(RATIO, { "aspectRatio" })

const ZERO = Length.parse(0)

const function lengthOr(value: LengthInput?, default: Length): Length
	return if value == nil then default else Length.parse(value)
end

--- Validates a host's style and converts it to the form layout reads. The input is neither kept nor changed.
---
--- Errors name the property. `level` says whom they blame, as in `error`: 1 (the default) is the function that called
--- `parse`, 2 is the function that called that one.
const function parse(input: StyleInput, level: number?): Style
	const callerLevel = (level or 1) + 1
	if type(input) ~= "table" then
		error(`Expected a style to be a table, got {type(input)}`, callerLevel)
	end
	-- The checker iterates over maps only, not over tables with named fields.
	const values = input :: { read [string]: unknown }
	for property in values do
		if RULES[property] == nil then
			error(`Unknown style property {describe(property)}`, callerLevel)
		end
	end
	-- Only the properties that were given need checking, unless a metatable can supply more through `__index`.
	const checked: { read [string]: unknown } = if getmetatable(input) == nil then values else RULES
	for property in checked do
		const rule, value = RULES[property], values[property]
		if value ~= nil and not rule.accepts(value) then
			error(`Expected {property} to be {rule.expected}, got {describe(value)}`, callerLevel)
		end
	end

	-- Every value is valid from here on.
	const overflow = input.overflow or "visible"
	const inset = lengthOr(input.inset, Length.AUTO)
	const margin = lengthOr(input.margin, ZERO)
	const padding = lengthOr(input.padding, ZERO)
	const border = lengthOr(input.border, ZERO)

	const style: Style = {
		display = input.display or "flex",
		boxSizing = input.boxSizing or "border-box",
		direction = input.direction or "ltr",
		position = input.position or "static",
		overflowX = input.overflowX or overflow,
		overflowY = input.overflowY or overflow,
		scrollbarWidth = lengthOr(input.scrollbarWidth, ZERO).y,

		top = lengthOr(input.top, inset),
		right = lengthOr(input.right, inset),
		bottom = lengthOr(input.bottom, inset),
		left = lengthOr(input.left, inset),

		width = lengthOr(input.width, Length.AUTO),
		height = lengthOr(input.height, Length.AUTO),
		minWidth = lengthOr(input.minWidth, Length.AUTO),
		minHeight = lengthOr(input.minHeight, Length.AUTO),
		maxWidth = lengthOr(input.maxWidth, Length.AUTO),
		maxHeight = lengthOr(input.maxHeight, Length.AUTO),
		aspectRatio = input.aspectRatio,

		marginTop = lengthOr(input.marginTop, margin),
		marginRight = lengthOr(input.marginRight, margin),
		marginBottom = lengthOr(input.marginBottom, margin),
		marginLeft = lengthOr(input.marginLeft, margin),

		paddingTop = lengthOr(input.paddingTop, padding),
		paddingRight = lengthOr(input.paddingRight, padding),
		paddingBottom = lengthOr(input.paddingBottom, padding),
		paddingLeft = lengthOr(input.paddingLeft, padding),

		borderTop = lengthOr(input.borderTop, border),
		borderRight = lengthOr(input.borderRight, border),
		borderBottom = lengthOr(input.borderBottom, border),
		borderLeft = lengthOr(input.borderLeft, border),
	}
	return table.freeze(style)
end

--- Whether two parsed styles give the same layout. Compares every field without naming any, so a new property cannot
--- be left out.
const function equals(a: Style, b: Style): boolean
	-- The checker iterates over maps only, not over tables with named fields.
	const left = a :: { read [string]: unknown }
	const right = b :: { read [string]: unknown }
	for property, value in left do
		if right[property] ~= value then
			return false
		end
	end
	-- Optional fields that only `right` has.
	for property in right do
		if left[property] == nil then
			return false
		end
	end
	return true
end

return table.freeze({
	parse = parse,
	equals = equals,
})
