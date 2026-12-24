--- `lute run compareBrowsers [seed | tree] [port] [engines]`: lays out random trees in Flow and in browsers, and prints
--- those on which they differ, by who agrees. Exits with an error if all browsers agree on a tree and Flow differs, or if
--- Flow raises an error. It first makes such a tree as simple as it can be with that difference.
---
--- Serves a page on this machine; open the address that it prints in Chrome, in Safari or another WebKit browser, and in
--- Firefox or another Gecko browser. It waits until all of them have answered, or those in `engines`, such as
--- `chrome,gecko`. Pages that stay open do the next run too. With the name of a tree instead of a seed, it lays out and
--- prints that tree alone.

const Flow = require("../src")
const agreement = require("./lib/agreement")
const browsers = require("./lib/browsers")
const compareArguments = require("./lib/compareArguments")
const harness = require("../tests/conformance/harness")
const io = require("@std/io")
const pageServer = require("./lib/pageServer")
const process = require("@std/process")
const seededTrees = require("../tests/support/seededTrees")
const simplify = require("./lib/simplify")
const source = require("./lib/source")
const task = require("@lute/task")

type Party = agreement.Party
type Tree = harness.Tree

--- A tree, its layouts, and who agrees about it.
type Comparison = {
	read tree: Tree,
	read layouts: { read [Party]: agreement.Boxes },
	read groups: { { Party } },
	read kind: agreement.Kind,
	--- A sentence for each declaration that a browser does not support.
	read unsupported: { string },
	--- The error that Flow raised.
	read problem: string?,
}

const TREES_PER_PROFILE = 2000
--- How many trees a browser gets at once.
const TREES_PER_JOB = 500
--- How many failing trees of each profile to simplify and print. More would hardly show anything new.
const MAX_SIMPLIFIED = 40
--- How many names to print of trees that are no failure.
const MAX_NAMES = 20

const HEADINGS: { { read kind: agreement.Kind, read text: string } } = {
	{ kind = "flowFailed", text = "Flow raises an error" },
	{ kind = "allAgainstFlow", text = "%s agree, and Flow differs" },
	{ kind = "twoAgainstFlow", text = "Two browsers agree with each other, and not with Flow" },
	{ kind = "someWithFlow", text = "Flow agrees with one or two browsers, and the others with nobody" },
	{ kind = "allDiffer", text = "Everybody differs" },
	{ kind = "allAgree", text = "Everybody agrees" },
}

const function isFailure(kind: agreement.Kind): boolean
	return kind == "flowFailed" or kind == "allAgainstFlow"
end

const function profileOf(tree: Tree): string
	return string.match(tree.name, "^%a+") or tree.name
end

const function fail(problem: string): never
	io.ewrite(`{problem}\n`)
	return process.exit(1)
end

--- A tree as it stands in the modules of `tests/conformance/trees`. `recordChrome` positions a root without
--- `isRootInFlow`, so one with absolute boxes needs that or `position = "relative"` there.
const function toSource(tree: Tree): string
	const viewport, input = source.toSource(tree.viewport), source.toSource(tree.input)
	return `\{ name = "{tree.name}", viewport = {viewport}, input = {input} },`
end

