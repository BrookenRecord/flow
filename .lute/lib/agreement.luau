--- Compares Flow's layout of a tree with those of the browsers.

export type Engine = "chrome" | "webkit" | "gecko"
export type Party = "flow" | Engine

--- The x, y, width and height of each node of a tree, a parent before its children. Positions are from the parent.
export type Boxes = { read number }

--- Who agrees about a tree, from the kind to look at first to the one that needs no look.
--- "flowFailed" is for trees that Flow raised an error on.
export type Kind = "flowFailed" | "allAgainstFlow" | "twoAgainstFlow" | "someWithFlow" | "allDiffer" | "allAgree"

const ENGINES: { Engine } = { "chrome", "webkit", "gecko" }
table.freeze(ENGINES)
const PARTIES: { Party } = { "flow", "chrome", "webkit", "gecko" }
table.freeze(PARTIES)
const NAMES: { [Party]: string } = { flow = "Flow", chrome = "Chrome", webkit = "WebKit", gecko = "Gecko" }
table.freeze(NAMES)

--- Browsers keep lengths in whole units: Chrome and WebKit in 1/64 of a pixel, Gecko in 1/60. Flow does not round. The
--- errors add up over the items of a line and the levels of a tree, to much less than this. The generated sizes are such
--- that different rules rarely give results this close.
const TOLERANCE = 0.35

const function areSame(a: Boxes, b: Boxes): boolean
	if #a ~= #b then
		return false
	end
	for index, value in a do
		-- Written so that NaN is a difference.
		if not (math.abs(value - b[index]) < TOLERANCE) then
			return false
		end
	end
	return true
end

--- Splits those that laid out a tree into groups that agree. Flow is in the first, unless it failed. It is then missing
--- from `layouts`, and so from the groups, as are browsers that do not support the tree.
const function group(layouts: { read [Party]: Boxes }): { { Party } }
	const groups: { { Party } } = {}
	for _, party in PARTIES do
		const boxes = layouts[party]
		if not boxes then
			continue
		end
		local home: { Party }? = nil
		for _, members in groups do
			local agrees = true
			-- With everyone in the group: two that are close to a third may be too far from each other.
			for _, member in members do
				agrees = agrees and areSame(layouts[member], boxes)
			end
			if agrees then
				home = members
				break
			end
		end
		if home then
			table.insert(home, party)
		else
			table.insert(groups, { party })
		end
	end
	return groups
end

--- Says what kind of agreement the result of `group` is. One browser alone is never all browsers: it may be the one that
--- is wrong.
const function classify(groups: { read { read Party } }): Kind
	if not groups[1] or groups[1][1] ~= "flow" then
		return "flowFailed"
	elseif #groups == 1 then
		return "allAgree"
	end
	for index = 2, #groups do
		if #groups[index] >= 2 then
			return if #groups == 2 and #groups[1] == 1 then "allAgainstFlow" else "twoAgainstFlow"
		end
	end
	return if #groups[1] > 1 then "someWithFlow" else "allDiffer"
end

--- Describes the result of `group`, such as "Flow = Chrome | WebKit = Gecko".
const function describe(groups: { read { read Party } }): string
	const descriptions: { string } = {}
	for _, members in groups do
		const names: { string } = {}
		for _, member in members do
			table.insert(names, NAMES[member])
		end
		table.insert(descriptions, table.concat(names, " = "))
	end
	return table.concat(descriptions, " | ")
end

return table.freeze({
	ENGINES = ENGINES,
	NAMES = NAMES,
	classify = classify,
	describe = describe,
	group = group,
})
