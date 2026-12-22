const Flow = require("../../src")
const Length = require("../../src/style/length")
const Style = require("../../src/style/style")
const test = require("@std/test")

type Fields = { [string]: unknown }

-- The checker does not index tables with named fields by an arbitrary string, so the tests that cover every property
-- use these untyped views.
const parse = Style.parse :: (input: unknown) -> Fields
const equals = Style.equals :: (a: Fields, b: Fields) -> boolean

const px = Length.parse
const AUTO = Length.AUTO
const ZERO = Length.parse(0)

-- Too large for the 32-bit parts of a length.
const HUGE_PERCENTAGE = string.rep("9", 60) .. "%"

const DEFAULTS: Fields = {
	display = "flex",
	boxSizing = "border-box",
	direction = "ltr",
	position = "static",
	overflowX = "visible",
	overflowY = "visible",
	scrollbarWidth = 0,
	top = AUTO,
	right = AUTO,
	bottom = AUTO,
	left = AUTO,
	width = AUTO,
	height = AUTO,
	minWidth = AUTO,
	minHeight = AUTO,
	maxWidth = AUTO,
	maxHeight = AUTO,
	aspectRatio = nil,
	marginTop = ZERO,
	marginRight = ZERO,
	marginBottom = ZERO,
	marginLeft = ZERO,
	paddingTop = ZERO,
	paddingRight = ZERO,
	paddingBottom = ZERO,
	paddingLeft = ZERO,
	borderStart = vector.zero,
	borderEnd = vector.zero,
	hasSizingKeyword = false,
	dependsOnParentWidth = false,
	container = {
		flexDirection = "row",
		flexWrap = "nowrap",
		flexLineCount = 1,
		rowGap = ZERO,
		columnGap = ZERO,
		alignItems = "normal",
		alignContent = "normal",
		justifyContent = "normal",
	},
	item = {
		flexGrow = 0,
		flexShrink = 1,
		flexBasis = AUTO,
		alignSelf = "auto",
	},
}

--- The groups of a parsed style, with the properties in each.
const GROUPS: { [string]: { string } } = {
	container = {
		"flexDirection",
		"flexWrap",
		"flexLineCount",
		"rowGap",
		"columnGap",
		"alignItems",
		"alignContent",
		"justifyContent",
	},
	item = { "flexGrow", "flexShrink", "flexBasis", "alignSelf", "order" },
}

--- Which part of which vector holds each border.
const BORDER_PARTS: { [string]: { read field: string, read unit: vector } } = {
	borderLeft = { field = "borderStart", unit = vector.create(1, 0) },
	borderTop = { field = "borderStart", unit = vector.create(0, 1) },
	borderRight = { field = "borderEnd", unit = vector.create(1, 0) },
	borderBottom = { field = "borderEnd", unit = vector.create(0, 1) },
}

const LONGHANDS: { [string]: { string } } = {
	overflow = { "overflowX", "overflowY" },
	inset = { "top", "right", "bottom", "left" },
	margin = { "marginTop", "marginRight", "marginBottom", "marginLeft" },
	padding = { "paddingTop", "paddingRight", "paddingBottom", "paddingLeft" },
	border = { "borderTop", "borderRight", "borderBottom", "borderLeft" },
	gap = { "rowGap", "columnGap" },
}

const CONTENT_ALIGNMENTS = {
	"normal",
	"stretch",
	"space-between",
	"space-around",
	"space-evenly",
	"start",
	"end",
	"flex-start",
	"flex-end",
	"center",
	"safe start",
	"safe end",
	"safe flex-start",
	"safe flex-end",
	"safe center",
	"unsafe start",
	"unsafe end",
	"unsafe flex-start",
	"unsafe flex-end",
	"unsafe center",
}
const ITEM_ALIGNMENTS = {
	"normal",
	"stretch",
	"baseline",
	"start",
	"end",
	"flex-start",
	"flex-end",
	"self-start",
	"self-end",
	"center",
	"safe start",
	"safe end",
	"safe flex-start",
	"safe flex-end",
	"safe self-start",
	"safe self-end",
	"safe center",
	"unsafe start",
	"unsafe end",
	"unsafe flex-start",
	"unsafe flex-end",
	"unsafe self-start",
	"unsafe self-end",
	"unsafe center",
}

