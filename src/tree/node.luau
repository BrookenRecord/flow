--- Nodes: the boxes a host builds its tree from. The node table is itself the handle.
---
--- Fields starting with an underscore are private to Flow.

const Counters = require("./counters")
const Style = require("../style/style")

type Style = Style.Style
type StyleInput = Style.StyleInput

--- The room for content on one axis: a number of pixels, never negative; `"min-content"`, which asks for the smallest
--- size the content can take without overflowing; or `"max-content"`, which asks for its size with unlimited room.
export type AvailableSpace = number | "min-content" | "max-content"

--- Sizes content that Flow cannot see, such as text or an image. Returns the content's width and height in pixels, and
--- optionally its first baseline: the distance from the top of the content box to the line that the first line of text
--- sits on. Flexbox aligns items with `alignItems = "baseline"` by it. Content without text, such as an image, returns no
--- baseline, and the node then aligns by the bottom of its border box, as CSS does for flex items. The baseline may be
--- negative or lie below the content box, as for text that overflows it. Results after the third are ignored; the type
--- allows them only so that a function returning two results fits it.
---
--- Every size, passed or returned, is of the content box: the area inside the node's padding, border and scrollbars.
--- Pixel amounts are never negative.
---
--- `knownWidth` and `knownHeight` are sizes already decided, for example by the node's style, and nil otherwise. Use
--- them to work out the other side: text wraps at `knownWidth` if given and at `availableWidth` if not, and an image
--- keeps its proportions. Return the content's real size even on a known side. The box keeps the known size, and Flow
--- compares the two to detect overflow.
---
--- The host draws the content. It starts at the top of the content box unless the node's `alignContent` moves it, and then
--- `contentOffsetY` of the layout says how far. The baseline returned here is that of content at the top, and Flow moves
--- it along.
---
--- Flow may call this several times in one layout, or not at all, and reuses earlier answers. The result must depend
--- only on the arguments and the content. Call `markDirty` when the content changes.
---
--- Fractions are rounded to 1/64 of a pixel, as in Chrome: the sizes passed to the nearest one and the sizes returned up
--- to the next one. This keeps text from wrapping again at the width it asked for. The baseline is rounded to the nearest
--- one.
---
--- Do not change nodes from here or while this function yields, in this tree or another. The layout in progress may
--- miss the change, so it leaves its own tree dirty for the next one to include it. Laying out the node's own tree,
--- from here or while this function yields, makes the layout in progress raise an error. The function may lay out a
--- separate tree. Pass the space for it in the options of `computeLayout` rather than with `setStyle`, which would be
--- such a change.
export type MeasureFunction = (
	knownWidth: number?,
	knownHeight: number?,
	availableWidth: AvailableSpace,
	availableHeight: AvailableSpace
) -> (number, number, ...number?)

--- Where the last layout put a node, in pixels. All zero before the first one. Every number is whole, except for
--- the `unrounded` ones, unless that layout had rounding turned off.
---
--- Padding and border are each rounded from the outer edge of the box. Added together, they can differ by a pixel from
--- where the content starts.
---
--- Each node keeps the same table, and every layout updates it. Copy what you want to keep.
export type Layout = {
	--- The left edge, measured from the left edge of the parent. For the root, from the edge of the available space.
	read x: number,
	--- The top edge, measured from the top edge of the parent.
	read y: number,
	--- The full width: content, padding, border and scrollbar.
	read width: number,
	--- The full height: content, padding, border and scrollbar.
	read height: number,

	read paddingTop: number,
	read paddingRight: number,
	read paddingBottom: number,
	read paddingLeft: number,

	read borderTop: number,
	read borderRight: number,
	read borderBottom: number,
	read borderLeft: number,

	--- The width inside padding, border and scrollbars, which is the box that measure functions work in. Never rounded to
	--- whole pixels, only to 1/64 of one. Wrap text at this width: the rounded box can be narrower than its text, which
	--- would then get an extra line.
	read unroundedContentWidth: number,
	--- The height of the same box.
	read unroundedContentHeight: number,

	--- The width of what can be scrolled to, as `scrollWidth` in a browser: the content, with whatever sticks out of
	--- it, and never less than the box it is seen through, inside the border and scrollbars. The content includes the
	--- margins of flex items. A box is scrolled from the corner where its content starts, and what lies beyond that
	--- corner does not count: on the left, or on the right in a right-to-left box or where a reversed flex direction or
	--- `wrap-reverse` starts the content. A scroll container can also be scrolled to the padding after its content.
	--- https://drafts.csswg.org/cssom-view/#dom-element-scrollwidth https://www.w3.org/TR/css-overflow-3/#scrollable
	---
	--- In boxes that are not scroll containers, Chrome 156 and WebKit take the corner from `direction` alone, and leave out
	--- the margins of flex items. Flow follows the flex direction and CSS Overflow 3 in every box, as Gecko does, so that
	--- hosts have one rule. An empty item counts only in a scroll container, and only if the container or the margin areas
	--- of its items have an area, as in WebKit.
	---
	--- Rounded by its edges, so that the area ends where the rounded box of its last content does. Chrome 156, WebKit
	--- and Gecko all round the size instead, which can differ by a pixel.
	read scrollWidth: number,
	--- The height of the same area. Content above the top does not count, except where the content starts at the bottom,
	--- as with `flexDirection = "column-reverse"`, or in a row with `flexWrap = "wrap-reverse"`.
	read scrollHeight: number,

	--- How far the content of a node with a measure function is below the top of its content box: 0, unless `alignContent`
	--- moves it. Negative where an `unsafe` value moves content above the top. Draw the content at
	--- `borderTop + paddingTop + contentOffsetY` from the top of the node.
	---
	--- This is the distance between two rounded edges, of the content box and of the content. Turn rounding off for the
	--- exact one. Tables have this field only once content has moved, so a loop over a table may not find it. Reading it
	--- always gives a number.
	read contentOffsetY: number,
}

