--- Nodes: the boxes a host builds its tree from. The node table is itself the handle.
---
--- Fields starting with an underscore are private to Flow.

const Style = require("../style/style")

type Style = Style.Style
type StyleInput = Style.StyleInput

--- The room for content on one axis: a number of pixels, never negative; `"min-content"`, which asks for the smallest
--- size the content can take without overflowing; or `"max-content"`, which asks for its size with unlimited room.
export type AvailableSpace = number | "min-content" | "max-content"

--- Sizes content that Flow cannot see, such as text or an image. Returns the content's width and height in pixels.
---
--- Every size, passed or returned, is of the content box: the area inside the node's padding, border and scrollbars.
--- Pixel amounts are never negative.
---
--- `knownWidth` and `knownHeight` are sizes already decided, for example by the node's style, and nil otherwise. Use
--- them to work out the other side: text wraps at `knownWidth` if given and at `availableWidth` if not, and an image
--- keeps its proportions. Return the content's real size even on a known side. The box keeps the known size, and Flow
--- compares the two to detect overflow.
---
--- Flow may call this several times in one layout, or not at all, and reuses earlier answers. The result must depend
--- only on the arguments and the content. Call `markDirty` when the content changes.
export type MeasureFunction = (
	knownWidth: number?,
	knownHeight: number?,
	availableWidth: AvailableSpace,
	availableHeight: AvailableSpace
) -> (number, number)

const Node = {}
Node.__index = Node

type NodeData = {
	_style: Style,
	_parent: Node?,
	_children: { Node },
	_measure: MeasureFunction?,
	--- Whether the node needs a new layout. A dirty node's ancestors are all dirty, which lets `markDirty` stop early.
	--- Clearing this on a node therefore means clearing it on every descendant too.
	_dirty: boolean,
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

--- Takes a node out of its parent, if it has one.
const function detach(child: Node)
	if const parent = child._parent then
		if const index = table.find(parent._children, child) then
			table.remove(parent._children, index)
		end
		child._parent = nil
		parent:markDirty()
	end
end

const function replaceChildren(node: Node, children: { Node })
	-- Dirtied first so that dirty children never sit under a clean parent.
	node:markDirty()
	for _, child in node._children do
		child._parent = nil
	end
	for _, child in children do
		detach(child)
		child._parent = node
	end
	node._children = children
end

--- Creates a node. Children that already have a parent move to the new node.
function Node.new(style: StyleInput?, children: { read Node }?): Node
	const node: Node = setmetatable({
		_style = if style == nil then DEFAULT_STYLE else Style.parse(style, 2),
		_parent = nil,
		_children = {},
		_measure = nil,
		_dirty = true,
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