const KEYWORDS: { [string]: { string } } = {
	display = { "flex", "none" },
	boxSizing = { "border-box", "content-box" },
	direction = { "ltr", "rtl" },
	position = { "static", "relative", "absolute", "fixed", "sticky" },
	overflow = { "visible", "clip", "hidden", "scroll" },
	overflowX = { "visible", "clip", "hidden", "scroll" },
	overflowY = { "visible", "clip", "hidden", "scroll" },
	flexDirection = { "row", "row-reverse", "column", "column-reverse" },
	flexWrap = { "nowrap", "wrap", "wrap-reverse", "balance", "wrap-reverse balance" },
	alignItems = ITEM_ALIGNMENTS,
	alignSelf = { "auto", table.unpack(ITEM_ALIGNMENTS) },
	alignContent = CONTENT_ALIGNMENTS,
	justifyContent = CONTENT_ALIGNMENTS,
}

-- Properties grouped by the lengths they accept.
const OFFSETS = {
	"inset",
	"top",
	"right",
	"bottom",
	"left",
	"margin",
	"marginTop",
	"marginRight",
	"marginBottom",
	"marginLeft",
}
const SIZES = { "width", "height", "minWidth", "minHeight", "flexBasis" }
const PREFERRED_SIZES = { "width", "height", "flexBasis" }
const LIMITS = { "minWidth", "minHeight", "maxWidth", "maxHeight" }
const SIZING_KEYWORDS: { [string]: Length.Length } = {
	["min-content"] = Length.MIN_CONTENT,
	["max-content"] = Length.MAX_CONTENT,
	["fit-content"] = Length.FIT_CONTENT,
	stretch = Length.STRETCH,
}
const EXTENTS = {
	"maxWidth",
	"maxHeight",
	"padding",
	"paddingTop",
	"paddingRight",
	"paddingBottom",
	"paddingLeft",
	"gap",
	"rowGap",
	"columnGap",
}
const BORDERS = { "border", "borderTop", "borderRight", "borderBottom", "borderLeft" }

--- The longhands whose percentages, or `stretch`, resolve against the width of the parent.
const WIDTH_BASED = {
	"width",
	"minWidth",
	"maxWidth",
	"flexBasis",
	"left",
	"right",
	"marginTop",
	"marginRight",
	"marginBottom",
	"marginLeft",
	"paddingTop",
	"paddingRight",
	"paddingBottom",
	"paddingLeft",
}

--- Changes the parsed value of one longhand, wherever the parsed style keeps it.
const function setParsed(fields: Fields, longhand: string, value: unknown)
	if table.find(WIDTH_BASED, longhand) then
		const length = value :: vector
		fields.dependsOnParentWidth = Length.isPercentage(length)
			or ((longhand == "width" or longhand == "flexBasis") and length == Length.STRETCH)
	end
	if const part = BORDER_PARTS[longhand] then
		const old = fields[part.field] :: vector
		fields[part.field] = old - old * part.unit + part.unit * (value :: number)
		return
	end
	for name, properties in GROUPS do
		if table.find(properties, longhand) then
			const group = table.clone(fields[name] :: Fields)
			group[longhand] = value
			fields[name] = group
			if longhand == "flexBasis" then
				fields.hasSizingKeyword = Length.isSizingKeyword(value :: vector)
			end
			return
		end
	end
	fields[longhand] = value
	if longhand == "width" or longhand == "height" then
		fields.hasSizingKeyword = Length.isSizingKeyword(value :: vector)
	end
end

--- The defaults, with a property (or everything a shorthand covers) changed.
const function defaultsWith(property: string, value: unknown): Fields
	const fields = table.clone(DEFAULTS)
	for _, name in LONGHANDS[property] or { property } do
		setParsed(fields, name, value)
	end
	return fields
end