--- The same table, as Flow itself sees it.
type MutableLayout = {
	x: number,
	y: number,
	width: number,
	height: number,
	paddingTop: number,
	paddingRight: number,
	paddingBottom: number,
	paddingLeft: number,
	borderTop: number,
	borderRight: number,
	borderBottom: number,
	borderLeft: number,
	unroundedContentWidth: number,
	unroundedContentHeight: number,
	scrollWidth: number,
	scrollHeight: number,
	contentOffsetY: number,
}

--- What a layout table gives for a field that it lacks. The other 16 fields fill a power of two, so one more would double
--- the table. Only nodes whose content has moved pay for it.
const LAYOUT_DEFAULTS = { __index = { contentOffsetY = 0 } }
table.freeze(LAYOUT_DEFAULTS.__index)
table.freeze(LAYOUT_DEFAULTS)

const Node = {}
Node.__index = Node

type NodeData = {
	read layout: Layout,

	_style: Style,
	_parent: Node?,
	_children: { Node },
	_measure: MeasureFunction?,
	--- Whether the node needs a new layout. A dirty node's ancestors are all dirty, which lets `markDirty` stop early, and
	--- a clean node's descendants are all clean, which lets `computeLayout` skip them. Clearing this on a node therefore
	--- means clearing it on every dirty descendant too.
	_dirty: boolean,
	--- `Counters.layouts` when this node's latest layout as a root began. Nil if there was none.
	_layoutNumber: number?,

	--- `layout` without its read-only type.
	_layout: MutableLayout,
	-- The layout being computed, which reaches `layout` once all of it has succeeded. The node itself writes these, except
	-- for its position and margin, which its parent writes. A start is the left and top, an end is the right and bottom.
	_position: vector,
	_size: vector,
	_marginStart: vector,
	_marginEnd: vector,
	--- In a leaf, `z` is how far `alignContent` moves the content down from the top of the content box. A field of its own
	--- would take the last free place in the node's table, and Luau would build that table again in the first layout.
	_paddingStart: vector,
	_paddingEnd: vector,
	_borderStart: vector,
	_borderEnd: vector,
	--- The room taken by scrollbars: the width of the vertical one and the height of the horizontal one.
	_scrollbarSize: vector,
	--- The edges of the area that the content covers, measured from the top left corner inside the border and scrollbars.
	--- The start is never positive and the end is never negative.
	_overflowStart: vector,
	_overflowEnd: vector,
	--- The edges of the area that the margin areas of flex items cover, in the same form. In a scroll container, the
	--- padding after the items is part of it. It counts in the scroll size of the container, and not in that of the
	--- boxes around it.
	_marginAreaStart: vector,
	_marginAreaEnd: vector,
	--- The distance from the top of the border box to the first baseline. See `Contract.Request`.
	_baseline: number,
	--- The out-of-flow descendants that the node's last full layout found and did not place, because their containing
	--- block is further up: see `outOfFlow.luau`. In tree order, and in places from 1 on, with nothing after them. Nil until
	--- a full layout first finds one, because most nodes never do.
	_outOfFlow: { Node }?,

	-- Earlier results, which belong to `cache.luau`.
	--- `Counters.running` of the newest layout that used the cache, or 0 if none has.
	_cacheOwner: number,
	--- The key of the full layout that the private fields above hold, along with those of the descendants.
	_layoutSpace: vector,
	_layoutParentSize: vector,
	--- The number of the layout that stored it, or 0 when there is none.
	_layoutStoredBy: number,
	--- The fraction with which the descendants were last published (see `root.luau`), or nil if their private fields may
	--- have changed since. Cleared before a full layout computes the node again. Not used for a node without children.
	_publishedWith: vector?,
	--- Keys and sizes of earlier measurements. Nil until there is one, because many nodes are never measured.
	_measurements: { vector }?,
	--- The place in `_measurements` for the next one, counted from 0 in whole measurements.
	_nextMeasurement: number,
	--- One bit for each place in `_measurements`: whether it was used recently.
	_recentMeasurements: number,
}

