--- Compares Flow with the results that Taffy recorded from Chrome, and with those of Flow's own trees that
--- `lute run recordChrome` recorded. Prints how many cases passed and were skipped.

const groupedCases = require("./cases")
const harness = require("./harness")
const recorded = require("./recorded")
const skips = require("./skips")
const test = require("@std/test")

const suites: { [string]: { harness.Case } } = {}
for name, groups in groupedCases do
	const cases: { harness.Case } = {}
	for _, group in groups do
		table.move(group, 1, #group, #cases + 1, cases)
	end
	suites[name] = cases
end
for name, cases in recorded do
	assert(suites[name] == nil, `Flow's suite {name} has the name of one of Taffy's`)
	suites[name] = cases
end

for name, cases in suites do
	test.suite(`Conformance {name}`, function(suite)
		local passed, skipped, scrollSkipped, failed = 0, 0, 0, 0
		for _, check in harness.createChecks(cases, skips.cases[name] or {}, skips.scrollSizes[name]) do
			suite:case(check.name, function(assert)
				const problem = check.run()
				if problem then
					failed += 1
				elseif check.isSkipped then
					skipped += 1
				elseif check.isScrollSkipped then
					scrollSkipped += 1
				else
					passed += 1
				end
				assert.that(problem == nil, problem)
			end)
		end
		suite:afterAll(function()
			print(
				`Conformance {name}: {passed} passed, {skipped} skipped, {scrollSkipped} passed with scroll sizes skipped, `
					.. `{failed} failed`
			)
		end)
	end)
end

test.case("every skip names cases that nothing else skips", function(assert)
	assert.eq(harness.findUselessSkips(suites, skips.cases), {})
	assert.eq(harness.findUselessSkips(suites, skips.scrollSizes, skips.cases), {})
end)
