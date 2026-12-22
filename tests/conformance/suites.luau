--- Every conformance case by the name of its suite: Taffy's, and those of Flow's own trees.

const groupedCases = require("./cases")
const harness = require("./harness")
const recorded = require("./recorded")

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

return suites
