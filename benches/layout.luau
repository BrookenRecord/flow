--- Times layouts of whole trees. `lute run bench` runs this several times and combines the results. Prints a line for each
--- case, with its name and the median time in microseconds, separated by a tab. The arguments are the path of this script
--- and, optionally, text that the names of the cases to run must contain.

const Flow = require("../src")
const Trees = require("./trees")

type Node = Flow.Node
type Tree = Trees.Tree

const _, filter = ...

const FIRST_LAYOUTS = 15
const RELAYOUTS = 45
--- One clean relayout is too short for the clock, so each sample is the average of this many.
const CLEAN_RELAYOUTS = 200

--- More different widths than a node remembers, so that going through them in turn never finds an earlier result.
const WIDTHS = 20
const START_WIDTH = 100

const work = Trees.work

const function median(times: { number }): number
	table.sort(times)
	return times[(#times + 1) // 2]
end

--- Returns the median time of `run` in microseconds. `prepare` and `verify` run before and after each one, untimed.
const function measure(samples: number, prepare: (index: number) -> (), run: () -> (), verify: () -> ()): number
	const times = table.create(samples, 0)
	for index = 1, samples do
		prepare(index)
		Trees.reset()
		const start = os.clock()
		run()
		times[index] = (os.clock() - start) * 1e6
		verify()
	end
	return median(times)
end

const function expect(condition: boolean, name: string)
	if not condition then
		error(`"{name}" did not do the work it should: {work.containers} containers, {work.measured} measured`, 0)
	end
end

const function report(name: string, time: () -> number)
	if filter == nil or string.find(name, filter, 1, true) then
		print(`{name}\t{time()}`)
	end
end

for _, shape in Trees.shapes do
	for _, content in { "text" :: Trees.Content, "boxes" } do
		const function case(action: string, time: (name: string) -> number)
			const name = `{shape.name}, {content}: {action}`
			report(name, function()
				return time(name)
			end)
		end
		const hasText = content == "text"

		case("create nodes", function(name)
			local tree: Tree?
			return measure(FIRST_LAYOUTS, function() end, function()
				tree = shape.build(content)
			end, function()
				expect(tree ~= nil and tree.root:isDirty() and #tree.leaves >= 900, name)
			end)
		end)

		case("first layout", function(name)
			-- Built in advance, so that most of the collection of what building leaves behind is over.
			const trees: { Tree } = {}
			for index = 1, FIRST_LAYOUTS do
				trees[index] = shape.build(content)
			end
			local tree = trees[1]
			return measure(FIRST_LAYOUTS, function(index)
				tree = trees[index]
			end, function()
				Flow.computeLayout(tree.root, { width = START_WIDTH })
			end, function()
				expect(work.containers >= tree.containers, name)
				expect(work.measured >= (if hasText then #tree.leaves else 0), name)
				for _, leaf in tree.leaves do
					expect(not leaf:isDirty() and leaf.layout.height >= 20, name)
				end
			end)
		end)

		const function relayouts(prepare: (tree: Tree) -> (), verify: (tree: Tree, oldHeight: number) -> ()): number
			const tree = shape.build(content)
			const root = tree.root
			Flow.computeLayout(root, { width = START_WIDTH })
			local height = 0
			return measure(RELAYOUTS, function()
				height = root.layout.height
				prepare(tree)
			end, function()
				Flow.computeLayout(root, { width = START_WIDTH })
			end, function()
				verify(tree, height)
			end)
		end

		case("clean relayout", function(name)
			const root = shape.build(content).root
			const function layOut()
				Flow.computeLayout(root, { width = START_WIDTH })
			end
			layOut()
			const height = root.layout.height
			const time = measure(RELAYOUTS, function() end, function()
				for _ = 1, CLEAN_RELAYOUTS do
					layOut()
				end
			end, function()
				-- The counts are of the whole batch.
				expect(work.containers == 0 and work.measured == 0 and not root:isDirty(), name)
				expect(root.layout.height == height, name)
			end)
			return time / CLEAN_RELAYOUTS
		end)

		case("one leaf changed", function(name)
			local leafHeight = 0
			return relayouts(function(tree)
				leafHeight = tree.leaves[#tree.leaves].layout.height
				tree.change()
			end, function(tree, oldHeight)
				expect(tree.leaves[#tree.leaves].layout.height ~= leafHeight, name)
				-- A changed leaf in a column is measured for its width, for its height at that width, for its width again at
				-- its used height (9.4 step 7), and once more when it is laid out.
				expect(work.containers > 0 and work.measured <= 4, name)
				expect((work.measured > 0) == hasText, name)
				expect(tree.root.layout.height ~= oldHeight and not tree.root:isDirty(), name)
			end)
		end)

		case("root resized", function(name)
			const tree = shape.build(content)
			local width = START_WIDTH
			const widths: { number } = {}
			const function layOut()
				Flow.computeLayout(tree.root, { width = width })
			end
			for _ = 1, WIDTHS do
				layOut()
				width += 1
			end
			return measure(
				RELAYOUTS,
				function(index)
					width = START_WIDTH + index % WIDTHS
					for number, leaf in tree.leaves do
						widths[number] = leaf.layout.unroundedContentWidth
					end
				end,
				layOut,
				function()
					expect(work.containers >= tree.containers and not tree.root:isDirty(), name)
					expect(work.measured >= (if hasText then #tree.leaves else 0), name)
					for number, leaf in tree.leaves do
						expect(leaf.layout.unroundedContentWidth ~= widths[number], name)
					end
				end
			)
		end)
	end
end

--- Laying out a wrapping row of 1,000 boxes at a new width each time, with items that `order` moves.
const function orderCase(name: string, orderOf: (index: number) -> number?)
	report(name, function()
		const children = table.create<<Node>>(1000)
		-- The item that comes first in order.
		local first: Node? = nil
		local least = math.huge
		for index = 1, 1000 do
			const order = orderOf(index)
			children[index] = Flow.Node.new({ width = 10 + index % 7, height = 10, order = order })
			if (order or 0) < least then
				first, least = children[index], order or 0
			end
		end
		const root = Flow.Node.new({ flexWrap = "wrap" }, children)
		local width = 300
		const function layOut()
			Flow.computeLayout(root, { width = width })
		end
		for _ = 1, WIDTHS do
			layOut()
			width += 1
		end
		return measure(
			RELAYOUTS,
			function(index)
				width = 300 + index % WIDTHS
			end,
			layOut,
			function()
				expect(work.containers >= 1 and not root:isDirty(), name)
				expect(first ~= nil and first.layout.x == 0 and first.layout.y == 0, name)
			end
		)
	end)
end

orderCase("order, none: root resized", function()
	return nil
end)
orderCase("order, 1 in 20 moved: root resized", function(index)
	return if index % 20 == 0 then -1 else nil
end)
orderCase("order, descending: root resized", function(index)
	return -index
end)