--- Every property with a value that is not its default, and what that value parses to.
const function eachProperty(visit: (property: string, value: unknown, parsed: unknown) -> ())
	for property, keywords in KEYWORDS do
		visit(property, keywords[2], keywords[2])
	end
	for _, group in { OFFSETS, SIZES, EXTENTS } do
		for _, property in group do
			visit(property, 7, px(7))
		end
	end
	for _, property in BORDERS do
		visit(property, 7, 7)
	end
	visit("scrollbarWidth", 15, 15)
	visit("aspectRatio", 1.5, 1.5)
	visit("flexLineCount", 3, 3)
	visit("flexGrow", 2.5, 2.5)
	visit("flexShrink", 0, 0)
	visit("order", -2, -2)
end

test.suite("Style.parse", function(suite)
	suite:case("fills in every default", function(assert)
		assert.eq(parse({}), DEFAULTS)
	end)

	suite:case("reads each property into its own fields and no others", function(assert)
		const covered: Fields = {}
		eachProperty(function(property, value, parsed)
			assert.eq(parse({ [property] = value }), defaultsWith(property, parsed))
			covered[property] = true
		end)
		const function checkCovered(fields: Fields)
			for field, value in fields do
				if type(value) == "table" then
					checkCovered(value :: Fields)
				elseif
					field ~= "borderStart"
					and field ~= "borderEnd"
					and field ~= "hasSizingKeyword"
					and field ~= "dependsOnParentWidth"
				then
					assert.that(covered[field] == true, `{field} has no case`)
				end
			end
		end
		checkCovered(parse({ aspectRatio = 1 }))
	end)

	suite:case("reads every keyword", function(assert)
		for property, keywords in KEYWORDS do
			for _, keyword in keywords do
				assert.eq(parse({ [property] = keyword }), defaultsWith(property, keyword))
			end
		end
	end)

	suite:case("reads percentages, auto and negative lengths where CSS allows them", function(assert)
		const function accepts(properties: { string }, inputs: { Flow.LengthInput })
			for _, property in properties do
				for _, input in inputs do
					assert.eq(parse({ [property] = input }), defaultsWith(property, px(input)))
				end
			end
		end
		accepts(OFFSETS, { 0, "50%", "auto", -7, "-50%" })
		accepts(SIZES, { 0, "50%", "auto" })
		accepts(EXTENTS, { 0, "50%" })
	end)

	suite:case("reads sizing keywords in preferred sizes, and content in the flex basis", function(assert)
		for _, property in PREFERRED_SIZES do
			for input, keyword in SIZING_KEYWORDS do
				assert.eq(parse({ [property] = input }), defaultsWith(property, keyword))
			end
		end
		assert.eq(parse({ flexBasis = "content" }), defaultsWith("flexBasis", Length.CONTENT))
		-- Keywords have no size of their own, so they act as `auto` wherever no parent resolves them.
		assert.eq(Length.resolve(Length.CONTENT, 100), nil)
		for _, keyword in SIZING_KEYWORDS do
			assert.eq(Length.resolve(keyword, 100), nil)
		end
	end)

	suite:case("reads numbers as they are", function(assert)
		for _, input in { 0, 0.1, 3, 1e30 } do
			assert.eq(parse({ flexGrow = input }), defaultsWith("flexGrow", input))
			assert.eq(parse({ flexShrink = input }), defaultsWith("flexShrink", input))
		end
		const borders = parse({ borderTop = 1, borderRight = 2, borderBottom = 3, borderLeft = 4 })
		assert.eq(borders.borderStart, vector.create(4, 1))
		assert.eq(borders.borderEnd, vector.create(2, 3))
	end)

	suite:case("reads grouped properties next to any other property", function(assert)
		const grouped: { [string]: boolean } = { gap = true }
		for _, properties in GROUPS do
			for _, property in properties do
				grouped[property] = true
			end
		end
		eachProperty(function(property, value, parsed)
			if not grouped[property] then
				return
			end
			-- All the others at once, and each alone, because the order in which a table is read depends on its keys.
			const all: Fields = { [property] = value }
			eachProperty(function(other, otherValue, otherParsed)
				if grouped[other] then
					return
				end
				all[other] = otherValue
				const expected = defaultsWith(other, otherParsed)
				for _, longhand in LONGHANDS[property] or { property } do
					setParsed(expected, longhand, parsed)
				end
				assert.eq(parse({ [property] = value, [other] = otherValue }), expected)
				assert.eq(parse({ [other] = otherValue, [property] = value }), expected)
			end)
			const style, alone = parse(all), defaultsWith(property, parsed)
			assert.eq(style.container, alone.container)
			assert.eq(style.item, alone.item)
		end)
	end)

	suite:case("shares the groups that a style leaves at their defaults", function(assert)
		const default = Style.parse({})
		const function checkShared(style: Style.Style, container: boolean, item: boolean)
			assert.eq(style.container == default.container, container)
			assert.eq(style.item == default.item, item)
		end
		checkShared(Style.parse({ width = 10, padding = 4 }), true, true)
		for group, properties in GROUPS do
			for _, property in properties do
				eachProperty(function(other, value)
					if other == property then
						const input = { [property] = value } :: unknown
						checkShared(Style.parse(input :: Flow.StyleInput), group ~= "container", group ~= "item")
					end
				end)
			end
		end
	end)

	suite:case("prefers longhands to shorthands, whatever the order they were set in", function(assert)
		for shorthand, longhands in LONGHANDS do
			const isKeyword = KEYWORDS[shorthand] ~= nil
			const isLength = not isKeyword and shorthand ~= "border"
			const common: unknown = if isKeyword then "hidden" else 3
			const own: unknown = if isKeyword then "scroll" else 9
			for _, longhand in longhands do
				const expected = defaultsWith(shorthand, if isLength then px(3) else common)
				setParsed(expected, longhand, if isLength then px(9) else own)

				const shorthandFirst: Fields = {}
				shorthandFirst[shorthand] = common
				shorthandFirst[longhand] = own
				assert.eq(parse(shorthandFirst), expected)

				const longhandFirst: Fields = {}
				longhandFirst[longhand] = own
				longhandFirst[shorthand] = common
				assert.eq(parse(longhandFirst), expected)
			end
		end
	end)

	suite:case("lets a longhand return to the default", function(assert)
		const style = Style.parse({ margin = 4, marginLeft = 0, inset = 4, top = "auto" })
		assert.eq(style.marginLeft, ZERO)
		assert.eq(style.top, AUTO)
	end)

	suite:case("keeps the host's exact aspect ratio", function(assert)
		assert.eq(Style.parse({ aspectRatio = 16 / 9 }).aspectRatio, 16 / 9)
	end)

	suite:case("reads properties that come through a metatable", function(assert)
		eachProperty(function(property, value, parsed)
			const base = { [property] = value }
			assert.eq(parse(setmetatable({}, { __index = base })), defaultsWith(property, parsed))
		end)

		const style = parse(setmetatable({ width = 10 }, { __index = { width = 20, height = 30 } }))
		const expected = defaultsWith("width", px(10))
		expected.height = px(30)
		assert.eq(style, expected)
	end)

	suite:case("neither changes nor keeps the host's table", function(assert)
		const input = table.freeze({ padding = 4, paddingLeft = 8 })
		assert.that(table.isfrozen(parse(input)))
		for _, style in { parse({}), parse({ gap = 4, flexGrow = 1 }) } do
			assert.that(table.isfrozen(style.container :: Fields))
			assert.that(table.isfrozen(style.item :: Fields))
		end

		const reused: Fields = { width = 10 }
		const style = parse(reused)
		reused.width = 20
		assert.eq(style, defaultsWith("width", px(10)))
		assert.eq(reused, { width = 20 })
	end)
end)

