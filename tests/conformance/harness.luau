--- Runs recorded test cases: builds each tree through Flow's public API, lays it out, and compares the result with
--- Chrome's. Checks positions, sizes and scroll sizes with the tolerance of Taffy's runner, `tests/xml.rs`, and the used
--- margins, padding and borders where the recording has them. Positions are compared from the parent, which is where Flow
--- measures them from.

const Flow = require("../../src")
const text = require("../support/text")

type Node = Flow.Node

--- A node to create. The style is not a `Flow.StyleInput`, because cases may use properties that Flow rejects. One of
--- them, `writingMode`, goes to the measure function instead.
export type Input = {
	read style: { read [string]: unknown },
	--- Spaces are where lines may break. They take no room.
	read text: string?,
	read children: { Input }?,
}

--- Where Chrome put a node.
export type Expected = {
	read x: number,
	read y: number,
	read width: number,
	read height: number,
	--- How far the node can be scrolled: `scrollWidth - clientWidth` in a browser, and the same for the height.
	read scrollWidth: number?,
	read scrollHeight: number?,
	--- The used margins, padding and borders. Taffy does not record them.
	read marginLeft: number?,
	read marginTop: number?,
	read marginRight: number?,
	read marginBottom: number?,
	read paddingLeft: number?,
	read paddingTop: number?,
	read paddingRight: number?,
	read paddingBottom: number?,
	read borderLeft: number?,
	read borderTop: number?,
	read borderRight: number?,
	read borderBottom: number?,
	--- The sizes of a grid's tracks, such as `"40px 12.5px"`. Nothing compares them, so a case that has them always fails.
	read resolvedRows: string?,
	read resolvedColumns: string?,
	read children: { Expected }?,
}

export type Case = {
	read name: string,
	read rounding: boolean,
	read viewport: { read width: Flow.AvailableSpace, read height: Flow.AvailableSpace },
	read input: Input,
	read expected: Expected,
	--- Whether `expected` gives the scroll sizes, margins, padding and borders of every node, leaving out only those that
	--- are 0. Chrome gives scroll sizes in whole pixels, so they are compared with a layout that rounds. Taffy records
	--- them only for scroll containers.
	read leavesOutZeros: boolean?,
}

--- A tree for `lute run recordChrome` to lay out in Chrome, in a window of the given size, which becomes a case.
export type Tree = {
	read name: string,
	read viewport: { read width: number, read height: number },
	read input: Input,
	--- Whether Chrome lays out the root in flow, as Flow does, so that absolute boxes with no positioned ancestor are placed
	--- in the window. By default the root is an absolute box at the corner of the window, which contains them itself, and
	--- which Chrome can give another width than a box in flow if it has an aspect ratio.
	read isRootInFlow: boolean?,
}

--- The test of one case. `run` returns what went wrong, or nil.
--- `isUnsupported` says that a skipped case is expected to raise an error, because it uses a feature that Flow lacks.
--- `isScrollSkipped` says that only the scroll sizes of the case are expected to differ.
--- `findDifferences` returns every way in which the case differs from Chrome, also where a skip expects it to, or nil.
export type Check = {
	read name: string,
	read isSkipped: boolean,
	read isUnsupported: boolean,
	read isScrollSkipped: boolean,
	read run: () -> string?,
	read findDifferences: () -> string?,
}

const TOLERANCE = 0.1

--- Separates the writing mode from the style. Only the mode that the cases use is supported, and only for text.
const function splitStyle(input: Input): ({ read [string]: unknown }, "vertical-lr"?)
	const writingMode = input.style.writingMode
	if writingMode == nil then
		return input.style, nil
	elseif writingMode ~= "vertical-lr" then
		error(`The harness does not support writing mode {tostring(writingMode)}`, 0)
	elseif not input.text then
		error("The harness supports writing modes only for text", 0)
	end
	const style: { [string]: unknown } = {}
	for property, value in input.style do
		if property ~= "writingMode" then
			style[property] = value
		end
	end
	return style, "vertical-lr"