export type Node = setmetatable<NodeData, typeof(Node)>

const DEFAULT_STYLE = Style.parse({})

const CHILDREN_AND_MEASURE = "A node cannot have both children and a measure function"
const CYCLE = "Cannot insert a node into itself or one of its descendants"

-- The helpers below return a problem instead of raising it. Every `error` sits directly in the function the host calls,
-- because the compiler may inline a helper, and an error level counts the calls that are left.

const function isNode(value: unknown): boolean
	return type(value) == "table" and getmetatable(value) == Node
end

const function isSelfOrAncestor(candidate: Node, node: Node): boolean
	local current: Node? = node
	while current do
		if current == candidate then
			return true
		end
		current = current._parent
	end
	return false
end

--- Copies the host's array, or returns what stops it from becoming the children of `node`.
const function readChildren(node: Node, children: { read Node }): ({ Node }, string?)
	const copy: { Node } = {}
	if type(children) ~= "table" then
		return copy, `Expected children to be an array of nodes, got {type(children)}`
	end
	-- Counted because the length of an array with gaps is not defined.
	local count = 0
	for _ in children do
		count += 1
	end
	if count > 0 and node._measure then
		return copy, CHILDREN_AND_MEASURE
	end

	const indices: { [Node]: number } = {}
	for index = 1, count do
		const child = children[index]
		if child == nil then
			return copy, "Expected children to be an array without gaps or named keys"
		elseif not isNode(child) then
			return copy, `Expected children[{index}] to be a node, got {type(child)}`
		elseif indices[child] then
			return copy, `children[{indices[child]}] and children[{index}] are the same node`
		end
		indices[child] = index
		copy[index] = child
	end

	-- One walk for the whole list, rather than one for each child.
	local ancestor: Node? = node
	while ancestor do
		if indices[ancestor] then
			return copy, CYCLE
		end
		ancestor = ancestor._parent
	end
	return copy, nil
end

--- For a node that leaves its parent. Its stored layout can hold positions below it that a containing block above it
--- wrote, which no longer holds anywhere else. Its measurements stay, because such writes never change a size.
const function orphan(child: Node)
	child._parent = nil
	child._layoutStoredBy = 0
	child._publishedWith = nil
end

--- Takes a node out of its parent, if it has one.
const function detach(child: Node)
	if const parent = child._parent then
		if const index = table.find(parent._children, child) then
			table.remove(parent._children, index)
		end
		orphan(child)
		parent:markDirty()
	end
end

const function replaceChildren(node: Node, children: { Node })
	-- Dirtied first so that dirty children never sit under a clean parent.
	node:markDirty()
	const old = node._children
	for _, child in old do
		child._parent = nil
	end
	for _, child in children do
		detach(child)
		child._parent = node
	end
	node._children = children
	-- Children that stay keep their stored layouts.
	for _, child in old do
		if child._parent == nil then
			orphan(child)
		end
	end
end

