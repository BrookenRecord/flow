--- Converts one of Taffy's XML test cases to Luau source. Raises an error for anything it does not understand, so that
--- no part of a case can go missing.

type Element = {
	name: string,
	--- Attribute names in the order they were written.
	order: { string },
	attributes: { [string]: string },
	children: { Element },
	text: string,
}

--- The attributes of `<div>` and `<text>` that Taffy's runner, `tests/xml.rs`, reads.
const STYLE_ATTRIBUTES = [[
	display direction box-sizing overflow-x overflow-y scrollbar-width contain float clear position writing-mode
	width height min-width min-height max-width max-height aspect-ratio top left bottom right
	margin-top margin-left margin-bottom margin-right padding-top padding-left padding-bottom padding-right
	border-top border-left border-bottom border-right column-gap row-gap
	align-items align-self align-content justify-items justify-self justify-content text-align
	flex-direction flex-wrap flex-line-count flex-grow flex-shrink flex-basis
	grid-auto-flow grid-lanes-direction fit-tolerance grid-template-rows grid-template-columns grid-auto-rows
	grid-auto-columns grid-row-start grid-row-end grid-column-start grid-column-end
]]

const NUMBER = "^-?%d+%.?%d*$"

--- The style attributes that take the sizes of several grid tracks.
const TRACK_ATTRIBUTES = { "grid-template-rows", "grid-template-columns" }
--- The style attributes that say where a grid item starts or ends.
const GRID_LINE_ATTRIBUTES = { "grid-row-start", "grid-row-end", "grid-column-start", "grid-column-end" }

--- Zero-width spaces, which are where the lines of Taffy's texts may break.
const BREAK = "\u{200B}"

const function isBlank(text: string): boolean
	return string.find(text, "^%s*$") ~= nil
end

--- Parses the part of XML that the cases use: elements, double-quoted attributes and plain text. Comments, entities and
--- declarations are errors.
const function parse(source: string): Element
	local position = 1

	const function fail(problem: string): never
		const _, newlines = string.gsub(string.sub(source, 1, position - 1), "\n", "")
		error(`line {newlines + 1}: {problem}`, 0)
	end

	--- Moves past a pattern if it comes next, and returns its capture.
	const function take(pattern: string): string?
		const _, last, capture = string.find(source, `^{pattern}`, position)
		if last then
			position = last + 1
		end
		return capture :: string?
	end

	const function parseElement(): Element
		const name = take("<(%a[%w-]*)") or fail("expected an element")
		const element: Element = { name = name, order = {}, attributes = {}, children = {}, text = "" }
		while const attribute = take("%s+([%a_][%w_-]*)=") do
			if element.attributes[attribute] then
				fail(`attribute {attribute} appears twice`)
			end
			element.attributes[attribute] = take('"([^"<&]*)"') or fail(`cannot read the value of {attribute}`)
			table.insert(element.order, attribute)
		end
		if take("%s*(/>)") then
			return element
		elseif not take("%s*(>)") then
			fail(`cannot read the attributes of <{name}>`)
		end

		element.text = take("([^<&]*)") or ""
		while string.find(source, "^<%a", position) do
			table.insert(element.children, parseElement())
			element.text ..= take("([^<&]*)") or ""
		end
		if take("</([%w-]+)%s*>") ~= name then
			fail(`expected </{name}>`)
		end
		return element
	end

	take("(%s*)")
	const root = parseElement()
	take("(%s*)")
	if position <= #source then
		fail("expected nothing after the first element")
	end
	return root
end

--- Raises an error unless an element has exactly these attributes, and no text.
const function expectAttributes(element: Element, names: { string })
	for _, name in names do
		if not element.attributes[name] then
			error(`<{element.name}> has no {name}`, 0)
		end
	end
	for _, name in element.order do
		if not table.find(names, name) then
			error(`unknown attribute {name} in <{element.name}>`, 0)
		end
	end
	if not isBlank(element.text) then
		error(`unexpected text in <{element.name}>`, 0)
	end
end

--- Raises an error unless an element has exactly these children, in this order.
const function expectChildren(element: Element, names: { string })
	const actual: { string } = {}
	for _, child in element.children do
		table.insert(actual, `<{child.name}>`)
	end
	const expected = if #names == 0 then "" else `<{table.concat(names, "><")}>`
	if table.concat(actual) ~= expected then
		error(`expected <{element.name}> to contain "{expected}", got "{table.concat(actual)}"`, 0)
	end
end

const function expectNumber(element: Element, name: string): string
	const value = element.attributes[name]
	if not string.find(value, NUMBER) then
		error(`expected {name} in <{element.name}> to be a number, got "{value}"`, 0)
	end
	return value
end

--- Whether a value is a list of sizes in pixels, such as `40px 12.5px`. Line names, functions and flexible tracks are not
--- understood.
const function isTrackList(value: string): boolean
	for _, track in string.split(value, " ") do
		if not string.find(track, "^%d+%.?%d*px$") then
			return false
		end
	end
	return true
end

const function expectTracks(element: Element, name: string): string
	const value = element.attributes[name]
	if not isTrackList(value) then
		error(`expected {name} in <{element.name}> to be a list of sizes in pixels, got "{value}"`, 0)
	end
	return value
end