test.suite("Style.parse errors", function(suite)
	suite:case("reject unknown properties", function(assert)
		assert.throwsWith('Unknown style property "colour"', parse, { colour = "red" })
		assert.throwsWith('Unknown style property "Width"', parse, { Width = 1 })
		assert.throwsWith("Unknown style property 1", parse, { 12 })
	end)

	suite:case("reject unknown properties whatever else the style has", function(assert)
		const unknownProperty = 'Unknown style property "colour"'
		assert.throwsWith(unknownProperty, parse, { colour = "red", width = 10, height = 20 })
		assert.throwsWith(unknownProperty, parse, { colour = "red", width = -1, height = -1 })
		assert.throwsWith(unknownProperty, parse, setmetatable({ colour = "red" }, { __index = { width = 10 } }))
	end)

	suite:case("reject invalid values that come through a metatable", function(assert)
		eachProperty(function(property)
			const function rejects(style: unknown)
				const _, problem = pcall(parse, style)
				const message = tostring(problem)
				assert.that(string.find(message, `Expected {property} to be `, 1, true) ~= nil, `{property}: {message}`)
				assert.that(string.find(message, ", got boolean", 1, true) ~= nil, `{property}: {message}`)
			end
			const base = { [property] = false }
			rejects(setmetatable({}, { __index = base }))
			-- `getmetatable` returns the value of `__metatable`, even when that is false.
			rejects(setmetatable({}, { __index = base, __metatable = false }))
			rejects(setmetatable({}, {
				__index = function(_, key: string): unknown
					return base[key]
				end,
			}))
		end)
	end)

	suite:case("reject styles that are not tables", function(assert)
		assert.throwsWith("Expected a style to be a table, got string", parse, "flex")
		assert.throwsWith("Expected a style to be a table, got nil", parse, nil)
	end)

	suite:case("reject unknown keywords, listing the known ones", function(assert)
		for property, keywords in KEYWORDS do
			const expected = `Expected {property} to be "{table.concat(keywords, '" or "')}"`
			assert.throwsWith(`{expected}, got "middle"`, parse, { [property] = "middle" })
			assert.throwsWith(`{expected}, got 1`, parse, { [property] = 1 })
			assert.throwsWith(`{expected}, got boolean`, parse, { [property] = false })
		end
		assert.throwsWith('got "block"', parse, { display = "block" })
	end)

	suite:case("reject alignments that a property does not accept", function(assert)
		const function rejects(properties: { string }, values: { string })
			for _, property in properties do
				for _, value in values do
					assert.throwsWith(`, got "{value}"`, parse, { [property] = value })
				end
			end
		end
		const everywhere = { "safe", "safe stretch", "unsafe stretch", "safe normal", "safe auto", "safe  center" }
		rejects({ "alignItems", "alignSelf", "alignContent", "justifyContent" }, everywhere)
		rejects({ "alignItems", "alignContent", "justifyContent" }, { "auto" })
		rejects({ "alignItems", "alignSelf" }, { "safe baseline", "space-between", "safe space-between" })
		rejects({ "alignContent", "justifyContent" }, { "self-start", "safe self-end", "safe space-between" })
	end)

	suite:case("reject lengths that a property does not accept", function(assert)
		const function rejects(properties: { string }, expected: string, inputs: { [string]: unknown })
			for _, property in properties do
				for got, input in inputs do
					assert.throwsWith(`Expected {property} to be {expected}, got {got}`, parse, { [property] = input })
				end
			end
		end
		const malformed: { [string]: unknown } = {
			['"12px"'] = "12px",
			['"none"'] = "none",
			inf = math.huge,
			["-inf"] = -math.huge,
			[tostring(math.nan)] = math.nan,
			["1e+300"] = 1e300,
			[`"{HUGE_PERCENTAGE}"`] = HUGE_PERCENTAGE,
			boolean = false,
			table = {},
			vector = vector.one,
		}
		const negative: { [string]: unknown } = { ["-1"] = -1, ['"-1%"'] = "-1%" }
		const auto: { [string]: unknown } = { ['"auto"'] = "auto" }
		const percent: { [string]: unknown } = { ['"50%"'] = "50%", ['"0%"'] = "0%" }

		const offset = 'a finite number, a finite percentage such as "50%", or "auto"'
		rejects(OFFSETS, offset, malformed)

		const size = 'a non-negative finite number, a non-negative finite percentage such as "50%", or "auto"'
		rejects({ "minWidth", "minHeight" }, size, malformed)
		rejects({ "minWidth", "minHeight" }, size, negative)

		const preferred = 'a non-negative finite number, a non-negative finite percentage such as "50%", "auto", '
			.. '"min-content", "max-content", "fit-content" or "stretch"'
		rejects({ "width", "height" }, preferred, malformed)
		rejects({ "width", "height" }, preferred, negative)
		const basis = 'a non-negative finite number, a non-negative finite percentage such as "50%", "auto", '
			.. '"content", "min-content", "max-content", "fit-content" or "stretch"'
		rejects({ "flexBasis" }, basis, malformed)
		rejects({ "flexBasis" }, basis, negative)

		const extent = 'a non-negative finite number or a non-negative finite percentage such as "50%"'
		rejects(EXTENTS, extent, malformed)
		rejects(EXTENTS, extent, negative)
		rejects(EXTENTS, extent, auto)

		const amounts = { "scrollbarWidth", "flexGrow", "flexShrink", table.unpack(BORDERS) }
		for _, inputs in { malformed, negative, auto, percent } do
			rejects(amounts, "a non-negative finite number", inputs)
		end
	end)

	suite:case("reject sizing keywords where CSS does, saying where they belong", function(assert)
		const everywhere = { "inset", "top", "margin", "marginLeft", "padding", "paddingTop", "gap", "rowGap" }
		for _, property in { table.unpack(LIMITS), table.unpack(everywhere) } do
			for input in SIZING_KEYWORDS do
				assert.throwsWith(
					`, got "{input}". Only width, height and flexBasis accept sizing keywords`,
					parse,
					{ [property] = input }
				)
			end
			assert.throwsWith(`, got "content". Only flexBasis accepts it`, parse, { [property] = "content" })
		end
		for _, property in { "width", "height" } do
			assert.throwsWith(`, got "content". Only flexBasis accepts it`, parse, { [property] = "content" })
		end
		-- Keywords are whole and lower case, as for the other keywords. Sizing functions have no keyword to stand for.
		for _, property in { table.unpack(PREFERRED_SIZES), table.unpack(LIMITS) } do
			for _, input in { "Min-Content", " stretch", "stretch ", "fit-content ()", "max-content min-content" } do
				assert.throwsWith(`, got "{input}"`, parse, { [property] = input })
			end
		end
		-- Only a preferred size has a keyword that comes close.
		for _, input in { "fit-content(50px)", "fit-content(50%)", "fit-content( 10px )" } do
			for _, property in PREFERRED_SIZES do
				assert.throwsWith(
					`, got "{input}". Sizing functions are not accepted: use "fit-content", or a maximum`,
					parse,
					{ [property] = input }
				)
			end
			for _, property in { table.unpack(LIMITS), "margin" } do
				assert.throwsWith(`, got "{input}". Sizing functions are not accepted`, parse, { [property] = input })
			end
		end
	end)

	suite:case("reject aspect ratios that are not positive and finite in 32 bits", function(assert)
		for _, input in { 0, -1, math.huge, math.nan, 1e300, 1e-300, "auto", "16/9", false } :: { unknown } do
			const got = if type(input) == "string"
				then `"{input}"`
				elseif input == false then "boolean"
				else tostring(input)
			const expected = `Expected aspectRatio to be a finite number above 0, got {got}`
			assert.throwsWith(expected, parse, { aspectRatio = input })
		end
	end)

	suite:case("reject line counts that are not whole numbers of at least 1", function(assert)
		for _, input in { 0, -1, 1.5, math.huge, math.nan, "2", false } :: { unknown } do
			const got = if type(input) == "string"
				then `"{input}"`
				elseif input == false then "boolean"
				else tostring(input)
			const expected = `Expected flexLineCount to be a whole number of at least 1, got {got}`
			assert.throwsWith(expected, parse, { flexLineCount = input })
		end
	end)

	suite:case("reads large line counts", function(assert)
		assert.eq(Style.parse({ flexLineCount = 10000 }).container.flexLineCount, 10000)
	end)

	suite:case("reject orders that are not finite whole numbers", function(assert)
		for _, input in { 0.5, -1.5, math.huge, -math.huge, math.nan, "1", true } :: { unknown } do
			const got = if type(input) == "string"
				then `"{input}"`
				elseif input == true then "boolean"
				else tostring(input)
			assert.throwsWith(`Expected order to be a finite whole number, got {got}`, parse, { order = input })
		end
	end)

	suite:case(
		"read negative and large orders, clamp them as Chrome does, and keep no field for an order of 0",
		function(assert)
			assert.eq(Style.parse({ order = -3 }).item.order, -3)
			assert.eq(Style.parse({ order = 2 ^ 31 - 1 }).item.order, 2 ^ 31 - 1)
			assert.eq(Style.parse({ order = -2 ^ 31 }).item.order, -2 ^ 31)
			-- Chrome clamps orders to the range of a 32-bit integer.
			assert.eq(Style.parse({ order = 2 ^ 40 }).item.order, 2 ^ 31 - 1)
			assert.eq(Style.parse({ order = -2 ^ 40 }).item.order, -2 ^ 31)
			assert.eq(Style.parse({ order = 0, flexGrow = 1 }).item.order, nil)
			assert.that(Style.equals(Style.parse({ order = 0 }), Style.parse({})))
			-- Setting only the default shares the table of defaults.
			assert.that(rawequal(Style.parse({ order = 0 }).item, Style.parse({}).item))
			assert.that(rawequal(Style.parse({ order = -0 }).item, Style.parse({}).item))
			assert.that(not Style.equals(Style.parse({ order = 1 }), Style.parse({})))
		end
	)

	suite:case("reject an invalid shorthand even when longhands override it", function(assert)
		const input = { padding = -1, paddingTop = 0, paddingRight = 0, paddingBottom = 0, paddingLeft = 0 }
		assert.throwsWith("got -1", parse, input)
	end)

	suite:case("point at the caller, or at the caller's caller when asked", function(assert)
		const node = {}
		function node.setStyle(style: Flow.StyleInput)
			Style.parse(style, 2)
		end

		-- One input for each place that raises an error.
		const inputs: { unknown } =
			{ { width = -1 }, { display = "x" }, { aspectRatio = 0 }, { gap = -1 }, { colour = 1 }, 12 }
		for _, untyped in inputs do
			const input = untyped :: Flow.StyleInput
			local line = 0
			const _, direct = pcall(function()
				line = debug.info(1, "l") + 1
				Style.parse(input)
			end)
			assert.that(string.find(tostring(direct), `style.test.luau:{line}: `, 1, true) ~= nil, tostring(direct))

			const _, nested = pcall(function()
				line = debug.info(1, "l") + 1
				node.setStyle(input)
			end)
			assert.that(string.find(tostring(nested), `style.test.luau:{line}: `, 1, true) ~= nil, tostring(nested))
		end
	end)
end)

