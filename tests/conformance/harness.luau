--- Runs recorded test cases: builds each tree through Flow's public API, lays it out, and compares the result with
--- Chrome's. Checks positions, sizes and scroll sizes with the tolerance of Taffy's runner, `tests/xml.rs`.

const Flow = require("../../src")
const text = require("../support/text")

type Node = Flow.Node

--- A node to create. The style is not a `Flow.StyleInput`, because cases may use properties that Flow rejects.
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
	--- How far the node can be scrolled. Only recorded for scroll containers.
	read scrollWidth: number?,
	read scrollHeight: number?,
	read children: { Expected }?,
}

export type Case = {
	read name: string,
	read rounding: boolean,
	read viewport: { read width: Flow.AvailableSpace, read height: Flow.AvailableSpace },
	read input: Input,
	read expected: Expected,
}

--- The test of one case. `run` returns what went wrong, or nil.
export type Check = { read name: string, read isSkipped: boolean, read run: () -> string? }

const TOLERANCE = 0.1

const function build(input: Input): Node
	const children: { Node } = {}
	for _, child in input.children or {} do
		table.insert(children, build(child))
	end
	-- `Node.new` raises an error for properties and values it does not know.
	const node = Flow.Node.new(input.style :: Flow.StyleInput, children)
	if const words = input.text then
		node:setMeasure(text(words))
	end
	return node
end

--- The size of the content beyond the area it can be seen through, as `scrollWidth - clientWidth` in a browser.
const function scrollRange(node: Node): vector
	const client = vector.max(node._size - node._borderStart - node._borderEnd - node._scrollbarSize, vector.zero)
	const range = if node._style.direction == "rtl"
		then vector.create(-node._overflowStart.x, node._overflowEnd.y - client.y)
		else node._overflowEnd - client
	return vector.max(range, vector.zero)
end

const function compare(node: Node, expected: Expected, path: string, problems: { string })
	const function check(name: string, expectedValue: number, actual: number)
		-- Written so that NaN is a mismatch.
		if not (math.abs(expectedValue - actual) < TOLERANCE) then
			table.insert(problems, `{path}: expected {name} {expectedValue}, got {actual}`)
		end
	end
	const layout = node.layout
	check("x", expected.x, layout.x)
	check("y", expected.y, layout.y)
	check("width", expected.width, layout.width)
	check("height", expected.height, layout.height)
	const scroll = scrollRange(node)
	if const scrollWidth = expected.scrollWidth then
		check("scrollWidth", scrollWidth, scroll.x)
	end
	if const scrollHeight = expected.scrollHeight then
		check("scrollHeight", scrollHeight, scroll.y)
	end

	const expectedChildren = expected.children or {}
	if #node._children ~= #expectedChildren then
		table.insert(problems, `{path}: expected {#expectedChildren} children, got {#node._children}`)
	end
	for index = 1, math.min(#node._children, #expectedChildren) do
		compare(node._children[index], expectedChildren[index], `{path}.children[{index}]`, problems)
	end
end

const function run(case: Case): string?
	const problems: { string } = {}
	const succeeded, problem = pcall(function()
		const root = build(case.input)
		Flow.computeLayout(root, {
			width = case.viewport.width,
			height = case.viewport.height,
			rounding = case.rounding,
		})
		compare(root, case.expected, "root", problems)
	end)
	if not succeeded then
		return `Error: {tostring(problem)}`
	end
	return if #problems > 0 then table.concat(problems, "\n") else nil
end

--- Returns one check for each case. `skips` maps the names of cases that should fail to the reason. A skipped case still
--- runs, and its check fails when the case passes.
const function createChecks(cases: { read Case }, skips: { read [string]: string }): { Check }
	const checks: { Check } = {}
	for _, case in cases do
		const isSkipped = skips[case.name] ~= nil
		table.insert(checks, {
			name = case.name,
			isSkipped = isSkipped,
			run = function()
				const problem = run(case)
				if not isSkipped then
					return problem
				end
				return if problem then nil else "This case passes: remove it from the skip list"
			end,
		})
	end
	return checks
end

--- Returns the skips that name no case, as `suite.case`. Both tables are by suite.
const function findUnknownSkips(
	suites: { read [string]: { read Case } },
	skips: { read [string]: { read [string]: string } }
): { string }
	const unknown: { string } = {}
	for suite, reasons in skips do
		const names: { [string]: boolean } = {}
		for _, case in suites[suite] or {} do
			names[case.name] = true
		end
		for name in reasons do
			if not names[name] then
				table.insert(unknown, `{suite}.{name}`)
			end
		end
	end
	table.sort(unknown)
	return unknown
end

return table.freeze({
	createChecks = createChecks,
	findUnknownSkips = findUnknownSkips,
})
