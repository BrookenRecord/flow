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
	borderTop = ZERO,
	borderRight = ZERO,
	borderBottom = ZERO,
	borderLeft = ZERO,
}

const LONGHANDS: { [string]: { string } } = {
	overflow = { "overflowX", "overflowY" },
	inset = { "top", "right", "bottom", "left" },
	margin = { "marginTop", "marginRight", "marginBottom", "marginLeft" },
	padding = { "paddingTop", "paddingRight", "paddingBottom", "paddingLeft" },
	border = { "borderTop", "borderRight", "borderBottom", "borderLeft" },
}

const KEYWORDS: { [string]: { string } } = {
	display = { "flex", "none" },
	boxSizing = { "border-box", "content-box" },
	direction = { "ltr", "rtl" },
	position = { "static", "relative", "absolute", "fixed", "sticky" },
	overflow = { "visible", "clip", "hidden", "scroll" },
	overflowX = { "visible", "clip", "hidden", "scroll" },
	overflowY = { "visible", "clip", "hidden", "scroll" },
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
const SIZES = { "width", "height", "minWidth", "minHeight" }
const EXTENTS = { "maxWidth", "maxHeight", "padding", "paddingTop", "paddingRight", "paddingBottom", "paddingLeft" }
const BORDERS = { "border", "borderTop", "borderRight", "borderBottom", "borderLeft" }

--- The defaults, with a property (or everything a shorthand covers) changed.
const function defaultsWith(property: string, value: unknown): Fields
	const fields = table.clone(DEFAULTS)
	for _, name in LONGHANDS[property] or { property } do
		fields[name] = value
	end
	return fields
end

--- Every property with a value that is not its default, and what that value parses to.
const function eachProperty(visit: (property: string, value: unknown, parsed: unknown) -> ())
	for property, keywords in KEYWORDS do
		visit(property, keywords[2], keywords[2])
	end
	for _, group in { OFFSETS, SIZES, EXTENTS, BORDERS } do
		for _, property in group do
			visit(property, 7, px(7))
		end
	end
	visit("scrollbarWidth", 15, 15)
	visit("aspectRatio", 1.5, 1.5)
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
		for field in parse({ aspectRatio = 1 }) do
			assert.that(covered[field] == true, `{field} has no case`)
		end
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
		accepts(BORDERS, { 0 })
	end)

	suite:case("prefers longhands to shorthands, whatever the order they were set in", function(assert)
		for shorthand, longhands in LONGHANDS do
			const isKeyword = KEYWORDS[shorthand] ~= nil
			const common: unknown = if isKeyword then "hidden" else 3
			const own: unknown = if isKeyword then "scroll" else 9
			for _, longhand in longhands do
				const expected = defaultsWith(shorthand, if isKeyword then common else px(3))
				expected[longhand] = if isKeyword then own else px(9)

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
			assert.throwsWith(`{expected}, got "auto"`, parse, { [property] = "auto" })
			assert.throwsWith(`{expected}, got 1`, parse, { [property] = 1 })
			assert.throwsWith(`{expected}, got boolean`, parse, { [property] = false })
		end
		assert.throwsWith('got "block"', parse, { display = "block" })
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
		rejects(SIZES, size, malformed)
		rejects(SIZES, size, negative)

		const extent = 'a non-negative finite number or a non-negative finite percentage such as "50%"'
		rejects(EXTENTS, extent, malformed)
		rejects(EXTENTS, extent, negative)
		rejects(EXTENTS, extent, auto)

		const pixels = { "scrollbarWidth", table.unpack(BORDERS) }
		for _, inputs in { malformed, negative, auto, percent } do
			rejects(pixels, "a non-negative finite number", inputs)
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
		const inputs: { unknown } = { { width = -1 }, { display = "x" }, { aspectRatio = 0 }, { colour = 1 }, 12 }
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
		assert.that(not equals(parse({ aspectRatio = 1 }), parse({ aspectRatio = 2 })))
	end)
end)
