const Flow = require("../src")
const test = require("@std/test")

const function sortedKeys(map: { read [string]: unknown }): { string }
	const keys: { string } = {}
	for key in map do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

test.suite("Flow", function(suite)
	suite:case("exposes only its public API", function(assert)
		-- The checker iterates over maps only, not over tables with named fields.
		assert.eq(sortedKeys(Flow :: { read [string]: unknown }), { "Node", "computeLayout" })
		assert.eq(sortedKeys(Flow.Node :: { read [string]: unknown }), {
			"__index",
			"insertChild",
			"isDirty",
			"markDirty",
			"new",
			"removeChild",
			"setChildren",
			"setMeasure",
			"setStyle",
		})
	end)
end)