--- Creates a node. Children that already have a parent move to the new node.
function Node.new(style: StyleInput?, children: { read Node }?): Node
	-- The cast is needed because the checker takes a field that comes through `__index` to be read-only. Writing to it is
	-- fine: that adds the field to the table itself.
	const layout = setmetatable({
		x = 0,
		y = 0,
		width = 0,
		height = 0,
		paddingTop = 0,
		paddingRight = 0,
		paddingBottom = 0,
		paddingLeft = 0,
		borderTop = 0,
		borderRight = 0,
		borderBottom = 0,
		borderLeft = 0,
		unroundedContentWidth = 0,
		unroundedContentHeight = 0,
		scrollWidth = 0,
		scrollHeight = 0,
	}, LAYOUT_DEFAULTS) :: MutableLayout
	const node: Node = setmetatable({
		layout = layout,
		_style = if style == nil then DEFAULT_STYLE else Style.parse(style, 2),
		_parent = nil,
		_children = {},
		_measure = nil,
		_dirty = true,
		_layoutNumber = nil,
		_layout = layout,
		_position = vector.zero,
		_size = vector.zero,
		_marginStart = vector.zero,
		_marginEnd = vector.zero,
		_paddingStart = vector.zero,
		_paddingEnd = vector.zero,
		_borderStart = vector.zero,
		_borderEnd = vector.zero,
		_scrollbarSize = vector.zero,
		_overflowStart = vector.zero,
		_overflowEnd = vector.zero,
		_marginAreaStart = vector.zero,
		_marginAreaEnd = vector.zero,
		_baseline = 0,
		_outOfFlow = nil,
		_cacheOwner = 0,
		_layoutSpace = vector.zero,
		_layoutParentSize = vector.zero,
		_layoutStoredBy = 0,
		_publishedWith = nil,
		_measurements = nil,
		_nextMeasurement = 0,
		_recentMeasurements = 0,
	}, Node)
	if children ~= nil then
		const copy, problem = readChildren(node, children)
		if problem then
			error(problem, 2)
		end
		replaceChildren(node, copy)
	end
	return node
end

--- Adds a child, at the end unless `index` is given. A node that already has a parent moves.
---
--- `index` is the child's position afterwards. When the child moves within the same parent, the other children close the
--- gap it leaves first, so the last valid index is the number of children rather than one more.
function Node.insertChild(self: Node, child: Node, index: number?)
	if not isNode(child) then
		error(`Expected the child to be a node, got {type(child)}`, 2)
	elseif self._measure then
		error(CHILDREN_AND_MEASURE, 2)
	elseif isSelfOrAncestor(child, self) then
		error(CYCLE, 2)
	end
	const children = self._children
	const last = if child._parent == self then #children else #children + 1
	const position = if index == nil then last else index
	if type(position) ~= "number" then
		error(`Expected the index to be a number, got {type(position)}`, 2)
	elseif position % 1 ~= 0 or position < 1 or position > last then
		error(`Expected the index to be a whole number from 1 to {last}, got {position}`, 2)
	end

	if children[position] == child then
		return
	end
	detach(child)
	table.insert(children, position, child)
	child._parent = self
	self:markDirty()
end

--- Removes a child, which becomes the root of its own tree.
function Node.removeChild(self: Node, child: Node)
	if not isNode(child) then
		error(`Expected the child to be a node, got {type(child)}`, 2)
	elseif child._parent ~= self then
		error("Cannot remove a node that is not a child of this node", 2)
	end
	detach(child)
end

--- Replaces all children. Nodes that already have a parent move. Passing the same children in the same order does not
--- dirty the node.
function Node.setChildren(self: Node, children: { read Node })
	const copy, problem = readChildren(self, children)
	if problem then
		error(problem, 2)
	end
	local changed = #copy ~= #self._children
	for index, child in copy do
		changed = changed or self._children[index] ~= child
	end
	if changed then
		replaceChildren(self, copy)
	end
end

--- Replaces the whole style: properties left out return to their defaults. Setting an equal style does not dirty the
--- node.
function Node.setStyle(self: Node, style: StyleInput)
	const parsed = Style.parse(style, 2)
	if not Style.equals(self._style, parsed) then
		self._style = parsed
		self:markDirty()
	end
end

--- Sets the function that sizes the node's content, or removes it when given nil. Setting the same function again does
--- not dirty the node; call `markDirty` when what it measures has changed.
function Node.setMeasure(self: Node, measure: MeasureFunction?)
	if measure ~= nil and type(measure) ~= "function" then
		error(`Expected the measure function to be a function or nil, got {type(measure)}`, 2)
	elseif measure and #self._children > 0 then
		error(CHILDREN_AND_MEASURE, 2)
	end
	if self._measure ~= measure then
		self._measure = measure
		self:markDirty()
	end
end

--- Makes the next layout compute this node again, along with its ancestors. Only needed when measured content changes;
--- the other methods call it themselves.
function Node.markDirty(self: Node)
	Counters.edits += 1
	local node: Node? = self
	while node and not node._dirty do
		node._dirty = true
		node = node._parent
	end
end

--- Whether the node has changed, or any descendant has, since it was last laid out. A new node is dirty.
---
--- A clean node can still move or resize when its parent is dirty, so this does not tell whether its layout will change.
function Node.isDirty(self: Node): boolean
	return self._dirty
end

return table.freeze(Node)
