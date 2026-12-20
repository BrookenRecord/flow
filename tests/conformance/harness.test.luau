const Dispatch = require("../../src/compute/dispatch")
const harness = require("./harness")
const stack = require("../support/stack")
const test = require("@std/test")

-- Gives nodes with children a layout, so that comparing them can be tested.
Dispatch.algorithms.flex = stack

const function createCase(input: harness.Input, expected: harness.Expected, rounding: boolean?): harness.Case
	return {
		name = "example",
		rounding = rounding ~= false,
		viewport = { width = 100, height = 200 },
		input = input,
		expected = expected,
	}
end

--- Returns what the check of a single case reports.
const function check(case: harness.Case, skips: { [string]: string }?): string?
	const checks = harness.createChecks({ case }, skips or {})
	return checks[1].run()
end

const BOX: harness.Input = { style = { width = 30, height = 20, marginLeft = 5, marginTop = 6 } }
const PARENT: harness.Input = {
	style = { paddingLeft = 1 },
	children = {
		{ style = { width = 10, height = 10 } },
		{ style = { width = 10, height = 10 }, children = { { style = { width = 4, height = 4 } } } },
	},
}
const FIRST: harness.Expected = { x = 1, y = 0, width = 10, height = 10 }
const GRANDCHILD: harness.Expected = { x = 0, y = 0, width = 4, height = 4 }

test.suite("Conformance harness", function(suite)
	suite:case("accepts a matching box and names every value that differs", function(assert)
		assert.eq(check(createCase(BOX, { x = 5, y = 6, width = 30, height = 20 })), nil)
		assert.eq(
			check(createCase(BOX, { x = 1, y = 2, width = 3, height = 4 })),
			"root: expected x 1, got 5\nroot: expected y 2, got 6\n"
				.. "root: expected width 3, got 30\nroot: expected height 4, got 20"
		)
	end)

	suite:case("compares descendants, and names the one that differs", function(assert)
		const function parent(width: number): harness.Case
			const second: harness.Expected = {
				x = 1,
				y = 10,
				width = 10,
				height = 10,
				children = { { x = 0, y = 0, width = width, height = 4 } },
			}
			return createCase(PARENT, { x = 0, y = 0, width = 11, height = 20, children = { FIRST, second } })
		end
		assert.eq(check(parent(4)), nil)
		assert.eq(check(parent(5)), "root.children[2].children[1]: expected width 5, got 4")
	end)

	suite:case("rejects missing and extra children", function(assert)
		const second: harness.Expected = { x = 1, y = 10, width = 10, height = 10, children = { GRANDCHILD } }
		const function parent(children: { harness.Expected }?): harness.Case
			return createCase(PARENT, { x = 0, y = 0, width = 11, height = 20, children = children })
		end
		assert.eq(check(parent({ FIRST, second })), nil)
		assert.eq(check(parent(nil)), "root: expected 0 children, got 2")
		assert.eq(check(parent({ FIRST })), "root: expected 1 children, got 2")
		assert.eq(check(parent({ FIRST, second, FIRST })), "root: expected 3 children, got 2")
	end)

	suite:case("allows a difference below 0.1 pixels", function(assert)
		const input: harness.Input = { style = { width = 10.5, height = 10.5 } }
		assert.eq(check(createCase(input, { x = 0.09, y = -0.09, width = 10.59, height = 10.41 }, false)), nil)
		assert.eq(
			check(createCase(input, { x = 0, y = 0, width = 10.625, height = 10.375 }, false)),
			"root: expected width 10.625, got 10.5\nroot: expected height 10.375, got 10.5"
		)
	end)

	suite:case("counts NaN as a difference", function(assert)
		const expected: harness.Expected = { x = math.nan, y = 6, width = 30, height = 20 }
		assert.strContains(check(createCase(BOX, expected)) or "", "root: expected x ")
	end)

	suite:case("uses the case's rounding and viewport", function(assert)
		const input: harness.Input = { style = { width = "50.4%", height = "10.2%" } }
		assert.eq(check(createCase(input, { x = 0, y = 0, width = 50, height = 20 })), nil)
		assert.eq(check(createCase(input, { x = 0, y = 0, width = 50.4, height = 20.4 }, false)), nil)
	end)

	suite:case("compares how far a box scrolls, in both directions", function(assert)
		for _, direction in { "ltr", "rtl" } do
			-- One 40 pixel word and one 10 pixel word need two lines. The border and scrollbar leave 25 by 10 pixels for them.
			const input: harness.Input = {
				style = {
					direction = direction,
					width = 33,
					height = 17,
					borderLeft = 1,
					borderRight = 2,
					borderTop = 3,
					borderBottom = 4,
					overflowY = "scroll",
					scrollbarWidth = 5,
				},
				text = "HHHH H",
			}
			const x = if direction == "rtl" then 67 else 0
			const function scroll(width: number, height: number): harness.Expected
				return { x = x, y = 0, width = 33, height = 17, scrollWidth = width, scrollHeight = height }
			end
			assert.eq(check(createCase(input, scroll(15, 10))), nil)
			assert.eq(
				check(createCase(input, scroll(0, 0))),
				"root: expected scrollWidth 0, got 15\nroot: expected scrollHeight 0, got 10"
			)
		end
	end)

	suite:case("fails when Flow raises an error", function(assert)
		const case = createCase({ style = { nonsense = 1 } }, { x = 0, y = 0, width = 0, height = 0 })
		assert.strContains(check(case) or "", 'Unknown style property "nonsense"')
	end)

	suite:case("expects skipped cases to fail", function(assert)
		const right = createCase(BOX, { x = 5, y = 6, width = 30, height = 20 })
		const wrong = createCase(BOX, { x = 0, y = 6, width = 30, height = 20 })
		const unsupported = createCase({ style = { nonsense = 1 } }, { x = 0, y = 0, width = 0, height = 0 })
		const skips = { example = "reason" }
		assert.eq(check(right, skips), "This case passes: remove it from the skip list")
		assert.eq(check(wrong, skips), nil)
		assert.eq(check(unsupported, skips), nil)
		assert.eq(harness.createChecks({ right }, skips)[1].isSkipped, true)
		assert.eq(harness.createChecks({ right }, {})[1].isSkipped, false)
	end)

	suite:case("finds skips that name no case", function(assert)
		const suites = { leaf = { createCase(BOX, { x = 0, y = 0, width = 0, height = 0 }) } }
		assert.eq(harness.findUnknownSkips(suites, { leaf = { example = "reason" } }), {})
		assert.eq(
			harness.findUnknownSkips(suites, { leaf = { other = "reason" }, flex = { example = "reason" } }),
			{ "flex.example", "leaf.other" }
		)
	end)
end)
