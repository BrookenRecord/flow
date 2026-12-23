const Contract = require("../../src/compute/contract")
const Dispatch = require("../../src/compute/dispatch")
const Flow = require("../../src")
const RandomTrees = require("../support/randomTrees")
const compute = require("../support/compute")
const flexbox = require("../../src/compute/flexbox").compute
const test = require("@std/test")
const text = require("../support/text")
const useAlgorithm = require("../support/useAlgorithm")

const Node = Flow.Node

type Node = Flow.Node
type Request = Contract.Request

--- How often each label was measured since the last call of `taken`.
local calls: { [string]: number } = {}

const function taken(): { [string]: number }
	const result = calls
	calls = {}
	return result
end

--- A node measured as `words`, which counts the calls under `name`. `callback` runs before each one.
const function label(name: string, words: string, style: Flow.StyleInput?, callback: (() -> ())?): Node
	const node = Node.new(style)
	const measure = text(words)
	node:setMeasure(function(...)
		calls[name] = (calls[name] or 0) + 1
		if callback then
			callback()
		end
		return measure(...)
	end)
	return node
end

const function sizeOf(node: Node): { number }
	return { node.layout.width, node.layout.height }
end

const function failing(callback: () -> ()): string
	const succeeded, message = pcall(callback)
	return if succeeded then "nothing raised" else tostring(message)
end

test.suite("Cached layouts", function(suite)
	suite:beforeEach(function()
		calls = {}
	end)

	suite:case("make a clean relayout call no measure function", function(assert)
		const root = Node.new(
			{ flexDirection = "column" },
			{ Node.new({ padding = 1.3 }, { label("a", "HH HH") }), label("b", "HHH") }
		)
		const options: Flow.LayoutOptions = { width = 30.5, height = 80 }
		Flow.computeLayout(root, options)
		const inner = root._children[1]
		assert.eq(sizeOf(inner), { 31, 23 })
		taken()
		for _ = 1, 3 do
			Flow.computeLayout(root, options)
		end
		assert.eq(taken(), {})
		assert.eq(sizeOf(inner), { 31, 23 })

		-- Nothing is measured again when only the rounding changes.
		Flow.computeLayout(root, { width = 30.5, height = 80, rounding = false })
		assert.eq(taken(), {})
		assert.that(math.abs(inner.layout.width - 30.5) < 0.1 and inner.layout.width ~= 31)
	end)

	suite:case("also serve a root that is measured itself", function(assert)
		const root = label("a", "HH HH")
		Flow.computeLayout(root, { width = 30 })
		-- For the width, and then at that width.
		assert.eq(taken(), { a = 2 })
		Flow.computeLayout(root, { width = 30 })
		assert.eq(taken(), {})
		root:markDirty()
		Flow.computeLayout(root, { width = 30 })
		assert.eq(taken(), { a = 2 })
	end)

	suite:case("make a change measure only the nodes on its path", function(assert)
		const a, b, c = label("a", "HH"), label("b", "HH"), label("c", "HH")
		const left, right =
			Node.new({ flexDirection = "column", width = 90 }, { a, b }),
			Node.new({ flexDirection = "column", width = 90 }, { c })
		const root = Node.new({ flexDirection = "column", width = 100 }, { left, right })
		Flow.computeLayout(root)
		taken()
		a:setStyle({ padding = 4 })
		Flow.computeLayout(root)
		const counts = taken()
		assert.that(counts.a ~= nil and counts.b == nil and counts.c == nil)
		-- The others still moved.
		assert.eq({ b.layout.y, right.layout.y }, { 18, 28 })
	end)

	suite:case("make one layout ask each question once, however deep the tree", function(assert)
		const function callsAtDepth(depth: number): number
			local node = label("a", "HH HH")
			for _ = 1, depth do
				node = Node.new({ flexDirection = "column" }, { node })
			end
			Flow.computeLayout(node, { width = 30 })
			return taken().a
		end
		-- Without a cache, every level doubles the calls.
		assert.eq({ callsAtDepth(2), callsAtDepth(12) }, { 3, 3 })
	end)

	suite:case("keep the baseline with a measurement, and with a full layout", function(assert)
		const node = Node.new({ alignItems = "baseline" }, { label("a", "HH", { paddingTop = 5 }) })
		node._dirty = false
		const baseline = compute(node, "measureBaseline", false, nil, nil, true, nil, nil, 100, 100)
		assert.that(baseline == vector.create(20, 15, 13))
		-- Other requests are answered from it.
		taken()
		assert.eq(compute(node, "measureWidth", false, nil, nil, true, nil, nil, 100, 100).x, 20)
		assert.eq(taken(), {})
		-- A full layout gives the same baseline, also when the cache has it.
		for _ = 1, 2 do
			const size = compute(node, "layout", false, nil, nil, true, nil, nil, 100, 100)
			assert.that(size == baseline)
			assert.eq(node._baseline, 13)
		end
	end)

	suite:case("remember measurements for an earlier size of the window", function(assert)
		const node = label("a", "HH HH HH")
		const root = Node.new({ flexDirection = "column" }, { node })
		for _, width in { 20, 30, 40 } do
			Flow.computeLayout(root, { width = width })
		end
		taken()
		Flow.computeLayout(root, { width = 20 })
		assert.eq(sizeOf(node), { 20, 30 })
		assert.eq(taken(), { a = 1 }, "only the full layout")
	end)

	suite:case("allocate nothing when a root without a width is laid out again", function(assert)
		local measured = 0
		const node = Node.new({ width = "50%" })
		const measure = text("HH HH")
		node:setMeasure(function(...)
			measured += 1
			return measure(...)
		end)
		const root = Node.new({}, { Node.new({ flexDirection = "column" }, { node }), Node.new({ width = 10 }) })
		const windows: { Flow.LayoutOptions } = { { width = 30 }, { width = 60 } }
		for _ = 1, 3 do
			for _, window in windows do
				Flow.computeLayout(root, window)
			end
		end
		measured = 0
		const before = gcinfo()
		for _ = 1, 100 do
			for _, window in windows do
				Flow.computeLayout(root, window)
				-- Clean, so all of it comes from the cache.
				Flow.computeLayout(root, window)
			end
		end
		assert.eq(gcinfo() - before, 0)
		-- Of two windows in turn, each needs its full layout again, and no measurement.
		assert.eq(measured, 200)
	end)
end)