end

--- Creates the nodes of a tree through Flow's public API.
const function build(input: Input): Node
	const children: { Node } = {}
	for _, child in input.children or {} do
		table.insert(children, build(child))
	end
	const style, writingMode = splitStyle(input)
	-- `Node.new` raises an error for properties and values it does not know.
	const node = Flow.Node.new(style :: Flow.StyleInput, children)
	if const words = input.text then
		node:setMeasure(text(words, nil, writingMode))
	end
	return node
end

--- The size of the content beyond the area it can be seen through, as `scrollWidth - clientWidth` in a browser: what
--- Taffy records. The area is the box inside its border and scrollbars, which hosts know from the style.
const function scrollRange(layout: Flow.Layout, style: { read [string]: unknown }): vector
	const scrollbarWidth = style.scrollbarWidth
	const thickness = if type(scrollbarWidth) == "number" then scrollbarWidth else 0
	const function scrolls(axis: unknown): boolean
		return (axis or style.overflow) == "scroll"
	end
	-- A vertical scrollbar takes up width, and a horizontal one takes up height.
	const scrollbar = vector.create(
		if scrolls(style.overflowY) then thickness else 0,
		if scrolls(style.overflowX) then thickness else 0
	)
	const border = vector.create(layout.borderLeft + layout.borderRight, layout.borderTop + layout.borderBottom)
	const client = vector.max(vector.create(layout.width, layout.height) - border - scrollbar, vector.zero)
	return vector.create(layout.scrollWidth, layout.scrollHeight) - client
end

--- Chrome's position of a node on the page, from its recorded positions, by the node. Recorded positions of out-of-flow
--- nodes are from their containing block: the nearest ancestor that is positioned, or the window for fixed nodes and where
--- there is none. Those of hidden nodes are 0. Flow's are from the parent, as for every other node.
const function findPositions(
	node: Node,
	expected: Expected,
	parent: vector,
	positioned: vector,
	window: vector,
	positions: { [Node]: vector }
)
	const recorded = vector.create(expected.x, expected.y)
	const position = node._style.position
	const isHidden = node._style.display == "none"
	const origin = if isHidden
		then parent
		elseif position == "absolute" then positioned
		elseif position == "fixed" then window
		else parent
	const onPage = origin + recorded
	positions[node] = onPage
	const contains = isHidden or position ~= "static"
	const positionedBelow = if contains then onPage else positioned
	const windowBelow = if isHidden then onPage else window
	for index, child in node._children do
		if const expectedChild = (expected.children or {})[index] then
			findPositions(child, expectedChild, onPage, positionedBelow, windowBelow, positions)
		end
	end
end

--- What a comparison checks: boxes, which are positions, sizes, margins, padding and borders, or scroll sizes, or both.
type Part = "boxes" | "scroll sizes" | "both"

