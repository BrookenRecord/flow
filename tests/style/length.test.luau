const Flow = require("../../src")
const test = require("@std/test")

const Length = Flow.Length

test.suite("Length.parse", function(suite)
	suite:case("reads numbers as pixels", function(assert)
		assert.eq(Length.resolve(Length.parse(12)), 12)
		assert.eq(Length.resolve(Length.parse(-3.5)), -3.5)
		assert.eq(Length.resolve(Length.parse(0)), 0)
	end)

	suite:case("reads percentages", function(assert)
		assert.eq(Length.resolve(Length.parse("50%"), 300), 150)
		assert.eq(Length.resolve(Length.parse("-25%"), 80), -20)
		assert.eq(Length.resolve(Length.parse("12.5%"), 80), 10)
		assert.eq(Length.resolve(Length.parse(".5%"), 200), 1)
	end)

	suite:case("resolves whole percentages exactly", function(assert)
		assert.eq(Length.resolve(Length.parse("10%"), 200), 20)
		assert.eq(Length.resolve(Length.parse("33%"), 100), 33)
	end)

	suite:case("reads auto", function(assert)
		assert.that(Length.isAuto(Length.parse("auto")))
		assert.that(not Length.isAuto(Length.parse(0)))
		assert.that(not Length.isAuto(Length.parse("0%")))
	end)

	suite:case("gives equal lengths for equal input", function(assert)
		assert.that(Length.parse("50%") == Length.parse("50%"))
		assert.that(Length.parse("50%") ~= Length.parse(50))
		assert.that(Length.parse("auto") ~= Length.parse(0))
		assert.that(Length.parse("0%") ~= Length.parse(0))
	end)

	suite:case("rejects strings that are not lengths", function(assert)
		for _, input in { "", "12", "12px", "%", "50 %", " 50%", "5.%", "1e2%", "0x10%", "Auto", "50%%" } do
			assert.throwsWith(`got "{input}"`, Length.parse, input)
		end
	end)

	suite:case("rejects numbers that are not finite, including after conversion to 32 bits", function(assert)
		for _, input in { math.huge, -math.huge, math.nan, 1e300 } do
			assert.throwsWith("is not a finite number", Length.parse, input)
		end
	end)

	suite:case("rejects other types from untyped callers", function(assert)
		const parse = Length.parse :: (unknown) -> unknown
		for _, input in { true, {}, vector.one } :: { unknown } do
			assert.throwsWith(`got {type(input)}`, parse, input)
		end
		assert.throwsWith("got nil", parse, nil)
	end)
end)

test.suite("Length.resolve", function(suite)
	suite:case("has no size for auto", function(assert)
		assert.eq(Length.resolve(Length.AUTO, 100), nil)
	end)

	suite:case("has no size for a percentage of an unknown or unbounded basis", function(assert)
		for _, input in { "50%", "0%" } do
			const length = Length.parse(input)
			assert.eq(Length.resolve(length, nil), nil)
			assert.eq(Length.resolve(length, math.huge), nil)
			assert.eq(Length.resolve(length, -math.huge), nil)
		end
	end)

	suite:case("keeps fixed sizes whatever the basis", function(assert)
		for _, basis in { 0, 100, math.huge, -math.huge } do
			assert.eq(Length.resolve(Length.parse(8), basis), 8)
		end
	end)
end)
