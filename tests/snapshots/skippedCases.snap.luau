--- How each skipped conformance case that lays out differs from Chrome, and each case whose scroll sizes alone do. The
--- conformance tests only check that these still differ, so this shows when one starts to differ in another way.

const harness = require("../conformance/harness")
const skips = require("../conformance/skips")
const suites = require("../conformance/suites")

const names: { string } = {}
for name in suites do
	table.insert(names, name)
end
table.sort(names)

--- Leaves out the decimals that only show the precision of the arithmetic.
const function shorten(problems: string): string
	return (
		string.gsub(problems, "%d+%.%d+", function(number)
			return tostring(math.round((tonumber(number) or math.nan) * 1000) / 1000)
		end)
	)
end

for _, name in names do
	const checks =
		harness.createChecks(suites[name], skips.cases[name] or {}, skips.scrollSizes[name], skips.unsupported)
	table.sort(checks, function(a: harness.Check, b: harness.Check)
		return a.name < b.name
	end)
	for _, check in checks do
		if (check.isSkipped and not check.isUnsupported) or check.isScrollSkipped then
			const problems = check.findDifferences() or "no difference"
			print(`{name}.{check.name}\n\t{string.gsub(shorten(problems), "\n", "\n\t")}`)
		end
	end
end
