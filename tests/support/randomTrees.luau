--- Random testing of relayout. Changes random trees in random ways, lays them out again and again, and compares each
--- layout that Flow marks clean with that of a new copy of the tree, which never uses a cache and is published in full.
--- After the other layouts that succeed, it checks that every node was published as the walk over the whole tree would.
---
--- Measure functions misbehave at random: they raise, change nodes, lay out trees and yield, so that several layouts are
--- in progress at once.

const Contract = require("../../src/compute/contract")
const Counters = require("../../src/tree/counters")
const Flow = require("../../src")
const compute = require("./compute")
const flexbox = require("../../src/compute/flexbox").compute
const Content = require("../../src/compute/content")
const probe = require("./probe")
const round = require("../../src/compute/round")
const text = require("./text")

const Node = Flow.Node

type Node = Flow.Node
type Request = Contract.Request
type Rounding = { read width: Flow.AvailableSpace, read height: Flow.AvailableSpace, read rounding: boolean }
--- A part that left its tree, with its old containing block and the window of its old tree.
type Detached = { part: Node, above: Node?, old: Rounding }

--- Uses flexbox, and `probe` for nodes whose scrollbars are an odd number of pixels wide, in the same tree. `probe` has no
--- scrollbars, so their width is free to say so, and `setStyle` keeps it. Has to be registered while `run` runs.
const function mixed(
	node: Node,
	request: Request,
	ignoreSizeStyles: boolean,
	knownWidth: number?,
	knownHeight: number?,
	isKnownHeightDefinite: boolean,
	parentWidth: number?,
	parentHeight: number?,
	width: number,
	height: number
): vector
	const algorithm = if node._style.scrollbarWidth % 2 == 1 then probe else flexbox
	return algorithm(
		node,
		request,
		ignoreSizeStyles,
		knownWidth,
		knownHeight,
		isKnownHeightDefinite,
		parentWidth,
		parentHeight,
		width,
		height
	)
end

const NODES = 12
const MAX_DEPTH = 4
const MAX_THREADS = 3
const FAILURE = "failed on purpose"

const SPACES: { Flow.AvailableSpace } = { 0, 33.3, 80, 80.00000001, 200, "min-content", "max-content" }
const ROOMS = { 0, -0, 33.3, 33.30000001, 80, math.huge, -math.huge }
const REQUESTS: { Request } = { "measureWidth", "measureHeight", "measureBoth", "measureBaseline" }
const CONTENTS = { text("HH HHH H"), text("HHHHHH"), text("H H H H H", 7.3) }

--- Private vectors that are not part of a layout.
const BOOKKEEPING: { [string]: boolean } = { _layoutSpace = true, _layoutParentSize = true, _publishedWith = true }

const function chance(probability: number): boolean
	return math.random() < probability
end

