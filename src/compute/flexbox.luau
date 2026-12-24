--- Flexbox layout, for nodes with children and `display = "flex"`.
--- https://www.w3.org/TR/css-flexbox-1/
---
--- `flexbox` at the end is the outline: it calls one function for each stage, in the order of section 9. Section numbers
--- without a name are from that specification.
---
--- Sizes of boxes are of the border box, unless they are called inner. "Main" and "cross" are the axes of the container.
--- A start is always the left or the top, also when items are placed from the other side.

const Alignment = require("../style/alignment")
const Content = require("./content")
const Contract = require("./contract")
const Counters = require("../tree/counters")
const Dispatch = require("./dispatch")
const Length = require("../style/length")
const Node = require("../tree/node")
const Style = require("../style/style")

type Keyword = Alignment.Keyword
type Node = Node.Node
type Style = Style.Style

const AUTO = Length.AUTO
const MIN_CONTENT = Length.MIN_CONTENT
const MAX_CONTENT = Length.MAX_CONTENT
const FIT_CONTENT = Length.FIT_CONTENT
const STRETCH = Length.STRETCH
const KEYWORDS = Alignment.KEYWORDS
const IS_SAFE = Alignment.IS_SAFE

-- Flags for the margins of an item that are `auto`.
const MAIN_START = 1
const MAIN_END = 2
const CROSS_START = 4
const CROSS_END = 8
const CROSS_BOTH = CROSS_START + CROSS_END

-- How the cross size of an item comes about, in `crossSizing`: from the style or the content in the room that the
-- container gives, from the line, or from the content in the room that a sizing keyword asks for.
const IN_ROOM = 0
const STRETCHED = 1
const MIN_CONTENT_ROOM = 2
const MAX_CONTENT_ROOM = 3

--- Values of the items and lines of one container, each in an array of its own. Arrays are reused, so a place holds a value
--- from an earlier container until a stage writes it. Stages therefore write every place from 1 to the number of items, or
--- of lines, and none reads beyond that. A container never has more lines than items.
---
--- A missing minimum is `-math.huge` and a missing maximum `math.huge`.
type Items = {
	--- The most items the arrays have held, which is how much memory they take.
	capacity: number,
	--- The `age` of the pool when a container last took the set.
	lastTaken: number,
	--- The `age` of the pool when a container last used at least half of the arrays.
	lastFilled: number,
	read nodes: { Node },
	--- Room for `sortByOrder` to merge into. It holds no nodes outside of that function.
	read sorting: { Node },
	--- The `order` of each item while `sortByOrder` runs, and room to merge those into.
	read orders: { number },
	read sortingOrders: { number },
	--- Margins by side, with 0 for `auto` until the free space is known. The sums for each axis leave `auto` out.
	read marginStart: { vector },
	read marginEnd: { vector },
	read marginMain: { number },
	read marginCross: { number },
	read autoMargins: { number },
	--- Padding and border, both sides together.
	read insetMain: { number },
	read insetCross: { number },

	--- The sizes in the style, or false for one that is `auto` or that nothing is known to resolve against.
	read preferredMain: { number | false },
	read preferredCross: { number | false },
	--- How the cross size comes about: `IN_ROOM`, `STRETCHED`, `MIN_CONTENT_ROOM` or `MAX_CONTENT_ROOM`.
	read crossSizing: { number },
	read minMain: { number },
	read maxMain: { number },
	read minCross: { number },
	read maxCross: { number },
	--- The same limits, but with one that is missing calculated from the other axis and the aspect ratio.
	read transferredMinMain: { number },
	read transferredMaxMain: { number },
	read transferredMinCross: { number },
	read transferredMaxCross: { number },

	--- Whether the item takes part in baseline alignment.
	--- https://www.w3.org/TR/css-flexbox-1/#baseline-participation
	read alignsBaseline: { boolean },
	read grow: { number },
	read shrink: { number },

	read baseSize: { number },
	--- Whether the base size comes from sizes that were definite, rather than from content. In a row, a base size that
	--- the aspect ratio gives from a flex basis of `content` does not count.
	read isBaseDefinite: { boolean },
	--- The used minimum main size, which is never less than the padding and border.
	read usedMinMain: { number },
	read hypotheticalMain: { number },
	read isFrozen: { boolean },
	--- How much the limits changed an item's size in one round of 9.7.
	read violation: { number },
	read targetMain: { number },
	--- The hypothetical cross size, and from step 11 on the used one.
	read targetCross: { number },
	--- In step 7, whether the hypothetical cross size was found, rather than left to the line. From step 11 on, whether
	--- the line stretched a stretched item past that size.
	read grewByLine: { boolean },
	--- The distance from the start of the line to that of the item's margin box.
	read offsetCross: { number },
	--- For items that take part in baseline alignment, the distance from the start of the margin box on the cross axis, its
	--- top or left, to the baseline. In a row, 0 where no other item of the line takes part and the item is not
	--- stretched, which aligns the item as if it had its baseline there.
	read baseline: { number },

	--- The last item of each line. Lines hold the items in order, so line `n` starts after the last item of line `n - 1`.
	read lineLast: { number },
	read lineCross: { number },
	--- The distance from the cross-start edge of the content box to that of the line. In a right-to-left column, both are
	--- on the right.
	read lineStart: { number },
	--- For the items of the line that take part in baseline alignment, the largest distance from the cross-start edge of the
	--- axis, top or left, of a margin box to the baseline, and the largest from the baseline to the other edge. Both are
	--- `-math.huge` in a line without such items.
	read lineBeforeBaseline: { number },
	read lineAfterBaseline: { number },
	--- What `alignMainAxis` returns for the line.
	read lineBefore: { number },
	read lineBetween: { number },
}

const function createItems(): Items
	return {
		capacity = 0,
		lastTaken = 0,
		lastFilled = 0,
		nodes = {},
		sorting = {},
		orders = {},
		sortingOrders = {},
		marginStart = {},
		marginEnd = {},
		marginMain = {},
		marginCross = {},
		autoMargins = {},
		insetMain = {},
		insetCross = {},
		preferredMain = {},
		preferredCross = {},
		crossSizing = {},
		minMain = {},
		maxMain = {},
		minCross = {},
		maxCross = {},
		transferredMinMain = {},
		transferredMaxMain = {},
		transferredMinCross = {},
		transferredMaxCross = {},
		alignsBaseline = {},
		grow = {},
		shrink = {},
		baseSize = {},
		isBaseDefinite = {},
		usedMinMain = {},
		hypotheticalMain = {},
		isFrozen = {},
		violation = {},
		targetMain = {},
		targetCross = {},
		grewByLine = {},
		offsetCross = {},
		baseline = {},
		lineLast = {},
		lineCross = {},
		lineStart = {},
		lineBeforeBaseline = {},
		lineAfterBaseline = {},
		lineBefore = {},
		lineBetween = {},
	}
end

--- Sets that no container is using, the most recently given back last. A container takes one while it runs, because its
--- children, and other trees when a measure function yields, are laid out meanwhile. One that raises an error never gives
--- its set back.
const pool: { Items } = {}

-- Sets are kept for trees that are laid out again, so that their relayouts allocate nothing, and dropped once such a tree
-- seems gone, so that it does not keep its memory for as long as the module lives. A set that no container took during
-- this many layouts of roots belongs to no tree that is still laid out.
const STALE_LAYOUTS = 8
-- A set this small costs little to keep, whatever container used it last.
const SMALL_SET = 64

-- The number of layouts of roots in which a container took a set. Layouts that find every container in the cache take
-- none, and do not age the sets of a tree that is only waiting for its next change. So after a large tree is gone, a host
-- that only does clean relayouts keeps the sets that the last layouts used, until 8 more layouts take sets. That memory
-- is bounded by what those recent layouts needed.
local age = 0
local lastLayout = 0

--- The working arrays of `balanceLines`. Entries past the number of items are stale, and none is read before it is
--- written. Balancing calls nothing that could yield or lay out another container, so a set is taken and given back
--- within one call, and the pool rarely holds more than one.
type Balance = {
	--- The most numbers that an array of the set has held, which is how much memory it takes. `ends` holds the most.
	capacity: number,
	--- As for `Items`.
	lastTaken: number,
	lastFilled: number,
	--- Callers write the size of each item here. `balanceLines` turns them into sums: of the sizes of the items up to
	--- this one, each with a gap after it.
	read sums: { number },
	--- Whether the size of the item is 0.
	read isZero: { boolean },
	--- The fewest lines that the items from this one on fit in: the lines that 9.3 step 5 would collect them into. One
	--- place more than the items, for none.
	read fewest: { number },
	--- The last item of the longest line that starts at this one and fits, or this one if not even it fits.
	read fitEnd: { number },
	--- The items after which a line may end and an item that is not 0 follows, in order.
	read nonzeroEnds: { number },
	--- The least sum of squared line lengths of the items from this one on, in one line fewer, and in this many lines.
	previous: { number },
	current: { number },
	--- For each number of lines from 2 up and each first item, the last item of the first line that gives the least sum.
	read ends: { number },
}

const function createBalance(): Balance
	return {
		capacity = 0,
		lastTaken = 0,
		lastFilled = 0,
		sums = {},
		isZero = {},
		fewest = {},
		fitEnd = {},
		nonzeroEnds = {},
		previous = {},
		current = {},
		ends = {},
	}
end

--- Sets of `Balance` that no container is using, kept and dropped by the rules for `pool`.
const balancePool: { Balance } = {}

const function takeBalance(): Balance
	const balance = table.remove(balancePool) or createBalance()
	balance.lastTaken = age
	return balance
end

--- Gives a set back after `balanceLines` shared `count` items between `lineCount` lines.
const function releaseBalance(balance: Balance, count: number, lineCount: number)
	-- `ends` has a place for each item and each line but the last, and the other arrays one for each item. With a line
	-- for each item, `balanceLines` writes no `ends`.
	const used = if lineCount == count then count else count * math.max(lineCount - 1, 1)
	const capacity = math.max(balance.capacity, used)
	balance.capacity = capacity
	if used * 2 >= capacity then
		balance.lastFilled = age
	end
	if capacity <= SMALL_SET or age - balance.lastFilled <= STALE_LAYOUTS then
		table.insert(balancePool, balance)
	end
end

const function take(): Items
	if Counters.layouts ~= lastLayout then
		lastLayout = Counters.layouts
		age += 1
		-- Balancing does not take sets on every layout, so its old sets are dropped here.
		while const balance = balancePool[1] do
			if age - balance.lastTaken <= STALE_LAYOUTS then
				break
			end
			table.remove(balancePool, 1)
		end
	end
	const now = age
	-- The bottom of the pool holds the sets that were given back longest ago.
	local stale = 0
	while const items = pool[stale + 1] do
		if now - items.lastTaken <= STALE_LAYOUTS then
			break
		end
		stale += 1
	end
	if stale > 0 then
		const count = #pool
		table.move(pool, stale + 1, count, 1)
		for index = count - stale + 1, count do
			pool[index] = nil
		end
	end
	const items = table.remove(pool) or createItems()
	items.lastTaken = now
	return items
end

--- Gives a set back, without the nodes: it would keep them in memory for as long as no larger container uses it. The
--- other arrays keep their numbers, which keep nothing alive.
const function release(items: Items, count: number)
	-- Stages read only places that hold nodes, so the type of the field has no nil. Emptying it is the one exception.
	const nodes = items.nodes :: { Node? }
	for index = count, 1, -1 do
		nodes[index] = nil
	end
	const now = age
	const capacity = math.max(items.capacity, count)
	items.capacity = capacity
	if count * 2 >= capacity then
		items.lastFilled = now
	end
	-- A large set that small containers have been using wastes most of its memory.
	if capacity <= SMALL_SET or now - items.lastFilled <= STALE_LAYOUTS then
		table.insert(pool, items)
	end
end

const function minimumOf(length: Length.Length): number?
	return if length == AUTO then nil else 0
end

--- The room to measure a box in on an axis whose size in the style is `sizing`: none for `min-content`, any for
--- `max-content`, and otherwise `room`, which is what `fit-content` and `auto` get.
--- https://www.w3.org/TR/css-sizing-3/#sizing-values
const function contentRoom(sizing: Length.Length, room: number): number
	if sizing == MIN_CONTENT then
		return -math.huge
	elseif sizing == MAX_CONTENT then
		return math.huge
	end
	return room
end

--- Whether a size in the style is a sizing keyword that the content decides.
const function isContentKeyword(sizing: Length.Length): boolean
	return sizing == MIN_CONTENT or sizing == MAX_CONTENT or sizing == FIT_CONTENT
end

const function clamp(size: number, minimum: number, maximum: number): number
	return math.max(minimum, math.min(size, maximum))
end

--- The inner height that the aspect ratio gives a node of the given width, within the limits of its height. Percentages in
--- the node resolve against it, and a column that wraps breaks its lines at it, where the height of the node is not
--- definite or not known. It reads the style also where the parent asks the node to ignore its size styles, because the
--- parent applied the same limits with the same percentage basis.
---
--- CSS Sizing 4, 4.2: the height that an aspect ratio gives from a definite width is definite, and a known width always
--- is. Where the content made the node taller (4.3), percentages still resolve against the height from the ratio, as in
--- Chrome, WebKit and Gecko. https://www.w3.org/TR/css-sizing-4/#aspect-ratio-automatic
--- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-minimum
---
--- The limits keep this height equal to the one that the node gets where the ratio decides it. A row finds the baselines
--- of its items without saying that such a height is definite, so the baseline of the final layout depends on that. A
--- height in the style that resolves is definite, and one that does not acts as `auto`, so the style's height needs no
--- check.
const function heightFromRatio(
	style: Style.Style,
	ratio: number,
	width: number,
	parentHeight: number?,
	paddingBorder: vector,
	insetY: number
): number
	const sizingInset = if style.boxSizing == "content-box" then paddingBorder else vector.zero
	const minimum = math.max((Length.resolve(style.minHeight, parentHeight) or 0) + sizingInset.y, paddingBorder.y)
	const maximum = math.max((Length.resolve(style.maxHeight, parentHeight) or math.huge) + sizingInset.y, minimum)
	return math.max(clamp((width - sizingInset.x) / ratio + sizingInset.y, minimum, maximum) - insetY, 0)
end

--- Takes something out of the available space. The space for content sizes is not a number, so it stays.
const function withoutInset(available: number, inset: number): number
	return if math.abs(available) == math.huge then available else math.max(available - inset, 0)
end

--- The room to measure an item in on the cross axis: what a sizing keyword asks for, or otherwise the available space
--- without the margins, within the limits.
const function crossRoom(
	items: Items,
	index: number,
	sizing: number,
	availableCross: number,
	minimum: number,
	maximum: number
): number
	if sizing == MIN_CONTENT_ROOM then
		return -math.huge
	elseif sizing == MAX_CONTENT_ROOM then
		return math.huge
	end
	return clamp(withoutInset(availableCross, items.marginCross[index]), minimum, maximum)
end

const function sumOfGaps(gap: number, count: number): number
	return if count > 1 then gap * (count - 1) else 0
end

const function isScrollContainer(style: Style): boolean
	const x, y = style.overflowX, style.overflowY
	return x == "hidden" or x == "scroll" or y == "hidden" or y == "scroll"
end

--- The alignment of an item, with `auto` and `normal` replaced by what they stand for.
--- https://www.w3.org/TR/css-align-3/#align-flex
const function alignmentOf(style: Style, container: Style): (Keyword, boolean)
	const own = style.item.alignSelf
	const alignment = if own == "auto" then container.container.alignItems else own
	const keyword = KEYWORDS[alignment]
	return if keyword == "normal" then "stretch" else keyword, IS_SAFE[alignment]
end

