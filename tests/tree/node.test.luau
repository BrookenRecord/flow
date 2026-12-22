const Flow = require("../../src")
const test = require("@std/test")

const Node = Flow.Node

type Node = Flow.Node

-- The methods' signatures reject the mistakes that these tests make on purpose.
const function untyped<T>(value: unknown): T
	return value :: T
end

const function measure(): (number, number)
	return 10, 20
end

--- Marks a whole tree as laid out.
const function clean(node: Node)
	node._dirty = false
	for _, child in node._children do
		clean(child)
	end
end

--- Checks by identity, because nodes refer to each other and cannot be compared by value.
const function hasChildren(node: Node, expected: { read Node }): boolean
	if #node._children ~= #expected then
		return false
	end
	for index, child in expected do
		if node._children[index] ~= child or child._parent ~= node then
			return false
		end
	end
	return true
end

--- Returns the error a callback raises, starting from the position it blames in this file.
const function errorFrom(callback: () -> ()): string?
	const succeeded, message = pcall(callback)
	return if succeeded then nil else string.match(tostring(message), "node%.test%.luau:%d+: .*$")
end

--- The result of `errorFrom` when the first line inside the callback gets the blame.
const function blaming(callback: () -> (), message: string): string
	return `node.test.luau:{debug.info(callback, "l") + 1}: {message}`
end

test.suite("Node.new", function(suite)
	suite:case("creates a dirty node without children", function(assert)
		const node = Node.new()
		assert.that(node:isDirty())
		assert.that(hasChildren(node, {}))
	end)

	suite:case("takes children without a style", function(assert)
		const child = Node.new()
		assert.that(hasChildren(Node.new(nil, { child }), { child }))
	end)

	suite:case("moves children from their previous parent", function(assert)
		const child = Node.new()
		const before = Node.new({}, { child })
		clean(before)
		const after = Node.new({}, { child })
		assert.that(hasChildren(before, {}))
		assert.that(hasChildren(after, { child }))
		assert.that(before:isDirty())
	end)

	suite:case("leaves children where they were when the style or another child is invalid", function(assert)
		const child = Node.new()
		const parent = Node.new({}, { child })
		clean(parent)
		assert.that(errorFrom(function()
			Node.new({ width = -1 }, { child })
		end) ~= nil)
		assert.that(errorFrom(function()
			Node.new({}, { child, child })
		end) ~= nil)
		assert.that(hasChildren(parent, { child }))
		assert.that(not parent:isDirty())
	end)
end)

test.suite("Node:insertChild", function(suite)
	suite:case("appends, or inserts at an index", function(assert)
		const a, b, c, d = Node.new(), Node.new(), Node.new(), Node.new()
		const parent = Node.new()
		parent:insertChild(b)
		parent:insertChild(a, 1)
		parent:insertChild(d, 3)
		parent:insertChild(c, 3)
		assert.that(hasChildren(parent, { a, b, c, d }))
	end)

	suite:case("moves a node from its previous parent and dirties both", function(assert)
		const child, sibling = Node.new(), Node.new()
		const before, after = Node.new({}, { child, sibling }), Node.new()
		const root = Node.new({}, { before })
		clean(root)
		clean(after)
		after:insertChild(child)
		assert.that(hasChildren(before, { sibling }))
		assert.that(hasChildren(after, { child }))
		assert.that(root:isDirty() and before:isDirty() and after:isDirty())
		assert.that(not child:isDirty() and not sibling:isDirty())
	end)

	suite:case("puts a child that moves within its parent at the given index", function(assert)
		const a, b, c = Node.new(), Node.new(), Node.new()
		const expected = {
			{ b, a, c },
			{ b, c, a },
		}
		for offset, children in expected do
			const parent = Node.new({}, { a, b, c })
			clean(parent)
			parent:insertChild(a, offset + 1)
			assert.that(hasChildren(parent, children))
			assert.that(parent:isDirty())
		end

		const parent = Node.new({}, { a, b, c })
		parent:insertChild(c, 1)
		assert.that(hasChildren(parent, { c, a, b }))
		parent:insertChild(c)
		assert.that(hasChildren(parent, { a, b, c }))
	end)

	suite:case("does nothing when the child is already in place", function(assert)
		const a, b = Node.new(), Node.new()
		const parent = Node.new({}, { a, b })
		clean(parent)
		parent:insertChild(a, 1)
		parent:insertChild(b)
		assert.that(hasChildren(parent, { a, b }))
		assert.that(not parent:isDirty())
	end)
end)

