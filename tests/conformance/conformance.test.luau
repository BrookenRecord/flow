--- Compares Flow with the results that Taffy recorded from Chrome, and with those of Flow's own trees that
--- `lute run recordChrome` recorded. Prints how many cases passed and were skipped.

const harness = require("./harness")
const skips = require("./skips")
const suites = require("./suites")
const test = require("@std/test")

for name, cases in suites do
	test.suite(`Conformance {name}`, function(suite)
		local passed, skipped, scrollSkipped, failed = 0, 0, 0, 0
		for _, check in harness.createChecks(cases, skips.cases[name] or {}, skips.scrollSizes[name], skips.unsupported) do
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
