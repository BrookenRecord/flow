--- Trees for Flow's own conformance suite of `random`, which `lute run recordChrome` lays out in Chrome: the first ones of
--- every profile of `tests/support/seededTrees.luau`. Nobody chose them, so they also have what no one thought of. Never
--- leave one out or change it because of its result.
---
--- A name is that of the seeded tree, which `lute run compareBrowsers` takes, and a checksum of the tree. After a change to
--- the generator the trees have other names, and the harness reports that no layout is recorded for them, rather than
--- comparing them with the layouts of the old ones.

const harness = require("../harness")
const seededTrees = require("../../support/seededTrees")
const source = require("../../../.lute/lib/source")

const SEED = 1
const COUNT = 500

const function checksum(text: string): string
	local sum = 0
	for position = 1, #text do
		-- Small enough for the product to be exact.
		sum = bit32.bxor(sum, string.byte(text, position)) * 65599 % 0x100000000
	end
	return string.format("%08x", sum)
end

const trees: { harness.Tree } = {}
for position, profile in seededTrees.NAMES do
	-- The first profiles have one tree more where the count does not divide evenly.
	for index = 1, (COUNT - position) // #seededTrees.NAMES + 1 do
		const tree = seededTrees.create(profile, SEED, index)
		const sum = checksum(source.toSource({ viewport = tree.viewport, input = tree.input }))
		table.insert(trees, {
			name = `{tree.name} {sum}`,
			viewport = tree.viewport,
			input = tree.input,
			isRootInFlow = true,
		})
	end
end

return trees