const function pick<T>(options: { T }): T
	return options[math.random(#options)]
end

const function maybe<T>(probability: number, value: T): T?
	return if chance(probability) then value else nil
end

--- Whether `randomStyle` gives sizes sizing keywords.
local useKeywords = false
const SIZING_KEYWORDS = { "min-content", "max-content", "fit-content", "stretch" }
--- Whether `randomStyle` balances lines and asks for a number of them.
local useBalance = false
const WRAPS: { index<Flow.StyleInput, "flexWrap"> } = { "wrap", "wrap-reverse", "nowrap" }
const BALANCED_WRAPS: { index<Flow.StyleInput, "flexWrap"> } =
	{ "wrap", "wrap-reverse", "nowrap", "balance", "wrap-reverse balance" }
--- Whether `randomStyle` gives some items an `order`.
local useOrder = false
const BASIS_KEYWORDS = { "content", table.unpack(SIZING_KEYWORDS) }

const function randomStyle(): Flow.StyleInput
	const lengths: { number | string } = { 0, 12, 33.3, 60, "50%", "33%", "100%" }
	const keywordWidth = if useKeywords then maybe(0.15, pick(SIZING_KEYWORDS)) else nil
	const keywordHeight = if useKeywords then maybe(0.15, pick(SIZING_KEYWORDS)) else nil
	const keywordBasis = if useKeywords then maybe(0.1, pick(BASIS_KEYWORDS)) else nil
	const edges: { number | string } = { 1, 5.6, "10%" }
	const isProbe = chance(0.4)
	return {
		display = if chance(0.15) then "none" else "flex",
		direction = if chance(0.4) then "rtl" else "ltr",
		boxSizing = if chance(0.3) then "content-box" else "border-box",
		overflow = if chance(0.2) then "scroll" else "visible",
		-- An odd width is what `mixed` tells `probe` nodes by.
		scrollbarWidth = (maybe(0.5, 4) or 0) + (if isProbe then 1 else 0),
		position = pick({ "static", "static", "static", "static", "relative", "absolute", "absolute", "fixed" }),
		left = maybe(0.2, pick(edges)),
		right = maybe(0.2, pick(edges)),
		top = maybe(0.2, pick(edges)),
		bottom = maybe(0.2, pick(edges)),
		width = keywordWidth or maybe(0.5, pick(lengths)),
		height = keywordHeight or maybe(0.3, pick(lengths)),
		minWidth = maybe(0.2, pick(lengths)),
		maxWidth = maybe(0.2, pick(lengths)),
		minHeight = maybe(0.1, pick(lengths)),
		maxHeight = maybe(0.1, pick(lengths)),
		aspectRatio = maybe(0.2, 1.5),
		margin = maybe(0.2, pick(edges)),
		padding = maybe(0.3, pick(edges)),
		border = maybe(0.2, 1.5),
		flexDirection = maybe(0.6, pick({ "row", "column", "row-reverse", "column-reverse" })),
		flexWrap = maybe(0.3, pick(if useBalance then BALANCED_WRAPS else WRAPS)),
		alignContent = maybe(
			0.3,
			pick({ "flex-start", "center", "stretch", "space-between", "space-around", "safe end", "unsafe end" })
		),
		gap = maybe(0.2, pick(edges)),
		alignItems = maybe(0.3, pick({ "flex-start", "center", "flex-end", "stretch", "safe end", "baseline" })),
		justifyContent = maybe(0.3, pick({ "center", "flex-end", "space-between", "space-evenly", "safe center" })),
		flexGrow = maybe(0.4, pick({ 0.5, 1, 2 })),
		flexShrink = maybe(0.3, pick({ 0, 0.5, 3 })),
		flexBasis = keywordBasis or maybe(0.3, pick(lengths)),
		alignSelf = maybe(0.2, pick({ "auto", "center", "stretch", "flex-end", "baseline", "safe end", "unsafe end" })),
		marginLeft = maybe(0.1, "auto"),
		marginTop = maybe(0.1, "auto"),
		flexLineCount = if useBalance then maybe(0.4, pick({ 2, 3, 7 })) else nil,
		order = if useOrder then maybe(0.3, pick({ -1, 1, 2 })) else nil,
	}
end

const function rootOf(node: Node): Node
	local root = node
	while const parent = root._parent do
		root = parent
	end
	return root
end

const function heightOf(node: Node): number
	local height = 0
	for _, child in node._children do
		height = math.max(height, heightOf(child))
	end
	return height + 1
end

const function depthOf(node: Node): number
	local depth = 1
	while const parent = node._parent do
		node = parent
		depth += 1
	end
	return depth
end

--- Runs `callback`, then makes Flow forget that it did.
const function unnoticed(callback: () -> ())
	const before = table.clone(Counters)
	callback()
	for name, value in before :: { [string]: number } do
		(Counters :: { [string]: number })[name] = value
	end
end

export type Counts = { clean: number, dirty: number, raised: number, measured: number }

--- Runs `steps` random steps. Raises with a description of the first wrong result. The same seed gives the same steps.
--- `keywords` gives some sizes sizing keywords, `balance` some containers balanced lines and a number of lines, and
--- `order` some items an order.
const function run(seed: number, steps: number, keywords: boolean?, balance: boolean?, order: boolean?): Counts
	useKeywords = keywords == true
	useBalance = balance == true
	useOrder = order == true
	math.randomseed(seed)
	const counts: Counts = { clean = 0, dirty = 0, raised = 0, measured = 0 }
	const nodes: { Node } = {}
	--- What each node's measure function measures. Missing for nodes without one.
	const contents: { [Node]: Flow.MeasureFunction } = {}
	const threads: { thread } = {}
	--- The node whose measure function each of them last paused in.
	const waiting: { [thread]: Node } = {}
	--- How likely measure functions are to misbehave, and to pause if a thread runs them.
	local mischief, pauses = 0, 0
	local act: (nested: boolean) -> ()

	const function copy(node: Node): Node
		const children: { Node } = {}
		for index, child in node._children do
			children[index] = copy(child)
		end
		const result = Node.new(nil, children)
		result._style = node._style
		result._measure = contents[node]
		-- A cache that belongs to a newer layout is never used.
		result._cacheOwner = math.huge
		return result
	end

	const function compare(actual: Node, expected: Node, path: string)
		if actual:isDirty() then
			error(`seed {seed}: {path} is dirty in a clean tree`, 0)
		end
		const fields = expected :: { read [string]: unknown }
		for name, value in actual :: { read [string]: unknown } do
			if type(value) == "vector" and not BOOKKEEPING[name] then
				if fields[name] ~= value then
					error(`seed {seed}: {path}{name} is {value}, expected {fields[name]}`, 0)
				end
			end
		end
		if actual._baseline ~= expected._baseline then
			error(`seed {seed}: {path}_baseline is {actual._baseline}, expected {expected._baseline}`, 0)
		end
		-- Read by name, because a layout table lacks the field until content has moved.
		const offset, expectedOffset = actual.layout.contentOffsetY, expected.layout.contentOffsetY
		if offset ~= expectedOffset then
			error(`seed {seed}: {path}contentOffsetY is {offset}, expected {expectedOffset}`, 0)
		end
		for name, value in expected.layout :: { read [string]: number } do
			const got = (actual.layout :: { read [string]: number })[name]
			if got ~= value then
				error(`seed {seed}: {path}{name} is {got}, expected {value}`, 0)
			end
		end
		for index, child in actual._children do
			compare(child, expected._children[index], `{path}{index}.`)
		end
	end

	--- Checks that `layout` has what the private fields say, for a whole tree. Dirty trees need this, because their
	--- private fields are not those of a new copy.
	const function checkPublished(node: Node, rounding: boolean, parentFraction: vector, path: string)
		const published = table.clone(node._layout)
		local fraction = vector.zero
		if rounding then
			fraction = round(node, parentFraction)
		else
			const layout = node._layout
			layout.x, layout.y = node._position.x, node._position.y
			layout.width, layout.height = node._size.x, node._size.y
			layout.paddingLeft, layout.paddingTop = node._paddingStart.x, node._paddingStart.y
			layout.borderRight, layout.borderBottom = node._borderEnd.x, node._borderEnd.y
			const scrollStart, scrollEnd = Content.scrollEdges(node, vector.zero, node._size)
			const scrollSize = scrollEnd - scrollStart + vector.zero
			layout.scrollWidth, layout.scrollHeight = scrollSize.x, scrollSize.y
			layout.contentOffsetY = node._paddingStart.z
		end
		if published.contentOffsetY ~= node._layout.contentOffsetY then
			error(`seed {seed}: {path}contentOffsetY was published as {published.contentOffsetY}`, 0)
		end
		for name, value in node._layout :: { read [string]: unknown } do
			const got = (published :: { read [string]: unknown })[name]
			if got ~= value then
				error(`seed {seed}: {path}{name} was published as {got}, expected {value}`, 0)
			end
		end
		for index, child in node._children do
			checkPublished(child, rounding, fraction, `{path}{index}.`)
		end
	end

	const function layOut(root: Node, options: Rounding)
		const editsBefore, layoutsBefore = Counters.edits, Counters.layouts
		const succeeded, problem = pcall(Flow.computeLayout, root, options)
		if not succeeded then
			const message = tostring(problem)
			if not (string.find(message, FAILURE, 1, true) or string.find(message, "was laid out again", 1, true)) then
				error(`seed {seed}: {message}`, 0)
			elseif Counters.layouts == layoutsBefore + 1 and not root:isDirty() then
				-- A newer layout may have finished meanwhile, and then the root is clean for a good reason.
				error(`seed {seed}: a failed layout left its root clean`, 0)
			end
			counts.raised += 1
		elseif root:isDirty() then
			if Counters.edits == editsBefore then
				error(`seed {seed}: a layout that nothing disturbed left its root dirty`, 0)
			end
			counts.dirty += 1
			-- The root may have joined another tree meanwhile, but its own layout started at its own corner.
			checkPublished(root, options.rounding, vector.zero, "")
		else
			counts.clean += 1
			unnoticed(function()
				const expected = copy(root)
				Flow.computeLayout(expected, options)
				compare(root, expected, "")
			end)
		end
	end

	const function measure(node: Node)
		const ignore = chance(0.3)
		const knownWidth, knownHeight = maybe(0.3, pick({ 0, -0, 33.3, 80 })), maybe(0.3, pick({ 0, 20 }))
		const isDefinite = chance(0.7)
		const parentWidth, parentHeight = maybe(0.6, pick({ 0, 80, 120 })), maybe(0.6, pick({ 0, 80, 120 }))
		const width, height = pick(ROOMS), pick(ROOMS)
		const function ask(asked: Node, request: Request): vector
			return compute(
				asked,
				request,
				ignore,
				knownWidth,
				knownHeight,
				isDefinite,
				parentWidth,
				parentHeight,
				width,
				height
			)
		end
		-- Each side has one size for the same parameters, whichever request asks for it, because a measurement of both
		-- sides answers for one.
		unnoticed(function()
			const both = ask(copy(node), "measureBoth")
			const width, height = ask(copy(node), "measureWidth"), ask(copy(node), "measureHeight")
			if width.x ~= both.x or height.y ~= both.y then
				error(`seed {seed}: measureWidth gave {width}, measureHeight {height} and measureBoth {both}`, 0)
			end
		end)
		-- Twice, because a measurement of one side must not answer for the other.
		for _ = 1, 2 do
			const request = pick(REQUESTS)
			const size = ask(node, request)
			counts.measured += 1
			unnoticed(function()
				const expected = ask(copy(node), request)
				if
					(request ~= "measureHeight" and size.x ~= expected.x)
					or (request ~= "measureWidth" and size.y ~= expected.y)
					or (request == "measureBaseline" and size.z ~= expected.z)
				then
					error(`seed {seed}: {request} gave {size}, expected {expected}`, 0)
				end
			end)
		end
	end

	--- What each root was last laid out with, because caches matter most when that is repeated.
	const latest: { [Node]: Rounding } = {}
	--- Parts that left their trees, to be laid out alone later.
	const detached: { Detached } = {}

	--- The nearest ancestor that is not static: the old containing block of a part, if it is absolutely positioned.
	const function containingBlockOf(node: Node): Node?
		local above = node._parent
		while above and above._style.position == "static" do
			above = above._parent
		end
		return above
	end

	--- Where the cache can answer for a part that left its tree: a window the size of its old containing block as it is
	--- now, or else the window of its old tree.
	const function windowOf(above: Node?, old: Rounding): Rounding
		if above then
			const size = above._size - above._borderStart - above._borderEnd - above._scrollbarSize
			return { width = math.max(size.x, 0), height = math.max(size.y, 0), rounding = old.rounding }
		end
		return old
	end

	const function setContent(node: Node)
		if #node._children > 0 then
			return
		end
		if chance(0.2) then
			contents[node] = nil
			node:setMeasure(nil)
			return
		end
		contents[node] = pick(CONTENTS)
		if node._measure and chance(0.7) then
			node:markDirty()
			return
		end
		node:setMeasure(function(...)
			-- The answer is that for the content before any mischief, as if it took time to work out.
			const content = contents[node] or CONTENTS[1]
			for _ = 1, 2 do
				if chance(mischief) then
					act(true)
				end
				-- Takes out a part whose layout is running, which then ends after it has left.
				if chance(mischief / 2) then
					-- Most often a box that is out of flow, which a window the size of its containing block lays out alone
					-- with the key that it had in its tree.
					local part = node._parent
					const isOutOfFlowPreferred = chance(0.7)
					while part and part._parent do
						const position = part._style.position
						const isOutOfFlow = position == "absolute" or position == "fixed"
						if if isOutOfFlowPreferred then isOutOfFlow else chance(0.5) then
							break
						end
						part = part._parent
					end
					const parent = part and part._parent
					if part and parent then
						const old, above = latest[rootOf(part)], containingBlockOf(part)
						parent:removeChild(part)
						if old then
							table.insert(detached, { part = part, above = above, old = old })
						end
					end
				end
				const thread = coroutine.running()
				if chance(pauses) and table.find(threads, thread) then
					waiting[thread] = node
					coroutine.yield()
				end
			end
			if chance(mischief / 2) then
				error(FAILURE, 0)
			end
			return content(...)
		end)
	end

	const function move(node: Node)
		const parent = pick(nodes)
		if chance(0.3) then
			if const old = node._parent then
				old:removeChild(node)
			end
		elseif rootOf(parent) ~= node and parent ~= node and not parent._measure then
			local above: Node? = parent
			while above do
				if above == node then
					return
				end
				above = above._parent
			end
			if depthOf(parent) + heightOf(node) <= MAX_DEPTH then
				parent:insertChild(node)
				if chance(0.2) then
					const children = table.clone(parent._children)
					table.insert(children, 1, table.remove(children) :: Node)
					parent:setChildren(children)
				end
			end
		end
	end

	const function resume(thread: thread, ...: unknown)
		const resumed, problem = coroutine.resume(thread, ...)
		if not resumed then
			error(problem, 0)
		end
		if coroutine.status(thread) == "dead" then
			table.remove(threads, table.find(threads, thread))
		end
	end

	const function start(root: Node, options: Rounding): thread
		const thread = coroutine.create(layOut)
		table.insert(threads, thread)
		resume(thread, root, options)
		return thread
	end

	--- Lays out a tree that starts out clean, takes the part that this waits in out of the tree, and lays that out too
	--- before either layout is finished. Random steps hardly ever do all of this in order.
	const function overlap(root: Node)
		const function options(): Rounding
			return { width = pick(SPACES), height = pick(SPACES), rounding = chance(0.5) }
		end
		layOut(root, options())
		pauses = 0.5
		const older = start(root, options())
		const node = waiting[older]
		const parent = node and node._parent
		if coroutine.status(older) == "suspended" and node and parent then
			parent:removeChild(node)
			if const above = parent._parent then
				above:removeChild(parent)
			end
			const newerOptions = options()
			const newer = start(parent, newerOptions)
			-- It measures before it lays out, so it has to pause a few times to be halfway through the latter.
			for _ = 1, math.random(0, 6) do
				if coroutine.status(newer) == "suspended" then
					resume(newer)
				end
			end
			pauses = 0
			for _, thread in if chance(0.7) then { older, newer } else { newer, older } do
				if coroutine.status(thread) == "suspended" then
					resume(thread)
				end
			end
			layOut(parent, newerOptions)
		end
		pauses = 0
	end

	--- A new tree with room for two layouts to pause in different places and overwrite each other.
	const function pausingTree(): Node
		const function leaf(): Node
			const node = Node.new(randomStyle())
			setContent(node)
			return node
		end
		const inner = Node.new(randomStyle(), { leaf(), leaf() })
		return Node.new(randomStyle(), { Node.new(randomStyle(), { leaf(), leaf(), inner }) })
	end

	act = function(nested: boolean)
		if not nested and #detached > 0 and chance(0.3) then
			const entry = table.remove(detached, math.random(#detached)) :: Detached
			if entry.part._parent == nil then
				layOut(entry.part, windowOf(entry.above, entry.old))
			end
			return
		end
		const node = pick(nodes)
		const choice = math.random()
		if choice < 0.15 then
			node:setStyle(randomStyle())
		elseif choice < 0.25 then
			setContent(node)
		elseif choice < 0.45 then
			-- A part that leaves its tree is often laid out alone at once, where the cache can answer: in a window the size
			-- of its old containing block, or in the window of its old tree.
			const old, above = latest[rootOf(node)], containingBlockOf(node)
			const hadParent = node._parent ~= nil
			move(node)
			if old and hadParent and node._parent == nil and chance(0.5) then
				-- A measure function that takes it out leaves it for a later layout, after the running one has finished.
				if nested or chance(0.5) then
					table.insert(detached, { part = node, above = above, old = old })
				else
					layOut(node, windowOf(above, old))
				end
			end
		elseif choice < 0.5 then
			node:setStyle({ display = if node._style.display == "none" then "flex" else "none" })
		elseif choice < 0.6 and mischief == 0 then
			measure(node)
		elseif choice < 0.65 and mischief == 0 then
			overlap(if chance(0.2) then rootOf(node) else pausingTree())
		else
			const root = rootOf(node)
			local options = latest[root]
			if options == nil or chance(0.4) then
				options = { width = pick(SPACES), height = pick(SPACES), rounding = chance(0.5) }
				latest[root] = options
			elseif chance(0.2) then
				-- The same layout, published in another way.
				options = { width = options.width, height = options.height, rounding = not options.rounding }
				latest[root] = options
			end
			if nested or #threads >= MAX_THREADS or chance(0.5) then
				layOut(root, options)
			else
				start(root, options)
			end
		end
	end

	for index = 1, NODES do
		const node = Node.new(randomStyle())
		nodes[index] = node
		setContent(node)
		move(node)
	end
	for step = 1, steps do
		-- Without mischief most of the time, so that nodes also get to be clean. Layouts started before then stay paused
		-- for a while, as others finish undisturbed.
		mischief = if step % 40 < 25 then 0 else 0.08
		pauses = mischief * 2
		if #threads > 0 and chance(0.15) then
			resume(pick(threads))
		else
			act(false)
		end
		for _, node in nodes do
			const parent = node._parent
			if parent and node:isDirty() and not parent:isDirty() then
				error(`seed {seed}: a dirty node has a clean parent`, 0)
			end
		end
	end
	return counts
end

return table.freeze({
	algorithm = mixed,
	run = run,
})
