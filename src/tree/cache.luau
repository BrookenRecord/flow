--- What a node remembers of earlier layouts, so that a parent asking the same thing again gets the answer at once. Only
--- the dispatcher and the passes around the algorithms use this.
---
--- Wrong answers would go unnoticed, so this is why there are none:
---
--- - **Everything asked is in the key.** It has 32-bit numbers, and the dispatcher gives algorithms those same numbers.
---   Whatever else a result depends on belongs to the node or its descendants, and changing that dirties the node.
--- - **Changes do not clear caches.** `markDirty` stops at the first dirty node, so it cannot reach every cache. Instead,
---   the first time a layout uses the cache of a dirty node, it clears what older layouts left there. Every node is then
---   used or cleared in the layout that marks it clean, so a clean node only has valid results.
--- - **A cache belongs to the newest layout that used it.** An older one that was paused meanwhile, and may have started
---   before a change, does not add to it.
--- - **A full layout is stored in the private fields of the node and its descendants,** not here. It counts only while
---   nothing can have overwritten any of them: see `find` and `Counters.lastDisturbed`. It does not stand for the fields
---   of out-of-flow boxes below the node, which their containing block writes after each of its own full layouts.
--- - **A result answers only for what it has.** A measurement stores which sides are correct, and whether it has the
---   baseline. A measurement of one side never answers for the other, and one without the baseline never for a request
---   of it.

const Contract = require("../compute/contract")
const Counters = require("./counters")
const Node = require("./node")

type Node = Node.Node
type Request = Contract.Request

--- The most measurements to keep for each node. One layout can ask for several combinations of known sizes and available
--- space. More places would keep more of them, but take more memory and make every search that finds nothing longer.
const MAX_MEASUREMENTS = 9
--- A measurement is three vectors in a row: the two of its key, then the size, with the baseline in `z` if it was asked
--- for.
const VECTORS_PER_MEASUREMENT = 3

-- Flags in `z` of the first vector of a key. They tell a missing number from 0, a known size from available space, and a
-- definite height from one that comes from content.
const IGNORE_SIZE_STYLES = 1
const KNOWN_WIDTH = 2
const KNOWN_HEIGHT = 4
const PARENT_WIDTH = 8
const PARENT_HEIGHT = 16
const INDEFINITE_HEIGHT = 32

--- `z` of the second vector of a key: which sides of a measurement are correct, and whether it has the baseline.
const SIDES: { [Request]: number } = {
	layout = 0,
	measureWidth = 1,
	measureHeight = 2,
	measureBoth = 3,
	measureBaseline = 4,
}

--- Converts the arguments of `Contract.Algorithm` to a key: the space, with a known size in place of the available one,
--- and the size of the parent.
const function toKey(
	request: Request,
	ignoreSizeStyles: boolean,
	knownWidth: number?,
	knownHeight: number?,
	isKnownHeightDefinite: boolean,
	parentWidth: number?,
	parentHeight: number?,
	availableWidth: number,
	availableHeight: number
): (vector, vector)
	local flags = if ignoreSizeStyles then IGNORE_SIZE_STYLES else 0
	if knownWidth then
		flags += KNOWN_WIDTH
	end
	if knownHeight then
		flags += KNOWN_HEIGHT
	end
	if parentWidth then
		flags += PARENT_WIDTH
	end
	if parentHeight then
		flags += PARENT_HEIGHT
	end
	if not isKnownHeightDefinite then
		flags += INDEFINITE_HEIGHT
	end
	return vector.create(knownWidth or availableWidth, knownHeight or availableHeight, flags),
		vector.create(parentWidth or 0, parentHeight or 0, SIDES[request])
end

const function empty(node: Node)
	node._layoutStoredBy = 0
	if const measurements = node._measurements then
		table.clear(measurements)
		node._nextMeasurement = 0
		node._recentMeasurements = 0
	end
end

--- Makes the cache that of the running layout, and drops results that a change may have made wrong. Leaves it alone when
--- it already belongs to a newer layout.
const function claim(node: Node)
	const running = Counters.running
	if node._cacheOwner < running then
		if node._dirty then
			empty(node)
		end
		node._cacheOwner = running
	end
end

--- Drops every result. For a node whose private fields are about to change without `find` being asked.
const function clear(node: Node)
	claim(node)
	empty(node)
	node._publishedWith = nil
end

--- Returns the size that an earlier call with the same key gave, if the cache still has it. For a full layout, the private
--- fields of the node and its descendants are then in place too.
---
--- If it returns nil for a full layout, the caller has to run one, because the stored one is dropped: should the new one
--- fail halfway, the fields are from both. This also clears `_publishedWith`, because `publish` in `root.luau` relies on
--- that to write the descendants again.
const function find(node: Node, request: Request, space: vector, parentSize: vector): vector?
	claim(node)
	if request == "layout" then
		if
			node._layoutStoredBy > Counters.lastDisturbed
			and node._layoutSpace == space
			and node._layoutParentSize == parentSize
		then
			const size = node._size
			return vector.create(size.x, size.y, node._baseline)
		end
		node._layoutStoredBy = 0
		node._publishedWith = nil
		return nil
	end

	const measurements = node._measurements
	if measurements == nil then
		return nil
	end
	-- A measurement of both sides also answers for one, and one with the baseline answers for all three. Only one with the
	-- baseline answers for the baseline.
	const isBaseline = request == "measureBaseline"
	const bothSides = vector.create(parentSize.x, parentSize.y, SIDES.measureBoth)
	const withBaseline = vector.create(parentSize.x, parentSize.y, SIDES.measureBaseline)
	for index = 1, #measurements, VECTORS_PER_MEASUREMENT do
		if measurements[index] == space then
			const measuredFor = measurements[index + 1]
			if
				measuredFor == parentSize
				or (not isBaseline and (measuredFor == bothSides or measuredFor == withBaseline))
			then
				const slot = index // VECTORS_PER_MEASUREMENT
				node._recentMeasurements = bit32.bor(node._recentMeasurements, bit32.lshift(1, slot))
				return measurements[index + 2]
			end
		end
	end
	return nil
end

--- Stores a result that `find` did not have.
const function store(node: Node, request: Request, space: vector, parentSize: vector, size: vector)
	if node._cacheOwner ~= Counters.running then
		return
	elseif request == "layout" then
		-- Only for a node still in the running layout's tree. A measure function may have taken this one out, and what
		-- the containing blocks of that tree wrote below it no longer holds.
		if node._parent == nil and node._layoutNumber ~= Counters.running then
			return
		end
		node._layoutSpace = space
		node._layoutParentSize = parentSize
		node._layoutStoredBy = Counters.running
		return
	end

	const measurements = node._measurements or table.create<<vector>>(VECTORS_PER_MEASUREMENT)
	node._measurements = measurements
	-- The oldest measurement makes room, but those used since the last time round are passed over once. An answer that
	-- every layout needs then outlives the ones that a changing window size leaves behind.
	local slot, recent = node._nextMeasurement, node._recentMeasurements
	while bit32.btest(recent, bit32.lshift(1, slot)) do
		recent -= bit32.lshift(1, slot)
		slot = (slot + 1) % MAX_MEASUREMENTS
	end
	const index = slot * VECTORS_PER_MEASUREMENT + 1
	measurements[index] = space
	measurements[index + 1] = parentSize
	measurements[index + 2] = size
	node._nextMeasurement = (slot + 1) % MAX_MEASUREMENTS
	node._recentMeasurements = recent + bit32.lshift(1, slot)
end

return table.freeze({
	toKey = toKey,
	claim = claim,
	clear = clear,
	find = find,
	store = store,
})
