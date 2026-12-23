const harness = require("../conformance/harness")
const seededTrees = require("../support/seededTrees")
const simplify = require("../../.lute/lib/simplify")
const source = require("../../.lute/lib/source")
const test = require("@std/test")

const VIEWPORT = { width = 400, height = 400 }

const function simplified(input: harness.Input): { harness.Input }
	const inputs: { harness.Input } = {}
	for _, tree in simplify({ name = "tree", viewport = VIEWPORT, input = input }) do
		table.insert(inputs, tree.input)
	end
	return inputs
end

--- The source of each tree, sorted, because styles have no order.
const function toSources(inputs: { harness.Input }): { string }
	const sources: { string } = {}
	for _, input in inputs do
		table.insert(sources, source.toSource(input))
	end
	table.sort(sources)
	return sources
end

test.suite("Simplifying trees", function(suite)
	suite:case("removes one style, or gives it a simpler value", function(assert)
		assert.eq(
			toSources(simplified({ style = { flexWrap = "wrap-reverse", flexGrow = 1 } })),
			toSources({
				{ style = { flexGrow = 1 } },
				{ style = { flexGrow = 1, flexWrap = "wrap" } },
				{ style = { flexWrap = "wrap-reverse" } },
			})
		)
		assert.eq(
			toSources(simplified({ style = { alignItems = "safe end" } })),
			toSources({
				{ style = {} },
				{ style = { alignItems = "end" } },
			})
		)
	end)

	suite:case("removes one child or word", function(assert)
		const a: harness.Input = { style = {}, text = "HH H" }
		const b: harness.Input = { style = {} }
		assert.eq(
			toSources(simplified({ style = {}, children = { a, b } })),
			toSources({
				{ style = {}, children = { a } },
				{ style = {}, children = { { style = {}, text = "H" }, b } },
				{ style = {}, children = { { style = {}, text = "H" }, b } },
				{ style = {}, children = { b, b } },
				{ style = {}, children = { b } },
			})
		)
	end)

	suite:case("makes an only child the root, which stays a containing block", function(assert)
		const child: harness.Input = {
			style = { width = 50, flexGrow = 1, position = "absolute", left = 5 },
			children = { { style = {} } },
		}
		const root: harness.Input = { style = { position = "relative" }, children = { child } }
		const expected = { style = { position = "relative", width = 50 }, children = { { style = {} } } }
		const sources = toSources(simplified(root))
		assert.neq(table.find(sources, source.toSource(expected)), nil)
		-- Without its position, the root would not contain absolute boxes.
		assert.eq(table.find(sources, source.toSource({ style = {}, children = { child } })), nil)
	end)

	suite:case("gives trees the same numbers, and leaves out 0", function(assert)
		assert.eq(
			toSources(simplified({ style = { width = "25%", height = 0, minWidth = 40 } })),
			toSources({
				{ style = { height = 0, minWidth = 40 } },
				{ style = { width = "50%", height = 0, minWidth = 40 } },
				{ style = { width = "25%", minWidth = 40 } },
				{ style = { width = "25%", height = 0 } },
				{ style = { width = "25%", height = 0, minWidth = 10 } },
			})
		)
		assert.eq(
			toSources(simplified({ style = { aspectRatio = 0.5, flexGrow = 3 } })),
			toSources({
				{ style = { flexGrow = 3 } },
				{ style = { aspectRatio = 2, flexGrow = 3 } },
				{ style = { aspectRatio = 0.5 } },
				{ style = { aspectRatio = 0.5, flexGrow = 1 } },
			})
		)
	end)

	suite:case("ends", function(assert)
		for _, profile in seededTrees.NAMES do
			-- Always takes the last way to simplify, which is that of the deepest node.
			local tree = seededTrees.create(profile, 1, 3)
			local steps = 0
			local simpler = simplify(tree)
			while #simpler > 0 do
				tree = simpler[#simpler]
				simpler = simplify(tree)
				steps += 1
				assert.eq(steps < 1000, true)
			end
		end
	end)
end)