--- Compares the layout below `node` with what was expected. `missing` is what a scroll size, margin, padding or border
--- that is not recorded stands for, or nil where such a value is not compared.
const function compare(
	node: Node,
	input: Input,
	expected: Expected,
	path: string,
	problems: { string },
	positions: { [Node]: vector },
	part: Part,
	missing: number?
)
	const function check(name: string, expectedValue: number, actual: number)
		-- Written so that NaN is a mismatch.
		if not (math.abs(expectedValue - actual) < TOLERANCE) then
			table.insert(problems, `{path}: expected {name} {expectedValue}, got {actual}`)
		end
	end
	const function checkRecorded(name: string, recorded: number?, actual: number)
		if const expectedValue = recorded or missing then
			check(name, expectedValue, actual)
		end
	end
	const layout = node.layout
	if part ~= "scroll sizes" then
		const parent = node._parent
		const position = if parent then positions[node] - positions[parent] else vector.create(expected.x, expected.y)
		check("x", position.x, layout.x)
		check("y", position.y, layout.y)
		check("width", expected.width, layout.width)
		check("height", expected.height, layout.height)
		-- Flow does not publish margins, so they come from the private fields.
		const marginStart, marginEnd = node._marginStart, node._marginEnd
		checkRecorded("marginLeft", expected.marginLeft, marginStart.x)
		checkRecorded("marginTop", expected.marginTop, marginStart.y)
		checkRecorded("marginRight", expected.marginRight, marginEnd.x)
		checkRecorded("marginBottom", expected.marginBottom, marginEnd.y)
		checkRecorded("paddingLeft", expected.paddingLeft, layout.paddingLeft)
		checkRecorded("paddingTop", expected.paddingTop, layout.paddingTop)
		checkRecorded("paddingRight", expected.paddingRight, layout.paddingRight)
		checkRecorded("paddingBottom", expected.paddingBottom, layout.paddingBottom)
		checkRecorded("borderLeft", expected.borderLeft, layout.borderLeft)
		checkRecorded("borderTop", expected.borderTop, layout.borderTop)
		checkRecorded("borderRight", expected.borderRight, layout.borderRight)
		checkRecorded("borderBottom", expected.borderBottom, layout.borderBottom)
		if expected.resolvedRows or expected.resolvedColumns then
			table.insert(problems, `{path}: expected grid track sizes, which the harness does not compare`)
		end
	end
	if part ~= "boxes" then
		const scroll = scrollRange(layout, input.style)
		checkRecorded("scrollWidth", expected.scrollWidth, scroll.x)
		checkRecorded("scrollHeight", expected.scrollHeight, scroll.y)
	end

	const expectedChildren = expected.children or {}
	if #node._children ~= #expectedChildren then
		table.insert(problems, `{path}: expected {#expectedChildren} children, got {#node._children}`)
	end
	for index = 1, math.min(#node._children, #expectedChildren) do
		compare(
			node._children[index],
			(input.children or {})[index],
			expectedChildren[index],
			`{path}.children[{index}]`,
			problems,
			positions,
			part,
			missing
		)
	end
end

--- Lays out a case and returns what differs from Chrome, or nil. The second result says that an error was raised instead,
--- and then the first describes it.
const function run(case: Case, part: Part): (string?, boolean)
	const problems: { string } = {}
	const succeeded, problem = pcall(function()
		const root = build(case.input)
		const options = { width = case.viewport.width, height = case.viewport.height, rounding = case.rounding }
		Flow.computeLayout(root, options)
		const positions: { [Node]: vector } = {}
		findPositions(root, case.expected, vector.zero, vector.zero, vector.zero, positions)
		if not case.leavesOutZeros then
			compare(root, case.input, case.expected, "root", problems, positions, part, nil)
			return
		end
		if part ~= "scroll sizes" then
			compare(root, case.input, case.expected, "root", problems, positions, "boxes", 0)
		end
		if part ~= "boxes" then
			Flow.computeLayout(root, { width = options.width, height = options.height, rounding = true })
			compare(root, case.input, case.expected, "root", problems, positions, "scroll sizes", 0)
		end
	end)
	if not succeeded then
		return `Error: {tostring(problem)}`, true
	end
	return if #problems > 0 then table.concat(problems, "\n") else nil, false
end

--- Whether an error says that a style uses block or grid layout, which cases may be skipped for.
const function isUnsupportedError(problem: string): boolean
	return string.find(problem, 'Expected display to be .+, got "block"') ~= nil
		or string.find(problem, 'Expected display to be .+, got "grid"') ~= nil
		or string.find(problem, 'Unknown style property "grid', 1, true) ~= nil
end

--- Returns the name that a case shares with the other recordings of the same tree: its own without the box sizing and
--- direction at the end, such as `__border_box_ltr`.
const function groupOf(name: string): string?
	return string.match(name, "^(.+)__%a+_box_%a+$")
end

--- Returns one check for each case. `skips` maps the names of cases that should fail to the reason, or the name of a
--- group when all of its cases should. A skipped case still runs, and its check fails when the case passes. It has to lay
--- out without an error, unless its reason is a key of `unsupported`: then Flow has to reject its style instead.
---
--- `scrollSkips` is the same for cases whose scroll sizes alone should differ. Everything else about them is compared
--- as usual, and their check fails when the scroll sizes match too.
const function createChecks(
	cases: { read Case },
	skips: { read [string]: string },
	scrollSkips: { read [string]: string }?,
	unsupported: { read [string]: boolean }?
): { Check }
	const checks: { Check } = {}
	const scrollReasons = scrollSkips or {}
	for _, case in cases do
		const group = groupOf(case.name)
		const groupReason = group and skips[group]
		const reason = groupReason or skips[case.name]
		const isUnsupported = reason ~= nil and unsupported ~= nil and unsupported[reason] == true
		const isScrollSkipped = reason == nil
			and ((group ~= nil and scrollReasons[group] ~= nil) or scrollReasons[case.name] ~= nil)
		table.insert(checks, {
			name = case.name,
			isSkipped = reason ~= nil,
			isUnsupported = isUnsupported,
			isScrollSkipped = isScrollSkipped,
			findDifferences = function(): string?
				return (run(case, "both"))
			end,
			run = function(): string?
				if isScrollSkipped then
					if const problem = run(case, "boxes") then
						return problem
					end
					const problem, isError = run(case, "scroll sizes")
					if isError then
						return problem
					end
					return if problem then nil else "Its scroll sizes match Chrome's: remove it from the scroll skips"
				end
				const problem, isError = run(case, "both")
				if reason == nil then
					return problem
				elseif problem == nil then
					return if groupReason
						then `This case passes: skip only the cases of {group} that fail`
						else "This case passes: remove it from the skip list"
				elseif isUnsupported and not isError then
					return `This case lays out, but its skip says that Flow does not support it:\n{problem}`
				elseif isError and not (isUnsupported and isUnsupportedError(problem)) then
					return problem
				end
				return nil
			end,
		})
	end
	return checks
end

--- Returns the skips that do nothing, as `suite.name`: those that name neither a case nor a group, cases whose group
--- is skipped too, and those that `others` skip already, by name or group. The tables are by suite.
const function findUselessSkips(
	suites: { read [string]: { read Case } },
	skips: { read [string]: { read [string]: string } },
	others: { read [string]: { read [string]: string } }?
): { string }
	const useless: { string } = {}
	for suite, reasons in skips do
		const names: { [string]: boolean } = {}
		for _, case in suites[suite] or {} do
			names[case.name] = true
			if const group = groupOf(case.name) then
				names[group] = true
			end
		end
		const other: { read [string]: string } = if others then others[suite] or {} else {}
		for name in reasons do
			const group = groupOf(name)
			if not names[name] or (group and (reasons[group] or other[group])) or other[name] then
				table.insert(useless, `{suite}.{name}`)
			end
		end
	end
	table.sort(useless)
	return useless
end

--- The cases of one of Flow's own suites: each tree with the layout that `lute run recordChrome` recorded for its name.
const function fromRecording(trees: { read Tree }, layouts: { read [string]: Expected }): { Case }
	const cases: { Case } = {}
	const seen: { [string]: boolean } = {}
	for _, tree in trees do
		if seen[tree.name] then
			error(`Two trees are named {tree.name}`, 0)
		end
		seen[tree.name] = true
		const expected = layouts[tree.name]
		if expected == nil then
			error(`No layout is recorded for {tree.name}: run \`lute run recordChrome\``, 0)
		end
		table.insert(cases, {
			name = tree.name,
			rounding = false,
			viewport = tree.viewport,
			input = tree.input,
			expected = expected,
			leavesOutZeros = true,
		})
	end
	for name in layouts do
		if not seen[name] then
			error(`A layout is recorded for {name}, which no tree has: run \`lute run recordChrome\``, 0)
		end
	end
	return cases
end

return table.freeze({
	build = build,
	createChecks = createChecks,
	fromRecording = fromRecording,
	findUselessSkips = findUselessSkips,
})
