--- The contract between a parent and a child during layout. These types have their own module because both the
--- dispatcher and the passes it calls need them.

const Node = require("../tree/node")

--- What a parent asks for. `"layout"` computes the final layout of the node and its descendants, and stores it on them.
--- The others only compute a size and store nothing. `"measureWidth"` and `"measureHeight"` say that the caller will
--- read one side of the result, so the other need not be correct.
export type Request = "layout" | "measureWidth" | "measureHeight" | "measureBoth"

--- Sizes a node, and for `"layout"` places its children. Returns the size of the node's border box. All sizes are in
--- pixels, and those that concern the node itself are of its border box.
---
--- In a full layout a node stores its own size, padding, border, scrollbars and overflow. Its parent then stores its
--- position and margin, except for a node with `display = "none"`, which has neither.
---
--- - `ignoreSizeStyles`: whether to act as if the node had no size, minimum, maximum or aspect ratio.
--- - `knownWidth`, `knownHeight`: sizes the parent has decided, which take priority over the node's style.
--- - `parentWidth`, `parentHeight`: what percentages resolve against, or nil when unknown.
--- - `availableWidth`, `availableHeight`: the room the parent offers, without the node's margins. `math.huge` means
---   max-content and `-math.huge` means min-content.
export type Algorithm = (
	node: Node.Node,
	request: Request,
	ignoreSizeStyles: boolean,
	knownWidth: number?,
	knownHeight: number?,
	parentWidth: number?,
	parentHeight: number?,
	availableWidth: number,
	availableHeight: number
) -> vector

return table.freeze({})
