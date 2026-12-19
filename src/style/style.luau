--!optimize 1
-- Error levels count calls, and optimization level 2 can inline a call away. Nothing here runs during layout.

--- Styles: the properties a host sets on a node, and the validated form that layout reads.

const Length = require("./length")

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

-- stylua: ignore
const PROPERTIES: { keyof<StyleInput> } = {
	"display", "boxSizing", "direction", "position", "overflow", "overflowX", "overflowY", "scrollbarWidth",
	"inset", "top", "right", "bottom", "left",
	"width", "height", "minWidth", "minHeight", "maxWidth", "maxHeight", "aspectRatio",
	"margin", "marginTop", "marginRight", "marginBottom", "marginLeft",
	"padding", "paddingTop", "paddingRight", "paddingBottom", "paddingLeft",
	"border", "borderTop", "borderRight", "borderBottom", "borderLeft",
}

const IS_PROPERTY: { [unknown]: boolean } = {}
for _, property in PROPERTIES do
	IS_PROPERTY[property] = true
end

const DISPLAY: { Display } = { "flex", "none" }
const BOX_SIZING: { BoxSizing } = { "border-box", "content-box" }
const DIRECTION: { Direction } = { "ltr", "rtl" }
const POSITION: { Position } = { "static", "relative", "absolute", "fixed", "sticky" }
const OVERFLOW: { Overflow } = { "visible", "clip", "hidden", "scroll" }

type LengthRule = {
	read auto: boolean,
	read percent: boolean,
	read negative: boolean,
	read expected: string,
}

--- Margins and insets.
const OFFSET: LengthRule = {
	auto = true,
	percent = true,
	negative = true,
	expected = 'a finite number, a finite percentage such as "50%", or "auto"',
}
--- Preferred and minimum sizes.
const SIZE: LengthRule = {
	auto = true,
	percent = true,
	negative = false,
	expected = 'a non-negative finite number, a non-negative finite percentage such as "50%", or "auto"',
}
--- Maximum sizes and padding.
const EXTENT: LengthRule = {
	auto = false,
	percent = true,
	negative = false,
	expected = 'a non-negative finite number or a non-negative finite percentage such as "50%"',
}
--- Borders and scrollbars.
const PIXELS: LengthRule = {
	auto = false,
	percent = false,
	negative = false,
	expected = "a non-negative finite number",
}

const ZERO = Length.parse(0)

const function describe(value: unknown): string
	if type(value) == "string" then
		return `"{value}"`
	end
	return if type(value) == "number" then tostring(value) else type(value)
end

const function readKeyword<T>(property: string, value: T?, keywords: { T }, default: T, level: number): T
	if value == nil then
		return default
	elseif table.find(keywords, value) then
		return value
	end
	const expected: { string } = {}
	for _, keyword in keywords do
		table.insert(expected, describe(keyword))
	end
	error(`Expected {property} to be {table.concat(expected, " or ")}, got {describe(value)}`, level)
end

const function readLength(
	property: string,
	value: LengthInput?,
	rule: LengthRule,
	default: Length,
	level: number
): Length
	if value == nil then
		return default
	end
	const length = Length.tryParse(value)
	if
		length
		and (rule.auto or not Length.isAuto(length))
		and (rule.percent or type(value) == "number")
		and (rule.negative or (length.x >= 0 and length.y >= 0))
	then
		return length
	end
	error(`Expected {property} to be {rule.expected}, got {describe(value)}`, level)
end

const function readAspectRatio(value: number?, level: number): number?
	if value == nil then
		return nil
	elseif type(value) == "number" then
		-- Checked as a 32-bit number because layout multiplies and divides 32-bit sizes by it.
		const ratio = vector.create(value, 0).x
		if ratio > 0 and math.isfinite(ratio) then
			return value
		end
	end
	error(`Expected aspectRatio to be a finite number above 0, got {describe(value)}`, level)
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
	for property in input :: { read [string]: unknown } do
		if not IS_PROPERTY[property] then
			error(`Unknown style property {describe(property)}`, callerLevel)
		end
	end

	-- The functions below add one more call.
	const at = callerLevel + 1
	const overflow = readKeyword<<Overflow>>("overflow", input.overflow, OVERFLOW, "visible", at)
	const inset = readLength("inset", input.inset, OFFSET, Length.AUTO, at)
	const margin = readLength("margin", input.margin, OFFSET, ZERO, at)
	const padding = readLength("padding", input.padding, EXTENT, ZERO, at)
	const border = readLength("border", input.border, PIXELS, ZERO, at)

	return table.freeze({
		display = readKeyword<<Display>>("display", input.display, DISPLAY, "flex", at),
		boxSizing = readKeyword<<BoxSizing>>("boxSizing", input.boxSizing, BOX_SIZING, "border-box", at),
		direction = readKeyword<<Direction>>("direction", input.direction, DIRECTION, "ltr", at),
		position = readKeyword<<Position>>("position", input.position, POSITION, "static", at),
		overflowX = readKeyword<<Overflow>>("overflowX", input.overflowX, OVERFLOW, overflow, at),
		overflowY = readKeyword<<Overflow>>("overflowY", input.overflowY, OVERFLOW, overflow, at),
		scrollbarWidth = readLength("scrollbarWidth", input.scrollbarWidth, PIXELS, ZERO, at).y,

		top = readLength("top", input.top, OFFSET, inset, at),
		right = readLength("right", input.right, OFFSET, inset, at),
		bottom = readLength("bottom", input.bottom, OFFSET, inset, at),
		left = readLength("left", input.left, OFFSET, inset, at),

		width = readLength("width", input.width, SIZE, Length.AUTO, at),
		height = readLength("height", input.height, SIZE, Length.AUTO, at),
		minWidth = readLength("minWidth", input.minWidth, SIZE, Length.AUTO, at),
		minHeight = readLength("minHeight", input.minHeight, SIZE, Length.AUTO, at),
		maxWidth = readLength("maxWidth", input.maxWidth, EXTENT, Length.AUTO, at),
		maxHeight = readLength("maxHeight", input.maxHeight, EXTENT, Length.AUTO, at),
		aspectRatio = readAspectRatio(input.aspectRatio, at),

		marginTop = readLength("marginTop", input.marginTop, OFFSET, margin, at),
		marginRight = readLength("marginRight", input.marginRight, OFFSET, margin, at),
		marginBottom = readLength("marginBottom", input.marginBottom, OFFSET, margin, at),
		marginLeft = readLength("marginLeft", input.marginLeft, OFFSET, margin, at),

		paddingTop = readLength("paddingTop", input.paddingTop, EXTENT, padding, at),
		paddingRight = readLength("paddingRight", input.paddingRight, EXTENT, padding, at),
		paddingBottom = readLength("paddingBottom", input.paddingBottom, EXTENT, padding, at),
		paddingLeft = readLength("paddingLeft", input.paddingLeft, EXTENT, padding, at),

		borderTop = readLength("borderTop", input.borderTop, PIXELS, border, at),
		borderRight = readLength("borderRight", input.borderRight, PIXELS, border, at),
		borderBottom = readLength("borderBottom", input.borderBottom, PIXELS, border, at),
		borderLeft = readLength("borderLeft", input.borderLeft, PIXELS, border, at),
	})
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