--- 5.4. Display Order: puts the in-flow children into `items.nodes` in order-modified document order: by ascending `order`,
--- and otherwise in the order of the children. Returns the number of items.
--- https://www.w3.org/TR/css-flexbox-1/#order-property https://www.w3.org/TR/css-display-3/#order-modified-document-order
---
--- A natural merge sort: it is stable, needs no memory but pooled arrays, and takes O(n log r) steps for r stretches of
--- items that are in order. Items that are in order already, as they often are, are only collected, and a few items
--- moved by `order` cost a pass or two. It compares orders copied into an array, which is quicker than reading them from
--- the styles.
const function sortByOrder(items: Items, children: { read Node }): number
	local nodes, otherNodes = items.nodes, items.sorting
	local orders, otherOrders = items.orders, items.sortingOrders
	local count = 0
	local isSorted = true
	for _, node in children do
		const style = node._style
		if style.display == "none" or style.position == "absolute" or style.position == "fixed" then
			continue
		end
		const order = style.item.order or 0
		if count > 0 and order < orders[count] then
			isSorted = false
		end
		count += 1
		nodes[count] = node
		orders[count] = order
	end
	if isSorted then
		return count
	end
	-- Merges each pair of runs, the longest stretches that are in order, into the other arrays, then swaps them, until a
	-- pass finds only one pair.
	while true do
		local first, merges = 1, 0
		while first <= count do
			local middle = first + 1
			while middle <= count and orders[middle - 1] <= orders[middle] do
				middle += 1
			end
			local finish = middle
			if finish <= count then
				finish += 1
				while finish <= count and orders[finish - 1] <= orders[finish] do
					finish += 1
				end
			end
			local left, right = first, middle
			for target = first, finish - 1 do
				-- Taking from the left on a tie keeps items of the same order in the order of the children.
				if right >= finish or (left < middle and orders[left] <= orders[right]) then
					otherNodes[target], otherOrders[target] = nodes[left], orders[left]
					left += 1
				else
					otherNodes[target], otherOrders[target] = nodes[right], orders[right]
					right += 1
				end
			end
			merges += 1
			first = finish
		end
		nodes, otherNodes = otherNodes, nodes
		orders, otherOrders = otherOrders, orders
		if merges == 1 then
			break
		end
	end
	if nodes ~= items.nodes then
		table.move(nodes, 1, count, 1, items.nodes)
	end
	-- `sorting` would keep the nodes in memory, as `release` explains.
	const sorting = items.sorting :: { Node? }
	for index = 1, count do
		sorting[index] = nil
	end
	return count
end

--- 9.1. Initial Setup, step 1: turns the children into items. Those that are hidden or out of flow do not take part. The
--- items are in order-modified document order, which every later stage follows.
--- https://www.w3.org/TR/css-flexbox-1/#algo-anon-box
---
--- Returns the number of items. `innerWidth` and `percentHeight` are what percentages resolve against. `isOrdered` sorts the
--- items first, which is only needed where one has an `order`.
const function generateItems(
	items: Items,
	container: Node,
	isRow: boolean,
	innerWidth: number?,
	percentHeight: number?,
	isOrdered: boolean
): number
	const containerStyle = container._style
	local source: { read Node } = container._children
	local last = #source
	if isOrdered then
		last = sortByOrder(items, source)
		source = items.nodes
	end
	local index = 0
	for position = 1, last do
		const node = source[position]
		const style = node._style
		-- `items.nodes` holds only items. Most containers have no `order`, and pay only one test for it on each item.
		if not isOrdered then
			if style.display == "none" or style.position == "absolute" or style.position == "fixed" then
				continue
			elseif style.item.order then
				return generateItems(items, container, isRow, innerWidth, percentHeight, true)
			end
		end
		index += 1
		items.nodes[index] = node

		const marginStart = Length.resolvePair(style.marginLeft, style.marginTop, innerWidth)
		const marginEnd = Length.resolvePair(style.marginRight, style.marginBottom, innerWidth)
		const margin = marginStart + marginEnd
		items.marginStart[index] = marginStart
		items.marginEnd[index] = marginEnd
		local autoMargins = 0
		if style.marginLeft == AUTO then
			autoMargins += if isRow then MAIN_START else CROSS_START
		end
		if style.marginRight == AUTO then
			autoMargins += if isRow then MAIN_END else CROSS_END
		end
		if style.marginTop == AUTO then
			autoMargins += if isRow then CROSS_START else MAIN_START
		end
		if style.marginBottom == AUTO then
			autoMargins += if isRow then CROSS_END else MAIN_END
		end
		items.autoMargins[index] = autoMargins

		const inset = Length.resolvePair(style.paddingLeft, style.paddingTop, innerWidth)
			+ Length.resolvePair(style.paddingRight, style.paddingBottom, innerWidth)
			+ style.borderStart
			+ style.borderEnd
		const sizingInset = if style.boxSizing == "content-box" then inset else vector.zero

		local width, height = Length.resolve(style.width, innerWidth), Length.resolve(style.height, percentHeight)
		-- `stretch` makes the margin box as large as the inner size of the container where that is definite, which
		-- makes the size definite too. Otherwise it acts as `auto`, also against a height that is known but not
		-- definite, as in Chrome and Gecko. https://www.w3.org/TR/css-sizing-4/#stretch-fit-sizing
		-- https://www.w3.org/TR/css-flexbox-1/#definite-sizes
		if style.hasSizingKeyword then
			if not width and innerWidth and style.width == STRETCH then
				width = math.max(innerWidth - margin.x, 0) - sizingInset.x
			end
			if not height and percentHeight and style.height == STRETCH then
				height = math.max(percentHeight - margin.y, 0) - sizingInset.y
			end
		end
		-- A percentage of an unknown size makes a minimum of 0, not `auto`.
		const minWidth = Length.resolve(style.minWidth, innerWidth) or minimumOf(style.minWidth)
		const minHeight = Length.resolve(style.minHeight, percentHeight) or minimumOf(style.minHeight)
		const maxWidth = Length.resolve(style.maxWidth, innerWidth)
		const maxHeight = Length.resolve(style.maxHeight, percentHeight)
		const lowX, lowY = (minWidth or -math.huge) + sizingInset.x, (minHeight or -math.huge) + sizingInset.y
		const highX, highY = (maxWidth or math.huge) + sizingInset.x, (maxHeight or math.huge) + sizingInset.y
		local transferredLowX, transferredHighX = lowX, highX
		-- Limits pass through the aspect ratio to an axis without a size of its own, if the other has none either. A size
		-- from the aspect ratio has the limits of the size it comes from already. As in Chrome, WebKit and Gecko, the
		-- limits that come through the ratio apply first and those of the axis itself after them, so that these win: a
		-- transferred minimum is capped by the maximum on its axis, and a transferred maximum floored by the minimum.
		-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-size-transfers
		-- As in Chrome and Gecko, the smallest height that a border box can have, its padding and border, also passes
		-- through as a minimum. WebKit does not do that.
		const ratio = style.aspectRatio
		if ratio and not (width or height) then
			-- The minimum height of the box that the ratio applies to.
			const fromHeight = math.max(minHeight or 0, if style.boxSizing == "content-box" then 0 else inset.y)
			transferredLowX = clamp(fromHeight * ratio + sizingInset.x, lowX, highX)
			if maxHeight then
				transferredHighX = clamp(maxHeight * ratio + sizingInset.x, math.max(lowX, transferredLowX), highX)
			end
			-- The limits of the width do not pass through to the height. The width counts them already, and a stretched
			-- height that a maximum lowered would give the item a smaller flex base size than in Chrome, WebKit and
			-- Gecko. A minimum does not raise the height that an item stretches to either, as in Chrome and Gecko.
			-- In WebKit it does.
		end
		const preferredWidth: number | false = if width then width + sizingInset.x else false
		const preferredHeight: number | false = if height then height + sizingInset.y else false

		local crossStyle = style.width
		if isRow then
			crossStyle = style.height
			items.marginMain[index], items.marginCross[index] = margin.x, margin.y
			items.insetMain[index], items.insetCross[index] = inset.x, inset.y
			items.preferredMain[index], items.preferredCross[index] = preferredWidth, preferredHeight
			items.minMain[index], items.minCross[index] = lowX, lowY
			items.maxMain[index], items.maxCross[index] = highX, highY
			items.transferredMinMain[index], items.transferredMinCross[index] = transferredLowX, lowY
			items.transferredMaxMain[index], items.transferredMaxCross[index] = transferredHighX, highY
		else
			items.marginMain[index], items.marginCross[index] = margin.y, margin.x
			items.insetMain[index], items.insetCross[index] = inset.y, inset.x
			items.preferredMain[index], items.preferredCross[index] = preferredHeight, preferredWidth
			items.minMain[index], items.minCross[index] = lowY, lowX
			items.maxMain[index], items.maxCross[index] = highY, highX
			items.transferredMinMain[index], items.transferredMinCross[index] = lowY, transferredLowX
			items.transferredMaxMain[index], items.transferredMaxCross[index] = highY, transferredHighX
		end
		const alignment = alignmentOf(style, containerStyle)
		const hasAutoCrossMargin = bit32.btest(autoMargins, CROSS_BOTH)
		local crossSizing = IN_ROOM
		if crossStyle == AUTO then
			-- `alignSelf: stretch` gives the room to auto margins instead.
			-- https://www.w3.org/TR/css-flexbox-1/#auto-margins
			if alignment == "stretch" and not hasAutoCrossMargin then
				crossSizing = STRETCHED
			end
		elseif not style.hasSizingKeyword then
			crossSizing = IN_ROOM
		elseif crossStyle == STRETCH then
			-- A cross size of `stretch` fills the line as `alignSelf: stretch` does, whatever the alignment, and counts
			-- auto margins as 0. https://www.w3.org/TR/css-sizing-4/#stretch-fit-sizing
			crossSizing = STRETCHED
		elseif crossStyle == MIN_CONTENT then
			crossSizing = MIN_CONTENT_ROOM
		elseif crossStyle == MAX_CONTENT then
			crossSizing = MAX_CONTENT_ROOM
		end
		items.crossSizing[index] = crossSizing
		items.alignsBaseline[index] = alignment == "baseline" and not hasAutoCrossMargin
		items.grow[index], items.shrink[index] = style.item.flexGrow, style.item.flexShrink
	end
	return index
end

--- Returns the cross size that an item has before its line is known, or nil, whether that size is definite, and the room for
--- the item in the cross axis. A stretched item has the size of the container if that is known. The room is what a
--- sizing keyword in the style asks for. https://www.w3.org/TR/css-flexbox-1/#definite-sizes
const function crossSizeOf(
	items: Items,
	index: number,
	innerCross: number?,
	isCrossDefinite: boolean,
	availableCross: number
): (number?, boolean, number)
	const minimum, maximum = items.transferredMinCross[index], items.transferredMaxCross[index]
	const sizing = items.crossSizing[index]
	const room = crossRoom(items, index, sizing, availableCross, minimum, maximum)
	const preferred = items.preferredCross[index]
	if preferred then
		-- Never smaller than the padding and border, which matters where the aspect ratio transfers it.
		return math.max(clamp(preferred, minimum, maximum), items.insetCross[index]), true, room
	elseif innerCross and sizing == STRETCHED then
		return room, isCrossDefinite, room
	end
	return nil, true, room
end

--- Converts a size of an item on one axis to the other with the aspect ratio, which applies to the content box or the border
--- box. https://www.w3.org/TR/css-sizing-4/#aspect-ratio
const function transfer(
	items: Items,
	index: number,
	toWidth: boolean,
	toMain: boolean,
	ratio: number,
	size: number
): number
	local insetFrom, insetTo = 0, 0
	if items.nodes[index]._style.boxSizing == "content-box" then
		insetFrom, insetTo = items.insetCross[index], items.insetMain[index]
		if not toMain then
			insetFrom, insetTo = insetTo, insetFrom
		end
	end
	const from = math.max(size - insetFrom, 0)
	return (if toWidth then from * ratio else from / ratio) + insetTo
end

--- Measures the main size of an item's content. The item ignores its size styles, because the container applies them.
--- Percentages in the item resolve against the inner size of the container, with `percentHeight` its inner height if
--- that is definite. https://www.w3.org/TR/css-flexbox-1/#definite-sizes
---
--- Chrome, WebKit and Gecko measure the height of an item in a column without any height to resolve its percentages
--- against, and so does Flow. That departs from 9.8, which resolves them against the height of the container where that is
--- definite. It matters to an item that wraps, whose lines break at its height or maximum height when it is measured.
---
--- `constraint` is `-math.huge` for the min-content size and `math.huge` for the max-content size. A column needs no
--- constraint, because the two are the same for a height. https://www.w3.org/TR/css-sizing-3/#min-content-block-size
const function measureMain(
	node: Node,
	isRow: boolean,
	knownCross: number?,
	isCrossDefinite: boolean,
	innerWidth: number?,
	percentHeight: number?,
	constraint: number,
	availableCross: number
): number
	if isRow then
		return Dispatch.compute(
			node,
			"measureWidth",
			true,
			nil,
			knownCross,
			isCrossDefinite,
			innerWidth,
			percentHeight,
			constraint,
			availableCross
		).x
	end
	return Dispatch.compute(
		node,
		"measureHeight",
		true,
		knownCross,
		nil,
		true,
		innerWidth,
		nil,
		availableCross,
		math.huge
	).y
end

--- 9.4. Cross Size Determination, step 7, for columns: the hypothetical width of each item. The height of an item can
--- depend on its width, but not the other way round, so in columns this comes first.
--- https://www.w3.org/TR/css-flexbox-1/#algo-cross-item
---
--- `lineWidth` is the width of every line if that is known before the items are: the inner width of a container that does
--- not wrap. `determineHypotheticalCrossSizes` replaces the widths of items once their heights are known.
---
--- `isWidthFromItems` says that the items decide the width of the column. Then an item with a height in its style has the
--- width that it adds to the column, which is the one that it would have outside of a flex container and takes that height
--- into account. Chrome also breaks a column that wraps into lines with these widths.
--- https://www.w3.org/TR/css-flexbox-1/#intrinsic-cross-sizes
---
--- Otherwise the flex base sizes and automatic minimum sizes are found with the widths. 9.2 puts the flex basis in place
--- of the height, so they leave the height out.
--- https://www.w3.org/TR/css-flexbox-1/#algo-main-item
const function determineColumnWidths(
	items: Items,
	count: number,
	innerWidth: number?,
	percentHeight: number?,
	lineWidth: number?,
	isWidthDefinite: boolean,
	availableWidth: number,
	isWidthFromItems: boolean
)
	for index = 1, count do
		const node = items.nodes[index]
		const known, _, room = crossSizeOf(items, index, lineWidth, isWidthDefinite, availableWidth)
		const minimum, maximum = items.transferredMinCross[index], items.transferredMaxCross[index]
		const insetCross = items.insetCross[index]
		const preferredHeight = items.preferredMain[index]
		local width = 0
		if known then
			width = known
		elseif isWidthFromItems and preferredHeight then
			const style = node._style
			const ratio = style.aspectRatio
			const height =
				math.max(clamp(preferredHeight, items.minMain[index], items.maxMain[index]), items.insetMain[index])
			-- The height passes through the aspect ratio to the width. Only the automatic minimum size, which comes from the
			-- min-content size, can add to that. https://www.w3.org/TR/css-sizing-4/#aspect-ratio-minimum
			width = if ratio then transfer(items, index, true, false, ratio, height) else 0
			if not ratio or (items.minCross[index] == -math.huge and not isScrollContainer(style)) then
				const content = Dispatch.compute(
					node,
					"measureWidth",
					true,
					nil,
					height,
					true,
					innerWidth,
					percentHeight,
					if ratio then -math.huge else room,
					height
				).x
				width = math.max(width, content)
			end
			width = clamp(width, minimum, maximum)
		else
			width = clamp(
				Dispatch.compute(node, "measureWidth", true, nil, nil, true, innerWidth, percentHeight, room, math.huge).x,
				minimum,
				maximum
			)
		end
		items.targetCross[index] = math.max(width, insetCross)
		if isWidthFromItems then
			-- As in `findBaselines`.
			items.baseline[index] = items.marginStart[index].x
		end
	end
end