test.suite("Style.equals", function(suite)
	suite:case("holds for styles with the same meaning", function(assert)
		assert.that(equals(parse({}), parse({})))
		assert.that(equals(parse({}), parse({ display = "flex", margin = 0, width = "auto" })))
		const longhands = { paddingTop = 4, paddingRight = 4, paddingBottom = 4, paddingLeft = 4 }
		assert.that(equals(parse({ padding = 4 }), parse(longhands)))
		assert.that(equals(parse({ gap = 4 }), parse({ rowGap = 4, columnGap = 4 })))
		-- These groups have their own tables, with the same contents as the shared ones.
		assert.that(equals(parse({}), parse({ gap = 0, flexShrink = 1 })))
		eachProperty(function(property, value)
			assert.that(equals(parse({ [property] = value }), parse({ [property] = value })), property)
		end)
	end)

	suite:case("fails when any one property differs, in either direction", function(assert)
		const default = parse({})
		eachProperty(function(property, value)
			const changed = parse({ [property] = value })
			assert.that(not equals(default, changed), property)
			assert.that(not equals(changed, default), property)
		end)
	end)

	suite:case("tells apart lengths of different kinds", function(assert)
		assert.that(not equals(parse({ width = 0 }), parse({ width = "0%" })))
		assert.that(not equals(parse({ width = 0 }), parse({ width = "auto" })))
		const keywords = { "auto", "content", "min-content", "max-content", "fit-content", "stretch" }
		for _, a in keywords do
			for _, b in keywords do
				assert.eq(equals(parse({ flexBasis = a }), parse({ flexBasis = b })), a == b)
			end
			if a ~= "content" then
				assert.that(equals(parse({ width = a, height = a }), parse({ width = a, height = a })))
				assert.that(not equals(parse({ width = a }), parse({ height = a })) or a == "auto")
				assert.that(not equals(parse({ width = a }), parse({ width = 0 })))
			end
		end
		assert.that(not equals(parse({ aspectRatio = 1 }), parse({ aspectRatio = 2 })))
	end)
end)
