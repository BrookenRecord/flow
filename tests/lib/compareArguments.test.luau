const compareArguments = require("../../.lute/lib/compareArguments")
const seededTrees = require("../support/seededTrees")
const test = require("@std/test")

test.suite("Arguments of compareBrowsers", function(suite)
	suite:case("have defaults", function(assert)
		const read = compareArguments({})
		assert.eq(read, { seed = 1, port = 8798, engines = { "chrome", "webkit", "gecko" } })
	end)

	suite:case("name a seed or a tree, a port and engines", function(assert)
		assert.eq(compareArguments({ "7", "80", "gecko,chrome" }), {
			seed = 7,
			port = 80,
			engines = { "gecko", "chrome" },
		})
		const read = compareArguments({ "base/2/3", "80", "webkit" })
		assert.eq(read and read.tree, seededTrees.create("base", 2, 3))
		assert.eq(read and read.engines, { "webkit" })
	end)

	suite:case("are rejected with a reason", function(assert)
		const function check(args: { string }, expected: string)
			const read, problem = compareArguments(args)
			assert.eq(read, nil)
			assert.neq(string.find(problem or "", expected, 1, true), nil)
		end
		for _, seed in { "", "-1", "1.5", "4294967296", "1e3", "unknown/1/1", "base/1/4294967296" } do
			check({ seed }, "Neither a seed")
		end
		for _, port in { "", "0", "65536", "80.5", "http" } do
			check({ "1", port }, "Not a port")
		end
		for _, engines in { "", ",", "chrome,", "safari", "Chrome" } do
			check({ "1", "80", engines }, "Not an engine")
			check({ "base/1/1", "80", engines }, "Not an engine")
		end
		check({ "1", "80", "chrome,chrome" }, "chrome twice")
		check({ "1", "80", "chrome" }, "at least two engines")
		check({ "1", "80", "chrome,gecko", "more" }, "Usage")
	end)
end)