--- 9.2. Line Length Determination, step 3: the flex base size and hypothetical main size of each item.
--- https://www.w3.org/TR/css-flexbox-1/#algo-main-item
---
--- `percentMain` is the inner main size of the container if it is definite. `lineCross` is the cross size of every line if
--- that is known before the items are: the inner cross size of a container that does not wrap. `constraint` is the one for
--- `measureMain` when the content decides the base size.
---
--- In columns, `determineColumnWidths` has run before.
const function determineBaseSizes(
	items: Items,
	count: number,
	isRow: boolean,
	innerWidth: number?,
	percentHeight: number?,
	percentMain: number?,
	lineCross: number?,
	isCrossDefinite: boolean,
	constraint: number,
	availableCross: number
)
	for index = 1, count do
		const node = items.nodes[index]
		const style = node._style
		const insetMain = items.insetMain[index]
		const preferredMain = items.preferredMain[index]
		local cross, hasDefiniteCross, room = crossSizeOf(items, index, lineCross, isCrossDefinite, availableCross)
		if not isRow then
			cross = items.targetCross[index]
		end
		const anyRatio = style.aspectRatio
		const ratio = if cross and hasDefiniteCross then anyRatio else nil
		-- The limits of the cross axis, converted through the aspect ratio. They apply to sizes that the content decides, and
		-- not to one that is definite. The limits of the main axis itself come after them, on the hypothetical main size.
		-- The smallest size that a border box can have, its padding and border, counts as a minimum in the automatic
		-- minimum size, as in Chrome and Gecko. It is not a minimum in the style, which is all that the specification
		-- transfers, so the base size counts it only where the style sets a minimum too, as in WebKit and Gecko. Chrome
		-- always does.
		-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-size-transfers
		local fromLowestCross, fromHighestCross = -math.huge, math.huge
		if anyRatio then
			const lowest, highest = math.max(items.minCross[index], items.insetCross[index]), items.maxCross[index]
			fromLowestCross = transfer(items, index, isRow, true, anyRatio, lowest)
			if highest < math.huge then
				fromHighestCross = transfer(items, index, isRow, true, anyRatio, highest)
			end
		end

		const flexBasis = style.item.flexBasis
		-- A sizing keyword in the flex basis, or in the main size that `auto` stands for, sizes the content of the item
		-- as it would its main size, and `stretch` makes a flex basis definite where the main size of the container is.
		-- https://www.w3.org/TR/css-sizing-3/#sizing-values
		-- https://www.w3.org/TR/css-sizing-4/#stretch-fit-sizing
		local contentConstraint = constraint
		local base = 0
		local isFromContent = false
		-- Whether the flex basis is `content` although the content did not decide the base size.
		local isContentBasis = false
		if const basis = Length.resolve(flexBasis, percentMain) then
			-- A. A definite flex basis is the base size.
			base = if style.boxSizing == "content-box" then basis + insetMain else basis
		elseif preferredMain and flexBasis == AUTO then
			-- `auto` stands for the main size in the style. A percentage of an unknown main size acts as `content`.
			-- https://www.w3.org/TR/css-flexbox-1/#flex-basis-property
			-- Chrome 156 uses the main size in the style for a percentage of an unknown width. Flow follows the
			-- specification, which treats both axes alike.
			base = preferredMain
		elseif percentMain and style.hasSizingKeyword and flexBasis == STRETCH then
			base = math.max(percentMain - items.marginMain[index], 0)
		elseif ratio and cross then
			-- B. The aspect ratio gives the base size if the cross size is definite. The flex basis is still `content`,
			-- which matters to the intrinsic size of a row.
			base = transfer(items, index, isRow, true, ratio, cross)
			isContentBasis = isRow
			-- E. `min-content` and `max-content` are not `content`: they size the item as they would its width, so its
			-- min-content size can add to the width from the ratio (CSS Sizing 4, 4.3). Flow follows Gecko here. WebKit
			-- counts the content too, but takes the max-content size for `max-content`. In Chrome the content adds no
			-- more than the width in the style. A flex basis of `auto` with the same keywords in the width, and one of
			-- `fit-content`, stay with B: browsers disagree on those.
			-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-minimum
			if
				isRow
				and (flexBasis == MIN_CONTENT or flexBasis == MAX_CONTENT)
				and items.minMain[index] == -math.huge
				and not isScrollContainer(style)
			then
				base = math.max(
					base,
					measureMain(node, isRow, cross, hasDefiniteCross, innerWidth, percentHeight, -math.huge, room)
				)
			end
		else
			-- C and E. The content decides, as `content` asks. D is about vertical text, which the measure function deals
			-- with.
			isFromContent = true
			if style.hasSizingKeyword then
				const sizing = if flexBasis ~= AUTO then flexBasis elseif isRow then style.width else style.height
				if sizing == FIT_CONTENT then
					contentConstraint = if percentMain
						then math.max(percentMain - items.marginMain[index], 0)
						else constraint
				else
					contentConstraint = contentRoom(sizing, constraint)
				end
			end
			base = measureMain(node, isRow, cross, hasDefiniteCross, innerWidth, percentHeight, contentConstraint, room)
		end

		-- 4.5. Automatic Minimum Size of Flex Items: content that cannot be scrolled keeps its min-content size, unless
		-- the style asks for less.
		-- https://www.w3.org/TR/css-flexbox-1/#min-size-auto
		local minimum = items.minMain[index]
		if minimum == -math.huge and not isScrollContainer(style) then
			local content = if isFromContent and (not isRow or contentConstraint == -math.huge)
				then base
				else measureMain(node, isRow, cross, hasDefiniteCross, innerWidth, percentHeight, -math.huge, room)
			if anyRatio then
				content = clamp(content, fromLowestCross, fromHighestCross)
			end
			-- With a definite cross size, the min-content size is the size that the ratio gives, which the content can
			-- only add to (CSS Sizing 4, 4.2 and 4.3), and the specified size suggestion below can make it smaller. Where
			-- the main size is a sizing keyword, or a percentage that acts as `auto`, Flow takes the size from the
			-- ratio alone, as Chrome does. With a sizing keyword in a row, WebKit and Gecko count the content.
			-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-minimum
			if ratio and cross then
				const transferred = transfer(items, index, isRow, true, ratio, cross)
				content = if preferredMain or (if isRow then style.width else style.height) == AUTO
					then math.max(content, transferred)
					else transferred
			end
			minimum = math.min(content, preferredMain or math.huge, items.maxMain[index])
		end
		minimum = math.max(minimum, insetMain)

		if isFromContent and anyRatio then
			-- Part of the base size, so that flexing starts there and can go past them.
			const lowest = if items.minCross[index] == -math.huge then -math.huge else fromLowestCross
			base = clamp(base, lowest, fromHighestCross)
		end
		-- The specification lets padding and border make the inner base size negative. Chrome, WebKit and
		-- Gecko do not.
		base = math.max(base, insetMain)
		items.baseSize[index] = base
		items.isBaseDefinite[index] = not (isFromContent or isContentBasis)
		items.usedMinMain[index] = minimum
		items.hypotheticalMain[index] = clamp(base, minimum, items.maxMain[index])
	end
end

--- 9.9.1. Flex Container Intrinsic Main Sizes: the width that the items of a row ask for, with margins and gaps.
--- https://www.w3.org/TR/css-flexbox-1/#intrinsic-main-sizes
---
--- The specification has the item that needs the most space for each unit of its flex factor set the pace for the whole
--- line. That is not compatible with the web. Chrome, WebKit and Gecko give each item its own contribution, as far as it
--- can flex.
--- https://github.com/w3c/csswg-drafts/issues/8884
---
--- `constraint` is `-math.huge` for the min-content size and `math.huge` for the max-content size. A container that wraps
--- can put each item on a line of its own, so its min-content size is the largest min-content contribution of an item,
--- and no size is less.
const function intrinsicRowSize(
	items: Items,
	first: number,
	last: number,
	isWrap: boolean,
	gap: number,
	innerWidth: number?,
	percentHeight: number?,
	lineHeight: number?,
	isInnerHeightDefinite: boolean,
	constraint: number,
	availableHeight: number
): number
	local total = sumOfGaps(gap, last - first + 1)
	local largest = 0
	for index = first, last do
		-- 9.9.3. Flex Item Intrinsic Size Contributions: the content size of an item, but no smaller than its base size
		-- if it cannot shrink, and no larger if it cannot grow. Then its minimum and maximum apply. The Editor's Draft
		-- clamps by the base size, which the version of October 2025 leaves out.
		-- https://drafts.csswg.org/css-flexbox-1/#intrinsic-item-contributions
		-- Chrome, WebKit and Gecko clamp by it only where it is definite. Where the content decided it, as `content` and
		-- the sizing keywords in the flex basis ask, the contribution is the item's own, from its width or its content.
		const base = items.baseSize[index]
		const isBaseDefinite = items.isBaseDefinite[index]
		-- Limits that come from the other axis through the aspect ratio apply as well.
		const minimum = math.max(items.usedMinMain[index], items.transferredMinMain[index])
		const maximum = items.transferredMaxMain[index]
		local size = base
		-- The min-content contribution of the item, before the flex factors cap it: its preferred size, or else its
		-- min-content size. A wrapping container is never smaller than that of any item, as in Chrome, WebKit and Gecko,
		-- even where the flex factors make it smaller. https://www.w3.org/TR/css-sizing-3/#min-content-contribution
		local minContribution = base
		const isFixed = isBaseDefinite and items.grow[index] == 0 and items.shrink[index] == 0
		if maximum > minimum and (isWrap or not isFixed) then
			local content = base
			const preferred = items.preferredMain[index]
			if preferred then
				content = preferred
				minContribution = preferred
			else
				const node = items.nodes[index]
				const height, isDefinite, room =
					crossSizeOf(items, index, lineHeight, isInnerHeightDefinite, availableHeight)
				-- A sizing keyword in the width decides the constraint that the item is sized under, whatever the one
				-- that the container is sized under. `fit-content` follows that of the container, as `auto` does.
				const style = node._style
				const hasSizingKeyword = style.hasSizingKeyword
				const contentConstraint = if hasSizingKeyword then contentRoom(style.width, constraint) else constraint
				const minConstraint = if hasSizingKeyword then contentRoom(style.width, -math.huge) else -math.huge
				content =
					measureMain(node, true, height, isDefinite, innerWidth, percentHeight, contentConstraint, room)
				minContribution = if isWrap and minConstraint ~= contentConstraint
					then measureMain(node, true, height, isDefinite, innerWidth, percentHeight, minConstraint, room)
					else content
				-- With an aspect ratio and a definite height, both contributions are the width that the ratio gives
				-- (CSS Sizing 4, 4.2). The min-content size can only add to it, where the automatic minimum size of
				-- 4.3 applies: not in a scroll container, nor where the style sets a minimum.
				-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-automatic
				-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-minimum
				const ratio = style.aspectRatio
				if ratio and height and isDefinite then
					local smallest = -math.huge
					if items.minMain[index] == -math.huge and not isScrollContainer(style) then
						smallest = if constraint == -math.huge and not hasSizingKeyword
							then content
							else measureMain(
								node,
								true,
								height,
								isDefinite,
								innerWidth,
								percentHeight,
								-math.huge,
								room
							)
					end
					content = math.max(smallest, transfer(items, index, true, true, ratio, height))
					minContribution = content
				end
			end
			if not isFixed then
				size = content
				if isBaseDefinite and items.grow[index] == 0 then
					size = math.min(size, base)
				end
				if isBaseDefinite and items.shrink[index] == 0 then
					size = math.max(size, base)
				end
			end
		end
		const margin = items.marginMain[index]
		size = clamp(size, minimum, maximum) + margin
		total += size
		largest = math.max(largest, clamp(minContribution, minimum, maximum) + margin)
	end
	if not isWrap then
		return total
	end
	return if constraint == -math.huge then largest else math.max(total, largest)
end

--- Rounds to whole numbers of 1/64 px, the unit of lengths in Chrome. A line is too long for its space if the difference
--- rounds to more than 0. Less than that is what a sum of sizes loses on a trip through a 32-bit vector part, which would
--- otherwise break the line of a container that was sized to fit it. Rounding the two lengths instead of the difference
--- would not hide that: however close they are, they can round to different units.
const function toUnits(length: number): number
	return math.floor(length * 64 + 0.5)
end

--- 9.3. Main Size Determination, step 5: collects the items into lines. A line takes items in order until the next one
--- would not fit in the inner main size of the container, but always at least one item.
--- https://www.w3.org/TR/css-flexbox-1/#algo-line-break
---
--- Returns the number of lines. Without `canBreak`, every item goes in one line.
const function collectLines(items: Items, count: number, canBreak: boolean, gap: number, innerMain: number): number
	if not canBreak then
		items.lineLast[1] = count
		return 1
	end
	const marginMain, hypotheticalMain, lineLast = items.marginMain, items.hypotheticalMain, items.lineLast
	local lines = 0
	local length = 0
	for index = 1, count do
		const outer = hypotheticalMain[index] + marginMain[index]
		-- Gaps are only between items, so the first item of a line adds none.
		if index > 1 and toUnits(length + gap + outer - innerMain) > 0 then
			lines += 1
			lineLast[lines] = index - 1
			length = outer
		else
			length += if index > 1 then gap + outer else outer
		end
	end
	lines += 1
	lineLast[lines] = count
	return lines
end

--- Whether a line with every item fits in the inner main size, however long it is before the last one.
const function fitsInOneLine(items: Items, count: number, gap: number, innerMain: number): boolean
	local length = sumOfGaps(gap, count)
	for index = 1, count do
		length += items.hypotheticalMain[index] + items.marginMain[index]
	end
	return toUnits(length - innerMain) <= 0
end

-- The largest finite 32-bit number. Sizes are capped at it, so that sums of them stay numbers.
const LARGEST_SIZE = 3.4028234663852886e38

--- The length of the line from item `first` to item `last`, from the sums of `balanceLines`.
const function lineLength(sums: { number }, gap: number, first: number, last: number): number
	return sums[last] - (if first > 1 then sums[first - 1] else 0) - gap
end

--- The square of the length of the line from item `first` to item `last`, or `math.huge` if it holds more than one item
--- and is too long for `limit`.
const function lineCost(sums: { number }, gap: number, limit: number, first: number, last: number): number
	const length = lineLength(sums, gap, first, last)
	if last > first and toUnits(length - limit) > 0 then
		return math.huge
	end
	return length * length
end

--- One row of the search in `balanceLines`: the least sum for each first item from `startLow` to `startHigh`, in the
--- number of lines that `offset` stands for. The last item of the first line is one of `nonzeroEnds` from `columnLow`
--- up to before `columnHigh`, or the one end before an item of size 0 that the rule for those allows.
---
--- The largest best end among `nonzeroEnds` does not decrease as the first item moves on, because the cost of a line is
--- the square of a length that grows with its end and shrinks with its start. So the best end for the middle start
--- splits the ends in two, one part for the starts before it and one for those after. Ends before items of size 0 do
--- not keep that order, which is why they are compared on their own.
const function fillRow(
	balance: Balance,
	gap: number,
	limit: number,
	maxEnd: number,
	offset: number,
	startLow: number,
	startHigh: number,
	columnLow: number,
	columnHigh: number
)
	const sums, nonzeroEnds, previous = balance.sums, balance.nonzeroEnds, balance.previous
	const start = startLow + (startHigh - startLow) // 2

	-- The first end that leaves the line at least one item.
	local low, high = columnLow, columnHigh
	while low < high do
		const middle = (low + high) // 2
		if nonzeroEnds[middle] < start then
			low = middle + 1
		else
			high = middle
		end
	end
	const firstColumn = low

	local least = math.huge
	local bestColumn = 0
	for column = firstColumn, columnHigh - 1 do
		const last = nonzeroEnds[column]
		const cost = lineCost(sums, gap, limit, start, last)
		if cost == math.huge then
			-- No longer line fits either.
			break
		end
		const total = cost + previous[last + 1]
		-- `<=` keeps the largest end that gives the least sum, which puts the most items in the earliest lines.
		if total <= least then
			least = total
			bestColumn = column
		end
	end

	-- The one end before an item of size 0 that the rule allows: the line made as long as it fits, and as the lines after
	-- it, which need one item each, allow. An earlier end could take the item of size 0, and a later one does not fit.
	local bestEnd = if bestColumn > 0 then nonzeroEnds[bestColumn] else 0
	const zeroEnd = math.min(balance.fitEnd[start], maxEnd)
	if balance.isZero[zeroEnd + 1] then
		const total = lineCost(sums, gap, limit, start, zeroEnd) + previous[zeroEnd + 1]
		if total < least or (total == least and bestEnd < zeroEnd) then
			least = total
			bestEnd = zeroEnd
		end
	end
	balance.current[start] = least
	balance.ends[offset + start] = if bestEnd > 0 then bestEnd else start

	if start > startLow then
		const high = if bestColumn > 0 then bestColumn + 1 else columnHigh
		fillRow(balance, gap, limit, maxEnd, offset, startLow, start - 1, columnLow, high)
	end
	if start < startHigh then
		const low = if bestColumn > 0 then bestColumn else firstColumn
		fillRow(balance, gap, limit, maxEnd, offset, start + 1, startHigh, low, columnHigh)
	end
