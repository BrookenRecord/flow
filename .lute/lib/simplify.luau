--- Makes trees simpler one step at a time, to find out what a difference between layouts needs.

const harness = require("../../tests/conformance/harness")

type Input = harness.Input
type Style = { [string]: unknown }

--- What a child stops having when it becomes the root, because only a parent reads it or the page sets it.
const ITEM_PROPERTIES =
	{ "alignSelf", "bottom", "flexBasis", "flexGrow", "flexShrink", "left", "order", "position", "right", "top" }

--- What numbers become, so that trees which differ in them alone end up the same. Lengths become 10.
const COMMON_NUMBERS: { [string]: number } = { aspectRatio = 2, flexGrow = 1, flexShrink = 1 }

const function copyStyle(style: { read [string]: unknown }): Style
	const copy: Style = {}
	for property, value in style do
		copy[property] = value
	end
	return copy
end

--- Returns what a style value can be replaced with, or nil: a simpler feature, or the same number as in other trees.
const function simplerValue(property: string, value: unknown): unknown
	const common = COMMON_NUMBERS[property] or 10
	if type(value) == "number" then
		return if property ~= "order" and value ~= 0 and value ~= common then common else nil
	elseif type(value) ~= "string" then
		return nil
	elseif string.match(value, "%%$") then
		return if value ~= "50%" then "50%" else nil
	end
	return string.match(value, "^safe (.+)$") or string.match(value, "^(.+)%-reverse$")
end

const function simplifyStyle(input: Input, isRoot: boolean, out: { Input })
	const function add(property: string, value: unknown)
		const style = copyStyle(input.style)
		style[property] = value
		table.insert(out, { style = style, text = input.text, children = input.children })
	end
	for property, value in input.style do
		-- The page positions every root. Without a position in the style, Flow's would not contain absolute boxes.
		if not (isRoot and property == "position") then
			add(property, nil)
		end
		if const simpler = simplerValue(property, value) then
			add(property, simpler)
		end
	end
end

const function simplifyText(input: Input, words: string, out: { Input })
	table.insert(out, { style = input.style })
	if words ~= "H" then
		table.insert(out, { style = input.style, text = "H" })
	end
	if const rest = string.match(words, "^%S+ (.+)$") then
		table.insert(out, { style = input.style, text = rest })
	end
end

const function asRoot(input: Input, position: unknown): Input
	const style = copyStyle(input.style)
	for _, property in ITEM_PROPERTIES do
		style[property] = nil
	end
	style.position = position
	return { style = style, text = input.text, children = input.children }
end

--- Returns every tree that is one step simpler: without a child, a style or a word, or with a simpler value. They share
--- the parts that are the same. Repeating this ends, because no step brings back what another removes.
const function simplify(input: Input, isRoot: boolean): { Input }
	const out: { Input } = {}
	simplifyStyle(input, isRoot, out)
	if const words = input.text then
		simplifyText(input, words, out)
	end
	const children = input.children
	if not children then
		return out
	end
	if not isRoot then
		table.insert(out, { style = input.style })
	elseif #children == 1 and children[1].children then
		table.insert(out, asRoot(children[1], input.style.position))
	end
	for index, child in children do
		if #children > 1 then
			const others = table.clone(children)
			table.remove(others, index)
			table.insert(out, { style = input.style, children = others })
		end
		for _, simpler in simplify(child, false) do
			const changed = table.clone(children)
			changed[index] = simpler
			table.insert(out, { style = input.style, children = changed })
		end
	end
	return out
end

--- As `simplify`, for a whole tree. The results have the name of the tree.
return function(tree: harness.Tree): { harness.Tree }
	const trees: { harness.Tree } = {}
	for _, input in simplify(tree.input, true) do
		table.insert(trees, { name = tree.name, viewport = tree.viewport, input = input })
	end
	return trees
end