test.suite("Node:removeChild", function(suite)
	suite:case("detaches the child and dirties only the parent and its ancestors", function(assert)
		const a, b, c = Node.new(), Node.new(), Node.new()
		const parent = Node.new({}, { a, b, c })
		const root = Node.new({}, { parent })
		clean(root)
		parent:removeChild(b)
		assert.that(hasChildren(parent, { a, c }))
		assert.that(b._parent == nil)
		assert.that(root:isDirty() and parent:isDirty())
		assert.that(not a:isDirty() and not b:isDirty() and not c:isDirty())

		clean(root)
		b:markDirty()
		assert.that(not parent:isDirty())
	end)
end)

test.suite("Node:setChildren", function(suite)
	suite:case("replaces the children", function(assert)
		const a, b, c = Node.new(), Node.new(), Node.new()
		const parent = Node.new({}, { a, b })
		parent:setChildren({ c, b })
		assert.that(hasChildren(parent, { c, b }))
		assert.that(a._parent == nil)
		parent:setChildren({})
		assert.that(hasChildren(parent, {}))
		assert.that(b._parent == nil and c._parent == nil)
	end)

	suite:case("moves children from other parents, including its own descendants", function(assert)
		const moved, grandchild = Node.new(), Node.new()
		const child = Node.new({}, { grandchild })
		const other, parent = Node.new({}, { moved }), Node.new({}, { child })
		clean(other)
		clean(parent)
		parent:setChildren({ grandchild, child, moved })
		assert.that(hasChildren(parent, { grandchild, child, moved }))
		assert.that(hasChildren(child, {}))
		assert.that(hasChildren(other, {}))
		assert.that(parent:isDirty() and child:isDirty() and other:isDirty())
		assert.that(not grandchild:isDirty() and not moved:isDirty())
	end)

	suite:case("dirties the node only when the list changes", function(assert)
		const a, b = Node.new(), Node.new()
		const parent = Node.new({}, { a, b })
		clean(parent)
		parent:setChildren({ a, b })
		assert.that(not parent:isDirty())
		const lists: { { Node } } = { { b, a }, { b }, { b, a }, {} }
		for _, children in lists do
			parent:setChildren(children)
			assert.that(parent:isDirty())
			clean(parent)
		end
	end)

	suite:case("neither keeps nor changes the host's table", function(assert)
		const a, b = Node.new(), Node.new()
		const children = { a }
		const parent = Node.new({}, children)
		parent:insertChild(b)
		assert.that(#children == 1)
		table.insert(children, Node.new())
		assert.that(hasChildren(parent, { a, b }))
		parent:setChildren(table.freeze({ b, a }))
		parent:removeChild(b)
		assert.that(hasChildren(parent, { a }))
	end)
end)

test.suite("Node:setStyle", function(suite)
	suite:case("dirties the node only when the style changes", function(assert)
		const node = Node.new({ width = 10, padding = 4 })
		clean(node)
		node:setStyle({ width = 10, paddingLeft = 4, padding = 4 })
		assert.that(not node:isDirty())
		node:setStyle({ width = 11, padding = 4 })
		assert.that(node:isDirty())
	end)

	suite:case("compares the flexbox properties by value", function(assert)
		const function style(): { [string]: unknown }
			return {
				flexDirection = "column",
				flexWrap = "wrap",
				rowGap = 4,
				columnGap = "5%",
				alignItems = "safe center",
				alignContent = "end",
				justifyContent = "space-between",
				flexGrow = 2,
				flexShrink = 3,
				flexBasis = 10,
				alignSelf = "baseline",
			}
		end
		const node = Node.new(untyped<<Flow.StyleInput>>(style()))
		clean(node)
		node:setStyle(untyped<<Flow.StyleInput>>(style()))
		assert.that(not node:isDirty())

		for property in style() do
			const changed = style()
			changed[property] = nil
			node:setStyle(untyped<<Flow.StyleInput>>(changed))
			assert.that(node:isDirty(), property)
			node:setStyle(untyped<<Flow.StyleInput>>(style()))
			clean(node)
		end
	end)

	suite:case("compares sizing keywords by value", function(assert)
		const node = Node.new({ width = "min-content", height = "stretch", flexBasis = "content" })
		clean(node)
		node:setStyle({ width = "min-content", height = "stretch", flexBasis = "content" })
		assert.that(not node:isDirty())
		node:setStyle({ width = "max-content", height = "stretch", flexBasis = "content" })
		assert.that(node:isDirty())
		clean(node)
		node:setStyle({ width = "max-content", height = "stretch", flexBasis = "auto" })
		assert.that(node:isDirty())
	end)

	suite:case("returns omitted properties to their defaults", function(assert)
		const node = Node.new({ width = 10, display = "none" })
		clean(node)
		node:setStyle({ width = 10 })
		assert.that(node:isDirty())
		clean(node)
		node:setStyle({ width = 10, display = "flex" })
		assert.that(not node:isDirty())
	end)

	suite:case("keeps the style when the new one is invalid", function(assert)
		const node = Node.new({ width = 10 })
		clean(node)
		assert.that(errorFrom(function()
			node:setStyle({ width = -1 })
		end) ~= nil)
		assert.that(not node:isDirty())
		node:setStyle({ width = 10 })
		assert.that(not node:isDirty())
	end)
end)

test.suite("Node:setMeasure", function(suite)
	suite:case("dirties the node only when the function changes", function(assert)
		const node = Node.new()
		clean(node)
		node:setMeasure(nil)
		assert.that(not node:isDirty())
		node:setMeasure(measure)
		assert.that(node:isDirty())
		clean(node)
		node:setMeasure(measure)
		assert.that(not node:isDirty())
		node:setMeasure(nil)
		assert.that(node:isDirty())
	end)

	suite:case("allows children once removed, and the reverse", function(assert)
		const node, child = Node.new(), Node.new()
		node:setMeasure(measure)
		node:setChildren({})
		node:setMeasure(nil)
		node:insertChild(child)
		node:removeChild(child)
		node:setMeasure(measure)
		assert.that(node._measure == measure)
	end)
end)

test.suite("Node:markDirty", function(suite)
	suite:case("dirties the node and its ancestors, but nothing else", function(assert)
		const leaf, sibling = Node.new(), Node.new()
		const parent, uncle = Node.new({}, { leaf, sibling }), Node.new()
		const root = Node.new({}, { parent, uncle })
		clean(root)
		parent:markDirty()
		assert.that(root:isDirty() and parent:isDirty())
		assert.that(not leaf:isDirty() and not sibling:isDirty() and not uncle:isDirty())
		leaf:markDirty()
		assert.that(leaf:isDirty())
		assert.that(not sibling:isDirty() and not uncle:isDirty())
	end)

	suite:case("stops at the first dirty ancestor", function(assert)
		const leaf = Node.new()
		const parent = Node.new({}, { leaf })
		const root = Node.new({}, { parent })
		clean(root)
		-- A state Flow never produces, which shows where the walk ends.
		parent._dirty = true
		leaf:markDirty()
		assert.that(leaf:isDirty())
		assert.that(not root:isDirty())
	end)

	suite:case("reaches the ancestors of a dirty subtree inserted under a clean parent", function(assert)
		const parent = Node.new()
		const root = Node.new({}, { parent })
		for _, insert in
			{
				function(child: Node)
					parent:insertChild(child)
				end,
				function(child: Node)
					parent:setChildren({ child })
				end,
			}
		do
			clean(root)
			insert(Node.new({}, { Node.new() }))
			assert.that(parent:isDirty() and root:isDirty())
		end
	end)
end)

test.suite("Node errors", function(suite)
	suite:case("name the problem, blame the host's line and leave the tree unchanged", function(assert)
		const leaf, child, sibling = Node.new(), Node.new(), Node.new()
		const measured, stranger = Node.new(), Node.new()
		child:insertChild(leaf)
		measured:setMeasure(measure)
		const root = Node.new({}, { child, sibling, measured })
		clean(root)
		clean(stranger)

		const both = "A node cannot have both children and a measure function"
		const cycle = "Cannot insert a node into itself or one of its descendants"
		const mistakes: { [string]: { () -> () } } = {
			["Expected the child to be a node, got table"] = {
				function()
					root:insertChild(untyped<<Node>>({}))
				end,
				function()
					root:removeChild(untyped<<Node>>({}))
				end,
			},
			["Expected the child to be a node, got nil"] = {
				function()
					root:insertChild(untyped<<Node>>(nil))
				end,
				function()
					root:removeChild(untyped<<Node>>(nil))
				end,
			},
			[both] = {
				function()
					measured:insertChild(stranger)
				end,
				function()
					measured:setChildren({ stranger })
				end,
				function()
					child:setMeasure(measure)
				end,
			},
			[cycle] = {
				function()
					root:insertChild(root)
				end,
				function()
					leaf:insertChild(root)
				end,
				function()
					leaf:setChildren({ stranger, leaf })
				end,
				function()
					leaf:setChildren({ stranger, child })
				end,
			},
			["Expected the index to be a whole number from 1 to 4, got 0"] = {
				function()
					root:insertChild(stranger, 0)
				end,
			},
			["Expected the index to be a whole number from 1 to 4, got 5"] = {
				function()
					root:insertChild(stranger, 5)
				end,
			},
			["Expected the index to be a whole number from 1 to 3, got 4"] = {
				function()
					root:insertChild(child, 4)
				end,
			},
			["Expected the index to be a whole number from 1 to 4, got 1.5"] = {
				function()
					root:insertChild(stranger, 1.5)
				end,
			},
			["Expected the index to be a whole number from 1 to 4, got nan"] = {
				function()
					root:insertChild(stranger, math.nan)
				end,
			},
			["Expected the index to be a whole number from 1 to 4, got inf"] = {
				function()
					root:insertChild(stranger, math.huge)
				end,
			},
			["Expected the index to be a number, got string"] = {
				function()
					root:insertChild(stranger, untyped<<number>>("1"))
				end,
			},
			["Cannot remove a node that is not a child of this node"] = {
				function()
					root:removeChild(stranger)
				end,
				function()
					root:removeChild(leaf)
				end,
			},
			["Expected children to be an array of nodes, got nil"] = {
				function()
					root:setChildren(untyped<<{ Node }>>(nil))
				end,
			},
			["Expected children to be an array of nodes, got number"] = {
				function()
					Node.new({}, untyped<<{ Node }>>(1))
				end,
			},
			["Expected children to be an array without gaps or named keys"] = {
				function()
					root:setChildren(untyped<<{ Node }>>({ [1] = stranger, [3] = child }))
				end,
				function()
					root:setChildren(untyped<<{ Node }>>({ stranger, name = child }))
				end,
				function()
					root:setChildren(untyped<<{ Node }>>(stranger))
				end,
			},
			["Expected children[2] to be a node, got boolean"] = {
				function()
					root:setChildren(untyped<<{ Node }>>({ stranger, false }))
				end,
			},
			["children[1] and children[3] are the same node"] = {
				function()
					root:setChildren({ stranger, child, stranger })
				end,
				function()
					Node.new({}, { stranger, child, stranger })
				end,
			},
			["Expected the measure function to be a function or nil, got number"] = {
				function()
					stranger:setMeasure(untyped<<Flow.MeasureFunction>>(1))
				end,
			},
			['Expected width to be a non-negative finite number, a non-negative finite percentage such as "50%", "auto", "min-content", "max-content", "fit-content" or "stretch", got -1'] = {
				function()
					root:setStyle({ width = -1 })
				end,
				function()
					Node.new({ width = -1 }, { child })
				end,
			},
			['Unknown style property "colour"'] = {
				function()
					root:setStyle(untyped<<Flow.StyleInput>>({ colour = 1 }))
				end,
				function()
					Node.new(untyped<<Flow.StyleInput>>({ colour = 1 }))
				end,
			},
			["Expected a style to be a table, got nil"] = {
				function()
					root:setStyle(untyped<<Flow.StyleInput>>(nil))
				end,
			},
		}
		for message, callbacks in mistakes do
			for _, callback in callbacks do
				assert.eq(errorFrom(callback), blaming(callback, message))
				assert.that(hasChildren(root, { child, sibling, measured }), message)
				assert.that(hasChildren(child, { leaf }) and hasChildren(leaf, {}), message)
				assert.that(hasChildren(measured, {}) and stranger._parent == nil, message)
				for _, node in { root, child, leaf, sibling, measured, stranger } do
					assert.that(not node:isDirty(), message)
				end
			end
		end
	end)
end)

test.suite("Node dirtiness", function(suite)
	suite:case("reaches every ancestor through any sequence of changes", function(assert)
		const NODES, STEPS = 12, 5000
		math.randomseed(20)

		const nodes: { Node } = {}
		const numbers: { [Node]: number } = {}
		for index = 1, NODES do
			const node = Node.new()
			nodes[index] = node
			numbers[node] = index
		end

		const function pick(): Node
			return nodes[math.random(NODES)]
		end
		const function children(node: Node): string
			const list: { string } = {}
			for _, child in node._children do
				table.insert(list, tostring(numbers[child]))
			end
			return table.concat(list, " ")
		end
		const function describe(): ({ string }, string)
			const lists: { string } = {}
			const dirty: { string } = {}
			for index, node in nodes do
				lists[index] = children(node)
				dirty[index] = tostring(node._dirty)
			end
			return lists, `{table.concat(lists, ",")} {table.concat(dirty, ",")}`
		end

		const operations: { (node: Node) -> () } = {
			clean,
			clean,
			function(node)
				node:insertChild(pick())
			end,
			function(node)
				node:insertChild(pick(), math.random(0, 4))
			end,
			function(node)
				node:setChildren({ pick(), pick(), pick() })
			end,
			function(node)
				node:setChildren({ pick() })
			end,
			function(node)
				node:removeChild(node._children[1] or pick())
			end,
			function(node)
				node:setMeasure(if math.random(2) == 1 then measure else nil)
			end,
			function(node)
				node:setStyle({ width = math.random(2) })
			end,
			function(node)
				node:markDirty()
			end,
		}

		local changes, failures = 0, 0
		for step = 1, STEPS do
			const listsBefore, before = describe()
			const succeeded, message = pcall(operations[math.random(#operations)], pick())
			const listsAfter, after = describe()
			if not succeeded then
				failures += 1
				assert.that(string.find(tostring(message), "node.test.luau:", 1, true) ~= nil, tostring(message))
				assert.eq(after, before)
			end

			const parents: { [Node]: Node } = {}
			for index, node in nodes do
				if listsAfter[index] ~= listsBefore[index] then
					changes += 1
					assert.that(node._dirty, `step {step}: node {index} changed but is clean`)
				end
				for _, child in node._children do
					assert.that(parents[child] == nil, `step {step}: node {numbers[child]} is listed twice`)
					parents[child] = node
					assert.that(node._dirty or not child._dirty, `step {step}: clean node {index} has a dirty child`)
				end
				assert.that(node._measure == nil or #node._children == 0, `step {step}: node {index} has both`)
			end
			for index, node in nodes do
				assert.that(node._parent == parents[node], `step {step}: node {index} has the wrong parent`)
				local ancestor: Node? = node
				for _ = 1, NODES do
					ancestor = if ancestor then ancestor._parent else nil
				end
				assert.that(ancestor == nil, `step {step}: node {index} is in a cycle`)
			end
		end
		-- Guards against a sequence that exercises nothing.
		assert.that(changes > 500 and failures > 500, `{changes} changes, {failures} failures`)
	end)
end)