end

--- CSS Flexbox 2, 9.3. Main Size Determination, step 5, for a container that balances: collects the items into as many
--- lines as 9.3 step 5 would, with sizes below 0 taken as 0, or into `fewestLines` if that is more, but no more lines
--- than items. https://drafts.csswg.org/css-flexbox-2/#algo-line-break
---
--- CSS Flexbox 2, 9.7. Balancing Flex Items: of the ways to share the items between that many lines in order, each
--- with at least one item and none longer than `limit` unless it holds one item, this picks the one with the least sum
--- of squared differences between the lengths of the lines and the limit. An item of size 0 ends a line rather than
--- starting the next, unless that line holds one item that does not fit or no way of sharing the rest is left. Ties go to
--- the way that puts the most items in the first line, then in the second, and so on.
--- https://drafts.csswg.org/css-flexbox-2/#algo-balance
---
--- Chrome departs from the specification for items of size 0. In a row 100 wide with a gap of 10, it shares items of 70,
--- 0 and 20 as 70 | 0, 20 rather than 70, 0 | 20. It puts four items of size 0 with `flexLineCount = 2` in four lines,
--- more than wrapping or the line count asks for. Flow follows the specification, because that result contradicts
--- Chrome's own count of lines.
---
--- Each way has the same number of lines, the same sum of sizes and the same gaps, so the sum of squared differences is
--- least where the sum of squared lengths is. That needs no limit, so a limit of `math.huge` evens the lines out.
--- Numbers are 64-bit, in which sums of 32-bit sizes are exact enough that ways that balance equally compare equal and
--- the tie rule decides. Lines fit as in `collectLines`: see `toUnits`.
---
--- For each number of lines and each first item of the items left, the search tries the ends of the first line. The
--- specification notes that trying every end is too slow. `fillRow` halves the ends to try, which takes time in
--- proportion to the lines times the items times the logarithm of the items, rather than the square of the items.
---
--- The sizes of the items are in `balance.sums`, from 1 to `count`, which is at least 1. Writes the last item of each line
--- to `lineLast`, and returns the number of lines.
const function balanceLines(
	balance: Balance,
	count: number,
	gap: number,
	limit: number,
	fewestLines: number,
	lineLast: { number }
): number
	const sums, isZero, fewest, fitEnd = balance.sums, balance.isZero, balance.fewest, balance.fitEnd
	local sum = 0
	for index = 1, count do
		const size = clamp(sums[index], 0, LARGEST_SIZE)
		sum += size + gap
		sums[index] = sum
		isZero[index] = size == 0
	end

	-- The lines that 9.3 step 5 collects the items from each one on into. The first line from an earlier item ends no
	-- later than that from a later one.
	fewest[count + 1] = 0
	local stop = count + 1
	for start = count, 1, -1 do
		while stop > start + 1 and toUnits(lineLength(sums, gap, start, stop - 1) - limit) > 0 do
			stop -= 1
		end
		fewest[start] = 1 + fewest[stop]
	end
	const lineCount = math.max(fewest[1], math.min(fewestLines, count))
	if lineCount == count then
		-- One item in each line is the only way: there are as many lines as items, or no two items fit together.
		for line = 1, count do
			lineLast[line] = line
		end
		return count
	end

	-- The longest line that fits from each item. A line from a later item ends no earlier.
	local fit = 1
	for start = 1, count do
		fit = math.max(fit, start)
		while fit < count and toUnits(lineLength(sums, gap, start, fit + 1) - limit) <= 0 do
			fit += 1
		end
		fitEnd[start] = fit
	end
	const nonzeroEnds = balance.nonzeroEnds
	local ends = 0
	for last = 1, count - 1 do
		if not isZero[last + 1] then
			ends += 1
			nonzeroEnds[ends] = last
		end
	end

	-- One line holds the items from each one on, if it fits. Each row then adds a line before those.
	local previous, current = balance.previous, balance.current
	for start = 1, count do
		previous[start] = lineCost(sums, gap, limit, start, count)
	end
	-- The ends up to `maxEnd` come before this place in `nonzeroEnds`.
	local columnHigh = ends + 1
	for lines = 2, lineCount do
		-- The other lines need one item each.
		const maxEnd = count - lines + 1
		-- The items from each of the first few on need more lines than this, even collected as in 9.3 step 5.
		local firstStart = 1
		while firstStart < maxEnd and fewest[firstStart] > lines do
			current[firstStart] = math.huge
			firstStart += 1
		end
		while columnHigh > 1 and nonzeroEnds[columnHigh - 1] > maxEnd do
			columnHigh -= 1
		end
		balance.previous, balance.current = previous, current
		fillRow(balance, gap, limit, maxEnd, (lines - 2) * count, firstStart, maxEnd, 1, columnHigh)
		previous, current = current, previous
	end
	balance.previous, balance.current = previous, current

	-- The best way, line by line from the first.
	local start = 1
	for line = 1, lineCount - 1 do
		const last = balance.ends[(lineCount - line - 1) * count + start]
		lineLast[line] = last
		start = last + 1
	end
	lineLast[lineCount] = count
	return lineCount
end

--- 9.3. Main Size Determination, step 5, with `flex-wrap: balance`: see `balanceLines`. The size of an item is its outer
--- hypothetical main size. Returns the number of lines.
const function collectBalancedLines(
	items: Items,
	count: number,
	gap: number,
	limit: number,
	fewestLines: number
): number
	if count == 0 then
		items.lineLast[1] = 0
		return 1
	end
	const balance = takeBalance()
	const sums, marginMain, hypotheticalMain = balance.sums, items.marginMain, items.hypotheticalMain
	for index = 1, count do
		sums[index] = hypotheticalMain[index] + marginMain[index]
	end
	const lineCount = balanceLines(balance, count, gap, limit, fewestLines, items.lineLast)
	releaseBalance(balance, count, lineCount)
	return lineCount
end

