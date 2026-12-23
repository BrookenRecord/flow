const Flow = require("../../src")
const harness = require("../conformance/harness")
const seededTrees = require("./seededTrees")
const test = require("@std/test")

test.suite("Seeded trees", function(suite)
	suite:case("are the same on every machine", function(assert)
		-- Written out, because two runs on one machine cannot show it. Expected to change with the generator.
		assert.eq(seededTrees.create("mixed", 1, 8), {
			name = "mixed/1/8",
			viewport = { width = 400, height = 100 },
			input = {
				style = {
					flexDirection = "row",
					flexWrap = "wrap-reverse",
					justifyContent = "unsafe center",
					marginTop = 5,
					minHeight = 40,
					width = 200,
				},
				children = {
					{ style = { aspectRatio = 0.5, flexGrow = 0.5, minHeight = "100%", order = 2 }, text = "H HHHH" },
				},
			},
		})
	end)

	suite:case("can be created again from their name", function(assert)
		for _, profile in seededTrees.NAMES do
			const tree = seededTrees.create(profile, 7, 123)
			assert.eq(seededTrees.fromName(tree.name), tree)
		end
		assert.eq(seededTrees.fromName("unknown/1/1"), nil)
		assert.eq(seededTrees.fromName("base/1"), nil)
		assert.eq(seededTrees.fromName("base/1.5/1"), nil)
		assert.eq(seededTrees.fromName("base/4294967296/1"), nil)
		assert.eq(seededTrees.fromName("base/1/4294967296"), nil)
	end)

	suite:case("differ by profile, seed and index", function(assert)
		const input = seededTrees.create("wrap", 1, 2).input
		assert.neq(seededTrees.create("column", 1, 2).input, input)
		assert.neq(seededTrees.create("wrap", 2, 1).input, input)
		assert.neq(seededTrees.create("wrap", 1, 3).input, input)
	end)

	suite:case("lay out in every profile", function(assert)
		for _, profile in seededTrees.NAMES do
			for index = 1, 50 do
				const tree = seededTrees.create(profile, 1, index)
				const root = harness.build(tree.input)
				Flow.computeLayout(root, { width = tree.viewport.width, height = tree.viewport.height })
				assert.eq(root:isDirty(), false)
			end
		end
	end)
end)
