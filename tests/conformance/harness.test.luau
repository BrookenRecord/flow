const harness = require("./harness")
const test = require("@std/test")
const text = require("../support/text")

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
	style = { paddingLeft = 1, flexDirection = "column" },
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

	suite:case("fails a case with grid track sizes, because nothing compares them", function(assert)
		const tracks: { { rows: string?, columns: string? } } =
			{ { rows = "20px", columns = "30px" }, { rows = "20px" }, { columns = "30px" } }
		for _, track in tracks do
			const expected: harness.Expected = {
				x = 5,
				y = 6,
				width = 30,
				height = 20,
				resolvedRows = track.rows,
				resolvedColumns = track.columns,
			}
			assert.eq(
				check(createCase(BOX, expected)),
				"root: expected grid track sizes, which the harness does not compare"
			)
		end
	end)

	suite:case("turns text on its side for the vertical writing mode", function(assert)
		const function vertical(style: { [string]: unknown }, width: number, height: number): string?
			style.writingMode = "vertical-lr"
			const input: harness.Input = { style = style, text = "HH HHH H" }
			return check(createCase(input, { x = 0, y = 0, width = width, height = height }))
		end
		assert.eq(vertical({}, 10, 60), nil)
		-- A maximum below the length of all words breaks the lines, which makes the text wider.
		assert.eq(vertical({ maxHeight = 50 }, 20, 50), nil)
		assert.eq(vertical({ height = 30 }, 30, 30), nil)
		-- The width does not break any.
		assert.eq(vertical({ width = 30 }, 30, 60), nil)
		-- No line is shorter than the longest word, in however little space.
		const measure = text("HH HHH H", nil, "vertical-lr")
		for _, height in { "min-content", 10 } :: { number | "min-content" } do
			const measuredWidth, measuredHeight = measure(nil, nil, "max-content", height)
			assert.eq(measuredWidth, 30)
			assert.eq(measuredHeight, 30)
		end
	end)

	suite:case("rejects other writing modes, and any on a box without text", function(assert)
		const expected: harness.Expected = { x = 0, y = 0, width = 10, height = 10 }
		assert.eq(
			check(createCase({ style = { writingMode = "vertical-rl" }, text = "H" }, expected)),
			"Error: The harness does not support writing mode vertical-rl"
		)
		assert.eq(
			check(createCase({ style = { writingMode = "vertical-lr", width = 10, height = 10 } }, expected)),
			"Error: The harness supports writing modes only for text"
		)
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
		-- An error does not count as the expected failure.
		assert.strContains(check(unsupported, skips) or "", 'Unknown style property "nonsense"')
		assert.eq(harness.createChecks({ right }, skips)[1].isSkipped, true)
		assert.eq(harness.createChecks({ right }, {})[1].isSkipped, false)
	end)

	suite:case("expects cases with an unsupported feature to raise the error for it", function(assert)
		const skips: { [string]: string } = { example = "reason" }
		const function checkUnsupported(input: harness.Input, x: number): string?
			const case = createCase(input, { x = x, y = 6, width = 30, height = 20 })
			return harness.createChecks({ case }, skips, nil, { reason = true })[1].run()
		end
		for _, style in
			{ { display = "block" }, { display = "grid" }, { gridRowStart = 1 } } :: { { [string]: unknown } }
		do
			assert.eq(checkUnsupported({ style = style }, 5), nil)
			assert.eq(checkUnsupported({ style = {}, children = { { style = style } } }, 5), nil)
		end
		-- Neither another error nor a layout is what the skip says.
		const others: { { style: { [string]: unknown }, problem: string } } = {
			{ style = { display = "inline" }, problem = 'got "inline"' },
			{ style = { nonsense = 1 }, problem = 'Unknown style property "nonsense"' },
			{ style = { width = "block" }, problem = "Expected width to be " },
		}
		for _, other in others do
			assert.strContains(checkUnsupported({ style = other.style }, 5) or "", other.problem)
		end
		assert.eq(
			checkUnsupported({ style = { writingMode = "vertical-lr" } }, 5),
			"Error: The harness supports writing modes only for text"
		)
		assert.eq(
			checkUnsupported(BOX, 0),
			"This case lays out, but its skip says that Flow does not support it:\nroot: expected x 0, got 5"
		)
		assert.eq(checkUnsupported(BOX, 5), "This case passes: remove it from the skip list")

		const case = createCase(BOX, { x = 0, y = 6, width = 30, height = 20 })
		const function isUnsupported(skipped: { [string]: string }): boolean
			return harness.createChecks({ case }, skipped, nil, { reason = true })[1].isUnsupported
		end
		assert.eq(
			{ isUnsupported(skips), isUnsupported({ example = "other" }), isUnsupported({}) },
			{ true, false, false }
		)
	end)

	suite:case("tells how a case differs, whether it is skipped or not", function(assert)
		const right = createCase(BOX, { x = 5, y = 6, width = 30, height = 20 })
		const wrong = createCase(BOX, { x = 0, y = 6, width = 30, height = 20 })
		for _, skips in { {}, { example = "reason" } } :: { { [string]: string } } do
			assert.eq(harness.createChecks({ right }, skips)[1].findDifferences(), nil)
			assert.eq(harness.createChecks({ wrong }, skips)[1].findDifferences(), "root: expected x 0, got 5")
			assert.eq(harness.createChecks({ wrong }, {}, skips)[1].findDifferences(), "root: expected x 0, got 5")
		end
	end)

	suite:case("compares margins, padding and borders where they are recorded", function(assert)
		const EDGES: { [string]: number } = {
			marginLeft = 1,
			marginTop = 2,
			marginRight = 3,
			marginBottom = 4,
			paddingLeft = 5,
			paddingTop = 6,
			paddingRight = 7,
			paddingBottom = 8,
			borderLeft = 9,
			borderTop = 10,
			borderRight = 11,
			borderBottom = 12,
		}
		const function checkEdges(edges: { [string]: number }, leavesOutZeros: boolean): string?
			const expected: { [string]: unknown } = { x = 1, y = 2, width = 32, height = 36 }
			for name, value in edges do
				expected[name] = value
			end
			return check({
				name = "example",
				rounding = false,
				viewport = { width = "max-content" :: "max-content", height = "max-content" :: "max-content" },
				input = { style = EDGES },
				expected = (expected :: unknown) :: harness.Expected,
				leavesOutZeros = leavesOutZeros,
			})
		end
		for _, leavesOutZeros in { false, true } do
			assert.eq(checkEdges(EDGES, leavesOutZeros), nil)
			for name, value in EDGES do
				const edges = table.clone(EDGES)
				edges[name] = value + 1
				assert.eq(checkEdges(edges, leavesOutZeros), `root: expected {name} {value + 1}, got {value}`)
				-- One that is left out is 0 or not recorded, depending on the case.
				edges[name] = nil
				assert.eq(
					checkEdges(edges, leavesOutZeros),
					if leavesOutZeros then `root: expected {name} 0, got {value}` else nil
				)
			end
		end
	end)

	suite:case(
		"compares everything but the scroll sizes of a scroll skip, and expects those to differ",
		function(assert)
			-- A box of 30 by 20 whose child sticks out by 50 pixels on the right.
			const input: harness.Input = {
				style = { width = 30, height = 20 },
				children = { { style = { width = 80, height = 10, flexShrink = 0 } } },
			}
			const function expect(x: number, scrollWidth: number): harness.Case
				return createCase(input, {
					x = 0,
					y = 0,
					width = 30,
					height = 20,
					scrollWidth = scrollWidth,
					scrollHeight = 0,
					children = { { x = x, y = 0, width = 80, height = 10 } },
				})
			end
			const scrollSkips = { example = "reason" }
			const function checkScroll(case: harness.Case): string?
				return harness.createChecks({ case }, {}, scrollSkips)[1].run()
			end
			assert.eq(checkScroll(expect(0, 0)), nil)
			assert.eq(checkScroll(expect(0, 50)), "Its scroll sizes match Chrome's: remove it from the scroll skips")
			assert.eq(checkScroll(expect(1, 0)), "root.children[1]: expected x 1, got 0")
			const checks = harness.createChecks({ expect(0, 0) }, {}, scrollSkips)
			assert.eq({ checks[1].isSkipped, checks[1].isScrollSkipped }, { false, true })
			-- A case that is skipped entirely is not also scroll skipped.
			const both = harness.createChecks({ expect(1, 0) }, scrollSkips, scrollSkips)
			assert.eq({ both[1].isSkipped, both[1].isScrollSkipped }, { true, false })

			-- Where scroll sizes are recorded only for some nodes, a missing one is not compared, so it cannot differ.
			const partial = expect(0, 0)
			const unrecorded = createCase(input, {
				x = 0,
				y = 0,
				width = 30,
				height = 20,
				scrollHeight = 0,
				children = partial.expected.children,
			})
			assert.eq(checkScroll(unrecorded), "Its scroll sizes match Chrome's: remove it from the scroll skips")

			-- Where every scroll size is recorded, only zeros are left out, so a missing one is 0.
			const function recorded(x: number, scrollWidth: number?): harness.Case
				return {
					name = "example",
					rounding = true,
					viewport = { width = 100, height = 200 },
					input = input,
					expected = {
						x = 0,
						y = 0,
						width = 30,
						height = 20,
						scrollWidth = scrollWidth,
						children = { { x = x, y = 0, width = 80, height = 10 } },
					},
					leavesOutZeros = true,
				}
			end
			assert.eq(checkScroll(recorded(0, nil)), nil)
			assert.eq(checkScroll(recorded(0, 50)), "Its scroll sizes match Chrome's: remove it from the scroll skips")
			assert.eq(checkScroll(recorded(1, nil)), "root.children[1]: expected x 1, got 0")
		end
	)

	suite:case("skips every case of a group, and fails those that pass", function(assert)
		const function variant(name: string, x: number): harness.Case
			return {
				name = name,
				rounding = true,
				viewport = { width = 100, height = 200 },
				input = BOX,
				expected = { x = x, y = 6, width = 30, height = 20 },
			}
		end
		const checks = harness.createChecks({
			variant("example__border_box_ltr", 0),
			variant("example__content_box_rtl", 5),
			variant("example_other__border_box_ltr", 0),
		}, { example = "reason" })
		assert.eq(checks[1].isSkipped, true)
		assert.eq(checks[1].run(), nil)
		assert.eq(checks[2].isSkipped, true)
		assert.eq(checks[2].run(), "This case passes: skip only the cases of example that fail")
		assert.eq(checks[3].isSkipped, false)
		assert.eq(checks[3].run(), "root: expected x 0, got 5")
	end)

	suite:case("finds skips that name neither a case nor a group, or repeat their group", function(assert)
		const case = createCase(BOX, { x = 0, y = 0, width = 0, height = 0 })
		const variant: harness.Case = {
			name = "box__border_box_ltr",
			rounding = case.rounding,
			viewport = case.viewport,
			input = case.input,
			expected = case.expected,
		}
		const suites = { leaf = { case, variant } }
		const function find(leaf: { [string]: string }): { string }
			return harness.findUselessSkips(suites, { leaf = leaf })
		end
		assert.eq(find({ example = "reason", box = "reason" }), {})
		assert.eq(find({ box__border_box_ltr = "reason" }), {})
		assert.eq(
			harness.findUselessSkips(suites, { leaf = { other = "reason" }, flex = { example = "reason" } }),
			{ "flex.example", "leaf.other" }
		)
		assert.eq(find({ box__border_box_rtl = "reason" }), { "leaf.box__border_box_rtl" })
		assert.eq(find({ box = "reason", box__border_box_ltr = "other reason" }), { "leaf.box__border_box_ltr" })
		-- Scroll skips of cases that are skipped already, by name or by group.
		assert.eq(
			harness.findUselessSkips(
				suites,
				{ leaf = { example = "r", box__border_box_ltr = "r" } },
				{ leaf = { box = "r" } }
			),
			{ "leaf.box__border_box_ltr" }
		)
		assert.eq(
			harness.findUselessSkips(suites, { leaf = { example = "r" } }, { leaf = { example = "r" } }),
			{ "leaf.example" }
		)
	end)
end)