--- `balanceLines` for sizes in an array, which must not be empty. Returns the number of items in each line.
const function balanceSizes(sizes: { read number }, limit: number, gap: number, fewestLines: number): { number }
	const balance = takeBalance()
	for index, size in sizes do
		balance.sums[index] = size
	end
	const lineLast: { number } = {}
	const lineCount = balanceLines(balance, #sizes, gap, limit, fewestLines, lineLast)
	releaseBalance(balance, #sizes, lineCount)
	const counts = table.create(lineCount, 0)
	local first = 1
	for line = 1, lineCount do
		counts[line] = lineLast[line] - first + 1
		first = lineLast[line] + 1
	end
	return counts
end

-- A limit that changes an item's size by less than this does not violate it: the two are the same but for the 32 bits
-- that some of the sizes were stored in. Browsers have no such differences, because their sizes are whole numbers of a
-- larger unit, such as 1/64 px in Chrome.
const LEAST_VIOLATION = 1 / 1024

--- 9.7. Resolving Flexible Lengths: grows or shrinks the items of a line to fill the main size of the container.
--- https://www.w3.org/TR/css-flexbox-1/#resolve-flexible-lengths
const function resolveFlexibleLengths(items: Items, first: number, last: number, gap: number, innerMain: number)
	const marginMain, baseSize, hypotheticalMain = items.marginMain, items.baseSize, items.hypotheticalMain
	const isFrozen, targetMain, violation = items.isFrozen, items.targetMain, items.violation
	const gaps = sumOfGaps(gap, last - first + 1)

	-- 1. Determine the used flex factor.
	local hypotheticalSpace = gaps
	for index = first, last do
		hypotheticalSpace += hypotheticalMain[index] + marginMain[index]
	end
	const isGrowing = hypotheticalSpace < innerMain
	const factors = if isGrowing then items.grow else items.shrink

	-- 2. Size inflexible items. 3. Calculate initial free space.
	local unfrozen = 0
	local initialFreeSpace = innerMain - gaps
	for index = first, last do
		const base, hypothetical = baseSize[index], hypotheticalMain[index]
		targetMain[index] = hypothetical
		const isInflexible = factors[index] == 0
			or (if isGrowing then base > hypothetical else base < hypothetical)
			or hypotheticalSpace == innerMain
		isFrozen[index] = isInflexible
		if isInflexible then
			initialFreeSpace -= hypothetical + marginMain[index]
		else
			unfrozen += 1
			initialFreeSpace -= base + marginMain[index]
		end
	end

	-- 4. Loop, until (a) all items are frozen.
	while unfrozen > 0 do
		-- b. Calculate the remaining free space, and the sum that each item gets a share of.
		local freeSpace = innerMain - gaps
		local factorSum, scaledSum = 0, 0
		for index = first, last do
			if isFrozen[index] then
				freeSpace -= targetMain[index] + marginMain[index]
			else
				const base = baseSize[index]
				freeSpace -= base + marginMain[index]
				factorSum += factors[index]
				scaledSum += factors[index] * (base - items.insetMain[index])
			end
		end
		if factorSum < 1 then
			const part = initialFreeSpace * factorSum
			if math.abs(part) < math.abs(freeSpace) then
				freeSpace = part
			end
		end

		-- c. Distribute free space proportional to the flex factors. d. Fix min/max violations.
		local totalViolation = 0
		for index = first, last do
			if isFrozen[index] then
				continue
			end
			const base = baseSize[index]
			local size = base
			if isGrowing then
				size += freeSpace * (factors[index] / factorSum)
			elseif scaledSum > 0 then
				size += freeSpace * (factors[index] * (base - items.insetMain[index]) / scaledSum)
			end
			const clamped = clamp(size, items.usedMinMain[index], items.maxMain[index])
			targetMain[index] = clamped
			const change = clamped - size
			const itemViolation = if math.abs(change) < LEAST_VIOLATION then 0 else change
			violation[index] = itemViolation
			totalViolation += itemViolation
		end

		-- e. Freeze over-flexed items.
		for index = first, last do
			if
				not isFrozen[index]
				and not (totalViolation > 0 and violation[index] <= 0)
				and not (totalViolation < 0 and violation[index] >= 0)
			then
				isFrozen[index] = true
				unfrozen -= 1
			end
		end
	end
end

--- Whether the height that an item gets counts as definite, so that percentages in its children may resolve against it.
--- 9.8. Definite and Indefinite Sizes: https://www.w3.org/TR/css-flexbox-1/#definite-sizes
---
--- `isLineHeightDefinite` is whether the height that items get theirs from is definite: the inner height of a column, or
--- the cross size of the line of a row, which is the inner height of a row that does not wrap.
const function isHeightDefinite(items: Items, index: number, isRow: boolean, isLineHeightDefinite: boolean): boolean
	if not isRow then
		return isLineHeightDefinite or items.isBaseDefinite[index]
	end
	if items.preferredCross[index] ~= false then
		return true
	end
	-- The line has its cross size by the time the item is laid out, so a stretched item does too: 9.4 step 11 treats
	-- every stretched size as definite. https://www.w3.org/TR/css-flexbox-1/#algo-stretch
	-- Chrome departs from that for an item with an aspect ratio. Its stretched height is definite only where the line is
	-- the definite inner height of the container, or where the line made it taller than its hypothetical cross size.
	-- WebKit and Gecko follow the specification there.
	const isStretched = items.crossSizing[index] == STRETCHED
	if isStretched and (isLineHeightDefinite or items.grewByLine[index]) then
		return true
	end
	const ratio = items.nodes[index]._style.aspectRatio
	if not ratio then
		return isStretched
	end
	-- Otherwise an item with an aspect ratio has a definite height where the ratio gives it, within its limits, as in
	-- Chrome. Where the content made it taller than that, its height is not definite, but percentages in it still resolve
	-- against the height from the ratio, as in Chrome, WebKit and Gecko: see `heightFromRatio`.
	const fromRatio = transfer(items, index, false, false, ratio, items.targetMain[index])
	return items.targetCross[index] <= clamp(fromRatio, items.minCross[index], items.maxCross[index])
end

--- 9.4. Cross Size Determination, step 7: the hypothetical cross size of each item.
--- https://www.w3.org/TR/css-flexbox-1/#algo-cross-item
---
--- `determineColumnWidths` has given the items of a column widths already, but without their heights, which the
--- specification asks for. Here items of a column are measured again with their used heights, which their widths can
--- depend on: through an aspect ratio, a measure function, or lines that wrap at that height. `lineCross` is as for
--- `determineBaseSizes`.
const function determineHypotheticalCrossSizes(
	items: Items,
	count: number,
	isRow: boolean,
	innerWidth: number?,
	percentHeight: number?,
	lineCross: number?,
	availableCross: number,
	isLineHeightDefinite: boolean
)
	for index = 1, count do
		-- A stretched item gets the cross size of the line. When that is known already, its content does not matter, but
		-- its minimum still counts where the container can grow with its content, as one with an aspect ratio can. An item
		-- that also takes part in baseline alignment, as one with a cross size of `stretch` can, needs its size for that.
		-- So does one with an aspect ratio in a row whose height is not definite: see `isHeightDefinite`.
		if
			lineCross
			and items.crossSizing[index] == STRETCHED
			and not items.alignsBaseline[index]
			and (isLineHeightDefinite or not isRow or not items.nodes[index]._style.aspectRatio)
		then
			items.targetCross[index] = math.max(items.transferredMinCross[index], items.insetCross[index])
			items.grewByLine[index] = false
			continue
		end
		items.grewByLine[index] = true
		const node = items.nodes[index]
		const style = node._style
		const ratio = style.aspectRatio
		const preferred = items.preferredCross[index]
		const main = items.targetMain[index]
		local size = 0
		-- The content may make a size from the aspect ratio larger up to the maximum of the axis itself, past a maximum
		-- that comes through the ratio, as in Chrome and Gecko.
		local grown = -math.huge
		-- An aspect ratio gives the cross size, unless the content needs more.
		-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-minimum
		-- As in Chrome and WebKit, this applies only to a size that is `auto`, or a sizing keyword that the content
		-- decides, which acts as `auto` in the block axis of a row. A percentage that acts as `auto` counts only in Gecko.
		local isContentMinimum = false
		if ratio then
			const crossStyle = if isRow then style.height else style.width
			const isContentKeywordCross = isContentKeyword(crossStyle)
			isContentMinimum = items.minCross[index] == -math.huge
				and not isScrollContainer(style)
				and (crossStyle == AUTO or isContentKeywordCross)
			-- A sizing keyword in the width of an item with a height of `auto` asks for the size that its content has
			-- without a height, within the limits that come through the ratio (4.4). `determineColumnWidths` has found
			-- that. As in Chrome and the specification, a maximum that comes through the ratio also counts beside a
			-- maximum width, where WebKit and Gecko drop it. With any other height that does not resolve, Flow follows
			-- Chrome and Gecko, which use the rule for `auto` widths. WebKit does not.
			-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-size-transfers
			if isContentMinimum and isContentKeywordCross and style.height == AUTO then
				grown = items.targetCross[index]
				isContentMinimum = false
			end
		end
		if preferred then
			size = preferred
		elseif ratio then
			size = transfer(items, index, not isRow, false, ratio, main)
		end
		if not preferred and (isContentMinimum or not ratio) then
			const room = crossRoom(
				items,
				index,
				items.crossSizing[index],
				availableCross,
				items.transferredMinCross[index],
				items.transferredMaxCross[index]
			)
			-- With its size styles, an item with an aspect ratio stretches its own items into the height that the ratio
			-- gives, and the content of those does not count, as in Chrome and Gecko.
			const content = if isRow
				then Dispatch.compute(
					node,
					"measureHeight",
					ratio == nil,
					main,
					nil,
					true,
					innerWidth,
					percentHeight,
					main,
					room
				).y
				else Dispatch.compute(
					node,
					"measureWidth",
					true,
					nil,
					main,
					isHeightDefinite(items, index, false, isLineHeightDefinite),
					innerWidth,
					percentHeight,
					if ratio then -math.huge else room,
					main
				).x
			if ratio then
				grown = math.min(content, items.maxCross[index])
			else
				size = content
			end
		end
		items.targetCross[index] = math.max(
			clamp(size, items.transferredMinCross[index], items.transferredMaxCross[index]),
			grown,
			items.insetCross[index]
		)
	end
end

--- The first baseline of an item, from the top of its border box, as `Dispatch.compute` gave it for an item of the given
--- height.
---
--- The baseline of a scroll container is clamped to its border box. Overflow that is hidden or scrolls on either axis
--- makes one, because visible overflow on the other axis then computes to auto.
--- https://www.w3.org/TR/css-align-3/#baseline-export
const function itemBaseline(node: Node, baseline: number, height: number): number
	const style = node._style
	const x, y = style.overflowX, style.overflowY
	if x == "hidden" or x == "scroll" or y == "hidden" or y == "scroll" then
		return clamp(baseline, 0, height)
	end
	return baseline
end

--- 9.4. Cross Size Determination, step 8, first part: the baselines of the items that take part in baseline alignment,
--- from the cross-start edge of the axis, top or left, to the baseline. https://www.w3.org/TR/css-flexbox-1/#algo-cross-line
---
--- In a row, items are found at their hypothetical cross sizes. Those are already the used ones, unless a height of
--- `stretch` stretches the item, which `determineUsedCrossSizes` deals with. In a full layout, the items are laid out
--- at those sizes, which step 11 asks for again. Otherwise they are only measured, so that nothing is written. Measuring
--- is not enough in a full layout: the container would ask each item for the same thing twice. `innerWidth` and
--- `percentHeight` are as for the final layout of the items.
---
--- The specification collects only items whose inline axis is parallel to the main axis, which leaves out the items of a
--- column. Chrome, WebKit and Gecko line those up as well, by baselines synthesized from their border boxes: on the left,
--- because the alphabetic baseline of vertical text is on that side, as a vertical writing mode is assumed for a
--- horizontal box. Flow does the same. https://www.w3.org/TR/css-align-3/#baseline-export
const function findBaselines(
	items: Items,
	line: number,
	first: number,
	last: number,
	isRow: boolean,
	isLayout: boolean,
	innerWidth: number?,
	percentHeight: number?
)
	local participants = 0
	for index = first, last do
		if items.alignsBaseline[index] then
			participants += 1
		end
	end
	local before, after = -math.huge, -math.huge
	if participants == 0 then
		items.lineBeforeBaseline[line], items.lineAfterBaseline[line] = before, after
		return
	end
	for index = first, last do
		if not items.alignsBaseline[index] then
			continue
		end
		-- One item alone in a row is put at the cross-start of the line, which a baseline of 0 does, unless it is
		-- stretched later. `determineUsedCrossSizes` then moves it by how far its baseline moves.
		local baseline = 0
		if not isRow then
			baseline = items.marginStart[index].x
		elseif participants > 1 or items.crossSizing[index] == STRETCHED then
			const node = items.nodes[index]
			const width, height = items.targetMain[index], items.targetCross[index]
			const result = Dispatch.compute(
				node,
				if isLayout then "layout" else "measureBaseline",
				true,
				width,
				height,
				-- A height that is stretched later is not definite yet. One from an aspect ratio is definite, but need
				-- not be passed as such: see `heightFromRatio`.
				items.preferredCross[index] ~= false,
				innerWidth,
				percentHeight,
				width,
				height
			)
			baseline = itemBaseline(node, result.z, result.y) + items.marginStart[index].y
		end
		items.baseline[index] = baseline
		before = math.max(before, baseline)
		after = math.max(after, items.targetCross[index] + items.marginCross[index] - baseline)
	end
	items.lineBeforeBaseline[line], items.lineAfterBaseline[line] = before, after
end

--- 9.4. Cross Size Determination, step 8: the cross size of a line that fits its items. `withBaselines` asks for the
--- items that take part in baseline alignment to share their baseline. Then they need room before it for the one that
--- reaches furthest before it, and room after it for the one that reaches furthest after it.
--- https://www.w3.org/TR/css-flexbox-1/#algo-cross-line
---
--- 9.9.2 sizes a column from the contributions of its items alone, without their baselines, and so do Chrome, WebKit and
--- Gecko where the column does not wrap, and for the min-content width of one that does.
--- https://www.w3.org/TR/css-flexbox-1/#intrinsic-cross-sizes
const function largestCrossSize(items: Items, first: number, last: number, withBaselines: boolean): number
	local largest, above, below = 0, -math.huge, -math.huge
	for index = first, last do
		const outer = items.targetCross[index] + items.marginCross[index]
		if withBaselines and items.alignsBaseline[index] then
			const baseline = items.baseline[index]
			above = math.max(above, baseline)
			below = math.max(below, outer - baseline)
		else
			largest = math.max(largest, outer)
		end
	end
	return math.max(largest, above + below)
end

--- 9.4. Cross Size Determination, step 9: with `align-content: stretch`, lines share the cross space that they leave, so
--- that they fill the container. `normal` behaves as `stretch` in a flex container.
--- https://www.w3.org/TR/css-flexbox-1/#algo-line-stretch
--- https://www.w3.org/TR/css-align-3/#distribution-flex
---
--- The specification stretches lines only in a container whose cross size is definite. Chrome, WebKit and Gecko also
--- stretch them to the cross size that the container gets from its content and its limits, such as its minimum height, and
--- so does Flow.
const function stretchLines(items: Items, lineCount: number, container: Style, gap: number, innerCross: number)
	const keyword = KEYWORDS[container.container.alignContent]
	if keyword ~= "stretch" and keyword ~= "normal" then
		return
	end
	const lineCross = items.lineCross
	local total = sumOfGaps(gap, lineCount)
	for line = 1, lineCount do
		total += lineCross[line]
	end
	if total < innerCross then
		const share = (innerCross - total) / lineCount
		for line = 1, lineCount do
			lineCross[line] += share
		end
	end
end

--- The width that an item of a column stretches to in a column that does not wrap. Limits of its height pass through an
--- aspect ratio to the limits that its width does not have itself, and so can make the item narrower or wider than the
--- line. They do so also where the item has a height of its own. WebKit and Gecko do this. Chrome 156 does not.
--- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-size-transfers
---
--- A minimum height counts whatever height the item ends up with, as in Gecko. Where the item is taller, WebKit passes the
--- height that it has through the ratio instead.
---
--- Where the width has a limit of its own, one of the same kind that comes through the ratio does not count, as in the
--- specification, Chrome and WebKit. In Gecko the stricter one applies.
const function stretchedWidth(items: Items, index: number, ratio: number, room: number, percentHeight: number?): number
	local minimum, maximum = items.minCross[index], items.maxCross[index]
	const minHeight, maxHeight, inset = items.minMain[index], items.maxMain[index], items.insetMain[index]
	-- A percentage that does not resolve is a minimum of 0, but not a definite one, and only those pass through.
	const isMinimumDefinite = Length.resolve(items.nodes[index]._style.minHeight, percentHeight) ~= nil
	-- As for the height itself, a minimum wins over a maximum, and the padding and border over both.
	if minimum == -math.huge and isMinimumDefinite then
		minimum = math.min(transfer(items, index, true, false, ratio, math.max(minHeight, inset)), maximum)
	end
	if maximum == math.huge and maxHeight ~= math.huge then
		maximum = transfer(items, index, true, false, ratio, math.max(maxHeight, minHeight, inset))
	end
	return clamp(room, minimum, maximum)
end

--- 9.4. Cross Size Determination, step 11: the used cross size of each item. Stretched items fill their line.
--- https://www.w3.org/TR/css-flexbox-1/#algo-stretch
---
--- The other items keep their hypothetical cross size, as in WebKit and Gecko. In a column that wraps, Chrome 156 fits an
--- item whose content decides its width into its line instead, which can be wider than the room it was measured in.
---
--- An item of a row can be stretched by a height of `stretch` and still take part in baseline alignment. Chrome,
--- WebKit and Gecko then place it by its baseline at the stretched height, which is definite, also where it is alone in
--- its line. As in Chrome, that includes a height that does not change, and the line keeps the cross size that the
--- hypothetical height gave. `parentWidth` and `isLineHeightDefinite` are as for the final layout of the items, which
--- gives the same baseline.
const function determineUsedCrossSizes(
	items: Items,
	first: number,
	last: number,
	isRow: boolean,
	isWrap: boolean,
	lineCross: number,
	parentWidth: number?,
	percentHeight: number?,
	isLineHeightDefinite: boolean
)
	for index = first, last do
		if items.crossSizing[index] ~= STRETCHED then
			continue
		end
		const room = lineCross - items.marginCross[index]
		const style = items.nodes[index]._style
		const ratio = style.aspectRatio
		-- In a column that wraps, only WebKit passes a maximum height through, and a line is never narrower than a minimum
		-- that passes through. In a row, only WebKit passes limits of the width through. With a width of `stretch`, Flow
		-- gives the item the width of the line, as Chrome does. WebKit and Gecko pass the limits through there too.
		const cross = math.max(
			if ratio
					and not isRow
					and not isWrap
					and style.width == AUTO
				then stretchedWidth(items, index, ratio, room, percentHeight)
				else clamp(room, items.minCross[index], items.maxCross[index]),
			items.insetCross[index]
		)
		items.grewByLine[index] = items.grewByLine[index] and cross > items.targetCross[index]
		if isRow and items.alignsBaseline[index] then
			const node = items.nodes[index]
			const width = items.targetMain[index]
			const result = Dispatch.compute(
				node,
				"measureBaseline",
				true,
				width,
				cross,
				isHeightDefinite(items, index, true, isLineHeightDefinite),
				parentWidth,
				percentHeight,
				width,
				cross
			)
			items.baseline[index] = itemBaseline(node, result.z, result.y) + items.marginStart[index].y
		end
		items.targetCross[index] = cross
	end
end

--- 9.5. Main-Axis Alignment, step 12: distributes the free space of a line.
--- https://www.w3.org/TR/css-flexbox-1/#algo-main-align
---
--- Returns the space before the first item, in the order in which they are placed, and the space between two items.
const function alignMainAxis(
	items: Items,
	first: number,
	last: number,
	container: Style,
	isRow: boolean,
	isReverse: boolean,
	gap: number,
	innerMain: number
): (number, number)
	const count = last - first + 1
	local freeSpace = innerMain - sumOfGaps(gap, count)
	local autoMargins = 0
	for index = first, last do
		freeSpace -= items.targetMain[index] + items.marginMain[index]
		const auto = items.autoMargins[index]
		if bit32.btest(auto, MAIN_START) then
			autoMargins += 1
		end
		if bit32.btest(auto, MAIN_END) then
			autoMargins += 1
		end
	end

	-- Auto margins share the free space, and leave none to `justify-content`. Negative free space gives them nothing.
	if freeSpace > 0 and autoMargins > 0 then
		const share = freeSpace / autoMargins
		const margin = if isRow then vector.create(share, 0) else vector.create(0, share)
		for index = first, last do
			const auto = items.autoMargins[index]
			if bit32.btest(auto, MAIN_START) then
				items.marginStart[index] += margin
				items.marginMain[index] += share
			end
			if bit32.btest(auto, MAIN_END) then
				items.marginEnd[index] += margin
				items.marginMain[index] += share
			end
		end
		return 0, gap
	end

	-- In the main axis, `normal` and `stretch` behave as `flex-start`.
	-- https://www.w3.org/TR/css-align-3/#distribution-flex
	local keyword, isSafe = KEYWORDS[container.container.justifyContent], IS_SAFE[container.container.justifyContent]
	if freeSpace > 0 and count > 1 then
		if keyword == "space-between" then
			return 0, gap + freeSpace / (count - 1)
		elseif keyword == "space-around" then
			return freeSpace / count / 2, gap + freeSpace / count
		elseif keyword == "space-evenly" then
			return freeSpace / (count + 1), gap + freeSpace / (count + 1)
		end
	elseif keyword == "space-around" or keyword == "space-evenly" then
		-- Without space to distribute between items, these act as `safe center`, as in Chrome and Gecko. WebKit puts items
		-- that do not fit at the main-start, also where the flex direction is reversed.
		-- https://www.w3.org/TR/css-align-3/#distribution-values
		keyword, isSafe = "center", true
	end
	-- `space-between` acts as `flex-start` then, which can overflow the start of a reversed container, as in Chrome, WebKit
	-- and Gecko. The specification makes that fallback safe too.
	if isSafe and freeSpace < 0 then
		keyword = "start"
	end
	if keyword == "center" then
		return freeSpace / 2, gap
	elseif keyword == "end" or (keyword == "flex-end" and not isReverse) then
		return freeSpace, gap
	elseif keyword ~= "start" and keyword ~= "flex-end" and isReverse then
		return freeSpace, gap
	end
	return 0, gap
end

--- 9.6. Cross-Axis Alignment, steps 13 and 14: gives auto margins their size, and aligns the other items in their line.
--- https://www.w3.org/TR/css-flexbox-1/#algo-cross-margins
--- https://www.w3.org/TR/css-flexbox-1/#algo-cross-align
---
--- `wrap-reverse` swaps the cross-start and cross-end of the container, and so the sides that `flex-start` and `flex-end`
--- stand for, but not those of `start` and `end`. https://www.w3.org/TR/css-flexbox-1/#flex-wrap-property
const function alignCrossAxis(
	items: Items,
	line: number,
	first: number,
	last: number,
	container: Style,
	isRow: boolean,
	isWrapReverse: boolean,
	lineCross: number
)
	-- The cross axis of a column runs from right to left in a right-to-left container.
	const isFlipped = not isRow and container.direction == "rtl"
	-- `baseline` lines up the baselines of the items that take part, and puts the item that reaches furthest from the
	-- baseline towards the cross-start against the cross-start of the line. That is the bottom or the right where
	-- `wrap-reverse` or a right-to-left column puts it there, but not both.
	-- https://www.w3.org/TR/css-flexbox-1/#valdef-align-items-baseline
	-- Chrome measures how far the items reach with their hypothetical cross sizes, which differ from the used ones where a
	-- height of `stretch` stretches an item.
	const before, after = items.lineBeforeBaseline[line], items.lineAfterBaseline[line]
	const isBaselineAtEnd = isWrapReverse ~= isFlipped
	for index = first, last do
		const freeSpace = lineCross - items.targetCross[index] - items.marginCross[index]
		const auto = items.autoMargins[index]
		items.offsetCross[index] = 0
		if bit32.btest(auto, CROSS_BOTH) then
			-- Step 13 of the specification makes the margin on the other side negative when the item overflows its
			-- line. Chrome, WebKit and Gecko keep auto margins at 0 then, and put the item at the start: in a
			-- right-to-left column, that is the right, as inline-start is there.
			const room = math.max(freeSpace, 0)
			items.offsetCross[index] = if isFlipped then freeSpace - room else 0
			const share = if bit32.band(auto, CROSS_BOTH) == CROSS_BOTH then room / 2 else room
			const margin = if isRow then vector.create(0, share) else vector.create(share, 0)
			if bit32.btest(auto, CROSS_START) then
				items.marginStart[index] += margin
			end
			if bit32.btest(auto, CROSS_END) then
				items.marginEnd[index] += margin
			end
			continue
		end

		const style = items.nodes[index]._style
		local keyword, isSafe = alignmentOf(style, container)
		if items.alignsBaseline[index] then
			const baseline = items.baseline[index]
			items.offsetCross[index] = if isBaselineAtEnd then lineCross - after - baseline else before - baseline
			continue
		end
		if isSafe and freeSpace < 0 then
			keyword = "start"
		end
		local isEnd = keyword == "end" or keyword == "flex-end" or keyword == "self-end"
		if
			isWrapReverse
			and keyword ~= "start"
			and keyword ~= "end"
			and keyword ~= "self-start"
			and keyword ~= "self-end"
		then
			isEnd = not isEnd
		elseif keyword == "self-start" or keyword == "self-end" then
			-- These follow the direction of the item, which only matters where the cross axis is horizontal.
			-- https://www.w3.org/TR/css-align-3/#positional-values
			isEnd = isEnd ~= (not isRow and style.direction ~= container.direction)
		end
		if keyword == "center" then
			items.offsetCross[index] = freeSpace / 2
		elseif isEnd ~= isFlipped then
			items.offsetCross[index] = freeSpace
		end
	end
end

--- 9.6. Cross-Axis Alignment, step 16: aligns the lines in the container per `align-content`, and gives each its start.
--- https://www.w3.org/TR/css-flexbox-1/#algo-line-align
--- https://www.w3.org/TR/css-flexbox-1/#align-content-property
---
--- A container that does not wrap has one line, which starts at the start of the content box, whatever `align-content`
--- says. `wrap-reverse` puts the first line at the cross-end.
const function alignLines(
	items: Items,
	lineCount: number,
	container: Style,
	isWrap: boolean,
	isWrapReverse: boolean,
	gap: number,
	innerCross: number
)
	const lineCross, lineStart = items.lineCross, items.lineStart
	if not isWrap then
		lineStart[1] = 0
		return
	end
	local freeSpace = innerCross - sumOfGaps(gap, lineCount)
	for line = 1, lineCount do
		freeSpace -= lineCross[line]
	end

	-- The space before the line nearest the cross-start edge, and the space between two lines.
	local before, between = 0, gap
	const value = container.container.alignContent
	local keyword, isSafe = KEYWORDS[value], IS_SAFE[value]
	if freeSpace > 0 and lineCount > 1 and keyword == "space-between" then
		between += freeSpace / (lineCount - 1)
	elseif freeSpace > 0 and lineCount > 1 and keyword == "space-around" then
		before, between = freeSpace / lineCount / 2, between + freeSpace / lineCount
	elseif freeSpace > 0 and lineCount > 1 and keyword == "space-evenly" then
		before, between = freeSpace / (lineCount + 1), between + freeSpace / (lineCount + 1)
	else
		-- Without space to distribute between lines, these act as `safe center`, `space-between` as
		-- `safe flex-start`, and `stretch` as `flex-start`. https://www.w3.org/TR/css-align-3/#distribution-values
		-- Chrome 156 and WebKit let `space-between` overflow at the end instead. Flow follows the specification and
		-- Gecko, which keep the start of the content reachable.
		if keyword == "space-around" or keyword == "space-evenly" then
			keyword, isSafe = "center", true
		elseif keyword == "space-between" then
			keyword, isSafe = "flex-start", true
		elseif keyword == "stretch" or keyword == "normal" then
			keyword = "flex-start"
		end
		if isSafe and freeSpace < 0 then
			keyword = "start"
		end
		if keyword == "center" then
			before = freeSpace / 2
		elseif
			keyword == "end"
			or (keyword == "flex-end" and not isWrapReverse)
			or (keyword == "flex-start" and isWrapReverse)
		then
			before = freeSpace
		end
	end

	local start = before
	for step = 1, lineCount do
		const line = if isWrapReverse then lineCount + 1 - step else step
		lineStart[line] = start
		start += lineCross[line] + between
	end
end

--- How far `position = "relative"` moves a box from where it would be. When both sides of an axis are set, the one where
--- lines start wins. https://www.w3.org/TR/css-position-3/#relpos-insets
const function relativeOffset(style: Style, isRtl: boolean, innerWidth: number, percentHeight: number?): vector
	const left, right = Length.resolve(style.left, innerWidth), Length.resolve(style.right, innerWidth)
	const x = if left and not (isRtl and right) then left else -(right or 0)
	const y = Length.resolve(style.top, percentHeight) or -(Length.resolve(style.bottom, percentHeight) or 0)
	return vector.create(x, y)
end

--- The end of step 11 and of the algorithm: lays out the items of a line at their final sizes, and places them.
--- https://www.w3.org/TR/css-flexbox-1/#algo-stretch
---
--- `mainEdge` is the edge of the content box that the first item is placed from, and `lineCross` the start of the line in
--- the cross axis. Both are measured from the corner of the container, as positions are.
const function layOutItems(
	items: Items,
	first: number,
	last: number,
	container: Style,
	isRow: boolean,
	isReverse: boolean,
	isLineHeightDefinite: boolean,
	parentWidth: number?,
	innerWidth: number,
	percentHeight: number?,
	mainEdge: number,
	before: number,
	between: number,
	lineCross: number
)
	const isRtl = container.direction == "rtl"
	-- A row in a right-to-left container starts at the right.
	const isFromRight = isRow and isRtl
	local main = if isFromRight then mainEdge - before else mainEdge + before
	for step = 0, last - first do
		const index = if isReverse then last - step else first + step
		const node = items.nodes[index]
		const targetMain, targetCross = items.targetMain[index], items.targetCross[index]
		const width = if isRow then targetMain else targetCross
		const height = if isRow then targetCross else targetMain
		Dispatch.compute(
			node,
			"layout",
			true,
			width,
			height,
			isHeightDefinite(items, index, isRow, isLineHeightDefinite),
			parentWidth,
			percentHeight,
			width,
			height
		)

		const outerMain = targetMain + items.marginMain[index]
		if isFromRight then
			main -= outerMain
		end
		const marginStart = items.marginStart[index]
		const cross = lineCross + items.offsetCross[index]
		local position = marginStart + (if isRow then vector.create(main, cross) else vector.create(cross, main))
		main += if isFromRight then -between else outerMain + between
		const style = node._style
		if style.position == "relative" then
			position += relativeOffset(style, isRtl, innerWidth, percentHeight)
		end
		node._position = position
		node._marginStart = marginStart
		node._marginEnd = items.marginEnd[index]
	end
end

--- 8.5. Flex Container Baselines: the first baseline of the container, from the top of its border box. It comes from the
--- startmost line, at the top of a row or the inline-start of a column: the first line, or the last with `wrap-reverse`.
--- In a row, it is the baseline that the items of that line which take part in baseline alignment share.
--- Otherwise it is that of the startmost item: the one at the top of a column, or at the inline-start of a row. That is
--- the last item of the line where `flexDirection` is reversed, and the first otherwise. An item without a baseline has
--- one at the bottom of its border box. A container without items has none either, which it reports in the same way.
--- https://www.w3.org/TR/css-flexbox-1/#flex-baselines
---
--- Relative offsets move boxes after layout, so they leave the baseline where it was.
---
--- After a full layout, the items have their baselines stored. Otherwise the item is measured, with the parameters that
--- its full layout would have, and `innerWidth` and `percentHeight` are as for that layout.
const function firstBaseline(
	items: Items,
	count: number,
	lineCount: number,
	isRow: boolean,
	isReverse: boolean,
	isWrapReverse: boolean,
	isLaidOut: boolean,
	isLineHeightDefinite: boolean,
	contentTop: number,
	innerWidth: number?,
	percentHeight: number?,
	height: number
): number
	if count == 0 then
		return height
	end
	const line = if isWrapReverse then lineCount else 1
	const first = if line == 1 then 1 else items.lineLast[line - 1] + 1
	const last = items.lineLast[line]
	local chosen = if isReverse then last else first
	local top = contentTop + items.lineBefore[line]
	if isRow then
		for index = first, last do
			if items.alignsBaseline[index] then
				chosen = index
				break
			end
		end
		top = contentTop + items.lineStart[line] + items.offsetCross[chosen]
	end
	top += items.marginStart[chosen].y

	const node = items.nodes[chosen]
	if isLaidOut then
		return top + itemBaseline(node, node._baseline, node._size.y)
	end
	const targetMain, targetCross = items.targetMain[chosen], items.targetCross[chosen]
	const width = if isRow then targetMain else targetCross
	const itemHeight = if isRow then targetCross else targetMain
	const result = Dispatch.compute(
		node,
		"measureBaseline",
		true,
		width,
		itemHeight,
		isHeightDefinite(items, chosen, isRow, isLineHeightDefinite),
		innerWidth,
		percentHeight,
		width,
		itemHeight
	)
	return top + itemBaseline(node, result.z, result.y)
end

--- Whether a scroll container is scrolled from its right edge, and whether from its bottom edge: from the main-start and
--- the cross-start, where its content starts. `wrap-reverse` swaps the cross-start and the cross-end.
--- https://www.w3.org/TR/css-overflow-3/#scroll-origin https://www.w3.org/TR/css-flexbox-1/#flex-wrap-property
const function originOf(isRow: boolean, isReverse: boolean, isWrapReverse: boolean, isRtl: boolean): (boolean, boolean)
	const isMainFromEnd = isReverse ~= (isRow and isRtl)
	if isRow then
		return isMainFromEnd, isWrapReverse
	end
	return isWrapReverse ~= isRtl, isMainFromEnd
end

--- The area that the items and their own overflow cover, for `_overflowStart` and `_overflowEnd`, and the one that their
--- margin areas cover, for `_marginAreaStart` and `_marginAreaEnd`.
--- https://www.w3.org/TR/css-overflow-3/#scrollable
---
--- CSS Overflow 3 counts the margin areas in every box, also in the overflow that the box adds to the boxes around it.
--- Chrome 156 and WebKit count them only in scroll containers. Gecko counts them in the scroll size of every box, but not
--- in that of the boxes around it. Flow does the same. Two things count only in scroll containers: an empty item, and the
--- padding after the items, which Gecko counts in every box.
---
--- `origin` is the corner inside the border and scrollbars, and `clientSize` the size of the area from there.
const function scrollableOverflow(
	items: Items,
	count: number,
	container: Style,
	isRow: boolean,
	isReverse: boolean,
	isWrapReverse: boolean,
	origin: vector,
	clientSize: vector,
	paddingStart: vector,
	paddingEnd: vector,
	innerWidth: number,
	percentHeight: number?
): (vector, vector, vector, vector)
	const isScroller = isScrollContainer(container)
	const isRtl = container.direction == "rtl"
	const isFromRight, isFromBottom = originOf(isRow, isReverse, isWrapReverse, isRtl)
	local overflowStart: vector, overflowEnd: vector = vector.zero, vector.zero
	if isRtl then
		overflowEnd = vector.create(clientSize.x, overflowEnd.y)
	end
	local areaStart: vector, areaEnd: vector = vector.zero, vector.zero
	for index = 1, count do
		const node = items.nodes[index]
		const style = node._style
		const position, size = node._position - origin, node._size
		local itemStart: vector, itemEnd: vector = vector.zero, size
		if not isScrollContainer(style) then
			-- What sticks out of the item counts too, except on an axis that the item clips.
			const visible = vector.create(
				if style.overflowX == "visible" then 1 else 0,
				if style.overflowY == "visible" then 1 else 0
			)
			itemStart = vector.min((node._overflowStart + node._borderStart) * visible, vector.zero)
			itemEnd = vector.max((node._overflowEnd + node._borderStart) * visible, size)
		end
		-- An area with a width or height of zero does not count, and in a scroll container neither does one that is
		-- entirely before the corner that the container is scrolled from.
		if itemEnd.x > itemStart.x and itemEnd.y > itemStart.y then
			itemStart += position
			itemEnd += position
			const isBeforeCorner = isScroller
				and (
					(if isFromRight then itemStart.x >= clientSize.x else itemEnd.x <= 0)
					or (if isFromBottom then itemStart.y >= clientSize.y else itemEnd.y <= 0)
				)
			if not isBeforeCorner then
				overflowStart = vector.min(overflowStart, itemStart)
				overflowEnd = vector.max(overflowEnd, itemEnd)
			end
		end
		const marginStart, marginEnd = items.marginStart[index], items.marginEnd[index]
		local before, after = marginStart, marginEnd
		if
			not isScroller
			and marginStart == vector.zero
			and marginEnd == vector.zero
			and style.position ~= "relative"
		then
			-- The margin area is the border box, which counts already.
			continue
		elseif isScroller then
			-- The margin of an item and the padding after it can be scrolled to as well. Here even an empty item counts,
			-- as in Chrome and WebKit, though not in Gecko.
			const outerStart, outerEnd = paddingStart + marginStart, paddingEnd + marginEnd
			before = vector.create(if isFromRight then outerStart.x else 0, if isFromBottom then outerStart.y else 0)
			after = vector.create(if isFromRight then 0 else outerEnd.x, if isFromBottom then 0 else outerEnd.y)
		else
			const area = size + marginStart + marginEnd
			if area.x <= 0 or area.y <= 0 then
				continue
			end
		end
		-- A relative offset moves the box, but its margin area also counts where it was: that is all that the browsers
		-- count of an empty item, and they agree on it for offsets towards the start. Gecko counts it in both places. The
		-- padding comes only after the place where the item was.
		local static = position
		if style.position == "relative" then
			static -= relativeOffset(style, isRtl, innerWidth, percentHeight)
			if size.x > 0 and size.y > 0 then
				areaStart = vector.min(areaStart, position - marginStart)
				areaEnd = vector.max(areaEnd, position + size + marginEnd)
			end
		end
		areaStart = vector.min(areaStart, static - before)
		areaEnd = vector.max(areaEnd, static + size + after)
	end
	if isScroller then
		-- Where the margin areas and the container together have a width or height of zero, the margin areas do not
		-- count, as in WebKit. In Chrome they do if the boxes of the items cover an area.
		const coveredWidth = if isFromRight then clientSize.x - areaStart.x else math.max(areaEnd.x, clientSize.x)
		const coveredHeight = if isFromBottom then clientSize.y - areaStart.y else math.max(areaEnd.y, clientSize.y)
		if coveredWidth <= 0 or coveredHeight <= 0 then
			areaStart, areaEnd = vector.zero, vector.zero
		end
		-- No one can scroll past the corner, so what lies beyond it does not count.
		overflowStart =
			vector.create(if isFromRight then overflowStart.x else 0, if isFromBottom then overflowStart.y else 0)
		overflowEnd = vector.create(
			if isFromRight then math.min(overflowEnd.x, clientSize.x) else overflowEnd.x,
			if isFromBottom then math.min(overflowEnd.y, clientSize.y) else overflowEnd.y
		)
	end
	return overflowStart, overflowEnd, areaStart, areaEnd
end

--- Lays out the children with `display = "none"`, so that their caches and those of their descendants are cleared like all
--- others. Out-of-flow children are left to their containing block: see `outOfFlow.luau`.
const function layOutHidden(container: Node)
	for _, node in container._children do
		if node._style.display == "none" then
			Dispatch.compute(node, "layout", true, nil, nil, true, nil, nil, math.huge, math.huge)
		end
	end
end

--- See `Contract.Algorithm`.
const function flexbox(
	node: Node,
	request: Contract.Request,
	ignoreSizeStyles: boolean,
	knownWidth: number?,
	knownHeight: number?,
	isKnownHeightDefinite: boolean,
	parentWidth: number?,
	parentHeight: number?,
	availableWidth: number,
	availableHeight: number
): vector
	const style = node._style
	const direction = style.container.flexDirection
	const isRow = direction == "row" or direction == "row-reverse"
	const isReverse = direction == "row-reverse" or direction == "column-reverse"
	const isRtl = style.direction == "rtl"

	const paddingStart = Length.resolvePair(style.paddingLeft, style.paddingTop, parentWidth)
	const paddingEnd = Length.resolvePair(style.paddingRight, style.paddingBottom, parentWidth)
	const borderStart, borderEnd = style.borderStart, style.borderEnd
	const paddingBorder = paddingStart + paddingEnd + (borderStart + borderEnd)

	-- The sizes that are known before looking at the items. A box is never smaller than its padding and border.
	local width, height = knownWidth, knownHeight
	local hasDefiniteHeight = knownHeight ~= nil and isKnownHeightDefinite
	-- Whether the content can make the node taller than `height`.
	local growsWithContent = false
	local minimum, maximum = paddingBorder, vector.create(math.huge, math.huge)
	if not ignoreSizeStyles then
		const sizingInset = if style.boxSizing == "content-box" then paddingBorder else vector.zero
		const styleWidth = Length.resolve(style.width, parentWidth)
		const styleHeight = Length.resolve(style.height, parentHeight)
		const minWidth, minHeight =
			Length.resolve(style.minWidth, parentWidth), Length.resolve(style.minHeight, parentHeight)
		const maxWidth, maxHeight =
			Length.resolve(style.maxWidth, parentWidth), Length.resolve(style.maxHeight, parentHeight)
		minimum = vector.max(minimum, vector.create(minWidth or 0, minHeight or 0) + sizingInset)
		-- The minimum wins where the two contradict each other.
		maximum = vector.max(vector.create(maxWidth or math.huge, maxHeight or math.huge) + sizingInset, minimum)
		-- A maximum that is not above the minimum leaves only one size. Chrome, WebKit and Gecko do not count a height
		-- decided that way as definite, so percentages in the items do not resolve against it. With an aspect ratio, it
		-- limits the width instead, and the ratio then gives a definite height, below.
		if not width then
			width = if styleWidth
				then styleWidth + sizingInset.x
				elseif minWidth and maxWidth and maxWidth <= minWidth then minimum.x
				else nil
		end
		if not knownHeight then
			hasDefiniteHeight = styleHeight ~= nil
			height = if styleHeight
				then styleHeight + sizingInset.y
				elseif minHeight and maxHeight and maxHeight <= minHeight then minimum.y
				else nil
		end

		-- CSS Sizing 4, 4.2. Effects on Automatic Sizes: an axis without a size of its own gets one from the other through
		-- the aspect ratio, from a size within its limits. Where neither has one, the width comes from the content, within
		-- the limits that pass to it from the height, which apply before its own (4.4).
		-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-automatic
		-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-size-transfers
		--
		-- 4.3. Automatic Content-based Minimum Sizes: unless the style sets a minimum, or the content can be scrolled, the
		-- content can make the box larger than the aspect ratio does, on the ratio-dependent axis. A width of its own
		-- leaves none (4.2). Items see the height from the aspect ratio.
		-- https://www.w3.org/TR/css-sizing-4/#aspect-ratio-minimum
		-- As in `leaf.luau`, Chrome 156 takes the width to be ratio-dependent wherever the height is definite, and
		-- widens it. Flow follows the specification, so that a box keeps its own width. The guard is on any known
		-- width, also one from the parent, because a known size is the size the node gets.
		if const ratio = style.aspectRatio then
			const canGrow = not isScrollContainer(style)
			if height and hasDefiniteHeight then
				local decided = width or (clamp(height, minimum.y, maximum.y) - sizingInset.y) * ratio + sizingInset.x
				if canGrow and style.minWidth == AUTO and not width then
					const content = Dispatch.compute(
						node,
						"measureWidth",
						true,
						nil,
						clamp(height, minimum.y, maximum.y),
						true,
						parentWidth,
						parentHeight,
						-math.huge,
						availableHeight
					).x
					decided = math.max(decided, math.min(content, maximum.x))
				end
				width = decided
			elseif not knownHeight then
				local decided: number
				if const known = width then
					decided = known
				else
					const lowest = (minimum.y - sizingInset.y) * ratio + sizingInset.x
					const highest = (maximum.y - sizingInset.y) * ratio + sizingInset.x
					const room = clamp(clamp(availableWidth, lowest, highest), minimum.x, maximum.x)
					const content = Dispatch.compute(
						node,
						"measureWidth",
						true,
						nil,
						nil,
						true,
						parentWidth,
						parentHeight,
						if math.isfinite(availableWidth) then room else availableWidth,
						availableHeight
					).x
					decided = clamp(content, lowest, highest)
				end
				width = decided
				height = (clamp(decided, minimum.x, maximum.x) - sizingInset.x) / ratio + sizingInset.y
				hasDefiniteHeight = true
				const heightStyle = style.height
				growsWithContent = canGrow
					and style.minHeight == AUTO
					and (heightStyle == AUTO or isContentKeyword(heightStyle))
			end
		end
	end
	if width then
		width = clamp(width, minimum.x, maximum.x)
	end
	if height then
		height = clamp(height, minimum.y, maximum.y)
	end
	const isSizeOnly = request ~= "layout" and request ~= "measureBaseline"
	if
		(width and height and isSizeOnly and not growsWithContent)
		or (width and request == "measureWidth")
		or (height and request == "measureHeight" and not growsWithContent)
	then
		return vector.create(width or 0, height or 0)
	end

	-- A vertical scrollbar takes up width, and a horizontal one takes up height. It is where lines end.
	const scrollbarSize = vector.create(
		if style.overflowY == "scroll" then style.scrollbarWidth else 0,
		if style.overflowX == "scroll" then style.scrollbarWidth else 0
	)
	local insetStart = borderStart
	if isRtl then
		insetStart += vector.create(scrollbarSize.x, 0)
	end
	insetStart += paddingStart
	const inset = paddingBorder + scrollbarSize
	const insetEnd = inset - insetStart

	-- Step 2: the available space for the items.
	-- https://www.w3.org/TR/css-flexbox-1/#algo-available
	const innerWidth = width and math.max(width - inset.x, 0)
	const innerHeight = height and math.max(height - inset.y, 0)
	const spaceX = innerWidth or withoutInset(availableWidth, inset.x)
	const spaceY = innerHeight or withoutInset(availableHeight, inset.y)
	-- A height that the parent got from this node's content is known, but percentages must not resolve against it.
	const definiteHeight = if hasDefiniteHeight then innerHeight else nil
	-- What percentages in the items resolve against. Only that changes: the height is still not definite, so items do
	-- not stretch to it.
	local percentHeight = definiteHeight
	if not percentHeight and height and width then
		if const ratio = style.aspectRatio then
			percentHeight = heightFromRatio(style, ratio, width, parentHeight, paddingBorder, inset.y)
		end
	end

	const container = style.container
	const gapStyle = if isRow then container.columnGap else container.rowGap
	const insetMain, insetCross = if isRow then inset.x else inset.y, if isRow then inset.y else inset.x
	const minMain, minCross = if isRow then minimum.x else minimum.y, if isRow then minimum.y else minimum.x
	const maxMain, maxCross = if isRow then maximum.x else maximum.y, if isRow then maximum.y else maximum.x
	-- What to size content for: its min-content size only when the width of the container is measured for that.
	const intrinsicSpace = if isRow and spaceX == -math.huge then -math.huge else math.huge
	const innerCross = if isRow then innerHeight else innerWidth
	const percentMain = if isRow then innerWidth else percentHeight
	const isCrossDefinite = (if isRow then definiteHeight else innerWidth) ~= nil
	const knownMain, knownInnerMain = if isRow then width else height, if isRow then innerWidth else innerHeight
	-- 6. Flex Lines: a container that wraps is multi-line even if its items fit on one line. Its lines have the cross
	-- sizes of their items, and only then stretch to fill it. https://www.w3.org/TR/css-flexbox-1/#flex-lines
	const flexWrap = container.flexWrap
	const isWrap = flexWrap ~= "nowrap"
	const isWrapReverse = flexWrap == "wrap-reverse" or flexWrap == "wrap-reverse balance"
	-- CSS Flexbox 2, 5.2: `balance` shares the items between the lines evenly.
	-- https://drafts.csswg.org/css-flexbox-2/#valdef-flex-wrap-balance
	const isBalance = isWrap and (flexWrap == "balance" or flexWrap == "wrap-reverse balance")
	const lineCountStyle = container.flexLineCount

	-- Gaps between lines resolve against the inner cross size, if it is definite.
	const crossGap = Length.resolve(
		if isRow then container.rowGap else container.columnGap,
		if isRow then percentHeight else innerWidth
	) or 0
	-- The room for the items on the cross axis. CSS Flexbox 2, 9.2 step 2, and 6.1: room that is definite is shared between
	-- `flexLineCount` lines, less the gaps between them, whatever the number of lines turns out to be. Percentages still
	-- resolve against the inner cross size. This applies to every container that wraps, and is all that the property does
	-- where lines do not balance. Chrome 156 does it only where they balance.
	-- https://drafts.csswg.org/css-flexbox-2/#algo-available
	-- https://drafts.csswg.org/css-flexbox-2/#flex-line-count-property
	local availableCross = math.min(if isRow then spaceY else spaceX, math.max(maxCross - insetCross, 0))
	if isWrap and lineCountStyle > 1 and math.isfinite(availableCross) then
		availableCross = (availableCross - (lineCountStyle - 1) * crossGap) / lineCountStyle
	end
	-- Whether the height that items get theirs from is definite: see `isHeightDefinite`.
	const isLineHeightDefinite = definiteHeight ~= nil and not (isRow and isWrap)
	-- Lines break against the inner main size. A column that is laid out breaks them against its height even where that
	-- is not definite, as in Chrome, WebKit and Gecko, and so does one that is measured for its baseline, which has to be
	-- that of the layout. A column that is only sized does so only where its height is definite. Otherwise it breaks
	-- them against the height or maximum height in its style, even where the parent applies those and only asks for the
	-- size of the content. Their percentages resolve against the height that the parent passes for them: its inner
	-- height if that is definite, except where a column measures the height of an item. Without either, the column puts
	-- all its items in one line. The specification breaks lines against the inner main size in any case, which is the
	-- size of the content where that decides.
	-- Items that all fit in a height that is not definite go into the lines that such a measurement gives, even where the
	-- first few alone are taller, because a later one has a negative margin. So do they in Chrome, WebKit and Gecko.
	-- WebKit and Gecko break them after all in a column that is itself an item of a column, if its height is a percentage,
	-- or any height or the flex basis of an item. WebKit also does if its minimum or maximum height is one. Flow follows
	-- Chrome.
	-- With an aspect ratio and a known width, lines break at the height that the ratio gives, also where the content
	-- then makes the column taller than that, whether it is measured or laid out.
	const breakHeight = if not isSizeOnly or hasDefiniteHeight then height else nil
	local columnLimit: number? = nil
	-- Where the lines break when the content decides the height, for a column whose height comes from that.
	local contentLimit: number? = nil
	if isWrap and not isRow then
		const ratio = style.aspectRatio
		if ratio and width and percentHeight then
			-- Its inner height if that is definite, and otherwise the one from the ratio.
			columnLimit = percentHeight
		elseif not hasDefiniteHeight then
			const sizingInset = if style.boxSizing == "content-box" then paddingBorder.y else 0
			const minHeight = Length.resolve(style.minHeight, parentHeight) or 0
			const maxHeight = Length.resolve(style.maxHeight, parentHeight)
			local limit = Length.resolve(style.height, parentHeight)
			if limit then
				limit = math.max(math.min(limit, maxHeight or math.huge), minHeight)
			elseif ratio and width then
				columnLimit = heightFromRatio(style, ratio, width, parentHeight, paddingBorder, inset.y)
			elseif maxHeight then
				limit = math.max(maxHeight, minHeight)
			end
			if limit then
				limit = math.max(limit + sizingInset - inset.y, 0)
			end
			if breakHeight then
				contentLimit = limit or math.huge
			elseif limit then
				columnLimit = limit
			end
		end
	end
	const canBreak = isWrap and (isRow or breakHeight ~= nil or columnLimit ~= nil)
	-- The cross size of every line, if it is known before the items are.
	const knownLineCross = if isWrap then nil else innerCross

	const items = take()

	-- 9.1. Initial Setup
	const count = generateItems(items, node, isRow, innerWidth, percentHeight, false)

	-- 9.4. Cross Size Determination, step 7, comes first in columns: Chrome, WebKit and Gecko give column items their
	-- widths before their heights, which the heights of text depend on. A column that is measured for its width needs no
	-- heights, unless it wraps and they decide how many lines it has.
	-- 9.9.2. Flex Container Intrinsic Cross Size: a column without a width is as wide as its items before they flex.
	-- Widths that step 7 gives the items later, at their heights, do not change it, as in Chrome, WebKit and Gecko.
	-- https://www.w3.org/TR/css-flexbox-1/#intrinsic-cross-sizes
	local contentCross: number? = nil
	if not isRow then
		const needsLines = isWrap and spaceX ~= -math.huge
		determineColumnWidths(
			items,
			count,
			innerWidth,
			percentHeight,
			knownLineCross,
			isCrossDefinite,
			availableCross,
			not innerCross
		)
		if not innerCross and not needsLines then
			contentCross = largestCrossSize(items, 1, count, false)
		end
		if request == "measureWidth" and contentCross then
			release(items, count)
			return vector.create(clamp(contentCross + insetCross, minCross, maxCross), 0)
		end
	end

	-- 9.2. Line Length Determination, step 3: flex base sizes and hypothetical main sizes.
	determineBaseSizes(
		items,
		count,
		isRow,
		innerWidth,
		percentHeight,
		percentMain,
		knownLineCross,
		isCrossDefinite,
		intrinsicSpace,
		availableCross
	)

	-- 9.3. Main Size Determination, step 4: the main size of the container, from the items if the style leaves it open.
	-- https://www.w3.org/TR/css-flexbox-1/#algo-main-container
	local outerMain, innerMain = 0, 0
	if knownMain and knownInnerMain and not (growsWithContent and not isRow) then
		outerMain, innerMain = knownMain, knownInnerMain
	else
		-- Percentages of an unknown width are 0 here, but count for the gaps once the width is known. A height that came
		-- from the content is never known for percentages, so that the gaps cannot change the size they resolve against.
		const knownGap = Length.resolve(gapStyle, if isRow then nil else percentMain) or 0
		if isRow and isBalance and lineCountStyle > 1 and intrinsicSpace ~= -math.huge then
			-- CSS Flexbox 2, 6.1: with nothing to break against, balanced lines are as many as `flexLineCount` asks
			-- for, and the max-content width is that of the longest. The min-content width is that of the widest
			-- item, as without balancing. https://drafts.csswg.org/css-flexbox-2/#flex-line-count-property
			const lineCount = collectBalancedLines(items, count, knownGap, math.huge, lineCountStyle)
			local widest, first = 0, 1
			for line = 1, lineCount do
				const last = items.lineLast[line]
				widest = math.max(
					widest,
					intrinsicRowSize(
						items,
						first,
						last,
						isWrap,
						knownGap,
						innerWidth,
						percentHeight,
						knownLineCross,
						isCrossDefinite,
						intrinsicSpace,
						availableCross
					)
				)
				first = last + 1
			end
			outerMain = insetMain + widest
		elseif isRow then
			outerMain = insetMain
				+ intrinsicRowSize(
					items,
					1,
					count,
					isWrap,
					knownGap,
					innerWidth,
					percentHeight,
					knownLineCross,
					isCrossDefinite,
					intrinsicSpace,
					availableCross
				)
		else
			-- Chrome, WebKit and Gecko sum the hypothetical main sizes of the items. 9.9.1 asks for their max-content
			-- contributions instead, which would make an item with `flexBasis = 10` and `height = 50` add 50 rather
			-- than 10.
			outerMain = insetMain + sumOfGaps(knownGap, count)
			for index = 1, count do
				outerMain += items.hypotheticalMain[index] + items.marginMain[index]
			end
			-- Where a column wraps, Chrome, WebKit and Gecko make it as tall as its longest line, within its limits.
			-- The specification keeps the height that the limits allow. Balanced lines without a limit are as many as
			-- `flexLineCount` asks for.
			if columnLimit or (isBalance and lineCountStyle > 1) then
				const lineCount = if isBalance
					then collectBalancedLines(items, count, knownGap, columnLimit or math.huge, lineCountStyle)
					else collectLines(items, count, true, knownGap, columnLimit or math.huge)
				if lineCount > 1 then
					local longest, first = 0, 1
					for line = 1, lineCount do
						const last = items.lineLast[line]
						local length = sumOfGaps(knownGap, last - first + 1)
						for index = first, last do
							length += items.hypotheticalMain[index] + items.marginMain[index]
						end
						longest = math.max(longest, length)
						first = last + 1
					end
					outerMain = insetMain + longest
				end
			end
		end
		-- An automatic width is the fit-content width: the max-content width, but no more than the room, unless the
		-- min-content width is more. An automatic height is the max-content height, however much room there is.
		-- https://www.w3.org/TR/css-sizing-3/#fit-content-size
		if isRow and outerMain > availableWidth and availableWidth ~= -math.huge then
			const minContent = Dispatch.compute(
				node,
				"measureWidth",
				ignoreSizeStyles,
				nil,
				knownHeight,
				isKnownHeightDefinite,
				parentWidth,
				parentHeight,
				-math.huge,
				availableHeight
			).x
			outerMain = math.min(outerMain, math.max(minContent, availableWidth))
		end
		-- Negative margins make the content no smaller than nothing: a scrollbar and the padding keep their room.
		outerMain = clamp(math.max(outerMain, insetMain, knownMain or 0), minMain, maxMain)
		innerMain = math.max(outerMain - insetMain, 0)
	end
	if request == (if isRow then "measureWidth" else "measureHeight") then
		release(items, count)
		return if isRow then vector.create(outerMain, 0) else vector.create(0, outerMain)
	end
	const gap = Length.resolve(gapStyle, if isRow then innerMain else percentMain) or 0
	const knownInnerWidth = if isRow then innerMain else innerWidth

	-- Step 5: collects the items into lines. Lines that balance and have nothing to break against get even lengths.
	const lineLimit = if canBreak then columnLimit or innerMain else math.huge
	local lineCount = if isBalance
		then collectBalancedLines(items, count, gap, lineLimit, lineCountStyle)
		else collectLines(items, count, canBreak, gap, lineLimit)
	if contentLimit and lineCount > 1 and fitsInOneLine(items, count, gap, lineLimit) then
		lineCount = if isBalance
			then collectBalancedLines(items, count, gap, contentLimit, lineCountStyle)
			else collectLines(items, count, true, gap, contentLimit)
	end
	const lineLast = items.lineLast
	local first = 1
	if not isRow and not innerCross and not contentCross then
		-- The automatic width of a column that wraps. As in Chrome, it is the sum of its lines, each as wide as the widest
		-- contribution of an item before the items flex. 9.9.2 sums the lines after flexing, which would make the column
		-- as wide as items whose heights grew through their aspect ratios, and no browser does that. WebKit and Gecko
		-- count the widest item alone, so that a second line overflows the column.
		-- https://www.w3.org/TR/css-flexbox-1/#intrinsic-cross-sizes
		local total = sumOfGaps(crossGap, lineCount)
		for line = 1, lineCount do
			total += largestCrossSize(items, first, lineLast[line], true)
			first = lineLast[line] + 1
		end
		-- The automatic width of a column is its fit-content width, as for a row in 9.3. Its min-content width is that of
		-- its widest item, which can have a line of its own, as in Chrome, WebKit and Gecko.
		if availableWidth < math.huge then
			const widest = largestCrossSize(items, 1, count, false) + insetCross
			total = math.min(total, math.max(widest, availableWidth) - insetCross)
		end
		contentCross = total
		if request == "measureWidth" then
			release(items, count)
			return vector.create(clamp(total + insetCross, minCross, maxCross), 0)
		end
	end

	-- Step 6: resolves the flexible lengths of each line.
	-- https://www.w3.org/TR/css-flexbox-1/#algo-flex
	first = 1
	for line = 1, lineCount do
		resolveFlexibleLengths(items, first, lineLast[line], gap, innerMain)
		first = lineLast[line] + 1
	end

	-- 9.4. Cross Size Determination, step 7: hypothetical cross sizes.
	determineHypotheticalCrossSizes(
		items,
		count,
		isRow,
		knownInnerWidth,
		percentHeight,
		knownLineCross,
		availableCross,
		isLineHeightDefinite
	)

	-- Step 8: the cross size of each line, which needs the baselines of the items first. The line of a container that does
	-- not wrap has the inner cross size of the container if that is known, and is otherwise clamped by the limits of the
	-- container.
	first = 1
	for line = 1, lineCount do
		findBaselines(items, line, first, lineLast[line], isRow, request == "layout", knownInnerWidth, percentHeight)
		first = lineLast[line] + 1
	end
	const knownCross = if isRow then height else width
	local outerCross = 0
	if isWrap then
		first = 1
		local total = sumOfGaps(crossGap, lineCount)
		for line = 1, lineCount do
			const cross = largestCrossSize(items, first, lineLast[line], true)
			items.lineCross[line] = cross
			total += cross
			first = lineLast[line] + 1
		end
		-- 9.6, step 15, comes early because measurements end here, and step 9 needs it: the cross size of the container
		-- fits its lines, unless the style sets it. https://www.w3.org/TR/css-flexbox-1/#algo-cross-container
		if knownCross and not (growsWithContent and isRow) then
			outerCross = knownCross
		else
			outerCross = clamp(math.max((contentCross or total) + insetCross, knownCross or 0), minCross, maxCross)
		end
		-- Step 9: `align-content: stretch`.
		stretchLines(items, lineCount, style, crossGap, math.max(outerCross - insetCross, 0))
	else
		local lineCross = innerCross or 0
		if not innerCross or (growsWithContent and isRow) then
			lineCross = clamp(
				math.max(contentCross or largestCrossSize(items, 1, count, isRow), innerCross or 0),
				math.max(minCross - insetCross, 0),
				math.max(maxCross - insetCross, 0)
			)
		end
		items.lineCross[1] = lineCross
		-- Step 9 does not apply: the line already fills a container that has a cross size.
		-- Step 15, early as above.
		outerCross = if knownCross
				and lineCross == innerCross
				and not (growsWithContent and isRow)
			then knownCross
			else clamp(lineCross + insetCross, minCross, maxCross)
	end
	-- Step 10 collapses items with `visibility: collapse`, which Flow does not have.
	-- https://www.w3.org/TR/css-flexbox-1/#algo-visibility

	const size = if isRow then vector.create(outerMain, outerCross) else vector.create(outerCross, outerMain)
	if isSizeOnly then
		release(items, count)
		return size
	end
	-- Step 11: used cross sizes.
	first = 1
	for line = 1, lineCount do
		determineUsedCrossSizes(
			items,
			first,
			lineLast[line],
			isRow,
			isWrap,
			items.lineCross[line],
			knownInnerWidth,
			percentHeight,
			isLineHeightDefinite
		)
		first = lineLast[line] + 1
	end

	-- 9.5. Main-Axis Alignment, step 12: distributes the free space of each line.
	first = 1
	for line = 1, lineCount do
		items.lineBefore[line], items.lineBetween[line] =
			alignMainAxis(items, first, lineLast[line], style, isRow, isReverse, gap, innerMain)
		first = lineLast[line] + 1
	end

	-- 9.6. Cross-Axis Alignment, steps 13 and 14: auto margins and `align-self` in each line.
	first = 1
	for line = 1, lineCount do
		alignCrossAxis(items, line, first, lineLast[line], style, isRow, isWrapReverse, items.lineCross[line])
		first = lineLast[line] + 1
	end

	-- Step 16: `align-content`.
	const innerSize = vector.max(size - inset, vector.zero)
	alignLines(items, lineCount, style, isWrap, isWrapReverse, crossGap, if isRow then innerSize.y else innerSize.x)

	-- 8.5. Flex Container Baselines, for a parent that measures. A full layout finds it after placing the items.
	if request == "measureBaseline" then
		const baseline = firstBaseline(
			items,
			count,
			lineCount,
			isRow,
			isReverse,
			isWrapReverse,
			false,
			isLineHeightDefinite,
			insetStart.y,
			knownInnerWidth,
			percentHeight,
			size.y
		)
		release(items, count)
		return vector.create(size.x, size.y, baseline)
	end

	-- The final layout of every item, then its position, with relative offsets.
	-- https://www.w3.org/TR/css-position-3/#relpos-insets
	first = 1
	for line = 1, lineCount do
		const lineCross, lineStart = items.lineCross[line], items.lineStart[line]
		layOutItems(
			items,
			first,
			lineLast[line],
			style,
			isRow,
			isReverse,
			isLineHeightDefinite,
			knownInnerWidth,
			innerSize.x,
			percentHeight,
			if not isRow then insetStart.y elseif isRtl then size.x - insetEnd.x else insetStart.x,
			items.lineBefore[line],
			items.lineBetween[line],
			if isRow
				then insetStart.y + lineStart
				elseif isRtl then size.x - insetEnd.x - lineStart - lineCross
				else insetStart.x + lineStart
		)
		first = lineLast[line] + 1
	end

	-- What the contract asks of the container itself, with the area that scrolling can reach.
	node._size = size
	node._paddingStart = paddingStart
	node._paddingEnd = paddingEnd
	node._borderStart = borderStart
	node._borderEnd = borderEnd
	node._scrollbarSize = scrollbarSize
	const clientSize = vector.max(size - borderStart - borderEnd - scrollbarSize, vector.zero)
	-- The corner inside the border and scrollbars.
	const origin = borderStart + vector.create(Content.scrollbarOnLeft(node), 0)
	node._overflowStart, node._overflowEnd, node._marginAreaStart, node._marginAreaEnd = scrollableOverflow(
		items,
		count,
		style,
		isRow,
		isReverse,
		isWrapReverse,
		origin,
		clientSize,
		paddingStart,
		paddingEnd,
		innerSize.x,
		percentHeight
	)
	const result = vector.create(
		size.x,
		size.y,
		firstBaseline(
			items,
			count,
			lineCount,
			isRow,
			isReverse,
			isWrapReverse,
			true,
			isLineHeightDefinite,
			insetStart.y,
			knownInnerWidth,
			percentHeight,
			size.y
		)
	)
	-- With the precision of a result, so that it is the baseline that a measurement gives.
	node._baseline = result.z
	release(items, count)

	if count < #node._children then
		layOutHidden(node)
	end
	return result
end

--- A fraction of the free space on an axis, for the static position: 0 aligns to the left or top, 1 to the other side.
const function edgeOf(isAtEnd: boolean): number
	return if isAtEnd then 1 else 0
end

--- 4.1. Absolutely-Positioned Flex Children: the static position of an out-of-flow child is where it would be as the sole
--- flex item of the container, in its content box, aligned on the main axis by `justify-content` and on the cross axis by
--- its `align-self`, where `auto` takes the parent's `align-items`. Safety counts on both axes. `stretch` aligns as
--- `flex-start`, because such a child is not stretched. https://www.w3.org/TR/css-flexbox-1/#abspos-items
---
--- Distributions take their fallback alignments for a single item. CSS Box Alignment 3 makes those safe, but in Chrome,
--- WebKit and Gecko they are not, and Flow follows the browsers. An explicit `safe` in `justify-content` counts, as in the
--- specification and WebKit. Chrome 156 and Gecko ignore it. https://www.w3.org/TR/css-align-3/#distribution-values
---
--- See `OutOfFlow.StaticPosition` for what this returns.
const function staticPosition(container: Node, child: Node): (vector, vector, vector, vector)
	const style = container._style
	const containerStyle = style.container
	const direction = containerStyle.flexDirection
	const isRow = direction == "row" or direction == "row-reverse"
	const isReverse = direction == "row-reverse" or direction == "column-reverse"
	const isRtl = style.direction == "rtl"

	-- The content box. A vertical scrollbar is on the left in a right-to-left container.
	const scrollbar = container._scrollbarSize
	local start = container._borderStart + container._paddingStart
	-- Never negative, as for the items in flow, even where the scrollbar is wider than the box.
	local finish = vector.max(container._size - container._borderEnd - container._paddingEnd - scrollbar, start)
	if isRtl then
		const shift = vector.create(Content.scrollbarOnLeft(container), 0)
		start += shift
		finish += shift
	end

	-- `start` and `end` follow the direction of the container, `flex-start` and `flex-end` the flex direction too.
	const isMainRtl = isRow and isRtl
	const isMainReversed = isReverse ~= isMainRtl
	const justifyValue = containerStyle.justifyContent
	const justify = KEYWORDS[justifyValue]
	local main = edgeOf(isMainReversed)
	if justify == "start" then
		main = edgeOf(isMainRtl)
	elseif justify == "end" then
		main = edgeOf(not isMainRtl)
	elseif justify == "flex-end" then
		main = edgeOf(not isMainReversed)
	elseif justify == "center" or justify == "space-around" or justify == "space-evenly" then
		main = 0.5
	end

	-- `wrap-reverse` swaps the cross-start and cross-end of the container. `self-start` and `self-end` follow the
	-- direction of the child, which only matters where the cross axis is horizontal.
	const isCrossRtl = not isRow and isRtl
	const flexWrap = containerStyle.flexWrap
	const isCrossReversed = (flexWrap == "wrap-reverse" or flexWrap == "wrap-reverse balance") ~= isCrossRtl
	-- CSS Box Alignment 3, align-self: `auto` behaves as the parent's `align-items`, safety included, because the
	-- static position places the box as a flex item. https://www.w3.org/TR/css-align-3/#align-self-property
	-- WebKit and Gecko do the same. Chrome 156 takes `safe` only from the box's own `alignSelf`.
	local align, isSafe = alignmentOf(child._style, style)
	if align == "self-start" or align == "self-end" then
		const isFlipped = not isRow and child._style.direction ~= style.direction
		align = if (align == "self-end") ~= isFlipped then "end" else "start"
	end
	local cross = edgeOf(isCrossReversed)
	if align == "start" or align == "baseline" then
		cross = edgeOf(isCrossRtl)
	elseif align == "end" then
		cross = edgeOf(not isCrossRtl)
	elseif align == "flex-end" then
		cross = edgeOf(not isCrossReversed)
	elseif align == "center" then
		cross = 0.5
	end

	-- A safe alignment puts a box that does not fit at the start.
	const mainOverflow = if IS_SAFE[justifyValue] then edgeOf(isMainRtl) else main
	const crossOverflow = if isSafe then edgeOf(isCrossRtl) else cross
	if isRow then
		return start, finish, vector.create(main, cross), vector.create(mainOverflow, crossOverflow)
	end
	return start, finish, vector.create(cross, main), vector.create(crossOverflow, mainOverflow)
end

--- See `Content.ScrollOrigin`.
const function scrollOrigin(container: Node): (boolean, boolean)
	const style = container._style
	const containerStyle = style.container
	const direction = containerStyle.flexDirection
	const flexWrap = containerStyle.flexWrap
	return originOf(
		direction == "row" or direction == "row-reverse",
		direction == "row-reverse" or direction == "column-reverse",
		flexWrap == "wrap-reverse" or flexWrap == "wrap-reverse balance",
		style.direction == "rtl"
	)
end

return table.freeze({
	compute = flexbox,
	staticPosition = staticPosition,
	scrollOrigin = scrollOrigin,
	--- Only tests read these, to check what the pools keep and how lines are balanced.
	pool = pool :: { read Items },
	balancePool = balancePool :: { read Balance },
	balanceSizes = balanceSizes,
})
