--- Styles: the properties a host sets on a node, and the validated form that layout reads.

const Alignment = require("./alignment")
const Length = require("./length")
const describe = require("../describe")

type Length = Length.Length
type LengthInput = Length.LengthInput
type ContentAlignment = Alignment.ContentAlignment
type ItemAlignment = Alignment.ItemAlignment

type Display = "flex" | "none"
type BoxSizing = "border-box" | "content-box"
type Direction = "ltr" | "rtl"
type Position = "static" | "relative" | "absolute" | "fixed" | "sticky"
type Overflow = "visible" | "clip" | "hidden" | "scroll"
type FlexDirection = "row" | "row-reverse" | "column" | "column-reverse"
type FlexWrap = "nowrap" | "wrap" | "wrap-reverse" | "balance" | "wrap-reverse balance"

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

	--- Also `"min-content"`, `"max-content"`, `"fit-content"` and `"stretch"`, which size the node by its content or by
	--- the room it has: what its parent offers, the containing block of an out-of-flow box, or the window for the root.
	--- https://www.w3.org/TR/css-sizing-3/#sizing-values
	read width: LengthInput?,
	read height: LengthInput?,
	--- Minimums and maximums accept no sizing keywords.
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

	-- For the container: how it lays out its children.
	read flexDirection: FlexDirection?,
	--- `"balance"` and `"wrap-reverse balance"` wrap as `"wrap"` and `"wrap-reverse"` do, then share the items between
	--- the lines so that their lengths are as even as possible. https://drafts.csswg.org/css-flexbox-2/#valdef-flex-wrap-balance
	read flexWrap: FlexWrap?,
	--- For a container that wraps: a whole number, at least 1 and 1 by default. The container measures its items in this
	--- share of the room on the cross axis, less the gaps between the lines, if that room is definite. One that balances
	--- also makes at least this many lines, or one for each item if it has fewer. Chrome 156 applies the property only to
	--- a container that balances; Flow follows the specification. https://drafts.csswg.org/css-flexbox-2/#flex-line-count-property
	read flexLineCount: number?,
	--- The space between children and between lines: `rowGap` and `columnGap`.
	read gap: LengthInput?,
	read rowGap: LengthInput?,
	read columnGap: LengthInput?,
	read alignItems: ItemAlignment?,
	read alignContent: ContentAlignment?,
	read justifyContent: ContentAlignment?,

	-- For a child of such a container.
	read flexGrow: number?,
	read flexShrink: number?,
	--- Accepts what `width` does, and `"content"`.
	read flexBasis: LengthInput?,
	--- `"auto"`, the default, follows the `alignItems` of the parent.
	read alignSelf: ("auto" | ItemAlignment)?,
	--- A whole number, 0 by default, which may be negative. As in Chrome, which keeps it as a 32-bit integer, one beyond
	--- that range is clamped to it. A container lays out its items by ascending `order`, and those with the same in the
	--- order of its children: in order-modified document order. That order decides the lines, the positions and the first
	--- baseline. Out-of-flow children are not items, and `order` does not move them. Hosts that draw in the order of the
	--- children differ from CSS, which paints all the children of a flex container in order-modified document order.
	--- https://www.w3.org/TR/css-flexbox-1/#order-property https://www.w3.org/TR/css-display-3/#order-modified-document-order
	read order: number?,
}

--- The part of a parsed style that only matters to a node with children.
type ContainerStyle = {
	read flexDirection: FlexDirection,
	read flexWrap: FlexWrap,
	read flexLineCount: number,
	read rowGap: Length,
	read columnGap: Length,
	read alignItems: ItemAlignment,
	read alignContent: ContentAlignment,
	read justifyContent: ContentAlignment,
}