--- Writes pixels and plain numbers as numbers, with the same digits, and everything else as strings: percentages,
--- keywords, and the lists and spans of grids.
const function convertValue(element: Element, name: string): string
	const value = element.attributes[name]
	const digits = string.gsub(value, "px$", "")
	if string.find(digits, NUMBER) then
		return digits
	elseif table.find(GRID_LINE_ATTRIBUTES, name) and not string.find(value, "^span [1-9]%d*$") then
		error(`expected {name} in <{element.name}> to be a number or a span, got "{value}"`, 0)
	elseif string.find(value, "^%a[%a -]*$") or string.find(string.gsub(value, "%%$", ""), NUMBER) then
		return `"{value}"`
	elseif table.find(TRACK_ATTRIBUTES, name) and isTrackList(value) then
		return `"{value}"`
	elseif table.find(GRID_LINE_ATTRIBUTES, name) then
		return `"{value}"`
	end
	error(`cannot convert {name}="{value}" in <{element.name}>`, 0)
end

const function convertChildren(element: Element, convert: (Element) -> string): string
	if #element.children == 0 then
		return ""
	end
	const children: { string } = {}
	for _, child in element.children do
		table.insert(children, `{convert(child)},\n`)
	end
	return `, children = \{\n{table.concat(children)}}`
end

const function convertInput(element: Element): string
	if element.name ~= "div" and element.name ~= "text" then
		error(`unknown element <{element.name}> in <input>`, 0)
	end
	const style: { string } = {}
	for _, name in element.order do
		if not string.find(` {string.gsub(STYLE_ATTRIBUTES, "%s+", " ")}`, ` {name} `, 1, true) then
			error(`unknown attribute {name} in <{element.name}>`, 0)
		end
		const property = string.gsub(name, "-(%a)", string.upper)
		table.insert(style, `{property} = {convertValue(element, name)}`)
	end

	local text = ""
	if element.name == "text" then
		expectChildren(element, {})
		const content = string.gsub(string.match(element.text, "^%s*(.-)%s*$") or "", BREAK, "\0")
		if string.find(content, "[^%w%z]") then
			error("expected the text to be letters and digits, with zero-width spaces between words", 0)
		end
		text = `, text = "{string.gsub(content, "%z", " ")}"`
	elseif not isBlank(element.text) then
		error("unexpected text in <div>", 0)
	end
	-- StyLua gives every field its own line when a table starts with a line break. Without the breaks, it formats some nested
	-- tables differently the second time.
	return `\{\nstyle = \{ {table.concat(style, ", ")} }{text}{convertChildren(element, convertInput)} }`
end

const function convertExpected(element: Element): string
	if element.name ~= "node" then
		error(`unknown element <{element.name}> in <expectations>`, 0)
	end
	const names = { "x", "y", "width", "height" }
	if element.attributes.scroll_width or element.attributes.scroll_height then
		table.insert(names, "scroll_width")
		table.insert(names, "scroll_height")
	end
	local tracks: { string } = {}
	if element.attributes["resolved-rows"] or element.attributes["resolved-columns"] then
		tracks = { "resolved-rows", "resolved-columns" }
	end
	expectAttributes(element, table.move(tracks, 1, #tracks, #names + 1, table.clone(names)))
	const layout: { string } = {}
	for _, name in names do
		table.insert(layout, `{string.gsub(name, "_(%a)", string.upper)} = {expectNumber(element, name)}`)
	end
	for _, name in tracks do
		table.insert(layout, `{string.gsub(name, "-(%a)", string.upper)} = "{expectTracks(element, name)}"`)
	end
	const start = if #element.children > 0 then "{\n" else "{ "
	return `{start}{table.concat(layout, ", ")}{convertChildren(element, convertExpected)} }`
end

const function convertSpace(viewport: Element, name: string): string
	const value = convertValue(viewport, name)
	if not tonumber(value) and value ~= '"max-content"' and value ~= '"min-content"' then
		error(`cannot convert {name}={value} in <viewport>`, 0)
	end
	return value
end

--- Returns the source of a table of type `harness.Case`. `name` is the one the case should have.
const function convert(name: string, xml: string): string
	const root = parse(xml)
	if root.name ~= "test" then
		error(`expected <test>, got <{root.name}>`, 0)
	end
	expectAttributes(root, { "name", "use-rounding" })
	expectChildren(root, { "viewport", "input", "expectations" })
	if root.attributes.name ~= name then
		error(`expected the case to have the name of its file, got "{root.attributes.name}"`, 0)
	end
	const rounding = root.attributes["use-rounding"]
	if rounding ~= "true" and rounding ~= "false" then
		error(`expected use-rounding to be true or false, got "{rounding}"`, 0)
	end

	const viewport, input, expectations = root.children[1], root.children[2], root.children[3]
	expectAttributes(viewport, { "width", "height" })
	expectChildren(viewport, {})
	expectAttributes(input, {})
	expectAttributes(expectations, {})
	if #input.children ~= 1 or #expectations.children ~= 1 then
		error("expected one root in <input> and one in <expectations>", 0)
	end
	const lines = {
		"{",
		`name = "{name}",`,
		`rounding = {rounding},`,
		`viewport = \{ width = {convertSpace(viewport, "width")}, height = {convertSpace(viewport, "height")} },`,
		`input = {convertInput(input.children[1])},`,
		`expected = {convertExpected(expectations.children[1])},`,
		"}",
	}
	return table.concat(lines, "\n")
end

return convert