type Question = {
	read request: Request,
	read ignore: boolean,
	read knownWidth: number?,
	read knownHeight: number?,
	read definite: boolean,
	read parentWidth: number?,
	read parentHeight: number?,
	read width: number,
	read height: number,
}

test.suite("Cache keys", function(suite)
	--- What the algorithm below was last given.
	local given: Question?
	local runs = 0

	useAlgorithm(
		suite,
		function(
			node: Node,
			request: Request,
			ignore: boolean,
			knownWidth: number?,
			knownHeight: number?,
			definite: boolean,
			parentWidth: number?,
			parentHeight: number?,
			width: number,
			height: number
		): vector
			given = {
				request = request,
				ignore = ignore,
				knownWidth = knownWidth,
				knownHeight = knownHeight,
				definite = definite,
				parentWidth = parentWidth,
				parentHeight = parentHeight,
				width = width,
				height = height,
			}
			-- The number of the run, to tell which one an answer is from.
			runs += 1
			node._size = vector.create(runs, runs)
			return node._size
		end
	)

	suite:beforeEach(function()
		given = nil
		runs = 0
	end)

	const function ask(node: Node, question: Question): number
		return compute(
			node,
			question.request,
			question.ignore,
			question.knownWidth,
			question.knownHeight,
			question.definite,
			question.parentWidth,
			question.parentHeight,
			question.width,
			question.height
		).x
	end

	const function question(request: Request, changes: { [string]: unknown }): Question
		const result: { [string]: unknown } =
			{ request = request, ignore = false, definite = true, width = math.huge, height = math.huge }
		for name, value in changes do
			result[name] = value
		end
		return (result :: unknown) :: Question
	end

	--- A clean node with a child, so that the algorithm above lays it out.
	const function parent(): Node
		const node = Node.new({ flexDirection = "column" }, { Node.new() })
		node._dirty = false
		return node
	end

	suite:case("tell every two different questions apart", function(assert)
		const changes: { { [string]: unknown } } = {
			{},
			{ ignore = true },
			{ width = 0 },
			{ width = -math.huge },
			{ width = 80 },
			{ height = 0 },
			{ height = -math.huge },
			{ height = 80 },
			{ knownWidth = 0 },
			{ knownWidth = 80 },
			{ knownHeight = 0 },
			{ knownHeight = 80 },
			{ knownHeight = 80, definite = false },
			{ parentWidth = 0 },
			{ parentWidth = 80 },
			{ parentWidth = math.huge },
			{ parentHeight = 0 },
			{ parentHeight = 80 },
			{ parentHeight = math.huge },
		}
		const requests: { Request } = { "layout", "measureWidth", "measureHeight", "measureBoth", "measureBaseline" }
		for _, request in requests do
			for index, first in changes do
				for other = 1, index - 1 do
					const node = parent()
					const a, b = question(request, first), question(request, changes[other])
					runs = 0
					const name = `{request}, {index} and {other}`
					assert.eq({ ask(node, a), ask(node, b) }, { 1, 2 }, name)
					if request == "layout" then
						assert.eq({ ask(node, b), ask(node, a) }, { 2, 3 }, name)
					else
						assert.eq({ ask(node, a), ask(node, b) }, { 1, 2 }, name)
					end
				end
			end
		end
	end)

	suite:case("tell apart equal numbers that mean something else", function(assert)
		-- Every combination of what is known, with the same numbers in the key: a missing parent size is 0 there.
		const KNOWN: { number | false } = { false, 80 }
		const PARENT: { number | false } = { false, 0 }
		const questions: { Question } = {}
		for _, ignore in { false, true } do
			for _, knownWidth in KNOWN do
				for _, knownHeight in KNOWN do
					for _, definite in if knownHeight then { true, false } else { true } do
						for _, parentWidth in PARENT do
							for _, parentHeight in PARENT do
								table.insert(questions, {
									request = "measureBoth" :: Request,
									ignore = ignore,
									knownWidth = knownWidth or nil,
									knownHeight = knownHeight or nil,
									definite = definite,
									parentWidth = parentWidth or nil,
									parentHeight = parentHeight or nil,
									width = 80,
									height = 80,
								})
							end
						end
					end
				end
			end
		end
		assert.eq(#questions, 48)
		for index, first in questions do
			for other = 1, index - 1 do
				const node = parent()
				runs = 0
				assert.eq({ ask(node, first), ask(node, questions[other]) }, { 1, 2 }, `{index} and {other}`)
			end
		end
	end)

	suite:case("ignore whether a height is definite where nothing could use that", function(assert)
		-- Without a known height there is nothing to be definite, and only children have percentages to resolve.
		const node = parent()
		runs = 0
		ask(node, question("measureBoth", { width = 80 }))
		assert.eq(ask(node, question("measureBoth", { width = 80, definite = false })), 1)
		assert.that(given ~= nil and given.definite)
		const leaf = Node.new()
		leaf._dirty = false
		const first = compute(leaf, "measureBoth", false, nil, 20, true, nil, nil, 80, 80)
		assert.eq(compute(leaf, "measureBoth", false, nil, 20, false, nil, nil, 80, 80), first)
		assert.eq(runs, 1)
		-- With both, the algorithm hears which it is.
		ask(node, question("layout", { knownHeight = 20, definite = false }))
		assert.that(given ~= nil and not given.definite)
	end)

	suite:case("reuse a measurement only for a side that it has", function(assert)
		const function second(first: Request, next: Request): number
			const node = parent()
			runs = 0
			ask(node, question(first, { parentWidth = 5, parentHeight = 6 }))
			return ask(node, question(next, { parentWidth = 5, parentHeight = 6 }))
		end
		assert.eq({ second("measureBoth", "measureWidth"), second("measureBoth", "measureHeight") }, { 1, 1 })
		assert.eq({ second("measureWidth", "measureHeight"), second("measureHeight", "measureWidth") }, { 2, 2 })
		assert.eq({ second("measureWidth", "measureBoth"), second("measureHeight", "measureBoth") }, { 2, 2 })
		-- A measurement stores no layout, so it cannot stand in for one.
		assert.eq({ second("measureBoth", "layout"), second("layout", "measureBoth") }, { 2, 2 })
		-- A measurement with the baseline has both sides too, but one without has no baseline.
		for _, next in { "measureWidth" :: Request, "measureHeight", "measureBoth" } do
			assert.eq({ second("measureBaseline", next), second(next, "measureBaseline") }, { 1, 2 }, next)
		end
		assert.eq({ second("measureBaseline", "layout"), second("layout", "measureBaseline") }, { 2, 2 })
	end)

	suite:case("give algorithms the numbers that are in them", function(assert)
		const function single(value: number): number
			return vector.create(value, 0).x
		end
		const node = parent()
		ask(
			node,
			question(
				"measureBoth",
				{ knownWidth = 0.1, parentWidth = 0.2, parentHeight = 0.3, width = 99, height = 0.4 }
			)
		)
		assert.eq(
			given,
			{
				request = "measureBoth",
				ignore = false,
				knownWidth = single(0.1),
				definite = true,
				parentWidth = single(0.2),
				parentHeight = single(0.3),
				-- The known width, because the key has no room for both.
				width = single(0.1),
				height = single(0.4),
			} :: Question
		)
		-- The same question in 32 bits.
		assert.eq(
			ask(
				node,
				question("measureBoth", {
					knownWidth = 0.1000000001,
					parentWidth = 0.2,
					parentHeight = 0.3,
					width = 5,
					height = 0.4,
				})
			),
			1
		)
		ask(node, question("measureBoth", { knownHeight = 0.1, width = 7, height = 99 }))
		assert.that(given ~= nil and given.width == 7)
		assert.that(given ~= nil and given.knownHeight == single(0.1) and given.height == single(0.1))
	end)

	suite:case("keep nine measurements, and longest those in use", function(assert)
		const node = parent()
		const function at(width: number): number
			return ask(node, question("measureBoth", { width = width }))
		end
		for width = 1, 9 do
			at(width)
		end
		for width = 1, 9 do
			assert.eq(at(width), width)
		end
		at(10)
		assert.eq(runs, 10)
		-- The oldest one made room. The one asked for since outlives the next ones.
		for width = 11, 40 do
			assert.eq(at(5), 5)
			at(width)
		end
		assert.eq(at(5), 5)
		assert.eq(runs, 40)
		assert.eq(at(1), 41)
		assert.eq(#(node._measurements or {}), 27)
	end)

	suite:case("make room in turn", function(assert)
		const node = parent()
		const function at(width: number): number
			return ask(node, question("measureBoth", { width = width }))
		end
		for width = 1, 10 do
			at(width)
		end
		-- 10 replaced 1, after a round in which every place lost its mark but the new one's. 2 is used again, so 3 goes.
		assert.eq(at(2), 2)
		at(11)
		assert.eq({ at(2), at(10), at(11), at(4) }, { 2, 10, 11, 4 })
		-- 4 is in use as well, so 5 goes next, then 6, and not yet 10, which is marked.
		at(12)
		at(13)
		assert.eq({ at(4), at(10), at(7) }, { 4, 10, 7 })
		assert.eq(runs, 13)
		assert.eq({ at(5), at(6) }, { 14, 15 })
	end)

	suite:case("count a new measurement as one in use", function(assert)
		const node = parent()
		const function at(width: number): number
			return ask(node, question("measureBoth", { width = width }))
		end
		for width = 1, 10 do
			at(width)
		end
		for width = 2, 9 do
			at(width)
		end
		-- All are in use, so the oldest goes and not the latest.
		at(11)
		assert.eq({ at(10), at(2) }, { 10, 12 })
	end)

	suite:case("empty without dropping the table of measurements", function(assert)
		const node = parent()
		for width = 1, 12 do
			ask(node, question("measureBoth", { width = width }))
		end
		const measurements = node._measurements
		node:markDirty()
		assert.eq(ask(node, question("measureBoth", { width = 12 })), 13)
		assert.that(measurements ~= nil and node._measurements == measurements)
		assert.eq(#(node._measurements or {}), 3)
	end)
end)

test.suite("Caches after changes", function(suite)
	suite:beforeEach(function()
		calls = {}
	end)

	suite:case("follow every kind of change", function(assert)
		const a, b = label("a", "HH"), label("b", "HHHH")
		const inner = Node.new({ flexDirection = "column" }, { a })
		const root = Node.new({ flexDirection = "column" }, { inner })
		const function size(): { number }
			Flow.computeLayout(root)
			return sizeOf(root)
		end
		assert.eq(size(), { 20, 10 })
		a:setStyle({ padding = 1 })
		assert.eq(size(), { 22, 12 })
		a:setMeasure(text("HHH"))
		assert.eq(size(), { 32, 12 })
		inner:insertChild(b)
		assert.eq(size(), { 40, 22 })
		inner:removeChild(a)
		assert.eq(size(), { 40, 10 })
		inner:setChildren({ a })
		assert.eq(size(), { 32, 12 })
		inner:setStyle({ padding = 5 })
		assert.eq(size(), { 42, 22 })
		inner:setStyle({ display = "none" })
		assert.eq(size(), { 0, 0 })

		local width = 10
		a:setMeasure(function()
			return width, 10
		end)
		inner:setStyle({})
		assert.eq(size(), { 12, 12 })
		width = 50
		a:markDirty()
		assert.eq(size(), { 52, 12 })
	end)

	suite:case("move with their node", function(assert)
		const moved = Node.new({ flexDirection = "column" }, { label("a", "HH HH") })
		const first = Node.new({ flexDirection = "column", width = 30 }, { moved })
		const second = Node.new({ flexDirection = "column", width = 30 }, { label("b", "H") })
		Flow.computeLayout(first, { width = 30 })
		Flow.computeLayout(second, { width = 30 })
		taken()
		second:insertChild(moved)
		Flow.computeLayout(first, { width = 30 })
		Flow.computeLayout(second, { width = 30 })
		assert.eq(taken(), {})
		assert.eq({ first.layout.height, second.layout.height, moved.layout.y }, { 0, 30, 10 })

		-- A change made while the node is elsewhere comes along too.
		second:removeChild(moved)
		moved._children[1]:setStyle({ padding = 5 })
		Flow.computeLayout(moved, { width = 30 })
		first:insertChild(moved)
		Flow.computeLayout(first, { width = 30 })
		assert.eq(first.layout.height, 30)
	end)

	suite:case("do not bring back what hiding has zeroed", function(assert)
		const a = label("a", "HH")
		const middle = Node.new({ flexDirection = "column" }, { a })
		const hidden = Node.new({ flexDirection = "column" }, { middle })
		const root = Node.new({ flexDirection = "column", width = 50 }, { hidden })
		Flow.computeLayout(root)
		for _ = 1, 2 do
			hidden:setStyle({ display = "none" })
			Flow.computeLayout(root)
			assert.eq({ sizeOf(middle), sizeOf(a) }, { { 0, 0 }, { 0, 0 } })
			hidden:setStyle({})
			Flow.computeLayout(root)
			assert.eq({ sizeOf(middle), sizeOf(a) }, { { 20, 10 }, { 20, 10 } })
		end
	end)

	suite:case("notice changes that were made and laid out while hidden", function(assert)
		const a = label("a", "HH")
		const hidden = Node.new({ flexDirection = "column" }, { Node.new({}, { a }) })
		const root = Node.new({ flexDirection = "column" }, { hidden })
		Flow.computeLayout(root)
		hidden:setStyle({ display = "none" })
		a:setMeasure(text("HHHH"))
		Flow.computeLayout(root)
		assert.that(not a:isDirty())
		hidden:setStyle({})
		Flow.computeLayout(root)
		assert.eq(sizeOf(root), { 40, 10 })
	end)

	suite:case("leave what a measure function changed dirty", function(assert)
		const deep = label("deep", "HH")
		const path = Node.new({ flexDirection = "column" }, { deep })
		const other = label("other", "HH")
		local changes = 0
		const changer = label("changer", "HH", {}, function()
			if changes > 0 then
				changes -= 1
				deep:setStyle({ padding = changes + 1 })
			end
		end)
		const root = Node.new({ flexDirection = "column" }, { Node.new({}, { path }), other, changer })
		Flow.computeLayout(root)
		-- The change comes after the changed node has been laid out, and not in the first layout of the tree.
		changes = 1
		changer:markDirty()
		Flow.computeLayout(root)
		for _, node in { deep, path, root } do
			assert.that(node:isDirty())
		end
		assert.that(not other:isDirty())
		Flow.computeLayout(root)
		assert.eq(sizeOf(deep), { 22, 12 })
		assert.that(not root:isDirty() and not deep:isDirty())
	end)

	suite:case("forget measurements that a failed layout left on changed nodes", function(assert)
		local fails = true
		const a = label("a", "HH")
		const inner = Node.new({ flexDirection = "column" }, { a })
		const root = Node.new({ flexDirection = "column" }, {
			inner,
			label("b", "H", {}, function()
				if fails then
					error("no font", 0)
				end
			end),
		})
		const function layOut()
			Flow.computeLayout(root)
		end
		assert.eq(failing(layOut), "no font")
		-- Every node is still dirty from before, so this change reaches no ancestor.
		a:setStyle({ padding = 5 })
		fails = false
		layOut()
		assert.eq({ sizeOf(a), sizeOf(inner), sizeOf(root) }, { { 30, 20 }, { 30, 20 }, { 30, 30 } })
	end)

	suite:case("do not bring back a layout that a failed one wrote over", function(assert)
		local fails = false
		const half = Node.new({ width = "50%" })
		const flaky = label("flaky", "HH", {}, function()
			if fails then
				error("no font", 0)
			end
		end)
		-- The failure comes after `half` got its new width, and leaves `inner` clean.
		const inner = Node.new({ flexDirection = "column", width = "100%" }, { half, flaky })
		const root = Node.new({ flexDirection = "column", width = "100%" }, { inner })
		Flow.computeLayout(root, { width = 200 })
		fails = true
		assert.eq(
			failing(function()
				Flow.computeLayout(root, { width = 80 })
			end),
			"no font"
		)
		assert.that(root:isDirty() and not inner:isDirty())
		assert.eq(half.layout.width, 100)
		fails = false
		Flow.computeLayout(root, { width = 200 })
		assert.eq(half.layout.width, 100)
	end)
end)

test.suite("Caches in overlapping layouts", function(suite)
	suite:beforeEach(function()
		calls = {}
	end)
	-- Some cases wrap the algorithm for flex containers. This puts it back also when a layout in between raises.
	suite:afterEach(function()
		Dispatch.algorithms.flex = flexbox
	end)

	--- Lays out a tree in a new coroutine, up to the first yield. Returns a function that runs the rest.
	const function start(root: Node, width: number): () -> ()
		const thread = coroutine.create(function()
			Flow.computeLayout(root, { width = width })
		end)
		const function continue()
			const resumed, problem = coroutine.resume(thread)
			if not resumed then
				error(problem, 0)
			end
		end
		continue()
		return function()
			while coroutine.status(thread) == "suspended" do
				continue()
			end
		end
	end

	suite:case("do not use fields that an older layout wrote later", function(assert)
		-- The older layout waits in a node that leaves `box`, which then becomes part of another tree.
		const half = Node.new({ width = "50%" })
		const waiting = label("waiting", "HH", {}, coroutine.yield)
		const box = Node.new({ flexDirection = "column", width = "100%" }, { waiting, Node.new(), half })
		const older = start(Node.new({ flexDirection = "column", width = "100%" }, { box }), 200)
		box:removeChild(waiting)
		const root = Node.new({ flexDirection = "column", width = "100%" }, { box })
		Flow.computeLayout(root, { width = 40 })
		assert.that(not root:isDirty())
		assert.eq(half.layout.width, 20)

		older()
		assert.eq(half._size.x, 100, "the older layout went on")
		Flow.computeLayout(root, { width = 40 })
		assert.eq({ box.layout.width, half.layout.width }, { 40, 20 })
	end)

	suite:case("do not use positions that an older layout wrote later", function(assert)
		-- Here it never asks about `moved` again: it is only about to place it.
		const moved = Node.new({ height = 5 })
		const waiting = label("waiting", "HH", {}, coroutine.yield)
		const box = Node.new({ flexDirection = "column", width = 50, paddingTop = 30 }, { moved, waiting })
		Dispatch.algorithms.flex = function(
			node: Node,
			request: Request,
			ignore: boolean,
			knownWidth: number?,
			knownHeight: number?,
			definite: boolean,
			parentWidth: number?,
			parentHeight: number?,
			width: number,
			height: number
		): vector
			-- Like flexbox, but `box` places its first child after laying out all of them.
			const first = node._children[1]
			const size = flexbox(
				node,
				request,
				ignore,
				knownWidth,
				knownHeight,
				definite,
				parentWidth,
				parentHeight,
				width,
				height
			)
			if node == box then
				first._position = vector.create(0, 30)
			end
			return size
		end
		const older = start(box, 200)
		const root = Node.new({ flexDirection = "column", width = 50 }, { moved })
		box:removeChild(waiting)
		Flow.computeLayout(root)
		older()
		Dispatch.algorithms.flex = flexbox
		assert.that(not root:isDirty())
		assert.eq(moved._position.y, 30, "the older layout went on")
		Flow.computeLayout(root)
		assert.eq(moved.layout.y, 0)
	end)

	suite:case("do not use a layout that was stored on top of an older one", function(assert)
		-- Both layouts wait in the middle of `s`, the newer one in the middle of `n` too, which stays clean throughout.
		-- The older one then goes over `n`, and the newer one finishes it and stores it.
		const half = Node.new({ width = "50%" })
		local isArmed = false
		const last = label("last", "HH", {}, function()
			if isArmed then
				isArmed = false
				coroutine.yield()
			end
		end)
		local waits = false
		const waiting = label("waiting", "HH", {}, function()
			if waits then
				coroutine.yield()
			end
		end)
		const n = Node.new({ flexDirection = "column", width = "100%" }, { half, last })
		const s = Node.new({ flexDirection = "column", width = "100%" }, { waiting, Node.new(), n })
		const first = Node.new({ flexDirection = "column", width = "100%" }, { s })
		Flow.computeLayout(first, { width = 100 })
		waits = true
		const older = start(first, 200)
		s:removeChild(waiting)
		const root = Node.new({ flexDirection = "column", width = "100%" }, { s })
		isArmed = true
		const newer = start(root, 40)
		older()
		newer()
		assert.that(root:isDirty() and not n:isDirty())
		Flow.computeLayout(root, { width = 40 })
		assert.that(not root:isDirty())
		assert.eq({ n.layout.width, half.layout.width }, { 40, 20 })
	end)

	suite:case("stay with the newest layout when a node moves below its own child", function(assert)
		-- The older layout is measuring `outer`, and in it `inner`, when the two trade places. It then comes across
		-- `outer` again inside `inner`, with the newer layout finished, before it gets back to the first time.
		const waiting = label("waiting", "HHHHHH", {}, coroutine.yield)
		const inner = Node.new({ flexDirection = "column", padding = 10 }, { waiting, Node.new(), Node.new() })
		const outer = Node.new({ flexDirection = "column" }, { inner, label("last", "HHH") })
		const older = start(Node.new({ flexDirection = "column" }, { outer }), 200)
		outer:removeChild(inner)
		inner:removeChild(waiting)
		inner:insertChild(outer)
		Flow.computeLayout(inner, { width = 40 })
		assert.that(not inner:isDirty())
		older()
		-- `outer` gets 200 of this, as it did the first time.
		Flow.computeLayout(inner, { width = 220 })
		assert.eq({ sizeOf(inner), sizeOf(outer) }, { { 50, 30 }, { 30, 10 } })
	end)

	suite:case("do not take in results of an older layout", function(assert)
		-- The newer layout gives `box` a size, or hides it and so never asks for one.
		for _, hides in { false, true } do
			-- The older layout started measuring `box` when that still had `waiting` in it.
			const waiting = label("waiting", "HHHHHH", {}, coroutine.yield)
			const box = Node.new({ flexDirection = "column" }, { waiting, label("a", "HH") })
			const older = start(Node.new({ flexDirection = "column" }, { box }), 200)
			box:removeChild(waiting)
			const middle = Node.new({ flexDirection = "column", display = if hides then "none" else "flex" }, { box })
			const root = Node.new({ flexDirection = "column" }, { middle })
			Flow.computeLayout(root, { width = 100 })
			assert.that(not root:isDirty())
			older()
			middle:setStyle({})
			Flow.computeLayout(root, { width = 200 })
			assert.eq({ sizeOf(root), sizeOf(box) }, { { 20, 10 }, { 20, 10 } })
		end
	end)

	--- Lays out a chain, and returns how often that called its measure function.
	const function callsWith(root: Node, width: number): number?
		Flow.computeLayout(root, { width = width })
		return taken().outer
	end
	--- Nested nodes with a label at the end, whose measure function runs `callback`.
	const function chain(callback: () -> ()): Node
		local node = label("outer", "HH HH", {}, callback)
		for _ = 1, 12 do
			node = Node.new({ flexDirection = "column" }, { node })
		end
		return node
	end
	const EXPECTED_CALLS = 3

	suite:case("work on after a measure function has laid out another tree", function(assert)
		assert.eq(callsWith(chain(function() end), 30), EXPECTED_CALLS)
		const inner = Node.new({ flexDirection = "column" }, { label("inner", "HH") })
		const root = chain(function()
			Flow.computeLayout(inner)
		end)
		assert.eq(callsWith(root, 30), EXPECTED_CALLS)
		assert.that(not root:isDirty())
		assert.eq(callsWith(root, 30), nil)
	end)

	suite:case("work on when a measure function changes another tree each time", function(assert)
		local active = true
		const root = chain(function()
			if active then
				Flow.computeLayout(Node.new({ flexDirection = "column" }, { Node.new() }))
			end
		end)
		-- Both for nodes that start dirty and for ones that start clean.
		assert.eq(callsWith(root, 30), EXPECTED_CALLS)
		assert.that(root:isDirty())
		active = false
		assert.eq(callsWith(root, 30), EXPECTED_CALLS)
		assert.that(not root:isDirty())
		active = true
		assert.eq(callsWith(root, 31), EXPECTED_CALLS)
		assert.that(root:isDirty())
	end)
end)

test.suite("Random trees", function(suite)
	useAlgorithm(suite, RandomTrees.algorithm)

	suite:case("get the same layout from the cache as without one", function(assert)
		local clean, dirty, raised, measured = 0, 0, 0, 0
		for seed = 1, 400 do
			const counts = RandomTrees.run(seed, 200)
			clean += counts.clean
			dirty += counts.dirty
			raised += counts.raised
			measured += counts.measured
		end
		-- The run is only worth something if each of these happened often.
		assert.that(clean > 10000 and dirty > 100 and raised > 100 and measured > 1000)
	end)

	suite:case("get the same layout from the cache as without one, with sizing keywords", function(assert)
		local clean, dirty = 0, 0
		for seed = 1, 200 do
			const counts = RandomTrees.run(seed, 200, true)
			clean += counts.clean
			dirty += counts.dirty
		end
		assert.that(clean > 5000 and dirty > 50)
	end)

	suite:case("get the same layout from the cache as without one, with balanced lines", function(assert)
		local clean, dirty = 0, 0
		for seed = 1, 200 do
			const counts = RandomTrees.run(seed, 200, true, true)
			clean += counts.clean
			dirty += counts.dirty
		end
		assert.that(clean > 5000 and dirty > 50)
	end)

	suite:case("get the same layout from the cache as without one, with orders", function(assert)
		local clean, dirty = 0, 0
		for seed = 1, 200 do
			const counts = RandomTrees.run(seed, 200, true, true, true)
			clean += counts.clean
			dirty += counts.dirty
		end
		assert.that(clean > 5000 and dirty > 50)
	end)
end)