--- The part of a parsed style that only matters to the algorithm of the parent.
type ItemStyle = {
	read flexGrow: number,
	read flexShrink: number,
	read flexBasis: Length,
	read alignSelf: "auto" | ItemAlignment,
	--- Missing for 0, which is also what lets layout skip sorting with one test per item. The other four fields fill a
	--- table's power of two, so only styles that set `order` pay for a fifth.
	read order: number?,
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

	--- Pixels on the left (x) and at the top (y).
	read borderStart: vector,
	--- Pixels on the right (x) and at the bottom (y).
	read borderEnd: vector,

	-- Most nodes set nothing in these groups. They then share the table with the defaults, which takes no memory.
	read container: ContainerStyle,
	read item: ItemStyle,

	--- Whether `width`, `height` or `flexBasis` is a sizing keyword, which the parent resolves. Layout reads this rather
	--- than those, which is cheaper for the many styles that have none.
	read hasSizingKeyword: boolean,
	--- Whether a percentage or `stretch` in a size, minimum, maximum, flex basis, margin, padding, `left` or `right`
	--- resolves against the width of the parent's content box. The root reads this in its children, to know whether
	--- their layout needs its width first.
	read dependsOnParentWidth: boolean,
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
--- Minimum sizes.
const SIZE: Rule = {
	expected = 'a non-negative finite number, a non-negative finite percentage such as "50%", or "auto"',
	accepts = isNonNegative,
}
--- Preferred sizes.
const PREFERRED: Rule = {
	expected = 'a non-negative finite number, a non-negative finite percentage such as "50%", "auto", "min-content", "max-content", "fit-content" or "stretch"',
	accepts = function(value)
		return (type(value) == "string" and Length.SIZING_KEYWORDS[value] ~= nil) or isNonNegative(value)
	end,
}
const BASIS: Rule = {
	expected = 'a non-negative finite number, a non-negative finite percentage such as "50%", "auto", "content", "min-content", "max-content", "fit-content" or "stretch"',
	accepts = function(value)
		return value == "content" or PREFERRED.accepts(value)
	end,
}
--- Maximum sizes, padding and gaps.
const EXTENT: Rule = {
	expected = 'a non-negative finite number or a non-negative finite percentage such as "50%"',
	accepts = function(value)
		return value ~= "auto" and isNonNegative(value)
	end,
}
--- Borders, scrollbars and flex factors. Layout reads these numbers directly, so they must not accept percentages.
const AMOUNT: Rule = {
	expected = "a non-negative finite number",
	accepts = Length.isPixels,
}
const LINE_COUNT: Rule = {
	expected = "a whole number of at least 1",
	accepts = function(value)
		return type(value) == "number" and value >= 1 and math.isfinite(value) and value == math.floor(value)
	end,
}
const ORDER: Rule = {
	expected = "a finite whole number",
	accepts = function(value)
		return type(value) == "number" and math.isfinite(value) and value == math.floor(value)
	end,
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

--- The properties that belong to a group of the parsed style.
const GROUPED: { [string]: boolean } = {}

const function addGroupedRule(rule: Rule, properties: { keyof<StyleInput> })
	addRule(rule, properties)
	for _, property in properties do
		GROUPED[property] = true
	end
end

addRule(oneOf<<Display>>({ "flex", "none" }), { "display" })
addRule(oneOf<<BoxSizing>>({ "border-box", "content-box" }), { "boxSizing" })
addRule(oneOf<<Direction>>({ "ltr", "rtl" }), { "direction" })
addRule(oneOf<<Position>>({ "static", "relative", "absolute", "fixed", "sticky" }), { "position" })
addRule(oneOf<<Overflow>>({ "visible", "clip", "hidden", "scroll" }), { "overflow", "overflowX", "overflowY" })
addRule(OFFSET, { "inset", "top", "right", "bottom", "left" })
addRule(OFFSET, { "margin", "marginTop", "marginRight", "marginBottom", "marginLeft" })
addRule(PREFERRED, { "width", "height" })
addRule(SIZE, { "minWidth", "minHeight" })
addRule(EXTENT, { "maxWidth", "maxHeight" })
addRule(EXTENT, { "padding", "paddingTop", "paddingRight", "paddingBottom", "paddingLeft" })
addRule(AMOUNT, { "border", "borderTop", "borderRight", "borderBottom", "borderLeft" })
addRule(AMOUNT, { "scrollbarWidth" })
addRule(RATIO, { "aspectRatio" })
addGroupedRule(oneOf<<FlexDirection>>({ "row", "row-reverse", "column", "column-reverse" }), { "flexDirection" })
addGroupedRule(
	oneOf<<FlexWrap>>({ "nowrap", "wrap", "wrap-reverse", "balance", "wrap-reverse balance" }),
	{ "flexWrap" }
)
addGroupedRule(LINE_COUNT, { "flexLineCount" })
addGroupedRule(EXTENT, { "gap", "rowGap", "columnGap" })
addGroupedRule(oneOf(Alignment.ITEM_ALIGNMENTS), { "alignItems" })
addGroupedRule(oneOf({ "auto", table.unpack(Alignment.ITEM_ALIGNMENTS) }), { "alignSelf" })
addGroupedRule(oneOf(Alignment.CONTENT_ALIGNMENTS), { "alignContent", "justifyContent" })
addGroupedRule(AMOUNT, { "flexGrow", "flexShrink" })
addGroupedRule(BASIS, { "flexBasis" })
addGroupedRule(ORDER, { "order" })

const ZERO = Length.parse(0)

const function lengthOr(value: LengthInput?, default: Length): Length
	return if value == nil then default else Length.parse(value)
end

--- A preferred size or flex basis, which may be a keyword.
const function sizeOr(value: LengthInput?, default: Length): Length
	if value == nil then
		return default
	elseif value == "content" then
		return Length.CONTENT
	elseif type(value) == "string" then
		if const keyword = Length.SIZING_KEYWORDS[value] then
			return keyword
		end
	end
	return Length.parse(value)
end

--- What to add to the message about a value of `property` that a rule rejected, for values that another property would
--- accept or that CSS has.
const function hintFor(property: string, value: unknown): string
	if type(value) ~= "string" then
		return ""
	elseif Length.SIZING_KEYWORDS[value] then
		return ". Only width, height and flexBasis accept sizing keywords"
	elseif value == "content" then
		return ". Only flexBasis accepts it"
	elseif string.match(value, "^fit%-content%(") then
		if property == "width" or property == "height" or property == "flexBasis" then
			return '. Sizing functions are not accepted: use "fit-content", or a maximum'
		end
		return ". Sizing functions are not accepted"
	end
	return ""
end

const DEFAULT_CONTAINER: ContainerStyle = {
	flexDirection = "row",
	flexWrap = "nowrap",
	flexLineCount = 1,
	rowGap = ZERO,
	columnGap = ZERO,
	alignItems = "normal",
	alignContent = "normal",
	justifyContent = "normal",
}
table.freeze(DEFAULT_CONTAINER)
const DEFAULT_ITEM: ItemStyle = {
	flexGrow = 0,
	flexShrink = 1,
	flexBasis = Length.AUTO,
	alignSelf = "auto",
}
table.freeze(DEFAULT_ITEM)

--- Reads the container group of a style whose values are valid.
const function parseContainer(input: StyleInput): ContainerStyle
	-- Read by name, because the values may come through a metatable. No valid value is false.
	const anySet = input.flexDirection
		or input.flexWrap
		or input.flexLineCount
		or input.gap
		or input.rowGap
		or input.columnGap
		or input.alignItems
		or input.alignContent
		or input.justifyContent
	if anySet == nil then
		return DEFAULT_CONTAINER
	end
	const gap = lengthOr(input.gap, DEFAULT_CONTAINER.rowGap)
	const container: ContainerStyle = {
		flexDirection = input.flexDirection or DEFAULT_CONTAINER.flexDirection,
		flexWrap = input.flexWrap or DEFAULT_CONTAINER.flexWrap,
		flexLineCount = input.flexLineCount or DEFAULT_CONTAINER.flexLineCount,
		rowGap = lengthOr(input.rowGap, gap),
		columnGap = lengthOr(input.columnGap, gap),
		alignItems = input.alignItems or DEFAULT_CONTAINER.alignItems,
		alignContent = input.alignContent or DEFAULT_CONTAINER.alignContent,
		justifyContent = input.justifyContent or DEFAULT_CONTAINER.justifyContent,
	}
	return table.freeze(container)
end

--- An item group while `parseItem` fills it in.
type ParsedItem = {
	flexGrow: number,
	flexShrink: number,
	flexBasis: Length,
	alignSelf: "auto" | ItemAlignment,
	order: number?,
}

-- The range of a 32-bit integer, to which Chrome clamps `order`. https://www.w3.org/TR/css-values-4/#numeric-ranges
const MIN_ORDER = -2 ^ 31
const MAX_ORDER = 2 ^ 31 - 1

--- Reads the item group of a style whose values are valid.
const function parseItem(input: StyleInput): ItemStyle
	-- An order of 0 is the default, which the group does not store.
	const order = if input.order == 0 then nil else input.order
	const anySet = input.flexGrow or input.flexShrink or input.flexBasis or input.alignSelf or order
	if anySet == nil then
		return DEFAULT_ITEM
	end
	const item: ParsedItem = {
		flexGrow = input.flexGrow or DEFAULT_ITEM.flexGrow,
		flexShrink = input.flexShrink or DEFAULT_ITEM.flexShrink,
		flexBasis = sizeOr(input.flexBasis, DEFAULT_ITEM.flexBasis),
		alignSelf = input.alignSelf or DEFAULT_ITEM.alignSelf,
	}
	-- Added afterwards, so that the constructor makes room for only four fields.
	if order then
		item.order = math.clamp(order, MIN_ORDER, MAX_ORDER)
	end
	return table.freeze(item)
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
	-- Most styles set nothing in the groups, and then need not read all the properties in them.
	local hasGrouped = false
	-- Percentages and keywords are strings, so a style without any has none to look for.
	local hasString = false
	for property in checked do
		const rule, value = RULES[property], values[property]
		if value ~= nil then
			if not rule.accepts(value) then
				error(
					`Expected {property} to be {rule.expected}, got {describe(value)}{hintFor(property, value)}`,
					callerLevel
				)
			end
			hasGrouped = hasGrouped or GROUPED[property] == true
			hasString = hasString or type(value) == "string"
		end
	end

	-- Every value is valid from here on.
	const overflow = input.overflow or "visible"
	const inset = lengthOr(input.inset, Length.AUTO)
	const margin = lengthOr(input.margin, ZERO)
	const padding = lengthOr(input.padding, ZERO)
	const border = input.border or 0

	const width, height = sizeOr(input.width, Length.AUTO), sizeOr(input.height, Length.AUTO)
	const item = if hasGrouped then parseItem(input) else DEFAULT_ITEM
	const hasSizingKeyword = Length.isSizingKeyword(width)
		or Length.isSizingKeyword(height)
		or Length.isSizingKeyword(item.flexBasis)
	const left, right = lengthOr(input.left, inset), lengthOr(input.right, inset)
	const minWidth, maxWidth = lengthOr(input.minWidth, Length.AUTO), lengthOr(input.maxWidth, Length.AUTO)
	const marginRight, marginLeft = lengthOr(input.marginRight, margin), lengthOr(input.marginLeft, margin)
	const marginTop, marginBottom = lengthOr(input.marginTop, margin), lengthOr(input.marginBottom, margin)
	const paddingTop, paddingRight = lengthOr(input.paddingTop, padding), lengthOr(input.paddingRight, padding)
	const paddingBottom, paddingLeft = lengthOr(input.paddingBottom, padding), lengthOr(input.paddingLeft, padding)
	const isPercentage = Length.isPercentage
	const flexBasis = item.flexBasis
	const dependsOnParentWidth = hasString
		and (
			isPercentage(width)
			or width == Length.STRETCH
			or isPercentage(minWidth)
			or isPercentage(maxWidth)
			or isPercentage(flexBasis)
			or flexBasis == Length.STRETCH
			or isPercentage(left)
			or isPercentage(right)
			or isPercentage(marginTop)
			or isPercentage(marginRight)
			or isPercentage(marginBottom)
			or isPercentage(marginLeft)
			or isPercentage(paddingTop)
			or isPercentage(paddingRight)
			or isPercentage(paddingBottom)
			or isPercentage(paddingLeft)
		)
	const style: Style = {
		display = input.display or "flex",
		boxSizing = input.boxSizing or "border-box",
		direction = input.direction or "ltr",
		position = input.position or "static",
		overflowX = input.overflowX or overflow,
		overflowY = input.overflowY or overflow,
		scrollbarWidth = lengthOr(input.scrollbarWidth, ZERO).y,

		top = lengthOr(input.top, inset),
		right = right,
		bottom = lengthOr(input.bottom, inset),
		left = left,

		width = width,
		height = height,
		minWidth = minWidth,
		minHeight = lengthOr(input.minHeight, Length.AUTO),
		maxWidth = maxWidth,
		maxHeight = lengthOr(input.maxHeight, Length.AUTO),
		aspectRatio = input.aspectRatio,

		marginTop = marginTop,
		marginRight = marginRight,
		marginBottom = marginBottom,
		marginLeft = marginLeft,

		paddingTop = paddingTop,
		paddingRight = paddingRight,
		paddingBottom = paddingBottom,
		paddingLeft = paddingLeft,

		borderStart = vector.create(input.borderLeft or border, input.borderTop or border),
		borderEnd = vector.create(input.borderRight or border, input.borderBottom or border),

		container = if hasGrouped then parseContainer(input) else DEFAULT_CONTAINER,
		item = item,

		hasSizingKeyword = hasSizingKeyword,
		dependsOnParentWidth = dependsOnParentWidth,
	}
	return table.freeze(style)
end

--- Whether two tables have equal fields. Fields that are tables, such as the groups of a style, count as equal when
--- their own fields are.
const function haveEqualFields(a: { read [string]: unknown }, b: { read [string]: unknown }): boolean
	for field, value in a do
		const other = b[field]
		if value ~= other then
			if type(value) ~= "table" or type(other) ~= "table" then
				return false
			elseif not haveEqualFields(value :: { read [string]: unknown }, other :: { read [string]: unknown }) then
				return false
			end
		end
	end
	-- Optional fields that only `b` has.
	for field in b do
		if a[field] == nil then
			return false
		end
	end
	return true
end

--- Whether two parsed styles give the same layout. Compares every field without naming any, so a new property cannot
--- be left out.
const function equals(a: Style, b: Style): boolean
	-- The checker iterates over maps only, not over tables with named fields.
	return haveEqualFields(a :: { read [string]: unknown }, b :: { read [string]: unknown })
end

return table.freeze({
	parse = parse,
	equals = equals,
})
