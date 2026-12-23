const agreement = require("../../.lute/lib/agreement")
const test = require("@std/test")

const A = { 0, 0, 100, 50 }
const B = { 0, 0, 100, 60 }
const C = { 0, 0, 100, 70 }
const D = { 0, 10, 100, 50 }

test.suite("Agreement of layouts", function(suite)
	suite:case("says who agrees", function(assert)
		const function check(layouts: { read [agreement.Party]: agreement.Boxes }, kind: string, description: string)
			const groups = agreement.group(layouts)
			assert.eq(agreement.describe(groups), description)
			assert.eq(agreement.classify(groups), kind)
		end
		check({ flow = A, chrome = A, webkit = A, gecko = A }, "allAgree", "Flow = Chrome = WebKit = Gecko")
		check({ flow = A, chrome = B, webkit = B, gecko = B }, "allAgainstFlow", "Flow | Chrome = WebKit = Gecko")
		check({ flow = A, chrome = B, webkit = A, gecko = B }, "twoAgainstFlow", "Flow = WebKit | Chrome = Gecko")
		check({ flow = A, chrome = B, webkit = C, gecko = C }, "twoAgainstFlow", "Flow | Chrome | WebKit = Gecko")
		check({ flow = A, chrome = A, webkit = B, gecko = A }, "someWithFlow", "Flow = Chrome = Gecko | WebKit")
		check({ flow = A, chrome = B, webkit = C, gecko = A }, "someWithFlow", "Flow = Gecko | Chrome | WebKit")
		check({ flow = A, chrome = B, webkit = C, gecko = D }, "allDiffer", "Flow | Chrome | WebKit | Gecko")
	end)

	suite:case("leaves out browsers without a layout", function(assert)
		const function kindOf(layouts: { read [agreement.Party]: agreement.Boxes }): string
			return agreement.classify(agreement.group(layouts))
		end
		assert.eq(kindOf({ flow = A, webkit = B, gecko = B }), "allAgainstFlow")
		assert.eq(kindOf({ flow = A, webkit = A, gecko = B }), "someWithFlow")
		-- One browser is not enough to say that Flow is wrong.
		assert.eq(kindOf({ flow = A, chrome = B }), "allDiffer")
		assert.eq(kindOf({ flow = A }), "allAgree")
	end)

	suite:case("tells when Flow has no layout", function(assert)
		const groups = agreement.group({ chrome = A, webkit = A, gecko = B })
		assert.eq(agreement.describe(groups), "Chrome = WebKit | Gecko")
		assert.eq(agreement.classify(groups), "flowFailed")
		assert.eq(agreement.classify(agreement.group({ chrome = A, webkit = A })), "flowFailed")
		assert.eq(agreement.classify({}), "flowFailed")
	end)

	suite:case("allows for the units of browsers", function(assert)
		const function isSame(boxes: agreement.Boxes): boolean
			return #agreement.group({ flow = A, chrome = boxes }) == 1
		end
		assert.eq(isSame({ 0, 0, 100.3, 49.7 }), true)
		assert.eq(isSame({ 0, 0, 100.4, 50 }), false)
		assert.eq(isSame({ 0, 0, math.nan, 50 }), false)
		assert.eq(isSame({ 0, 0, 100, 50, 0, 0, 0, 0 }), false)
	end)

	suite:case("groups only layouts that all agree with each other", function(assert)
		const groups = agreement.group({ flow = { 0 }, chrome = { 0.3 }, webkit = { 0.6 }, gecko = { 0.6 } })
		assert.eq(groups, { { "flow", "chrome" }, { "webkit", "gecko" } })
	end)
end)