const function addBoxes(node: Flow.Node, input: harness.Input, isParentHidden: boolean, boxes: { number })
	const layout = node.layout
	const isHidden = isParentHidden or input.style.display == "none"
	if isHidden then
		-- As the page does: positions in hidden trees mean nothing.
		table.move({ 0, 0, 0, 0 }, 1, 4, #boxes + 1, boxes)
	else
		table.move({ layout.x, layout.y, layout.width, layout.height }, 1, 4, #boxes + 1, boxes)
	end
	for index, child in node._children do
		addBoxes(child, (input.children or {})[index], isHidden, boxes)
	end
end

--- Returns nil and the error if Flow raises one.
const function layOutInFlow(tree: Tree): (agreement.Boxes?, string?)
	const boxes: { number } = {}
	const succeeded, problem = pcall(function()
		const root = harness.build(tree.input)
		const width, height = tree.viewport.width, tree.viewport.height
		Flow.computeLayout(root, { width = width, height = height, rounding = false })
		addBoxes(root, tree.input, false, boxes)
	end)
	if not succeeded then
		return nil, tostring(problem)
	end
	return boxes, nil
end

--- Lays out trees everywhere. `report` gets the number of trees that are done.
const function compareAll(page: browsers.Browsers, trees: { Tree }, report: ((number) -> ())?): { Comparison }
	const jobs = {}
	for first = 1, #trees, TREES_PER_JOB do
		const some = table.move(trees, first, math.min(first + TREES_PER_JOB - 1, #trees), 1, {})
		const job = page:submit(some)
		-- Lets the browsers start, so that they and Flow work at the same time.
		task.wait()
		const flow: { [number]: agreement.Boxes } = {}
		const problems: { [number]: string } = {}
		for index, tree in some do
			flow[index], problems[index] = layOutInFlow(tree)
		end
		table.insert(jobs, { trees = some, flow = flow, problems = problems, job = job })
	end
	const comparisons: { Comparison } = {}
	for _, part in jobs do
		const results = page:wait(part.job)
		for index, tree in part.trees do
			const unsupported: { string } = {}
			const layouts: { [Party]: agreement.Boxes } = {}
			layouts.flow = part.flow[index]
			for engine, all in results do
				const layout = all[index]
				if #layout.unsupported == 0 then
					layouts[engine] = layout.boxes
				end
				for _, declaration in layout.unsupported do
					const message = `{agreement.NAMES[engine]} does not support {declaration}`
					if not table.find(unsupported, message) then
						table.insert(unsupported, message)
					end
				end
			end
			const groups = agreement.group(layouts)
			const kind = agreement.classify(groups)
			table.insert(comparisons, {
				tree = tree,
				layouts = layouts,
				groups = groups,
				kind = kind,
				unsupported = unsupported,
				problem = part.problems[index],
			})
		end
		if report then
			report(#comparisons)
		end
	end
	return comparisons
end

--- Simplifies failing trees until no simpler one still fails in the same way. Does one step of every tree at a time,
--- because each round trip to the browsers can lay out many trees.
const function simplifyAll(page: browsers.Browsers, comparisons: { Comparison }): { Comparison }
	const results = table.clone(comparisons)
	const isDone: { [number]: boolean } = {}
	local round = 0
	while true do
		const candidates: { Tree } = {}
		const origins: { number } = {}
		for index, comparison in results do
			if not isDone[index] then
				isDone[index] = true
				for _, tree in simplify(comparison.tree) do
					table.insert(candidates, tree)
					table.insert(origins, index)
				end
			end
		end
		if #candidates == 0 then
			return results
		end
		round += 1
		io.write(`Simplifying, round {round}: {#candidates} trees to try\n`)
		const best: { [number]: string } = {}
		for position, comparison in compareAll(page, candidates) do
			const index = origins[position]
			if comparison.kind == results[index].kind then
				const text = toSource(comparison.tree)
				const shortest = best[index]
				-- Ties go by the text, so that a run always gives the same trees.
				if not shortest or #text < #shortest or (#text == #shortest and text < shortest) then
					best[index] = text
					results[index] = comparison
					isDone[index] = false
				end
			end
		end
	end
end

--- Prints the cells of a table without the spaces after the last one.
const function writeLine(cells: { string })
	io.write(`{string.gsub(table.concat(cells), " +$", "")}\n`)
end

--- Prints the box of each node, in a column for each group that agrees.
const function printBoxes(comparison: Comparison)
	const paths: { string } = {}
	const function addPaths(input: harness.Input, name: string)
		table.insert(paths, name)
		for index, child in input.children or {} do
			addPaths(child, `{name}.{index}`)
		end
	end
	addPaths(comparison.tree.input, "root")
	const header = { string.format("  %-14s", "") }
	for _, members in comparison.groups do
		table.insert(header, string.format("%-32s", agreement.describe({ members })))
	end
	writeLine(header)
	for node, name in paths do
		const line = { string.format("  %-14s", name) }
		for _, members in comparison.groups do
			const boxes = comparison.layouts[members[1]]
			const numbers: { string } = {}
			for index = node * 4 - 3, node * 4 do
				-- Adding 0 turns -0 into 0.
				table.insert(numbers, string.format("%.6g", math.round(boxes[index] * 100) / 100 + 0))
			end
			table.insert(line, string.format("%-32s", table.concat(numbers, " ")))
		end
		writeLine(line)
	end
end

const function printComparison(comparison: Comparison)
	io.write(`{toSource(comparison.tree)}\n`)
	if comparison.problem then
		io.write(`  Flow raises an error: {comparison.problem}\n`)
	end
	printBoxes(comparison)
end

--- Prints the simplest form of failing trees. Trees with the same one are printed once.
const function printSimplified(comparisons: { Comparison }, simplified: { Comparison })
	const names: { [string]: { string } } = {}
	const forms: { string } = {}
	const byForm: { [string]: Comparison } = {}
	for index, comparison in simplified do
		const form = source.toSource(comparison.tree.input)
		if not byForm[form] then
			byForm[form] = comparison
			names[form] = {}
			table.insert(forms, form)
		end
		table.insert(names[form], comparisons[index].tree.name)
	end
	table.sort(forms, function(a: string, b: string): boolean
		return if #a == #b then a < b else #a < #b
	end)
	for _, form in forms do
		io.write(`\n{table.concat(names[form], ", ")}\n`)
		printComparison(byForm[form])
	end
end

--- Prints how many trees of each profile each kind and group has, and the names of some.
const function printCounts(comparisons: { Comparison }, browserNames: string)
	const header = { string.format("%-46s", "Trees by who agrees") }
	for _, profile in seededTrees.NAMES do
		table.insert(header, string.format("%9s", profile))
	end
	io.write(`\n{table.concat(header)}\n`)
	for _, heading in HEADINGS do
		const counts: { [string]: { [string]: number } } = {}
		const examples: { [string]: { string } } = {}
		const descriptions: { string } = {}
		for _, comparison in comparisons do
			if comparison.kind ~= heading.kind then
				continue
			end
			const description = agreement.describe(comparison.groups)
			if not counts[description] then
				counts[description] = {}
				examples[description] = {}
				table.insert(descriptions, description)
			end
			const byProfile = counts[description]
			const profile = profileOf(comparison.tree)
			byProfile[profile] = (byProfile[profile] or 0) + 1
			if isFailure(heading.kind) or #examples[description] < MAX_NAMES then
				table.insert(examples[description], comparison.tree.name)
			end
		end
		table.sort(descriptions)
		if #descriptions > 0 then
			io.write(`{string.gsub(heading.text, "%%s", browserNames)}\n`)
		end
		for _, description in descriptions do
			const line = { string.format("  %-44s", description) }
			for _, profile in seededTrees.NAMES do
				table.insert(line, string.format("%9d", counts[description][profile] or 0))
			end
			io.write(`{table.concat(line)}\n`)
			if heading.kind ~= "allAgree" then
				io.write(`    {table.concat(examples[description], " ")}\n`)
			end
		end
	end
	const messages: { string } = {}
	const counts: { [string]: number } = {}
	for _, comparison in comparisons do
		for _, message in comparison.unsupported do
			if not counts[message] then
				table.insert(messages, message)
			end
			counts[message] = (counts[message] or 0) + 1
		end
	end
	table.sort(messages)
	for _, message in messages do
		io.write(`{message}: {counts[message]} trees do not count for it\n`)
	end
end

const function createTrees(seed: number): { Tree }
	const trees: { Tree } = {}
	for _, profile in seededTrees.NAMES do
		for index = 1, TREES_PER_PROFILE do
			table.insert(trees, seededTrees.create(profile, seed, index))
		end
	end
	return trees
end

--- Returns the failing trees to simplify and print, and says so where that leaves out some.
const function selectFailures(comparisons: { Comparison }): { Comparison }
	const selected: { Comparison } = {}
	const counts: { [string]: number } = {}
	for _, comparison in comparisons do
		if isFailure(comparison.kind) then
			const profile = profileOf(comparison.tree)
			counts[profile] = (counts[profile] or 0) + 1
			if counts[profile] <= MAX_SIMPLIFIED then
				table.insert(selected, comparison)
			end
		end
	end
	for _, profile in seededTrees.NAMES do
		if counts[profile] and counts[profile] > MAX_SIMPLIFIED then
			io.write(`{profile}: simplifies {MAX_SIMPLIFIED} of {counts[profile]} trees\n`)
		end
	end
	return selected
end

-- The first argument is the path of this script.
const read, problem = compareArguments({ select(2, ...) })
const options = read or fail(problem or "")
const engines = options.engines
const engineNames: { string } = {}
for _, engine in engines do
	table.insert(engineNames, agreement.NAMES[engine])
end
const browserNames = if #engines == #agreement.ENGINES then "All browsers" else table.concat(engineNames, " and ")

const page = browsers.new(options.port, engines)
io.write(`Open {pageServer.address(page.server)} in {table.concat(engineNames, ", ")}, in a visible window each.\n`)

const single = options.tree
const trees = if single then { single } else createTrees(options.seed)
const comparisons = compareAll(page, trees, function(count)
	if count % TREES_PER_PROFILE == 0 then
		io.write(`Compared {count} of {#trees} trees\n`)
	end
end)
if single then
	io.write(`{agreement.describe(comparisons[1].groups)}\n`)
	printComparison(comparisons[1])
end
const failures = selectFailures(comparisons)
if #failures > 0 then
	const simplified = simplifyAll(page, failures)
	io.write(
		`\n{browserNames} agree on these trees and Flow differs, or Flow raises an error. Each is the simplest form of\n`
	)
	io.write("the trees named above it, and may show another mistake than they do.\n")
	io.write("Boxes are x, y, width and height, from the parent.\n")
	printSimplified(failures, simplified)
end
if not single then
	printCounts(comparisons, browserNames)
end
process.exit(if #failures > 0 then 1 else 0)
